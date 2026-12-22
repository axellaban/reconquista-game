"""Animales del juego con esqueleto y marcha propia: caballo ensillado, perro, gato, gallina y rata.

  blender -b --python blender/animales.py -- assets/animales [caballo,perro,gato,gallina,rata]

El cuerpo son tubos con perfil fundidos por vóxeles; el esqueleto se arma con las mismas medidas y cada pata se
resuelve con cinemática inversa: el casco apoya y no patina. Miran a +X, Z arriba, metros. 24 cuadros por segundo.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector, noise

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import comun  # noqa: E402
from barcos import Malla  # noqa: E402

V = Vector
TAU = 2 * math.pi
FPS = 24


# ---------------------------------------------------------------- cuerpo
def tubos(partes, lados=14, fino=6):
    vs, fs = [], []
    for ptos in partes:
        ps = []
        for i in range(len(ptos) - 1):
            a = ptos[max(0, i - 1)]; b = ptos[i]; c = ptos[i + 1]; d = ptos[min(len(ptos) - 1, i + 2)]
            for k in range(fino):
                t = k / fino
                ps.append([.5 * ((2 * b[j]) + (-a[j] + c[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t
                                 + (-a[j] + 3 * b[j] - 3 * c[j] + d[j]) * t ** 3) for j in range(5)])
        ps.append(list(ptos[-1]))
        o = len(vs)
        for i, p in enumerate(ps):
            q0, q1 = V(ps[max(0, i - 1)][:3]), V(ps[min(len(ps) - 1, i + 1)][:3])
            e = (q1 - q0).normalized()
            lat = V((0, 1, 0)) - e * e.y
            lat = lat.normalized() if lat.length > 1e-3 else V((1, 0, 0))
            arr = e.cross(lat).normalized()
            for j in range(lados):
                a = TAU * j / lados
                vs.append(V(p[:3]) + lat * math.cos(a) * max(p[3], .003) + arr * math.sin(a) * max(p[4], .003))
        for i in range(len(ps) - 1):
            for j in range(lados):
                k = (j + 1) % lados
                fs.append((o + i * lados + j, o + i * lados + k, o + (i + 1) * lados + k, o + (i + 1) * lados + j))
        fs.append(tuple(o + j for j in range(lados))[::-1])
        fs.append(tuple(o + (len(ps) - 1) * lados + j for j in range(lados)))
    return vs, fs


def fundir(nombre, partes, color, voxel, quedan, suave=4):
    vs, fs = tubos(partes)
    me = bpy.data.meshes.new(nombre)
    me.from_pydata([tuple(v) for v in vs], [], fs)
    o = bpy.data.objects.new(nombre, me)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    r = o.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = voxel
    s = o.modifiers.new("s", "SMOOTH"); s.factor, s.iterations = .5, suave
    for mod in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
    d = o.modifiers.new("d", "DECIMATE"); d.ratio = min(1.0, quedan / max(1, len(o.data.polygons) * 2))
    bpy.ops.object.modifier_apply(modifier="d")
    me = o.data
    uv = me.uv_layers.new(name="UVMap")
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for p in me.polygons:
        p.use_smooth = True
    for l in me.loops:
        v = me.vertices[l.vertex_index]
        q = v.co
        uv.data[l.index].uv = (q.x, q.z + q.y)
        k = .70 + .30 * max(0.0, v.normal.z * .5 + .5)
        c = color(q, v.normal)
        col.data[l.index].color = (c[0] * k, c[1] * k, c[2] * k, 1)
    mat = bpy.data.materials.get("b_pelo") or bpy.data.materials.new("b_pelo")
    mat.use_nodes = True
    me.materials.append(mat)
    o.select_set(False)
    return o


# ---------------------------------------------------------------- esqueleto
def armar(huesos):
    """huesos: {nombre: (padre, cabeza, cola)}"""
    ad = bpy.data.armatures.new("esqueleto")
    arm = bpy.data.objects.new("esqueleto", ad)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for n, (p, a, b) in huesos.items():
        e = ad.edit_bones.new(n)
        e.head, e.tail = V(a), V(b)
        e.align_roll(V((0, 1, 0)))
        if p:
            e.parent = ad.edit_bones[p]
    bpy.ops.object.mode_set(mode="OBJECT")
    for b in arm.pose.bones:
        b.rotation_mode = "QUATERNION"
    return arm


def pesar(o, arm, huesos, permitido, dureza=5.0):
    """Peso por distancia al segmento del hueso; `permitido(vértice, hueso)` corta cruces entre patas."""
    P = np.array([v.co for v in o.data.vertices])
    ns = list(huesos)
    W = np.zeros((len(P), len(ns)))
    for i, n in enumerate(ns):
        a, b = np.array(huesos[n][1], float), np.array(huesos[n][2], float)
        ab = b - a
        t = np.clip(((P - a) @ ab) / (ab @ ab), 0, 1)
        d = np.linalg.norm(P - a - t[:, None] * ab, axis=1)
        W[:, i] = 1.0 / (d + .004) ** dureza
        W[:, i] *= np.array([permitido(p, n) for p in P])
    W /= W.sum(axis=1, keepdims=True)
    # cuatro influencias, que es lo que admite el motor
    orden = np.argsort(-W, axis=1)[:, 4:]
    np.put_along_axis(W, orden, 0.0, axis=1)
    W /= W.sum(axis=1, keepdims=True)
    for i, n in enumerate(ns):
        g = o.vertex_groups.new(name=n)
        for j in np.nonzero(W[:, i] > .004)[0]:
            g.add([int(j)], float(W[j, i]), "REPLACE")
    vestir(o, arm)


def vestir(o, arm):
    o.parent = arm
    m = o.modifiers.new("esqueleto", "ARMATURE")
    m.object = arm


def rigido(m, nombre, arm, hueso):
    """Todo lo de una Malla pegado a un hueso (o a varios: hueso puede ser una función del vértice)."""
    os_ = m.objetos(nombre)
    for o in os_:
        grupos = {}
        for v in o.data.vertices:
            n = hueso(v.co) if callable(hueso) else hueso
            for nn, w in (n if isinstance(n, list) else [(n, 1.0)]):
                if nn not in grupos:
                    grupos[nn] = o.vertex_groups.new(name=nn)
                grupos[nn].add([v.index], w, "REPLACE")
        vestir(o, arm)
    return os_


# ---------------------------------------------------------------- poses
class Pose:
    """Pose en el plano del cuerpo: huesos girados sobre el eje Y (cabeceo) y patas resueltas."""

    def __init__(self, arm, huesos):
        self.h = huesos
        self.rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}
        self.padre = {b.name: b.parent.name if b.parent else None for b in arm.data.bones}
        self.w = {}                       # mundo de cada hueso ya puesto
        self.d = {}

    def m(self, n):
        if n in self.w:
            return self.w[n]
        p = self.padre[n]
        if p is None:
            return self.rest[n]
        return self.m(p) @ self.rest[p].inverted() @ self.rest[n]

    def poner(self, n, mat):
        self.w[n] = mat
        return self

    def girar(self, n, cab=0.0, lado=0.0, rolo=0.0, mover=(0, 0, 0)):
        """Cabeceo (nariz abajo +), giro al costado y balanceo, en grados, alrededor de la cabeza del hueso."""
        a = self.m(n)
        o = a.translation
        r = Matrix.Rotation(math.radians(lado), 4, "Z") @ Matrix.Rotation(math.radians(cab), 4, "Y") @ Matrix.Rotation(math.radians(rolo), 4, "X")
        return self.poner(n, Matrix.Translation(o + V(mover)) @ r @ Matrix.Translation(-o) @ a)

    def apuntar(self, n, desde, hacia):
        """El hueso va de un punto a otro, sin torcerse."""
        r = self.rest[n]
        e0 = (V(self.h[n][2]) - V(self.h[n][1])).normalized()
        q = e0.rotation_difference((V(hacia) - V(desde)).normalized())
        self.w[n] = Matrix.Translation(V(desde)) @ (q.to_matrix() @ r.to_3x3()).to_4x4()
        return self

    def pata(self, a, b, c, d, casco, talon=0.0, rodilla=1):
        """Cuatro huesos: muslo, pierna, caña y casco. `casco` es dónde va el nudo; talon, cuánto se dobla la caña."""
        L = lambda n: (V(self.h[n][2]) - V(self.h[n][1])).length
        cadera = self.m(a).translation.copy()
        nudo = V(casco)
        # la caña cuelga hacia atrás al levantar la pata
        rest_c = (V(self.h[c][2]) - V(self.h[c][1])).normalized()
        dir_c = Matrix.Rotation(math.radians(talon), 3, "Y") @ rest_c
        corv = nudo - dir_c * L(c)
        v = corv - cadera
        la, lb = L(a), L(b)
        l = min(max(v.length, abs(la - lb) + .01), (la + lb) * .999)
        u = v.normalized()
        corv = cadera + u * l
        nudo = corv + dir_c * L(c)
        k = (la * la - lb * lb + l * l) / (2 * l)
        h = math.sqrt(max(la * la - k * k, 0))
        w = V((rodilla, 0, 0))
        w = (w - u * w.dot(u)).normalized()
        rod = cadera + u * k + w * h
        self.apuntar(a, cadera, rod).apuntar(b, rod, corv).apuntar(c, corv, nudo)
        rd = (V(self.h[d][2]) - V(self.h[d][1])).normalized()
        self.apuntar(d, nudo, nudo + Matrix.Rotation(math.radians(talon * 1.25), 3, "Y") @ rd)
        return self

    def base(self):
        r = {}
        for n in self.rest:
            p = self.padre[n]
            rel = (self.rest[p].inverted() @ self.rest[n]) if p else self.rest[n]
            r[n] = rel.inverted() @ ((self.m(p).inverted() @ self.m(n)) if p else self.m(n))
        return r


def grabar(arm, nombre, poses):
    import animaciones
    return animaciones.grabar(arm, nombre, poses)


def ciclo(t, apoyo):
    """(avance -1..1, altura 0..1) de un casco: en apoyo va hacia atrás parejo, en vuelo vuelve por el aire."""
    t %= 1.0
    if t < apoyo:
        return 1 - 2 * t / apoyo, 0.0
    k = (t - apoyo) / (1 - apoyo)
    s = k * k * (3 - 2 * k)
    return -1 + 2 * s, math.sin(math.pi * k) ** 1.0


def onda(t, n=1, f=0.0):
    return math.sin((t * n + f) * TAU)


def clave(t, *pares):
    if t <= pares[0][0]:
        return pares[0][1]
    for (a, x), (b, y) in zip(pares, pares[1:]):
        if t <= b:
            k = (t - a) / max(b - a, 1e-6)
            k = k * k * (3 - 2 * k)
            return x * (1 - k) + y * k
    return pares[-1][1]


# ---------------------------------------------------------------- cuadrúpedos
class Cuadrupedo:
    """Medidas comunes: `med` trae los puntos de cadera, rodilla, corvejón, nudo y casco de cada pata."""

    def __init__(self, med):
        self.d = med
        h = {"cuerpo": (None, med["grupa"], med["medio"]), "pecho": ("cuerpo", med["medio"], med["cruz"]),
             "cuello": ("pecho", *med["cuello"][:2]), "cuello2": ("cuello", *med["cuello"][1:3]), "cabeza": ("cuello2", *med["cabeza"]),
             "cola": ("cuerpo", *med["cola"][:2]), "cola2": ("cola", *med["cola"][1:3]), "cola3": ("cola2", *med["cola"][2:4])}
        for ext, pts, padre in (("t", med["trasera"], "cuerpo"), ("d", med["delantera"], "pecho")):
            for l, s in (("i", 1), ("r", -1)):
                q = [(p[0], p[1] * s, p[2]) for p in pts]
                a = padre
                for i, n in enumerate("abcd"):
                    nn = f"{ext}{n}.{l}"
                    h[nn] = (a, q[i], q[i + 1])
                    a = nn
        self.h = h

    def permitido(self, p, n):
        if n[-1] in "ir" and "." in n:
            s = 1 if n[-1] == "i" else -1
            if p[1] * s < -.01:
                return 0.0
            tras = n[0] == "t"
            c = self.d["medio"][0]
            if (p[0] < c) != tras:
                return 0.0
            # la panza no sigue a la pata
            tope = self.d["trasera" if tras else "delantera"][0][2]
            return 1.0 if p[2] < tope + .12 * tope else .25
        if n.startswith("cola"):
            return 1.0 if p[0] < self.d["cola"][0][0] + .02 else 0.0
        if n in ("cuello", "cuello2", "cabeza"):
            return 1.0 if p[0] > self.d["cuello"][0][0] - .02 and p[2] > self.d["delantera"][0][2] else 0.0
        # tronco: nada por debajo de la rodilla
        return 1.0 if p[2] > self.d["delantera"][1][2] * .97 else .02

    def pose(self):
        return Pose(self.arm, self.h)

    def pisar(self, p, ext, l, dx=0.0, alto=0.0, talon=0.0, dy=0.0):
        """Mueve el nudo de una pata respecto de donde está parado."""
        n = V(self.h[f"{ext}c.{l}"][2])
        return p.pata(*[f"{ext}{x}.{l}" for x in "abcd"], n + V((dx, dy, alto)), talon, -1 if ext == "d" and self.d.get("codo_atras") else 1)

    def marcha(self, t, fases, zancada, alzada, apoyo, doblez=(55, 70), rebote=.0, vaiven=0.0, cabeceo=0.0, vuelo=0.0):
        """Un cuadro de paso, trote o galope. fases: desfase de cada pata (ti, tr, di, dr)."""
        p = self.pose()
        z = rebote * onda(t, 2 if not vuelo else 1, .12) + vuelo
        p.girar("cuerpo", cab=vaiven * onda(t, 1, .1) if vuelo else vaiven * onda(t, 2, .3), rolo=1.2 * onda(t), mover=(0, 0, z))
        p.girar("cuello", cab=cabeceo * onda(t, 1 if vuelo else 2, .45))
        p.girar("cabeza", cab=-cabeceo * .5 * onda(t, 1 if vuelo else 2, .45))
        for n, (ext, l) in zip(range(4), (("t", "i"), ("t", "r"), ("d", "i"), ("d", "r"))):
            av, al = ciclo(t + fases[n], apoyo)
            k = (t + fases[n]) % 1.0
            dob = 0.0 if k < apoyo else math.sin(math.pi * min(1, (k - apoyo) / (1 - apoyo) * 1.15)) if (k - apoyo) / (1 - apoyo) * 1.15 < 1 else 0.0
            empuje = max(0.0, (k - apoyo * .72) / (apoyo * .28)) if k < apoyo else 0.0      # el talón se despega al final
            self.pisar(p, ext, l, av * zancada, al * alzada + empuje * .02, dob * doblez[0 if ext == "t" else 1] + empuje * 16)
        return p

    def cola(self, p, t, k=1.0, vueltas=1, caida=0.0):
        p.girar("cola", lado=9 * k * onda(t, vueltas), cab=caida)
        p.girar("cola2", lado=11 * k * onda(t, vueltas, -.12))
        p.girar("cola3", lado=13 * k * onda(t, vueltas, -.24))
        return p

    def animar(self, anims):
        for nombre, (f, dur) in anims.items():
            n = max(2, round(dur * FPS))
            grabar(self.arm, nombre, [f(i / n).base() for i in range(n + 1)])


# ---------------------------------------------------------------- caballo
def caballo():
    """Alazán criollo de 1,50 m a la cruz con silla inglesa, manta azul de dragones y brida."""
    M = {
        "grupa": (-.78, 0, 1.30), "medio": (-.10, 0, 1.28), "cruz": (.46, 0, 1.34),
        "cuello": [(.50, 0, 1.32), (.76, 0, 1.58), (.98, 0, 1.84)], "cabeza": [(.98, 0, 1.84), (1.47, 0, 1.45)],
        "cola": [(-.88, 0, 1.36), (-1.06, 0, 1.22), (-1.13, 0, .92), (-1.14, 0, .58)],
        "trasera": [(-.60, .15, 1.16), (-.46, .155, .84), (-.78, .14, .52), (-.72, .14, .19), (-.64, .14, .02)],
        "delantera": [(.46, .15, 1.06), (.38, .15, .80), (.43, .14, .47), (.43, .14, .18), (.51, .14, .02)],
        "codo_atras": True,
    }
    q = Cuadrupedo(M)
    partes = [
        [(-.93, 0, 1.24, .07, .12), (-.86, 0, 1.26, .20, .24), (-.62, 0, 1.24, .275, .295), (-.30, 0, 1.19, .285, .295), (.05, 0, 1.17, .285, .315),
         (.36, 0, 1.19, .245, .325), (.58, 0, 1.21, .185, .27), (.72, 0, 1.22, .10, .16)],
        [(.34, 0, 1.30, .12, .24), (.56, 0, 1.42, .105, .235), (.76, 0, 1.60, .082, .185), (.92, 0, 1.78, .068, .140), (1.02, 0, 1.90, .06, .105)],
        [(.96, 0, 1.90, .062, .085), (1.06, 0, 1.86, .088, .125), (1.18, 0, 1.75, .078, .118), (1.31, 0, 1.61, .056, .082), (1.42, 0, 1.50, .050, .064), (1.49, 0, 1.43, .046, .052), (1.52, 0, 1.40, .026, .03)],
        [(.20, 0, 1.44, .07, .05), (.40, 0, 1.50, .075, .06), (.55, 0, 1.50, .06, .05)],
    ]
    for s in (-1, 1):
        partes.append([(-.62, s * .13, 1.20, .13, .25), (-.52, s * .155, .98, .115, .21), (-.52, s * .16, .82, .085, .15), (-.68, s * .15, .64, .052, .085), (-.785, s * .14, .52, .042, .064),
                       (-.76, s * .14, .38, .030, .040), (-.72, s * .14, .20, .034, .040), (-.68, s * .14, .11, .030, .036), (-.645, s * .14, .055, .046, .056), (-.63, s * .14, .0, .056, .070)])
        partes.append([(.46, s * .13, 1.16, .10, .22), (.42, s * .155, .96, .085, .15), (.39, s * .155, .80, .066, .095), (.42, s * .145, .60, .046, .060), (.435, s * .14, .47, .045, .052),
                       (.43, s * .14, .34, .030, .036), (.43, s * .14, .19, .034, .038), (.465, s * .14, .11, .030, .035), (.50, s * .14, .055, .044, .054), (.515, s * .14, .0, .054, .068)])
        partes.append([(1.03, s * .042, 1.965, .026, .018), (1.03, s * .055, 2.02, .030, .016), (1.045, s * .058, 2.075, .018, .012), (1.055, s * .056, 2.11, .006, .005)])
        partes.append([(1.08, s * .062, 1.86, .030, .034), (1.13, s * .070, 1.815, .030, .032), (1.18, s * .060, 1.76, .022, .026)])        # arco del ojo
        partes.append([(1.43, s * .028, 1.525, .024, .020), (1.47, s * .032, 1.485, .024, .022), (1.50, s * .024, 1.45, .016, .016)])      # ollar

    def color(v, n):
        t = V((.205, .098, .046)) * (1 + .22 * noise.noise(v * 3.1) + .10 * noise.noise(v * 11))
        t *= .82 + .30 * min(1, max(0, (v.z - .75) / .6))
        k = min(1, max(0, (.56 - v.z) / .16))                                   # cabos negros
        t = t.lerp(V((.030, .022, .018)), k * .92)
        if v.x < -.55 and v.z < .30 and v.y > 0:                                # una pata calzada
            t = V((.50, .45, .38))
        if v.z < .075:
            t = V((.075, .062, .050))
        if v.x > 1.40:
            t = t.lerp(V((.045, .034, .030)), min(1, (v.x - 1.40) / .07))
        if v.x > 1.09 and abs(v.y) < .020 + .012 * noise.noise(v * 9) and n.x + n.z > .55 and v.x < 1.40:      # lista de la frente
            t = V((.56, .51, .44))
        return t

    cuerpo = fundir("caballo", partes, color, .017, 9000, 4)
    q.arm = arm = armar(q.h)
    pesar(cuerpo, arm, q.h, q.permitido)

    # ojos
    m = Malla()
    for s in (-1, 1):
        m.palo("b_hueco", (1.128, s * .078, 1.822), (1.130, s * .099, 1.824), .021, .012, 8)
    rigido(m, "ojos", arm, "cabeza")
    # crines, tupé y cola: mechones
    m = Malla()
    cr = [V((.50, 0, 1.58)), V((.66, 0, 1.70)), V((.80, 0, 1.83)), V((.92, 0, 1.94)), V((1.00, 0, 2.00))]
    for i in range(46):
        k = i / 45 * (len(cr) - 1.001)
        a = cr[int(k)].lerp(cr[int(k) + 1], k % 1)
        r = noise.noise(V((i * 1.7, 3, 0)))
        largo = .24 + .08 * r
        b = a + V((-.05 + .04 * r, -.085, -.02))
        c = b + V((-.05 + .06 * r, -.035, -largo * .6))
        d = c + V((-.02 + .05 * r, .012, -largo * .5))
        for u, w, g0, g1 in ((a, b, .022, .024), (b, c, .024, .018), (c, d, .018, .003)):
            m.palo("b_crin", u, w, g0, g1, 5, tapas=False, sombra=.8 + .3 * r)
    for i in range(6):
        a = V((1.01, (i - 2.5) * .012, 2.0))
        m.palo("b_crin", a, a + V((.09, (i - 2.5) * .006, -.05)), .016, .015, 5, tapas=False)
        m.palo("b_crin", a + V((.09, (i - 2.5) * .006, -.05)), a + V((.15, (i - 2.5) * .010, -.16)), .015, .003, 5, tapas=False)
    rigido(m, "crin", arm, lambda c: "cabeza" if c.x > 1.0 else ("cuello2" if c.z - .9 * (c.x - .8) > 1.74 and c.x > .70 else "cuello"))
    m = Malla()
    cl = [V(p) for p in M["cola"]]
    for i in range(26):
        g = TAU * i * .382
        rr = .012 + .034 * math.sqrt(i / 26)
        off = V((math.cos(g) * rr, math.sin(g) * rr, 0))
        l = .86 + .28 * noise.noise(V((i * 2.3, 0, 1)))
        pts = [cl[0] + off * .5, cl[1] + off * 1.2, cl[2] + off * 1.9, cl[3] + off * 1.6 + V((0, 0, (1 - l) * .5)), cl[3] + V((-.01, 0, -.16 * l)) + off * .8]
        for j in range(4):
            m.palo("b_crin", pts[j], pts[j + 1], (.020, .024, .021, .015)[j], (.024, .021, .015, .003)[j], 5, tapas=False, sombra=.75 + .4 * l * (i % 3) / 3)
    rigido(m, "cola_pelo", arm, lambda c: "cola" if c.z > 1.23 else ("cola2" if c.z > .93 else "cola3"))
    montura(arm)

    def paso(t):
        return q.cola(q.marcha(t, (0, .5, .75, .25), .38, .095, .62, (36, 60), .012, .7, 4.5), t, .6)

    def trote(t):
        return q.cola(q.marcha(t, (0, .5, .5, 0), .42, .16, .44, (48, 74), .035, .5, 1.6), t, .8, 1, -8)

    def galope(t):
        return q.cola(q.marcha(t, (0, .12, .34, .46), .62, .26, .34, (62, 88), .06, 5.0, 7.0, .02), t, .5, 1, -34)

    def quieto(t):
        p = q.pose()
        r = onda(t, 3)
        desc = clave(t, (0, 0), (.45, 0), (.52, 1), (.86, 1), (.93, 0), (1, 0))          # descansa una pata y cambia
        p.girar("cuerpo", rolo=1.6 * desc, mover=(0, -.02 * desc, -.008 + .003 * r))
        c = clave(t, (0, 0), (.12, 14), (.30, 14), (.42, 0), (.70, -4), (1, 0))
        p.girar("cuello", cab=c, lado=8 * onda(t))
        p.girar("cuello2", cab=c * .6, lado=7 * onda(t, 1, -.05))
        sac = math.sin(math.pi * min(1, max(0, (t - .60) / .08))) * onda(t, 24)
        p.girar("cabeza", cab=-c * .4 + 5 * sac, lado=5 * onda(t))
        for ext in "td":
            for l in "ir":
                k = desc if ext == "t" and l == "i" else 0
                self_alto = .045 * k
                q.pisar(p, ext, l, .05 * k, self_alto, 26 * k)
        return q.cola(p, t, 1.3, 3)

    def encabritar(t):
        """Se para de manos: el susto."""
        p = q.pose()
        k = clave(t, (0, 0), (.10, -.12), (.42, 1), (.58, .94), (.88, 0), (1, 0))
        ang = -40 * k
        o = V((-.62, 0, 0))
        r = Matrix.Translation(o + V((-.05 * k, 0, -.10 * max(k, 0)))) @ Matrix.Rotation(math.radians(ang), 4, "Y") @ Matrix.Translation(-o)
        p.poner("cuerpo", r @ p.m("cuerpo"))
        p.girar("cuello", cab=-ang * .45)
        p.girar("cabeza", cab=-ang * .55 + 6 * onda(t, 3) * max(k, 0))
        for l in "ir":
            q.pisar(p, "t", l, -.04 * k, 0, 6 * k)
            base = p.m(f"da.{l}").translation
            f = onda(t, 3, 0 if l == "i" else .5) * max(k, 0)
            nudo0 = V(q.h[f"dc.{l}"][2])
            aire = base + V((.42 + .10 * f, 0, -.34 + .16 * f))
            k2 = min(1, max(0, k * 1.6))
            p.pata(*[f"d{x}.{l}" for x in "abcd"], nudo0.lerp(aire, k2), 88 * k2, -1)
        return q.cola(p, t, .5, 2, -30 * max(k, 0))

    q.animar({"Quieto_Loop": (quieto, 8.0), "Paso_Loop": (paso, 1.1), "Trote_Loop": (trote, .66), "Galope_Loop": (galope, .50), "Encabritar": (encabritar, 1.7)})
    return arm


def plancha(m, mat, ps):
    """Cara con UV en metros, medidas sobre la propia cara."""
    ps = [V(p) for p in ps]
    u = (ps[1] - ps[0]); u = u.normalized() if u.length > 1e-6 else V((1, 0, 0))
    n = u.cross(ps[-1] - ps[0]); w = n.cross(u); w = w.normalized() if w.length > 1e-6 else V((0, 0, 1))
    m.cara(mat, ps, [(p.dot(u), p.dot(w)) for p in ps])


def montura(arm):
    m = Malla()
    # manta azul con vivo, ceñida al lomo
    def lomo(x, a, g=0.0):
        """Punto sobre el lomo: a = ángulo desde arriba (grados)."""
        k = (x + .30) / .66
        w, h, zc = .292 - .02 * k, .305 + .02 * k, 1.185
        r = math.radians(a)
        return V((x, math.sin(r) * (w + g), zc + math.cos(r) * (h + g) + (.018 if abs(a) < 20 else 0)))
    def pano(mat, x0, x1, a1, g, n=14, nx=6):
        for i in range(n):
            for j in range(nx):
                a = -a1 + 2 * a1 * i / n; b = -a1 + 2 * a1 * (i + 1) / n
                u, w = x0 + (x1 - x0) * j / nx, x0 + (x1 - x0) * (j + 1) / nx
                plancha(m, mat, [lomo(u, a, g), lomo(w, a, g), lomo(w, b, g), lomo(u, b, g)])
    pano("b_pano_vivo", -.47, .30, 104, .012)
    pano("b_pano", -.44, .27, 100, .018)
    # silla: asiento con arzón adelante y borrén atrás
    perf = [(.24, .085, .10), (.16, .055, .13), (.04, .030, .16), (-.10, .030, .185), (-.22, .060, .19), (-.29, .105, .16), (-.31, .10, .12)]
    for (x0, h0, w0), (x1, h1, w1) in zip(perf, perf[1:]):
        for i in range(8):
            a, b = -1 + i / 4, -1 + (i + 1) / 4
            def s(x, h, w, u):
                return V((x, u * w, 1.505 + h - .10 * u * u))
            plancha(m, "b_cuero", [s(x0, h0, w0, a), s(x1, h1, w1, a), s(x1, h1, w1, b), s(x0, h0, w0, b)])
    for s in (-1, 1):
        # faldones, aciones y estribos
        for i in range(5):
            a, b = 30 + 14 * i, 30 + 14 * (i + 1)
            plancha(m, "b_cuero", [lomo(-.16 + .01 * i, s * a, .030), lomo(.17 + .012 * i, s * a, .030), lomo(.17 + .012 * (i + 1), s * b, .034), lomo(-.16 + .01 * (i + 1), s * b, .034)][::s])
        m.palo("b_cuero", lomo(.06, s * 74, .045), (.07, s * .345, .80), .014, .014, 5)
        for a, b in (((.03, .80), (.01, .69)), ((.11, .80), (.13, .69)), ((.01, .69), (.13, .69)), ((.03, .80), (.11, .80))):
            m.palo("b_hierro", (a[0], s * .345, a[1]), (b[0], s * .345, b[1]), .008, .008, 5)
        # maleta y pistolera
        m.palo("b_cuero", (.24, s * .20, 1.50), (.27, s * .27, 1.24), .055, .042, 8)
    m.palo("b_pano", (-.40, -.24, 1.535), (-.40, .24, 1.535), .075, .075, 12)      # capote arrollado
    for y in (-.13, .13):
        m.palo("b_cuero", (-.40, y - .01, 1.535), (-.40, y + .01, 1.535), .080, .080, 12)
    # cincha
    for i in range(12):
        a, b = 96 + 14 * i, 96 + 14 * (i + 1)
        plancha(m, "b_cuero", [lomo(.10, a, .012), lomo(.18, a, .012), lomo(.18, b, .012), lomo(.10, b, .012)])
    rigido(m, "montura", arm, lambda c: "cuerpo" if c.x < -.18 else [("cuerpo", .5), ("pecho", .5)] if c.x < .05 else "pecho")
    # brida y riendas
    m = Malla()
    def aro(c, eje, ry, rz, g=.009):
        e = V(eje).normalized()
        arr = e.cross(V((0, 1, 0))).normalized()
        pts = [V(c) + V((0, 1, 0)) * math.cos(TAU * i / 14) * ry + arr * math.sin(TAU * i / 14) * rz for i in range(15)]
        for a, b in zip(pts, pts[1:]):
            m.palo("b_cuero", a, b, g, g, 5, tapas=False)
    e = (.49, 0, -.39)
    aro((1.33, 0, 1.59), e, .064, .088)
    aro((1.055, 0, 1.885), (.25, 0, -.62), .090, .125)
    for s in (-1, 1):
        m.palo("b_cuero", (1.04, s * .082, 1.93), (1.31, s * .064, 1.60), .009, .009, 5)
        m.palo("b_cuero", (1.31, s * .064, 1.60), (1.425, s * .054, 1.475), .009, .009, 5)
        m.palo("b_bronce", (1.425, s * .052, 1.475), (1.425, s * .066, 1.475), .022, .022, 8)
    rigido(m, "brida", arm, "cabeza")
    m = Malla()
    for s in (-1, 1):
        pts = [V((1.425, s * .062, 1.47)), V((1.10, s * .115, 1.54)), V((.72, s * .135, 1.62)), V((.34, s * .07, 1.70))]
        for a, b in zip(pts, pts[1:]):
            m.palo("b_cuero", a, b, .008, .008, 5)
    rigido(m, "riendas", arm, lambda c: "cabeza" if c.x > 1.3 else ("cuello2" if c.x > .95 else ("cuello" if c.x > .6 else "pecho")))


# ---------------------------------------------------------------- perro y gato
def carnicero(nombre, k, tono, manchas, cola_alta, orejas, hocico, quedan):
    """Perro o gato: k es la alzada relativa a un perro de 55 cm."""
    M = {
        "grupa": (-.30, 0, .52), "medio": (-.02, 0, .52), "cruz": (.24, 0, .54),
        "cuello": [(.26, 0, .54), (.36, 0, .62), (.43, 0, .70)], "cabeza": [(.43, 0, .70), (.66, 0, .66)],
        "cola": [(-.36, 0, .56), (-.48, 0, .60 if cola_alta else .50), (-.60, 0, .70 if cola_alta else .40), (-.66, 0, .82 if cola_alta else .30)],
        "trasera": [(-.27, .07, .46), (-.18, .075, .31), (-.33, .07, .19), (-.30, .07, .05), (-.24, .07, .01)],
        "delantera": [(.23, .065, .44), (.17, .065, .33), (.22, .065, .17), (.22, .065, .05), (.28, .065, .01)],
        "codo_atras": True,
    }
    M = {a: ([tuple(c * k for c in p) for p in b] if isinstance(b, list) else (tuple(c * k for c in b) if isinstance(b, tuple) else b)) for a, b in M.items()}
    q = Cuadrupedo(M)
    h = hocico
    P = [
        [(-.38, 0, .53, .035, .05), (-.33, 0, .52, .080, .095), (-.18, 0, .505, .092, .105), (0, 0, .485, .098, .122), (.16, 0, .475, .100, .145), (.27, 0, .49, .080, .12), (.33, 0, .52, .05, .07)],
        [(.20, 0, .53, .07, .10), (.31, 0, .585, .060, .085), (.41, 0, .665, .052, .068), (.46, 0, .70, .045, .05)],
        [(.40, 0, .715, .045, .050), (.46, 0, .725, .072, .068), (.53, 0, .705, .060, .058), (.53 + .07 * h, 0, .680, .040, .040), (.53 + .15 * h, 0, .665, .030, .032), (.53 + .18 * h, 0, .660, .014, .016)],
        [(x / k, 0, z / k, g, g) for (x, _, z), g in zip(M["cola"], (.026, .024, .020, .008))],
    ]
    for s in (-1, 1):
        P.append([(-.27, s * .055, .49, .052, .095), (-.21, s * .072, .37, .044, .070), (-.22, s * .074, .29, .032, .048), (-.33, s * .07, .19, .017, .024), (-.31, s * .07, .10, .015, .018), (-.295, s * .07, .045, .020, .020), (-.265, s * .07, .02, .026, .036), (-.24, s * .07, .012, .022, .02)])
        P.append([(.23, s * .055, .47, .042, .085), (.18, s * .068, .34, .032, .046), (.21, s * .066, .22, .020, .024), (.22, s * .065, .12, .016, .018), (.225, s * .065, .045, .020, .020), (.25, s * .065, .02, .026, .036), (.275, s * .065, .012, .022, .02)])
        if orejas == "caidas":
            P.append([(.44, s * .055, .775, .012, .024), (.455, s * .085, .755, .012, .032), (.47, s * .095, .70, .010, .026), (.475, s * .092, .665, .005, .01)])
        else:
            P.append([(.445, s * .040, .770, .026, .014), (.445, s * .047, .810, .018, .011), (.450, s * .050, .845, .004, .004)])
    P = [[tuple(c * k for c in p) for p in t] for t in P]

    def color(v, n):
        w = v / k
        r = noise.noise(w * 5.2 + V((4, 1, 0)))
        t = V(tono) * (1 + .30 * noise.noise(w * 14))
        if r > .12 or (w.z < .10) or n.z < -.5:
            t = V(manchas) * (1 + .15 * noise.noise(w * 18))
        if w.x > .53 + .155 * h:
            t = V((.02, .018, .018))
        return t
    cuerpo = fundir(nombre, P, color, .0085 * k, quedan, 3)
    q.arm = arm = armar(q.h)
    pesar(cuerpo, arm, q.h, q.permitido)
    m = Malla()
    for s in (-1, 1):
        m.palo("b_hueco", V((.515, s * .044, .728)) * k, V((.520, s * .058, .731)) * k, .011 * k, .007 * k, 7)
    rigido(m, "ojos", arm, "cabeza")
    esc = k

    def paso(t):
        return q.cola(q.marcha(t, (0, .5, .75, .25), .115 * esc, .04 * esc, .60, (36, 50), .004 * esc, .8, 3.0), t, 1.6, 2)

    def correr(t):
        p = q.marcha(t, (0, .10, .48, .58), .24 * esc, .09 * esc, .32, (60, 74), .025 * esc, 8.0, 6.0, .01 * esc)
        return q.cola(p, t, .8, 1, -14)

    def quieto(t):
        p = q.pose()
        p.girar("cuerpo", mover=(0, 0, .002 * esc * onda(t, 4)))
        a = clave(t, (0, 0), (.1, 26), (.3, 26), (.42, -24), (.62, -24), (.75, 0), (1, 0))
        p.girar("cuello", lado=a * .5)
        p.girar("cabeza", lado=a * .7, cab=4 * onda(t, 2))
        for ext in "td":
            for l in "ir":
                q.pisar(p, ext, l)
        return q.cola(p, t, 1.8, 4)

    def sentado(t, echado=0.0):
        p = q.pose()
        baja = -.24 * esc
        o = V(M["trasera"][0]) * V((1, 0, 1)).x if False else V((M["trasera"][0][0], 0, M["trasera"][0][2]))
        r = Matrix.Translation(V((.05 * esc, 0, baja)) + o) @ Matrix.Rotation(math.radians(-38), 4, "Y") @ Matrix.Translation(-o)
        p.poner("cuerpo", r @ p.m("cuerpo"))
        p.girar("cuello", cab=30, lado=9 * onda(t))
        p.girar("cabeza", cab=8 + 4 * onda(t, 3), lado=12 * onda(t, 1, .1))
        for l in "ir":
            q.pisar(p, "t", l, .10 * esc, 0, 0)
            n = V(q.h[f"dc.{l}"][2])
            p.pata(*[f"d{x}.{l}" for x in "abcd"], n + V((-.04 * esc, 0, 0)), 0, -1)
        return q.cola(p, t, 1.6, 3, 30)

    def dormir(t):
        """Echado y hecho un ovillo flojo."""
        p = q.pose()
        o = V((0, 0, .5 * esc))
        p.girar("cuerpo", mover=(0, 0, -.375 * esc + .006 * esc * onda(t, 1)), rolo=8, lado=0)
        p.girar("cuello", cab=48, lado=34)
        p.girar("cuello2", cab=14, lado=26)
        p.girar("cabeza", cab=-6, lado=20)
        for l, s in (("i", 1), ("r", -1)):
            n = V(q.h[f"tc.{l}"][2])
            p.pata(*[f"t{x}.{l}" for x in "abcd"], n + V((.17 * esc, s * .05 * esc, 0)), -30, 1)
            n = V(q.h[f"dc.{l}"][2])
            p.pata(*[f"d{x}.{l}" for x in "abcd"], n + V((.13 * esc, s * .02 * esc, .0)), -78, -1)
        p.girar("cola", cab=24, lado=-40)
        p.girar("cola2", lado=-34)
        p.girar("cola3", lado=-30)
        return p

    def ladrar(t):
        p = q.pose()
        k2 = max(0.0, onda(t, 1)) ** 2
        p.girar("cuerpo", cab=-3 * k2, mover=(.015 * esc * k2, 0, .012 * esc * k2))
        p.girar("cuello", cab=-10 - 14 * k2)
        p.girar("cabeza", cab=6 - 16 * k2)
        for ext in "td":
            for l in "ir":
                q.pisar(p, ext, l)
        return q.cola(p, t, 1.0, 2, -14)

    an = {"Quieto_Loop": (quieto, 5.0), "Paso_Loop": (paso, .72), "Correr_Loop": (correr, .38), "Sentado_Loop": (sentado, 5.0), "Dormir_Loop": (dormir, 3.4)}
    if nombre == "perro":
        an["Ladrar_Loop"] = (ladrar, .42)
    q.animar(an)
    return arm


def perro():
    return carnicero("perro", 1.0, (.33, .20, .105), (.12, .085, .06), True, "caidas", 1.0, 4200)


def gato():
    return carnicero("gato", .52, (.050, .046, .046), (.42, .40, .36), True, "paradas", .42, 2600)


# ---------------------------------------------------------------- gallina y rata
def bicho_simple(nombre, huesos, partes, color, voxel, quedan, extra, permitido, anims):
    cuerpo = fundir(nombre, partes, color, voxel, quedan, 3)
    arm = armar(huesos)
    pesar(cuerpo, arm, huesos, permitido, 4.0)
    extra(arm)
    for n, (f, dur) in anims.items():
        c = max(2, round(dur * FPS))
        grabar(arm, n, [f(i / c, arm).base() for i in range(c + 1)])
    return arm


def gallina():
    H = {"cuerpo": (None, (-.06, 0, .20), (.06, 0, .21)), "cuello": ("cuerpo", (.06, 0, .23), (.10, 0, .32)), "cabeza": ("cuello", (.10, 0, .32), (.15, 0, .335)),
         "ala.i": ("cuerpo", (.04, .07, .24), (-.09, .085, .22)), "ala.r": ("cuerpo", (.04, -.07, .24), (-.09, -.085, .22)),
         "pata.i": ("cuerpo", (.005, .035, .13), (.0, .035, .01)), "pata.r": ("cuerpo", (.005, -.035, .13), (.0, -.035, .01))}
    P = [[(-.17, 0, .31, .012, .035), (-.13, 0, .275, .035, .055), (-.08, 0, .225, .070, .075), (0, 0, .195, .080, .082), (.06, 0, .205, .064, .070), (.095, 0, .235, .036, .04)],
         [(.05, 0, .22, .045, .05), (.085, 0, .27, .030, .034), (.10, 0, .315, .022, .024), (.125, 0, .335, .022, .022), (.145, 0, .333, .012, .012)]]
    for s in (-1, 1):
        P.append([(.055, s * .062, .235, .014, .035), (0, s * .080, .222, .016, .046), (-.07, s * .078, .222, .012, .036), (-.12, s * .062, .235, .005, .012)])

    def color(v, n):
        t = V((.30, .13, .055)) * (1 + .45 * noise.noise(v * 34))
        if v.x < -.105:
            t = V((.035, .040, .038))
        if v.z > .26 and v.x > .05:
            t = V((.42, .22, .085))
        return t

    def extra(arm):
        m = Malla()
        m.palo("b_cuerno", (.145, 0, .333), (.172, 0, .326), .008, .002, 6)
        for x, h in ((.108, .016), (.120, .022), (.133, .015)):
            m.palo("b_rojo", (x, 0, .350), (x - .003, 0, .356 + h), .009, .004, 5)
        m.palo("b_rojo", (.140, 0, .322), (.138, 0, .300), .009, .005, 5)
        for s in (-1, 1):
            m.palo("b_hueco", (.130, s * .018, .340), (.131, s * .023, .341), .005, .003, 6)
        rigido(m, "cresta", arm, "cabeza")
        for l, s in (("i", 1), ("r", -1)):
            m = Malla()
            m.palo("b_cuerno", (.003, s * .035, .13), (.0, s * .035, .012), .007, .006, 5)
            for d in ((.045, 0), (.034, .026), (.034, -.026), (-.022, 0)):
                m.palo("b_cuerno", (0, s * .035, .010), (d[0], s * .035 + d[1], .004), .006, .003, 4)
            rigido(m, "pata" + l, arm, f"pata.{l}")

    def permitido(p, n):
        if n.startswith("pata"):
            return 0.0
        if n.startswith("ala"):
            s = 1 if n[-1] == "i" else -1
            return 1.0 if p[1] * s > .060 and p[0] < .07 else 0.0
        if n in ("cuello", "cabeza"):
            return 1.0 if p[0] > .035 and p[2] > .22 else 0.0
        return 1.0

    def quieta(t, arm):
        p = Pose(arm, H)
        k = clave(t, (0, 0), (.30, 0), (.36, 1), (.40, .6), (.44, 1), (.48, .6), (.52, 1), (.60, 0), (1, 0))
        p.girar("cuerpo", cab=30 * k)
        for l in "ir":
            p.apuntar(f"pata.{l}", p.m(f"pata.{l}").translation, V(H[f"pata.{l}"][2]))
        p.girar("cuello", cab=62 * k, lado=clave(t, (0, 0), (.08, 30), (.18, 30), (.26, 0), (.70, 0), (.74, -34), (.88, -34), (.94, 0), (1, 0)))
        return p

    def camina(t, arm, vel=1.0, alas=0.0):
        p = Pose(arm, H)
        p.girar("cuerpo", rolo=5 * onda(t), cab=alas * 12, mover=(0, 0, .006 * abs(onda(t))))
        for l, f in (("i", 0), ("r", .5)):
            av, al = ciclo(t + f, .55)
            p.apuntar(f"pata.{l}", p.m(f"pata.{l}").translation, V(H[f"pata.{l}"][2]) + V((av * .05 * vel, 0, al * .035)))
        p.girar("cuello", cab=16 * onda(t, 2, .2), mover=(.012 * onda(t, 2), 0, 0))
        for l, s in (("i", 1), ("r", -1)):
            p.girar(f"ala.{l}", rolo=s * alas * (45 + 48 * onda(t, 3)), lado=-s * alas * 34)
        return p
    return bicho_simple("gallina", H, P, color, .0065, 1700, extra, permitido,
                        {"Quieto_Loop": (quieta, 5.0), "Paso_Loop": (camina, .55), "Correr_Loop": (lambda t, a: camina(t, a, 1.5, 1.0), .34)})


def rata():
    H = {"cuerpo": (None, (-.06, 0, .035), (.03, 0, .035)), "cabeza": ("cuerpo", (.03, 0, .035), (.09, 0, .03)),
         "cola": ("cuerpo", (-.07, 0, .03), (-.13, 0, .015)), "cola2": ("cola", (-.13, 0, .015), (-.20, 0, .012)),
         "ta": ("cuerpo", (-.04, 0, .03), (-.03, 0, .0)), "da": ("cuerpo", (.03, 0, .028), (.04, 0, 0))}
    P = [[(-.085, 0, .03, .010, .012), (-.05, 0, .037, .028, .032), (0, 0, .036, .025, .028), (.045, 0, .036, .018, .020), (.075, 0, .032, .011, .012), (.095, 0, .028, .004, .004)],
         [(-.08, 0, .028, .006, .006), (-.13, 0, .012, .0045, .0045), (-.20, 0, .010, .002, .002)]]
    for s in (-1, 1):
        P.append([(-.045, s * .022, .025, .010, .016), (-.03, s * .026, .006, .006, .012)])
        P.append([(.030, s * .016, .022, .007, .010), (.042, s * .018, .005, .005, .010)])
        P.append([(.052, s * .013, .050, .008, .003), (.054, s * .016, .058, .006, .003)])

    def corre(t, arm):
        p = Pose(arm, H)
        p.girar("cuerpo", cab=9 * onda(t), mover=(0, 0, .006 * abs(onda(t, 1, .1))))
        p.girar("cabeza", cab=-8 * onda(t))
        p.girar("ta", cab=38 * onda(t))
        p.girar("da", cab=-38 * onda(t))
        p.girar("cola", lado=10 * onda(t), cab=-10)
        p.girar("cola2", lado=16 * onda(t, 1, -.2))
        return p

    def quieta(t, arm):
        p = Pose(arm, H)
        p.girar("cabeza", cab=-10 + 5 * onda(t, 12), lado=16 * onda(t))
        p.girar("cola", lado=8 * onda(t))
        return p
    return bicho_simple("rata", H, P, lambda v, n: V((.085, .068, .055)) * (1 + .3 * noise.noise(v * 60)) if v.x > -.085 else V((.26, .16, .13)), .0032, 900,
                        lambda a: None, lambda p, n: (1.0 if p[0] < -.07 else 0.0) if n.startswith("cola") else 1.0,
                        {"Correr_Loop": (corre, .22), "Quieto_Loop": (quieta, 2.0)})


FORMAS = {"caballo": caballo, "perro": perro, "gato": gato, "gallina": gallina, "rata": rata}


def main():
    ar = comun.argumentos()
    os.makedirs(ar[0], exist_ok=True)
    for nombre in (ar[1].split(",") if len(ar) > 1 else FORMAS):
        comun.escena_vacia()
        for a in list(bpy.data.actions):
            bpy.data.actions.remove(a)
        arm = FORMAS[nombre]()
        (arm.animation_data or arm.animation_data_create()).action = None      # sin este bloque no exporta las acciones
        ruta = os.path.join(ar[0], f"{nombre}.glb")
        comun.exportar_glb(ruta, animaciones=True)
        caras = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
        print(f"ANIMAL {nombre}: {caras} caras, {len(bpy.data.actions)} animaciones, {os.path.getsize(ruta) // 1024} KB")


if __name__ == "__main__":
    main()
