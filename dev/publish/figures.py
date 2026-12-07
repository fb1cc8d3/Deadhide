"""Deadhide (images de publication) : scène Blender de personnages du jeu posés, rendue sans fenêtre.

  blender -b --factory-startup -P figures.py -- <scene.json>

Le fichier JSON décrit la scène (tout est relu, rien n'est copié dans le mod) :
  out, size [w, h], samples, light ("game" | "dusk" | "vhs" | "sketch"), shadow_catcher (bool), freestyle (bool),
  grey (bool : textures en niveaux de gris, pour les croquis), world [r, g, b] (fond, film transparent sinon),
  camera : {"type": "iso", "ppu": <px par unité>, "target": [x, y, z], "az": 135, "el": 30}
         | {"type": "persp", "loc": [x, y, z], "look": [x, y, z] (unités du modèle), "lens": 50, "dof": <distance>,
            "fstop": 2.8}, lights (light "vhs") : [{"type": "area", "loc", "look" (unités du modèle), "energy", "size",
            "color"} | {"type": "sun", "rot" [degrés], "energy", "angle", "color"}], ambient [r, g, b],
  figures : liste de {"kind": "zombie" | "wearer", "x", "y" (en cases du jeu), "face" (degrés : 0 = vers le bas à
  droite de l'écran, -90 = bas à gauche, 90 = haut à droite, 180 = haut à gauche), "anim" ("Zombie/Zombie_Walk.x"),
  "key" (n° de clé), "skin", "shirt", "shirt_tint", "trousers", "hair", "hair_col", "mask", "poncho", "hood"}.
  "lie": true couche le corps (cadavre).

Personnages : MaleBody.x du jeu posé par une animation du jeu (skinning numpy de xfile.py), couches de texture du
corps comme le jeu (peau, T-shirt, bottes), pantalon Bob_Trousers.x, cheveux, et pour le tanneur : le masque
M_HockeyMask.x attaché à Bip01_Head et le poncho Bob_Poncho.x / Bob_PonchoDOWN.x avec les textures de la version A
(deadhide-visuals/A/textures). Échelle : une case = T unités du modèle (T = 0.54 : un personnage mesure 1,19 largeur
de case à l'écran, comme dans le jeu, style-pz.md § 7). Caméra « iso » : orthographique, 30° vers le bas, 45° de
côté ; le point (x, y) en cases tombe sur la grille des tuiles du jeu (voir Grid dans v1.swift)."""
import json, math, os, sys
import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True  # Blender ne passe pas -B
sys.path.insert(0, HERE)
import xfile as X  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SPEC = json.load(open(argv[0]))
MEDIA = os.path.expanduser("~/Library/Application Support/Steam/steamapps/common/ProjectZomboid/"
                           "Project Zomboid.app/Contents/Java/media")
MX = os.path.join(MEDIA, "models_X")
TX = os.path.join(MEDIA, "textures")
AN = os.path.join(MEDIA, "anims_X")
T = 0.54                     # une case du jeu, en unités du modèle
GREY = bool(SPEC.get("grey"))

bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
scn.render.engine = "CYCLES"
scn.cycles.device = "CPU"
scn.cycles.samples = int(SPEC.get("samples", 64))
scn.cycles.use_denoising = True
W_, H_ = SPEC.get("size", [1280, 400])
scn.render.resolution_x, scn.render.resolution_y = W_, H_
scn.render.resolution_percentage = 100
scn.render.film_transparent = "world" not in SPEC
scn.view_settings.view_transform = "Standard"
scn.view_settings.look = "None"
scn.render.image_settings.file_format = "PNG"
scn.render.image_settings.color_mode = "RGBA"


def to_bl(v):
    x, y, z = v
    return (-x, -z, y)


_img_cache = {}


def read_px(path):
    if path in _img_cache:
        return _img_cache[path].copy()
    img = bpy.data.images.load(path, check_existing=False)
    w, h = img.size
    a = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(a)
    bpy.data.images.remove(img)
    arr = np.flipud(a.reshape(h, w, 4)) * 255.0
    _img_cache[path] = arr
    return arr.copy()


def image_from_array(arr, name):
    if GREY:
        l = arr[..., 0] * 0.2126 + arr[..., 1] * 0.7152 + arr[..., 2] * 0.0722
        arr = arr.copy(); arr[..., 0] = arr[..., 1] = arr[..., 2] = l
    h, w = arr.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.colorspace_settings.name = "sRGB"
    img.pixels.foreach_set((np.flipud(arr).astype(np.float32) / 255.0).ravel())
    img.pack()
    return img


def material(name, img):
    m = bpy.data.materials.new(name)
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img; tex.interpolation = "Linear"
    dif = nt.nodes.new("ShaderNodeBsdfDiffuse"); dif.inputs["Roughness"].default_value = 1.0
    nt.links.new(tex.outputs["Color"], dif.inputs["Color"])
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix = nt.nodes.new("ShaderNodeMixShader")
    gt = nt.nodes.new("ShaderNodeMath"); gt.operation = "GREATER_THAN"; gt.inputs[1].default_value = 0.5
    nt.links.new(tex.outputs["Alpha"], gt.inputs[0])
    nt.links.new(gt.outputs[0], mix.inputs["Fac"])
    nt.links.new(tr.outputs[0], mix.inputs[1]); nt.links.new(dif.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    return m


_parsed = {}


def parsed(path):
    if path not in _parsed:
        _parsed[path] = X.parse(path)
    return _parsed[path]


_anims = {}


def anim(name, key):
    k = (name, key)
    if k not in _anims:
        _anims[k] = X.parse_anim(os.path.join(AN, name), key)
    return _anims[k]


def build(name, mesh, verts, img, offset=0.0, xf=None, coll=None):
    vb = [to_bl(v) for v in verts]
    if xf:
        vb = [xf(v) for v in vb]
    me = bpy.data.meshes.new(name)
    me.from_pydata(vb, [], [list(f) for f in mesh["faces"]])
    me.update()
    uvl = me.uv_layers.new(name="uv")
    uv = mesh["uv"]
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            uvl.data[li].uv = (uv[vi][0], 1.0 - uv[vi][1])
    if mesh.get("normals") and mesh.get("nfaces"):
        agree = 0
        nrm = [to_bl(n) for n in mesh["normals"]]
        for poly, nf in zip(me.polygons, mesh["nfaces"]):
            fn = [sum(nrm[i][k] for i in nf) for k in range(3)]
            if xf:   # la rotation de la figure tourne aussi les normales : comparer sans translation
                o = xf((0.0, 0.0, 0.0)); q = xf(tuple(fn)); fn = [q[i] - o[i] for i in range(3)]
            agree += 1 if sum(a * b for a, b in zip(poly.normal, fn)) > 0 else -1
        if agree < 0:
            for poly in me.polygons:
                poly.flip()
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    scn.collection.objects.link(ob)
    me.materials.append(material(name + "_mat", img))
    if offset:
        me.update()
        for v in me.vertices:
            v.co += v.normal * offset
    return ob


_tex_cache = {}


def body_texture(skin, shirt, tint, zombie):
    key = (skin, shirt, tuple(tint or ()), zombie)
    if key in _tex_cache:
        return _tex_cache[key]
    base = read_px(os.path.join(TX, "Body", skin + ".png"))
    layers = []
    if shirt:
        layers.append((os.path.join(TX, "Clothes", "Shirt_Tshirt_Textures", shirt + ".png"), tint))
    layers.append((os.path.join(TX, "Clothes", "Shoes_Socks_Textres", "ArmyBoots.png"), None))
    for p, tn in layers:
        lay = read_px(p)
        if tn:
            lay[..., :3] *= np.array(tn, np.float32)
        a = lay[..., 3:4] / 255.0
        base[..., :3] = lay[..., :3] * a + base[..., :3] * (1 - a)
        base[..., 3] = np.maximum(base[..., 3], lay[..., 3])
    img = image_from_array(base, "body_%d" % len(_tex_cache))
    _tex_cache[key] = img
    return img


def figure(i, f):
    zombie = f.get("kind", "zombie") == "zombie"
    an = anim(f.get("anim", "Bob/Bob_Idle.x"), int(f.get("key", 0)))
    body = parsed(os.path.join(MX, "Skinned", "MaleBody.x"))
    Wb = X.posed_worlds(body, an)
    bm = body["meshes"][0]
    bv = X.skin(bm, Wb)
    pts = np.array([to_bl(v) for v in bv])
    lie = bool(f.get("lie"))
    # recentrage : milieu des hanches au-dessus du point (x, y), pieds au sol
    pel = to_bl(X.xform((0, 0, 0), Wb["Bip01_Pelvis"])) if "Bip01_Pelvis" in Wb else tuple(pts.mean(0))
    cx, cy = (pts[:, 0].mean(), pts[:, 1].mean()) if lie else (pel[0], pel[1])
    z0 = pts[:, 2].min()
    ang = math.radians(float(f.get("face", 0)))
    ca, sa = math.cos(ang), math.sin(ang)
    wx, wy = float(f.get("x", 0)) * T, float(f.get("y", 0)) * T
    lift = float(f.get("lift", 0.0))

    def xf(v):
        x, y, z = v[0] - cx, v[1] - cy, v[2] - z0 + lift
        return (x * ca - y * sa + wx, x * sa + y * ca + wy, z)

    tag = "f%d" % i
    skin = f.get("skin", "M_ZedBody01_level2" if zombie else "MaleBody02a")
    build(tag + "_body", bm, bv, body_texture(skin, f.get("shirt", "Tshirt_White"),
                                             f.get("shirt_tint", [0.42, 0.45, 0.40]), zombie), xf=xf)
    tr = parsed(os.path.join(MX, "Skinned", "Clothes", "Bob_Trousers.x"))
    tm = tr["meshes"][0]
    tv = X.skin(tm, X.posed_worlds(tr, an))
    trp = os.path.join(TX, "Clothes", "Trousers_Mesh", f.get("trousers", "TrousersMesh_Denim") + ".png")
    tarr = read_px(trp)
    if f.get("trousers_tint"):
        tarr[..., :3] *= np.array(f["trousers_tint"], np.float32)
    build(tag + "_trousers", tm, tv, image_from_array(tarr, tag + "_trt"), offset=0.001, xf=xf)
    hood = f.get("hood", "up")
    if not zombie:
        pon = parsed(os.path.join(MX, "Skinned", "Clothes", "Bob_Poncho.x" if hood == "up" else "Bob_PonchoDOWN.x"))
        pm = pon["meshes"][0]
        pv = X.skin(pm, X.posed_worlds(pon, an))
        build(tag + "_poncho", pm, pv, image_from_array(read_px(f["poncho"]), tag + "_pt"), offset=0.002, xf=xf)
        mk = parsed(os.path.join(MX, "Static", "Clothes", "M_HockeyMask.x"))["meshes"][0]
        mv = [X.xform(v, Wb["Bip01_Head"]) for v in mk["verts"]]
        build(tag + "_mask", mk, mv, image_from_array(read_px(f["mask"]), tag + "_mt"), xf=xf)
    if zombie or hood == "down":
        hname = f.get("hair", "Bob_Hair_CrewCut")
        if hname:
            ha = parsed(os.path.join(MX, "Skinned", "Hair", hname + ".x"))
            hm = ha["meshes"][0]
            hv = X.skin(hm, X.posed_worlds(ha, an))
            hair = read_px(os.path.join(TX, "F_Hair_White.png"))
            hair[..., :3] *= np.array(f.get("hair_col", [0.40, 0.31, 0.24]), np.float32)
            build(tag + "_hair", hm, hv, image_from_array(hair, tag + "_ht"), offset=0.001, xf=xf)
    if lie:
        # corps couché : la pose « couché sur le dos » du jeu est déjà au sol ; rien à faire de plus
        pass


for i, f in enumerate(SPEC["figures"]):
    figure(i, f)

# ------------------------------------------------------------------ sol (attrape-ombres) et caméra
if SPEC.get("shadow_catcher", True):
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0))
    pl = bpy.context.active_object
    pl.is_shadow_catcher = True
    m = bpy.data.materials.new("ground"); pl.data.materials.append(m)

cam_s = SPEC["camera"]
cam_d = bpy.data.cameras.new("cam")
cam = bpy.data.objects.new("cam", cam_d); scn.collection.objects.link(cam)
if cam_s.get("type", "iso") == "iso":
    tx, ty, tz = cam_s.get("target", [0, 0, 0])
    tx *= T; ty *= T
    az = math.radians(cam_s.get("az", 135)); el = math.radians(cam_s.get("el", 30)); dist = 20.0
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = max(W_, H_) / float(cam_s["ppu"])
    cam_d.clip_end = 100
    cx = tx + dist * math.cos(el) * math.sin(az)
    cy = ty - dist * math.cos(el) * math.cos(az)
    cz = tz + dist * math.sin(el)
    cam.location = (cx, cy, cz)
    cam.rotation_euler = (Vector((tx, ty, tz)) - Vector((cx, cy, cz))).to_track_quat("-Z", "Y").to_euler()
else:
    cam_d.type = "PERSP"; cam_d.lens = float(cam_s.get("lens", 50))
    loc = Vector(cam_s["loc"]); look = Vector(cam_s["look"])        # en unités du modèle
    cam.location = loc
    cam.rotation_euler = (look - loc).to_track_quat("-Z", "Y").to_euler()
    if cam_s.get("dof"):
        cam_d.dof.use_dof = True
        cam_d.dof.focus_distance = float(cam_s["dof"])
        cam_d.dof.aperture_fstop = float(cam_s.get("fstop", 2.8))
scn.camera = cam



def sun(name, energy, rot, angle=25, color=(1, 1, 1), shadow=True):
    d = bpy.data.lights.new(name, "SUN"); d.energy = energy; d.angle = math.radians(angle); d.color = color
    d.use_shadow = shadow
    o = bpy.data.objects.new(name, d); scn.collection.objects.link(o); o.rotation_euler = rot
    return o


def area(name, energy, loc, look, size=1.0, color=(1, 1, 1)):
    d = bpy.data.lights.new(name, "AREA"); d.energy = energy; d.size = size; d.color = color
    o = bpy.data.objects.new(name, d); scn.collection.objects.link(o)
    o.location = Vector(loc)
    o.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o


world = bpy.data.worlds.new("w"); scn.world = world
bg = world.node_tree.nodes.get("Background") or world.node_tree.nodes.new("ShaderNodeBackground")
light = SPEC.get("light", "game")
AZ = math.radians(135)
if light == "game":
    # comme scene_worn.py : soleil en haut à gauche de l'image + ambiance grise, aucun reflet ; l'ombre portée vient
    # d'un soleil presque vertical et diffus (le jeu pose une ombre ronde sous les pieds, pas une longue ombre)
    sun("sun", 1.4, (math.radians(35), 0, AZ + math.radians(-35)), shadow=False)
    sun("top", 1.6, (math.radians(14), 0, AZ + math.radians(-35)), angle=35)
    sun("fill", 0.4, (math.radians(70), 0, AZ + math.radians(150)), angle=60, shadow=False)
    bg.inputs["Color"].default_value = (0.50, 0.50, 0.50, 1.0)
elif light == "dusk":
    sun("sun", 1.3, (math.radians(62), 0, AZ + math.radians(-60)), color=(1.0, 0.86, 0.70))
    sun("fill", 0.5, (math.radians(70), 0, AZ + math.radians(150)), angle=60, color=(0.70, 0.78, 1.0))
    bg.inputs["Color"].default_value = (0.36, 0.38, 0.44, 1.0)
elif light == "sketch":
    sun("sun", 2.0, (math.radians(40), 0, AZ + math.radians(-35)))
    bg.inputs["Color"].default_value = (0.75, 0.75, 0.75, 1.0)
elif light == "vhs":
    for L in SPEC.get("lights", []):
        if L["type"] == "area":
            area(L["name"], L["energy"], L["loc"], L["look"], L.get("size", 1.0), tuple(L.get("color", (1, 1, 1))))
        else:
            sun(L["name"], L["energy"], tuple(math.radians(a) for a in L["rot"]), L.get("angle", 10),
                tuple(L.get("color", (1, 1, 1))))
    c = SPEC.get("ambient", [0.02, 0.02, 0.025])
    bg.inputs["Color"].default_value = (c[0], c[1], c[2], 1.0)
if "world" in SPEC:
    c = SPEC["world"]
    # fond visible à la caméra seulement (la lumière d'ambiance reste celle du réglage)
    nt = world.node_tree
    lp = nt.nodes.new("ShaderNodeLightPath")
    bg2 = nt.nodes.new("ShaderNodeBackground"); bg2.inputs["Color"].default_value = (c[0], c[1], c[2], 1.0)
    mix = nt.nodes.new("ShaderNodeMixShader")
    out = [n for n in nt.nodes if n.type == "OUTPUT_WORLD"][0]
    nt.links.new(lp.outputs["Is Camera Ray"], mix.inputs["Fac"])
    nt.links.new(bg.outputs[0], mix.inputs[1]); nt.links.new(bg2.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])

if SPEC.get("freestyle"):
    scn.render.use_freestyle = True
    scn.render.line_thickness_mode = "ABSOLUTE"
    scn.render.line_thickness = float(SPEC.get("line", 1.6))
    vl = scn.view_layers[0]
    vl.use_freestyle = True
    fs = vl.freestyle_settings
    ls = fs.linesets[0] if fs.linesets else fs.linesets.new("ls")
    ls.select_by_visibility = True
    ls.select_silhouette = True; ls.select_border = True; ls.select_crease = True
    fs.crease_angle = math.radians(float(SPEC.get("crease", 140)))
    if ls.linestyle is None:
        ls.linestyle = bpy.data.linestyles.new("ink")
    ls.linestyle.color = (0.10, 0.07, 0.05)
    ls.linestyle.thickness = float(SPEC.get("line", 1.6))

scn.render.filepath = SPEC["out"]
bpy.ops.render.render(write_still=True)
if SPEC.get("blend"):
    bpy.ops.wm.save_as_mainfile(filepath=SPEC["blend"], compress=True)
print("RENDU", SPEC["out"])
