"""Empaqueta en un solo .npz el cuerpo humano CC0 de MakeHuman (repositorio mpfb2, src/mpfb/data):
malla, UV, grupos, pesos y las formas que usan los personajes. Se corre una sola vez.

    python3 -I herramientas/humano.py <mpfb2>/src/mpfb/data blender/fuente/humano_cc0.npz
"""
import glob
import gzip
import json
import os
import sys

import numpy as np

base, salida = sys.argv[1:3]
v, vt, caras, uvs, grupo, nombres = [], [], [], [], [], []
g = 0
for l in open(os.path.join(base, "3dobjs/base.obj")):
    p = l.split()
    if not p:
        continue
    if p[0] == "v":
        v.append([float(x) for x in p[1:4]])
    elif p[0] == "vt":
        vt.append([float(x) for x in p[1:3]])
    elif p[0] == "g":
        if p[1] not in nombres:
            nombres.append(p[1])
        g = nombres.index(p[1])
    elif p[0] == "f":
        q = [x.split("/") for x in p[1:]]
        a, b = [int(x[0]) - 1 for x in q], [int(x[1]) - 1 for x in q]
        if len(a) == 3:
            a.append(a[2]); b.append(b[2])
        caras.append(a); uvs.append(b); grupo.append(g)
d = {"v": np.array(v, np.float32), "vt": np.array(vt, np.float32), "f": np.array(caras, np.int32),
     "ft": np.array(uvs, np.int32), "g": np.array(grupo, np.int16), "grupos": np.array(nombres)}
w = json.load(open(os.path.join(base, "rigs/standard/weights.default.json")))["weights"]
huesos = sorted(w)
i, h, x = [], [], []
for k, n in enumerate(huesos):
    for a, b in w[n]:
        i.append(a); h.append(k); x.append(b)
d.update(huesos=np.array(huesos), wi=np.array(i, np.int32), wh=np.array(h, np.int16), wx=np.array(x, np.float32))
rig = json.load(open(os.path.join(base, "rigs/standard/rig.default.json")))
rig = rig.get("bones", rig)
d["rig"] = np.array(json.dumps({k: [{q: e.get(q) for q in ("strategy", "cube_name", "vertex_index", "vertex_indices")} for e in (b["head"], b["tail"])] for k, b in rig.items()}))
carpetas = ("macrodetails", "macrodetails/proportions", "head", "nose", "chin", "cheek", "eyebrows", "mouth", "forehead", "ears", "eyes", "neck", "expression/units/caucasian")
formas = []
for c in carpetas:
    for r in sorted(glob.glob(os.path.join(base, "targets", c, "*.target.gz"))):
        n = os.path.basename(r)[:-10]
        n = n if "expression" not in c else "ex-" + n
        q = [l.split() for l in gzip.open(r, "rt") if l.strip() and not l.startswith("#")]
        formas.append(n)
        d["ti_" + n] = np.array([int(t[0]) for t in q], np.uint16)
        d["td_" + n] = np.round(np.array([[float(s) for s in t[1:4]] for t in q]) * 1000).astype(np.int16)
np.savez_compressed(salida, **d)
print(len(v), len(caras), len(formas), os.path.getsize(salida) // 1024, "KB")

# Las formas de mujer adulta (Rufina) se agregaron después, con la misma receta, desde macrodetails/ y
# macrodetails/proportions/: caucasian-female-young, caucasian-female-old y female-young-averagemuscle-averageweight-idealproportions.
