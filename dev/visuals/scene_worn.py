"""Deadhide : rendu du masque et du poncho PORTÉS par un personnage du jeu (Blender, sans fenêtre).

  blender -b --factory-startup -P scene_worn.py -- --mask=<png> --poncho=<png> --out=<png> [options]

Options :
  --view=front|back          vue de trois-quarts avant (défaut) ou arrière
  --hood=up|down             capuche relevée (bob_poncho) ou baissée (bob_ponchodown)
  --size=480x640             taille du rendu ; --samples=48
  --blend=<fichier.blend>    enregistre aussi la scène
  --bake=<dossier>           cuit l'occlusion ambiante du poncho et du masque (ao_poncho_<hood>.png, ao_mask.png)
  --zombie=1                 zombie du jeu (M_ZedBody01_level2), sans masque ni poncho : repère de comparaison
  --debug=1                  textures de contrôle (rouge = u, vert = v) à la place des vraies
  --target=0,0,0.55 --ortho=1.32   cadrage (point visé, largeur de la vue) ; tête : --target=0,0.02,0.9 --ortho=0.36

Personnage : MaleBody.x posé avec la première image de Bob_Idle.x (skinning fait ici, en numpy), jean
(bob_trousers + TrousersMesh_Denim), corps MaleBody02a + T-shirt + bottes (couches de texture du corps, comme le jeu).
Masque : M_HockeyMask.x (statique, attaché à Bip01_Head comme le dit Hat_HockeyMask_Hide.xml).
Les fichiers du jeu sont seulement lus pour le rendu ; rien n'est copié dans le mod.
Caméra : orthographique, 30° vers le bas, 45° de côté (style-pz.md § 7) ; même caméra et même lumière pour toutes
les versions. Lumière douce : soleil en haut à gauche + ambiance grise, aucun reflet (Diffuse BSDF seulement)."""
import math, os, sys
import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import xfile as X  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
O = dict((a[2:].split("=", 1) + [""])[:2] for a in argv if a.startswith("--"))
MEDIA = os.path.expanduser("~/Library/Application Support/Steam/steamapps/common/ProjectZomboid/"
                           "Project Zomboid.app/Contents/Java/media")
MX = os.path.join(MEDIA, "models_X")
TX = os.path.join(MEDIA, "textures")
W_, H_ = (int(x) for x in O.get("size", "480x640").split("x"))

# ------------------------------------------------------------------ scène vide
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
scn.render.engine = "CYCLES"
scn.cycles.device = "CPU"
scn.cycles.samples = int(O.get("samples", 48))
scn.cycles.use_denoising = True
scn.render.film_transparent = True
scn.render.resolution_x, scn.render.resolution_y = W_, H_
scn.render.resolution_percentage = 100
scn.view_settings.view_transform = "Standard"
scn.view_settings.look = "None"
scn.render.image_settings.file_format = "PNG"
scn.render.image_settings.color_mode = "RGBA"


def to_bl(v):
    """Repère .x (main gauche, y haut, avant +z) -> Blender (main droite, z haut, avant -y) : miroir + rotation."""
    x, y, z = v
    return (-x, -z, y)


def load_image(path, name=None):
    img = bpy.data.images.load(path, check_existing=False)
    img.name = name or os.path.basename(path)
    img.colorspace_settings.name = "sRGB"
    return img


def image_from_array(arr, name):
    """arr : (h, w, 4) 0..255, ligne 0 = haut."""
    h, w = arr.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.colorspace_settings.name = "sRGB"
    img.pixels.foreach_set((np.flipud(arr).astype(np.float32) / 255.0).ravel())
    img.pack()
    return img


def read_px(path):
    img = bpy.data.images.load(path, check_existing=False)
    w, h = img.size
    a = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(a)
    bpy.data.images.remove(img)
    return np.flipud(a.reshape(h, w, 4)) * 255.0


def material(name, img, clip=True):
    m = bpy.data.materials.new(name)
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img; tex.interpolation = "Linear"
    dif = nt.nodes.new("ShaderNodeBsdfDiffuse"); dif.inputs["Roughness"].default_value = 1.0
    nt.links.new(tex.outputs["Color"], dif.inputs["Color"])
    if clip:
        tr = nt.nodes.new("ShaderNodeBsdfTransparent")
        mix = nt.nodes.new("ShaderNodeMixShader")
        # alpha tout ou rien (comme le jeu, qui coupe l'alpha des vêtements)
        gt = nt.nodes.new("ShaderNodeMath"); gt.operation = "GREATER_THAN"; gt.inputs[1].default_value = 0.5
        nt.links.new(tex.outputs["Alpha"], gt.inputs[0])
        nt.links.new(gt.outputs[0], mix.inputs["Fac"])
        nt.links.new(tr.outputs[0], mix.inputs[1]); nt.links.new(dif.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs["Surface"])
    else:
        nt.links.new(dif.outputs[0], out.inputs["Surface"])
    return m


def build(name, mesh, verts, img, clip=True, offset=0.0):
    vb = [to_bl(v) for v in verts]
    me = bpy.data.meshes.new(name)
    me.from_pydata(vb, [], [list(f) for f in mesh["faces"]])
    me.update()
    uvl = me.uv_layers.new(name="uv")
    uv = mesh["uv"]
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            uvl.data[li].uv = (uv[vi][0], 1.0 - uv[vi][1])
    # orientation des faces : comparer aux normales du fichier
    if mesh.get("normals") and mesh.get("nfaces"):
        agree = 0
        nrm = [to_bl(n) for n in mesh["normals"]]
        for poly, nf in zip(me.polygons, mesh["nfaces"]):
            fn = [sum(nrm[i][k] for i in nf) for k in range(3)]
            agree += 1 if sum(a * b for a, b in zip(poly.normal, fn)) > 0 else -1
        if agree < 0:
            for poly in me.polygons:
                poly.flip()
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    scn.collection.objects.link(ob)
    me.materials.append(material(name + "_mat", img, clip))
    if offset:
        # léger gonflement le long des normales (évite que le corps traverse le vêtement)
        me.update()
        for v in me.vertices:
            v.co += v.normal * offset
    return ob


# ------------------------------------------------------------------ personnage posé
anim = X.parse_anim(os.path.join(MEDIA, "anims_X", "Bob", "Bob_Idle.x"))


def skinned(path):
    r = X.parse(path)
    W = X.posed_worlds(r, anim)
    m = r["meshes"][0]
    return m, X.skin(m, W), W


debug = O.get("debug") == "1"


def uvgrad(n=256):
    """Texture de contrôle : rouge = u, vert = v, lignes tous les 32 px."""
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    a = np.zeros((n, n, 4), np.float32)
    a[..., 0] = xx / n * 255; a[..., 1] = yy / n * 255; a[..., 2] = 60; a[..., 3] = 255
    g = ((xx % 32) < 2) | ((yy % 32) < 2)
    a[g, :3] = 20
    return a


def checker(n=256, cells=8, tint=(200, 120, 120)):
    yy, xx = np.mgrid[0:n, 0:n]
    c = ((yy * cells // n + xx * cells // n) % 2).astype(np.float32)
    a = np.zeros((n, n, 4), np.float32)
    for k in range(3):
        a[..., k] = 90 + c * (tint[k] - 90)
    a[..., 3] = 255
    return a


# corps : couches du jeu (peau, T-shirt, bottes) comme m_BaseTextures
body_m, body_v, worlds = skinned(os.path.join(MX, "Skinned", "MaleBody.x"))
zombie = O.get("zombie") == "1"
layers = [os.path.join(TX, "Body", "M_ZedBody01_level2.png" if zombie else "MaleBody02a.png"),
          os.path.join(TX, "Clothes", "Shirt_Tshirt_Textures", "Tshirt_White.png"),
          os.path.join(TX, "Clothes", "Shoes_Socks_Textres", "ArmyBoots.png")]
base = read_px(layers[0])
for p in layers[1:]:
    lay = read_px(p)
    if p.endswith("Tshirt_White.png"):
        lay[..., :3] *= np.array([0.42, 0.45, 0.40])   # T-shirt teint en vert olive terne
    a = lay[..., 3:4] / 255.0
    base[..., :3] = lay[..., :3] * a + base[..., :3] * (1 - a)
    base[..., 3] = np.maximum(base[..., 3], lay[..., 3])
# alpha du corps gardé : les pans de « robe » du maillage du corps sont transparents dans MaleBody02a
build("Body", body_m, body_v, image_from_array(base, "body_layers"), clip=True)

tr_m, tr_v, _ = skinned(os.path.join(MX, "Skinned", "Clothes", "Bob_Trousers.x"))
build("Trousers", tr_m, tr_v, load_image(os.path.join(TX, "Clothes", "Trousers_Mesh", "TrousersMesh_Denim.png")),
      offset=0.001)

hood = O.get("hood", "up")
pon_file = "Bob_Poncho.x" if hood == "up" else "Bob_PonchoDOWN.x"
po_m, po_v, _ = skinned(os.path.join(MX, "Skinned", "Clothes", pon_file))
pon_img = image_from_array(uvgrad(), "dbg_p") if debug else (None if zombie else load_image(O["poncho"], "poncho"))
ob_poncho = None if zombie else build("Poncho", po_m, po_v, pon_img, offset=0.002)

if hood == "down" or zombie:
    # capuche baissée : les cheveux se voient (capuche relevée : PonchoTarp.xml dit m_HatCategory = nohair)
    ha_m, ha_v, _ = skinned(os.path.join(MX, "Skinned", "Hair", "Bob_Hair_CrewCut.x"))
    hair = read_px(os.path.join(TX, "F_Hair_White.png"))        # le jeu teinte la texture blanche
    hair[..., :3] *= np.array([0.40, 0.31, 0.24])               # brun foncé
    build("Hair", ha_m, ha_v, image_from_array(hair, "hair"), offset=0.001)

mk = X.parse(os.path.join(MX, "Static", "Clothes", "M_HockeyMask.x"))["meshes"][0]
Wh = worlds["Bip01_Head"]
mk_v = [X.xform(v, Wh) for v in mk["verts"]]
mask_img = image_from_array(uvgrad(128), "dbg_m") if debug else (None if zombie else load_image(O["mask"], "mask"))
ob_mask = None if zombie else build("Mask", mk, mk_v, mask_img)


def bake_ao(ob, size, path, distance):
    """Occlusion ambiante cuite dans une image (uv du modèle du jeu) : elle sert de calque d'ombre à la texture."""
    img = bpy.data.images.new(ob.name + "_ao", size, size, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    nt = ob.active_material.node_tree
    n = nt.nodes.new("ShaderNodeTexImage"); n.image = img; nt.nodes.active = n
    for o in scn.objects:
        o.select_set(False)
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    scn.world.light_settings.distance = distance
    scn.render.bake.margin = 6
    bpy.ops.object.bake(type="AO")
    img.filepath_raw = path; img.file_format = "PNG"; img.save()
    print("AO", path)


if O.get("bake"):
    scn.world = bpy.data.worlds.new("wb")
    scn.cycles.samples = 128
    bake_ao(ob_poncho, 256, os.path.join(O["bake"], "ao_poncho_%s.png" % hood), 0.12)
    # masque : seul (la tête et la capuche le couvriraient), normales vers l'extérieur
    import bmesh
    bm = bmesh.new(); bm.from_mesh(ob_mask.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob_mask.data); bm.free()
    c = sum((v.co for v in ob_mask.data.vertices), ob_mask.data.vertices[0].co * 0) / len(ob_mask.data.vertices)
    out = sum(p.normal.dot(p.center - c) for p in ob_mask.data.polygons)
    print("masque : normales vers l'extérieur" if out > 0 else "masque : normales retournées")
    if out < 0:
        for p in ob_mask.data.polygons:
            p.flip()
    for o in scn.objects:
        if o is not ob_mask:
            o.hide_render = True
    bake_ao(ob_mask, 128, os.path.join(O["bake"], "ao_mask.png"), 0.03)
    sys.exit(0)

# ------------------------------------------------------------------ caméra et lumière (fixes pour toutes les versions)
target = tuple(float(x) for x in O.get("target", "0,0,0.55").split(","))
view = O.get("view", "front")
az = math.radians({"front": 135, "back": -45, "face": 152}[view])       # perso tourné vers +Y (vérifié au rendu) : caméra devant ou derrière
el = math.radians(30)
dist = 6.0
cx = target[0] + dist * math.cos(el) * math.sin(az)
cy = target[1] - dist * math.cos(el) * math.cos(az)
cz = target[2] + dist * math.sin(el)
cam_d = bpy.data.cameras.new("cam"); cam_d.type = "ORTHO"; cam_d.ortho_scale = float(O.get("ortho", 1.16))
cam = bpy.data.objects.new("cam", cam_d); scn.collection.objects.link(cam)
cam.location = (cx, cy, cz)
from mathutils import Vector  # noqa: E402
cam.rotation_euler = (Vector(target) - Vector((cx, cy, cz))).to_track_quat("-Z", "Y").to_euler()
scn.camera = cam

sun_d = bpy.data.lights.new("sun", "SUN"); sun_d.energy = 1.7; sun_d.angle = math.radians(25)
sun = bpy.data.objects.new("sun", sun_d); scn.collection.objects.link(sun)
# soleil en haut à gauche de l'image (côté caméra), comme la lumière peinte des icônes et tuiles
sun.rotation_euler = (math.radians(40), 0, az + math.radians(-35))
fill_d = bpy.data.lights.new("fill", "SUN"); fill_d.energy = 0.5; fill_d.angle = math.radians(60)
fill = bpy.data.objects.new("fill", fill_d); scn.collection.objects.link(fill)
fill.rotation_euler = (math.radians(70), 0, az + math.radians(150))
world = bpy.data.worlds.new("w"); scn.world = world
bg = world.node_tree.nodes.get("Background") or world.node_tree.nodes.new("ShaderNodeBackground")
bg.inputs["Color"].default_value = (0.50, 0.50, 0.50, 1.0); bg.inputs["Strength"].default_value = 1.0

scn.render.filepath = O["out"]
bpy.ops.render.render(write_still=True)
if O.get("blend"):
    bpy.ops.wm.save_as_mainfile(filepath=O["blend"], compress=True)
print("RENDU", O["out"])
