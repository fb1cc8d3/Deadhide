"""Deadhide : rendus Blender des 9 icônes d'objets (128 x 128, réduites ensuite en 32 x 32 par pixelize.py) et de
l'icône de métier (256 x 256 -> 64 x 64), pour une direction (A, B ou C). Sans fenêtre :

  blender -b --factory-startup -P icons.py -- --variant=A --root=<dossier deadhide-visuals>

Objets construits ici (rien n'est copié du jeu) :
  peau fraîche  : feuille (grille 48 x 48) à la silhouette peinte (work/hide_<V>_fresh.png), ondulée, un coin
                  retourné qui montre le côté chair ;
  peau mouillée : la même feuille pliée en deux, côté cuir humide ;
  peau tannée   : la feuille roulée (spirale) avec un rabat, liée d'une ficelle (tore) ;
  cerveau       : deux hémisphères et le cervelet (ellipsoïdes bosselés), sillons par une texture de Voronoï ;
  masque, poncho: les modèles du jeu M_HockeyMask.x et Bob_Poncho.x (lus, posés avec Bob_Idle), avec la texture
                  de la direction ;
  registre      : plats de couverture, dos et bloc de pages (cubes biseautés), couverture work/ledger_<V>.png ;
  métier        : A masque tanné de face ; B peau tendue sur un cadre de branches + couteau à dépecer ;
                  C peau en patchwork tendue sur le cadre.
Caméra orthographique de 3/4 par-dessus, cadrée sur l'objet ; lumière en haut à gauche + ambiance.
Sortie : work/icons_raw/<V>_<nom>.png (fond transparent)."""
import math, os, sys
import bpy
import numpy as np
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import xfile as X  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
O = dict((a[2:].split("=", 1) + [""])[:2] for a in argv if a.startswith("--"))
V = O.get("variant", "A")
ROOT = O["root"]
WORK = os.path.join(ROOT, "work")
RAW = os.path.join(WORK, "icons_raw"); os.makedirs(RAW, exist_ok=True)
MEDIA = os.path.expanduser("~/Library/Application Support/Steam/steamapps/common/ProjectZomboid/"
                           "Project Zomboid.app/Contents/Java/media")
MX = os.path.join(MEDIA, "models_X")
ONLY = set(O["only"].split(",")) if O.get("only") else None

bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
scn.render.engine = "CYCLES"; scn.cycles.device = "CPU"; scn.cycles.samples = 48; scn.cycles.use_denoising = True
scn.render.film_transparent = True
scn.view_settings.view_transform = "Standard"; scn.view_settings.look = "None"
scn.render.image_settings.file_format = "PNG"; scn.render.image_settings.color_mode = "RGBA"
scn.render.resolution_percentage = 100

world = bpy.data.worlds.new("w"); scn.world = world
bg = world.node_tree.nodes.get("Background") or world.node_tree.nodes.new("ShaderNodeBackground")
bg.inputs["Color"].default_value = (0.48, 0.48, 0.48, 1.0)

cam_d = bpy.data.cameras.new("cam"); cam_d.type = "ORTHO"
cam = bpy.data.objects.new("cam", cam_d); scn.collection.objects.link(cam); scn.camera = cam
sun_d = bpy.data.lights.new("sun", "SUN"); sun_d.energy = 2.4; sun_d.angle = math.radians(20)
sun = bpy.data.objects.new("sun", sun_d); scn.collection.objects.link(sun)


def hexc(h, a=1.0):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c) + (a,)


def clear():
    for o in list(scn.objects):
        if o.type == "MESH":
            bpy.data.objects.remove(o, do_unlink=True)


def img_load(p):
    im = bpy.data.images.load(p, check_existing=True); im.colorspace_settings.name = "sRGB"; return im


def mat_tex(name, img, back=None, clip=True, coords=None, darken=1.0):
    """Diffuse seule (pas de reflet), texture, alpha tout ou rien ; back : couleur du revers (côté chair)."""
    m = bpy.data.materials.new(name); nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img; tex.interpolation = "Linear"
    if coords == "box":
        tc = nt.nodes.new("ShaderNodeTexCoord"); tex.projection = "BOX"; tex.projection_blend = 0.1
        nt.links.new(tc.outputs["Generated"], tex.inputs["Vector"])
    dif = nt.nodes.new("ShaderNodeBsdfDiffuse")
    col = tex.outputs["Color"]
    if darken != 1.0:
        mm = nt.nodes.new("ShaderNodeMix"); mm.data_type = "RGBA"; mm.blend_type = "MULTIPLY"
        mm.inputs["Factor"].default_value = 1.0; mm.inputs[7].default_value = (darken, darken, darken, 1)
        nt.links.new(col, mm.inputs[6]); col = mm.outputs[2]
    if back is not None:
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"
        mx.inputs[7].default_value = back
        nt.links.new(geo.outputs["Backfacing"], mx.inputs["Factor"]); nt.links.new(col, mx.inputs[6])
        col = mx.outputs[2]
    nt.links.new(col, dif.inputs["Color"])
    if clip:
        tr = nt.nodes.new("ShaderNodeBsdfTransparent"); mix = nt.nodes.new("ShaderNodeMixShader")
        gt = nt.nodes.new("ShaderNodeMath"); gt.operation = "GREATER_THAN"; gt.inputs[1].default_value = 0.5
        nt.links.new(tex.outputs["Alpha"], gt.inputs[0]); nt.links.new(gt.outputs[0], mix.inputs["Fac"])
        nt.links.new(tr.outputs[0], mix.inputs[1]); nt.links.new(dif.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs["Surface"])
    else:
        nt.links.new(dif.outputs[0], out.inputs["Surface"])
    return m


def mat_col(name, rgba):
    m = bpy.data.materials.new(name); nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); dif = nt.nodes.new("ShaderNodeBsdfDiffuse")
    dif.inputs["Color"].default_value = rgba; nt.links.new(dif.outputs[0], out.inputs["Surface"])
    return m


def link(me, name, mat):
    ob = bpy.data.objects.new(name, me); scn.collection.objects.link(ob)
    if mat:
        me.materials.append(mat)
    return ob


def grid(n=48, size=1.0):
    vs, fs, uv = [], [], []
    for j in range(n + 1):
        for i in range(n + 1):
            vs.append(((i / n - 0.5) * size, (j / n - 0.5) * size, 0.0))
    for j in range(n):
        for i in range(n):
            a = j * (n + 1) + i
            fs.append((a, a + 1, a + n + 2, a + n + 1))
    me = bpy.data.meshes.new("grid"); me.from_pydata(vs, [], fs); me.update()
    uvl = me.uv_layers.new(name="uv")
    for p in me.polygons:
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uvl.data[li].uv = (co.x / size + 0.5, co.y / size + 0.5)
    for p in me.polygons:
        p.use_smooth = True
    return me


# ------------------------------------------------------------------------------------------------ objets
SKIN_BACK = {"fresh": hexc("#7e4a43"), "wet": hexc("#4f4438"), "tanned": hexc("#80705b")}


def hide(state):
    me = grid(48)
    for v in me.vertices:
        x, y = v.co.x, v.co.y
        v.co.z = 0.045 * math.sin(6.0 * x + 1.0) * math.cos(4.0 * y) + 0.02 * math.sin(11 * y + 2 * x)
    if state == "fresh":
        # coin avant droit retourné d'un bloc (on voit le côté chair)
        n = Vector((1, -1, 0)).normalized(); t = Vector((1, 1, 0)).normalized(); c = 0.20
        p0 = n * c + Vector((0, 0, 0.01))
        for sg in (1, -1):                               # le sens qui relève le rabat
            R = Matrix.Rotation(math.radians(140 * sg), 3, t)
            if (R @ (n * 0.2)).z > 0:
                break
        for v in me.vertices:
            if v.co.dot(n) > c:
                v.co = p0 + R @ (v.co - p0)
    elif state == "wet":
        # pliée en deux le long de x = 0.02 : moitié droite rabattue par-dessus
        R = Matrix.Rotation(math.radians(-166), 3, "Y"); p0 = Vector((0.02, 0, 0.012))
        for v in me.vertices:
            if v.co.x > 0.02:
                v.co = p0 + R @ (v.co - p0)
    else:
        # roulée : x < -0.05 s'enroule (spirale), le reste reste à plat
        x0 = -0.05
        for v in me.vertices:
            if v.co.x < x0:
                s = x0 - v.co.x
                r = 0.11 - 0.012 * s / 0.3
                ang = s / r
                v.co = Vector((x0 - r * math.sin(ang), v.co.y, r * (1 - math.cos(ang)) + 0.004 * ang))
    ob = link(me, "hide", mat_tex("hide", img_load(os.path.join(WORK, "hide_%s_%s.png" % (V, state))),
                                  back=SKIN_BACK[state], darken=0.95 if state != "wet" else 1.0))
    mods = ob.modifiers.new("solid", "SOLIDIFY"); mods.thickness = 0.008
    ob.rotation_euler = (0, 0, math.radians(-20))
    if state == "tanned":
        for yc in (-0.17, 0.17):
            bpy.ops.mesh.primitive_torus_add(major_radius=0.125, minor_radius=0.011, location=(x0 - 0.0, yc, 0.11),
                                             rotation=(math.radians(90), 0, 0))
            t = bpy.context.object; t.data.materials.append(mat_col("cord", hexc("#7c6a4c")))
            t.location = Matrix.Rotation(math.radians(-20), 4, "Z") @ Vector((x0 - 0.01, yc, 0.11))
            t.rotation_euler = (math.radians(90), 0, math.radians(-20))


BRAIN = {"A": ("#ad9391", "#4a3234", "#8e8a6c"), "B": ("#8c787a", "#3a2630", "#77745a"),
         "C": ("#b0968a", "#4e3530", "#999068")}


def brain():
    """Cerveau de zombie : deux hémisphères et le cervelet ; circonvolutions = bandes ondulées très tordues
    (Wave Texture), sillons sombres, plaques de pourriture."""
    base, sulc, rot = BRAIN[V]
    m = bpy.data.materials.new("brain"); nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); dif = nt.nodes.new("ShaderNodeBsdfDiffuse")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    # sillons : bords de cellules de Voronoï sur des coordonnées tordues (circonvolutions)
    nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 2.5; nz.inputs["Detail"].default_value = 1.0
    nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    mv = nt.nodes.new("ShaderNodeMix"); mv.data_type = "VECTOR"; mv.inputs["Factor"].default_value = 0.55
    nt.links.new(tc.outputs["Object"], mv.inputs[4]); nt.links.new(nz.outputs["Color"], mv.inputs[5])
    vo = nt.nodes.new("ShaderNodeTexVoronoi"); vo.feature = "DISTANCE_TO_EDGE"; vo.inputs["Scale"].default_value = 2.1
    nt.links.new(mv.outputs[1], vo.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    e0, e1 = ramp.color_ramp.elements
    e0.position = 0.035; e0.color = hexc(sulc); e1.position = 0.11; e1.color = hexc(base)
    nt.links.new(vo.outputs["Distance"], ramp.inputs["Fac"])
    nz2 = nt.nodes.new("ShaderNodeTexNoise"); nz2.inputs["Scale"].default_value = 3.0
    nt.links.new(tc.outputs["Object"], nz2.inputs["Vector"])
    r2 = nt.nodes.new("ShaderNodeMapRange"); r2.inputs["From Min"].default_value = 0.62; r2.inputs["From Max"].default_value = 0.85
    nt.links.new(nz2.outputs["Fac"], r2.inputs["Value"])
    mc = nt.nodes.new("ShaderNodeMix"); mc.data_type = "RGBA"; mc.inputs[7].default_value = hexc(rot)
    nt.links.new(r2.outputs["Result"], mc.inputs["Factor"]); nt.links.new(ramp.outputs["Color"], mc.inputs[6])
    nt.links.new(mc.outputs[2], dif.inputs["Color"]); nt.links.new(dif.outputs[0], out.inputs["Surface"])
    tex = bpy.data.textures.new("gyri", "VORONOI"); tex.noise_scale = 0.13
    tex.weight_1 = -1.0; tex.weight_2 = 1.0; tex.noise_intensity = 1.0           # F2 - F1 : bosses et sillons
    for loc, sc in (((0.15, 0.02, 0), (0.165, 0.37, 0.19)), ((-0.15, 0.02, 0), (0.165, 0.37, 0.19)),
                    ((0, -0.30, -0.07), (0.24, 0.12, 0.10))):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=40, location=loc)
        o = bpy.context.object; o.scale = sc
        bpy.ops.object.shade_smooth()
        d = o.modifiers.new("d", "DISPLACE"); d.texture = tex; d.strength = 0.022; d.texture_coords = "GLOBAL"
        d.mid_level = 0.3
        o.data.materials.append(m)


anim = X.parse_anim(os.path.join(MEDIA, "anims_X", "Bob", "Bob_Idle.x"))


def to_bl(v):
    x, y, z = v
    return (-x, -z, y)


def game_mesh(path, img, worlds=None, attach=None):
    r = X.parse(path); m = r["meshes"][0]
    if attach:
        vs = [X.xform(v, worlds[attach]) for v in m["verts"]]
    else:
        W = X.posed_worlds(r, anim); vs = X.skin(m, W)
    me = bpy.data.meshes.new("gm"); me.from_pydata([to_bl(v) for v in vs], [], [list(f) for f in m["faces"]]); me.update()
    uvl = me.uv_layers.new(name="uv")
    for p in me.polygons:
        p.use_smooth = True
        for li in p.loop_indices:
            vi = me.loops[li].vertex_index; uvl.data[li].uv = (m["uv"][vi][0], 1 - m["uv"][vi][1])
    return link(me, os.path.basename(path), mat_tex("gm", img_load(img)))


def body_worlds():
    r = X.parse(os.path.join(MX, "Skinned", "MaleBody.x"))
    return X.posed_worlds(r, anim)


def mask(state):
    W = body_worlds()
    game_mesh(os.path.join(MX, "Static", "Clothes", "M_HockeyMask.x"),
              os.path.join(ROOT, V, "textures", "Deadhide_Mask_%s.png" % state), W, "Bip01_Head")


def poncho(state):
    game_mesh(os.path.join(MX, "Skinned", "Clothes", "Bob_Poncho.x"),
              os.path.join(ROOT, V, "textures", "Deadhide_Poncho_%s.png" % state))


def box(name, size, loc, mat, bevel=0.01):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.object; o.name = name; o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 2
    o.data.materials.append(mat)
    return o


def ledger():
    cover = mat_tex("cover", img_load(os.path.join(WORK, "ledger_%s.png" % V)), clip=False, coords="box")
    pages = bpy.data.materials.new("pages"); nt = pages.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); dif = nt.nodes.new("ShaderNodeBsdfDiffuse")
    wv = nt.nodes.new("ShaderNodeTexWave"); wv.wave_type = "BANDS"; wv.bands_direction = "Z"
    wv.inputs["Scale"].default_value = 40; wv.inputs["Distortion"].default_value = 2
    rp = nt.nodes.new("ShaderNodeValToRGB"); rp.color_ramp.elements[0].color = hexc("#a39c88")
    rp.color_ramp.elements[1].color = hexc("#cfc8b4")
    nt.links.new(wv.outputs["Fac"], rp.inputs["Fac"]); nt.links.new(rp.outputs["Color"], dif.inputs["Color"])
    nt.links.new(dif.outputs[0], out.inputs["Surface"])
    W, Hh, T = 0.62, 0.86, 0.15
    box("back", (W, Hh, 0.022), (0, 0, 0.011), cover)
    box("front", (W, Hh, 0.022), (0, 0, T - 0.011), cover)
    box("spine", (0.03, Hh, T), (-W / 2 + 0.015, 0, T / 2), cover, 0.012)
    box("block", (W - 0.05, Hh - 0.04, T - 0.04), (0.012, 0, T / 2), pages, 0.004)
    # lanière de cuir qui ferme le registre
    box("strap", (W + 0.012, 0.05, T + 0.012), (0, -0.12, T / 2), mat_col("strap", hexc("#3a2e24")), 0.005)
    for o in scn.objects:
        if o.type == "MESH":
            o.rotation_euler = (0, 0, math.radians(8))


def frame_and_hide(patch):
    wood = mat_col("wood", hexc("#5f4b37"))
    for (loc, rot, L) in (((-0.5, 0, 0), (0, 0, 0), 1.25), ((0.5, 0, 0), (0, 0, 0), 1.25),
                          ((0, 0, 0.5), (0, math.radians(90), 0), 1.25), ((0, 0, -0.5), (0, math.radians(90), 0), 1.25)):
        bpy.ops.mesh.primitive_cylinder_add(radius=0.035, depth=L, location=loc, rotation=rot)
        bpy.context.object.data.materials.append(wood)
    me = grid(32, 1.02)
    for v in me.vertices:
        v.co = Vector((v.co.x, 0.0 + 0.01 * math.sin(9 * v.co.x) * math.cos(7 * v.co.y), v.co.y))
    st = "tanned"
    o = link(me, "hide", mat_tex("hide", img_load(os.path.join(WORK, "profhide_%s.png" % V))))  # deux faces texturées
    cord = mat_col("cord", hexc("#8a7a5c"))
    for a in range(8):
        ang = a * math.pi / 4 + math.pi / 8
        p0 = Vector((0.36 * math.cos(ang), 0, 0.33 * math.sin(ang)))
        p1 = Vector((max(-0.5, min(0.5, 0.75 * math.cos(ang))), 0, max(-0.5, min(0.5, 0.75 * math.sin(ang)))))
        d = p1 - p0
        bpy.ops.mesh.primitive_cylinder_add(radius=0.008, depth=d.length, location=(p0 + p1) / 2)
        c = bpy.context.object; c.rotation_euler = d.to_track_quat("Z", "Y").to_euler(); c.data.materials.append(cord)


def knife():
    steel = mat_col("steel", hexc("#8e8f8a")); handle = mat_col("handle", hexc("#3c2e22"))
    b = box("blade", (0.42, 0.012, 0.10), (0.12, 0.08, -0.22), steel, 0.004)
    h = box("handle", (0.26, 0.04, 0.07), (-0.22, 0.08, -0.22), handle, 0.012)
    for o in (b, h):
        o.rotation_euler = (0, math.radians(30), 0)
        o.location = Matrix.Rotation(math.radians(30), 4, "Y") @ o.location + Vector((0.1, 0, -0.05))


def profession():
    if V == "A":
        mask("Tanned")
    else:
        frame_and_hide(V == "C")
        if V == "B":
            knife()


# ------------------------------------------------------------------------------------------------ caméra
def fit_and_render(name, az, el, size, margin=1.06):
    dg = bpy.context.evaluated_depsgraph_get()
    azr, elr = math.radians(az), math.radians(el)
    fwd = Vector((-math.cos(elr) * math.sin(azr), math.cos(elr) * math.cos(azr), -math.sin(elr)))  # vers la scène
    rot = fwd.to_track_quat("-Z", "Y")
    right = rot @ Vector((1, 0, 0)); up = rot @ Vector((0, 1, 0))
    pts = []
    for o in scn.objects:
        if o.type != "MESH":
            continue
        e = o.evaluated_get(dg); me = e.to_mesh()
        pts += [e.matrix_world @ v.co for v in me.vertices]
        e.to_mesh_clear()
    xs = [p.dot(right) for p in pts]; ys = [p.dot(up) for p in pts]; zs = [p.dot(fwd) for p in pts]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    ext = max(max(xs) - min(xs), max(ys) - min(ys)) * margin
    center = right * cx + up * cy + fwd * ((min(zs) + max(zs)) / 2)
    cam.location = center - fwd * 10
    cam.rotation_euler = rot.to_euler()
    cam_d.ortho_scale = ext
    sun.rotation_euler = (rot @ Matrix.Rotation(math.radians(-38), 3, "X").to_quaternion()
                          @ Matrix.Rotation(math.radians(-32), 3, "Y").to_quaternion()).to_euler()
    scn.render.resolution_x = scn.render.resolution_y = size
    scn.render.filepath = os.path.join(RAW, "%s_%s.png" % (V, name))
    bpy.ops.render.render(write_still=True)
    print("ICONE", scn.render.filepath)


JOBS = [
    ("ZombieHide", lambda: hide("fresh"), 15, 55, 128),
    ("ZombieHide_TanWet", lambda: hide("wet"), 15, 50, 128),
    ("ZombieHide_Tan", lambda: hide("tanned"), 15, 42, 128),
    ("ZombieBrain", brain, 245, 28, 128),
    ("FreshHideMask", lambda: mask("Fresh"), 160, 12, 128),
    ("FreshHidePoncho", lambda: poncho("Fresh"), 165, 12, 128),
    ("HideMask", lambda: mask("Tanned"), 160, 12, 128),
    ("HidePoncho", lambda: poncho("Tanned"), 165, 12, 128),
    ("TannersLedger", ledger, 25, 50, 128),
    ("profession", profession, 180 if V != "A" else 172, 4, 256),
]
for name, fn, az, el, size in JOBS:
    if ONLY and name not in ONLY:
        continue
    size = 256                                      # rendu 256 px, réduit ensuite par pixelize.py
    clear()
    fn()
    fit_and_render(name, az, el, size)
