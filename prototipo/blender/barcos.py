"""La flota de 1806 y la costa: fragata, bergantín, bote, carreta de ruedas altas y bueyes.

Uso:
    blender -b --python blender/barcos.py -- assets/barcos [nombres separados por coma]

Todo lleva UV en metros (los tablones siguen la forma del casco) y color de vértice
(rincones oscuros, línea de flotación sucia). Proa y tiro en +X, línea de agua en z = 0.
Los materiales los pone Estilo.aplicar_barco() por nombre.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import comun  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402

V = Vector


class Malla:
    """Junta caras por material, con UV en metros, sombra por vértice y una matriz corriente."""

    def __init__(self):
        self.p = {}
        self.M = Matrix.Identity(4)
        self.rng = random.Random(7)

    def _p(self, mat, suave):
        return self.p.setdefault((mat, suave), ([], [], [], []))

    def cara(self, mat, ps, uvs, sombra=1.0, suave=False):
        vs, fs, us, cs = self._p(mat, suave)
        i = len(vs)
        vs += [self.M @ V(q) for q in ps]
        fs.append(tuple(range(i, i + len(ps))))
        us += uvs
        cs += list(sombra) if isinstance(sombra, (list, tuple)) else [sombra] * len(ps)

    def malla(self, mat, filas, uvs, sombras, cerrado=False, suave=True):
        """Superficie de filas x columnas con vértices compartidos."""
        vs, fs, us, cs = self._p(mat, suave)
        i, n = len(vs), len(filas[0])
        for f, u, s in zip(filas, uvs, sombras):
            vs += [self.M @ V(q) for q in f]
            us += u
            cs += s
        for a in range(len(filas) - 1):
            for b in range(n - 1):
                fs.append((i + a * n + b, i + (a + 1) * n + b, i + (a + 1) * n + b + 1, i + a * n + b + 1))

    def viga(self, mat, a, b, ancho, alto, arriba=(0, 0, 1), punta=1.0, sombra=1.0):
        a, b = V(a), V(b)
        e = (b - a).normalized()
        s = e.cross(V(arriba)).normalized()
        u = s.cross(e)
        L = (b - a).length
        c0 = [a + s * x * ancho / 2 + u * z * alto / 2 for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        c1 = [b + (s * x * ancho / 2 + u * z * alto / 2) * punta for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        d = self.rng.random()
        for i in range(4):
            j = (i + 1) % 4
            w = ancho if i % 2 == 0 else alto
            self.cara(mat, [c0[i], c0[j], c1[j], c1[i]], [(d, d + i * .2), (d, d + i * .2 + w), (d + L, d + i * .2 + w), (d + L, d + i * .2)],
                      sombra * (0.6 if i == 0 else 1.0))
        for c in (c0[::-1], c1):
            self.cara(mat, c, [(d, d), (d + ancho, d), (d + ancho, d + alto), (d, d + alto)], sombra * 0.9)

    def caja(self, mat, c, m, sombra=1.0):
        self.viga(mat, (c[0] - m[0] / 2, c[1], c[2]), (c[0] + m[0] / 2, c[1], c[2]), m[1], m[2], sombra=sombra)

    def palo(self, mat, a, b, r0, r1, n=8, tapas=True, sombra=1.0, cortes=1, radio=None):
        """Cilindro ahusado; `radio(t)` da un perfil a lo largo."""
        a, b = V(a), V(b)
        e = (b - a).normalized()
        s = e.orthogonal().normalized()
        t = e.cross(s)
        L = (b - a).length
        filas, uvs, som = [], [], []
        for k in range(cortes + 1):
            f = k / cortes
            r = radio(f) if radio else r0 + (r1 - r0) * f
            c = a + e * L * f
            filas.append([c + (s * math.cos(q) + t * math.sin(q)) * r for q in (2 * math.pi * i / n for i in range(n + 1))])
            uvs.append([(L * f, 2 * math.pi * max(r0, r1) * i / n) for i in range(n + 1)])
            som.append([sombra] * (n + 1))
        self.malla(mat, filas, uvs, som, suave=n > 4)
        if tapas:
            for f, r in ((filas[0][::-1], r0), (filas[-1], r1)):
                if (f[0] - f[1]).length > 1e-4:
                    self.cara(mat, f[:-1], [(q.x * .5, q.y * .5) for q in f[:-1]], sombra)

    def cabo(self, a, b, r=0.028, n=3, comba=0.0):
        a, b = V(a), V(b)
        if comba == 0.0:
            self.palo("b_cabo", a, b, r, r, n, tapas=False)
            return
        p = a
        for i in range(1, 9):
            f = i / 8
            q = a.lerp(b, f) - V((0, 0, comba * 4 * f * (1 - f)))
            self.palo("b_cabo", p, q, r, r, n, tapas=False)
            p = q

    def aro(self, mat, c, eje, r0, r1, ancho, n=20, sombra=1.0):
        """Corona de radio interior r0 y exterior r1."""
        c, e = V(c), V(eje).normalized()
        s = e.orthogonal().normalized()
        t = e.cross(s)
        q = lambda r, a, x: c + e * x + (s * math.cos(a) + t * math.sin(a)) * r
        w = ancho / 2
        for i in range(n):
            a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            l0, l1 = r1 * a, r1 * b
            for ps, h in (((q(r1, a, -w), q(r1, b, -w), q(r1, b, w), q(r1, a, w)), ancho), ((q(r0, a, w), q(r0, b, w), q(r0, b, -w), q(r0, a, -w)), ancho),
                          ((q(r1, a, w), q(r1, b, w), q(r0, b, w), q(r0, a, w)), r1 - r0), ((q(r0, a, -w), q(r0, b, -w), q(r1, b, -w), q(r1, a, -w)), r1 - r0)):
                self.cara(mat, ps, [(l0, 0), (l1, 0), (l1, h), (l0, h)], sombra)

    def objetos(self, prefijo):
        salida = []
        for (mat, suave), (vs, fs, us, cs) in self.p.items():
            me = bpy.data.meshes.new(f"{prefijo}_{mat}")
            me.from_pydata([tuple(q) for q in vs], [], fs)
            uv = me.uv_layers.new(name="UVMap")
            col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
            for l in me.loops:
                u = us[l.vertex_index]
                uv.data[l.index].uv = u
                c = cs[l.vertex_index]
                col.data[l.index].color = (*c, 1.0) if isinstance(c, tuple) else (c, c, c, 1.0)
            for p in me.polygons:
                p.use_smooth = suave
            m = bpy.data.materials.get(mat) or bpy.data.materials.new(mat)
            m.use_nodes = True
            me.materials.append(m)
            o = bpy.data.objects.new(me.name, me)
            bpy.context.scene.collection.objects.link(o)
            salida.append(o)
        return salida


def mancha(p, esc=0.5, k=0.22):
    return 1.0 + k * noise.noise(V(p) * esc)


# ---------------------------------------------------------------- cascos
class Casco:
    """Casco de tablas: media manga por estación (t de -1 popa a +1 proa) y por altura."""

    def __init__(self, largo, manga, borda, arrufo, popa=0.62, lanz=1.6, tumba=0.09):
        self.L, self.B, self.zb, self.arr, self.popa, self.lanz, self.tumba = largo, manga, borda, arrufo, popa, lanz, tumba

    def w(self, t, z):
        """media manga a la altura z (sin arrufo)"""
        f = max(0.0, min(1.0, z / self.zb))
        if t > 0:
            e = 2.0 + 1.6 * f                                   # la proa se abre hacia arriba
            k = max(0.0, 1 - t ** e) ** (0.75 - 0.18 * f)
        else:
            k = 1 - (1 - (self.popa * (0.72 + 0.28 * f))) * abs(t) ** 3.2
        return self.B / 2 * k * (1 - self.tumba * f * f) + 0.02

    def x(self, t, z):
        f = max(0.0, min(1.0, z / self.zb))
        return self.L / 2 * t + (self.lanz * f * max(0, t) ** 6) - 0.9 * f * max(0, -t) ** 8

    def z(self, t, z):
        return z + self.arr * (t * t) * (max(0.0, z) / self.zb) * (1.25 if t < 0 else 1.0)

    def p(self, t, z, lado=1, sep=0.0):
        return V((self.x(t, z), lado * (self.w(t, z) + sep), self.z(t, z)))

    def t_de(self, x):
        return max(-1.0, min(1.0, x / (self.L / 2)))


def forrar(m, c, franjas, n=36):
    """franjas: [(z0, z1, material, saliente)]"""
    ts = [math.sin((i / n - 0.5) * math.pi) * 0.35 + (i / n * 2 - 1) * 0.65 for i in range(n + 1)]
    for lado in (1, -1):
        for z0, z1, mat, sep in franjas:
            filas, uvs, som = [], [], []
            largo = 0.0
            prev = None
            for t in ts:
                a, b = c.p(t, z0, lado, sep), c.p(t, z1, lado, sep)
                if prev:
                    largo += (a - prev).length
                prev = a
                fila = [a, a.lerp(b, .5), b]
                fila[1] = c.p(t, (z0 + z1) / 2, lado, sep)
                filas.append(fila if lado < 0 else fila[::-1])
                u = [(z0, largo), ((z0 + z1) / 2, largo), (z1, largo)]
                uvs.append(u if lado < 0 else u[::-1])
                s = []
                for q in fila:
                    k = mancha(q, 0.7)
                    if q.z < 0.7:                                 # verdín y agua en la línea de flotación
                        k *= 0.55 + 0.45 * max(0.0, q.z) / 0.7
                    s.append(k)
                som.append(s if lado < 0 else s[::-1])
            m.malla(mat, filas, uvs, som)
    # espejo de popa
    for z0, z1, mat, sep in franjas:
        a, b = c.p(-1, z0, 1, sep), c.p(-1, z1, 1, sep)
        a2, b2 = V((a.x, -a.y, a.z)), V((b.x, -b.y, b.z))
        for q in (a, b, a2, b2):
            q.x -= sep
        m.cara(mat, [a, a2, b2, b], [(z0, 0), (z0, a.y * 2), (z1, b.y * 2), (z1, 0)], 0.85)


def cubierta(m, c, z, z_borda, x0=None, x1=None, hueco=None, mat="b_cubierta", grueso=0.28, n=44):
    """Tablas a lo largo; `hueco` = (x0, x1, media manga) deja ver la cubierta de abajo."""
    filas = {1: [], -1: []}
    t0 = -0.995 if x0 is None else c.t_de(x0)
    t1 = 0.975 if x1 is None else c.t_de(x1)
    ts = sorted(set([t0 + (t1 - t0) * i / n for i in range(n + 1)] + ([c.t_de(hueco[0]) - 1e-4, c.t_de(hueco[0]), c.t_de(hueco[1]), c.t_de(hueco[1]) + 1e-4] if hueco else [])))
    for lado in (1, -1):
        filas, uvs, som = [], [], []
        for t in ts:
            q = c.p(t, z, 1)
            w = max(0.02, q.y - grueso)
            h = hueco[2] if hueco and c.t_de(hueco[0]) <= t <= c.t_de(hueco[1]) else 0.0
            h = min(h, w)
            ys = [w, max(h, w - 0.25), max(h, w - 1.0), max(h, w * 0.4), h]
            comba = lambda y: q.z + 0.10 * (1 - (y / max(w, .1)) ** 2)
            f = [V((q.x, lado * y, comba(y))) for y in ys]
            u = [(lado * y, q.x) for y in ys]
            s = [0.38, 0.62, 0.95 * mancha(f[2], .8, .3), mancha(f[3], .8, .3), mancha(f[4], .8, .3)]
            filas.append(f if lado > 0 else f[::-1])
            uvs.append(u if lado > 0 else u[::-1])
            som.append(s if lado > 0 else s[::-1])
        m.malla(mat, filas, uvs, som)


def amurada(m, c, z_cub, z_borda, dentro="b_ocre", regala="b_negro", grueso=0.28, n=44, x0=None, x1=None):
    """Cara interior de la borda y la regala de arriba."""
    t0 = -1.0 if x0 is None else c.t_de(x0)
    t1 = 1.0 if x1 is None else c.t_de(x1)
    for lado in (1, -1):
        fi, ui, si, fr, ur, sr = [], [], [], [], [], []
        for i in range(n + 1):
            t = t0 + (t1 - t0) * i / n
            a, b = c.p(t, z_cub, 1), c.p(t, z_borda, 1)
            ya, yb = max(0.01, a.y - grueso), max(0.01, b.y - grueso)
            pa, pb = V((a.x, lado * ya, a.z)), V((b.x, lado * yb, b.z))
            f, u, s = [pa, pb], [(0, a.x), (b.z - a.z, a.x)], [0.42, 0.95]
            fi.append(f if lado > 0 else f[::-1]); ui.append(u if lado > 0 else u[::-1]); si.append(s if lado > 0 else s[::-1])
            e = V((b.x, lado * (b.y + 0.07), b.z)); d = V((b.x, lado * max(0.0, yb - 0.07), b.z))
            f = [e - V((0, 0, .10)), e + V((0, 0, .02)), d + V((0, 0, .02)), d - V((0, 0, .10))]
            u = [(0, a.x), (.1, a.x), (.55, a.x), (.65, a.x)]
            s = [0.8, 1.25, 1.25, 0.6]
            fr.append(f[::-1] if lado > 0 else f); ur.append(u[::-1] if lado > 0 else u); sr.append(s[::-1] if lado > 0 else s)
        m.malla(dentro, fi, ui, si)
        m.malla(regala, fr, ur, sr, suave=False)
    if x0 is None:                                          # coronamiento de popa
        b = c.p(-1, z_borda, 1)
        a = c.p(-1, z_cub, 1)
        m.viga(regala, (b.x + .1, -b.y, b.z), (b.x + .1, b.y, b.z), 0.42, 0.14, sombra=1.2)
        m.cara(dentro, [(a.x + grueso, a.y, a.z), (a.x + grueso, -a.y, a.z), (b.x + grueso, -b.y, b.z), (b.x + grueso, b.y, b.z)],
               [(0, 0), (0, a.y * 2), (1, a.y * 2), (1, 0)], [.42, .42, .95, .95])


def portas(m, c, z, xs, alto=0.72, ancho=0.85, luces=()):
    for i, x in enumerate(xs):
        t = c.t_de(x)
        for lado in (1, -1):
            a = c.p(t, z, lado, 0.05)
            e = (c.p(c.t_de(x + .3), z, lado) - c.p(c.t_de(x - .3), z, lado)).normalized()
            n = V((-e.y, e.x, 0)) * (1 if lado > 0 else -1)
            u = V((0, 0, 1))
            q = lambda du, dz, s=0.0: a + e * du * ancho / 2 + u * dz * alto / 2 + n * s
            enc = (i, lado) in luces
            m.cara("luz" if enc else "b_hueco", [q(-1, -1, .02), q(1, -1, .02), q(1, 1, .02), q(-1, 1, .02)], [(0, 0), (1, 0), (1, 1), (0, 1)], 1.0)
            # tapa levantada, con su canto rojo por dentro
            m.viga("b_negro", q(-1, 1.05, .30), q(1, 1.05, .30), 0.60, 0.07, arriba=(0, 0, 1))
            m.viga("b_rojo", q(-.93, 1.0, .30), q(.93, 1.0, .30), 0.54, 0.05)
            # boca del cañón
            m.palo("b_hierro", a - n * .1, a + n * .62, 0.15, 0.12, 8)
            m.palo("b_hierro", a + n * .56, a + n * .68, 0.15, 0.155, 8)


def canon(m, p, ang, esc=1.0):
    """Cañón naval en su cureña, apuntando a +X girado `ang`."""
    M0 = m.M.copy()
    m.M = m.M @ Matrix.Translation(V(p)) @ Matrix.Rotation(ang, 4, "Z") @ Matrix.Scale(esc, 4)
    for s in (-1, 1):
        m.viga("b_rojo", (-.75, s * .27, .34), (.55, s * .27, .34), .11, .30)
        m.viga("b_rojo", (-.20, s * .27, .56), (.55, s * .27, .56), .11, .18)
        for x in (-.55, .38):
            m.palo("b_madera", (x, s * .33, .16), (x, s * .46, .16), .16, .16, 10)
    m.caja("b_rojo", (-.1, 0, .30), (1.0, .46, .10))
    m.palo("b_hierro", (-.72, 0, .74), (1.35, 0, .80), .20, .12, 12, cortes=8,
           radio=lambda f: (.205 - .085 * f) * (1.16 if f in (0.125, 0.5) else 1.0) + (.035 if f > .95 else 0))
    m.palo("b_hierro", (-.92, 0, .735), (-.72, 0, .74), .06, .15, 8)
    m.palo("b_hierro", (.12, -.34, .76), (.12, .34, .76), .06, .06, 6)
    for s in (-1, 1):
        m.cabo((-.6, s * .3, .5), (.95, s * .95, .42), .025, comba=.12)
    m.M = M0


def rollo(m, x, y, z, r=0.34):
    """Cabo adujado."""
    for k, rr in enumerate((r, r * .72, r * .46)):
        m.aro("b_cabo_claro", (x, y, z + .05 + k * .015), (0, 0, 1), rr - .075, rr, .10, 14, sombra=1.0 - k * .12)


def enjaretado(m, x, y, z, lx, ly):
    """Escotilla con su enrejado de madera."""
    m.cara("b_hueco", [(x - lx / 2, y - ly / 2, z + .10), (x + lx / 2, y - ly / 2, z + .10), (x + lx / 2, y + ly / 2, z + .10), (x - lx / 2, y + ly / 2, z + .10)],
           [(0, 0), (1, 0), (1, 1), (0, 1)])
    for s in (-1, 1):
        m.viga("b_madera", (x - lx / 2 - .1, y + s * ly / 2, z + .14), (x + lx / 2 + .1, y + s * ly / 2, z + .14), .16, .30)
        m.viga("b_madera", (x + s * lx / 2, y - ly / 2, z + .14), (x + s * lx / 2, y + ly / 2, z + .14), .16, .30)
    k = int(lx / .26)
    for i in range(1, k):
        a = x - lx / 2 + lx * i / k
        m.viga("b_madera", (a, y - ly / 2, z + .22), (a, y + ly / 2, z + .22), .07, .06, sombra=1.15)
    k = int(ly / .26)
    for i in range(1, k):
        a = y - ly / 2 + ly * i / k
        m.viga("b_madera", (x - lx / 2, a, z + .235), (x + lx / 2, a, z + .235), .07, .05, sombra=1.25)


def farol(m, p, r=.22):
    x, y, z = p
    m.palo("luz", (x, y, z), (x, y, z + r * 2.2), r * .8, r, 6)
    m.palo("b_hierro", (x, y, z - .08), (x, y, z), r * .9, r * .9, 6)
    m.palo("b_hierro", (x, y, z + r * 2.2), (x, y, z + r * 3.4), r * 1.15, r * .2, 6)
    for i in range(6):
        a = 2 * math.pi * i / 6
        m.palo("b_hierro", (x + math.cos(a) * r * .82, y + math.sin(a) * r * .82, z), (x + math.cos(a) * r * 1.02, y + math.sin(a) * r * 1.02, z + r * 2.2), .02, .02, 3, tapas=False)


def vela_aferrada(m, a, b, r, seno=0.6):
    """Vela recogida sobre la verga: bolsa más gruesa al centro, arrugas y tomadores."""
    a, b = V(a), V(b)
    e = (b - a).normalized()
    L = (b - a).length
    frente = V((e.y, -e.x, 0)).normalized()
    if frente.x < 0:
        frente = -frente
    n, k = 60, 16
    filas, uvs, som = [], [], []
    sem = m.rng.random() * 50
    for i in range(n + 1):
        f = i / n
        g = abs(f * 2 - 1)
        rr = r * (0.50 + 0.40 * (1 - g) + seno * math.exp(-(g / .16) ** 2)) * (1 if 0 < i < n else .35)
        tom = 0.86 if i % 6 == 0 else 1.0
        rr *= tom
        c = a + e * L * f + frente * .10 + V((0, 0, .10 + rr * .35))
        fila, u, s = [], [], []
        for j in range(k + 1):
            q = 2 * math.pi * j / k
            pq = V((f * L + sem, math.cos(q) * .9, math.sin(q) * .9))
            arr = 1 + .22 * noise.noise(V((pq.x * 1.3, pq.y * 1.6, pq.z * 1.6))) + .20 * (abs(noise.noise(V((pq.x * 1.1, pq.y * 5.0, pq.z * 5.0)))) - .25)
            d = frente * math.cos(q) + V((0, 0, 1)) * math.sin(q) * .82
            fila.append(c + d * rr * arr)
            u.append((f * L, j / k * 1.1))
            s.append((.55 + .45 * max(0, math.sin(q))) * min(1.15, arr ** 2.4) * (.62 if tom < 1 else 1))
        filas.append(fila); uvs.append(u); som.append(s)
    m.malla("b_vela", filas, uvs, som)
    for i in range(6, n, 6):
        c = a + e * L * i / n + frente * .10
        g = abs(i / n * 2 - 1)
        rr = r * (0.50 + 0.40 * (1 - g) + seno * math.exp(-(g / .16) ** 2)) * .80
        m.aro("b_cabo", c + V((0, 0, .10 + rr * .32)), e, rr * .93, rr * 1.03, .06, 9)


def jarcia(m, pies, tope, ab, paso=.55, r=.026):
    """Obenques desde los `pies` hasta el tope, con sus flechastes."""
    tope = V(tope)
    cimas = [tope + V((ab * (i / max(1, len(pies) - 1) - .5), 0, 0)) for i in range(len(pies))]
    for p, c in zip(pies, cimas):
        m.cabo(p, c, r)
        m.palo("b_madera", V(p), V(p).lerp(c, .035), .075, .06, 5)
    L = (V(pies[0]) - cimas[0]).length
    for k in range(2, int(L / paso)):
        f = k * paso / L
        if f > .95:
            break
        q = [V(p).lerp(c, f) for p, c in zip(pies, cimas)]
        m.cabo(q[0], q[-1], .014)


def arboladura(m, c, x, z, macho, mast, juan, vergas, giro, z_borda, n_ob=6, popa=None):
    """Palo completo. macho/mast/juan = altos; vergas = [(alto relativo, largo)]. Devuelve los topes."""
    caida = -.02
    base = V((x, 0, z))
    q = lambda h: base + V((caida * h, 0, h))
    r = macho * .026
    m.palo("b_mastil", q(-.2), q(macho), r, r * .82, 12, cortes=4)
    for h in range(2, int(macho), 2):
        m.palo("b_hierro", q(h), q(h + .14), r * 1.05, r * 1.05, 12, tapas=False)
    m.aro("b_madera", q(.12), (0, 0, 1), r * .9, r * 1.55, .24, 12)
    # cofa
    ct = q(macho * .86)
    an = macho * .10
    for i in range(7):
        y = -an + 2 * an * i / 6
        m.viga("b_madera", ct + V((-an * .55, y, 0)), ct + V((an * (.95 if abs(y) < an * .7 else .7), y, 0)), 2 * an / 6 * .92, .07)
    for s in (-1, 1):
        m.viga("b_negro", ct + V((-an * .6, s * an, .05)), ct + V((an * .75, s * an, .05)), .08, .14)
        m.viga("b_mastil", ct + V((-.7, s * r * 1.2, -.18)), ct + V((.9, s * r * 1.2, -.18)), .16, .28)
    m.viga("b_negro", ct + V((-an * .58, -an, .45)), ct + V((-an * .58, an, .45)), .06, .06)
    # mastelero y mastelerillo
    d = V((r * 1.7, 0, 0))
    t0, t1 = macho * .80, macho * .80 + mast
    m.palo("b_mastil", q(t0) + d, q(t1) + d, r * .60, r * .42, 9)
    m.caja("b_negro", q(macho) + d * .5, (r * 3.4, r * 1.8, .26))
    cr = q(t1 * .955) + d
    for s in (-.35, .35):
        m.viga("b_madera", cr + V((s, -an * .62, 0)), cr + V((s, an * .62, 0)), .10, .09)
    j0, j1 = t1 * .94, t1 * .94 + juan
    m.palo("b_mastil", q(j0) + d * 1.7, q(j1) + d * 1.7, r * .34, r * .16, 7)
    m.palo("b_mastil", q(j1) + d * 1.7, q(j1 + .14) + d * 1.7, .13, .13, 8)
    # vergas con sus velas aferradas, amantillos y brazas
    for h, largo in vergas:
        ctro = q(h) + d * (1.9 if h < macho else 2.2) + V((.18, 0, 0))
        e = V((math.sin(giro), math.cos(giro), 0))
        a, b = ctro - e * largo / 2, ctro + e * largo / 2
        rv = .010 * largo + .05
        m.palo("b_negro", a, b, rv * .4, rv * .4, 8, cortes=8, radio=lambda f: rv * (.42 + .58 * (1 - abs(f * 2 - 1) ** 2.2)))
        vela_aferrada(m, a.lerp(b, .06), a.lerp(b, .94), .020 * largo + .15)
        am = q(min(h * 1.18 + 1.5, j1 * .98)) + d
        for p in (a, b):
            m.cabo(p, am, .018)
            m.cabo(p, (x - 6.5 if popa is None else popa, math.copysign(1.2, p.y), z + h * .62), .016, comba=.25)
        # guardamancebos
        for p0, p1 in ((a.lerp(b, .04), ctro), (ctro, a.lerp(b, .96))):
            m.cabo(p0, p1, .014, comba=.7)
    # obenques mayores y de gavia
    for s in (-1, 1):
        pies = []
        for i in range(n_ob):
            xx = x + .35 - i * macho * .052
            t = c.t_de(xx)
            p = c.p(t, z_borda * .93, s, .38)
            pies.append(p)
        m.viga("b_negro", c.p(c.t_de(x + .7), z_borda * .90, s, .25), c.p(c.t_de(x + .1 - n_ob * macho * .052), z_borda * .90, s, .25), .50, .10)
        jarcia(m, pies, q(macho * .84) + V((0, s * r, 0)), r * 1.6)
        jarcia(m, [ct + V((an * k, s * an * 1.0, .05)) for k in (.55, .15, -.25, -.55)], cr + V((0, s * .10, 0)), .2, paso=.5, r=.02)
        for k, xx in enumerate((x - macho * .33, x - macho * .37)):          # burdas
            m.cabo(c.p(c.t_de(xx), z_borda * .93, s, .3), (cr if k == 0 else q(j1 * .97) + d), .022)
    return {"cofa": ct, "cruceta": cr, "tope": q(j1 * .97) + d * 1.7, "macho": q(macho * .84)}


def bote_en(m, M, largo=7.0, manga=2.0, puntal=.85, remos=True, farolito=False, carga=False, mat="b_madera"):
    """Bote tinglado abierto; z = 0 en la línea de agua."""
    M0 = m.M.copy()
    m.M = m.M @ M
    c = Casco(largo, manga, puntal, .32, popa=.55, lanz=.25, tumba=0.0)
    hondo = lambda t: -.22 * (1 - abs(t) ** 4)
    n = 22
    for lado in (1, -1):
        # tingladillo: cada traca monta sobre la de abajo
        tr = 6
        for k in range(tr):
            for cara_ in (0, 1):
                filas, uvs, som = [], [], []
                for i in range(n + 1):
                    t = -1 + 2 * i / n
                    def q(f, sep):
                        z = hondo(t) + (puntal - hondo(t)) * f
                        w = c.w(t, puntal * (.25 + .75 * f)) * (max(0.0, f) ** .42 if f < 1 else 1)
                        x = c.x(t, puntal * f)
                        return V((x, lado * max(0.0, w + sep), c.z(t, max(z, 0)) if z > 0 else z))
                    sep = -.05 if cara_ else 0.0
                    f = [q(k / tr, sep + (0 if cara_ else .022)), q((k + 1) / tr, sep)]
                    u = [(k * .16, c.x(t, 0)), (k * .16 + .16, c.x(t, 0))]
                    s = [.55, 1.0] if not cara_ else [.45 + .08 * k, .55 + .08 * k]
                    inv = (lado > 0) != bool(cara_)
                    filas.append(f[::-1] if inv else f); uvs.append(u[::-1] if inv else u); som.append(s[::-1] if inv else s)
                m.malla(mat, filas, uvs, som)
        # regala
        for i in range(n):
            t0, t1 = -1 + 2 * i / n, -1 + 2 * (i + 1) / n
            m.viga("b_madera_clara", c.p(t0, puntal, lado, -.02), c.p(t1, puntal, lado, -.02), .13, .06, sombra=1.1)
        for i in range(9):                                      # cuadernas
            t = -.8 + 1.6 * i / 8
            a, b = c.p(t, puntal * .95, lado, -.09), V((c.x(t, 0), lado * .12, hondo(t) + .06))
            mid = V((a.x, lado * c.w(t, puntal * .4) * .82, .12))
            m.viga("b_madera", a, mid, .06, .05, arriba=(1, 0, 0), sombra=.75)
            m.viga("b_madera", mid, b, .06, .05, arriba=(1, 0, 0), sombra=.6)
    a = c.p(-1, puntal, 1)
    m.cara(mat, [(a.x, a.y, a.z), (a.x, -a.y, a.z), (a.x + .1, -a.y * .5, -.1), (a.x + .1, a.y * .5, -.1)], [(0, 0), (0, 1), (.7, .8), (.7, .2)], .9)
    for i in range(5):                                          # panas del fondo
        y = -.32 + .16 * i
        m.viga("b_madera_clara", (-largo * .40, y, .03), (largo * .36, y, .03), .14, .04, sombra=.6)
    for x in (-.30, -.13, .04, .21):                            # bancadas
        w = c.w(c.t_de(x * largo), puntal * .7) - .08
        m.viga("b_madera_clara", (x * largo, -w, puntal * .66), (x * largo, w, puntal * .66), .26, .05, sombra=1.0)
    w = c.w(-.86, puntal * .7) - .08
    m.caja("b_madera_clara", (-largo * .435, 0, puntal * .62), (largo * .09, w * 2, .05))
    if remos:
        for k, y in enumerate((-.42, -.28, .30, .44)):
            m.palo("b_madera_clara", (-largo * .34, y, puntal * .74), (largo * .20, y * .9, puntal * .76), .035, .03, 6)
            m.viga("b_madera_clara", (largo * .20, y * .9, puntal * .76), (largo * .31, y * .85, puntal * .77), .15, .025, sombra=1.1)
    rollo(m, largo * .32, 0, .06, .24)
    if carga:
        for x, y in ((.05, -.3), (.07, .32), (-.21, .05)):
            m.palo("b_madera", (x * largo, y, .06), (x * largo, y, .74), .24, .24, 12, cortes=4, radio=lambda f: .22 + .06 * math.sin(math.pi * f))
            for h in (.16, .60):
                m.palo("b_hierro", (x * largo, y, h), (x * largo, y, h + .05), .268, .268, 12, tapas=False)
    if farolito:
        m.palo("b_madera", (-largo * .46, 0, puntal * .5), (-largo * .46, 0, puntal + .95), .035, .03, 6)
        farol(m, (-largo * .46, 0, puntal + .95), .12)
    m.M = M0


def popa_ventanas(m, c, z0, z1, n, luces):
    """Espejo con sus ventanas; algunas encendidas."""
    b = c.p(-1, (z0 + z1) / 2, 1)
    w = b.y * .86
    x = b.x - .12
    m.caja("b_ocre", (x + .02, 0, b.z - (z1 - z0) / 2 - .16), (.18, w * 2.12, .20))
    m.caja("b_ocre", (x + .02, 0, b.z + (z1 - z0) / 2 + .16), (.22, w * 2.12, .20))
    for i in range(n):
        y = -w + 2 * w * (i + .5) / n
        an = 2 * w / n * .74
        m.cara("luz" if i in luces else "b_hueco", [(x, y + an / 2, b.z - (z1 - z0) / 2), (x, y - an / 2, b.z - (z1 - z0) / 2), (x, y - an / 2, b.z + (z1 - z0) / 2), (x, y + an / 2, b.z + (z1 - z0) / 2)],
               [(0, 0), (1, 0), (1, 1), (0, 1)])
        for k in (-.5, 0, .5):
            m.viga("b_ocre", (x - .02, y + an * k, b.z - (z1 - z0) / 2), (x - .02, y + an * k, b.z + (z1 - z0) / 2), .055, .05, arriba=(1, 0, 0))
        for h in (-.17, .17):
            m.viga("b_ocre", (x - .02, y - an / 2, b.z + (z1 - z0) * h), (x - .02, y + an / 2, b.z + (z1 - z0) * h), .05, .04)
    for s in (-1, 1):                                           # jardines a cada banda
        q = c.p(-.90, (z0 + z1) / 2, s, .22)
        m.caja("b_negro", (q.x, q.y, q.z), (2.2, .62, z1 - z0 + .5))
        m.caja("b_ocre", (q.x, q.y, q.z + (z1 - z0) / 2 + .28), (2.35, .74, .12))
        for k in (-.6, .15):
            m.caja("luz" if k < 0 else "b_hueco", (q.x + k, q.y + s * .30, q.z), (.5, .06, (z1 - z0) * .8))


def tajamar(m, c, zb, largo, r, juan):
    """Proa: espolón, figurón, bauprés y botalón. Devuelve las puntas."""
    p = c.p(1.0, zb * .55)
    x0 = c.x(1.0, 0)
    pts = [(x0 - .6, -.6), (x0 + .5, -.6), (x0 + 1.0, .8), (x0 + c.lanz + 1.5, zb * .72), (x0 + c.lanz + 1.2, zb * .92), (x0 + c.lanz - .4, zb * .86), (x0 - .2, zb * .4)]
    for s in (-1, 1):
        f = [(x, s * .16, z) for x, z in pts]
        m.cara("b_negro", f if s < 0 else f[::-1], [(z, x) for x, z in (pts if s < 0 else pts[::-1])], .9)
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        m.cara("b_negro", [(a[0], .16, a[1]), (a[0], -.16, a[1]), (b[0], -.16, b[1]), (b[0], .16, b[1])][::-1], [(0, 0), (.3, 0), (.3, 1), (0, 1)], 1.0)
    fx, fz = x0 + c.lanz + 1.45, zb * .90
    m.palo("b_ocre", (fx - .3, 0, fz - .5), (fx + .35, 0, fz + .55), .26, .16, 8)
    m.palo("b_ocre", (fx + .33, 0, fz + .5), (fx + .48, 0, fz + .85), .15, .13, 8)
    for s in (-1, 1):
        for k in (.70, .86):
            m.viga("b_ocre", (x0 + c.lanz + 1.2, s * .18, zb * k), c.p(.93, zb * k, s, .06), .12, .12)
    e = V((math.cos(.44), 0, math.sin(.44)))
    a = V((x0 + c.lanz - .25, 0, c.z(1, zb) - .05)) - e * largo * .36      # nace en la cubierta y pasa sobre la roda
    b = a + e * largo
    m.palo("b_mastil", a, b, r, r * .7, 10)
    d = V((0, 0, r * 1.3))
    f = b + e * juan
    m.palo("b_mastil", b - e * 1.8 + d, f + d, r * .5, r * .28, 8)
    m.viga("b_negro", b - e * 1.4 + V((0, -largo * .32, .1)), b - e * 1.4 + V((0, largo * .32, .1)), .16, .16)
    m.cabo(b, (x0 + .9, 0, .5), .035)
    m.cabo(f + d, b - V((0, 0, 1.6)), .025)
    m.cabo(b - V((0, 0, 1.6)), (x0 + c.lanz + .6, 0, zb * .5), .025)
    vela_aferrada(m, b - e * largo * .15 + d * 1.6 + V((0, .02, 0)), f + d * 1.4 + V((0, -.02, 0)), .20, seno=.1)
    return b, f + d


def anclas(m, c, zb):
    for s in (-1, 1):
        q = c.p(.80, zb * .62, s, .25)
        m.palo("b_hierro", q + V((-1.5, 0, -.2)), q + V((1.3, 0, .1)), .10, .08, 7)
        m.viga("b_madera", q + V((1.25, 0, -.95)), q + V((1.25, 0, 1.15)), .22, .22)
        for k in (-1, 1):
            m.viga("b_hierro", q + V((-1.5, 0, -.2)), q + V((-.95, 0, -.2 + k * .85)), .14, .14, punta=.7)
    m.cabo(c.p(.95, zb * .45, 1), c.p(.95, zb * .45, 1) + V((11, 3.0, -5.2)), .07, 5, comba=.5)


def fragata():
    m = Malla()
    zb = 5.7
    c = Casco(41.0, 11.0, zb, 1.0)
    forrar(m, c, [(-1.0, .55, "b_negro", 0), (.55, .85, "b_negro", .09), (.85, 2.05, "b_negro", 0), (2.05, 3.25, "b_ocre", .02), (3.25, 3.50, "b_negro", .10),
                  (3.50, 4.6, "b_negro", .02), (4.6, 4.75, "b_ocre", .07), (4.75, zb, "b_negro", 0)])
    z1, z2 = 1.95, 4.35                       # cubierta de batería y de alcázar
    hueco = (-3.6, 9.2, 3.0)
    cubierta(m, c, z1, zb, x0=-8, x1=13)
    cubierta(m, c, z2, zb, hueco=hueco)
    amurada(m, c, z2, zb)
    # brocal del combés: el canto de la cubierta de arriba y los baos que la cruzan
    zc = z2 + .08
    for s in (-1, 1):
        m.viga("b_madera", (hueco[0], s * 3.0, zc - .12), (hueco[1], s * 3.0, zc - .12), .22, .42)
        for i in range(10):
            x = hueco[0] + .3 + i * (hueco[1] - hueco[0] - .6) / 9
            m.viga("b_ocre", (x, s * 2.98, zc - .1), (x, s * 2.98, zc + .92), .07, .07, arriba=(1, 0, 0))
        m.viga("b_madera", (hueco[0], s * 2.98, zc + .92), (hueco[1], s * 2.98, zc + .92), .12, .08, sombra=1.2)
    for x in hueco[:2]:
        m.viga("b_madera", (x, -3.0, zc - .12), (x, 3.0, zc - .12), .24, .42)
    for x in (-.6, 2.3, 5.2, 7.6):
        m.viga("b_madera", (x, -3.0, zc - .16), (x, 3.0, zc - .16), .30, .30)
    for x in (-2.2, 1.0, 4.0, 8.6):           # cañones de la batería, en penumbra
        for s in (-1, 1):
            canon(m, (x, s * 3.4, z1 + .05), s * math.pi / 2, 1.05)
    enjaretado(m, -1.8, 0, z1 + .05, 1.6, 2.0)
    for y, L in ((-1.55, 8.4), (0.0, 9.4), (1.55, 7.6)):          # botes sobre los baos
        bote_en(m, Matrix.Translation((3.6, y, zc + .22)), L, 1.55 if y else 1.9, .8, remos=True, mat="b_madera" if y else "b_madera_clara")
    portas(m, c, 2.65, [-16.0 + i * 2.62 for i in range(13)], luces={(0, 1), (1, 1), (4, 1), (9, 1), (2, -1), (3, -1), (8, -1)})
    # alcázar y castillo
    for x in (-16.4, -13.8, -11.2, -6.6):
        t = c.t_de(x)
        for s in (-1, 1):
            canon(m, (x, s * (c.w(t, z2) - 1.35), c.z(t, z2) + .03), s * math.pi / 2, .80)
    for x in (13.4, 15.6):
        t = c.t_de(x)
        for s in (-1, 1):
            canon(m, (x, s * (c.w(t, z2) - 1.25), c.z(t, z2) + .03), s * math.pi / 2, .80)
    enjaretado(m, -9.0, 0, z2 + .16, 2.2, 1.6)
    enjaretado(m, -5.4, 0, z2 + .10, 1.4, 1.8)
    enjaretado(m, 11.0, 0, z2 + .16, 1.6, 1.6)
    zp = c.z(-.7, z2) + .1
    # lumbrera de la cámara del capitán, encendida
    m.caja("b_madera", (-16.2, 0, zp + .35), (2.0, 1.5, .55))
    for s in (-1, 1):
        for k in (-.62, 0, .62):
            x = -16.2 + k
            m.cara("luz", [(x - .24, s * .72, zp + .66), (x + .24, s * .72, zp + .66), (x + .24, s * .10, zp + .98), (x - .24, s * .10, zp + .98)][::-s], [(0, 0), (1, 0), (1, 1), (0, 1)])
        m.viga("b_madera", (-17.2, s * .42, zp + .79), (-17.2 + 2.0, s * .42, zp + .79), .06, .10)
    m.viga("b_madera", (-17.2, 0, zp + 1.0), (-15.2, 0, zp + 1.0), .18, .08)
    # rueda del timón, bitácora y cabrestante
    for x in (-13.25, -12.75):
        m.aro("b_madera", (x, 0, zp + .95), (1, 0, 0), .56, .66, .07, 20)
        for i in range(8):
            a = 2 * math.pi * i / 8
            m.palo("b_madera", (x, 0, zp + .95), (x, math.cos(a) * .84, zp + .95 + math.sin(a) * .84), .03, .025, 5)
    m.palo("b_madera", (-13.5, 0, zp + .95), (-12.5, 0, zp + .95), .16, .16, 10)
    m.caja("b_madera", (-11.9, 0, zp + .5), (.5, 1.1, 1.0))
    m.caja("luz", (-12.17, 0, zp + .8), (.04, .3, .24))
    m.palo("b_madera", (-7.3, 0, z2 + .15), (-7.3, 0, z2 + 1.15), .42, .30, 10)
    m.palo("b_madera", (-7.3, 0, z2 + 1.12), (-7.3, 0, z2 + 1.36), .52, .52, 14)
    for i in range(10):
        a = 2 * math.pi * i / 10
        m.palo("b_madera_clara", (-7.3 + math.cos(a) * .4, math.sin(a) * .4, z2 + 1.24), (-7.3 + math.cos(a) * 1.7, math.sin(a) * 1.7, z2 + 1.24), .045, .035, 5)
    # campana del castillo
    for s in (-1, 1):
        m.viga("b_madera", (9.9, s * .5, z2), (9.9, s * .5, z2 + 1.9), .14, .14, arriba=(1, 0, 0))
    m.viga("b_madera", (9.9, -.7, z2 + 1.95), (9.9, .7, z2 + 1.95), .3, .12)
    m.palo("b_bronce", (9.9, 0, z2 + 1.35), (9.9, 0, z2 + 1.75), .24, .12, 10)
    for i in range(14):
        x = m.rng.choice([-14.8, -12.4, -9.9, -5.0, 10.4, 12.3, 14.5]) + m.rng.uniform(-.5, .5)
        t = c.t_de(x)
        rollo(m, x, m.rng.choice([-1, 1]) * (c.w(t, z2) - m.rng.uniform(.75, .95)), c.z(t, z2) + .04)
    # empalletado: los cois enrollados en la red, tapados con lona
    for x0, x1 in ((-18.5, -4.0), (-3.5, 8.8), (10.0, 17.5)):
        for s in (-1, 1):
            n = int((x1 - x0) / .45)
            filas, uvs, som = [], [], []
            for i in range(n + 1):
                x = x0 + (x1 - x0) * i / n
                t = c.t_de(x)
                q = c.p(t, zb, s, -.14)
                r = (.27 + .035 * math.sin(i * 2.4)) * (1 if 0 < i < n else .3)
                a = [math.pi * 1.2 * j / 6 - .1 * math.pi for j in range(7)]
                f = [q + V((0, math.cos(k) * r * .85, .04 + math.sin(k) * r * 1.4)) for k in a]
                filas.append(f); uvs.append([(x, j * .15) for j in range(7)])
                som.append([.55 + .5 * max(0, math.sin(k)) * mancha(q, 2, .4) for k in a])
            m.malla("b_lona", filas, uvs, som)
    popa_ventanas(m, c, 2.7, 3.7, 7, {1, 2, 4, 5})
    b, f = tajamar(m, c, zb, 13.5, .42, 8.5)
    anclas(m, c, zb)
    me = arboladura(m, c, -12.2, z2, 13.0, 9.0, 6.0, [(9.6, 11.0), (17.5, 9.5), (22.0, 6.4)], .16, zb, 5, popa=-19.5)
    ma = arboladura(m, c, .4, z1, 18.6, 12.5, 8.0, [(13.6, 18.5), (23.4, 14.0), (30.0, 9.4)], -.10, zb, 7)
    tr = arboladura(m, c, 12.6, z2, 14.6, 11.0, 7.2, [(10.6, 16.5), (19.4, 12.6), (25.0, 8.4)], .07, zb, 7)
    for a, z in ((tr["macho"], b), (tr["cruceta"], b.lerp(f, .5)), (tr["tope"], f)):
        m.cabo(a, z, .035)
    m.cabo(ma["macho"], (12.9, 0, z2 + 1.4), .045)
    m.cabo(ma["cruceta"], tr["cofa"], .03)
    m.cabo(ma["tope"], tr["cruceta"], .022)
    m.cabo(me["macho"], (.0, 0, z2 + 1.8), .035)
    m.cabo(me["cruceta"], ma["cofa"], .025)
    # cangreja de mesana: botavara y pico
    m.palo("b_mastil", (-12.6, 0, z2 + 2.0), (-22.6, 0, z2 + 3.0), .17, .10, 8)
    m.palo("b_mastil", (-12.6, 0, z2 + 9.2), (-19.4, 0, z2 + 12.6), .13, .08, 8)
    vela_aferrada(m, (-12.9, .01, z2 + 2.15), (-21.6, -.01, z2 + 3.05), .30, seno=.0)
    m.cabo((-22.6, 0, z2 + 3.0), me["cruceta"], .02)
    m.cabo((-19.4, 0, z2 + 12.6), me["cruceta"], .02)
    q = c.p(-1, zb)
    for y in (-2.0, 0, 2.0):
        m.viga("b_hierro", (q.x + .1, y, q.z), (q.x - .5, y, q.z + .55), .07, .07)
        farol(m, (q.x - .5, y, q.z + .6), .27 if y == 0 else .22)
    m.palo("b_mastil", (q.x + .1, .6, q.z - .4), (q.x - 1.9, .6, q.z + 6.2), .09, .05, 7)        # asta
    return m.objetos("fragata")


def bergantin():
    m = Malla()
    zb = 3.15
    c = Casco(27.5, 8.0, zb, .75, popa=.60, lanz=1.2)
    forrar(m, c, [(-.8, .4, "b_negro", 0), (.4, .62, "b_negro", .07), (.62, 1.75, "b_negro", 0), (1.75, 2.65, "b_ocre", .03), (2.65, zb, "b_negro", .02)])
    z = 1.85
    cubierta(m, c, z, zb, grueso=.2)
    amurada(m, c, z, zb, grueso=.2)
    xs = [-10.6 + i * 2.55 for i in range(8)]
    for i, x in enumerate(xs):
        t = c.t_de(x)
        for s in (-1, 1):
            a = c.p(t, 2.2, s, .06)
            for ss, sep in ((1, .02), (-1, -.30)):
                q = a + V((0, s * sep, 0))
                f = [(q.x - .38, q.y, q.z - .32), (q.x + .38, q.y, q.z - .32), (q.x + .38, q.y, q.z + .32), (q.x - .38, q.y, q.z + .32)]
                m.cara("b_hueco", f if s * ss < 0 else f[::-1], [(0, 0), (1, 0), (1, 1), (0, 1)])
            canon(m, (x, s * (c.w(t, z) - .98), c.z(t, z) + .06), s * math.pi / 2, .82)
    enjaretado(m, 1.0, 0, z + .10, 2.6, 1.7)
    enjaretado(m, -2.6, 0, z + .10, 1.3, 1.3)
    enjaretado(m, 7.4, 0, z + .16, 1.2, 1.2)
    m.caja("b_madera", (-9.0, 0, z + .60), (1.7, 1.3, .6))
    for s in (-1, 1):
        for k in (-.45, .45):
            x = -9.0 + k
            m.cara("luz", [(x - .32, s * .62, z + .92), (x + .32, s * .62, z + .92), (x + .32, s * .08, z + 1.2), (x - .32, s * .08, z + 1.2)][::-s], [(0, 0), (1, 0), (1, 1), (0, 1)])
    m.viga("b_madera", (-9.9, 0, z + 1.22), (-8.1, 0, z + 1.22), .16, .07)
    m.aro("b_madera", (-10.9, 0, z + 1.15), (1, 0, 0), .46, .55, .07, 18)
    for i in range(8):
        a = 2 * math.pi * i / 8
        m.palo("b_madera", (-10.9, 0, z + 1.15), (-10.9, math.cos(a) * .7, z + 1.15 + math.sin(a) * .7), .028, .022, 5)
    m.caja("b_madera", (-10.9, 0, z + .5), (.2, .3, 1.0))
    m.palo("b_madera", (-5.6, 0, z + .1), (-5.6, 0, z + 1.0), .34, .26, 10)
    m.palo("b_madera", (-5.6, 0, z + .98), (-5.6, 0, z + 1.18), .44, .44, 12)
    for y in (-.95, .95):
        bote_en(m, Matrix.Translation((2.9, y, z + .60)) @ Matrix.Rotation(math.radians(2 * y), 4, "Z"), 5.6, 1.45, .7)
    for x in (.8, 5.0):
        m.viga("b_madera", (x, -1.8, z + .42), (x, 1.8, z + .42), .18, .22)
    for i in range(10):
        x = -11 + i * 2.3
        t = c.t_de(x)
        rollo(m, x, m.rng.choice([-1, 1]) * (c.w(t, z) - .62), c.z(t, z) + .03, .28)
    popa_ventanas(m, c, 1.75, 2.45, 5, {1, 3})
    b, f = tajamar(m, c, zb, 8.5, .28, 6.0)
    anclas(m, c, zb)
    pa = arboladura(m, c, -3.9, z, 11.6, 8.6, 5.6, [(8.4, 12.0), (15.6, 9.6), (20.2, 6.6)], .12, zb, 5, popa=-12)
    tr = arboladura(m, c, 6.2, z, 10.8, 8.2, 5.2, [(7.8, 12.0), (14.6, 9.6), (19.0, 6.6)], -.08, zb, 5)
    m.cabo(tr["macho"], b, .032); m.cabo(tr["cruceta"], b.lerp(f, .5), .026); m.cabo(tr["tope"], f, .02)
    m.cabo(pa["macho"], (6.4, 0, z + 1.2), .035); m.cabo(pa["cruceta"], tr["cofa"], .026); m.cabo(pa["tope"], tr["cruceta"], .02)
    m.palo("b_mastil", (-4.2, 0, z + 1.9), (-15.6, 0, z + 2.9), .16, .09, 8)
    m.palo("b_mastil", (-4.2, 0, z + 8.0), (-11.4, 0, z + 11.6), .12, .07, 8)
    vela_aferrada(m, (-4.5, .01, z + 2.05), (-14.6, -.01, z + 2.95), .27, seno=.0)
    m.cabo((-15.6, 0, z + 2.9), pa["cruceta"], .02)
    m.cabo((-11.4, 0, z + 11.6), pa["cruceta"], .02)
    q = c.p(-1, zb)
    m.viga("b_hierro", (q.x + .1, 0, q.z), (q.x - .4, 0, q.z + .45), .06, .06)
    farol(m, (q.x - .4, 0, q.z + .5), .24)
    m.palo("b_mastil", (q.x + .1, .5, q.z - .3), (q.x - 1.4, .5, q.z + 4.6), .07, .04, 7)
    return m.objetos("bergantin")


def bote():
    m = Malla()
    bote_en(m, Matrix.Identity(4), 7.4, 2.15, .85, farolito=True, carga=True)
    return m.objetos("bote")


def bote_remo():
    """El bote que se maneja: liviano, sin carga; los remos van aparte (se mueven)."""
    m = Malla()
    bote_en(m, Matrix.Identity(4), 6.3, 1.80, .66, remos=False)
    m.viga("b_madera", (-3.16, 0, -.30), (-3.16, 0, .74), .26, .05, arriba=(0, 1, 0))      # timón y caña
    m.palo("b_madera_clara", (-3.14, 0, .74), (-2.42, -.27, .66), .032, .024, 7)
    for s in (-1, 1):                                                                      # toletes
        for d in (-.05, .05):
            m.palo("b_madera", (-.22 + d, s * .86, .60), (-.22 + d, s * .86, .80), .016, .014, 5)
    m.palo("b_madera", (1.3, -.32, .03), (1.3, -.32, .42), .17, .17, 12, cortes=3, radio=lambda f: .15 + .05 * math.sin(math.pi * f))
    m.caja("b_paja", (1.9, .22, .20), (.55, .42, .30))
    return m.objetos("bote_remo")


def lancha():
    """La lancha de ronda de la escuadra: más larga, pintada a la inglesa y con farol a popa."""
    m = Malla()
    bote_en(m, Matrix.Identity(4), 7.8, 2.10, .74, remos=False, farolito=True, mat="b_negro")
    for lado in (-1, 1):                                                                   # la franja ocre
        c = Casco(7.8, 2.10, .74, .32, popa=.55, lanz=.25, tumba=0.0)
        for i in range(20):
            t0, t1 = -1 + 2 * i / 20, -1 + 2 * (i + 1) / 20
            m.viga("b_ocre", c.p(t0, .60, lado, .035), c.p(t1, .60, lado, .035), .02, .13)
    m.viga("b_negro", (-3.92, 0, -.32), (-3.92, 0, .84), .28, .05, arriba=(0, 1, 0))
    m.palo("b_madera_clara", (-3.9, 0, .84), (-3.0, -.2, .74), .034, .026, 7)
    for s in (-1, 1):
        for x in (-1.48, -.16):
            for d in (-.05, .05):
                m.palo("b_madera", (x + d, s * .98, .64), (x + d, s * .98, .80), .016, .014, 5)
    m.palo("b_mastil", (-3.7, 0, .5), (-4.35, 0, 2.6), .035, .025, 7)
    m.viga("b_hierro", (2.9, 0, .74), (2.9, 0, 1.0), .05, .05)                             # el pedrero de proa
    m.palo("b_bronce", (2.55, 0, 1.02), (3.45, 0, 1.08), .085, .06, 10)
    return m.objetos("lancha")


def remo():
    """Un remo a lo largo de +x: el puño en el origen y la pala en la otra punta."""
    m = Malla()
    m.palo("b_madera_clara", (0, 0, 0), (.22, 0, 0), .020, .024, 7)
    m.palo("b_madera_clara", (.22, 0, 0), (2.55, 0, 0), .034, .024, 7)
    m.palo("b_cuero", (.72, 0, 0), (1.02, 0, 0), .040, .039, 8)
    m.viga("b_madera_clara", (2.5, 0, 0), (3.25, 0, 0), .17, .024)
    return m.objetos("remo")


def sumaca():
    """La sumaca del río: casco panzón, dos palos cortos y velas cargadas, sin cañones a la vista."""
    m = Malla()
    zb = 1.85
    c = Casco(16.5, 5.2, zb, .75, popa=.62, lanz=1.0)
    forrar(m, c, [(-.7, .30, "b_negro", 0), (.30, .50, "b_ocre", .05), (.50, 1.35, "b_madera", .0), (1.35, zb, "b_madera_clara", .03)])
    z = 1.05
    cubierta(m, c, z, zb, grueso=.16)
    amurada(m, c, z, zb, dentro="b_madera", regala="b_madera_clara", grueso=.16)
    enjaretado(m, .4, 0, z + .10, 2.0, 1.5)
    m.caja("b_madera", (-5.4, 0, z + .55), (2.0, 1.9, 1.1))
    m.viga("b_madera_clara", (-6.5, 0, z + 1.14), (-4.3, 0, z + 1.14), 2.1, .07)
    m.palo("b_madera", (3.4, 0, z), (3.4, 0, z + .8), .26, .20, 10)
    for i in range(7):
        x = -6 + i * 2.0
        t = c.t_de(x)
        rollo(m, x, (-1) ** i * (c.w(t, z) - .5), c.z(t, z) + .03, .24)
    for x, y in ((1.9, .9), (2.5, .7), (2.2, -1.0), (-1.4, 1.1), (-1.9, .8)):
        m.palo("b_madera", (x, y, z + .05), (x, y, z + .8), .24, .24, 12, cortes=4, radio=lambda f: .23 + .06 * math.sin(math.pi * f))
    b, f = tajamar(m, c, zb, 5.0, .18, 2.6)
    mayor = arboladura(m, c, -2.6, z, 7.6, 4.8, 2.6, [(6.0, 7.2), (10.2, 5.4)], .10, zb, 4, popa=-7)
    tr = arboladura(m, c, 3.8, z, 7.0, 4.4, 2.4, [(5.6, 7.2), (9.6, 5.2)], -.08, zb, 4)
    m.cabo(tr["macho"], b, .028); m.cabo(tr["cruceta"], f, .022)
    m.cabo(mayor["macho"], (3.9, 0, z + 1.0), .028)
    m.palo("b_mastil", (-2.9, 0, z + 1.6), (-9.4, 0, z + 2.3), .12, .07, 8)
    m.palo("b_mastil", (-2.9, 0, z + 5.6), (-7.4, 0, z + 7.9), .09, .05, 8)
    vela_aferrada(m, (-3.2, .01, z + 1.75), (-8.8, -.01, z + 2.35), .22, seno=.0)
    q = c.p(-1, zb)
    m.palo("b_mastil", (q.x + .1, .3, q.z - .3), (q.x - 1.0, .3, q.z + 3.2), .05, .03, 7)
    # la escala de gato por la que se sube
    for s in (-.18, .18):
        m.cabo((-.6 + s, -2.66, zb), (-.6 + s, -2.78, .1), .02)
    for k in range(6):
        m.palo("b_madera_clara", (-.82, -2.70 - .012 * k, zb - .25 - k * .3), (-.38, -2.70 - .012 * k, zb - .25 - k * .3), .022, .022, 5)
    return m.objetos("sumaca")


# ---------------------------------------------------------------- carreta y bueyes
def carreta():
    """La carreta que se metía en el río a buscar gente y carga. El tiro va hacia +X; z = 0 es el suelo."""
    m = Malla()
    R = 1.28
    for s in (-1, 1):
        y = s * 1.08
        m.aro("b_madera", (0, y, R), (0, 1, 0), R - .15, R, .11, 32, sombra=.95)
        m.palo("b_madera", (0, y - .24, R), (0, y + .24, R), .20, .20, 12, cortes=4, radio=lambda f: .15 + .08 * math.sin(math.pi * f))
        for i in range(12):
            a = 2 * math.pi * (i + .5) / 12
            d = V((math.cos(a), 0, math.sin(a)))
            m.viga("b_madera", V((0, y, R)) + d * .14, V((0, y, R)) + d * (R - .12), .085, .06, arriba=(0, 1, 0), punta=.8)
        m.palo("b_madera", (0, y + s * .20, R), (0, y + s * .36, R), .06, .05, 6)
    m.viga("b_madera", (0, -1.1, R), (0, 1.1, R), .17, .17)
    z = R + .16
    m.viga("b_madera", (-1.9, 0, z), (4.5, 0, z - .16), .18, .20, punta=.65)            # pértigo
    for s in (-1, 1):
        m.viga("b_madera", (-1.85, s * .62, z), (1.85, s * .62, z), .13, .17)
    for i in range(6):
        m.viga("b_madera", (-1.75 + i * .7, -.82, z + .13), (-1.75 + i * .7, .82, z + .13), .13, .10)
    for i in range(8):
        y = -.72 + i * .206
        m.viga("b_madera_clara", (-1.95, y, z + .21), (1.9 + m.rng.uniform(-.05, .05), y, z + .21), .19, .05, sombra=m.rng.uniform(.8, 1.05))
    # costillas de caña y techo de cuero y paja, abierto adelante y atrás
    alto, an = 1.72, .92
    perfil = [(math.cos(a), math.sin(a)) for a in (math.pi * j / 12 for j in range(13))]
    arco = lambda x, k=1.0: [V((x, -an * k * cx, z + .24 + .55 * min(1, sy * 3) + (alto - .55) * sy * k)) for cx, sy in perfil]
    for x in (-1.85, -.92, 0, .92, 1.85):
        q = arco(x, .97)
        for a, b in zip(q, q[1:]):
            m.palo("b_madera", a, b, .035, .035, 5, tapas=False, sombra=.7)
    for k, dentro in ((1.03, False), (.985, True)):
        filas, uvs, som = [], [], []
        for i in range(17):
            x = -2.05 + 4.1 * i / 16
            f = arco(x, k)
            f = [q + V((0, 0, .035 * noise.noise(q * 2.3))) + V((0, q.y, 0)) * .02 * noise.noise(q * 3) for q in f]
            if i in (0, 16):
                f = [q + V((.09 * noise.noise(q * 5), 0, 0)) for q in f]
            u = [(j * .24, x) for j in range(13)]
            s = [(.45 if dentro else .72 + .28 * perfil[j][1]) * mancha(f[j], 1.6, .35) for j in range(13)]
            filas.append(f[::-1] if not dentro else f); uvs.append(u[::-1] if not dentro else u); som.append(s[::-1] if not dentro else s)
        m.malla("b_paja", filas, uvs, som)
    for x in (-1.45, -.45, .5, 1.45):                                                     # varas que sujetan el quinchado
        q = arco(x, 1.075)
        for a, b in zip(q, q[1:]):
            m.palo("b_madera", a, b, .024, .024, 4, tapas=False)
    # pajas que asoman en los bordes
    for x, d in ((-2.05, -1), (2.05, 1)):
        for _ in range(110):
            j = m.rng.uniform(0, 11.99)
            q = arco(x, 1.02)
            p = q[int(j)].lerp(q[int(j) + 1], j % 1)
            t = V((d * m.rng.uniform(.10, .30), m.rng.uniform(-.05, .05), -m.rng.uniform(0, .10)))
            w = V((0, .012, .012))
            m.cara("b_paja", [p - w, p + w, p + t + w * .4, p + t - w * .4], [(0, 0), (.03, 0), (.03, .3), (0, .3)], m.rng.uniform(.6, 1.1))
    # carga: fardos y un barril
    for x, y in ((-1.3, -.35), (-1.25, .4), (-.55, 0)):
        m.palo("b_madera", (x, y, z + .24), (x, y, z + .92), .24, .24, 12, cortes=4, radio=lambda f: .22 + .06 * math.sin(math.pi * f))
    m.caja("b_lona", (.5, .1, z + .46), (1.1, 1.0, .5))
    # yugo
    m.palo("b_madera", (4.15, -1.0, 1.52), (4.15, 1.0, 1.52), .085, .085, 8, cortes=8, radio=lambda f: .07 + .025 * abs(math.sin(f * math.pi * 2)))
    m.cabo((4.15, 0, 1.5), (4.25, 0, 1.22), .05, 5)
    m.palo("b_cana", (1.7, .3, z + 1.7), (6.2, .5, 2.6), .028, .012, 5)                   # picana
    farol(m, (2.15, -.55, z + .95), .10)
    return m.objetos("carreta")


def cuadrupedo(nombre, partes, color, extra=None, paso=.030):
    """Animal: tubos con perfil → remallado por vóxeles → suavizado. Cada parte: [(x, y, z, ancho, alto)]"""
    vs, fs = [], []
    for ptos in partes:
        n = 12
        ps = [V(p[:3]) for p in ptos]
        # más anillos con interpolación suave
        fino = []
        for i in range(len(ptos) - 1):
            a = ptos[max(0, i - 1)]; b = ptos[i]; c = ptos[i + 1]; d = ptos[min(len(ptos) - 1, i + 2)]
            for k in range(5):
                t = k / 5
                fino.append([.5 * ((2 * b[j]) + (-a[j] + c[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (-a[j] + 3 * b[j] - 3 * c[j] + d[j]) * t ** 3) for j in range(5)])
        fino.append(list(ptos[-1]))
        base = len(vs)
        for i, p in enumerate(fino):
            q0, q1 = V(fino[max(0, i - 1)][:3]), V(fino[min(len(fino) - 1, i + 1)][:3])
            e = (q1 - q0).normalized()
            lat = V((0, 1, 0)) - e * e.y
            lat.normalize()
            arr = e.cross(lat).normalized()
            for j in range(n):
                a = 2 * math.pi * j / n
                vs.append(V(p[:3]) + lat * math.cos(a) * max(p[3], .01) + arr * math.sin(a) * max(p[4], .01))
        for i in range(len(fino) - 1):
            for j in range(n):
                k = (j + 1) % n
                fs.append((base + i * n + j, base + i * n + k, base + (i + 1) * n + k, base + (i + 1) * n + j))
        fs.append(tuple(base + j for j in range(n))[::-1])
        fs.append(tuple(base + (len(fino) - 1) * n + j for j in range(n)))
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
    r = o.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = paso
    s = o.modifiers.new("s", "SMOOTH"); s.factor, s.iterations = .5, 5
    d = o.modifiers.new("d", "DECIMATE"); d.ratio = .42
    for mod in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
    me = o.data
    for p in me.polygons:
        p.use_smooth = True
    uv = me.uv_layers.new(name="UVMap")
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for l in me.loops:
        v = me.vertices[l.vertex_index]
        q = v.co
        uv.data[l.index].uv = (q.x, q.z + q.y)
        k = (.62 + .38 * max(0.0, v.normal.z * .5 + .5)) * (1 + .12 * noise.noise(q * 5))
        c = color(q, v.normal)
        col.data[l.index].color = (c[0] * k, c[1] * k, c[2] * k, 1)
    mat = bpy.data.materials.get("b_pelo") or bpy.data.materials.new("b_pelo")
    mat.use_nodes = True
    me.materials.append(mat)
    objs = [o]
    if extra:
        m = Malla()
        extra(m)
        objs += m.objetos(nombre)
    return objs


def buey(paso=0.0, tono=(.36, .22, .13), manchas=(.62, .56, .47), umbral=.12, sem=0.0):
    """Buey criollo de 1,45 m a la cruz, cabeza baja por el yugo. Las patas van hundidas en el agua."""
    c = [(-1.02, 0, 1.14, .10, .14), (-.92, 0, 1.12, .25, .30), (-.62, 0, 1.08, .32, .37), (-.15, 0, 1.00, .37, .40), (.30, 0, 1.02, .34, .42),
         (.62, 0, 1.06, .27, .40), (.86, 0, 1.10, .20, .30), (1.12, 0, 1.12, .155, .22), (1.30, 0, 1.12, .13, .17)]
    cab = [(1.22, 0, 1.18, .13, .15), (1.38, 0, 1.17, .155, .165), (1.55, 0, 1.02, .125, .135), (1.72, 0, .84, .095, .10), (1.80, 0, .75, .088, .078), (1.84, 0, .71, .05, .05)]
    partes = [c, cab, [(.55, 0, .82, .06, .12), (.80, 0, .72, .035, .12), (1.02, 0, .82, .03, .09)]]          # papada
    partes.append([(.36, 0, 1.36, .10, .06), (.52, 0, 1.44, .12, .08), (.70, 0, 1.36, .10, .06)])              # cruz
    for s in (-1, 1):
        d = paso * s
        partes.append([(-.72, s * .17, 1.02, .15, .26), (-.70 - d * .4, s * .20, .74, .11, .17), (-.80 - d, s * .19, .46, .062, .075), (-.76 - d, s * .19, .20, .048, .052), (-.72 - d, s * .19, .08, .062, .068), (-.70 - d, s * .19, .0, .072, .085)])
        partes.append([(.52, s * .18, .95, .11, .22), (.54 + d * .4, s * .20, .66, .085, .11), (.56 + d, s * .19, .42, .062, .066), (.54 + d, s * .19, .20, .045, .048), (.56 + d, s * .19, .08, .06, .066), (.58 + d, s * .19, .0, .07, .085)])
        partes.append([(1.27, s * .14, 1.22, .05, .03), (1.24, s * .26, 1.20, .045, .06), (1.20, s * .37, 1.14, .012, .025)])   # orejas

    def color(q, n):
        k = noise.noise(q * 1.9 + V((sem, 0, 3)))
        t = tono if k < umbral else manchas
        if q.x > 1.74:
            return (.10, .075, .07)
        if q.z < .09:
            return (.07, .06, .05)
        return t

    def extra(m):
        for s in (-1, 1):
            pts = [V((1.32, s * .10, 1.30)), V((1.31, s * .24, 1.35)), V((1.36, s * .36, 1.43)), V((1.46, s * .42, 1.56)), V((1.52, s * .41, 1.68))]
            for i in range(4):
                m.palo("b_cuerno", pts[i], pts[i + 1], .048 - .011 * i, .037 - .011 * i, 8, tapas=False, sombra=1.0 - .14 * i)
            m.palo("b_hueco", (1.46, s * .118, 1.12), (1.47, s * .142, 1.125), .024, .018, 6)
        m.palo("b_pelo_liso", (-1.05, 0, 1.24), (-1.14, .02, .72), .035, .022, 6)
        m.palo("b_hueco", (-1.14, .02, .74), (-1.15, .03, .42), .045, .015, 6)
        m.cabo((1.30, -.15, 1.36), (1.30, .15, 1.36), .03, 5)
    return cuadrupedo("buey", partes, color, extra)


FORMAS = {
    "fragata": fragata, "bergantin": bergantin, "bote": bote, "carreta": carreta,
    "bote_remo": bote_remo, "lancha": lancha, "remo": remo, "sumaca": sumaca,
    "buey_a": lambda: buey(.10, sem=0.0),
    "buey_b": lambda: buey(-.07, (.12, .09, .075), (.55, .50, .43), .22, 9.0),
}


def main():
    ar = comun.argumentos()
    os.makedirs(ar[0], exist_ok=True)
    for nombre in (ar[1].split(",") if len(ar) > 1 else FORMAS):
        comun.escena_vacia()
        objetos = FORMAS[nombre]()
        ruta = os.path.join(ar[0], f"{nombre}.glb")
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.export_scene.gltf(filepath=ruta, export_format="GLB", export_yup=True, export_apply=True, export_animations=False,
                                  export_vertex_color="ACTIVE", export_all_vertex_colors=False)
        print(f"BARCO {nombre}: {sum(len(o.data.polygons) for o in objetos)} caras, {os.path.getsize(ruta) // 1024} KB")


if __name__ == "__main__":
    main()
