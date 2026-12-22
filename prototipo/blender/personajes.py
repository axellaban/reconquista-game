"""Esculpe los personajes de la misión y los exporta animados, uno por GLB.

Uso:
    blender -b --python blender/personajes.py -- assets/personajes/ual/AnimationLibrary_Godot_Standard.gltf assets/personajes [tipo,tipo]

Las formas son propias: cada prenda es una función de distancia (elipsoides, cápsulas y
cáscaras que siguen al cuerpo) que se convierte en malla. Del paquete CC0 de Quaternius
(Universal Animation Library) se usan el esqueleto y las animaciones, no el maniquí.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
import openvdb  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import comun  # noqa: E402

ANIMACIONES = [
    "Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Crouch_Fwd_Loop", "Crouch_Idle_Loop",
    "Fixing_Kneeling", "Interact", "Death01", "Idle_Torch_Loop", "Pistol_Aim_Neutral",
    "Idle_Talking_Loop", "PickUp_Table", "Punch_Cross", "Hit_Chest", "Pistol_Shoot",
    "Sitting_Idle_Loop", "Swim_Fwd_Loop", "Swim_Idle_Loop", "Roll",
]

# ---------------------------------------------------------------- funciones de distancia
V = np.array


def capsula(a, b, r1, r2=None):
    a, b = V(a, float), V(b, float)
    r2 = r1 if r2 is None else r2
    ab = b - a

    def f(p):
        t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
        return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (r1 + (r2 - r1) * t)
    return f


def elipsoide(c, r):
    c, r = V(c, float), V(r, float)

    def f(p):
        q = (p - c) / r
        k0 = np.linalg.norm(q, axis=-1)
        k1 = np.linalg.norm(q / r, axis=-1)
        return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
    return f


def caja(c, medio, r=0.01, rot=None):
    c, h = V(c, float), V(medio, float) - r
    m = np.array(rot.to_3x3()) if rot is not None else np.eye(3)

    def f(p):
        q = np.abs((p - c) @ m) - h
        return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
    return f


def aplastar(f, eje, cc, k):
    """Achata una forma en un eje alrededor de cc (torso ancho y poco profundo)."""
    def g(p):
        q = p.copy()
        q[..., eje] = cc + (q[..., eje] - cc) / k
        return f(q) * min(1.0, k)
    return g


def unir(*fs, k=0.02):
    def g(p):
        d = fs[0](p)
        for f in fs[1:]:
            e = f(p)
            h = np.clip(0.5 + 0.5 * (e - d) / k, 0, 1)
            d = e * (1 - h) + d * h - k * h * (1 - h)
        return d
    return g


def restar(f, *gs, k=0.008):
    def h(p):
        d = f(p)
        for g in gs:
            e = -g(p)
            t = np.clip(0.5 - 0.5 * (e - d) / k, 0, 1)
            d = e * (1 - t) + d * t + k * t * (1 - t)
        return d
    return h


def cruzar(f, *regiones):
    def h(p):
        d = f(p)
        for r in regiones:
            d = np.maximum(d, r(p))
        return d
    return h


def inflar(f, e):
    return lambda p: f(p) - e


def plano(n, d):
    """Región n·p <= d."""
    n = V(n, float)
    d = d / np.linalg.norm(n)
    n = n / np.linalg.norm(n)
    return lambda p: p @ n - d


def franja(n, d, ancho):
    n = V(n, float)
    n = n / np.linalg.norm(n)
    return lambda p: np.abs(p @ n - d) - ancho


def pliegues(f, amp=0.004, frec=(38, 30, 46)):
    """Arrugas de tela: la superficie respira un poco."""
    def g(p):
        x, y, z = p[..., 0] * frec[0], p[..., 1] * frec[1], p[..., 2] * frec[2]
        return f(p) + amp * (np.sin(x + 1.7 * np.sin(z * 0.6)) * np.sin(z + 0.8 * np.sin(y)) )
    return g


# ---------------------------------------------------------------- el muñeco
class Muneco:
    def __init__(self, arm):
        self.arm = arm
        self.huesos = {}
        for b in arm.data.bones:
            if b.use_deform and "f_" not in b.name and "thumb" not in b.name:
                self.huesos[b.name] = (V(b.head_local, float), V(b.tail_local, float))
        for l in "LR":      # la mano llega hasta la punta de los dedos
            a, b = self.huesos[f"DEF-hand.{l}"]
            self.huesos[f"DEF-hand.{l}"] = (a, a + (b - a) * 4)
        self.partes = []       # (material, verts, caras, {hueso: pesos})

    def pesar(self, p, huesos, mezcla):
        d = []
        for h in huesos:
            a, b = self.huesos[h]
            ab = b - a
            t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
            r = np.linalg.norm(p - a - t[:, None] * ab, axis=-1)
            if h[-2:] in (".L", ".R"):      # lo de un lado no tira de lo del otro
                lado = 1 if h.endswith("L") else -1
                r = r + np.clip(0.5 - lado * p[:, 0] / 0.036, 0, 1) * 0.12
            d.append(r)
        d = np.stack(d, 1)
        w = np.clip(1 - (d - d.min(1, keepdims=True)) / mezcla, 0, 1) ** 2
        return w / w.sum(1, keepdims=True)

    def parte(self, mat, f, lo, hi, paso, huesos, mezcla=0.05, caras=None, pesos=None):
        lo, hi = V(lo, float), V(hi, float)
        n = np.ceil((hi - lo) / paso).astype(int) + 1
        ejes = [lo[i] + np.arange(n[i]) * paso for i in range(3)]
        g = np.stack(np.meshgrid(*ejes, indexing="ij"), -1)
        d = f(g).astype(np.float32)
        grid = openvdb.FloatGrid(paso * 4)
        grid.copyFromArray(np.clip(d, -paso * 4, paso * 4))
        pts, quads = grid.convertToQuads(isovalue=0.0)
        if len(pts) == 0:
            print("VACIO", mat)
            return
        pts = pts.astype(float) * paso + lo
        m = bpy.data.meshes.new("t")
        m.from_pydata(pts.tolist(), [], quads.tolist())
        o = bpy.data.objects.new("t", m)
        bpy.context.scene.collection.objects.link(o)
        if caras and len(quads) > caras / 2:
            mod = o.modifiers.new("d", "DECIMATE")
            mod.ratio = caras / (len(quads) * 2)
        ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
        me = ev.to_mesh()
        vs = V([tuple(v.co) for v in me.vertices])
        fs = [tuple(p.vertices) for p in me.polygons]
        ev.to_mesh_clear()
        bpy.data.objects.remove(o)
        # orientación hacia afuera según el gradiente
        c = V([vs[list(t)].mean(0) for t in fs])
        nn = V([np.cross(vs[t[1]] - vs[t[0]], vs[t[2]] - vs[t[0]]) for t in fs])
        nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
        if np.sum(f(c + nn * paso * 0.5) - f(c - nn * paso * 0.5)) < 0:
            fs = [t[::-1] for t in fs]
        w = pesos(vs) if pesos else self.pesar(vs, huesos, mezcla)
        self.partes.append((mat, vs, fs, {h: w[:, i] for i, h in enumerate(huesos)}, True))

    def pieza(self, hueso, construir):
        """Utilería dura (mosquete, farol): se arma con el Constructor y va pegada a un hueso."""
        c = comun.Constructor()
        construir(c)
        for o in c.crear_objetos("pieza"):
            vs = V([tuple(v.co) for v in o.data.vertices])
            fs = [tuple(p.vertices) for p in o.data.polygons]
            mat = o.data.materials[0].name
            bpy.data.objects.remove(o)
            self.partes.append((mat, vs, fs, {hueso: np.ones(len(vs))}, False))

    def pintar(self, m, mats):
        """Hornea en los vértices la sombra de los pliegues y la mugre, y da UV en metros para la trama de la tela."""
        n = len(m.vertices)
        co = np.empty(n * 3); m.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
        no = np.empty(n * 3); m.vertices.foreach_get("normal", no); no = no.reshape(-1, 3)
        arbol = BVHTree.FromPolygons(co.tolist(), [tuple(p.vertices) for p in m.polygons])
        rng = np.random.default_rng(7)
        dirs = rng.normal(size=(40, 3)); dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
        ao = np.empty(n)
        for i in range(n):
            a = Vector(co[i] + no[i] * 0.004)
            d = dirs + no[i] * 1.02
            d /= np.linalg.norm(d, axis=1, keepdims=True)
            tapado = 0.0
            for r in d:
                dist = arbol.ray_cast(a, Vector(r), 0.30)[3]
                if dist is not None:
                    tapado += 1.0 - (dist / 0.30) ** 0.7
            ao[i] = 1.0 - tapado / len(d)
        ao = np.clip(ao, 0, 1) ** 1.5
        z = co[:, 2]
        ao = np.where(z > 1.56, 0.45 + 0.55 * ao, ao)      # la cara no se ensucia de sombra
        # manchas suaves: ropa usada, no recién teñida
        f = np.sin(co @ V([13.0, 9.0, 17.0]) + 1.3) * np.sin(co @ V([-7.0, 21.0, 11.0])) * np.sin(co @ V([23.0, -5.0, 6.0]) + 0.6)
        uso = 1.0 + 0.10 * f
        barro = np.clip(1 - (z - 0.03) / 0.42, 0, 1) ** 1.6 * (0.75 + 0.25 * f)
        col = np.ones((n, 4))
        col[:, :3] = (0.22 + 0.78 * ao)[:, None] * uso[:, None]
        col[:, :3] *= 1 - barro[:, None] * (1 - V([0.52, 0.42, 0.32])) * 0.85
        at = m.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        at.data.foreach_set("color", col.astype(np.float32).ravel())
        m.color_attributes.active_color = at
        # UV por la cara dominante, en metros: la trama no se estira
        uv = m.uv_layers.new(name="UVMap")
        for p in m.polygons:
            e = int(np.argmax(np.abs(p.normal)))
            u, w = ((1, 2), (0, 2), (0, 1))[e]
            for li in p.loop_indices:
                c = co[m.loops[li].vertex_index]
                uv.data[li].uv = (c[u], c[w])

    def armar(self, nombre):
        mats = sorted({p[0] for p in self.partes})
        verts, caras, idx, suave, pesos, base = [], [], [], [], {}, 0
        for mat, vs, fs, w, s in self.partes:
            verts += vs.tolist()
            caras += [tuple(i + base for i in t) for t in fs]
            idx += [mats.index(mat)] * len(fs)
            suave += [s] * len(fs)
            for h, ws in w.items():
                pesos.setdefault(h, []).extend((base + i, x) for i, x in enumerate(ws) if x > 0.01)
            base += len(vs)
        m = bpy.data.meshes.new(nombre)
        m.from_pydata(verts, [], caras)
        for x in mats:
            m.materials.append(comun.material(x))
        m.polygons.foreach_set("material_index", idx)
        m.polygons.foreach_set("use_smooth", suave)
        m.update()
        self.pintar(m, mats)
        o = bpy.data.objects.new(nombre, m)
        bpy.context.scene.collection.objects.link(o)
        for h, l in pesos.items():
            g = o.vertex_groups.new(name=h)
            for i, x in l:
                g.add([i], float(x), "REPLACE")
        o.parent = self.arm
        o.modifiers.new("Armature", "ARMATURE").object = self.arm
        return len(verts), len(caras)


LADOS = ((1, "L"), (-1, "R"))
TRONCO = ["DEF-hips", "DEF-spine.001", "DEF-spine.002", "DEF-spine.003"]
BRAZOS = [f"DEF-{h}.{l}" for h in ("upper_arm", "forearm") for l in "LR"]
PIERNAS = [f"DEF-{h}.{l}" for h in ("thigh", "shin") for l in "LR"]
PIES = [f"DEF-{h}.{l}" for h in ("shin", "foot", "toe") for l in "LR"]


# ---------------------------------------------------------------- anatomía
def cara(m, piel, pelo, *, coleta=False, barba=0, bigote=False, patillas=True, ancho=1.0, calvo=False):
    cr = unir(elipsoide((0, 0.002, 1.715), (0.082 * ancho, 0.100, 0.103)),
              elipsoide((0, -0.030, 1.640), (0.062 * ancho, 0.070, 0.066)),
              elipsoide((0, -0.066, 1.608), (0.026 * ancho, 0.026, 0.020)), k=0.035)
    d = unir(cr, capsula((0, 0.012, 1.44), (0, 0.002, 1.62), 0.056, 0.050), k=0.025)
    d = unir(d, capsula((-0.040, -0.086, 1.722), (0.040, -0.086, 1.722), 0.011), k=0.014)           # arco de las cejas
    d = unir(d, capsula((0, -0.096, 1.712), (0, -0.120, 1.676), 0.0095, 0.0150), k=0.010)               # nariz
    d = unir(d, elipsoide((0.013, -0.106, 1.672), (0.010, 0.010, 0.008)), elipsoide((-0.013, -0.106, 1.672), (0.010, 0.010, 0.008)), k=0.007)
    for s in (1, -1):
        d = unir(d, elipsoide((s * 0.045 * ancho, -0.066, 1.676), (0.024, 0.024, 0.020)), k=0.02)         # pómulos
        d = unir(d, elipsoide((s * 0.086 * ancho, 0.010, 1.690), (0.012, 0.022, 0.032)), k=0.008)         # orejas
    d = restar(d, *(elipsoide((s * 0.031, -0.104, 1.700), (0.018, 0.016, 0.011)) for s in (1, -1)), k=0.012)
    d = restar(d, capsula((-0.020, -0.101, 1.637), (0.020, -0.101, 1.637), 0.0045), k=0.006)              # boca
    d = unir(d, capsula((-0.012, -0.092, 1.627), (0.012, -0.092, 1.627), 0.008), k=0.008)
    m.parte(piel, d, (-0.12, -0.15, 1.42), (0.12, 0.13, 1.84), 0.0065, ["DEF-spine.003", "DEF-neck", "DEF-head"], 0.05, 2600)
    ojos = unir(*(elipsoide((s * 0.031, -0.086, 1.701), (0.0135, 0.010, 0.0075)) for s in (1, -1)), k=0.001)
    m.parte("camisa", ojos, (-0.06, -0.11, 1.68), (0.06, -0.06, 1.72), 0.0035, ["DEF-head"], caras=160)
    pup = unir(*(elipsoide((s * 0.030, -0.0935, 1.701), (0.0070, 0.006, 0.0075)) for s in (1, -1)), k=0.001)
    m.parte("ojo", pup, (-0.05, -0.115, 1.685), (0.05, -0.075, 1.715), 0.003, ["DEF-head"], caras=120)
    # pelo: cáscara del cráneo recortada por la línea de la frente, cejas, patillas y barba
    hs = []
    crece = inflar(cr, 0.013)
    if not calvo:
        hs.append(cruzar(crece, plano((0, -1, -0.62), -0.995), plano((0, 0, -1), -1.612)))
    for s in (1, -1):
        hs.append(capsula((s * 0.012, -0.103, 1.727), (s * 0.044, -0.090, 1.731), 0.0068, 0.0045))
        if patillas:
            hs.append(cruzar(inflar(cr, 0.009), caja((s * 0.075, -0.018, 1.675), (0.025, 0.016, 0.045))))
    if barba:
        b = cruzar(inflar(cr, 0.010 + barba), plano((0, 0, 1), 1.655), plano((0, 1, 0), 0.0), plano((0, 0, -1), -1.55))
        b = restar(b, elipsoide((0, -0.105, 1.640), (0.024, 0.03, 0.013)), k=0.006)
        hs.append(b)
        bigote = True
    if bigote:
        for s in (1, -1):
            hs.append(capsula((s * 0.004, -0.106, 1.652), (s * 0.034, -0.090, 1.643), 0.0085, 0.0045))
    if coleta:
        hs.append(capsula((0, 0.100, 1.66), (0, 0.120, 1.50), 0.020, 0.012))
    m.parte(pelo, unir(*hs, k=0.006), (-0.12, -0.16, 1.45), (0.12, 0.16, 1.85), 0.0065, ["DEF-head"], caras=1700)
    if coleta:
        m.parte("ojo", capsula((0, 0.104, 1.632), (0, 0.108, 1.612), 0.024), (-0.05, 0.06, 1.57), (0.05, 0.16, 1.67), 0.007, ["DEF-head"], caras=120)


def manos(m, mat):
    for s, l in LADOS:
        d = elipsoide((s * 0.800, 0.062, 1.438), (0.055, 0.040, 0.022))
        d = unir(d, capsula((s * 0.70, 0.066, 1.441), (s * 0.76, 0.064, 1.441), 0.031, 0.029), k=0.02)
        for k, y in enumerate((0.032, 0.052, 0.072, 0.091)):
            lar = (0.075, 0.085, 0.080, 0.062)[k]
            d = unir(d, capsula((s * 0.838, y, 1.438), (s * (0.838 + lar * 0.55), y, 1.428), 0.0115), capsula((s * (0.838 + lar * 0.55), y, 1.428), (s * (0.838 + lar * 0.85), y, 1.404), 0.011, 0.009), k=0.008)
        d = unir(d, capsula((s * 0.785, 0.034, 1.430), (s * 0.838, 0.004, 1.420), 0.015, 0.011), k=0.012)
        x = sorted((s * 0.68, s * 0.94))
        m.parte(mat, d, (x[0], -0.03, 1.37), (x[1], 0.13, 1.49), 0.0075, [f"DEF-hand.{l}", f"DEF-forearm.{l}"], 0.03, 620)


def tronco_f(pecho=0.168, cintura=0.138, cadera=0.150, fondo=0.68, panza=0.0):
    c = unir(capsula((0, 0.012, 1.375), (0, 0.012, 1.300), pecho, pecho * 0.98),
             capsula((0, 0.012, 1.300), (0, 0.012, 1.110), pecho * 0.95, cintura),
             capsula((0, 0.016, 1.110), (0, 0.020, 0.985), cintura, cadera), k=0.05)
    t = aplastar(c, 1, 0.012, fondo)
    # se recorta lo que la esfera del pecho levanta sobre los hombros
    t = restar(t, plano((0, 0, -1), -1.475), k=0.05)
    if panza:
        t = unir(t, elipsoide((0, -0.05, 1.10), (0.12, 0.07 + panza, 0.12)), k=0.06)
    return t


def hombros_f(r=0.066):
    fs = []
    for s in (1, -1):
        fs.append(capsula((s * 0.045, 0.02, 1.452), (s * 0.190, 0.050, 1.424), r * 0.9, r * 0.92))
    return fs


def manga_f(s, hasta=0.70, r1=0.064, r2=0.054, r3=0.046):
    return unir(capsula((s * 0.185, 0.060, 1.430), (s * 0.466, 0.070, 1.441), r1 * 0.94, r2), capsula((s * 0.466, 0.070, 1.441), (s * hasta, 0.066, 1.441), r2, r3), k=0.03)


def pierna_f(s, desde=0.93, hasta=0.10, r1=0.090, r2=0.060, r3=0.044, gemelo=0.054):
    x = s * 0.089
    zs = min(desde, 0.93)
    fs = []
    if hasta < 0.53:
        fs.append(capsula((x, 0.004, 0.532), (x, 0.030, max(hasta, 0.10)), r2, r3))
        fs.append(capsula((x, 0.026, 0.42), (x, 0.034, 0.30), gemelo, gemelo * 0.8))
    if desde > 0.55:
        fs.append(capsula((x * 1.02, 0.006, zs), (x, 0.002, max(0.532, hasta)), r1, r2 * 1.02))
    d = unir(*fs, k=0.03)
    entre = lambda p: np.where(p[..., 2] < 0.84, 0.015 - s * p[..., 0], -1.0)      # las piernas no se pegan
    return cruzar(d, plano((0, 0, -1), -hasta), plano((0, 0, 1), desde + 0.1), entre)


def pantalon(m, mat, hasta=0.10, caras=2000, amp=0.004, **kw):
    pelvis = aplastar(capsula((-0.03, 0.02, 0.985), (0.03, 0.02, 0.945), 0.128, 0.118), 1, 0.02, 0.86)
    d = unir(pierna_f(1, hasta=hasta, **kw), pierna_f(-1, hasta=hasta, **kw), k=0.012)
    d = pliegues(unir(d, pelvis, k=0.05), amp)
    m.parte(mat, d, (-0.24, -0.16, hasta - 0.03), (0.24, 0.20, 1.12), 0.013, ["DEF-hips", "DEF-spine.001"] + PIERNAS, 0.06, caras)


def botas(m, mat="negro", alto=0.46, vuelta=None, caras=1300):
    fs = []
    for s in (1, -1):
        x = s * 0.089
        cana = capsula((x, 0.020, alto), (x, 0.034, 0.10), 0.066, 0.050)
        pie = unir(capsula((x, 0.040, 0.055), (x * 1.04, -0.120, 0.040), 0.046, 0.043), capsula((x * 1.04, -0.10, 0.034), (x * 1.06, -0.180, 0.030), 0.044, 0.032), k=0.02)
        taco = caja((x, 0.050, 0.018), (0.036, 0.034, 0.020), 0.006)
        fs.append(cruzar(unir(cana, pie, taco, k=0.02), plano((0, 0, 1), alto), plano((0, 0, -1), 0.0)))
    m.parte(mat, unir(*fs, k=0.004), (-0.18, -0.24, -0.02), (0.18, 0.13, alto + 0.03), 0.011, PIES, 0.05, caras)
    if vuelta:
        v = [cruzar(capsula((s * 0.089, 0.020, alto + 0.01), (s * 0.089, 0.022, alto - 0.075), 0.071), franja((0, 0, 1), alto - 0.035, 0.036)) for s in (1, -1)]
        m.parte(vuelta, unir(*v, k=0.004), (-0.18, -0.08, alto - 0.1), (0.18, 0.11, alto + 0.03), 0.010, ["DEF-shin.L", "DEF-shin.R"], 0.05, 420)


def pies_descalzos(m, mat, desde=0.5):
    fs = []
    for s in (1, -1):
        x = s * 0.089
        p = unir(pierna_f(s, desde=min(desde, 0.5), hasta=0.09), capsula((x, 0.034, 0.12), (x, 0.040, 0.05), 0.040, 0.036), capsula((x, 0.040, 0.040), (x * 1.05, -0.120, 0.030), 0.036, 0.036), k=0.025)
        for k in range(5):
            p = unir(p, capsula((x * 1.05 + (k - 2) * 0.0145, -0.125, 0.024), (x * 1.05 + (k - 2) * 0.016, -0.176 + abs(k - (1.0 if s < 0 else 3.0)) * 0.009, 0.018), 0.0105), k=0.008)
        fs.append(cruzar(p, plano((0, 0, -1), 0.0)))
    m.parte(mat, unir(*fs, k=0.004), (-0.18, -0.22, -0.02), (0.18, 0.13, 0.60), 0.0105, PIES + ["DEF-thigh.L", "DEF-thigh.R"], 0.05, 1500)


def faldon(m, mat, z0, z1, *, atras=True, frente=False, vuelo=0.05, medio=0.0, grueso=0.0125, caras=700, amp=0.005):
    """Faldones de la casaca: siguen la cadera y un poco la pierna."""
    def f(p):
        z = p[..., 2]
        t = np.clip((1.06 - z) / (1.06 - z1), 0, 1)
        rx, ry = 0.158 + vuelo * t, 0.124 + vuelo * 0.9 * t
        q = np.sqrt((p[..., 0] / rx) ** 2 + ((p[..., 1] - 0.016) / ry) ** 2)
        d = np.abs(q - 1) * min(0.15, 0.112) - grueso
        d += amp * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 9)
        return np.maximum(np.maximum(d, z - z0), z1 - z)
    regs = []
    if atras and not frente:
        regs.append(lambda p: 0.005 + 0.10 * np.clip((1.06 - p[..., 2]) / 0.3, 0, 1) * 0.55 - p[..., 1])    # se abre hacia atrás
    if frente:
        regs.append(lambda p: np.where(p[..., 1] < 0, 0.018 + 0.07 * np.clip((1.02 - p[..., 2]) / 0.4, 0, 1) - np.abs(p[..., 0]), -1.0))
    regs.append(lambda p: np.where(p[..., 1] > 0, 0.004 + medio * np.clip((0.98 - p[..., 2]) / 0.2, 0, 1) - np.abs(p[..., 0]), -1.0))
    h = ["DEF-hips", "DEF-thigh.L", "DEF-thigh.R"]

    def pesos(v):
        t = np.clip((0.96 - v[:, 2]) / 0.30, 0, 1) * 0.62
        l = np.clip(0.5 + v[:, 0] / 0.12, 0, 1)
        return np.stack([1 - t, t * l, t * (1 - l)], 1)
    m.parte(mat, cruzar(f, *regs), (-0.27, -0.22, z1 - 0.02), (0.27, 0.25, z0 + 0.02), 0.011, h, caras=caras, pesos=pesos)


def caja_girada(c, mat, centro, medidas, rot=None):
    import bmesh
    bm = c.bm(mat)
    res = bmesh.ops.create_cube(bm, size=1.0)
    m = Matrix.Diagonal((*medidas, 1.0))
    bmesh.ops.transform(bm, matrix=(rot @ m) if rot is not None else m, verts=res["verts"])
    bmesh.ops.translate(bm, vec=Vector(centro), verts=res["verts"])


# ---------------------------------------------------------------- personajes
def casaca(m, largo_faldon, oficial=False):
    cuerpo = unir(tronco_f(), *hombros_f(), k=0.045)
    d = unir(cuerpo, manga_f(1), manga_f(-1), k=0.028)
    d = cruzar(d, plano((0, 0, -1), -1.0))
    m.parte("casaca", pliegues(d, 0.0032), (-0.75, -0.16, 0.97), (0.75, 0.19, 1.53), 0.0125, TRONCO + BRAZOS, 0.055, 3800)
    faldon(m, "casaca", 1.04, largo_faldon, vuelo=0.055 if oficial else 0.035, medio=0.012)
    m_vuelta = "blanco" if oficial else "vivos"
    # solapa, cuello, puños y vueltas: cáscaras pegadas al cuerpo
    solapa = cruzar(inflar(cuerpo, 0.007), lambda p: np.abs(p[..., 0]) - (0.038 + 0.13 * np.clip(p[..., 2] - 1.06, 0, 0.36)), plano((0, 1, 0), 0.0), plano((0, 0, -1), -1.055), plano((0, 0, 1), 1.440))
    m.parte("vivos", solapa, (-0.11, -0.16, 1.04), (0.11, 0.02, 1.46), 0.0085, TRONCO, 0.055, 520)
    cuello = cruzar(aplastar(capsula((0, 0.012, 1.44), (0, 0.004, 1.545), 0.076, 0.070), 1, 0.01, 0.95), plano((0, 0, -1), -1.462), plano((0, 0, 1), 1.548), lambda p: np.where(p[..., 1] < -0.02, 0.012 - np.abs(p[..., 0]), -1.0))
    m.parte("vivos", cuello, (-0.10, -0.09, 1.44), (0.10, 0.11, 1.57), 0.0085, ["DEF-neck", "DEF-spine.003"], 0.06, 420)
    m.parte("ojo" if not oficial else "blanco", capsula((0, 0.004, 1.50), (0, 0.002, 1.556), 0.064, 0.060), (-0.08, -0.08, 1.42), (0.08, 0.09, 1.63), 0.0095, ["DEF-neck", "DEF-spine.003"], 0.06, 260)
    for s, l in LADOS:
        x = sorted((s * 0.61, s * 0.74))
        m.parte("vivos", cruzar(capsula((s * 0.61, 0.067, 1.441), (s * 0.73, 0.066, 1.441), 0.053, 0.057), franja((1, 0, 0), s * 0.668, 0.038)), (x[0], -0.01, 1.36), (x[1], 0.15, 1.52), 0.0095, [f"DEF-forearm.{l}"], caras=260)
    # botones
    b = [elipsoide((s * (0.052 + 0.11 * (z - 1.08)), -0.092 - 0.028 * math.sin((z - 1.0) * 4.2), z), (0.009, 0.009, 0.009)) for s in (1, -1) for z in (1.10, 1.17, 1.24, 1.31, 1.38)]
    m.parte("bronce", unir(*b, k=0.001), (-0.12, -0.15, 1.08), (0.12, -0.05, 1.41), 0.006, TRONCO, 0.055, 420)
    return cuerpo


def soldado(m):
    """Infante del 71.º (Highlanders): casaca roja corta con vivos ante, chacó, mochila y Brown Bess."""
    cara(m, "piel", "pelo", patillas=True, bigote=False)
    manos(m, "piel")
    cuerpo = casaca(m, 0.80)
    pantalon(m, "blanco", hasta=0.42, caras=1500, amp=0.003)
    botas(m, "negro", alto=0.50, caras=1300)
    # correaje blanco cruzado, con la chapa donde se encuentran
    grueso = inflar(unir(cuerpo, *hombros_f(0.068), k=0.045), 0.016)
    cr = [cruzar(grueso, franja((s * 0.80, 0, 0.60), 0.60 * 1.245, 0.024), plano((0, 0, -1), -1.03), lambda p: np.abs(p[..., 0]) - 0.165) for s in (1, -1)]
    m.parte("blanco", unir(*cr, k=0.002), (-0.25, -0.17, 1.02), (0.25, 0.20, 1.53), 0.010, TRONCO, 0.055, 1300)
    m.parte("bronce", caja((0, -0.128, 1.245), (0.024, 0.008, 0.030), 0.006), (-0.04, -0.15, 1.2), (0.04, -0.1, 1.29), 0.007, ["DEF-spine.002"], caras=100)
    # mochila negra con la manta gris enrollada, cartuchera y cantimplora
    m.parte("negro", caja((0, 0.180, 1.285), (0.150, 0.062, 0.135), 0.022), (-0.18, 0.09, 1.12), (0.18, 0.27, 1.45), 0.013, ["DEF-spine.003"], caras=300)
    m.parte("manta", unir(capsula((-0.150, 0.180, 1.455), (0.150, 0.180, 1.455), 0.052), k=0.01), (-0.22, 0.1, 1.38), (0.22, 0.26, 1.53), 0.012, ["DEF-spine.003"], caras=340)
    m.parte("negro", caja((-0.165, 0.10, 0.93), (0.030, 0.075, 0.058), 0.012), (-0.22, 0.0, 0.85), (-0.11, 0.2, 1.01), 0.011, ["DEF-hips"], caras=150)
    m.parte("azul", cruzar(elipsoide((0.185, 0.075, 0.94), (0.062, 0.085, 0.085)), franja((1, 0, 0), 0.185, 0.032)), (0.12, -0.03, 0.83), (0.25, 0.18, 1.05), 0.012, ["DEF-hips"], caras=220)
    # chacó de caño: 1806, cuero negro con chapa de bronce y penacho
    ch = unir(cruzar(capsula((0, 0.004, 1.68), (0, 0.010, 2.05), 0.108, 0.104), plano((0, 0, -1), -1.752), plano((0, 0, 1), 1.985)), cruzar(elipsoide((0, -0.080, 1.756), (0.085, 0.072, 0.012)), plano((0, 1, 0), 0.0)), k=0.006)
    m.parte("negro", ch, (-0.13, -0.17, 1.72), (0.13, 0.14, 2.0), 0.0095, ["DEF-head"], caras=620)
    m.parte("bronce", cruzar(capsula((0, 0.004, 1.68), (0, 0.010, 2.05), 0.114, 0.110), caja((0, -0.10, 1.87), (0.038, 0.05, 0.058), 0.012)), (-0.06, -0.14, 1.79), (0.06, -0.05, 1.95), 0.007, ["DEF-head"], caras=140)
    m.parte("blanco", cruzar(capsula((0, 0.004, 1.68), (0, 0.010, 2.05), 0.1125, 0.1085), franja((0, 0, 1), 1.785, 0.008)), (-0.13, -0.13, 1.76), (0.13, 0.14, 1.81), 0.007, ["DEF-head"], caras=220)
    m.parte("blanco", capsula((0, -0.098, 1.985), (0, -0.092, 2.075), 0.017, 0.022), (-0.04, -0.14, 1.94), (0.04, -0.05, 2.12), 0.009, ["DEF-head"], caras=130)
    m.parte("faja", capsula((0, -0.097, 1.975), (0, -0.096, 1.995), 0.0185), (-0.04, -0.14, 1.94), (0.04, -0.05, 2.03), 0.009, ["DEF-head"], caras=80)

    def arma(c):
        rot = Matrix.Rotation(math.radians(24), 4, "Y")
        eje = rot @ Vector((0, 0, 1))
        o = Vector((-0.02, 0.268, 1.27))
        c.cilindro("madera", o + eje * 0.10, 0.021, 0.86, lados=7, rot=rot)
        c.cilindro("hierro", o + eje * 0.42 + Vector((0, -0.014, 0)), 0.012, 0.76, lados=6, rot=rot)
        caja_girada(c, "madera", o - eje * 0.46, (0.05, 0.034, 0.30), rot=rot)
        caja_girada(c, "hierro", o - eje * 0.62, (0.056, 0.038, 0.014), rot=rot)
        caja_girada(c, "bronce", o - eje * 0.24, (0.034, 0.05, 0.07), rot=rot)
        c.cilindro("hierro", o + eje * 0.98 + Vector((0.018, 0, 0)), 0.006, 0.40, lados=4, rot=rot)
        for k in (0.2, 0.5, 0.72):
            c.cilindro("bronce", o + eje * k, 0.024, 0.02, lados=7, rot=rot)
    m.pieza("DEF-spine.003", arma)


def oficial(m):
    """Oficial: faldones largos, charreteras, faja carmesí, bicornio, botas con vuelta y sable."""
    cara(m, "piel", "pelo_cano", coleta=True, patillas=True)
    manos(m, "blanco")
    cuerpo = casaca(m, 0.56, True)
    pantalon(m, "blanco", hasta=0.40, caras=1500, amp=0.002)
    botas(m, "negro", alto=0.50, vuelta="cuero")
    faja = cruzar(inflar(tronco_f(), 0.013), franja((0, 0, 1), 1.055, 0.040))
    nudo = unir(capsula((0.115, -0.075, 1.04), (0.135, -0.065, 0.80), 0.017, 0.026), capsula((0.125, -0.070, 1.04), (0.165, -0.040, 0.84), 0.015, 0.024), k=0.01)
    m.parte("faja", unir(pliegues(faja, 0.003, (10, 10, 120)), nudo, k=0.01), (-0.2, -0.15, 0.76), (0.23, 0.17, 1.12), 0.0105, ["DEF-hips", "DEF-spine.001"], 0.08, 900)
    ch = []
    for s in (1, -1):
        ch.append(unir(capsula((s * 0.105, 0.035, 1.512), (s * 0.190, 0.052, 1.500), 0.018, 0.024), elipsoide((s * 0.222, 0.056, 1.492), (0.048, 0.060, 0.022)), k=0.015))
        for k in range(9):
            a = -1.5 + k * 0.375
            x, y = s * (0.222 + 0.044 * math.cos(a)), 0.056 + 0.056 * math.sin(a)
            ch.append(capsula((x, y, 1.488), (x + s * 0.004, y, 1.440), 0.0078))
    m.parte("bronce", unir(*ch, k=0.004), (-0.3, -0.03, 1.42), (0.3, 0.14, 1.55), 0.008, ["DEF-upper_arm.L", "DEF-upper_arm.R", "DEF-spine.003"], 0.08, 1500)
    banda = cruzar(inflar(unir(cuerpo, *hombros_f(0.068), k=0.045), 0.013), franja((0.80, 0, 0.60), 0.60 * 1.245, 0.020), plano((0, 0, -1), -1.03))
    m.parte("blanco", banda, (-0.25, -0.17, 1.02), (0.25, 0.20, 1.53), 0.010, TRONCO, 0.055, 700)
    # bicornio de través
    def bic(p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        alto = 1.80 + 0.135 * np.clip(1 - (x / 0.215) ** 2, 0, 1) ** 0.6
        esp = 0.018 + 0.085 * np.clip(1 - (x / 0.13) ** 2, 0, 1) ** 0.5 * np.clip((1.90 - z) / 0.14, 0, 1)
        caida = 0.045 * (np.abs(x) / 0.21) ** 2
        d = np.maximum(np.abs(y - 0.004) - esp, z - alto)
        d = np.maximum(d, (1.755 - caida) - z)
        return np.maximum(d, np.abs(x) - 0.215) * 0.7
    m.parte("negro", bic, (-0.24, -0.14, 1.68), (0.24, 0.15, 1.97), 0.0095, ["DEF-head"], caras=900)
    borde = lambda p: np.maximum(np.abs(bic(p)) - 0.006, np.abs(p[..., 2] - (1.80 + 0.135 * np.clip(1 - (p[..., 0] / 0.215) ** 2, 0, 1) ** 0.6)) - 0.011)
    m.parte("bronce", borde, (-0.24, -0.06, 1.75), (0.24, 0.07, 1.96), 0.0075, ["DEF-head"], caras=800)
    m.parte("ojo", cruzar(elipsoide((0.05, -0.090, 1.875), (0.034, 0.014, 0.034))), (0.0, -0.12, 1.83), (0.1, -0.06, 1.92), 0.007, ["DEF-head"], caras=120)
    m.parte("bronce", unir(capsula((0.05, -0.098, 1.875), (0.056, -0.094, 1.80), 0.007), elipsoide((0.05, -0.104, 1.875), (0.011, 0.008, 0.011)), k=0.003), (0.0, -0.12, 1.78), (0.1, -0.07, 1.9), 0.005, ["DEF-head"], caras=120)
    m.parte("blanco", capsula((0.06, -0.075, 1.92), (0.072, -0.066, 2.05), 0.018, 0.024), (0.02, -0.12, 1.88), (0.12, -0.02, 2.09), 0.009, ["DEF-head"], caras=160)

    def sable(c):
        rot = Matrix.Rotation(math.radians(-12), 4, "Y") @ Matrix.Rotation(math.radians(26), 4, "X")
        eje = rot @ Vector((0, 0, 1))
        o = Vector((0.200, 0.05, 0.93))
        c.cilindro("negro", o - eje * 0.36, 0.018, 0.76, lados=7, rot=rot)
        for k in (0.05, 0.3, 0.72):
            c.cilindro("bronce", o - eje * k, 0.021, 0.035, lados=7, rot=rot)
        c.cilindro("blanco", o + eje * 0.09, 0.014, 0.13, lados=6, rot=rot)
        caja_girada(c, "bronce", o + eje * 0.022, (0.09, 0.04, 0.014), rot=rot)
        c.cilindro("bronce", o + eje * 0.09 + Vector((0.032, 0, 0)), 0.006, 0.13, lados=5, rot=rot)
    m.pieza("DEF-hips", sable)


def sombrero(m, mat, ala, copa_alto, copa_r, cinta=None, caida=0.014, z=1.775, voxel=0.0105):
    """Sombrero de ala ancha: copa redondeada y ala con ondulación."""
    def f(p):
        x, y, q = p[..., 0], p[..., 1] - 0.006, p[..., 2]
        r = np.sqrt(x * x + y * y)
        a = np.arctan2(y, x)
        zz = z + caida * np.cos(2 * a) * (r / ala) ** 2 - 0.02 * (r / ala) ** 2
        disco = np.maximum(np.abs(q - zz) - 0.0085, r - ala)
        return disco * 0.9
    copa = cruzar(unir(elipsoide((0, 0.006, z + copa_alto * 0.42), (copa_r, copa_r * 1.1, copa_alto * 0.62)), capsula((0, 0.006, z), (0, 0.006, z + copa_alto * 0.35), copa_r * 1.02, copa_r * 0.95), k=0.03), plano((0, 0, -1), -(z - 0.03)))
    copa = restar(copa, capsula((0, -0.10, z + copa_alto * 1.08), (0, 0.10, z + copa_alto * 1.08), 0.022), k=0.03)
    m.parte(mat, unir(f, copa, k=0.012), (-ala - 0.02, -ala - 0.02, z - 0.06), (ala + 0.02, ala + 0.03, z + copa_alto + 0.05), voxel, ["DEF-head"], caras=1300)
    if cinta:
        c = cruzar(capsula((0, 0.006, z), (0, 0.006, z + copa_alto * 0.5), copa_r * 1.12, copa_r * 1.10), franja((0, 0, 1), z + 0.026, 0.013))
        m.parte(cinta, c, (-0.14, -0.14, z), (0.14, 0.15, z + 0.06), 0.0085, ["DEF-head"], caras=260)


def pocero(m):
    """Bautista: camisa arremangada, chaleco, pañuelo rojo, soga al hombro, pala y barba de una semana."""
    cara(m, "piel", "pelo", barba=0.006, ancho=1.06)
    manos(m, "piel")
    m.parte("piel", unir(*(capsula((s * 0.45, 0.070, 1.441), (s * 0.74, 0.066, 1.441), 0.046, 0.034) for s in (1, -1)), k=0.001), (-0.79, 0.0, 1.38), (0.79, 0.14, 1.50), 0.012, [f"DEF-{h}.{l}" for h in ("upper_arm", "forearm", "hand") for l in "LR"], 0.05, 640)
    cuerpo = unir(tronco_f(0.172, 0.146), *hombros_f(0.070), k=0.045)
    mangas = [cruzar(unir(capsula((s * 0.185, 0.060, 1.428), (s * 0.50, 0.070, 1.441), 0.063, 0.064), capsula((s * 0.475, 0.070, 1.441), (s * 0.525, 0.070, 1.441), 0.063), k=0.01), plano((s, 0, 0), 0.535)) for s in (1, -1)]
    m.parte("camisa_ocre", pliegues(cruzar(unir(cuerpo, *mangas, k=0.028), plano((0, 0, -1), -0.99)), 0.006), (-0.56, -0.17, 0.97), (0.56, 0.19, 1.54), 0.0125, TRONCO + BRAZOS, 0.055, 3200)
    chaleco = cruzar(inflar(cuerpo, 0.012), lambda p: np.where(p[..., 1] < 0, (0.030 + 0.12 * np.clip(p[..., 2] - 1.15, 0, 1)) - np.abs(p[..., 0]), -1.0), lambda p: np.abs(p[..., 0]) - 0.172, plano((0, 0, -1), -1.005), plano((0, 0, 1), 1.50))
    m.parte("chaleco", pliegues(chaleco, 0.003), (-0.2, -0.17, 0.99), (0.2, 0.18, 1.54), 0.0105, TRONCO, 0.055, 1700)
    panuelo = unir(aplastar(cruzar(capsula((0, 0.008, 1.46), (0, 0.004, 1.54), 0.080, 0.066), franja((0, 0, 1), 1.505, 0.030)), 1, 0.01, 0.98), capsula((0, -0.082, 1.482), (0.022, -0.112, 1.390), 0.018, 0.010), capsula((0, -0.082, 1.482), (-0.024, -0.112, 1.405), 0.018, 0.010), k=0.012)
    m.parte("faja", pliegues(panuelo, 0.004, (60, 60, 90)), (-0.12, -0.15, 1.36), (0.12, 0.12, 1.56), 0.009, ["DEF-neck", "DEF-spine.003"], 0.06, 620)
    pantalon(m, "calzon", hasta=0.30, caras=1900, amp=0.007, r1=0.100, r2=0.078, r3=0.070, gemelo=0.066)
    botas(m, "cuero", alto=0.36, caras=1200)
    m.parte("cuero", cruzar(inflar(tronco_f(0.172, 0.146), 0.016), franja((0, 0, 1), 1.025, 0.022)), (-0.2, -0.16, 0.99), (0.2, 0.18, 1.06), 0.010, ["DEF-hips", "DEF-spine.001"], 0.08, 420)
    m.parte("bronce", caja((0, -0.128, 1.025), (0.026, 0.010, 0.022), 0.006), (-0.04, -0.15, 0.99), (0.04, -0.1, 1.06), 0.007, ["DEF-hips"], caras=90)
    # rollo de soga en bandolera
    soga = [cruzar(lambda p, e=e: np.abs(inflar(cuerpo, 0.022)(p)) - 0.011, franja((0.78, 0, 0.62), 0.62 * 1.24 + e, 0.010)) for e in (-0.024, 0.0, 0.024)]
    m.parte("paja", unir(*soga, k=0.003), (-0.26, -0.19, 0.98), (0.26, 0.22, 1.55), 0.010, TRONCO, 0.055, 1900)
    sombrero(m, "cuero", 0.205, 0.115, 0.098, cinta="ojo", caida=0.022)

    def pala(c):
        rot = Matrix.Rotation(math.radians(-26), 4, "Y")
        eje = rot @ Vector((0, 0, 1))
        o = Vector((0.0, 0.175, 1.22))
        c.cilindro("madera_clara", o, 0.017, 1.05, lados=7, rot=rot)
        c.cilindro("madera_clara", o + eje * 0.52, 0.016, 0.13, lados=6, rot=rot @ Matrix.Rotation(math.pi / 2, 4, "Y"))
        caja_girada(c, "hierro", o - eje * 0.62, (0.19, 0.018, 0.23), rot=rot)
        c.cono("hierro", o - eje * 0.775, 0.0, 0.095, 0.09, lados=4, rot=rot)
        c.cilindro("hierro", o - eje * 0.48, 0.024, 0.10, lados=7, rot=rot)
    m.pieza("DEF-spine.003", pala)


def aguatero(m):
    """Benito: camisa blanca suelta, calzón azul arremangado, faja roja, descalzo y sombrero de paja."""
    cara(m, "piel_oscura", "pelo_negro", patillas=False, ancho=0.97)
    manos(m, "piel_oscura")
    m.parte("piel_oscura", unir(*(capsula((s * 0.50, 0.070, 1.441), (s * 0.74, 0.066, 1.441), 0.042, 0.032) for s in (1, -1)), k=0.001), (-0.79, 0.0, 1.38), (0.79, 0.14, 1.50), 0.012, [f"DEF-{h}.{l}" for h in ("upper_arm", "forearm", "hand") for l in "LR"], 0.05, 560)
    cuerpo = unir(tronco_f(0.158, 0.134), *hombros_f(0.064), k=0.045)
    mangas = [cruzar(capsula((s * 0.185, 0.060, 1.428), (s * 0.60, 0.069, 1.436), 0.060, 0.072), plano((s, 0, 0), 0.585)) for s in (1, -1)]
    cam = restar(cruzar(unir(cuerpo, *mangas, k=0.028), plano((0, 0, -1), -1.0)), capsula((0, -0.15, 1.50), (0, -0.115, 1.36), 0.045, 0.006), k=0.01)
    m.parte("camisa", pliegues(cam, 0.007), (-0.62, -0.17, 0.98), (0.62, 0.19, 1.54), 0.0125, TRONCO + BRAZOS, 0.055, 3200)
    m.parte("piel_oscura", inflar(cuerpo, -0.016), (-0.06, -0.14, 1.32), (0.06, 0.0, 1.47), 0.011, ["DEF-spine.003"], caras=200)
    faldon(m, "camisa", 1.03, 0.90, atras=False, vuelo=0.03, caras=560)
    pantalon(m, "azul", hasta=0.45, caras=1700, amp=0.006, r1=0.098, r2=0.080)
    vueltas = [cruzar(capsula((s * 0.089, 0.004, 0.52), (s * 0.089, 0.012, 0.42), 0.086, 0.086), franja((0, 0, 1), 0.468, 0.024)) for s in (1, -1)]
    m.parte("azul", unir(*vueltas, k=0.004), (-0.2, -0.11, 0.43), (0.2, 0.12, 0.51), 0.011, PIERNAS, 0.05, 460)
    pies_descalzos(m, "piel_oscura")
    faja = cruzar(inflar(tronco_f(0.158, 0.134), 0.017), franja((0, 0, 1), 1.040, 0.036))
    punta = capsula((-0.105, -0.095, 1.03), (-0.125, -0.135, 0.80), 0.020, 0.028)
    m.parte("faja", pliegues(unir(faja, punta, k=0.012), 0.003, (10, 10, 130)), (-0.21, -0.18, 0.76), (0.2, 0.17, 1.10), 0.0105, ["DEF-hips", "DEF-spine.001"], 0.08, 800)
    # el rodete de trapo con que apoya la vasija, al hombro
    m.parte("blanco", pliegues(cruzar(inflar(unir(*hombros_f(0.066), cuerpo, k=0.04), 0.013), franja((1, 0.1, 0), 0.115, 0.034), plano((0, 0, -1), -1.22)), 0.004), (0.05, -0.17, 1.2), (0.2, 0.2, 1.54), 0.010, TRONCO, 0.055, 520)
    pan = unir(cruzar(capsula((0, 0.010, 1.46), (0, 0.004, 1.54), 0.078, 0.062), franja((0, 0, 1), 1.500, 0.024)), capsula((0, -0.076, 1.485), (0.02, -0.108, 1.420), 0.014, 0.008), capsula((0, -0.076, 1.485), (-0.02, -0.108, 1.425), 0.014, 0.008), k=0.012)
    m.parte("faja", pliegues(pan, 0.003, (60, 60, 90)), (-0.12, -0.15, 1.38), (0.12, 0.12, 1.55), 0.009, ["DEF-neck", "DEF-spine.003"], 0.06, 480)
    # sombrero de paja cónico, bien visible desde arriba
    def paja(p):
        r = np.sqrt(p[..., 0] ** 2 + (p[..., 1] - 0.004) ** 2)
        z = 1.915 - 0.62 * r - 0.35 * np.clip(r - 0.10, 0, 1) * 0.2
        z = np.minimum(z, 1.880)
        return np.maximum(np.abs(p[..., 2] - z) - 0.013, r - 0.215 - 0.004 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 23)) * 0.75
    m.parte("paja", paja, (-0.24, -0.24, 1.73), (0.24, 0.25, 1.92), 0.0095, ["DEF-head"], caras=1100)


def sereno(m):
    """El sereno: capote con esclavina, sombrero negro, barba cana, farol y chuzo."""
    cara(m, "piel", "pelo_cano", barba=0.016, ancho=1.05)
    manos(m, "piel")
    cuerpo = unir(tronco_f(0.176, 0.160, 0.166), *hombros_f(0.070), k=0.045)
    d = cruzar(unir(cuerpo, manga_f(1, r1=0.068, r2=0.060, r3=0.056), manga_f(-1, r1=0.068, r2=0.060, r3=0.056), k=0.028), plano((0, 0, -1), -0.98))
    m.parte("capote", pliegues(d, 0.005), (-0.75, -0.17, 0.96), (0.75, 0.2, 1.54), 0.0135, TRONCO + BRAZOS, 0.055, 2800)
    faldon(m, "capote", 1.05, 0.36, atras=False, frente=True, vuelo=0.09, grueso=0.017, caras=2000, amp=0.008)

    # esclavina: capa corta que cae sobre hombros y brazos
    def esc(p):
        z = p[..., 2]
        t = np.clip((1.50 - z) / 0.27, 0, 1)
        rx, ry = 0.090 + 0.250 * t ** 0.55, 0.095 + 0.088 * t ** 0.45
        a = np.arctan2(p[..., 1] - 0.018, p[..., 0])
        q = np.sqrt((p[..., 0] / rx) ** 2 + ((p[..., 1] - 0.018) / ry) ** 2)
        d = np.abs(q - 1 - 0.035 * t * np.sin(a * 11)) * ry * 0.95 - 0.015
        return np.maximum(np.maximum(d, z - 1.50), 1.225 + 0.02 * np.sin(a * 5) - z)
    hs = ["DEF-spine.003", "DEF-upper_arm.L", "DEF-upper_arm.R"]

    def pe(v):
        w = np.clip((np.abs(v[:, 0]) - 0.13) / 0.16, 0, 1) * 0.75
        return np.stack([1 - w, w * (v[:, 0] > 0), w * (v[:, 0] <= 0)], 1)
    m.parte("esclavina", esc, (-0.38, -0.23, 1.2), (0.38, 0.27, 1.52), 0.0115, hs, caras=1700, pesos=pe)
    m.parte("faja", unir(aplastar(cruzar(capsula((0, 0.010, 1.46), (0, 0.004, 1.57), 0.090, 0.074), franja((0, 0, 1), 1.520, 0.034)), 1, 0.01, 0.95), capsula((0.03, -0.09, 1.50), (0.045, -0.145, 1.30), 0.022, 0.026), k=0.015), (-0.12, -0.19, 1.26), (0.12, 0.12, 1.58), 0.0105, ["DEF-neck", "DEF-spine.003"], 0.06, 520)
    pantalon(m, "calzon", hasta=0.30, caras=1100)
    botas(m, "negro", alto=0.40, caras=1100)
    sombrero(m, "negro", 0.200, 0.150, 0.098, cinta="vivos", caida=0.012)

    def farol(c):
        x, y, z = -0.838, 0.062, 1.36
        # en la T el brazo es horizontal: el farol cuelga hacia el lado de la palma
        c.cilindro("hierro", (x, y, z - 0.03), 0.007, 0.10, lados=5)
        c.cono("hierro", (x, y, z - 0.10), 0.075, 0.012, 0.06, lados=6)
        c.cilindro("luz", (x, y, z - 0.21), 0.046, 0.15, lados=8)
        for k in range(4):
            a = k * math.pi / 2 + 0.78
            c.cilindro("hierro", (x + math.cos(a) * 0.056, y + math.sin(a) * 0.056, z - 0.21), 0.006, 0.17, lados=4)
        c.cilindro("hierro", (x, y, z - 0.30), 0.068, 0.025, lados=8)
    m.pieza("DEF-hand.R", farol)

    def chuzo(c):
        x, y, z = 0.830, 0.05, 1.40
        rot = Matrix.Rotation(math.pi / 2, 4, "X")
        c.cilindro("madera", (x, y - 0.10, z), 0.014, 1.75, lados=7, rot=rot)
        c.cono("hierro", (x, y - 1.05, z), 0.024, 0.0, 0.18, lados=5, rot=rot)
        c.cilindro("hierro", (x, y - 0.96, z), 0.022, 0.05, lados=6, rot=rot)
    m.pieza("DEF-hand.L", chuzo)


TIPOS = {"soldado": soldado, "oficial": oficial, "pocero": pocero, "aguatero": aguatero, "sereno": sereno}


def crear(tipo, ruta_ual, carpeta):
    comun.escena_vacia()
    bpy.ops.import_scene.gltf(filepath=ruta_ual)
    for o in list(bpy.data.objects):
        if o.type == "MESH":
            bpy.data.objects.remove(o)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    m = Muneco(arm)
    TIPOS[tipo](m)
    v, c = m.armar(tipo)
    # solo las animaciones que usa el juego, para que el archivo pese poco
    for accion in list(bpy.data.actions):
        if accion.name not in ANIMACIONES:
            bpy.data.actions.remove(accion)
    if arm.animation_data:
        arm.animation_data.action = None
    ruta = os.path.join(carpeta, f"{tipo}.glb")
    comun.exportar_glb(ruta, animaciones=True)
    print(f"PERSONAJE OK: {tipo} -> {ruta} ({v} vértices, {c} caras, {len(bpy.data.actions)} animaciones)")


def main():
    args = comun.argumentos()
    tipos = args[2].split(",") if len(args) > 2 else list(TIPOS)
    for tipo in tipos:
        crear(tipo, args[0], args[1])


if __name__ == "__main__":
    main()
