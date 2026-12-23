"""Un caldero de hierro colgado de tres palos, con su leña. La olla va aparte para que el juego la pueda volcar.

Uso: blender -b --python blender/caldero.py -- assets/piezas_obra/caldero.glb
"""
import math
import random
import sys

import bpy

random.seed(1807)
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(nombre, color):
    m = bpy.data.materials.get(nombre) or bpy.data.materials.new(nombre)
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*color, 1)
    return m


HIERRO = material("hierro", (0.05, 0.05, 0.055))
MADERA = material("madera", (0.22, 0.14, 0.08))
LENA = material("madera_oscura", (0.13, 0.08, 0.05))


def torno(perfil, lados, mat, nombre, centro=(0, 0, 0)):
    vs, fs = [], []
    for r, z in perfil:
        for i in range(lados):
            a = math.tau * i / lados
            vs.append((centro[0] + r * math.cos(a), centro[1] + r * math.sin(a), centro[2] + z))
    for j in range(len(perfil) - 1):
        for i in range(lados):
            k = (i + 1) % lados
            fs.append((j * lados + i, j * lados + k, (j + 1) * lados + k, (j + 1) * lados + i))
    fs.append(tuple(range(lados))[::-1])
    return malla(nombre, vs, fs, mat, True)


def malla(nombre, vs, fs, mat, suave=False):
    me = bpy.data.meshes.new(nombre)
    me.from_pydata(vs, [], fs)
    me.materials.append(mat)
    ob = bpy.data.objects.new(nombre, me)
    bpy.context.collection.objects.link(ob)
    if suave:
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    uv = me.uv_layers.new(name="UVMap")
    for lo in me.loops:
        v = me.vertices[lo.vertex_index].co
        uv.data[lo.index].uv = (v.x + v.y, v.z)
    return ob


def palo(a, b, r0, r1, mat, nombre, lados=9):
    """De a hasta b, apenas torcido, como rama pelada."""
    ax = [b[i] - a[i] for i in range(3)]
    largo = math.sqrt(sum(c * c for c in ax))
    d = [c / largo for c in ax]
    u = (d[1], -d[0], 0) if abs(d[2]) < 0.9 else (1, 0, 0)
    pr = sum(u[i] * d[i] for i in range(3))
    u = [u[i] - pr * d[i] for i in range(3)]
    n = math.sqrt(sum(c * c for c in u))
    u = [c / n for c in u]
    w = [d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0]]
    vs, fs, tramos = [], [], 5
    for j in range(tramos + 1):
        t = j / tramos
        r = r0 + (r1 - r0) * t
        t1, t2 = (random.uniform(-0.012, 0.012) if 0 < j < tramos else 0 for _ in range(2))
        for i in range(lados):
            an = math.tau * i / lados
            rr = r * random.uniform(0.92, 1.08)
            vs.append(tuple(a[k] + ax[k] * t + u[k] * (math.cos(an) * rr + t1) + w[k] * (math.sin(an) * rr + t2) for k in range(3)))
    for j in range(tramos):
        for i in range(lados):
            k = (i + 1) % lados
            fs.append((j * lados + i, j * lados + k, (j + 1) * lados + k, (j + 1) * lados + i))
    fs += [tuple(range(lados))[::-1], tuple(range(tramos * lados, (tramos + 1) * lados))]
    return malla(nombre, vs, fs, mat, True)


def juntar(obs, nombre):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    obs[0].name = nombre
    return obs[0]


base = []
for i in range(3):
    a = math.tau * i / 3 + 0.5
    base.append(palo((0.62 * math.cos(a), 0.62 * math.sin(a), 0), (-0.07 * math.cos(a), -0.07 * math.sin(a), 1.62), 0.034, 0.024, MADERA, "p%d" % i))
base.append(torno([(0.05, 1.40), (0.062, 1.42), (0.062, 1.48), (0.05, 1.50)], 12, MADERA, "atadura"))
for i in range(7):
    a = math.tau * i / 7 + random.uniform(-0.2, 0.2)
    base.append(palo((0.40 * math.cos(a), 0.40 * math.sin(a), 0.045), (0.05 * math.cos(a + 0.6), 0.05 * math.sin(a + 0.6), 0.14 + 0.02 * i), 0.045, 0.036, LENA, "l%d" % i, 8))
juntar(base, "tripode")

# la olla cuelga del cruce: el origen queda en las orejas, para que vuelque desde ahí
olla = [torno([(0.10, -0.36), (0.20, -0.345), (0.285, -0.28), (0.32, -0.17), (0.30, -0.06), (0.275, 0.0), (0.315, 0.03), (0.315, 0.05),
               (0.265, 0.045), (0.255, 0.0), (0.285, -0.08), (0.29, -0.16)], 28, HIERRO, "cuerpo")]
for lado in (-1, 1):
    olla.append(torno([(0.022, -0.02), (0.03, 0.0), (0.022, 0.02)], 10, HIERRO, "oreja%d" % lado, (0.31 * lado, 0, 0.0)))
vs, fs = [], []
N, M = 18, 7
for i in range(N + 1):          # el asa
    t = math.pi * i / N
    c = (0.31 * math.cos(t), 0, 0.42 * math.sin(t))
    for j in range(M):
        an = math.tau * j / M
        vs.append((c[0] + 0.011 * math.cos(an) * math.cos(t), 0.011 * math.sin(an), c[2] + 0.011 * math.cos(an) * math.sin(t)))
for i in range(N):
    for j in range(M):
        k = (j + 1) % M
        fs.append((i * M + j, i * M + k, (i + 1) * M + k, (i + 1) * M + j))
olla.append(malla("asa", vs, fs, HIERRO, True))
o = juntar(olla, "olla")
o.location = (0, 0, 0.88)

bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=sys.argv[sys.argv.index("--") + 1], export_format="GLB", export_yup=True)
