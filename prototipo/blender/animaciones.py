"""Animaciones propias del juego, calculadas cuadro por cuadro.

Las marchas y esperas toman las piernas de la librería (CC0 de Quaternius) y lo demás es nuestro: el arma
tiene su propio hueso, las manos la agarran de verdad (cinemática inversa) y los pies pisan donde se les dice.
Espacio del esqueleto: Z arriba, el muñeco mira a -Y, la izquierda es +X. 24 cuadros por segundo.
"""
import math

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

FPS = 24
ARMA = "arma"
rad = math.radians
SPINE = ["DEF-spine.001", "DEF-spine.002", "DEF-spine.003"]


def v(x, y=None, z=None):
    return Vector(x) if y is None else Vector((x, y, z))


def base(y, z):
    """Orientación con el eje Y dado y el Z lo más cerca posible del pedido."""
    y = v(y).normalized()
    z = v(z)
    z = (z - y * z.dot(y))
    z = z.normalized() if z.length > 1e-5 else y.orthogonal().normalized()
    x = y.cross(z)
    return Matrix((x, y, z)).transposed()


def marco(o, y, z):
    return Matrix.Translation(v(o)) @ base(y, z).to_4x4()


def suave(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3 - 2 * t)


def clave(t, *pares, f=suave):
    """Valor en t de una lista de (tiempo, valor), con entrada y salida suaves."""
    if t <= pares[0][0]:
        return v(pares[0][1]) if hasattr(pares[0][1], "__len__") else pares[0][1]
    for (a, x), (b, y) in zip(pares, pares[1:]):
        if t <= b:
            k = f((t - a) / max(b - a, 1e-6))
            if hasattr(x, "__len__"):
                return v(x) * (1 - k) + v(y) * k
            return x * (1 - k) + y * k
    x = pares[-1][1]
    return v(x) if hasattr(x, "__len__") else x


def mezclar(a, b, k):
    """Entre dos marcos: posición recta, giro por el camino corto."""
    return Matrix.LocRotScale(a.translation.lerp(b.translation, k), a.to_quaternion().slerp(b.to_quaternion(), k), None)


def onda(t, vueltas=1, fase=0.0):
    return math.sin((t * vueltas + fase) * 2 * math.pi)


class Esqueleto:
    def __init__(self, arm):
        self.arm = arm
        self.padre, self.rel, self.rest = {}, {}, {}
        self.orden = []
        for b in arm.data.bones:          # vienen de padre a hijo
            self.orden.append(b.name)
            self.padre[b.name] = b.parent.name if b.parent else None
            self.rest[b.name] = b.matrix_local.copy()
            self.rel[b.name] = (b.parent.matrix_local.inverted() @ b.matrix_local) if b.parent else b.matrix_local.copy()
        self.largo = {n: (arm.data.bones[n].tail_local - arm.data.bones[n].head_local).length for n in self.orden}
        for l in "LR":
            for a, b in (("upper_arm", "forearm"), ("forearm", "hand"), ("thigh", "shin"), ("shin", "foot")):
                a, b = f"DEF-{a}.{l}", f"DEF-{b}.{l}"
                self.largo[a] = (self.rest[b].translation - self.rest[a].translation).length
        self._leidas = {}

    def leer(self, nombre):
        """Todas las poses de una animación de la librería."""
        if nombre not in self._leidas:
            ac = bpy.data.actions[nombre]
            d = self.arm.animation_data or self.arm.animation_data_create()
            for t in list(d.nla_tracks):
                d.nla_tracks.remove(t)
            d.action = ac
            if ac.slots:
                d.action_slot = ac.slots[0]
            r = []
            for f in range(int(ac.frame_range[0]), int(ac.frame_range[1]) + 1):
                bpy.context.scene.frame_set(f)
                r.append({b.name: b.matrix_basis.copy() for b in self.arm.pose.bones})
            d.action = None
            self._leidas[nombre] = r
        return self._leidas[nombre]


class Pose:
    def __init__(self, esq, de=None, t=0.0):
        self.e = esq
        if de:
            c = esq.leer(de)
            q = (t % 1.0) * (len(c) - 1)
            i = int(q)
            a, b, k = c[i], c[min(i + 1, len(c) - 1)], q - i
            self.b = {n: mezclar(a[n], b[n], k) for n in esq.orden if n != ARMA}
        else:
            self.b = {n: Matrix.Identity(4) for n in esq.orden if n != ARMA}
        if ARMA in esq.rel:
            self.b[ARMA] = Matrix.Identity(4)
        self._m = {}

    def m(self, n):
        if n not in self._m:
            p = self.e.padre[n]
            r = self.e.rel[n] @ self.b[n]
            self._m[n] = self.m(p) @ r if p else r
        return self._m[n]

    def poner(self, n, mat):
        p = self.e.padre[n]
        self.b[n] = self.e.rel[n].inverted() @ ((self.m(p).inverted() @ mat) if p else mat)
        self._m.clear()

    def girar(self, n, eje, gr):
        """Gira un hueso (y lo que cuelga de él) alrededor de su cabeza, en ejes del esqueleto."""
        a = self.m(n)
        o = Matrix.Translation(a.translation)
        self.poner(n, o @ Matrix.Rotation(rad(gr), 4, v(eje)) @ o.inverted() @ a)
        return self

    def torso(self, x=0.0, y=0.0, z=0.0):
        """Reparte una inclinación (x adelante, y al costado, z torsión) por la columna."""
        for n in SPINE:
            for e, g in (((1, 0, 0), x), ((0, 1, 0), y), ((0, 0, 1), z)):
                if g:
                    self.girar(n, e, g / 3)
        return self

    def cabeza(self, x=0.0, y=0.0, z=0.0):
        for n in ("DEF-neck", "DEF-head"):
            for e, g in (((1, 0, 0), x), ((0, 1, 0), y), ((0, 0, 1), z)):
                if g:
                    self.girar(n, e, g / 2)
        return self

    def mirar(self, y=(0, -1, 0), k=1.0):
        """La cabeza queda derecha y mirando hacia y, haga lo que haga el torso."""
        r = self.e.rest["DEF-head"].to_3x3()
        giro = v(0, -1, 0).rotation_difference(v(y).normalized())
        q = (giro.to_matrix() @ r).to_quaternion()
        for n, f in (("DEF-neck", 0.5), ("DEF-head", 1.0)):
            a = self.m(n)
            meta = q if n == "DEF-head" else (giro.to_matrix() @ self.e.rest[n].to_3x3()).to_quaternion()
            self.poner(n, Matrix.LocRotScale(a.translation, a.to_quaternion().slerp(meta, f * k), None))
        return self

    def enderezar(self, k, huesos=SPINE + ["DEF-neck", "DEF-head"]):
        for n in huesos:
            a = self.b[n]
            self.b[n] = Matrix.LocRotScale(a.translation * (1 - k), a.to_quaternion().slerp(Quaternion(), k), None)
        self._m.clear()
        return self

    def cadera(self, d=(0, 0, 0), x=0.0, y=0.0, z=0.0):
        a = self.m("DEF-hips")
        o = Matrix.Translation(a.translation)
        r = Matrix.Rotation(rad(z), 4, "Z") @ Matrix.Rotation(rad(y), 4, "Y") @ Matrix.Rotation(rad(x), 4, "X")
        self.poner("DEF-hips", Matrix.Translation(v(d)) @ o @ r @ o.inverted() @ a)
        return self

    def pecho(self, p):
        """Del espacio del pecho en reposo al de la pose: lo que se lleva encima acompaña al torso."""
        t = self.m("DEF-spine.003") @ self.e.rest["DEF-spine.003"].inverted()
        if isinstance(p, Matrix):
            return t @ p
        return t @ v(p)

    def _dos_huesos(self, a, b, meta, hacia):
        """Resuelve codo o rodilla. 'hacia' es para dónde apunta la articulación."""
        s = self.m(a).translation
        la, lb = self.e.largo[a], self.e.largo[b]
        d = v(meta) - s
        l = min(max(d.length, abs(la - lb) + 0.02), (la + lb) * 0.9985)
        u = d.normalized()
        k = (la * la - lb * lb + l * l) / (2 * l)
        h = math.sqrt(max(la * la - k * k, 0.0))
        w = v(hacia)
        w = w - u * w.dot(u)
        w = w.normalized() if w.length > 1e-4 else u.orthogonal().normalized()
        codo = s + u * k + w * h
        fin = s + u * l
        self.poner(a, marco(s, codo - s, -w))
        self.poner(b, marco(codo, fin - codo, -w))
        return fin

    def mano(self, l, muneca, pulgar, palma, codo=None):
        """Lleva la muñeca a un punto con la mano orientada: pulgar y palma son direcciones."""
        s = 1 if l == "L" else -1
        fin = self._dos_huesos(f"DEF-upper_arm.{l}", f"DEF-forearm.{l}", muneca, codo or (s * 0.7, 0.35, -1))
        z = v(pulgar).normalized()
        x = v(palma) * s
        x = (x - z * x.dot(z)).normalized()
        r = Matrix((x, z.cross(x), z)).transposed()
        # la torsión de la muñeca se reparte con el antebrazo
        f = self.m(f"DEF-forearm.{l}")
        q = (f.to_3x3().inverted() @ r).to_quaternion()
        tw = 2 * math.atan2(q.y, q.w)
        tw = (tw + math.pi) % (2 * math.pi) - math.pi
        self.poner(f"DEF-forearm.{l}", f @ Matrix.Rotation(tw * 0.55, 4, "Y"))
        self.poner(f"DEF-hand.{l}", Matrix.Translation(fin) @ r.to_4x4())
        return self

    def agarrar(self, l, punto, pulgar, palma, codo=None, cierre=1.0, hondo=0.098, alto=0.030):
        """La mano se cierra sobre un punto de un mango; el pulgar corre a lo largo del mango."""
        s = 1 if l == "L" else -1
        z = v(pulgar).normalized()
        n = v(palma)
        n = (n - z * n.dot(z)).normalized()
        dedos = z.cross(n * s)
        self.mano(l, v(punto) - dedos * hondo - n * alto, z, n, codo)
        return self.cerrar(l, cierre)

    def cerrar(self, l, k):
        for d, m in (("f_index", 0.94), ("f_middle", 1.0), ("f_ring", 1.02), ("f_pinky", 1.05)):
            for i, g in ((1, 62), (2, 88), (3, 52)):
                n = f"DEF-{d}.0{i}.{l}"
                self.b[n] = Matrix.Rotation(rad(g * k * m), 4, "X")
        for i, g in ((1, 18), (2, 30), (3, 34)):
            self.b[f"DEF-thumb.0{i}.{l}"] = Matrix.Rotation(rad(g * k), 4, "X")
        self._m.clear()
        return self

    def pie(self, l, tobillo, giro=0.0, punta=0.0, rodilla=None):
        """Tobillo en un punto; giro hacia afuera y talón levantado, en grados."""
        s = 1 if l == "L" else -1
        g = rad(giro * s)
        self._dos_huesos(f"DEF-thigh.{l}", f"DEF-shin.{l}", tobillo, rodilla or (math.sin(g), -math.cos(g), 0))
        r = Matrix.Rotation(g, 3, "Z") @ Matrix.Rotation(rad(punta), 3, "X")
        n = f"DEF-foot.{l}"
        a = self.m(n)
        self.poner(n, Matrix.Translation(a.translation) @ (r @ self.e.rest[n].to_3x3()).to_4x4())
        n = f"DEF-toe.{l}"
        a = self.m(n)
        q = min(punta, 0) if punta < 0 else 0.0
        self.poner(n, Matrix.Translation(a.translation) @ (Matrix.Rotation(g, 3, "Z") @ Matrix.Rotation(rad(q), 3, "X") @ self.e.rest[n].to_3x3()).to_4x4())
        return self

    def parado(self, dx=0.0, izq=(0.10, 0.02), der=(-0.10, 0.03), gi=14, gd=16, baja=0.012):
        self.cadera((dx, 0, -baja))
        self.pie("L", (izq[0], izq[1] + 0.036, 0.104), gi)
        return self.pie("R", (der[0], der[1] + 0.036, 0.104), gd)

    def arma(self, mat):
        self.poner(ARMA, mat)
        return mat


# ---------------------------------------------------------------- mosquete
# marco del arma: origen en la garganta de la culata, Y hacia la boca, Z hacia la mira
CULATA, BOCA = -0.40, 1.07


def en(mat, y, x=0.0, z=0.0):
    return mat @ v(x, y, z)


def al_descanso(p, m=None):
    """Descansen: la culata en el piso, junto al pie derecho."""
    m = p.arma(m or marco((-0.265, -0.125, -CULATA + 0.012), (0.035, -0.035, 1), (0, 1, 0)))
    p.agarrar("R", en(m, 0.47), (0.05, -0.55, 0.85), (1, 0.15, 0), codo=(-0.6, 0.8, -0.3))
    return m


def suelta(p, l, x=0.265, y=0.0, z=0.90):
    """Brazo caído, con el codo apenas doblado."""
    s = 1 if l == "L" else -1
    p.mano(l, (s * x, y, z), (s * 0.12, -1, 0.05), (-s, -0.1, 0.05), codo=(s * 0.5, 1, 0))
    return p.cerrar(l, 0.34)


def respirar(p, t, k=1.0, vueltas=2):
    p.torso(x=0.9 * k * onda(t, vueltas))
    for l, s in (("L", 1), ("R", -1)):
        p.girar(f"DEF-shoulder.{l}", (0, 1, 0), -s * 0.8 * k * onda(t, vueltas, 0.1))


def firme(e, t):
    p = Pose(e)
    dx = 0.014 * onda(t)
    p.parado(dx, izq=(0.13, -0.01), der=(-0.09, 0.03))
    p.cadera(y=1.4 * onda(t))
    respirar(p, t, 1.0, 3)
    p.torso(x=-1.0, y=-1.2 * onda(t))
    p.cabeza(z=clave(t, (0, 0), (0.12, 0), (0.24, 14), (0.42, 14), (0.56, -16), (0.78, -16), (0.92, 0), (1, 0)), x=2)
    al_descanso(p)
    suelta(p, "L")
    return p


def charla(e, t):
    p = Pose(e)
    p.parado(0.02 + 0.010 * onda(t), izq=(0.14, -0.03), der=(-0.09, 0.03), gi=24)
    respirar(p, t, 1.0, 2)
    p.torso(z=4 * onda(t, 1, 0.1))
    p.cabeza(z=7 * onda(t, 1), x=3 + 3.5 * onda(t, 3), y=3 * onda(t, 2, 0.2))
    al_descanso(p)
    k = 0.5 + 0.5 * onda(t, 2, -0.2)
    p.mano("L", (0.27 + 0.05 * onda(t, 1), -0.24 - 0.06 * k, 1.12 + 0.10 * k), (0.4, -0.3, 0.9), (-0.6, -0.4, 0.5 + 0.4 * k), codo=(0.6, 0.5, -1))
    p.cerrar("L", 0.25 + 0.2 * k)
    return p


def beber(e, t):
    """Apoyado en el mosquete, se manda un trago cada tanto."""
    p = Pose(e)
    k = clave(t, (0.0, 0.0), (0.18, 0.0), (0.34, 1.0), (0.60, 1.0), (0.76, 0.0), (1.0, 0.0))
    p.parado(0.03 * onda(t), izq=(0.16, -0.04), der=(-0.09, 0.03), gi=26)
    p.torso(x=4 - 11 * k, y=3 * onda(t))
    p.cabeza(x=6 - 20 * k, z=5 * onda(t))
    al_descanso(p)
    b = p.m("DEF-head").translation + v(0.055, -0.17, 0.035)
    a = v(0.26, -0.27, 1.05)
    p.mano("L", a.lerp(b, k), v(0.2, -0.9, 0.3).lerp(v(-0.4, -0.55, -0.6), k), (-1, 0.1, 0), codo=(0.9, 0.0, -0.8 + 0.7 * k))
    p.cerrar("L", 0.8)
    return p


def marcha(e, t):
    """Al hombro: la culata en la mano izquierda, el caño sobre el hombro y el brazo derecho acompaña."""
    p = Pose(e, "Walk_Loop", t)
    p.enderezar(0.75)
    p.torso(x=-1.5)
    z = 0.006 * onda(t, 2)
    m = p.pecho(marco((0.158, -0.080 + z, 1.345 + z), (-0.03, 0.44, 0.90), (0.04, -0.9, 0.44)))
    p.arma(m)
    d = m.to_3x3()
    p.agarrar("L", en(m, CULATA + 0.035, 0, -0.035), d @ v(1, 0, 0), d @ v(0, 1, 0.15), codo=(0.55, 0.9, -0.5), cierre=0.75, alto=0.034)
    # brazo derecho: péndulo corto de infantería
    b = p.m("DEF-upper_arm.R").translation
    k = onda(t, 1, FASE_BRAZO)
    p.mano("R", b + v(-0.055, -0.03 - 0.20 * k, -0.525 + 0.035 * abs(k)), (-0.1, -1, 0.25 * k), (1, -0.1, 0), codo=(-0.4, 1, 0))
    p.cerrar("R", 0.55)
    p.mirar((0, -1, 0.0), 0.8)
    return p


FASE_BRAZO = 0.0


def cruzado(p, m=None, bajo=0.0):
    """Arma terciada: cruzada delante del pecho con las dos manos."""
    m = p.arma(p.pecho(m or marco((-0.150, -0.235, 1.085 - bajo), (0.50, -0.10, 0.80), (0.55, -0.62, -0.42))))
    d = m.to_3x3()
    p.agarrar("R", en(m, -0.01), d @ v(0.0, 1, 0.1), d @ v(0.7, 0, 0.7), codo=(-0.8, 0.6, -0.8))
    p.agarrar("L", en(m, 0.44), d @ v(0, 1, 0), d @ v(-0.5, 0, 0.9), codo=(0.6, 0.2, -1), cierre=0.9)
    return m


def trote(e, t):
    p = Pose(e, "Jog_Fwd_Loop", t)
    p.enderezar(0.35)
    p.torso(x=5, z=4 * onda(t))
    b = 0.018 * onda(t, 2, 0.1)
    g = 5 * onda(t, 1, 0.15)
    r = Matrix.Rotation(rad(g), 3, "X")
    cruzado(p, marco((-0.150, -0.245, 1.075 + b), r @ v(0.50, -0.10, 0.80), r @ v(0.55, -0.62, -0.42)))
    p.mirar((0, -1, -0.05), 0.8)
    return p


def listo(e, t):
    """Alerta: rodillas flojas, el arma a la cadera y la vista que barre la calle."""
    p = Pose(e)
    p.cadera((0, -0.02, -0.055 + 0.004 * onda(t, 2)), z=-24)
    p.pie("L", (0.13, -0.20 + 0.036, 0.104), 4)
    p.pie("R", (-0.14, 0.16 + 0.036, 0.104), 42)
    p.torso(x=9, z=-10)
    g = clave(t, (0, 0), (0.10, 0), (0.28, 20), (0.42, 20), (0.64, -22), (0.80, -22), (0.95, 0), (1, 0))
    p.torso(z=g * 0.30)
    a = Matrix.Rotation(rad(g * 0.30), 3, "Z")
    m = p.arma(marco(a @ v(-0.205, -0.10, 1.060), a @ v(0.20, -1, 0.22), (0, 0.2, 1)))
    d = m.to_3x3()
    p.agarrar("R", en(m, -0.01), d @ v(0, 1, 0.5), d @ v(1, 0, 0.35), codo=(-0.7, 1, -0.4))
    p.agarrar("L", en(m, 0.40), d @ v(0, 1, 0), d @ v(-0.45, 0, 0.9), codo=(0.6, 0.1, -1), cierre=0.9)
    p.mirar(Matrix.Rotation(rad(g), 3, "Z") @ v(0, -1, -0.04))
    return p


def puntear(p, retro=0.0, sube=0.0, baja=0.0, tiembla=0.0):
    """Mosquete a la cara. retro, sube: el culatazo."""
    p.cadera((0, 0.02 + retro * 0.25, -0.050), z=-46)
    p.pie("L", (0.10, -0.24 + 0.036, 0.104), 2)
    p.pie("R", (-0.10, 0.22 + 0.036, 0.104), 62)
    p.torso(x=5 - retro * 55, z=-14)
    dir_ = Matrix.Rotation(rad(-sube), 3, "X") @ v(0.012, -1, -0.02 + tiembla)
    m = p.arma(marco((-0.078, -0.268 + retro, 1.490 + retro * 0.12), dir_, (0, 0, 1)))
    d = m.to_3x3()
    p.girar("DEF-shoulder.R", (0, 1, 0), 9)
    p.agarrar("R", en(m, -0.015, 0, -0.008), d @ v(0.0, 0.7, 1), d @ v(1, 0.0, 0.2), codo=(-1, 0.25, -0.25))
    p.agarrar("L", en(m, 0.33, 0, -0.01), d @ v(0, 1, 0), d @ v(-0.35, 0, 1), codo=(0.55, -0.1, -1), cierre=0.85)
    p.mirar((-0.02, -1, -0.07))
    p.cabeza(y=-13)
    return m


def apuntar(e, t):
    p = Pose(e)
    puntear(p, tiembla=0.006 * onda(t, 1) + 0.003 * onda(t, 3))
    return p


def disparo(e, t):
    p = Pose(e)
    s = t * 0.75
    k = 0.0 if s < 0.02 else math.exp(-(s - 0.02) * 9.0)
    q = clave(s, (0, 0), (0.03, 1), (0.10, 0.9), (0.45, 0))
    puntear(p, retro=0.060 * q, sube=8.5 * k * (1 if s >= 0.02 else 0))
    return p


def recargar(e, t):
    """Cartucho, morder, cebar, volcar la pólvora y tres golpes de baqueta."""
    p = Pose(e)
    k = clave(t, (0.0, 0.0), (0.09, 1.0), (0.93, 1.0), (1.0, 0.0))
    p.cadera((0, 0, -0.030), z=-10 * k)
    p.pie("L", (0.12, -0.10 + 0.036, 0.104), 10)
    p.pie("R", (-0.12, 0.10 + 0.036, 0.104), 34)
    ariete = clave(t, (0.60, 0.0), (0.635, 0.0), (0.67, 1.0), (0.70, 0.0), (0.735, 1.0), (0.77, 0.0), (0.805, 1.0), (0.85, 0.0))
    p.torso(x=8 + 4 * ariete, z=3)
    ini = marco((-0.10, -0.26, 1.10), (0.45, -0.25, 0.80), (0.5, -0.6, -0.42))
    pie_ = marco((0.115, -0.30, -CULATA + 0.012), (-0.10, 0.03, 1), (0, -1, 0))
    m = p.arma(mezclar(ini, pie_, k))
    d = m.to_3x3()
    p.agarrar("L", en(m, 0.44 + 0.16 * k), d @ v(0, 1, 0), d @ v(-0.9, 0, -0.4 + 0.8 * (1 - k)), codo=(1, 0.3, -0.7))
    boca = en(m, BOCA) + v(0, 0, 0.02)
    cara = p.m("DEF-head").translation + v(-0.035, -0.150, 0.015)
    garg = en(ini, 0.0)
    bols = v(-0.215, 0.02, 0.98)
    h = clave(t, (0.0, garg), (0.09, garg), (0.17, bols), (0.21, bols), (0.31, cara), (0.37, cara), (0.46, boca + v(-0.01, -0.02, 0.05)), (0.56, boca + v(-0.01, -0.02, 0.03)), (0.60, boca + v(0, 0, 0.26)))
    if t > 0.60:
        h = boca + v(0, 0, 0.27 - 0.24 * ariete)
    if t > 0.85:
        h = clave(t, (0.85, boca + v(0, 0, 0.27)), (0.93, garg), (1.0, garg))
    c = clave(t, (0.09, 0), (0.17, 1), (0.85, 1), (0.95, 0))
    pul = (d @ v(0, 1, 0)).lerp(v(0.35, -0.35, 0.85), c)
    p.agarrar("R", h, pul, v(1, -0.25, 0.1), codo=(-1, 0.3, -0.55))
    mira = clave(t, (0.09, (0, -1, -0.05)), (0.18, (-0.3, -1, -0.55)), (0.30, (0, -1, -0.15)), (0.45, (0.05, -1, -0.32)), (0.86, (0.05, -1, -0.25)), (0.95, (0, -1, 0)))
    p.mirar(mira, 0.9)
    return p


def caida(e, t):
    """La caída de la librería, con el mosquete que se escapa de las manos y rebota."""
    p = Pose(e, "Death01", min(t, 0.9999))
    s = t * 57 / 24
    a = marco((-0.15, -0.26, 1.08), (0.50, -0.10, 0.80), (0.55, -0.62, -0.42))
    b = marco((-0.62, -0.10, 0.035), (0.25, -1, 0.0), (1, 0.25, 0.12))
    k = min(1.0, s / 0.55)
    m = mezclar(a, b, suave(k))
    m.translation.z = a.translation.z + (b.translation.z - a.translation.z) * k * k
    if s > 0.55:
        q = s - 0.55
        m.translation.z += abs(math.sin(q * 11)) * 0.07 * math.exp(-q * 6)
    p.arma(m)
    for l in "LR":
        p.cerrar(l, clave(s, (0, 0.9), (0.4, 0.3)))
    return p


def atado(e, t):
    """Sentado en el suelo, manos a la espalda y tobillos juntos; cada tanto forcejea."""
    p = Pose(e)
    f = clave(t, (0.0, 0), (0.45, 0), (0.52, 1), (0.86, 1), (0.94, 0), (1, 0))
    s = f * onda(t, 16)
    p.cadera((0, 0.18, -0.785), x=-14, z=2.5 * s)
    for l, k in (("L", 1), ("R", -1)):
        p.pie(l, (k * 0.045, -0.585 + 0.02 * s * k, 0.085), 4, punta=-78, rodilla=(k * 0.12, -0.2, 1))
    p.torso(x=26 - 6 * f, z=7 * s, y=4 * s)
    c = p.m("DEF-hips").translation
    for l, k in (("L", 1), ("R", -1)):
        p.mano(l, c + v(k * 0.045 + 0.018 * s, 0.185, 0.115 + 0.02 * f), (-k * 0.25, 0.2, -1), (-k * 0.35, 1, 0), codo=(k, 0.9, 0.2))
        p.cerrar(l, 0.55)
    p.cabeza(x=clave(t, (0, 24), (0.45, 26), (0.54, 2), (0.84, 4), (1, 24)), z=9 * s)
    if ARMA in e.rel:
        p.arma(marco((-0.62, -0.10, 0.035), (0.25, -1, 0.0), (1, 0.25, 0.12)))
    return p


HOMBRO = (-0.165, -0.02, 1.625)       # dónde apoya la cintura del que va a cuestas


def colgado(e, t):
    """El cuerpo doblado sobre el hombro de quien lo lleva, en el espacio del que carga."""
    p = Pose(e)
    c = p.m("DEF-hips")
    r = Matrix.Rotation(math.pi, 3, v(0, 1, 1)).to_4x4()
    b = 1.5 * onda(t, 2)
    p.poner("DEF-hips", Matrix.Translation(v(HOMBRO)) @ r @ Matrix.Translation(-c.translation) @ c)
    p.girar("DEF-hips", (1, 0, 0), -14)
    for n, g in zip(SPINE, (-24, -20, -12)):
        p.girar(n, (1, 0, 0), g - b * 0.4)
    p.cabeza(x=-8 - b, z=5)
    for l, k in (("L", 1), ("R", -1)):          # girado: su izquierda queda en -X
        s = p.m(f"DEF-upper_arm.{l}").translation
        p.mano(l, s + v(-k * 0.02, -0.03 + 0.03 * onda(t, 2, 0.1), -0.53), (0, -1, -0.1), (k, 0, 0), codo=(-k * 0.3, 1, 0))
        p.cerrar(l, 0.3)
        q = p.m(f"DEF-thigh.{l}").translation
        p.pie(l, q + v(0, -0.245 - 0.012 * onda(t, 2), -0.745), 0, rodilla=(0, -1, 0.1))
        f = f"DEF-foot.{l}"
        a = p.m(f)
        p.poner(f, marco(a.translation, (0, 0.55, -0.85), (0, -0.85, -0.5)))
        p.b[f"DEF-toe.{l}"] = Matrix.Identity(4)
        p._m.clear()
    return p


# ---------------------------------------------------------------- oficial (la pistola es su arma: Y a la boca)
def of_firme(e, t):
    p = Pose(e)
    p.parado(0.010 * onda(t), izq=(0.10, 0.0), der=(-0.10, 0.02), gi=22, gd=22)
    respirar(p, t, 1.0, 3)
    p.torso(x=-3.5)
    p.cabeza(z=clave(t, (0, 0), (0.15, 0), (0.28, 16), (0.46, 16), (0.62, -14), (0.82, -14), (0.94, 0), (1, 0)), x=-2)
    c = p.pecho((0, 0.215, 1.045))
    p.mano("L", c + v(0.085, 0.0, 0.0), (0.2, 0.1, 1), (0, 1, 0.1), codo=(1, 0.5, 0))
    p.mano("R", c + v(-0.075, 0.035, 0.012), (-0.2, 0.1, 1), (0, 1, 0.1), codo=(-1, 0.5, 0))
    p.cerrar("L", 0.5).cerrar("R", 0.6)
    return p


def of_charla(e, t):
    p = Pose(e)
    p.parado(0.012 * onda(t), izq=(0.13, -0.03), der=(-0.10, 0.03), gi=26, gd=22)
    respirar(p, t, 1.0, 2)
    p.torso(x=-3, z=5 * onda(t))
    p.cabeza(z=8 * onda(t), x=2 + 3 * onda(t, 3))
    p.mano("L", p.pecho((0.20, 0.205, 1.045)), (0.2, 0.1, 1), (0, 1, 0.1), codo=(1, 0.5, 0))
    p.cerrar("L", 0.5)
    k = 0.5 + 0.5 * onda(t, 3)
    p.mano("R", v(-0.20, -0.36, 1.17 + 0.09 * k), (0.1, -0.5, 0.9), (0.9, -0.3, 0.1), codo=(-0.8, 0.6, -0.8))
    p.cerrar("R", 0.75)
    a = "DEF-f_index.0%d.R"
    for i in (1, 2, 3):
        p.b[a % i] = Matrix.Identity(4)
    p._m.clear()
    return p


def of_marcha(e, t):
    p = Pose(e, "Walk_Formal_Loop", t)
    p.enderezar(0.8)
    p.torso(x=-2.5)
    h = p.m("DEF-hips") @ e.rest["DEF-hips"].inverted()
    p.agarrar("L", h @ v(0.232, 0.030, 1.035), (-0.3, -0.9, 0.35), (0.2, -0.2, -1), codo=(0.9, 0.9, -0.2), cierre=0.7)
    p.mirar((0, -1, 0.02), 0.8)
    return p


def of_listo(e, t):
    p = Pose(e)
    p.cadera((0, 0, -0.035), z=18)
    p.pie("L", (0.13, 0.12 + 0.036, 0.104), 36)
    p.pie("R", (-0.12, -0.12 + 0.036, 0.104), 6)
    g = clave(t, (0, 0), (0.10, 0), (0.28, 20), (0.42, 20), (0.64, -22), (0.80, -22), (0.95, 0), (1, 0))
    p.torso(x=3, z=g * 0.3)
    m = p.arma(p.pecho(marco((-0.245, -0.245, 1.415), (0.03, -0.25, 1), (0, 1, 0.25))))
    pistola(p, m)
    h = p.m("DEF-hips") @ e.rest["DEF-hips"].inverted()
    p.agarrar("L", h @ v(0.232, 0.030, 1.035), (-0.3, -0.9, 0.35), (0.2, -0.2, -1), codo=(0.9, 0.9, -0.2), cierre=0.7)
    p.mirar(Matrix.Rotation(rad(g), 3, "Z") @ v(0, -1, -0.02))
    return p


def pistola(p, m):
    d = m.to_3x3()
    p.agarrar("R", en(m, -0.055, 0, -0.045), d @ v(0, 0.45, 1), d @ v(1, 0, 0), codo=(-0.6, 0.7, -1))


def of_puntear(p, retro=0.0, sube=0.0, tiembla=0.0):
    """De perfil, como en un duelo."""
    p.cadera((0, 0, -0.022), z=58)
    p.pie("R", (-0.05, -0.17 + 0.036, 0.104), -2)
    p.pie("L", (0.06, 0.17 + 0.036, 0.104), 78)
    p.torso(x=0, z=12)
    m = p.arma(marco((-0.045, -0.640 + retro, 1.500 + 0.004 * sube), Matrix.Rotation(rad(-sube), 3, "X") @ v(0, -1, tiembla), (0, 0, 1)))
    pistola(p, m)
    c = p.m("DEF-hips").translation
    p.mano("L", c + v(0.02, 0.20, 0.10), (0, 0, 1), (-0.8, 0.5, 0), codo=(0.3, 1, 0))
    p.cerrar("L", 0.6)
    p.mirar((-0.03, -1, -0.03))


def of_apuntar(e, t):
    p = Pose(e)
    of_puntear(p, tiembla=0.008 * onda(t))
    return p


def of_disparo(e, t):
    p = Pose(e)
    s = t * 0.75
    k = 0.0 if s < 0.02 else math.exp(-(s - 0.02) * 7.0)
    of_puntear(p, retro=0.09 * k, sube=30 * k)
    return p


def of_trote(e, t):
    p = Pose(e, "Jog_Fwd_Loop", t)
    p.enderezar(0.4)
    p.torso(x=3)
    k = onda(t, 1, 0.1)
    m = p.arma(p.pecho(marco((-0.25, -0.25 - 0.05 * k, 1.36 + 0.02 * onda(t, 2)), (0.04, -0.35 - 0.1 * k, 1), (0, 1, 0.3))))
    pistola(p, m)
    p.mirar((0, -1, -0.03), 0.8)
    return p


def of_recargar(e, t):
    p = Pose(e)
    k = clave(t, (0.0, 0.0), (0.09, 1.0), (0.93, 1.0), (1.0, 0.0))
    p.parado(0, izq=(0.12, -0.05), der=(-0.12, 0.05), gi=20, gd=26, baja=0.02)
    ar = clave(t, (0.60, 0.0), (0.64, 0.0), (0.68, 1.0), (0.72, 0.0), (0.77, 1.0), (0.82, 0.0))
    p.torso(x=5)
    m = p.arma(mezclar(marco((-0.24, -0.25, 1.40), (0.03, -0.25, 1), (0, 1, 0.25)), marco((0.045, -0.27, 1.150), (-0.18, -0.10, 1), (0, 1, 0.1)), k))
    d = m.to_3x3()
    p.agarrar("L", en(m, -0.055, 0, -0.045), d @ v(0, 0.45, 1), d @ v(-1, 0, 0), codo=(0.8, 0.7, -1))
    boca = en(m, 0.25)
    cara = p.m("DEF-head").translation + v(-0.035, -0.150, 0.015)
    bols = v(-0.21, 0.0, 1.0)
    g0 = en(m, 0.02)
    h = clave(t, (0.0, g0), (0.09, g0), (0.17, bols), (0.21, bols), (0.31, cara), (0.37, cara), (0.46, boca + v(-0.01, -0.02, 0.05)), (0.58, boca + v(0, 0, 0.12)), (0.85, boca + v(0, 0, 0.12)), (0.95, g0))
    p.agarrar("R", h - v(0, 0, 0.10 * ar), (0.35, -0.35, 0.85), (1, -0.25, 0.1), codo=(-1, 0.3, -0.55))
    p.mirar(clave(t, (0.05, (0, -1, 0)), (0.2, (0, -1, -0.45)), (0.88, (0, -1, -0.45)), (1, (0, -1, 0))), 0.9)
    return p


def of_caida(e, t):
    p = Pose(e, "Death01", min(t, 0.9999))
    s = t * 57 / 24
    a = marco((-0.245, -0.30, 1.35), (0.03, -0.25, 1), (0, 1, 0.25))
    b = marco((-0.70, -0.25, 0.03), (0.5, -1, 0.0), (1, 0.5, 0.05))
    k = min(1.0, s / 0.5)
    m = mezclar(a, b, suave(k))
    m.translation.z = a.translation.z + (b.translation.z - a.translation.z) * k * k
    if s > 0.5:
        m.translation.z += abs(math.sin((s - 0.5) * 12)) * 0.05 * math.exp(-(s - 0.5) * 6)
    p.arma(m)
    return p


def of_beber(e, t):
    p = of_firme(e, t)
    k = clave(t, (0.0, 0.0), (0.18, 0.0), (0.34, 1.0), (0.60, 1.0), (0.76, 0.0), (1.0, 0.0))
    p.cabeza(x=-14 * k)
    b = p.m("DEF-head").translation + v(-0.055, -0.17, 0.035)
    p.mano("R", v(-0.26, -0.27, 1.05).lerp(b, k), v(-0.2, -0.9, 0.3).lerp(v(0.4, -0.55, -0.6), k), (1, 0.1, 0), codo=(-0.9, 0.0, -0.8 + 0.7 * k))
    p.cerrar("R", 0.8)
    return p


# ---------------------------------------------------------------- sereno (farol en la derecha, chuzo en la izquierda)
def _farol(p, donde, pasea=0.0):
    p.mano("R", donde, (0.25 + pasea, -0.25, 0.0), (0, 0, -1), codo=(-0.9, 0.7, -0.7))      # palma abajo: el farol cuelga a plomo
    p.cerrar("R", 0.95)


def se_firme(e, t):
    p = Pose(e)
    p.parado(0.012 * onda(t), izq=(0.11, 0.0), der=(-0.10, 0.02), gi=22, gd=20)
    respirar(p, t, 1.0, 2)
    p.torso(x=5)
    p.cabeza(z=clave(t, (0, 0), (0.15, 24), (0.4, 24), (0.6, -28), (0.85, -28), (1, 0)), x=1)
    p.agarrar("L", (0.34, -0.16, 1.16), (0.02, 0.03, 1), (-0.6, 0.6, 0), codo=(0.8, 0.6, -0.8))
    _farol(p, (-0.36, -0.36 + 0.006 * onda(t), 1.20 + 0.006 * onda(t, 2)))
    return p


def se_marcha(e, t):
    p = Pose(e, "Walk_Loop", t)
    p.enderezar(0.55)
    p.torso(x=6)
    k = onda(t, 1, FASE_BRAZO)
    p.agarrar("L", (0.33, -0.17 - 0.07 * k, 1.17 + 0.05 * max(0, k)), (0.02, 0.05 - 0.10 * k, 1), (-0.6, 0.6, 0), codo=(0.8, 0.6, -0.8))
    _farol(p, (-0.35, -0.37 + 0.02 * k, 1.20 + 0.010 * onda(t, 2)))
    p.mirar((0, -1, -0.03), 0.7)
    return p


def se_alumbrar(e, t):
    """Estira el chuzo hasta el farol de la pared."""
    p = Pose(e)
    p.parado(0, izq=(0.10, -0.14), der=(-0.10, 0.08), gi=8, gd=30)
    p.torso(x=-5, z=-10)
    p.agarrar("L", (0.13, -0.38, 1.50 + 0.03 * onda(t)), (0.03 * onda(t, 2), -0.42, 1), (-0.6, 0.6, 0), codo=(0.8, 0.0, -1))
    _farol(p, (-0.36, -0.33, 1.16))
    p.mirar((0, -1, 0.75))
    return p


# ---------------------------------------------------------------- Bautista (la pala es su arma: Y hacia la hoja)
ASA, HOJA = -0.52, 0.82


def dos_manos(p, m, der=ASA + 0.05, izq=0.16):
    d = m.to_3x3()
    p.agarrar("R", en(m, der), d @ v(0, 1, 0), d @ v(0.5, 0, 0.9), codo=(-0.8, 0.7, -0.5))
    p.agarrar("L", en(m, izq), d @ v(0, 1, 0), d @ v(-0.4, 0, 0.9), codo=(0.8, 0.3, -0.8))
    return m


def palear(e, t):
    """Clava la pala en el frente del túnel, hace palanca y tira la tierra al costado. El golpe cae a mitad de vuelta."""
    p = Pose(e)
    va = clave(t, (0.0, 0.30), (0.12, 0.0), (0.34, 0.0), (0.50, 1.0), (0.60, 1.0), (0.74, 0.55), (0.90, 0.40), (1.0, 0.30))
    tira = clave(t, (0.0, 0.55), (0.14, 0.0), (0.66, 0.0), (0.86, 1.0), (1.0, 0.55))
    alza = clave(t, (0.0, 0.7), (0.16, 0.25), (0.50, 0.0), (0.62, 0.0), (0.80, 1.0), (1.0, 0.7))
    p.cadera((0.0, 0.10 - 0.16 * va, -0.175 - 0.035 * va + 0.05 * alza), z=-22 + 16 * tira)
    p.pie("L", (0.15, -0.30 + 0.036, 0.104), 6)
    p.pie("R", (-0.16, 0.30 + 0.036, 0.104 + 0.025), 34, punta=16)
    p.torso(x=34 + 14 * va - 14 * alza, z=-8 + 40 * tira)
    y = -0.27 - 0.22 * va
    a = marco((-0.02, y, 0.80 - 0.10 * va), (0.05, -1, -0.46 + 0.16 * va), (0, 0.3, 1))
    b = marco((0.14, -0.33, 0.95), (0.90, -0.45, 0.25), (0.35, 0.1, 1))
    m = p.arma(mezclar(a, b, tira))
    if alza > 0 and tira < 1:
        m = p.arma(Matrix.Translation(v(0, 0, 0.10 * alza * (1 - tira))) @ m)
    dos_manos(p, m, izq=0.04 - 0.06 * va)
    p.mirar(clave(t, (0, (0.35, -1, -0.35)), (0.2, (0, -1, -0.45)), (0.65, (0, -1, -0.45)), (0.86, (0.6, -1, -0.35)), (1, (0.35, -1, -0.35))), 0.85)
    return p


GOLPE_EN = 0.36                 # segundo del impacto
GOLPE_DUR = 1.0


def palazo(e, t):
    """Saca la pala de la espalda y la descarga de plano en la nuca."""
    p = Pose(e)
    s = t * GOLPE_DUR
    q = clave(s, (0.0, 0.0), (0.20, 0.0), (GOLPE_EN, 1.0), (0.62, 1.0), (1.0, 0.45), f=lambda x: x * x if s < GOLPE_EN else suave(x))
    p.cadera((0, 0.04 - 0.11 * q, -0.045 - 0.05 * q), z=-34 + 44 * q)
    p.pie("L", (0.12, -0.22 + 0.036, 0.104), 6)
    p.pie("R", (-0.14, 0.22 + 0.036, 0.104 + 0.02 * q), 36, punta=14 * q)
    p.torso(x=-6 + 26 * q, z=-24 + 44 * q)
    esp = p.m(ARMA).copy()
    alto = marco((-0.20, 0.06, 1.72), (-0.35, 0.75, 0.62), (-0.2, 0.6, -0.8))
    medio = marco((-0.12, -0.38, 1.66), (-0.28, -0.75, 0.62), (-0.1, 0.6, 0.8))
    abajo = marco((0.06, -0.52, 1.43), (0.10, -1, 0.20), (0.1, 0.2, 1))
    if s < 0.20:
        m = mezclar(esp, alto, suave(s / 0.20))
    elif s < GOLPE_EN:
        k = ((s - 0.20) / (GOLPE_EN - 0.20)) ** 1.5
        m = mezclar(alto, medio, k * 2) if k < 0.5 else mezclar(medio, abajo, k * 2 - 1)
    else:
        rebote = math.exp(-(s - GOLPE_EN) * 14) * math.sin((s - GOLPE_EN) * 40) * 0.05
        fin = marco((-0.06, -0.30, 1.20), (0.55, -0.6, 0.55), (0, 0.6, 0.6))
        m = mezclar(abajo, fin, suave((s - 0.62) / 0.38))
        m.translation.z += rebote
    m = p.arma(m)
    dos_manos(p, m, der=ASA + 0.12, izq=0.02)
    p.mirar((0, -1, -0.10))
    return p


def _pierna_carga(p):
    p.enderezar(0.6)
    p.torso(x=10, y=6)


def cargar(e, t, quieto=False):
    """Con un hombre al hombro: el tronco se vence hacia el peso y el brazo le traba las piernas."""
    if quieto:
        p = Pose(e)
        p.parado(-0.02 + 0.006 * onda(t), izq=(0.14, -0.02), der=(-0.13, 0.03), gi=20, gd=22, baja=0.045)
        p.torso(x=11 + 1.2 * onda(t, 2), y=6)
    else:
        p = Pose(e, "Walk_Loop", t)
        p.cadera((0, 0, -0.035))
        _pierna_carga(p)
        b = p.m("DEF-upper_arm.L").translation
        k = onda(t, 1, FASE_BRAZO + 0.5)
        p.mano("L", b + v(0.10, -0.05 - 0.17 * k, -0.50), (0.1, -1, 0), (-1, 0, 0), codo=(0.5, 1, 0))
        p.cerrar("L", 0.5)
    if quieto:
        p.mano("L", p.m("DEF-hips").translation + v(0.235, -0.02, 0.10), (0.2, 0.3, 1), (-1, -0.2, 0), codo=(1, 0.6, 0))
        p.cerrar("L", 0.3)
    p.mano("R", (-0.115, -0.335, 1.215), (0.1, -0.1, 1), (0.05, 1, 0), codo=(-1, -0.3, -0.5))
    p.cerrar("R", 0.45)
    p.mirar((0.10, -1, -0.10), 0.85)
    p.cabeza(y=10)
    return p


def cargar_quieto(e, t):
    return cargar(e, t, True)


def alzar(e, t):
    """Se agacha, lo toma de la cintura y se lo echa al hombro empujando con las piernas."""
    p = Pose(e)
    b = clave(t, (0.0, 0.0), (0.36, 1.0), (0.48, 1.0), (1.0, 0.0))
    p.cadera((-0.02, 0.12 * b, -0.045 - 0.46 * b), x=0)
    p.pie("L", (0.16, -0.10 + 0.036 * 1, 0.104), 18)
    p.pie("R", (-0.15, 0.12 + 0.036, 0.104 + 0.05 * b), 24, punta=30 * b)
    p.torso(x=11 + 62 * b, y=6 * (1 - b))
    p.mano("L", v(0.235, -0.02, 1.0).lerp(v(0.19, -0.40, 0.33), b), (0.2, -0.6, 0.6), (-0.7, 0.2, 0.7), codo=(1, 0.5, 0.2))
    p.mano("R", v(-0.115, -0.335, 1.215).lerp(v(-0.19, -0.40, 0.33), b), (0.1, -0.6, 0.8), (0.4, 0.6, 0.6), codo=(-1, 0.1, -0.2))
    p.cerrar("L", 0.4).cerrar("R", 0.45)
    p.mirar(v(0.1, -1, -0.1).lerp(v(0, -1, -0.9), b), 0.85)
    return p


# ---------------------------------------------------------------- los dos
def arrodillado(p, t, incl=30):
    p.cadera((0, 0.10, -0.490 + 0.006 * onda(t)), z=4)
    p.pie("L", (0.12, -0.24 + 0.036, 0.104), 8)
    p.pie("R", (-0.12, 0.40, 0.135), 6, punta=62, rodilla=(-0.12, -1, -0.5))
    p.torso(x=incl)


def atar(e, t):
    """Rodilla en tierra: pasa la soga, cruza y pega el tirón."""
    p = Pose(e)
    tiron = clave(t, (0.0, 1.0), (0.10, 0.0), (0.62, 0.0), (0.74, 1.0), (0.84, 0.7), (0.92, 1.0), (1.0, 1.0))
    arrodillado(p, t, 64 - 20 * tiron)
    c = v(0, -0.47, 0.36)
    a = t * 2 * math.pi * 2 / 0.62
    giro = 1 - tiron
    for l, s in (("L", 1), ("R", -1)):
        vuelta = v(s * (0.055 + 0.045 * math.cos(a)), 0.075 * math.sin(a) * s, 0.055 * abs(math.sin(a)))
        abre = v(s * 0.25, 0.10, 0.20)
        p.agarrar(l, c + vuelta * giro + abre * tiron, (0, -0.5, 0.8), (-s, 0.25, -0.35), codo=(s, 0.6, 0.15), cierre=0.95)
    p.mirar((0, -1, -0.75 + 0.15 * tiron), 0.85)
    return p


def revisar(e, t):
    """Le palpa la casaca y los bolsillos, y mira por encima del hombro."""
    p = Pose(e)
    arrodillado(p, t, 60)
    for l, s, f in (("L", 1, 0.0), ("R", -1, 0.5)):
        k = max(0.0, onda(t, 2, f))
        x = s * 0.11 + 0.10 * onda(t, 1, f)
        p.mano(l, (x, -0.40 - 0.05 * onda(t, 2, f + 0.2), 0.38 + 0.08 * k), (-s * 0.5, -0.8, 0.2), (0, 0.1, -1), codo=(s, 0.6, 0.15))
        p.cerrar(l, 0.25 + 0.4 * k)
    g = clave(t, (0, 0), (0.55, 0), (0.66, 1), (0.84, 1), (0.95, 0), (1, 0))
    p.mirar(v(0, -1, -0.8).lerp(v(-0.95, -0.6, 0.05), g), 0.85)
    return p


def arrastrar(e, t, quieto=False):
    """Cuerpo a tierra: codo y rodilla contraria, la panza pegada al piso."""
    p = Pose(e)
    k = 0.0 if quieto else 1.0
    p.cadera((0.012 * onda(t) * k, 0.10, -0.775 + 0.006 * onda(t, 2)), x=88)
    p.girar("DEF-hips", (0, 1, 0), 6 * onda(t) * k)
    p.girar("DEF-hips", (0, 0, 1), 5 * onda(t) * k)
    p.torso(x=-24, z=-7 * onda(t) * k)
    c = p.m("DEF-hips").translation
    for l, s in (("L", 1), ("R", -1)):
        f = 0.0 if s > 0 else 0.5
        # estira rápido con la mano en el aire y tira despacio apoyado
        u = (t + f) % 1.0
        va = clave(u, (0.0, 0.0), (0.35, 1.0), (1.0, 0.0), f=lambda x: x) if k else (0.75 if s > 0 else 0.35)
        aire = math.sin(min(u / 0.35, 1.0) * math.pi) * k
        p.mano(l, (s * 0.20, -0.50 - 0.35 * va, 0.055 + 0.05 * aire), (-s * 0.8, -0.5, 0.1), (0, 0, -1), codo=(s * 1.0, -0.1, -0.35))
        p.cerrar(l, 0.2)
        w = (t + f + 0.5) % 1.0
        en_ = clave(w, (0.0, 0.0), (0.35, 1.0), (1.0, 0.0), f=lambda x: x) if k else (0.6 if s < 0 else 0.05)
        q = p.m(f"DEF-thigh.{l}").translation
        p._dos_huesos(f"DEF-thigh.{l}", f"DEF-shin.{l}", (q.x + s * (0.06 + 0.10 * en_), q.y + 0.82 - 0.35 * en_, 0.075), (s, -0.25, 0.05))
        a = p.m(f"DEF-foot.{l}")
        p.poner(f"DEF-foot.{l}", marco(a.translation, (s * 0.35, 0.85, -0.38), (s * 0.4, -0.3, -0.85)))
        p.b[f"DEF-toe.{l}"] = Matrix.Identity(4)
        p._m.clear()
    p.mirar((0.25 * onda(t, 1, 0.1) if quieto else 0, -1, 0.05), 0.9)
    return p


def arrastrar_quieto(e, t):
    return arrastrar(e, t, True)


def silbar(e, t):
    p = Pose(e)
    k = clave(t, (0.0, 0.0), (0.22, 1.0), (0.80, 1.0), (1.0, 0.0))
    p.parado(0, izq=(0.12, -0.03), der=(-0.10, 0.03), gi=18)
    p.torso(x=-3 * k)
    p.cabeza(x=-7 * k, z=-10)
    suelta(p, "L")
    b = p.m("DEF-head").translation + v(-0.05, -0.215, -0.045)
    p.mano("R", v(-0.265, 0.0, 0.90).lerp(b, k), v(-0.1, -1, 0).lerp(v(0.5, 0.25, 0.8), k), v(1, 0, 0).lerp(v(0.25, 1, 0), k), codo=(-1, 0.2, -0.6))
    p.cerrar("R", 0.6)
    return p


def llamar(e, t):
    """Levanta la mano y llama con los dedos, de costado y con la otra en la cintura."""
    p = Pose(e)
    k = clave(t, (0.0, 0.0), (0.16, 1.0), (0.86, 1.0), (1.0, 0.0))
    g = 0.5 - 0.5 * math.cos(t * 6 * math.pi)
    p.parado(0.03 * k, izq=(0.12, -0.05), der=(-0.09, 0.05), gi=22, gd=10)
    p.torso(x=3 * k, y=-5 * k, z=10 * k)
    p.cabeza(z=-9 * k, y=7 * k, x=-3 * k)
    p.mano("R", v(-0.265, 0.0, 0.90).lerp(v(-0.27, -0.34 + 0.07 * g, 1.40 + 0.03 * g), k), v(-0.1, -1, 0).lerp(v(0.15, -0.55 + 0.5 * g, 0.85), k), v(1, 0, 0).lerp(v(0.15, 0.9, 0.35), k), codo=(-1, 0.3, -0.8))
    p.cerrar("R", 0.12 + 0.62 * g * k)
    p.mano("L", v(0.265, 0.0, 0.90).lerp(v(0.205, 0.015, 1.03), k), v(0.1, -1, 0).lerp(v(-0.65, -0.55, -0.2), k), v(-1, 0, 0).lerp(v(-0.5, 0.75, 0), k), codo=(1, 0.45, 0.0))
    p.cerrar("L", 0.35)
    return p


def alcanzar(e, t):
    """Se estira hasta el farol y pellizca la mecha."""
    p = Pose(e)
    k = clave(t, (0.0, 0.0), (0.30, 1.0), (0.78, 1.0), (1.0, 0.3))
    p.cadera((0, -0.03, 0.028 * k))
    p.pie("L", (0.09, -0.12 + 0.036, 0.104 + 0.035 * k), 8, punta=18 * k)
    p.pie("R", (-0.10, 0.06 + 0.036, 0.104 + 0.045 * k), 20, punta=24 * k)
    p.torso(x=-7 * k, y=6 * k, z=14 * k)
    p.girar("DEF-shoulder.R", (0, 1, 0), 16 * k)
    p.mano("R", v(-0.24, -0.15, 1.0).lerp(v(-0.12, -0.30, 1.86), k), (0.4, 0.4, 0.8), (0.3, -1, 0.1), codo=(-1, -0.1, 0.1))
    p.cerrar("R", 0.35 + 0.25 * onda(t, 4))
    p.mano("L", v(0.26, 0.0, 0.90).lerp(v(0.24, -0.38, 1.20), k), (0, -0.3, 1), (0, -1, 0.1), codo=(1, 0.3, -0.6))
    p.cerrar("L", 0.15)
    p.mirar(v(0, -1, 0).lerp(v(-0.1, -1, 0.75), k), 0.9)
    return p


# ---------------------------------------------------------------- Benito (su arma es el porrón de agua: Z arriba)
def ofrecer(e, t):
    """Tiende el porrón con las dos manos, con una reverencia corta."""
    p = Pose(e)
    k = clave(t, (0.0, 0.0), (0.22, 1.0), (0.84, 1.0), (1.0, 0.0))
    p.parado(0, izq=(0.11, -0.10), der=(-0.10, 0.06), gi=14, gd=24, baja=0.03)
    p.torso(x=12 * k + 3 * onda(t, 2) * k)
    esp = p.m(ARMA).copy()
    m = p.arma(mezclar(esp, marco((0.0, -0.47 - 0.02 * onda(t, 2), 1.13 + 0.02 * onda(t, 2)), (0, 1, 0), (0, 0, 1)), k))
    for l, s in (("L", 1), ("R", -1)):
        c = m.translation
        p.mano(l, v(s * 0.26, 0.0, 0.92).lerp(c + v(s * 0.095, 0.105, -0.075), k), v(0, -1, 0).lerp(v(s, -0.35, 0.35), k), v(-s, 0, 0).lerp(v(-s * 0.45, -0.25, 0.9), k), codo=(s, 0.8, -0.8))
        p.cerrar(l, 0.3)
    p.cabeza(x=4 * k + 5 * onda(t, 2) * k)
    return p


def carro(e, t, quieto=False):
    """Entre las varas: los brazos atrás, el cuerpo echado hacia adelante para vencer el peso."""
    if quieto:
        p = Pose(e)
        p.parado(0.006 * onda(t), izq=(0.11, -0.08), der=(-0.11, 0.08), gi=14, gd=20, baja=0.02)
        p.torso(x=5 + onda(t, 2))
    else:
        p = Pose(e, "Walk_Loop", t)
        p.cadera((0, 0, -0.02))
        p.enderezar(0.6)
        p.torso(x=15)
    for l, s in (("L", 1), ("R", -1)):
        p.agarrar(l, (s * 0.318, 0.10, 0.975), (0, -1, -0.10), (-s, 0, 0.1), codo=(s * 0.5, 1, 0.1))
    p.mirar((0.2 * onda(t) if quieto else 0, -1, 0.0), 0.8)
    return p


def carro_quieto(e, t):
    return carro(e, t, True)



# ---------------------------------------------------------------- a caballo
ESTRIBO = (0.335, -0.115, -0.835)       # tobillo respecto de la cadera, con la silla de animales.py


def piernas_jinete(p, dz=0.0):
    c = p.m("DEF-hips").translation
    for l, s in (("L", 1), ("R", -1)):
        p.pie(l, (s * ESTRIBO[0], c.y + ESTRIBO[1], c.z + ESTRIBO[2] + dz), 16, -8, rodilla=(s * 0.42, -1, 0.15))
    return p


def rienda(p, l="L", x=0.035, z=0.0):
    c = p.m("DEF-hips").translation
    s = 1 if l == "L" else -1
    p.mano(l, (s * x, c.y - 0.335, c.z + 0.215 + z), (0.0, -0.25, 1), (-s, 0.05, 0), codo=(s * 0.8, 0.7, -0.8))
    return p.cerrar(l, 0.95)


def montado(e, t):
    """Al paso: la cadera acompaña al lomo y el tronco queda derecho; mira a un lado y a otro."""
    p = Pose(e)
    p.cadera((0.010 * onda(t), 0, 0), x=2.0 * onda(t, 2), y=1.5 * onda(t))
    p.torso(x=-2.5 - 2.0 * onda(t, 2), y=-1.5 * onda(t))
    respirar(p, t, 0.6, 1)
    p.cabeza(z=clave(t, (0, 0), (0.15, 0), (0.28, 26), (0.42, 26), (0.58, -24), (0.76, -24), (0.92, 0), (1, 0)), x=5)
    piernas_jinete(p)
    rienda(p)
    c = p.m("DEF-hips").translation
    p.mano("R", (-0.185, c.y - 0.225, c.z + 0.115), (0.25, -0.9, -0.1), (0.25, -0.1, -1), codo=(-0.8, 0.9, -0.2))
    p.cerrar("R", 0.30)
    return p


def montado_galope(e, t):
    """Parado en los estribos, vencido hacia el cuello."""
    p = Pose(e)
    k = onda(t)
    p.cadera((0, 0.03, 0.055 + 0.012 * k), x=13 + 3 * k)
    p.torso(x=11 - 4 * k)
    p.mirar((0, -1, -0.05), 0.9)
    piernas_jinete(p, -0.045)
    rienda(p, "L", 0.045, 0.02 + 0.03 * k)
    rienda(p, "R", 0.045, 0.02 + 0.03 * k)
    return p


def _punteria_montada(p, **k):
    puntear(p, **k)
    p.cadera((0, -0.02, 0.05))
    return piernas_jinete(p)


def montado_apuntar(e, t):
    return _punteria_montada(Pose(e), baja=0.0, tiembla=0.010 * onda(t, 1) + 0.004 * onda(t, 3))


def montado_disparo(e, t):
    s = t * 0.75
    k = 0.0 if s < 0.02 else math.exp(-(s - 0.02) * 9.0)
    q = clave(s, (0, 0), (0.03, 1), (0.10, 0.9), (0.45, 0))
    return _punteria_montada(Pose(e), retro=0.060 * q, sube=9.5 * k * (1 if s >= 0.02 else 0))


# ---------------------------------------------------------------- escaleras de mano, tirar y levantar
PELDANO, PLOMO, CAIDA_ESC = 0.34, 0.38, 0.059      # separación, distancia del eje del cuerpo a la escalera, inclinación (metros del juego)


def trepar(e, t, escala=1.0, carga=False):
    """Un ciclo sube dos peldaños: mano y pie contrario a la vez. En el juego la altura manda sobre el tiempo,
    así cada mano y cada pie quedan clavados en su peldaño."""
    r = PELDANO / escala
    plano = lambda h: -(PLOMO / escala + CAIDA_ESC * h)

    def paso(fase, alto):
        """Altura de un apoyo (respecto del cuerpo) y cuánto se despega de la escalera."""
        f = (t + fase) % 1.0
        if f < 0.5:
            return alto - r * f / 0.5, 0.0
        k = (f - 0.5) / 0.5
        return alto - r + r * suave(k), math.sin(math.pi * k)

    p = Pose(e)
    vai = onda(t, 1, 0.0)
    p.cadera((0.022 * vai, 0.02, -0.05 + 0.012 * onda(t, 2)), x=0)
    p.torso(x=9, y=2.5 * vai, z=-4 * vai)
    for l, s, f in (("R", -1, 0.0), ("L", 1, 0.5)):
        h, aire = paso(f, r)
        p.pie(l, (s * 0.105, plano(h) + 0.135 + 0.07 * aire, h + 0.104 + 0.03 * aire), 10, punta=8 + 14 * aire, rodilla=(s * 0.42, -1, 0.1))
    for l, s, f in (("L", 1, 0.0), ("R", -1, 0.5)):
        if carga and l == "R":
            p.mano("R", (-0.115, -0.30, 1.215), (0.1, -0.1, 1), (0.05, 1, 0), codo=(-1, -0.3, -0.5))
            p.cerrar("R", 0.45)
            continue
        h, aire = paso(f, 5 * r if escala > 0.95 else 4 * r)
        p.agarrar(l, (s * 0.15, plano(h) + 0.05 * aire, h), (-s, 0, 0), (0, -0.75, -0.65), codo=(s * 0.8, 0.35, -1), cierre=1.0 - 0.7 * aire)
    p.mirar((0.10 * vai, -1, 0.42), 0.8)
    return p


def trepar_carga(e, t):
    return trepar(e, t, 1.0, True)


def trepar_benito(e, t):
    return trepar(e, t, 0.86)


def tirar(e, t):
    """Toma impulso y suelta de abajo hacia arriba, como quien arroja una taba."""
    p = Pose(e)
    k = clave(t, (0.0, 0.0), (0.34, -1.0), (0.56, 1.0), (0.74, 0.85), (1.0, 0.0))
    a = abs(k)
    p.cadera((0.0, -0.05 * k, -0.04 - 0.05 * a), z=0)
    p.pie("L", (0.11, -0.20 * min(1, t * 5) * (1 - suave((t - 0.8) / 0.2)) + 0.036, 0.104), 10)
    p.pie("R", (-0.11, 0.12 + 0.036, 0.104 + 0.03 * max(0, k)), 26, punta=26 * max(0, k))
    p.torso(x=10 * a, z=-22 * k)
    atras, frente = v(-0.30, 0.34, 0.86), v(-0.10, -0.52, 1.42)
    m = v(-0.25, -0.02, 0.88)
    m = m.lerp(atras, -k) if k < 0 else m.lerp(frente, k)
    p.mano("R", m, (0.3, -0.7, 0.6), (0.2, -0.6, 0.8) if k > 0 else (0.6, -0.8, 0), codo=(-0.7, 0.7, -0.8))
    p.cerrar("R", 0.65 if t < 0.52 else 0.12)
    p.mano("L", v(0.25, 0.0, 0.90).lerp(v(0.30, -0.26, 1.10), a), (0, -0.4, 1), (-1, 0, 0), codo=(1, 0.5, -0.5))
    p.cerrar("L", 0.3)
    p.mirar((0, -1, 0.05), 0.9)
    return p


def agarrar_piso(e, t):
    """Se agacha con una pierna adelante, levanta algo del piso y se lo guarda."""
    p = Pose(e)
    b = clave(t, (0.0, 0.0), (0.36, 1.0), (0.50, 1.0), (0.86, 0.0))
    g = clave(t, (0.50, 0.0), (0.80, 1.0), (1.0, 1.0))
    p.cadera((0, 0.10 * b, -0.02 - 0.40 * b))
    p.pie("L", (0.11, -0.16 + 0.036, 0.104), 10)
    p.pie("R", (-0.12, 0.20 + 0.036, 0.104 + 0.055 * b), 18, punta=38 * b)
    p.torso(x=52 * b)
    m = v(-0.25, -0.02, 0.88).lerp(v(-0.04, -0.46, 0.13), b)
    m = m.lerp(v(-0.17, -0.17, 1.02), g * (1 - b))
    p.mano("R", m, (0.35, -0.8, 0.1), (0.1, -0.2, -1) if b > 0.4 else (0.9, 0.2, 0), codo=(-1, 0.5, 0.1))
    p.cerrar("R", clave(t, (0.0, 0.25), (0.34, 0.10), (0.44, 0.75), (1.0, 0.75)))
    p.mano("L", v(0.25, 0.0, 0.90).lerp(v(0.17, -0.22, 0.60), b), (0, -0.8, 0.3), (-0.3, 0, -1), codo=(1, 0.4, 0.2))
    p.cerrar("L", 0.3)
    p.mirar(v(0, -1, 0).lerp(v(0, -1, -1.0), b), 0.85)
    return p


# ---------------------------------------------------------------- manos que tocan el mundo
ALTO_SOGA = 2.13         # de los pies a la soga, colgado (comando.gd lo repite)
AVANCE_SOGA = 0.80       # lo que se adelanta en un ciclo


def soga(e, t, escala=1.0):
    """Colgado de la soga, mano sobre mano. El juego manda la fase con lo avanzado: la mano que agarra no resbala."""
    alto, av = ALTO_SOGA, AVANCE_SOGA / escala
    p = Pose(e)
    vai = onda(t)
    p.cadera((0.035 * vai, 0.03, 0.03 + 0.02 * onda(t, 2)), x=4, y=5 * vai, z=9 * vai)
    p.torso(x=-4, y=-4 * vai, z=-10 * vai)
    for l, s, f in (("L", 1, 0.0), ("R", -1, 0.5)):
        q = (t + f) % 1.0
        if q < 0.6:
            y, sube = -0.24 * av / 0.8 + av * q, 0.0
        else:
            k = (q - 0.6) / 0.4
            y = 0.24 * av / 0.8 - 0.48 * av / 0.8 * suave(k)
            sube = math.sin(math.pi * k)
        p.agarrar(l, (s * 0.035, y - 0.02, alto - 0.10 * sube), (0, 1, 0), (-s * 0.35, 0, -1), codo=(s * 1.0, -0.25, -0.35), cierre=1.0 - 0.6 * sube)
    c = p.m("DEF-hips").translation
    for l, s, f in (("L", 1, 0.55), ("R", -1, 0.05)):
        w = onda(t, 1, f)
        p.pie(l, (s * 0.10 + 0.05 * vai, c.y + 0.16 + 0.17 * w, c.z - 0.76 + 0.05 * max(w, 0)), 8, 34 + 10 * w, rodilla=(s * 0.35, -1, 0.1))
    p.mirar((0.12 * vai, -1, 0.12), 0.85)
    return p


def soga_benito(e, t):
    return soga(e, t, 0.86)


def abrir(e, t):
    """Estira la mano, apoya la palma en la hoja y empuja con el hombro."""
    p = Pose(e, "Walk_Loop", t)
    k = clave(t, (0.0, 0.0), (0.30, 1.0), (0.66, 1.0), (1.0, 0.0))
    emp = clave(t, (0.25, 0.0), (0.62, 1.0), (1.0, 0.4))
    p.enderezar(0.5)
    p.torso(x=7 * k, z=16 * k)
    q = p.m("DEF-hand.R").translation.copy()
    p.mano("R", q.lerp(v(-0.13, -0.40 - 0.14 * emp, 1.24), k), v(-0.1, -1, 0.1).lerp(v(0.55, 0, 1), k), v(1, 0, 0).lerp(v(0.1, -1, 0), k), codo=(-1, 0.3, -0.7))
    p.cerrar("R", 0.30 - 0.22 * k)
    p.mirar((0, -1, -0.03), 0.8)
    return p


def apoyado(e, t):
    """La espalda contra la pared, una suela en el muro y los brazos cruzados; de reojo, la calle."""
    p = Pose(e)
    p.cadera((0.0, 0.10, -0.05 + 0.003 * onda(t, 2)), x=-7)
    p.torso(x=5 + 1.0 * onda(t, 2), y=2)
    p.pie("L", (0.10, -0.16, 0.104), 14)
    p.pie("R", (-0.10, 0.12, 0.42), 6, 26, rodilla=(-0.22, -1, 0.35))
    p.mano("L", p.pecho((0.015, -0.165, 1.175)), (0.0, -0.2, 1), (0.15, 1, 0), codo=(1, -0.15, -0.75))
    p.mano("R", p.pecho((-0.015, -0.205, 1.135)), (0.0, -0.2, 1), (-0.15, 1, 0), codo=(-1, -0.15, -0.75))
    p.cerrar("L", 0.6)
    p.cerrar("R", 0.6)
    p.cabeza(z=clave(t, (0, 0), (0.14, 0), (0.26, 42), (0.44, 42), (0.58, -40), (0.80, -40), (0.94, 0), (1, 0)), x=4)
    return p


# ---------------------------------------------------------------- en el bote
BANCO = 0.36             # alto del asiento


def _sentado(p, x=0.0, adelante=0.0):
    c = p.m("DEF-hips").translation
    p.cadera((0, adelante, BANCO + 0.10 - c.z), x=x)
    for l, s in (("L", 1), ("R", -1)):
        p.pie(l, (s * 0.15, -0.58, 0.115), 8, -14, rodilla=(s * 0.35, -0.5, 1))
    return p


def remar(e, t, quieto=False):
    """Sentado de espaldas a la proa: estira los brazos, clava las palas y tira con la espalda."""
    p = Pose(e)
    k = 0.35 if quieto else clave(t, (0.0, 0.0), (0.45, 1.0), (0.55, 1.0), (1.0, 0.0))
    sale = 0.75 if quieto else (0.0 if t < 0.5 else math.sin((t - 0.5) * 2 * math.pi))
    _sentado(p, x=18 - 32 * k)
    p.torso(x=16 - 20 * k + (1.0 * onda(t, 1) if quieto else 0))
    for l, s in (("L", 1), ("R", -1)):
        p.agarrar(l, (s * 0.21, -0.68 + 0.42 * k, 0.97 - 0.20 * sale), (-s, 0, 0), (0, 0.15, -1), codo=(s * 0.7, 0.8, -0.6))
    p.mirar((0.35 * onda(t) if quieto else 0.0, -1, 0.05), 0.85)
    return p


def remar_quieto(e, t):
    return remar(e, t, True)


def popa(e, t):
    """Sentado a popa, una mano en la caña del timón."""
    p = Pose(e)
    _sentado(p, x=3)
    p.torso(x=5 + 1.2 * onda(t, 2), y=1.5 * onda(t))
    p.agarrar("R", (-0.30, 0.02, 0.62 / 0.86), (0, -1, 0), (0, 0, -1), codo=(-1, 0.7, 0.0))
    p.mano("L", (0.17, -0.34, 0.60), (-0.2, -1, 0.1), (0, 0, -1), codo=(1, 0.4, -0.2))
    p.cerrar("L", 0.25)
    p.cabeza(z=clave(t, (0, 0), (0.15, 0), (0.3, 30), (0.45, 30), (0.6, -30), (0.8, -30), (1, 0)))
    return p


# ---------------------------------------------------------------- la Defensa
def rendirse(e, t):
    """El arma en el piso y las dos manos en alto, mirando a los techos."""
    p = Pose(e)
    b = onda(t, 2)
    p.parado(0.012 * onda(t), izq=(0.12, -0.02), der=(-0.12, 0.05), gi=16, gd=20, baja=0.03)
    p.torso(x=-3 + 0.8 * b)
    for l, s in (("L", 1), ("R", -1)):
        p.girar(f"DEF-shoulder.{l}", (0, 1, 0), -s * 12)
        p.mano(l, (s * (0.33 + 0.008 * b), -0.13, 1.70 + 0.012 * onda(t, 2, 0.12 * s)), (-s * 0.45, 0.05, 0.9), (0, -1, 0.12), codo=(s, 0.05, -0.55))
        p.cerrar(l, 0.10)
    p.cabeza(x=-13, z=clave(t, (0, 0), (0.2, 20), (0.42, 20), (0.62, -24), (0.85, -24), (1, 0)))
    if ARMA in e.rel:
        p.arma(marco((-0.50, -0.42, 0.035), (0.55, -0.8, 0.0), (0.8, 0.55, 0.10)))
    return p


def culatazo(e, t):
    """Rompe la barricada a culatazos: el fusil atravesado, sube y descarga."""
    p = Pose(e)
    q = clave(t, (0.0, 0.0), (0.40, 1.0), (0.54, 0.0), (1.0, 0.0), f=lambda x: x * x * (3 - 2 * x))
    g = math.exp(-max(0.0, t - 0.54) * 16) * math.sin(max(0.0, t - 0.54) * 60) * 0.03 if t > 0.54 else 0.0
    p.cadera((0, -0.05 + 0.07 * q, -0.07 - 0.03 * (1 - q)), z=-20 - 10 * q)
    p.pie("L", (0.13, -0.26 + 0.036, 0.104), 6)
    p.pie("R", (-0.13, 0.20 + 0.036, 0.104 + 0.02 * (1 - q)), 36, punta=12 * (1 - q))
    p.torso(x=20 - 27 * q, z=14 - 24 * q)
    abajo = marco((-0.02, -0.52, 1.02 + g), (0.10, 0.80, 0.62), (0, 0.62, -0.80))
    arriba = marco((-0.12, -0.20, 1.50), (0.12, 0.70, 0.55), (0, 0.55, -0.70))
    m = p.arma(mezclar(abajo, arriba, q))
    d = m.to_3x3()
    p.agarrar("R", en(m, 0.02), d @ v(0, 1, 0.3), d @ v(0.8, 0, 0.6), codo=(-1, 0.4, -0.4))
    p.agarrar("L", en(m, 0.44), d @ v(0, 1, 0), d @ v(-0.6, 0, 0.8), codo=(1, 0.3, -0.6), cierre=0.9)
    p.mirar((0, -1, -0.30), 0.9)
    return p


def cubrirse(e, t):
    """Agachado bajo la lluvia de piedras: un brazo sobre la cabeza y el fusil contra el cuerpo."""
    p = Pose(e)
    s = onda(t, 3)
    p.cadera((0, 0.07, -0.33 + 0.012 * s), x=10)
    p.pie("L", (0.15, -0.20 + 0.036, 0.104), 14)
    p.pie("R", (-0.13, 0.16 + 0.036, 0.135), 24, punta=22)
    p.torso(x=30 + 2 * s, z=6)
    p.cabeza(x=20, z=9 * onda(t))
    c = p.m("DEF-head").translation
    p.mano("L", c + v(0.02, -0.03, 0.245 + 0.01 * s), (-1, 0.1, 0.1), (0, 0.15, -1), codo=(0.8, -0.7, 0.4))
    p.cerrar("L", 0.25)
    if ARMA in e.rel:
        m = p.arma(marco(c + v(-0.16, -0.12, -0.52), (0.20, -0.30, 1), (0.9, -0.3, -0.25)))
        p.agarrar("R", en(m, 0.10), (0.1, -0.3, 1), (0.8, -0.6, 0), codo=(-1, 0.4, -0.4))
    else:
        p.mano("R", c + v(-0.06, -0.02, 0.235), (1, 0.1, 0.1), (0, 0.15, -1), codo=(-0.8, -0.7, 0.4))
    return p


ARROJAR_EN = 0.52


def arrojar(e, t):
    """Levanta el cascote con las dos manos sobre la cabeza y lo descarga a la calle."""
    p = Pose(e)
    k = clave(t, (0.0, 0.0), (0.36, 1.0), (ARROJAR_EN, 2.0), (0.66, 2.0), (1.0, 0.0))
    a, b = min(k, 1.0), max(0.0, k - 1.0)
    p.cadera((0, 0.03 * a - 0.12 * b, -0.10 * (1 - a) - 0.05 * b))
    p.pie("L", (0.13, -0.17 + 0.036, 0.104), 8)
    p.pie("R", (-0.13, 0.15 + 0.036, 0.104 + 0.03 * b), 24, punta=20 * b)
    p.torso(x=16 * (1 - a) - 15 * a * (1 - b) + 30 * b)
    c = v(0, -0.36, 0.98).lerp(v(0, 0.04, 1.96), a).lerp(v(0, -0.62, 1.42), b)
    for l, s in (("L", 1), ("R", -1)):
        p.mano(l, c + v(s * 0.145, 0.02, 0), v(-s * 0.3, -0.7, 0.4).lerp(v(-s * 0.3, 0.2, 0.9), a), (-s, 0, 0.12), codo=(s, 0.2, -0.3))
        p.cerrar(l, 0.42 if t < ARROJAR_EN else 0.10)
    p.mirar((0, -1, -0.38 * b - 0.12), 0.8)
    return p


def festejar(e, t):
    """¡Se rindieron! El puño arriba, a los saltitos."""
    p = Pose(e)
    g = abs(math.sin(t * 2 * math.pi))
    p.cadera((0, 0, -0.05 + 0.05 * g))
    p.pie("L", (0.12, -0.03 + 0.036, 0.104 + 0.02 * g), 14, punta=14 * g)
    p.pie("R", (-0.12, 0.05 + 0.036, 0.104 + 0.02 * g), 18, punta=14 * g)
    p.torso(x=-6 * g, z=8 * onda(t))
    p.girar("DEF-shoulder.R", (0, 1, 0), 18)
    p.mano("R", (-0.25, -0.10, 1.70 + 0.20 * g), (0.3, 0.6, 0.4), (0.2, -1, 0.0), codo=(-1, -0.1, -0.1))
    p.cerrar("R", 1.0)
    p.mano("L", (0.28, -0.24, 1.22 + 0.10 * g), (-0.3, 0.5, 0.8), (-0.6, 0.8, 0), codo=(1, 0.3, -0.6))
    p.cerrar("L", 0.8)
    p.cabeza(x=-10)
    return p


def volcar(e, t):
    """Empuja la palanca del caldero con las dos manos y todo el cuerpo."""
    p = Pose(e)
    k = clave(t, (0.0, 0.0), (0.22, 0.12), (0.50, 1.0), (0.76, 1.0), (1.0, 0.0))
    p.cadera((0, 0.06 - 0.20 * k, -0.06 - 0.08 * k))
    p.pie("L", (0.12, -0.26 + 0.036, 0.104), 8)
    p.pie("R", (-0.12, 0.26 + 0.036, 0.104 + 0.03 * k), 28, punta=26 * k)
    p.torso(x=8 + 20 * k)
    for l, s in (("L", 1), ("R", -1)):
        p.mano(l, v(s * 0.15, -0.36, 1.06).lerp(v(s * 0.15, -0.60, 1.24), k), (-s, -0.1, 0.3), (0, -1, 0.1), codo=(s, 0.4, -0.7))
        p.cerrar(l, 0.75)
    p.mirar((0, -1, -0.35), 0.8)
    return p


SOLDADO = {
    "Rendirse_Loop": (rendirse, 4.0), "Culatazo_Loop": (culatazo, 1.1), "Cubrirse_Loop": (cubrirse, 2.0),
    "Firme_Loop": (firme, 6.0), "Charla_Loop": (charla, 3.4), "Beber_Loop": (beber, 4.0), "Marcha_Loop": (marcha, "Walk_Loop"),
    "Trote_Loop": (trote, "Jog_Fwd_Loop"), "Listo_Loop": (listo, 4.6), "Apuntar_Loop": (apuntar, 2.0), "Disparo": (disparo, 0.75),
    "Recargar": (recargar, 5.0), "Caida": (caida, "Death01"), "Atado_Loop": (atado, 4.6), "Colgado_Loop": (colgado, 1.4),
}
OFICIAL = {
    "Rendirse_Loop": (rendirse, 4.0), "Cubrirse_Loop": (cubrirse, 2.0),
    "Firme_Loop": (of_firme, 6.0), "Charla_Loop": (of_charla, 3.0), "Beber_Loop": (of_beber, 4.0), "Marcha_Loop": (of_marcha, "Walk_Formal_Loop"),
    "Trote_Loop": (of_trote, "Jog_Fwd_Loop"), "Listo_Loop": (of_listo, 4.6), "Apuntar_Loop": (of_apuntar, 2.0), "Disparo": (of_disparo, 0.75),
    "Recargar": (of_recargar, 5.0), "Caida": (of_caida, "Death01"), "Atado_Loop": (atado, 4.6), "Colgado_Loop": (colgado, 1.4),
}
COMUNES = {
    "Atar_Loop": (atar, 1.3), "Revisar_Loop": (revisar, 2.0), "Arrastrar_Loop": (arrastrar, 1.1), "Arrastrar_Quieto_Loop": (arrastrar_quieto, 3.0),
    "Silbar": (silbar, 1.1), "Alcanzar": (alcanzar, 1.4), "Tirar": (tirar, 0.75), "Agarrar": (agarrar_piso, 1.15),
    "Abrir": (abrir, 0.9), "Apoyado_Loop": (apoyado, 7.0), "Remar_Loop": (remar, 1.9), "Remar_Quieto_Loop": (remar_quieto, 4.0), "Popa_Loop": (popa, 5.0),
}
POCERO = {**COMUNES, "Palear_Loop": (palear, 0.9), "Palazo": (palazo, GOLPE_DUR), "Cargar_Loop": (cargar, "Walk_Loop"),
          "Cargar_Quieto_Loop": (cargar_quieto, 3.0), "Alzar": (alzar, 1.1),
          "Soga_Loop": (soga, 1.0), "Trepar_Loop": (trepar, 1.0), "Trepar_Carga_Loop": (trepar_carga, 1.0)}
AGUATERO = {**COMUNES, "Volcar": (volcar, 1.6), "Ofrecer": (ofrecer, 2.6), "Carro_Loop": (carro, "Walk_Loop"), "Carro_Quieto_Loop": (carro_quieto, 3.0),
            "Soga_Loop": (soga_benito, 1.0), "Trepar_Loop": (trepar_benito, 1.0)}
VECINO = {"Arrojar": (arrojar, 1.15), "Volcar": (volcar, 1.6), "Festejar_Loop": (festejar, 1.1), "Apoyado_Loop": (apoyado, 7.0), "Silbar": (silbar, 1.1)}
PULPERA = {**COMUNES, "Volcar": (volcar, 1.6), "Ofrecer": (ofrecer, 2.6), "Llamar": (llamar, 1.9), "Trepar_Loop": (trepar_benito, 1.0)}
SERENO = {"Firme_Loop": (se_firme, 5.0), "Marcha_Loop": (se_marcha, "Walk_Loop"), "Alumbrar_Loop": (se_alumbrar, 1.6)}
DRAGON = {**SOLDADO, "Montado_Loop": (montado, 4.0), "Montado_Galope_Loop": (montado_galope, 0.6), "Montado_Apuntar_Loop": (montado_apuntar, 2.0), "Montado_Disparo": (montado_disparo, 0.75)}
DE = {"dragon": DRAGON, "soldado": {**SOLDADO, "Remar_Loop": (remar, 1.9), "Remar_Quieto_Loop": (remar_quieto, 4.0)}, "soldado_b": SOLDADO, "oficial": OFICIAL, "pocero": POCERO, "aguatero": AGUATERO, "pulpera": PULPERA, "vecino": VECINO, "vecina": VECINO, "sereno": SERENO}


def grabar(arm, nombre, poses):
    """Vuelca las poses a una acción nueva, un cuadro por pose."""
    ac = bpy.data.actions.new(nombre)
    ac.use_fake_user = True
    ra = ac.slots.new(id_type="OBJECT", name=arm.name)
    tira = ac.layers.new("base").strips.new(type="KEYFRAME")
    canal = tira.channelbag(ra, ensure=True)
    n = len(poses)
    for h in poses[0]:
        qs, ls = np.empty((n, 4)), np.empty((n, 3))
        antes = None
        for i, p in enumerate(poses):
            q = p[h].to_quaternion()
            if antes is not None and antes.dot(q) < 0:
                q.negate()
            antes = q
            qs[i], ls[i] = q, p[h].translation
        for camino, datos in (("rotation_quaternion", qs), ("location", ls)):
            for c in range(datos.shape[1]):
                fc = canal.fcurves.new(f'pose.bones["{h}"].{camino}', index=c)
                quieto = np.ptp(datos[:, c]) < 1e-6
                xs = [0, n - 1] if quieto else range(n)
                fc.keyframe_points.add(len(xs))
                fc.keyframe_points.foreach_set("co", [z for x in xs for z in (x, datos[x, c])])
                fc.keyframe_points.foreach_set("interpolation", [1] * len(xs))
                fc.update()
    return ac


def crear(arm, tipo):
    """Agrega las animaciones propias del personaje. Devuelve sus nombres."""
    global FASE_BRAZO
    e = Esqueleto(arm)
    # el brazo derecho va con la pierna izquierda: la fase se lee de los pies de la librería
    c = e.leer("Walk_Loop")
    ad = []
    for i in range(len(c) - 1):
        p = Pose(e, "Walk_Loop", i / (len(c) - 1))
        ad.append(p.m("DEF-foot.R").translation.y - p.m("DEF-foot.L").translation.y)
    FASE_BRAZO = 0.25 - int(np.argmax(ad)) / len(ad)          # izquierda adelante (-Y): mano derecha adelante
    nombres = []
    for n, (f, dur) in DE[tipo].items():
        cuadros = len(e.leer(dur)) - 1 if isinstance(dur, str) else max(2, round(dur * FPS))
        grabar(arm, n, [dict(f(e, i / cuadros).b) for i in range(cuadros + 1)])
        nombres.append(n)
    return nombres
