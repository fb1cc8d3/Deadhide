"""Lecteur de fichiers DirectX .x texte (format des modèles de Project Zomboid), Python standard.
Lit : la hiérarchie des Frame (FrameTransformMatrix), les Mesh (sommets, faces, normales, uv, matières, SkinWeights).
Sert à étudier et à rendre les modèles du jeu dans Blender, sans rien copier dans le mod."""
import re

NUM = re.compile(r"-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?")


class Tok:
    """Découpe en jetons : identifiants, nombres, chaînes, accolades."""
    RX = re.compile(r'"[^"]*"|[{}]|[A-Za-z_][A-Za-z0-9_\-\.]*|-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?|<[^>]*>|[;,]')

    def __init__(self, txt):
        self.t = [m.group(0) for m in self.RX.finditer(txt)]
        self.i = 0

    def peek(self):
        return self.t[self.i] if self.i < len(self.t) else None

    def next(self):
        v = self.t[self.i]; self.i += 1; return v

    def skip_sep(self):
        while self.peek() in (";", ","):
            self.i += 1

    def num(self):
        self.skip_sep()
        return float(self.next())

    def int(self):
        return int(self.num())


def mat_mul(a, b):
    """Matrices 4x4 en ligne (convention DirectX : v' = v * M)."""
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def ident():
    return [[1.0 if i == j else 0.0 for j in range(4)] for i in range(4)]


def skip_block(tk):
    depth = 0
    while True:
        v = tk.next()
        if v == "{":
            depth += 1
        elif v == "}":
            depth -= 1
            if depth == 0:
                return


def parse(path):
    txt = open(path, encoding="latin-1").read()
    # retirer les templates
    txt = re.sub(r"template\s+\w+\s*\{[^}]*\}", "", txt)
    tk = Tok(txt[txt.find("\n", txt.find("xof")):])
    res = {"frames": {}, "meshes": [], "materials": {}}

    def read_matrix():
        assert tk.next() == "{"
        m = [tk.num() for _ in range(16)]
        tk.skip_sep()
        assert tk.next() == "}"
        return [m[0:4], m[4:8], m[8:12], m[12:16]]

    def read_material(name):
        assert tk.next() == "{"
        tex = None
        depth = 1
        while depth:
            v = tk.next()
            if v == "TextureFilename":
                if tk.peek() != "{":
                    tk.next()
                tk.next()
                s = tk.next().strip('"'); tex = s
                tk.skip_sep(); tk.next()
            elif v == "{":
                depth += 1
            elif v == "}":
                depth -= 1
        res["materials"][name] = tex
        return tex

    def read_mesh(name, frame):
        assert tk.next() == "{"
        nv = tk.int()
        verts = [(tk.num(), tk.num(), tk.num()) for _ in range(nv)]
        nf = tk.int()
        faces = []
        for _ in range(nf):
            k = tk.int(); faces.append([tk.int() for _ in range(k)])
        mesh = {"name": name, "frame": frame, "verts": verts, "faces": faces, "uv": None, "normals": None,
                "skin": [], "material": None}
        tk.skip_sep()
        while True:
            v = tk.next()
            if v == "}":
                break
            if v == "MeshNormals":
                tk.next() if tk.peek() != "{" else None
                assert tk.next() == "{"
                n = tk.int(); mesh["normals"] = [(tk.num(), tk.num(), tk.num()) for _ in range(n)]
                n = tk.int(); nf2 = []
                for _ in range(n):
                    k = tk.int(); nf2.append([tk.int() for _ in range(k)])
                mesh["nfaces"] = nf2
                tk.skip_sep(); assert tk.next() == "}"
            elif v == "MeshTextureCoords":
                if tk.peek() != "{":
                    tk.next()
                assert tk.next() == "{"
                n = tk.int(); mesh["uv"] = [(tk.num(), tk.num()) for _ in range(n)]
                tk.skip_sep(); assert tk.next() == "}"
            elif v == "SkinWeights":
                assert tk.next() == "{"
                tk.skip_sep()
                bone = tk.next().strip('"')
                n = tk.int()
                idx = [tk.int() for _ in range(n)]
                w = [tk.num() for _ in range(n)]
                off = [tk.num() for _ in range(16)]
                tk.skip_sep(); assert tk.next() == "}"
                mesh["skin"].append({"bone": bone, "idx": idx, "w": w,
                                     "offset": [off[0:4], off[4:8], off[8:12], off[12:16]]})
            elif v == "MeshMaterialList":
                assert tk.next() == "{"
                depth = 1
                while depth:
                    x = tk.next()
                    if x == "{":
                        depth += 1
                        nm = tk.peek()
                        if nm and nm not in ("}",):
                            mesh["material"] = nm
                    elif x == "}":
                        depth -= 1
            elif v in ("XSkinMeshHeader", "VertexDuplicationIndices", "DeclData", "FVFData"):
                if tk.peek() != "{":
                    tk.next()
                tk.i -= 0
                # aller jusqu'à la fin du bloc
                depth = 0
                while True:
                    x = tk.next()
                    if x == "{":
                        depth += 1
                    elif x == "}":
                        depth -= 1
                        if depth == 0:
                            break
            elif v in (";", ","):
                continue
            else:
                # bloc inconnu
                if tk.peek() != "{":
                    tk.next()
                if tk.peek() == "{":
                    skip_block(tk)
        res["meshes"].append(mesh)

    def read_frame(name, parent):
        assert tk.next() == "{"
        fr = {"name": name, "parent": parent, "local": ident(), "children": []}
        res["frames"][name] = fr
        if parent:
            res["frames"][parent]["children"].append(name)
        while True:
            v = tk.next()
            if v == "}":
                break
            if v == "FrameTransformMatrix":
                fr["local"] = read_matrix()
            elif v == "Frame":
                nm = tk.next(); read_frame(nm, name)
            elif v == "Mesh":
                nm = tk.next() if tk.peek() != "{" else name
                read_mesh(nm, name)
            elif v in (";", ","):
                continue
            else:
                if tk.peek() != "{":
                    tk.next()
                if tk.peek() == "{":
                    skip_block(tk)

    while tk.peek() is not None:
        v = tk.next()
        if v == "Frame":
            nm = tk.next(); read_frame(nm, None)
        elif v == "Material":
            nm = tk.next(); read_material(nm)
        elif v == "Mesh":
            nm = tk.next() if tk.peek() != "{" else "mesh"
            read_mesh(nm, None)
        elif v in ("AnimationSet", "AnimTicksPerSecond", "Header"):
            if tk.peek() != "{":
                tk.next()
            skip_block(tk)
        elif v in (";", ","):
            continue
        else:
            if tk.peek() != "{":
                tk.next() if tk.peek() is not None else None
            if tk.peek() == "{":
                skip_block(tk)
    return res


def world(res, name):
    """Matrice monde (ligne) d'une Frame : local * parent * ... (convention DirectX)."""
    m = ident(); f = res["frames"].get(name)
    while f:
        m = mat_mul(m, f["local"])
        f = res["frames"].get(f["parent"]) if f["parent"] else None
    return m


def inv(m):
    """Inverse 4x4 (Gauss-Jordan)."""
    a = [row[:] + [1.0 if i == j else 0.0 for j in range(4)] for i, row in enumerate(m)]
    for c in range(4):
        p = max(range(c, 4), key=lambda r: abs(a[r][c]))
        a[c], a[p] = a[p], a[c]
        pv = a[c][c]
        a[c] = [x / pv for x in a[c]]
        for r in range(4):
            if r != c:
                f = a[r][c]
                a[r] = [x - f * y for x, y in zip(a[r], a[c])]
    return [row[4:] for row in a]


def xform(v, m):
    x, y, z = v
    return (x * m[0][0] + y * m[1][0] + z * m[2][0] + m[3][0],
            x * m[0][1] + y * m[1][1] + z * m[2][1] + m[3][1],
            x * m[0][2] + y * m[1][2] + z * m[2][2] + m[3][2])


if __name__ == "__main__":
    import sys
    r = parse(sys.argv[1])
    print("frames", len(r["frames"]), "materials", r["materials"])
    for m in r["meshes"]:
        xs = list(zip(*m["verts"]))
        print(m["name"], "frame", m["frame"], "v", len(m["verts"]), "f", len(m["faces"]),
              "uv", len(m["uv"] or []), "skin", len(m["skin"]),
              "bbox", [(round(min(a), 3), round(max(a), 3)) for a in xs])


def parse_anim(path, key=0):
    """Première clé (ou la clé n°key) de chaque os d'un AnimationSet : {os: matrice locale (ligne)}.
    Les quaternions des .x du jeu sont (w, x, y, z) et la matrice ligne est R(q) écrite telle quelle (vérifié :
    Dummy01 (0.707, 0.707, 0, 0) donne la FrameTransformMatrix 1,0,0 / 0,0,-1 / 0,1,0 du modèle)."""
    txt = open(path, encoding="latin-1").read()
    a = txt.find("AnimationSet")
    a = txt.find("AnimationSet", a + 1) if txt[a - 9:a] == "template " else a
    body = txt[a:]
    out = {}
    for m in re.finditer(r"Animation\s*\w*\s*\{\s*\{\s*([A-Za-z0-9_\-\.]+)\s*\}(.*?)\n \}", body, re.S):
        bone, blk = m.group(1), m.group(2)
        keys = {}
        for km in re.finditer(r"AnimationKey\s*\w*\s*\{\s*(\d+);\s*(\d+);(.*?)\}", blk, re.S):
            typ = int(km.group(1)); vals = [float(x) for x in NUM.findall(km.group(3))]
            n = int(km.group(2)); per = {0: 4, 1: 3, 2: 3, 4: 16}[typ]
            stride = 2 + per
            k = min(key, n - 1)
            keys[typ] = vals[k * stride + 2:k * stride + 2 + per]
        if 4 in keys:
            v = keys[4]; out[bone] = [v[0:4], v[4:8], v[8:12], v[12:16]]; continue
        w, x, y, z = keys.get(0, [1, 0, 0, 0])
        R = [[1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y)],
             [2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)],
             [2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)]]
        s = keys.get(1, [1, 1, 1]); t = keys.get(2, [0, 0, 0])
        out[bone] = [[R[0][0] * s[0], R[0][1] * s[0], R[0][2] * s[0], 0],
                     [R[1][0] * s[1], R[1][1] * s[1], R[1][2] * s[1], 0],
                     [R[2][0] * s[2], R[2][1] * s[2], R[2][2] * s[2], 0],
                     [t[0], t[1], t[2], 1]]
    return out


def posed_worlds(res, anim):
    """Matrices monde de chaque Frame du modèle, avec les locales de l'animation quand elle en a."""
    W = {}

    def rec(name, parent_m):
        f = res["frames"][name]
        L = anim.get(name, f["local"])
        m = mat_mul(L, parent_m) if parent_m is not None else L
        W[name] = m
        for c in f["children"]:
            rec(c, m)
    for name, f in res["frames"].items():
        if f["parent"] is None:
            rec(name, None)
    return W


def skin(mesh, worlds):
    """Sommets posés : somme des poids * v * offset * monde(os)."""
    n = len(mesh["verts"])
    acc = [[0.0, 0.0, 0.0] for _ in range(n)]; tot = [0.0] * n
    for sw in mesh["skin"]:
        M = mat_mul(sw["offset"], worlds[sw["bone"]])
        for i, w in zip(sw["idx"], sw["w"]):
            p = xform(mesh["verts"][i], M)
            a = acc[i]; a[0] += w * p[0]; a[1] += w * p[1]; a[2] += w * p[2]; tot[i] += w
    out = []
    for i in range(n):
        if tot[i] > 1e-6:
            out.append(tuple(c / tot[i] for c in acc[i]))
        else:
            out.append(mesh["verts"][i])
    return out
