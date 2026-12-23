"""Esculpe los personajes de la misión y los exporta animados, uno por GLB.

Uso:
    blender -b --python blender/personajes.py -- assets/personajes/ual/AnimationLibrary_Godot_Standard.gltf assets/personajes [tipo,tipo]

El cuerpo sale de la malla CC0 de MakeHuman (cuerpo.py) con la cara de cada uno (cabeza.py). La ropa
es propia: cada prenda es una función de distancia que sigue a ese cuerpo y se convierte en malla.
Del paquete CC0 de Quaternius (Universal Animation Library) se usan el esqueleto y las animaciones.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
import openvdb  # noqa: E402
from mathutils import Matrix, Quaternion, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
from mathutils.kdtree import KDTree  # noqa: E402

import animaciones  # noqa: E402
import armas  # noqa: E402
import cabeza  # noqa: E402
import comun  # noqa: E402
import cuerpo  # noqa: E402

# de la librería solo se guarda lo que cada uno todavía usa; el resto es propio (animaciones.py)
MARCHAS = ["Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop"]
COMANDO = MARCHAS + ["Crouch_Fwd_Loop", "Crouch_Idle_Loop", "Fixing_Kneeling", "PickUp_Table", "Hit_Chest", "Death01", "Idle_Talking_Loop"]
VECINOS = MARCHAS + ["Crouch_Idle_Loop", "Hit_Chest"]
GUARDADAS = {"pocero": COMANDO, "aguatero": COMANDO, "pulpera": COMANDO, "vecino": VECINOS, "vecina": VECINOS, "dragon": [], "soldado": [], "soldado_b": [], "oficial": [], "sereno": []}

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
        self.partes = []       # (material, verts, caras, {hueso: pesos}, suave, uvs, tono)
        self.mats = {}
        self.normales = {}

    def encarnar(self, formas, piel, *, grosor=1.0, cabeza_k=1.05, manos=1.06, mat_piel="piel", **cara):
        """Le da cuerpo y cara; después la ropa se corta sobre este cuerpo."""
        h = {b.name: (V(b.head_local, float), V(b.tail_local, float)) for b in self.arm.data.bones}
        c = self.c = cuerpo.Cuerpo(h, formas, cabeza=cabeza_k, manos=manos, grosor=grosor)
        self.mat_piel, self.tono_piel = mat_piel, V(piel, float)
        n = 13380
        self.kd = KDTree(n)
        for i in range(n):
            self.kd.insert(c.v[i], i)
        self.kd.balance()
        # campo de distancia del cuerpo: se tapan los huecos de la malla para que quede cerrada
        f = c.caras["body"]
        tri = np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])
        tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]
        e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
        cod = np.minimum(e[:, 0], e[:, 1]) * 100000 + np.maximum(e[:, 0], e[:, 1])
        u, ind, cnt = np.unique(cod, return_index=True, return_counts=True)
        sig = {int(a): int(b) for b, a in e[ind[cnt == 1]]}
        vs, extra = c.v[:n].tolist(), []
        while sig:
            a = next(iter(sig)); lazo = []
            while a in sig:
                lazo.append(a); a = sig.pop(a)
            k = len(vs); vs.append(np.mean([vs[i] for i in lazo], 0).tolist())
            extra += [(lazo[i], lazo[(i + 1) % len(lazo)], k) for i in range(len(lazo))]
        tri = np.concatenate([tri, V(extra, int).reshape(-1, 3)])
        self.paso_g = g = 0.007
        ban = 14
        gr = openvdb.FloatGrid.createLevelSetFromPolygons(V(vs, np.float32), triangles=tri.astype(np.uint32), transform=openvdb.createLinearTransform(g), halfWidth=float(ban))
        self.lo_g = np.floor(V([-1.05, -0.36, -0.12]) / g).astype(int)
        dim = np.ceil(V([1.05, 0.30, 1.95]) / g).astype(int) - self.lo_g
        a = np.empty(dim, np.float32)
        gr.copyToArray(a, tuple(int(x) for x in self.lo_g))
        self.campo = a
        k = self.cab = cabeza.Cabeza(c, piel=piel, **cara)
        vs, cs, uv = k.malla()
        self.mats["cara"] = k.material("cara")
        self.partes.append(("cara", vs, cs, self.pesar(vs), True, uv, None))
        ov, oc, ou = k.globos()
        self.partes.append(("cara", ov, oc, {"DEF-head": np.ones(len(ov))}, True, ou, None))
        print("CARA", len(cs), "radio", [round(float(x), 3) for x in (vs[:, 0].max(), vs[:, 1].min(), vs[:, 1].max(), vs[:, 2].max())], "ojos", round(k.ze, 3))

    def cuerpo_f(self, p):
        """Distancia al cuerpo (negativa adentro), interpolada del campo."""
        q = np.clip(np.asarray(p) / self.paso_g - self.lo_g, 0, V(self.campo.shape) - 1.001)
        i = q.astype(int)
        t = q - i
        x, y, z = i[..., 0], i[..., 1], i[..., 2]
        r = 0.0
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1):
                    r = r + self.campo[x + a, y + b, z + c] * np.abs(1 - a - t[..., 0]) * np.abs(1 - b - t[..., 1]) * np.abs(1 - c - t[..., 2])
        return r

    def desnudo(self, prueba, caras, lijar=0.0):
        """Piel a la vista (manos, brazos, pies): la malla del cuerpo tal cual."""
        c = self.c
        idx, f = c.region(prueba)
        me = bpy.data.meshes.new("t")
        me.from_pydata(c.v[idx].tolist(), [], f.tolist())
        o = bpy.data.objects.new("t", me)
        bpy.context.scene.collection.objects.link(o)
        d = o.modifiers.new("d", "DECIMATE")
        d.ratio = min(1.0, caras / (len(f) * 2))
        ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
        m = ev.to_mesh()
        vs = V([tuple(v.co) for v in m.vertices])
        fs = [tuple(p.vertices) for p in m.polygons]
        ev.to_mesh_clear()
        bpy.data.objects.remove(o)
        # nudillos y codos más rojizos, uñas claras, venas y sol
        vu = np.zeros((len(c.v), 2)); vu[c.caras["body"]] = c.vt[c.uvs["body"]]
        cer = V([self.kd.find(v)[1] for v in vs])
        un = cabeza.mascara("fingernails", vu[cer])
        man = cabeza.fbm(vs, 45, 3)
        tono = (0.84 + 0.32 * man)[:, None] * np.ones(3)
        tono *= 1 + un[:, None] * V([0.16, 0.13, 0.14])
        self.partes.append((self.mat_piel, vs, fs, self.pesar(vs), True, None, tono))

    def pesar(self, p, huesos=None, vecinos=14):
        """Pesos copiados de la piel que está debajo: la ropa se dobla donde se dobla el cuerpo."""
        c = self.c
        W = np.empty((len(p), len(c.nombres)))
        for i, q in enumerate(p):
            r = self.kd.find_n(q, vecinos)
            d = V([x[2] for x in r])
            w = 1 / (d - d[0] * 0.8 + 0.004) ** 2
            W[i] = (w / w.sum()) @ c.W[[x[1] for x in r]]
        if huesos:
            W = W * V([n in huesos for n in c.nombres], float)
            malos = W.sum(1) < 1e-4
            if malos.any():
                cen = {n: self.huesos[n][0] for n in huesos}
                for i in np.nonzero(malos)[0]:
                    n = min(cen, key=lambda h: np.linalg.norm(cen[h] - p[i]))
                    W[i, c.nombres.index(n)] = 1.0
        W /= W.sum(1, keepdims=True)
        return {n: W[:, i] for i, n in enumerate(c.nombres) if W[:, i].max() > 0.01}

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
        if pesos:
            w = pesos(vs)
            w = {h: w[:, i] for i, h in enumerate(huesos)}
        elif len(huesos) == 1:
            w = {huesos[0]: np.ones(len(vs))}
        else:
            w = self.pesar(vs, huesos)
        # la normal sale de la forma y no de los triángulos: la luz corre pareja por la tela
        h = paso * 1.1
        nn = np.stack([f(vs + e) - f(vs - e) for e in np.eye(3) * h], 1)
        nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
        self.normales[len(self.partes)] = nn
        self.partes.append((mat, vs, fs, w, True, None, None))

    def en_cabeza(self, mat, f, lo, hi, paso, caras, k=1.0):
        """Sombreros: dibujados para una cabeza de referencia (centro 0, 0.002, frente en 1.745) y calzados en esta."""
        v = self.cab.fina[0]
        zf = self.cab.ze + 0.052 * self.cab.u
        q = v[np.abs(v[:, 2] - zf) < 0.012]
        ax, ay = np.abs(q[:, 0]).max(), (q[:, 1].max() - q[:, 1].min()) / 2
        c = V([0, (q[:, 1].max() + q[:, 1].min()) / 2, zf])
        e = V([ax / 0.0835, ay / 0.1010, (ax / 0.0835 + ay / 0.1010) / 2]) * k
        o = V([0, 0.002, 1.748])
        g = lambda p: f((p - c) / e + o) * e.min()
        self.parte(mat, g, (V(lo) - o) * e + c, (V(hi) - o) * e + c, paso, ["DEF-head"], caras=caras)

    def pieza(self, hueso, construir):
        """Utilería dura (mosquete, farol): se arma con el Constructor y va pegada a un hueso."""
        c = comun.Constructor()
        construir(c)
        for o in c.crear_objetos("pieza"):
            vs = V([tuple(v.co) for v in o.data.vertices])
            fs = [tuple(p.vertices) for p in o.data.polygons]
            mat = o.data.materials[0].name
            bpy.data.objects.remove(o)
            self.partes.append((mat, vs, fs, {hueso: np.ones(len(vs))}, False, None, None))

    def pintar(self, m, mats, uvs, tono, cara):
        """Hornea en los vértices la sombra de los pliegues y la mugre, y da UV en metros para la trama de la tela."""
        n = len(m.vertices)
        co = np.empty(n * 3); m.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
        no = np.empty(n * 3); m.vertices.foreach_get("normal", no); no = no.reshape(-1, 3)
        arbol = BVHTree.FromPolygons(co.tolist(), [tuple(p.vertices) for p in m.polygons])
        rng = np.random.default_rng(7)
        dirs = rng.normal(size=(40, 3)); dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
        ao = np.empty(n)
        for i in range(n):
            a = Vector(co[i] + no[i] * (0.004 if cara[i] else 0.024))      # lo que está pegado (un correaje) no mancha
            d = dirs + no[i] * 1.02
            d /= np.linalg.norm(d, axis=1, keepdims=True)
            tapado = 0.0
            for r in d:
                dist = arbol.ray_cast(a, Vector(r), 0.30)[3]
                if dist is not None:
                    tapado += 1.0 - (dist / 0.30) ** 0.7
            ao[i] = 1.0 - tapado / len(d)
        ao = np.clip(ao, 0, 1) ** 1.15
        z = co[:, 2]
        ao = np.where(cara, 0.35 + 0.65 * ao, ao)      # la cara no se ensucia de sombra
        # manchas suaves: ropa usada, no recién teñida
        f = np.sin(co @ V([13.0, 9.0, 17.0]) + 1.3) * np.sin(co @ V([-7.0, 21.0, 11.0])) * np.sin(co @ V([23.0, -5.0, 6.0]) + 0.6)
        f = (cabeza.fbm(co, 7, 3) - 0.5) * 2.2
        uso = np.where(cara, 1.0, 1.0 + 0.10 * f)
        barro = np.clip(1 - (z - 0.02) / 0.34, 0, 1) ** 1.8 * np.clip(0.75 + 0.5 * f, 0, 1)
        col = np.ones((n, 4))
        col[:, :3] = (0.26 + 0.74 * ao)[:, None] * uso[:, None] * tono
        col[:, :3] *= 1 - barro[:, None] * (1 - V([0.52, 0.42, 0.32])) * 0.85
        at = m.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        at.data.foreach_set("color", col.astype(np.float32).ravel())
        m.color_attributes.active_color = at
        # UV por la cara dominante, en metros: la trama no se estira
        uv = m.uv_layers.new(name="UVMap")
        for p, propia in zip(m.polygons, uvs):
            if propia is not None:
                for li, q in zip(p.loop_indices, propia):
                    uv.data[li].uv = q
                continue
            e = int(np.argmax(np.abs(p.normal)))
            u, w = ((1, 2), (0, 2), (0, 1))[e]
            for li in p.loop_indices:
                c = co[m.loops[li].vertex_index]
                uv.data[li].uv = (c[u], c[w])

    def armar(self, nombre):
        mats = sorted({p[0] for p in self.partes})
        verts, caras, idx, suave, pesos, base = [], [], [], [], {}, 0
        uvs, tono, cara = [], [], []
        for mat, vs, fs, w, s, uv, to in self.partes:
            uvs += uv if uv is not None else [None] * len(fs)
            tono.append(to if to is not None else np.ones((len(vs), 3)))
            cara += [mat == "cara"] * len(vs)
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
            m.materials.append(self.mats.get(x) or comun.material(x))
        m.polygons.foreach_set("material_index", idx)
        m.polygons.foreach_set("use_smooth", suave)
        m.update()
        no = np.empty(len(verts) * 3); m.vertices.foreach_get("normal", no); no = no.reshape(-1, 3)
        k = 0
        for i, q in enumerate(self.partes):
            if i in self.normales:
                a = self.normales[i]
                b = no[k:k + len(q[1])]
                a = np.where((a * b).sum(1, keepdims=True) > 0.55, a, b)        # en los bordes cortados manda la malla
                no[k:k + len(q[1])] = a
            k += len(q[1])
        self.pintar(m, mats, uvs, np.concatenate(tono), V(cara))
        m.normals_split_custom_set_from_vertices(no.tolist())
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
BRAZOS = [f"DEF-{h}.{l}" for h in ("shoulder", "upper_arm", "forearm") for l in "LR"]
PIERNAS = [f"DEF-{h}.{l}" for h in ("thigh", "shin") for l in "LR"]
PIES = [f"DEF-{h}.{l}" for h in ("shin", "foot", "toe") for l in "LR"]


# ---------------------------------------------------------------- anatomía
def manos(m, mat=None):
    """Manos del cuerpo; con mat, guantes."""
    m.desnudo(lambda p: np.abs(p[:, 0]) > 0.690, 3000)
    if mat:
        m.partes[-1] = (mat, *m.partes[-1][1:6], None)


def pliegue(p, c, eje, largo, onda, amp):
    """Arrugas que se juntan en una articulación: anillos torcidos que se apagan al alejarse."""
    c = V(c, float)
    q = p - c
    t = q[..., eje]
    o = [i for i in range(3) if i != eje]
    an = np.arctan2(q[..., o[1]], q[..., o[0]])
    w = np.exp(-(t / largo) ** 2)
    fase = t / onda * 2 * np.pi + 1.6 * np.sin(an + 0.6) + 0.9 * np.sin(2 * an + t * 14)
    return amp * w * (0.65 + 0.35 * np.sin(an * 3 + t * 20)) * np.sin(fase)


def tela(p, amp=0.0035, f=(9, 9, 5), semilla=0.0):
    """Ondas largas e irregulares: la tela cuelga, no es un tubo."""
    n = cabeza.fbm(p + semilla, f, 3)
    return amp * (1 - np.abs(n * 2 - 1) * 3.2)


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


def torso(m, e=0.012, pecho=0.158, cintura=0.134, cadera=0.142, panza=0.0):
    """El tronco vestido (con los brazos): sigue al cuerpo y tiende la tela sobre los huecos."""
    return unir(inflar(m.cuerpo_f, e), tronco_f(pecho, cintura, cadera, fondo=0.74, panza=panza), k=0.05)


def brazos_arrugados(p, amp=0.0055):
    d = 0.0
    for s in (1, -1):
        lado = np.clip((s * p[..., 0] - 0.16) / 0.05, 0, 1)
        d = d + lado * (pliegue(p, (s * 0.455, 0.068, 1.441), 0, 0.085, 0.044, amp) + pliegue(p, (s * 0.235, 0.05, 1.42), 0, 0.055, 0.046, amp * 0.8))
        d = d + lado * pliegue(p, (s * 0.665, 0.066, 1.441), 0, 0.045, 0.036, amp * 0.5)
    return d


def piernas_arrugadas(p, amp=0.005, tobillo=0.0):
    d = 0.0
    for s in (1, -1):
        lado = s * p[..., 0] > 0
        w = lado * (pliegue(p, (s * 0.089, 0.01, 0.520), 2, 0.085, 0.048, amp) + pliegue(p, (s * 0.075, 0.0, 0.860), 2, 0.060, 0.050, amp * 0.9))
        if tobillo:
            w = w + lado * pliegue(p, (s * 0.089, 0.03, tobillo), 2, 0.085, 0.040, amp * 1.2)
        d = d + w
    return d


def pantalon(m, mat, hasta=0.10, caras=2600, amp=0.005, suelto=0.0, e=0.009, arriba=1.0):
    b = m.cuerpo_f
    fs = [inflar(b, e)]
    pelvis = aplastar(capsula((-0.03, 0.02, 0.985), (0.03, 0.02, 0.945), 0.120, 0.112), 1, 0.02, 0.86)
    fs.append(pelvis)
    if suelto:      # la botamanga cae derecha desde la rodilla
        for s in (1, -1):
            fs.append(capsula((s * 0.095, 0.005, 0.84), (s * 0.092, 0.018, max(hasta, 0.12)), 0.078 + suelto, 0.050 + suelto))
    d = unir(*fs, k=0.03)
    entre = lambda p: 0.005 * np.clip((0.875 - p[..., 2]) / 0.02, -1, 1) - np.abs(p[..., 0])
    f = lambda p: d(p) + piernas_arrugadas(p, amp, hasta + 0.05 if suelto else 0.0) + tela(p, amp * 0.6)
    f = cruzar(f, plano((0, 0, -1), -hasta), plano((0, 0, 1), arriba), lambda p: np.abs(p[..., 0]) - 0.30, entre)
    m.parte(mat, f, (-0.25, -0.20, hasta - 0.03), (0.25, 0.22, 1.12), 0.0105, ["DEF-hips", "DEF-spine.001"] + PIERNAS, 0.06, caras)


def botas(m, mat="negro", alto=0.46, vuelta=None, caras=1900, ancho=0.0145):
    fs = []
    b = m.cuerpo_f
    for s in (1, -1):
        x = s * 0.093
        pie = unir(capsula((x, 0.045, 0.052), (x * 1.05, -0.09, 0.044), 0.040, 0.042), capsula((x * 1.05, -0.09, 0.038), (x * 1.12, -0.150, 0.034), 0.043, 0.034), k=0.02)
        fs.append(cruzar(pie, plano((0, 0, -1), -0.004)))
        fs.append(caja((x, 0.055, 0.014), (0.034, 0.034, 0.016), 0.006))              # taco
        fs.append(cruzar(capsula((x * 1.0, 0.02, 0.34), (x, 0.034, 0.12), 0.056, 0.044), plano((0, 0, -1), -0.1)))      # la caña no marca el tobillo
    d = unir(inflar(b, ancho), *fs, k=0.018)
    f = lambda p: d(p) + sum((p[..., 0] * s > 0) * pliegue(p, (s * 0.09, 0.02, 0.135), 2, 0.05, 0.034, 0.0045) for s in (1, -1))
    f = cruzar(f, plano((0, 0, 1), alto), plano((0, 0, -1), 0.0), lambda p: 0.010 - np.abs(p[..., 0]), lambda p: np.abs(p[..., 0]) - 0.22)
    m.parte(mat, f, (-0.23, -0.24, -0.02), (0.23, 0.15, alto + 0.03), 0.0095, PIES + ["DEF-thigh.L", "DEF-thigh.R"], 0.05, caras)
    if vuelta:
        v = cruzar(inflar(d, 0.008), franja((0, 0, 1), alto - 0.035, 0.036), lambda p: 0.012 - np.abs(p[..., 0]), lambda p: np.abs(p[..., 0]) - 0.22)
        m.parte(vuelta, v, (-0.2, -0.12, alto - 0.1), (0.2, 0.15, alto + 0.03), 0.0095, ["DEF-shin.L", "DEF-shin.R"], 0.05, 520)


def faldon(m, mat, z0, z1, *, atras=True, frente=False, vuelo=0.05, medio=0.0, grueso=0.0105, caras=900, amp=0.007):
    """Faldones de la casaca: siguen la cadera y un poco la pierna."""
    cad = m.c.v[:13380]
    cad = cad[np.abs(cad[:, 2] - 0.95) < 0.03]
    cad = cad[np.abs(cad[:, 0]) < 0.3]
    rx0, ya, yb = np.abs(cad[:, 0]).max() + 0.018, cad[:, 1].min(), cad[:, 1].max()
    ry0, yc = (yb - ya) / 2 + 0.020, (ya + yb) / 2

    def f(p):
        z = p[..., 2]
        t = np.clip((1.06 - z) / (1.06 - z1), 0, 1)
        rx, ry = rx0 + vuelo * t, ry0 + vuelo * 0.9 * t
        a = np.arctan2(p[..., 1] - yc, p[..., 0])
        q = np.sqrt((p[..., 0] / rx) ** 2 + ((p[..., 1] - yc) / ry) ** 2)
        q = q + amp * 9 * t * (np.sin(a * 7 + 2.0 * np.sin(a * 2 + 1)) * 0.7 + 0.3 * np.sin(a * 15 + z * 6))
        d = np.abs(q - 1) * min(rx0, ry0) - grueso
        return np.maximum(np.maximum(d, z - z0), z1 + 0.008 * np.sin(a * 5) - z)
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
    m.parte(mat, cruzar(f, *regs), (-0.33, -0.28, z1 - 0.03), (0.33, 0.32, z0 + 0.02), 0.0105, h, caras=caras, pesos=pesos)


def frente(f, x, z, desde=-0.32, signo=1):
    """Dónde empieza la ropa mirando desde adelante (o desde atrás con signo -1)."""
    y = desde
    for _ in range(60):
        d = float(f(V([[x, y, z]], float))[0])
        if d < 0.0008:
            break
        y += signo * max(d * 0.8, 0.0008)
    return y


def cuello(m, mat, z0, z1, e, abierto=0.0, caras=460, **kw):
    f = cruzar(inflar(m.cuerpo_f, e), plano((0, 0, -1), -z0), plano((0, 0, 1), z1), lambda p: np.hypot(p[..., 0], p[..., 1] - 0.005) - 0.096,
               lambda p: np.where(p[..., 1] < -0.02, abierto - np.abs(p[..., 0]), -1.0))
    if kw.get("pl"):
        f0 = f
        f = lambda p: f0(p) + kw["pl"] * np.sin(p[..., 2] * 420 + 3 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 2))
    m.parte(mat, f, (-0.12, -0.13, z0 - 0.02), (0.12, 0.13, z1 + 0.02), 0.008, ["DEF-neck", "DEF-spine.003", "DEF-head"], 0.06, caras)


def caja_girada(c, mat, centro, medidas, rot=None):
    import bmesh
    bm = c.bm(mat)
    res = bmesh.ops.create_cube(bm, size=1.0)
    m = Matrix.Diagonal((*medidas, 1.0))
    bmesh.ops.transform(bm, matrix=(rot @ m) if rot is not None else m, verts=res["verts"])
    bmesh.ops.translate(bm, vec=Vector(centro), verts=res["verts"])


# ---------------------------------------------------------------- personajes
def casaca(m, largo_faldon, oficial=False, mat="casaca", con_faldon=True):
    b = torso(m, 0.013)
    d = lambda p: b(p) - 0.003 * np.clip((np.abs(p[..., 0]) - 0.2) / 0.1, 0, 1)
    f = lambda p: d(p) + brazos_arrugados(p) + tela(p, 0.0024) + pliegue(p, (0, 0, 1.075), 2, 0.055, 0.050, 0.0035) * (np.abs(p[..., 0]) < 0.25)
    f = cruzar(f, plano((0, 0.12, -1), -0.985), plano((0, 0, 1), 1.492), lambda p: np.abs(p[..., 0]) - 0.700)
    m.parte(mat, f, (-0.74, -0.24, 0.93), (0.74, 0.24, 1.56), 0.0100, TRONCO + BRAZOS, 0.055, 5200)
    if con_faldon:
        faldon(m, mat, 1.05, largo_faldon, vuelo=0.055 if oficial else 0.030, medio=0.012)
    # solapa, cuello, puños y vueltas: cáscaras pegadas al cuerpo
    solapa = cruzar(inflar(d, 0.0065), lambda p: np.abs(p[..., 0]) - (0.036 + 0.11 * np.clip(p[..., 2] - 1.06, 0, 0.36)), plano((0, 1, 0), 0.0), plano((0, 0, -1), -1.05), plano((0, 0, 1), 1.455))
    abre = lambda p: 0.0035 - np.abs(p[..., 0])
    m.parte("vivos", cruzar(solapa, abre), (-0.11, -0.24, 1.03), (0.11, 0.02, 1.47), 0.0080, TRONCO, 0.055, 900)
    cuello(m, "vivos", 1.462, 1.545, 0.0165, 0.014)
    cuello(m, "ojo" if not oficial else "blanco", 1.46, 1.560, 0.0085, pl=0.0012)
    for s, l in LADOS:
        x = sorted((s * 0.61, s * 0.74))
        pu = cruzar(inflar(m.cuerpo_f, 0.024), franja((1, 0, 0), s * 0.672, 0.038))
        m.parte("vivos", pu, (x[0], -0.03, 1.34), (x[1], 0.17, 1.54), 0.0085, [f"DEF-forearm.{l}"], caras=360)
    # botones
    bt = []
    for z in (1.10, 1.17, 1.24, 1.31, 1.38):
        x = 0.046 + 0.095 * (z - 1.08)
        y = frente(inflar(d, 0.0065), x, z)
        bt += [elipsoide((s * x, y, z), (0.0095, 0.007, 0.0095)) for s in (1, -1)]
    m.parte("bronce", unir(*bt, k=0.001), (-0.12, -0.25, 1.08), (0.12, -0.02, 1.41), 0.006, TRONCO, 0.055, 480)
    m.atras = frente(d, 0.05, 1.285, 0.32, -1)
    m.pecho = frente(d, 0.0, 1.245)
    return d


def soldado(m, formas=None, **cara):
    """Infante del 71.º (Highlanders): casaca roja corta con vivos ante, chacó, mochila y Brown Bess."""
    op = dict(pelo=(0.24, 0.14, 0.075), patillas=1.35, sombra_barba=0.30, rojo=1.5, iris=(0.22, 0.30, 0.36), semilla=1, tapa=1.72)
    op.update(cara)
    m.encarnar(formas or {"caucasian-male-young": 1.0, "male-young-averagemuscle-averageweight-idealproportions": 0.5, "nose-scale-vert-incr": 0.3, "chin-width-incr": 0.3, "cheek-bones-incr": 0.5}, (0.68, 0.475, 0.375), **op)
    manos(m)
    d = casaca(m, 0.80)
    pantalon(m, "blanco", hasta=0.42, caras=2400, amp=0.0045, arriba=0.992)
    botas(m, "negro", alto=0.50)
    # correaje blanco cruzado, con la chapa donde se encuentran
    cr = [cruzar(inflar(d, 0.0155), franja((s * 0.80, 0, 0.60), 0.60 * 1.245, 0.024), plano((0, 0, -1), -1.03), lambda p: np.abs(p[..., 0]) - 0.165) for s in (1, -1)]
    m.parte("blanco", unir(*cr, k=0.002), (-0.25, -0.24, 1.02), (0.25, 0.24, 1.55), 0.0090, TRONCO, 0.055, 1700)
    m.parte("bronce", caja((0, m.pecho - 0.017, 1.245), (0.024, 0.007, 0.030), 0.006), (-0.04, m.pecho - 0.03, 1.2), (0.04, m.pecho + 0.01, 1.29), 0.0065, ["DEF-spine.002"], caras=140)
    # mochila negra con la manta gris enrollada, cartuchera y cantimplora
    y = m.atras + 0.050
    m.parte("negro", caja((0, y, 1.285), (0.150, 0.060, 0.135), 0.022), (-0.18, y - 0.09, 1.12), (0.18, y + 0.09, 1.45), 0.0115, ["DEF-spine.003"], caras=420)
    m.parte("cuero", unir(*(cruzar(caja((s * 0.075, y, 1.285), (0.014, 0.065, 0.141), 0.02)) for s in (1, -1)), k=0.001), (-0.12, y - 0.09, 1.12), (0.12, y + 0.09, 1.45), 0.0085, ["DEF-spine.003"], caras=420)
    rollo = capsula((-0.150, y, 1.462), (0.150, y, 1.462), 0.050)
    m.parte("manta", lambda p: rollo(p) + 0.004 * np.sin(p[..., 0] * 70 + 2 * np.sin(p[..., 2] * 30)), (-0.22, y - 0.08, 1.38), (0.22, y + 0.08, 1.54), 0.0105, ["DEF-spine.003"], caras=460)
    m.parte("negro", caja((-0.185, 0.10, 0.93), (0.030, 0.075, 0.058), 0.012), (-0.24, 0.0, 0.85), (-0.13, 0.2, 1.01), 0.010, ["DEF-hips"], caras=190)
    m.parte("azul", cruzar(elipsoide((0.205, 0.075, 0.94), (0.062, 0.085, 0.085)), franja((1, 0, 0), 0.205, 0.030)), (0.14, -0.03, 0.83), (0.27, 0.18, 1.05), 0.010, ["DEF-hips"], caras=300)
    # chacó de caño: 1806, cuero negro con chapa de bronce y penacho
    ch = unir(cruzar(capsula((0, 0.004, 1.68), (0, 0.010, 2.05), 0.106, 0.102), plano((0, 0, -1), -1.752), plano((0, 0, 1), 1.968)), cruzar(elipsoide((0, -0.080, 1.756), (0.085, 0.066, 0.012)), plano((0, 1, 0), 0.0)), k=0.006)
    m.en_cabeza("negro", ch, (-0.13, -0.17, 1.72), (0.13, 0.14, 2.0), 0.0085, 900)
    m.en_cabeza("bronce", cruzar(capsula((0, 0.004, 1.68), (0, 0.010, 2.05), 0.1115, 0.1075), caja((0, -0.10, 1.86), (0.036, 0.05, 0.055), 0.012)), (-0.06, -0.14, 1.79), (0.06, -0.05, 1.95), 0.0065, 180)
    m.en_cabeza("blanco", cruzar(capsula((0, 0.004, 1.68), (0, 0.010, 2.05), 0.1105, 0.1065), franja((0, 0, 1), 1.785, 0.007)), (-0.13, -0.13, 1.76), (0.13, 0.14, 1.81), 0.0065, 260)
    pen = capsula((0, -0.098, 1.970), (0, -0.090, 2.070), 0.014, 0.021)
    m.en_cabeza("blanco", lambda p: pen(p) + 0.003 * np.sin(p[..., 2] * 260), (-0.04, -0.14, 1.93), (0.04, -0.05, 2.11), 0.0075, 220)
    m.en_cabeza("faja", capsula((0, -0.097, 1.960), (0, -0.096, 1.985), 0.0175), (-0.04, -0.14, 1.92), (0.04, -0.05, 2.02), 0.0075, 110)

    # el mosquete, en bandolera: boca arriba y a la derecha
    eje = Matrix.Rotation(math.radians(24), 4, "Y") @ Vector((0, 0, 1))
    armas.colgar(m, armas.mosquete(), animaciones.marco(Vector((-0.02, y + 0.088, 1.27)) - eje * 0.24, eje, (0, 1, 0)))


def soldado_b(m):
    """Otro infante: más ancho, pelirrojo y con más años; así la patrulla no es un ejército de clones."""
    soldado(m, {"caucasian-male-young": 0.55, "caucasian-male-old": 0.45, "universal-male-young-maxmuscle-averageweight": 0.4, "head-square": 0.5, "nose-hump-incr": 0.6, "chin-jaw-drop-incr": 0.3, "mouth-scale-horiz-incr": 0.4},
            pelo=(0.36, 0.16, 0.065), patillas=2.0, sombra_barba=0.6, arrugas=0.45, semilla=5, iris=(0.24, 0.32, 0.24))


def dragon(m):
    """Dragón ligero del 20.º: chaqueta azul corta, casco Tarleton con cresta de oso, botas altas, sable y carabina."""
    m.encarnar({"caucasian-male-young": 0.8, "caucasian-male-old": 0.2, "male-young-averagemuscle-averageweight-idealproportions": 0.6, "head-rectangular": 0.4, "nose-greek-incr": 0.3, "chin-prominent-incr": 0.3, "cheek-bones-incr": 0.4},
               (0.67, 0.475, 0.375), pelo=(0.16, 0.10, 0.06), patillas=2.4, sombra_barba=0.5, rojo=1.4, iris=(0.20, 0.27, 0.32), semilla=8, tapa=1.72)
    manos(m, "blanco")
    d = casaca(m, 0.86, mat="casaca_azul", con_faldon=False)
    pantalon(m, "blanco", hasta=0.42, caras=2400, amp=0.0040, arriba=0.992)
    botas(m, "negro", alto=0.53, ancho=0.016)
    # alamares blancos: cordones de lado a lado del pecho
    al = [cruzar(inflar(d, 0.0085), franja((0, 0, 1), z, 0.0055), plano((0, 1, 0), 0.0), lambda p, z=z: np.abs(p[..., 0]) - (0.052 + 0.115 * (z - 1.08))) for z in np.arange(1.09, 1.45, 0.034)]
    m.parte("blanco", unir(*al, k=0.001), (-0.12, -0.24, 1.07), (0.12, -0.02, 1.46), 0.0058, TRONCO, 0.055, 2200)
    # bandolera de la carabina y cinturón del sable
    cr = cruzar(inflar(d, 0.0155), franja((0.80, 0, 0.60), 0.60 * 1.245, 0.026), plano((0, 0, -1), -1.03), lambda p: np.abs(p[..., 0]) - 0.165)
    m.parte("blanco", cr, (-0.25, -0.24, 1.02), (0.25, 0.24, 1.55), 0.0090, TRONCO, 0.055, 900)
    m.parte("blanco", cruzar(inflar(d, 0.0125), franja((0, 0, 1), 1.030, 0.020), lambda p: np.abs(p[..., 0]) - 0.24), (-0.24, -0.24, 0.99), (0.24, 0.22, 1.07), 0.0088, ["DEF-hips", "DEF-spine.001"], 0.08, 700)
    m.parte("bronce", caja((0, frente(d, 0.0, 1.03) - 0.014, 1.030), (0.026, 0.006, 0.022), 0.006), (-0.04, -0.26, 0.99), (0.04, 0.0, 1.07), 0.0065, ["DEF-spine.001"], caras=140)
    # casco Tarleton: cuero negro, visera, turbante y cresta de oso de adelante hacia atrás
    casco = cruzar(elipsoide((0, 0.006, 1.795), (0.114, 0.134, 0.122)), plano((0, 0, -1), -1.752))
    visera = cruzar(elipsoide((0, -0.085, 1.758), (0.096, 0.092, 0.013)), plano((0, 1, 0), -0.02))
    m.en_cabeza("negro", unir(casco, visera, k=0.008), (-0.14, -0.20, 1.72), (0.14, 0.17, 1.94), 0.0085, 1000)
    turb = lambda p: np.hypot(np.maximum(np.abs(np.hypot(p[..., 0] / 0.118, (p[..., 1] - 0.006) / 0.138) - 1) * 0.125 - 0.004, 0), np.maximum(np.abs(p[..., 2] - 1.785) - 0.014, 0)) - 0.0085 + 0.0035 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 22 + p[..., 2] * 160)
    m.en_cabeza("faja", turb, (-0.15, -0.16, 1.75), (0.15, 0.17, 1.82), 0.0072, 900)
    def cresta(p):
        """Arco de piel por el medio del casco, de la frente a la nuca."""
        y, z = p[..., 1] - 0.012, p[..., 2] - 1.795
        a = np.arctan2(z, y)
        r = np.hypot(y / 1.10, z)
        medio = np.clip(a, -0.25, 2.75)
        cy, cz = 0.150 * np.cos(medio) * 1.10, 0.150 * np.sin(medio)
        q = np.sqrt((p[..., 0] / 0.80) ** 2 + (y - cy) ** 2 + (z - cz) ** 2)
        return (q - 0.050 + 0.0095 * np.sin(a * 46 + p[..., 0] * 90) * np.sin(p[..., 0] * 120 + r * 70) + 0.006 * np.sin(a * 23 + r * 140)) * 0.8
    m.en_cabeza("piel_oso", cresta, (-0.07, -0.24, 1.72), (0.07, 0.26, 2.02), 0.0080, 1700)
    m.en_cabeza("bronce", cruzar(inflar(casco, 0.0045), plano((0, 1, 0), 0.0), franja((0, 0, 1), 1.826, 0.010)), (-0.13, -0.16, 1.80), (0.13, 0.02, 1.85), 0.0065, 260)
    pen = capsula((0.118, -0.010, 1.80), (0.122, -0.004, 1.985), 0.012, 0.021)
    m.en_cabeza("blanco", lambda p: pen(p) + 0.003 * np.sin(p[..., 2] * 260), (0.08, -0.05, 1.77), (0.16, 0.04, 2.03), 0.0075, 220)

    def sable(c):
        rot = Matrix.Rotation(math.radians(-10), 4, "Y") @ Matrix.Rotation(math.radians(34), 4, "X")
        eje = rot @ Vector((0, 0, 1))
        o = Vector((0.222, 0.06, 0.95))
        c.cilindro("gris", o - eje * 0.40, 0.018, 0.84, lados=8, rot=rot)
        for k in (0.08, 0.36, 0.78):
            c.cilindro("bronce", o - eje * k, 0.021, 0.030, lados=8, rot=rot)
        c.cilindro("negro", o + eje * 0.09, 0.013, 0.13, lados=7, rot=rot)
        caja_girada(c, "bronce", o + eje * 0.022, (0.09, 0.04, 0.012), rot=rot)
        c.cilindro("bronce", o + eje * 0.09 + Vector((0.034, 0, 0)), 0.006, 0.13, lados=5, rot=rot)
    m.pieza("DEF-hips", sable)
    eje = Matrix.Rotation(math.radians(30), 4, "Y") @ Vector((0, 0, 1))
    armas.colgar(m, armas.carabina(), animaciones.marco(Vector((-0.02, m.atras + 0.030, 1.25)) - eje * 0.16, eje, (0, 1, 0)))


def oficial(m):
    """Oficial: faldones largos, charreteras, faja carmesí, bicornio, botas con vuelta y sable."""
    m.encarnar({"caucasian-male-young": 0.35, "caucasian-male-old": 0.65, "male-young-averagemuscle-averageweight-idealproportions": 0.5, "head-rectangular": 0.5, "nose-greek-incr": 0.4, "nose-scale-vert-incr": 0.5, "chin-prominent-incr": 0.4, "mouth-scale-horiz-decr": 0.3},
               (0.68, 0.49, 0.395), pelo=(0.42, 0.38, 0.33), cano=0.75, patillas=2.4, sombra_barba=0.22, arrugas=0.7, rojo=1.3, iris=(0.26, 0.33, 0.38), semilla=4, tapa=1.72)
    manos(m, "blanco")
    d = casaca(m, 0.56, True)
    m.parte("pelo_cano", capsula((0, 0.095, 1.60), (0, 0.112, 1.46), 0.017, 0.010), (-0.05, 0.05, 1.42), (0.05, 0.16, 1.65), 0.0075, ["DEF-head"], caras=160)
    m.parte("ojo", capsula((0, 0.098, 1.578), (0, 0.101, 1.560), 0.021), (-0.05, 0.05, 1.52), (0.05, 0.15, 1.62), 0.0075, ["DEF-head"], caras=120)
    pantalon(m, "blanco", hasta=0.40, caras=2300, amp=0.0035, arriba=0.992)
    botas(m, "negro", alto=0.50, vuelta="cuero")
    faja = cruzar(inflar(d, 0.010), franja((0, 0, 1), 1.055, 0.040), lambda p: np.abs(p[..., 0]) - 0.24)
    yf = frente(d, 0.12, 1.05)
    nudo = unir(capsula((0.120, yf - 0.012, 1.04), (0.145, yf + 0.005, 0.80), 0.017, 0.026), capsula((0.130, yf - 0.008, 1.04), (0.175, yf + 0.03, 0.84), 0.015, 0.024), k=0.01)
    m.parte("faja", lambda p: unir(faja, nudo, k=0.01)(p) + 0.0022 * np.sin(p[..., 2] * 330 + 2 * np.sin(p[..., 0] * 22)), (-0.24, -0.24, 0.76), (0.26, 0.22, 1.12), 0.0088, ["DEF-hips", "DEF-spine.001"], 0.08, 1300)
    ch = []
    zh = 1.52
    while float(d(V([[0.19, 0.045, zh]]))[0]) > 0:
        zh -= 0.002
    for s in (1, -1):
        ch.append(unir(capsula((s * 0.105, 0.030, zh + 0.022), (s * 0.190, 0.048, zh + 0.008), 0.015, 0.022), elipsoide((s * 0.214, 0.050, zh + 0.004), (0.038, 0.050, 0.016)), k=0.015))
        for k in range(13):
            a = -1.75 + k * 0.29
            x, y = s * (0.214 + 0.036 * math.cos(a)), 0.050 + 0.047 * math.sin(a)
            ch.append(capsula((x, y, zh), (x + s * 0.005, y, zh - 0.046), 0.0060))
    m.parte("bronce", unir(*ch, k=0.003), (-0.3, -0.04, zh - 0.07), (0.3, 0.14, zh + 0.06), 0.0068, ["DEF-upper_arm.L", "DEF-upper_arm.R", "DEF-shoulder.L", "DEF-shoulder.R", "DEF-spine.003"], 0.08, 2000)
    banda = cruzar(inflar(d, 0.0150), franja((0.80, 0, 0.60), 0.60 * 1.245, 0.020), plano((0, 0, -1), -1.03), lambda p: np.abs(p[..., 0]) - 0.175)
    m.parte("blanco", banda, (-0.25, -0.24, 1.02), (0.25, 0.24, 1.55), 0.0090, TRONCO, 0.055, 900)

    # bicornio de través
    def bic(p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        alto = 1.795 + 0.125 * np.clip(1 - (x / 0.215) ** 2, 0, 1) ** 0.6
        esp = 0.018 + 0.090 * np.clip(1 - (x / 0.125) ** 2, 0, 1) ** 0.5 * np.clip((1.90 - z) / 0.14, 0, 1)
        caida = 0.045 * (np.abs(x) / 0.21) ** 2
        d = np.maximum(np.abs(y - 0.004) - esp, z - alto)
        d = np.maximum(d, (1.752 - caida) - z)
        return np.maximum(d, np.abs(x) - 0.215) * 0.7
    m.en_cabeza("negro", bic, (-0.24, -0.14, 1.68), (0.24, 0.15, 1.97), 0.0088, 1200)
    borde = lambda p: np.maximum(np.abs(bic(p)) - 0.006, np.abs(p[..., 2] - (1.795 + 0.125 * np.clip(1 - (p[..., 0] / 0.215) ** 2, 0, 1) ** 0.6)) - 0.009)
    m.en_cabeza("bronce", borde, (-0.24, -0.06, 1.75), (0.24, 0.07, 1.96), 0.0070, 900)
    m.en_cabeza("ojo", elipsoide((0.05, -0.088, 1.862), (0.032, 0.012, 0.032)), (0.0, -0.12, 1.82), (0.1, -0.06, 1.91), 0.0065, 160)
    m.en_cabeza("bronce", unir(capsula((0.05, -0.097, 1.862), (0.056, -0.094, 1.80), 0.006), elipsoide((0.05, -0.102, 1.862), (0.010, 0.007, 0.010)), k=0.003), (0.0, -0.12, 1.78), (0.1, -0.07, 1.89), 0.005, 140)
    pen = capsula((0.06, -0.072, 1.905), (0.072, -0.062, 2.03), 0.015, 0.022)
    m.en_cabeza("blanco", lambda p: pen(p) + 0.003 * np.sin(p[..., 2] * 250), (0.02, -0.12, 1.87), (0.12, -0.02, 2.08), 0.0075, 240)

    def sable(c):
        rot = Matrix.Rotation(math.radians(-12), 4, "Y") @ Matrix.Rotation(math.radians(26), 4, "X")
        eje = rot @ Vector((0, 0, 1))
        o = Vector((0.225, 0.05, 0.93))
        c.cilindro("negro", o - eje * 0.36, 0.017, 0.76, lados=8, rot=rot)
        for k in (0.05, 0.3, 0.72):
            c.cilindro("bronce", o - eje * k, 0.020, 0.035, lados=8, rot=rot)
        c.cilindro("blanco", o + eje * 0.09, 0.013, 0.13, lados=7, rot=rot)
        caja_girada(c, "bronce", o + eje * 0.022, (0.09, 0.04, 0.012), rot=rot)
        c.cilindro("bronce", o + eje * 0.09 + Vector((0.032, 0, 0)), 0.006, 0.13, lados=5, rot=rot)
    m.pieza("DEF-hips", sable)
    # la pistola, metida en la faja del lado derecho
    armas.colgar(m, armas.pistola(), animaciones.marco((-0.075, frente(d, -0.075, 1.08) - 0.026, 1.095), (0.92, -0.10, -0.42), (0.4, 0.1, 1)), "DEF-spine.001")


def sombrero(m, mat, ala, copa_alto, copa_r, cinta=None, caida=0.014, z=1.775, voxel=0.0092, golpe=0.0):
    """Sombrero de ala ancha: copa redondeada y ala con ondulación."""
    def f(p):
        x, y, q = p[..., 0], p[..., 1] - 0.006, p[..., 2]
        r = np.sqrt(x * x + y * y)
        a = np.arctan2(y, x)
        k = r / ala
        zz = z + caida * np.cos(2 * a) * k ** 2 - 0.02 * k ** 2 + golpe * k ** 3 * (np.sin(3 * a + 0.7) + 0.6 * np.sin(5 * a))
        disco = np.maximum(np.abs(q - zz) - 0.0065, r - ala * (1 + 0.02 * np.sin(5 * a + 1)))
        return disco * 0.9
    copa = cruzar(unir(elipsoide((0, 0.006, z + copa_alto * 0.42), (copa_r, copa_r * 1.1, copa_alto * 0.62)), capsula((0, 0.006, z), (0, 0.006, z + copa_alto * 0.35), copa_r * 1.02, copa_r * 0.95), k=0.03), plano((0, 0, -1), -(z - 0.03)))
    copa = restar(copa, capsula((0, -0.10, z + copa_alto * 1.08), (0, 0.10, z + copa_alto * 1.08), 0.022), k=0.03)
    cp = lambda p: copa(p) + golpe * 0.35 * (cabeza.fbm(p, 16, 2) - 0.5)
    m.en_cabeza(mat, unir(f, cp, k=0.012), (-ala - 0.02, -ala - 0.02, z - 0.07), (ala + 0.02, ala + 0.03, z + copa_alto + 0.05), voxel, 2000)
    if cinta:
        c = cruzar(capsula((0, 0.006, z), (0, 0.006, z + copa_alto * 0.5), copa_r * 1.12, copa_r * 1.10), franja((0, 0, 1), z + 0.026, 0.012))
        m.en_cabeza(cinta, c, (-0.14, -0.14, z), (0.14, 0.15, z + 0.06), 0.0080, 320)


def mangas_cortas(m, mat, d, hasta, amp=0.006, vuelo=0.0, z0=-0.99, caras=4600):
    """Camisa arremangada: el rollo de tela queda marcado donde termina."""
    rollos = [cruzar(inflar(m.cuerpo_f, 0.019 + vuelo), franja((1, 0, 0), s * (hasta - 0.018), 0.024)) for s in (1, -1)]
    b = unir(lambda p: d(p) - vuelo * np.clip((np.abs(p[..., 0]) - 0.2) / 0.2, 0, 1), *rollos, k=0.008)
    f = lambda p: b(p) + brazos_arrugados(p, amp) + tela(p, 0.0032, (8, 8, 5), 3.0)
    f = cruzar(f, plano((0, 0, -1), z0), plano((0, 0, 1), 1.492), lambda p: np.abs(p[..., 0]) - hasta)
    m.parte(mat, f, (-hasta - 0.03, -0.24, -z0 - 0.03), (hasta + 0.03, 0.24, 1.56), 0.0100, TRONCO + BRAZOS, 0.055, caras)


def panuelo(m, z0=1.462, z1=1.522, e=0.018, largo=0.10):
    cu = cruzar(inflar(m.cuerpo_f, e), plano((0, 0, -1), -z0), plano((0, 0, 1), z1), lambda p: np.hypot(p[..., 0], p[..., 1] - 0.005) - 0.094)
    y = frente(cu, 0.0, (z0 + z1) / 2)
    f = unir(cu, elipsoide((0, y - 0.006, z0 + 0.018), (0.020, 0.016, 0.017)), capsula((0, y - 0.004, z0 + 0.01), (0.026, y - 0.030, z0 - largo), 0.013, 0.012), capsula((0, y - 0.004, z0 + 0.01), (-0.022, y - 0.028, z0 - largo * 0.85), 0.013, 0.011), k=0.010)
    m.parte("faja", lambda p: f(p) + 0.0028 * np.sin(p[..., 2] * 260 + 3 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 2 + 0.7)), (-0.12, -0.24, z0 - largo - 0.03), (0.12, 0.13, z1 + 0.03), 0.0078, ["DEF-neck", "DEF-spine.003"], 0.06, 900)


def pocero(m):
    """Bautista: camisa arremangada, chaleco, pañuelo rojo, soga al hombro, pala y barba de una semana."""
    m.encarnar({"caucasian-male-young": 0.6, "caucasian-male-old": 0.4, "universal-male-young-maxmuscle-averageweight": 0.55, "male-young-averagemuscle-averageweight-idealproportions": 0.4, "head-square": 0.35, "nose-hump-incr": 0.5, "nose-width2-incr": 0.4, "chin-width-incr": 0.5, "eyebrows-trans-down": 0.4},
               (0.585, 0.395, 0.285), pelo=(0.115, 0.075, 0.05), barba=0.0065, sombra_barba=1.0, arrugas=0.5, semilla=2, tapa=1.72, grosor=1.03)
    m.desnudo(lambda p: np.abs(p[:, 0]) > 0.47, 4200)
    d = torso(m, 0.012, 0.160, 0.142, 0.148)
    mangas_cortas(m, "camisa_ocre", d, 0.535)
    chaleco = cruzar(inflar(d, 0.015), lambda p: np.where(p[..., 1] < 0, (0.024 + 0.13 * np.clip(p[..., 2] - 1.15, 0, 1)) - np.abs(p[..., 0]), -1.0), lambda p: np.abs(p[..., 0]) - (0.180 - 0.045 * np.clip((p[..., 2] - 1.27) / 0.12, 0, 1)), plano((0, 0, -1), -1.000), plano((0, 0, 1), 1.505))
    m.parte("chaleco", lambda p: chaleco(p) + tela(p, 0.003, (10, 10, 6), 1.0), (-0.22, -0.24, 0.98), (0.22, 0.24, 1.56), 0.0092, TRONCO, 0.055, 2600)
    bt = []
    for z in (1.03, 1.075, 1.12):
        bt.append(elipsoide((0.034, frente(chaleco, 0.034, z), z), (0.008, 0.006, 0.008)))
    m.parte("bronce", unir(*bt, k=0.001), (0.0, -0.25, 1.0), (0.07, -0.02, 1.15), 0.0055, TRONCO, 0.055, 160)
    panuelo(m)
    pantalon(m, "calzon", hasta=0.30, caras=2900, amp=0.0075, suelto=0.012, e=0.013)
    botas(m, "cuero", alto=0.36)
    m.parte("cuero", cruzar(inflar(d, 0.016), franja((0, 0, 1), 1.010, 0.020), lambda p: np.abs(p[..., 0]) - 0.24), (-0.22, -0.24, 0.97), (0.22, 0.24, 1.05), 0.0085, ["DEF-hips", "DEF-spine.001"], 0.08, 560)
    y = frente(inflar(d, 0.016), 0, 1.01)
    m.parte("bronce", restar(caja((0, y, 1.010), (0.026, 0.008, 0.023), 0.005), caja((0, y - 0.01, 1.010), (0.015, 0.012, 0.012), 0.003), k=0.002), (-0.04, y - 0.02, 0.97), (0.04, y + 0.02, 1.05), 0.0055, ["DEF-hips"], caras=200)
    # rollo de soga en bandolera: tres vueltas con el torcido marcado
    ch2 = inflar(d, 0.021)

    def soga(p):
        t = p[..., 0] * 0.78 + p[..., 2] * 0.62 - 0.62 * 1.24
        v = np.clip(np.abs(t / 0.0265) - 0.0, 0, 1.6)
        fr = np.abs(((t / 0.0265 + 0.5) % 1.0) - 0.5) * 2          # 0 en el lomo de cada vuelta, 1 entre dos
        tor = 0.0012 * np.sin((p[..., 0] * 0.62 - p[..., 2] * 0.78) * 330 + t * 180 + p[..., 1] * 240)
        return np.maximum(np.maximum(d(p) - 0.034 + 0.012 * fr ** 2 + tor, 0.004 - d(p)), np.abs(t) - 0.0385 + v * 0)
    m.parte("paja", cruzar(soga, lambda p: np.abs(p[..., 0]) - 0.24), (-0.26, -0.28, 0.98), (0.26, 0.28, 1.60), 0.0080, TRONCO, 0.055, 3000)
    sombrero(m, "cuero", 0.205, 0.112, 0.096, cinta="ojo", caida=0.022, golpe=0.010)
    ya = frente(ch2, 0.0, 1.24, 0.32, -1) + 0.028

    eje = Matrix.Rotation(math.radians(-26), 4, "Y") @ Vector((0, 0, 1))
    armas.colgar(m, armas.pala(), animaciones.marco((0.0, ya, 1.22), -eje, (0, 1, 0)))


def aguatero(m):
    """Benito: camisa blanca suelta, calzón azul arremangado, faja roja, descalzo y sombrero de paja."""
    m.encarnar({"african-male-young": 1.0, "universal-male-young-maxmuscle-averageweight": 0.35, "male-young-averagemuscle-averageweight-idealproportions": 0.6, "head-oval": 0.4, "cheek-bones-incr": 0.6},
               (0.335, 0.205, 0.138), mat_piel="piel_oscura", pelo=(0.035, 0.028, 0.024), labios=(0.35, 0.185, 0.155), sombra_barba=0.35, patillas=0.4, semilla=3, tapa=1.72, rojo=0.5, iris=(0.10, 0.055, 0.03))
    m.desnudo(lambda p: np.abs(p[:, 0]) > 0.50, 3900)
    m.desnudo(lambda p: p[:, 2] < 0.52, 3600)
    m.desnudo(lambda p: (p[:, 2] > 1.30) & (np.abs(p[:, 0]) < 0.09) & (p[:, 1] < 0.0) & (p[:, 2] < 1.47), 260)
    d = torso(m, 0.015, 0.154, 0.134, 0.142)
    cu = restar(d, capsula((0, -0.20, 1.52), (0, -0.155, 1.37), 0.050, 0.008), k=0.012)
    mangas_cortas(m, "camisa", cu, 0.585, 0.0075, vuelo=0.010)
    faldon(m, "camisa", 1.04, 0.90, atras=False, vuelo=0.025, caras=800, amp=0.010)
    pantalon(m, "azul", hasta=0.45, caras=2600, amp=0.0070, e=0.014, suelto=0.020)
    vueltas = cruzar(unir(inflar(m.cuerpo_f, 0.026), *(capsula((s * 0.093, 0.004, 0.55), (s * 0.093, 0.012, 0.40), 0.082) for s in (1, -1)), k=0.01), franja((0, 0, 1), 0.468, 0.022), lambda p: np.abs(p[..., 0]) - 0.25, lambda p: 0.006 - np.abs(p[..., 0]))
    m.parte("azul", vueltas, (-0.22, -0.14, 0.43), (0.22, 0.15, 0.51), 0.0095, PIERNAS, 0.05, 640)
    faja = cruzar(inflar(d, 0.014), franja((0, 0, 1), 1.040, 0.036), lambda p: np.abs(p[..., 0]) - 0.24)
    y = frente(faja, -0.10, 1.04)
    fj = unir(faja, capsula((-0.105, y, 1.03), (-0.130, y - 0.018, 0.80), 0.018, 0.026), k=0.012)
    m.parte("faja", lambda p: fj(p) + 0.0024 * np.sin(p[..., 2] * 330 + 2.5 * np.sin(p[..., 0] * 20)), (-0.24, -0.26, 0.76), (0.24, 0.24, 1.10), 0.0088, ["DEF-hips", "DEF-spine.001"], 0.08, 1200)
    # el rodete de trapo con que apoya la vasija, al hombro
    ro = cruzar(inflar(d, 0.020), franja((1, 0, 0), 0.138, 0.034), plano((0, 0, -1), -1.40), plano((0, 0, 1), 1.565))
    m.parte("blanco", lambda p: ro(p) + 0.003 * np.sin(p[..., 0] * 230 + 2 * np.sin(p[..., 2] * 14)), (0.05, -0.24, 1.36), (0.2, 0.24, 1.60), 0.0088, TRONCO, 0.055, 520)
    panuelo(m, 1.468, 1.515, 0.013, 0.06)

    # sombrero de paja cónico, bien visible desde arriba: trenza en espiral y borde deshilachado
    def paja(p):
        a = np.arctan2(p[..., 1] - 0.004, p[..., 0])
        r = np.sqrt(p[..., 0] ** 2 + (p[..., 1] - 0.004) ** 2)
        z = np.minimum(1.905 - 0.62 * r - 0.07 * np.clip(r - 0.10, 0, 1), 1.872)
        z = z + 0.0022 * np.sin(r * 2 * np.pi / 0.021 + a) + 0.006 * np.sin(3 * a + 0.5) * (r / 0.2) ** 2
        return np.maximum(np.abs(p[..., 2] - z) - 0.009, r - 0.218 - 0.0022 * np.sin(a * 23) - 0.0022 * np.sin(a * 41)) * 0.75
    m.en_cabeza("paja", paja, (-0.24, -0.24, 1.72), (0.24, 0.25, 1.91), 0.0085, 2200)
    # el porrón de barro cuelga atrás, con una correa cruzada
    co = cruzar(inflar(d, 0.022), franja((-0.80, 0, 0.60), 0.60 * 1.235, 0.013), plano((0, 0, -1), -1.02), lambda p: np.abs(p[..., 0]) - 0.17)
    m.parte("cuero", co, (-0.25, -0.24, 1.0), (0.25, 0.24, 1.55), 0.0082, TRONCO, 0.055, 800)
    armas.colgar(m, armas.porron(), animaciones.marco((-0.185, 0.190, 1.015), (0, 1, 0.05), (-0.10, 0, 1)), "DEF-hips")


def pollera(m, mat, z0, z1, *, vuelo=0.115, amp=0.010, tablas=17, afuera=0.0, grueso=0.0105, caras=3600, angulo=None, voxel=0.0115):
    """Pollera fruncida en la cintura: sigue la cadera, abre hacia el ruedo y acompaña las piernas.
    Con `angulo`, solo el paño de adelante (el delantal)."""
    cad = m.c.v[:13380]
    cad = cad[(np.abs(cad[:, 2] - 0.93) < 0.05) & (np.abs(cad[:, 0]) < 0.3)]
    cin = m.c.v[:13380]
    cin = cin[(np.abs(cin[:, 2] - 1.08) < 0.03) & (np.abs(cin[:, 0]) < 0.22)]
    ex = lambda q: (np.abs(q[:, 0]).max(), (q[:, 1].max() - q[:, 1].min()) / 2, (q[:, 1].max() + q[:, 1].min()) / 2)
    (ax, ay, ac), (bx, by, bc) = ex(cad), ex(cin)

    def f(p):
        z = p[..., 2]
        h = np.clip((1.08 - z) / 0.15, 0, 1)
        h = h * h * (3 - 2 * h)                       # de la cintura a la cadera
        t = np.clip((0.95 - z) / (0.95 - 0.06), 0, 1)
        rx = bx + 0.020 + (ax - bx + 0.018) * h + vuelo * t ** 0.85 + afuera
        ry = by + 0.020 + (ay - by + 0.018) * h + vuelo * 1.12 * t ** 0.85 + afuera
        yc = bc + (ac - bc) * h + 0.012 * t
        a = np.arctan2(p[..., 1] - yc, p[..., 0])
        q = np.sqrt((p[..., 0] / rx) ** 2 + ((p[..., 1] - yc) / ry) ** 2)
        onda = 0.62 * np.sin(a * tablas + 1.7 * np.sin(a * 3 + 0.8) + z * 1.6) + 0.38 * np.sin(a * 7 + 1.1 * np.sin(a * 2) - z * 2.2)
        q = q - amp * (0.35 + 1.15 * t) * onda / np.minimum(rx, ry)
        d = np.abs(q - 1) * np.minimum(rx, ry) * 0.92 - grueso
        d = np.maximum(np.maximum(d, z - z0), z1 + 0.007 * np.sin(a * 5 + 1) - z)
        if angulo:
            b = np.abs(np.arctan2(p[..., 0], -(p[..., 1] - yc)))
            d = np.maximum(d, (b - angulo * (0.72 + 0.28 * t)) * rx)
        return d

    def pesos(v):
        z = v[:, 2]
        w = np.clip((0.97 - z) / 0.42, 0, 1) ** 1.2 * 0.66
        ca = np.clip((0.52 - z) / 0.42, 0, 1) * 0.30
        l = np.clip(0.5 + v[:, 0] / 0.30, 0, 1)
        l = l * l * (3 - 2 * l)
        return np.stack([1 - w, w * l * (1 - ca), w * (1 - l) * (1 - ca), w * l * ca, w * (1 - l) * ca], 1)
    m.parte(mat, f, (-0.42, -0.42, z1 - 0.03), (0.42, 0.44, z0 + 0.02), voxel, ["DEF-hips", "DEF-thigh.L", "DEF-thigh.R", "DEF-shin.L", "DEF-shin.R"], caras=caras, pesos=pesos)


def pulpera(m):
    """Rufina: camisa de lienzo, corpiño ciruela, pollera azul petróleo con enagua, delantal, rebozo ocre,
    rodete con peineta y el porrón de caña colgado de la cintura."""
    m.encarnar({"caucasian-female-young": 0.72, "caucasian-female-old": 0.28, "female-young-averagemuscle-averageweight-idealproportions": 0.35, "cheek-bones-incr": 0.35, "head-oval": 0.3},
               (0.60, 0.415, 0.305), pelo=(0.070, 0.042, 0.030), labios=(0.50, 0.205, 0.175), sombra_barba=0.0, patillas=0.0, recogido=True, cejas=0.62, largo_pelo=0.013, arrugas=0.18, rojo=1.25, iris=(0.13, 0.075, 0.035), semilla=9, grosor=1.0, cabeza_k=1.03, manos=0.97)
    m.desnudo(lambda p: np.abs(p[:, 0]) > 0.45, 4200)
    m.desnudo(lambda p: (p[:, 2] > 1.25) & (np.abs(p[:, 0]) < 0.15) & (p[:, 1] < 0.02) & (p[:, 2] < 1.446), 700)
    d = torso(m, 0.011, 0.150, 0.118, 0.135)
    # escote redondo, con la jareta fruncida
    esc = restar(d, elipsoide((0, -0.17, 1.475), (0.112, 0.16, 0.088)), k=0.010)
    mangas_cortas(m, "camisa", esc, 0.510, 0.0085, vuelo=0.020, caras=5000)
    # corpiño ajustado, con el cordón que lo cierra adelante
    alto = lambda p: 1.300 + 0.05 * np.clip(np.abs(p[..., 0]) / 0.15, 0, 1) ** 2 + 0.045 * np.clip((p[..., 1] - 0.02) / 0.08, 0, 1)
    co = lambda p: np.maximum(np.maximum(np.maximum(d(p) - 0.0125, 1.025 - 0.030 * np.clip(1 - np.abs(p[..., 0]) / 0.10, 0, 1) * (p[..., 1] < 0) - p[..., 2]), p[..., 2] - alto(p)), 0.001 - d(p))
    co = cruzar(co, lambda p: np.abs(p[..., 0]) - 0.21, lambda p: np.where(p[..., 1] < 0, 0.010 + 0.022 * np.clip((p[..., 2] - 1.03) / 0.27, 0, 1) - np.abs(p[..., 0]), -1.0))
    m.parte("corpino", lambda p: co(p) + tela(p, 0.0018, (10, 10, 6), 2.0), (-0.23, -0.26, 0.97), (0.23, 0.24, 1.42), 0.0088, TRONCO, 0.055, 2400)
    tir = [cruzar(inflar(d, 0.0125), franja((1, 0, 0), s * 0.112, 0.017), plano((0, 0, -1), -1.31), plano((0, 0, 1), 1.505)) for s in (1, -1)]
    m.parte("corpino", unir(*tir, k=0.001), (-0.16, -0.26, 1.29), (0.16, 0.24, 1.60), 0.0088, TRONCO, 0.055, 620)
    cor = []
    for i in range(6):
        za, zb = 1.045 + i * 0.043, 1.045 + (i + 1) * 0.043
        for s in (1, -1):
            xa, xb = 0.022 + 0.014 * i / 6, 0.024 + 0.014 * i / 6
            cor.append(capsula((s * xa, frente(inflar(d, 0.0135), s * xa, za) - 0.002, za), (-s * xb, frente(inflar(d, 0.0135), -s * xb, zb) - 0.002, zb), 0.0036))
    m.parte("vivos", unir(*cor, k=0.001), (-0.06, -0.27, 1.02), (0.06, -0.04, 1.33), 0.0058, TRONCO, 0.055, 760)
    # cinta de terciopelo al cuello
    m.parte("corpino", cruzar(inflar(m.cuerpo_f, 0.0045), franja((0, 0.10, 1), 1.447, 0.006), lambda p: np.hypot(p[..., 0], p[..., 1] - 0.005) - 0.100), (-0.12, -0.14, 1.42), (0.12, 0.14, 1.48), 0.0055, ["DEF-neck", "DEF-spine.003"], 0.06, 420)
    # enagua, pollera y delantal
    m.desnudo(lambda p: p[:, 2] < 0.45, 1600)
    m.partes[-1] = ("blanco", *m.partes[-1][1:6], None)              # medias
    pollera(m, "blanco", 0.30, 0.055, afuera=-0.020, amp=0.008, tablas=13, caras=1300)
    pollera(m, "pollera", 1.085, 0.095, amp=0.0125, caras=5200)
    pollera(m, "delantal", 1.075, 0.360, afuera=0.025, amp=0.0100, grueso=0.0075, angulo=0.80, caras=1900, voxel=0.0100)
    cint = cruzar(inflar(d, 0.021), franja((0, 0, 1), 1.066, 0.017), lambda p: np.abs(p[..., 0]) - 0.24)
    ya = frente(inflar(d, 0.021), 0.0, 1.066, 0.32, -1)
    mono = unir(elipsoide((0, ya + 0.004, 1.066), (0.020, 0.016, 0.020)), elipsoide((0.055, ya + 0.012, 1.078), (0.045, 0.012, 0.024)), elipsoide((-0.055, ya + 0.012, 1.078), (0.045, 0.012, 0.024)),
                capsula((0.012, ya + 0.006, 1.05), (0.040, ya + 0.050, 0.86), 0.012, 0.017), capsula((-0.012, ya + 0.006, 1.05), (-0.034, ya + 0.050, 0.88), 0.012, 0.017), k=0.008)
    m.parte("delantal", unir(cint, mono, k=0.004), (-0.25, -0.27, 0.82), (0.25, 0.32, 1.12), 0.0088, ["DEF-hips", "DEF-spine.001"], 0.08, 1500)
    # zapatos bajos
    za = []
    for s in (1, -1):
        x = s * 0.093
        za.append(cruzar(unir(capsula((x, 0.045, 0.048), (x * 1.05, -0.09, 0.040), 0.036, 0.037), capsula((x * 1.05, -0.09, 0.034), (x * 1.10, -0.140, 0.030), 0.038, 0.029), k=0.02), plano((0, 0, -1), -0.004)))
    m.parte("negro", cruzar(unir(inflar(m.cuerpo_f, 0.007), *za, k=0.012), plano((0, 0, 1), 0.085)), (-0.2, -0.24, -0.02), (0.2, 0.15, 0.11), 0.0095, PIES, 0.05, 900)
    # rebozo: cae de los hombros, se cruza adelante y termina en flecos
    tubo = [capsula((s * 0.10, 0.034, 1.412), (s * 0.30, 0.058, 1.425), 0.086, 0.074) for s in (1, -1)]
    manto = unir(inflar(d, 0.022), *tubo, k=0.05)

    def reb(p):
        x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
        at = np.arctan2(y, p[..., 0])
        an = np.arctan2(z - 1.42, y - 0.05)
        t = np.clip((x - 0.14) / 0.20, 0, 1)
        g = np.abs(manto(p) - 0.006 * (1 - t) * np.sin(at * 11 + 1.4 * np.sin(z * 26)) - 0.007 * t * np.sin(an * 5 + 1.2 * np.sin(x * 14))) - 0.0065
        baja = np.where(y > 0, 1.10 + 0.55 * x, 1.190 + 0.55 * np.clip(x - 0.03, 0, 1))      # atrás baja en punta
        fle = 0.006 * np.sin(p[..., 0] * 46 + 2 * np.sin(y * 20))
        g = np.maximum(np.maximum(g, x - 0.305 - 0.010 * np.sin(an * 4)), baja + fle - z)
        g = np.maximum(g, np.where(y < 0.02, (0.022 + 0.36 * np.clip(z - 1.235, 0, 1)) - x, -1.0))       # abierto adelante
        return np.maximum(g, np.where(z > 1.44, np.maximum(0.108 - np.hypot(p[..., 0], y - 0.012), z - 1.500 - 0.6 * np.maximum(x - 0.10, 0)), -1.0))
    m.parte("rebozo", reb, (-0.37, -0.28, 1.05), (0.37, 0.30, 1.58), 0.0100, ["DEF-spine.003", "DEF-spine.002", "DEF-shoulder.L", "DEF-shoulder.R", "DEF-upper_arm.L", "DEF-upper_arm.R"], caras=3900)
    # rodete trenzado, peineta de carey y aros
    def rodete(p):
        q = p - V([0, 0.122, 1.738])
        r = np.sqrt(q[..., 0] ** 2 + q[..., 2] ** 2)
        a = np.arctan2(q[..., 2], q[..., 0])
        return elipsoide((0, 0.122, 1.738), (0.054, 0.046, 0.052))(p) - 0.0045 * np.sin(a * 2 + r * 150) * np.clip(r / 0.02, 0, 1)
    m.en_cabeza("pelo_negro", rodete, (-0.08, 0.06, 1.66), (0.08, 0.20, 1.82), 0.0062, 900)

    def peineta(p):
        q = p - V([0, 0.100, 1.768])
        a = np.arctan2(q[..., 2] + 0.02, q[..., 0])
        r = np.hypot(q[..., 0], q[..., 2] + 0.02)
        return np.maximum(np.maximum(np.abs(q[..., 1] - 0.20 * q[..., 2]) - 0.0042, r - 0.062 - 0.005 * np.abs(np.sin(a * 6))), 0.005 - q[..., 2])
    m.en_cabeza("bronce", peineta, (-0.09, 0.05, 1.755), (0.09, 0.15, 1.85), 0.0058, 520)
    # el porrón de caña y las llaves de la casa, a la cintura
    armas.colgar(m, armas.porron(), animaciones.marco((-0.215, 0.110, 0.985), (0, 1, 0.05), (-0.10, 0, 1)), "DEF-hips")

    def llaves(c):
        for k, (dx, dz) in enumerate(((0.0, 0.0), (0.014, -0.008), (-0.013, -0.004))):
            c.cilindro("hierro", (0.200 + dx, -0.085, 0.90 + dz), 0.0045, 0.085, lados=5)
            c.cilindro("hierro", (0.207 + dx, -0.085, 0.865 + dz), 0.010, 0.014, lados=6)
        c.cilindro("bronce", (0.200, -0.085, 0.955), 0.020, 0.008, lados=10, rot=Matrix.Rotation(math.pi / 2, 4, "X"))
    m.pieza("DEF-hips", llaves)


def vecino(m):
    """Un vecino cualquiera de 1807: camisa suelta, chaleco de lana cruda, calzón corto, faja y medias."""
    m.encarnar({"caucasian-male-young": 0.35, "caucasian-male-old": 0.65, "male-young-averagemuscle-averageweight-idealproportions": 0.7, "head-oval": 0.4, "nose-width2-incr": 0.5, "chin-width-incr": 0.2},
               (0.545, 0.365, 0.262), pelo=(0.095, 0.070, 0.055), barba=0.0045, sombra_barba=0.8, arrugas=0.8, semilla=14, grosor=1.02)
    m.desnudo(lambda p: np.abs(p[:, 0]) > 0.47, 3400)
    d = torso(m, 0.012, 0.156, 0.146, 0.150)
    mangas_cortas(m, "camisa", d, 0.560, 0.0080, vuelo=0.012, caras=3900)
    ch = cruzar(inflar(d, 0.015), lambda p: np.where(p[..., 1] < 0, (0.012 + 0.10 * np.clip(p[..., 2] - 1.20, 0, 1)) - np.abs(p[..., 0]), -1.0), lambda p: np.abs(p[..., 0]) - (0.180 - 0.045 * np.clip((p[..., 2] - 1.27) / 0.12, 0, 1)), plano((0, 0, -1), -0.985), plano((0, 0, 1), 1.505))
    m.parte("rebozo", lambda p: ch(p) + tela(p, 0.003, (10, 10, 6), 4.0), (-0.22, -0.24, 0.96), (0.22, 0.24, 1.56), 0.0095, TRONCO, 0.055, 2200)
    m.parte("faja", cruzar(inflar(d, 0.019), franja((0, 0, 1), 1.000, 0.036), lambda p: np.abs(p[..., 0]) - 0.24), (-0.23, -0.25, 0.95), (0.23, 0.25, 1.05), 0.0088, ["DEF-hips", "DEF-spine.001"], 0.08, 620)
    pantalon(m, "chaleco", hasta=0.44, caras=2300, amp=0.0070, suelto=0.014, e=0.013)
    m.desnudo(lambda p: p[:, 2] < 0.50, 1500)
    m.partes[-1] = ("blanco", *m.partes[-1][1:6], None)              # medias
    botas(m, "negro", alto=0.10, caras=900)


def vecina(m):
    """Una vecina: camisa ocre, pollera ciruela, delantal y pañuelo blanco a la cabeza."""
    m.encarnar({"caucasian-female-young": 0.35, "caucasian-female-old": 0.65, "female-young-averagemuscle-averageweight-idealproportions": 0.3, "head-square": 0.25, "nose-width2-incr": 0.35},
               (0.64, 0.455, 0.345), pelo=(0.16, 0.135, 0.12), labios=(0.50, 0.24, 0.20), sombra_barba=0.0, patillas=0.0, recogido=True, cejas=0.7, largo_pelo=0.012, arrugas=0.7, rojo=1.15, semilla=21, grosor=1.04, cabeza_k=1.02, manos=0.97)
    m.desnudo(lambda p: np.abs(p[:, 0]) > 0.45, 3400)
    m.desnudo(lambda p: (p[:, 2] > 1.30) & (np.abs(p[:, 0]) < 0.14) & (p[:, 1] < 0.02) & (p[:, 2] < 1.446), 500)
    d = torso(m, 0.012, 0.156, 0.136, 0.146)
    esc = restar(d, elipsoide((0, -0.17, 1.490), (0.095, 0.15, 0.070)), k=0.010)
    mangas_cortas(m, "camisa_ocre", esc, 0.500, 0.0085, vuelo=0.018, caras=4000)
    co = cruzar(inflar(d, 0.0125), plano((0, 0, -1), -1.020), plano((0, 0, 1), 1.310), lambda p: np.abs(p[..., 0]) - 0.21)
    m.parte("chaleco", lambda p: co(p) + tela(p, 0.0022, (10, 10, 6), 5.0), (-0.23, -0.26, 0.98), (0.23, 0.24, 1.36), 0.0095, TRONCO, 0.055, 1700)
    pollera(m, "corpino", 1.080, 0.080, amp=0.0125, caras=4000)
    pollera(m, "delantal", 1.070, 0.340, afuera=0.025, amp=0.0100, grueso=0.0075, angulo=0.90, caras=1500, voxel=0.0105)
    botas(m, "negro", alto=0.10, caras=700)
    pan = cruzar(inflar(m.cuerpo_f, 0.024), lambda p: 1.655 + 0.75 * np.clip(-p[..., 1] + 0.012, 0, 1) - p[..., 2], lambda p: np.hypot(p[..., 0], p[..., 1]) - 0.16)
    m.en_cabeza("blanco", lambda p: pan(p) + 0.0022 * np.sin(p[..., 2] * 90 + p[..., 0] * 40), (-0.15, -0.16, 1.62), (0.15, 0.18, 1.90), 0.0072, 1500)
    m.en_cabeza("blanco", unir(elipsoide((0, 0.125, 1.665), (0.022, 0.020, 0.018)), capsula((0.008, 0.13, 1.66), (0.035, 0.165, 1.56), 0.012, 0.015), capsula((-0.008, 0.13, 1.66), (-0.03, 0.16, 1.575), 0.012, 0.014), k=0.006), (-0.07, 0.08, 1.53), (0.07, 0.20, 1.70), 0.0068, 400)


def sereno(m):
    """El sereno: capote con esclavina, sombrero negro, barba cana, farol y chuzo."""
    m.encarnar({"caucasian-male-young": 0.1, "caucasian-male-old": 0.9, "universal-male-young-averagemuscle-maxweight": 0.25, "head-fat-incr": 0.35, "nose-point-width-incr": 0.6, "nose-volume-incr": 0.5, "cheek-volume-incr": 0.4},
               (0.61, 0.425, 0.325), pelo=(0.30, 0.27, 0.24), cano=0.9, barba=0.020, bigote=0.010, sombra_barba=0.8, arrugas=1.0, rojo=1.7, semilla=6, tapa=1.72, grosor=1.04)
    manos(m)
    d = torso(m, 0.017, 0.164, 0.154, 0.160)
    f = lambda p: d(p) - 0.004 * np.clip((np.abs(p[..., 0]) - 0.2) / 0.1, 0, 1) + brazos_arrugados(p, 0.007) + tela(p, 0.005, (7, 7, 4))
    f = cruzar(f, plano((0, 0, -1), -0.98), plano((0, 0, 1), 1.492), lambda p: np.abs(p[..., 0]) - 0.700)
    m.parte("capote", f, (-0.74, -0.25, 0.95), (0.74, 0.25, 1.57), 0.0108, TRONCO + BRAZOS, 0.055, 3900)
    faldon(m, "capote", 1.06, 0.36, atras=False, frente=True, vuelo=0.10, grueso=0.014, caras=2800, amp=0.012)

    # esclavina: capa corta que cubre los hombros y baja con los brazos hasta el codo
    tubo = [capsula((s * 0.10, 0.030, 1.405), (s * 0.44, 0.062, 1.425), 0.105, 0.098) for s in (1, -1)]
    manto = unir(inflar(d, 0.030), *tubo, k=0.06)

    def esc(p):
        x = np.abs(p[..., 0])
        an = np.arctan2(p[..., 2] - 1.42, p[..., 1] - 0.05)
        at = np.arctan2(p[..., 1], p[..., 0])
        t = np.clip((x - 0.14) / 0.25, 0, 1)
        ab = np.clip((1.46 - p[..., 2]) / 0.2, 0, 1) * (1 - t)
        g = manto(p) - 0.009 * t * np.sin(an * 6 + 1.3 * np.sin(x * 11)) - 0.007 * ab * np.sin(at * 13 + np.sin(at * 3))
        g = np.maximum(np.maximum(g, x - 0.425 - 0.012 * np.sin(an * 3)), 1.232 + 0.012 * np.sin(at * 7) - p[..., 2])
        return np.maximum(np.maximum(g, np.where(p[..., 2] > 1.44, np.maximum(0.096 - np.hypot(p[..., 0], p[..., 1] - 0.012), p[..., 2] - 1.515 - 0.6 * np.maximum(np.abs(p[..., 0]) - 0.10, 0)), -1.0)), 0.002 - d(p))
    m.parte("esclavina", esc, (-0.46, -0.28, 1.2), (0.46, 0.30, 1.58), 0.0105, ["DEF-spine.003", "DEF-spine.002", "DEF-shoulder.L", "DEF-shoulder.R", "DEF-upper_arm.L", "DEF-upper_arm.R"], caras=3400)
    panuelo(m, 1.475, 1.545, 0.026, 0.17)
    pantalon(m, "calzon", hasta=0.30, caras=1500)
    botas(m, "negro", alto=0.40)
    sombrero(m, "negro", 0.200, 0.145, 0.096, cinta="vivos", caida=0.012, golpe=0.006)

    def farol(c):
        x, y, z = -0.838, 0.062, 1.36
        # en la T el brazo es horizontal: el farol cuelga hacia el lado de la palma
        c.cilindro("hierro", (x, y, z - 0.03), 0.007, 0.10, lados=5)
        c.cono("hierro", (x, y, z - 0.10), 0.075, 0.012, 0.06, lados=8)
        c.cilindro("luz", (x, y, z - 0.21), 0.046, 0.15, lados=10)
        for k in range(4):
            a = k * math.pi / 2 + 0.78
            c.cilindro("hierro", (x + math.cos(a) * 0.056, y + math.sin(a) * 0.056, z - 0.21), 0.006, 0.17, lados=5)
        c.cilindro("hierro", (x, y, z - 0.30), 0.068, 0.025, lados=10)
    m.pieza("DEF-hand.R", farol)

    def chuzo(c):
        x, y, z = 0.830, 0.05, 1.40
        rot = Matrix.Rotation(math.pi / 2, 4, "X")
        c.cilindro("madera", (x, y - 0.10, z), 0.014, 1.75, lados=8, rot=rot)
        c.cono("hierro", (x, y - 1.05, z), 0.024, 0.0, 0.18, lados=6, rot=rot)
        c.cilindro("hierro", (x, y - 0.96, z), 0.022, 0.05, lados=8, rot=rot)
    m.pieza("DEF-hand.L", chuzo)


TIPOS = {"dragon": dragon, "soldado": soldado, "soldado_b": soldado_b, "oficial": oficial, "pocero": pocero, "aguatero": aguatero, "pulpera": pulpera, "vecino": vecino, "vecina": vecina, "sereno": sereno}


def aflojar(arm, accion, piernas=0.74, brazos=8.0, dedos=0.45):
    """Las esperas de la librería son de pelea (piernas abiertas, puños cerrados): se las lleva a una
    parada natural, con el peso en los pies y las manos sueltas."""
    d = arm.animation_data or arm.animation_data_create()
    for t in list(d.nla_tracks):
        d.nla_tracks.remove(t)
    d.action = accion
    if accion.slots:
        d.action_slot = accion.slots[0]
    esc = bpy.context.scene
    pb = arm.pose.bones
    uno = Quaternion()
    ini, fin = (int(x) for x in accion.frame_range)
    pies = [pb[f"DEF-{h}.{l}"] for h in ("foot", "toe") for l in "LR"]
    base = min(b.bone.head_local.z for b in pies)
    for f in range(ini, fin + 1):
        esc.frame_set(f)
        for h in ("thigh", "shin", "foot", "toe"):
            for l in "LR":
                b = pb[f"DEF-{h}.{l}"]
                b.rotation_quaternion = b.rotation_quaternion.slerp(uno, piernas)
        c = pb["DEF-hips"]
        giro0 = c.rotation_quaternion.copy()
        c.rotation_quaternion = giro0.slerp(uno, piernas)
        c.location = c.location * (1 - piernas)
        for b in pb:
            if "f_" in b.name or "thumb" in b.name:
                if "Torch" in accion.name:           # las dos manos llevan algo: siguen cerradas
                    continue
                b.rotation_quaternion = b.rotation_quaternion.slerp(uno, dedos)
        bpy.context.view_layer.update()
        for s, l in LADOS:
            if "Torch" in accion.name:
                continue
            b = pb[f"DEF-upper_arm.{l}"]
            o = b.matrix.translation.copy()
            b.matrix = Matrix.Translation(o) @ Matrix.Rotation(math.radians(s * brazos), 4, "Y") @ Matrix.Translation(-o) @ b.matrix
        bpy.context.view_layer.update()
        c.location.y += base - min(b.head.z for b in pies)
        for b in pb:
            if any(k in b.name for k in ("thigh", "shin", "foot", "toe", "hips", "upper_arm", "f_", "thumb")):
                b.keyframe_insert("rotation_quaternion", frame=f)
        for n in ("DEF-hips", "DEF-upper_arm.L", "DEF-upper_arm.R"):
            pb[n].keyframe_insert("location", frame=f)


def hueso_arma(arm, reposo, padre):
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    b = arm.data.edit_bones.new(animaciones.ARMA)
    b.head, b.tail = (0, 0, 0), (0, 0.2, 0)
    b.matrix = reposo
    b.parent = arm.data.edit_bones[padre]
    bpy.ops.object.mode_set(mode="OBJECT")
    arm.pose.bones[animaciones.ARMA].rotation_mode = "QUATERNION"


def crear(tipo, ruta_ual, carpeta):
    comun.escena_vacia()
    bpy.ops.import_scene.gltf(filepath=ruta_ual)
    for o in list(bpy.data.objects):
        if o.type == "MESH":
            bpy.data.objects.remove(o)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    m = Muneco(arm)
    TIPOS[tipo](m)
    if hasattr(m, "arma"):
        hueso_arma(arm, *m.arma)
    v, c = m.armar(tipo)
    propias = animaciones.crear(arm, tipo)
    # solo las animaciones que usa el juego, para que el archivo pese poco
    for accion in list(bpy.data.actions):
        if accion.name not in propias and accion.name not in GUARDADAS[tipo]:
            bpy.data.actions.remove(accion)
    for a in ("Idle_Loop", "Idle_Talking_Loop"):
        if a in GUARDADAS[tipo]:
            aflojar(arm, bpy.data.actions[a])
    if arm.animation_data:
        arm.animation_data.action = None
    for b in arm.pose.bones:
        b.matrix_basis = Matrix.Identity(4)
    ruta = os.path.join(carpeta, f"{tipo}.glb")
    comun.exportar_glb(ruta, animaciones=True, export_image_format="JPEG", export_jpeg_quality=90)
    print(f"PERSONAJE OK: {tipo} -> {ruta} ({v} vértices, {c} caras, {len(bpy.data.actions)} animaciones)")


def main():
    args = comun.argumentos()
    tipos = args[2].split(",") if len(args) > 2 else list(TIPOS)
    for tipo in tipos:
        crear(tipo, args[0], args[1])


if __name__ == "__main__":
    main()
