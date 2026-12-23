"""Levanta el nivel de La seña del río: la playa al pie de la barranca, la casilla de la guardia, el muelle y el lecho.
Uso: blender -b --python blender/construir_rio.py -- misiones/el_rio.txt assets/niveles/el_rio.glb
La playa está a la altura 0 (ahí se juega); la ciudad y el Fuerte quedan arriba, sobre la barranca."""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy                                                   # noqa: E402
import comun                                                 # noqa: E402
import construir_nivel as cn                                 # noqa: E402

BARRANCA = 3.6         # alto de la ciudad sobre la playa
AGUA = -0.30           # nivel del río (el mismo que scripts/guion_rio.gd)
R = comun.ruido


def lisa(a, b, v):
    t = max(0.0, min(1.0, (v - a) / (b - a)))
    return t * t * (3 - 2 * t)


class Rio(cn.Nivel):
    def orilla(self, y):
        """Dónde termina la playa, suave, siguiendo el mapa."""
        def en(j):
            j = max(0, min(self.alto - 1, j))
            f = self.sup[j]
            return next((x for x in range(self.ancho) if f[x] in "~jqX" and x > 12), 15)
        k = math.floor(y - 0.5)
        t = (y - 0.5) - k
        s = sum(w * ((1 - t) * en(k + d) + t * en(k + d + 1)) for d, w in ((-1, .25), (0, .5), (1, .25)))
        return s + 0.35 * R(y * 0.55, 3.1)

    def alto_de(self, x, y):
        """Alto del terreno: barranca, playa pareja y lecho que baja manso."""
        if x < 0.2:
            pie = 0.2 + 0.9 * R(1.7, y * 0.21)
            f = lisa(pie, pie - 5.2, x)
            f = f ** 0.8 if f > 0 else 0.0
            return BARRANCA * f + (0.55 * R(x * 0.5, y * 0.5) + 0.2 * R(x * 1.5, y * 1.5)) * math.sin(math.pi * f)
        o = self.orilla(y)
        d = x - o
        fuera = 0.0 if 0 <= y <= self.alto else 0.12 * R(x * 0.3, y * 0.3)
        if d < 0.1:
            return fuera - 0.02 + 0.02 * R(x * 0.9, y * 0.9) - 0.03 * lisa(-1.2, 0.1, d)
        return -0.05 - 0.50 * lisa(0.1, 1.5, d) - 1.7 * lisa(1.2, 26, d) + 0.10 * R(x * 0.5, y * 0.5) * lisa(0.3, 2, d)

    def suelo(self):
        ya, yb = -46, self.alto + 44
        xs = [-7 + 0.6 * k for k in range(12)] + [0.2 + 0.7 * k for k in range(18)] + [12.8 + 0.4 * k for k in range(18)] + [20.4, 22, 24, 27, 31, 36, 44, 60, 90]
        y = ya
        while y < yb:
            for x0, x1 in zip(xs, xs[1:]):
                xm, ym = (x0 + x1) / 2, y + 0.5
                o = self.orilla(ym)
                if x1 < 0.4 + 0.8 * R(5.0, ym * 0.35):
                    mat = "pasto" if R(xm * 0.35, ym * 0.35) + 0.12 * (-xm) > 0.18 else "tierra"
                elif xm < o - 2.0 + 0.8 * R(8.0, ym * 0.4):
                    mat = "arena"
                else:
                    mat = "limo"
                q = [(x0, -y, self.alto_de(x0, y)), (x0, -y - 1, self.alto_de(x0, y + 1)), (x1, -y - 1, self.alto_de(x1, y + 1)), (x1, -y, self.alto_de(x1, y))]
                tono = [(k, k, k, 1.0) for k in (0.95 + 0.12 * R(p[0] * 0.6, p[1] * 0.6) for p in q)]
                self.c.quad(mat, q, tono)
            y += 1
        # piso de la casilla
        for y in range(8, 13):
            for x in range(4, 10):
                xa, xb, ya_, yb_ = max(x, 4.4), min(x + 1, 9.6), max(y, 8.4), min(y + 1, 12.6)
                self.c.quad("baldosa", [(xa, -yb_, 0.04), (xb, -yb_, 0.04), (xb, -ya_, 0.04), (xa, -ya_, 0.04)], [(0.92, 0.92, 0.92, 1.0)] * 4)
        for x, y in ((9.5, 10.5), (6.5, 12.5)):              # umbrales
            self.c.caja("piedra", (x, -y, 0.02), (1.1, 1.1, 0.06))

    def tinte(self, x, y):
        return "cal"

    def azoteas(self):
        """En el techo de la casilla: una claraboya chica, baldes de arena y yuyos."""
        c = cn.Elevado(self.c, cn.ALTO)
        c.caja("cal", (6.6, -10.4, 0.16), (1.0, 0.8, 0.32))
        c.caja("ventana", (6.6, -10.4, 0.34), (0.82, 0.62, 0.04))
        for x in (8.4, 8.8):
            c.cono("cuero", (x, -9.2, 0.14), 0.12, 0.16, 0.28, lados=9)

    def muelle(self):
        """Tablones sobre pilotes, gastados y desparejos."""
        r = self.rng
        x = 13.7
        while x < 19.0:
            w = r.uniform(0.17, 0.24)
            self.c.caja("madera_clara" if r.random() < 0.7 else "madera", (x + w / 2, -14.0 + r.uniform(-0.05, 0.05), 0.02 + r.uniform(-0.008, 0.008)), (w - 0.02, 2.1 + r.uniform(-0.1, 0.12), 0.07), rot_z=r.uniform(-0.012, 0.012))
            x += w
        for y in (-13.15, -14.85):
            self.c.caja("madera", (16.5, y, -0.10), (5.2, 0.16, 0.18))
            for x in (15.2, 16.9, 18.8):
                self.c.cilindro("madera", (x, y + (0.16 if y > -14 else -0.16), -0.55), 0.11, 2.2 if x > 18 else 1.5, lados=9)
        for k in range(2):
            self.c.cilindro("cabo", (18.8, -14.85 - 0.16, 0.30 + k * 0.06), 0.14, 0.05, lados=10)

    def senales(self):
        """El mástil de señales, con su cruceta, obenques y cajón de banderas."""
        x, y = 9.5, -16.5
        self.c.caja("madera", (x, y, 0.18), (0.7, 0.7, 0.36))
        self.c.cono("madera_clara", (x, y, 3.6), 0.12, 0.07, 7.2, lados=10)
        self.c.cono("madera_clara", (x + 0.12, y, 8.2), 0.06, 0.035, 3.0, lados=8)
        self.c.caja("madera", (x, y, 6.6), (0.09, 3.0, 0.09))
        self.c.caja("madera", (x + 0.75, y + 0.1, 0.22), (0.5, 0.8, 0.44))
        for s, t in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
            a, b = comun.Vector((x, y, 6.5)), comun.Vector((x + s * 1.15, y + t * 1.15, 0.0))
            self.rama(tuple(a), tuple(b), 0.014, 0.014, "cabo")

    def costa(self):
        r, c = self.rng, self.c
        # rocas del mapa y otras sueltas en la orilla y fuera del juego
        for y in range(self.alto):
            for x in range(self.ancho):
                if self.s(x, y) == "q":
                    z = self.alto_de(x + 0.5, y + 0.5)
                    alto = max(0.75, 0.95 - z)
                    self.pieza("roca", x + 0.5, -y - 0.5, z - 0.18, r.uniform(0, 6.28), 0.72, alto * 0.62)
        for _ in range(60):
            y = r.uniform(-40, self.alto + 38)
            if -1.5 < y < self.alto + 1.5:
                continue
            x = self.orilla(y) + r.triangular(-2.5, 7, 0.8)
            t = r.choice([0.3, 0.4, 0.6, 0.9, 1.2])
            self.pieza("roca", x, -y, self.alto_de(x, y) - 0.2 * t, r.uniform(0, 6.28), t, t * r.uniform(0.5, 0.8))
        for _ in range(30):               # piedritas que no estorban
            y = r.uniform(0.5, self.alto - 0.5)
            x = self.orilla(y) + r.uniform(-0.6, 1.4)
            t = r.uniform(0.10, 0.18)
            self.pieza("roca", x, -y, self.alto_de(x, y) - 0.05, r.uniform(0, 6.28), t, t * 0.6)
        # yuyos de la barranca y de la playa alta
        for _ in range(1500):
            y = r.uniform(-42, self.alto + 40)
            x = r.triangular(-7, 1.6, -1.5)
            self.f.mata("pastito", (x, -y, self.alto_de(x, y) - 0.05), r.uniform(0.3, 0.95))
        for _ in range(70):
            y = r.uniform(0, self.alto)
            x = r.triangular(0.2, 7, 0.5)
            if self.s(int(x), int(y)) == ".":
                self.f.mata("pastito", (x, -y, -0.03), r.uniform(0.18, 0.4))
        # juncales: cañas finas en mata, con el pie en el agua
        for y in range(-14, self.alto + 14):
            for x in range(14, self.ancho):
                adentro = self.s(x, y) == "j" if 0 <= y < self.alto else (x < 24 and R(x * 0.23, y * 0.23) > 0.12)
                if not adentro:
                    continue
                for _ in range(15):
                    a, b = x + r.random(), y + r.random()
                    self.f.mata("junco", (a, -b, AGUA - 0.25), r.uniform(1.25, 2.05), n=2)
        # ropa de las lavanderas y sus tinas, al norte y al sur de la playa
        for x0, y0 in ((6.0, -4.0), (5.0, -9.5), (6.0, 34.0), (4.5, 39.0), (0.9, 5.4)):
            self.ropa_en(x0, x0 + 3.2, -y0, 0.0)
            if 0 < y0 < 30:
                continue
            for k in range(3):
                x, yy = x0 + r.uniform(0, 5), -y0 - r.uniform(1, 3)
                c.cilindro("madera_clara", (x, yy, 0.2), 0.35, 0.4, lados=12)
                c.cilindro("agua", (x, yy, 0.41), 0.3, 0.02, lados=12)
        # redes y espineles al sol
        for x0, y0 in ((1.6, 20.0), (9.5, -3.0), (10.0, 33.0)):
            for d in (0, 2.4):
                c.cilindro("madera", (x0 + d, -y0, 0.7), 0.035, 1.4, lados=6)
            for k in range(17):                                      # la malla, cordel por cordel, con su panza
                a = k / 16
                panza = 0.16 * math.sin(math.pi * a)
                self.rama((x0 + 2.4 * a, -y0, 1.36 - panza), (x0 + 2.4 * min(1, a + 0.05), -y0 + 0.05, 0.42 - panza * 0.6), 0.007, 0.007, "cabo")
            for j in range(8):
                for k in range(8):
                    a, b = k / 8, (k + 1) / 8
                    z = 1.36 - j * 0.13
                    self.rama((x0 + 2.4 * a, -y0 + 0.007 * j, z - 0.16 * math.sin(math.pi * a)), (x0 + 2.4 * b, -y0 + 0.007 * j, z - 0.16 * math.sin(math.pi * b)), 0.007, 0.007, "cabo")
        # huella de carreta que baja por el cañadón del sur
        for y in (-22.0, 22.0):
            pass

    def arriba(self):
        """La ciudad sobre la barranca: alameda, casas, San Francisco y el Fuerte. Se arma en 0 y se sube entera."""
        cerca, verde, azar = self.c, self.f, self.rng
        antes = len(self.piezas)
        self.c, self.f, self.rng = comun.Constructor(), comun.Follaje(comun.azar(33)), comun.azar(1807)
        y0, y1 = -46, self.alto + 44
        self.c.quad("barro", [(-90, -y1, -0.03), (-4.6, -y1, -0.03), (-4.6, -y0, -0.03), (-90, -y0, -0.03)], [(0.95, 0.95, 0.95, 1.0)] * 4)
        self.fuerte(-19.5, -8.0, -8.5, 8.0)
        for y in list(range(14, 70, 5)) + list(range(-44, -13, 5)):
            self.arbol(-7.4 + self.rng.uniform(-0.5, 0.5), -y - self.rng.uniform(0, 1.6), escala=self.rng.uniform(0.85, 1.2))
        for a, b in ((13, y1), (y0, -13)):
            self.c.caja("cal", (-5.4, -(a + b) / 2, 0.35), (0.35, b - a, 0.7))
            self.c.caja("ladrillo", (-5.4, -(a + b) / 2, 0.73), (0.45, b - a, 0.06))
        for m in ((-28, 14, -12, 26), (-28, 30, -12, 43), (-28, 47, -12, 60), (-28, -26, -12, -13), (-28, -43, -12, -30)):
            self.manzana(*m)
        self.iglesia(-34, -21)
        for m in ((-48, -9, -31, 3), (-48, 7, -31, 13), (-48, 30, -32, 43), (-48, -26, -32, -13)):
            self.manzana(*m, fina=False)
        lejos, copas = self.c, self.f
        self.c, self.f, self.rng = cerca, verde, azar
        for p in self.piezas[antes:]:
            p["p"][1] = round(p["p"][1] + BARRANCA, 3)
        return lejos, copas

    def construir(self):
        self.suelo()
        self.muros()
        self.techos()
        self.azoteas()
        self.utileria()
        self.muebles()
        self.muelle()
        self.senales()
        self.limpiar_enterradas()
        self.costa()
        lejos, copas = self.arriba()
        propios = self.c.crear_objetos("nivel", trozo=18.0)
        fondo = lejos.crear_objetos("ciudad", trozo=34.0) + copas.crear_objetos("verdelejos")
        for o in fondo:
            for v in o.data.vertices:
                v.co.z += BARRANCA
        return propios + fondo + self.f.crear_objetos("verde")


def huella_bote(nivel, ruta, radio=0.85):
    """El bote no pasa por la playa, las rocas ni los cascos: la distancia al agua libre más cercana, con su manga."""
    import base64
    import numpy as np
    w, h = nivel.ancho * 10, nivel.alto * 10
    mapa = np.array([[c not in "~j" for c in f] for f in nivel.sup]).repeat(10, 0).repeat(10, 1)
    gorda = np.zeros_like(mapa)
    k = int(math.ceil(radio * 10))
    for dy in range(-k, k + 1):
        for dx in range(-k, k + 1):
            if math.hypot(dx, dy) <= radio * 10:
                a = mapa[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)]
                gorda[max(0, dy):h - max(0, -dy), max(0, dx):w - max(0, -dx)] |= a
    d = json.load(open(ruta))
    d["radios"]["bote"] = radio
    d["calle"]["bote"] = base64.b64encode(gorda.astype(np.uint8).tobytes()).decode()
    d["azotea"]["bote"] = d["azotea"]["persona"]
    json.dump(d, open(ruta, "w"))


def contacto(nivel, ruta, alcance=1.6):
    """Dónde el agua toca cascos, rocas y pilotes: a qué distancia queda, para la espuma. PNG gris, 10 puntos por metro."""
    import struct
    import zlib
    import numpy as np
    w, h = nivel.ancho * 10, nivel.alto * 10
    toca = np.zeros((h, w), bool)
    moldes = {}

    def cortar(archivo, x, y, z, giro, ex, ez):
        if archivo not in moldes:
            antes = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=archivo)
            tris = []
            for o in bpy.data.objects:
                if o not in antes and o.type == "MESH":
                    o.data.calc_loop_triangles()
                    v = np.array([(o.matrix_world @ q.co)[:] for q in o.data.vertices])
                    if len(o.data.loop_triangles):
                        tris.append(v[np.array([q.vertices[:] for q in o.data.loop_triangles])])
            moldes[archivo] = np.concatenate(tris)
        t = moldes[archivo] * (ex, ex, ez)
        c, s = math.cos(giro), math.sin(giro)
        t = np.stack([t[..., 0] * c - t[..., 1] * s + x, t[..., 0] * s + t[..., 1] * c - y, t[..., 2] + z], -1)
        for tr in t[(t[:, :, 2].max(1) > AGUA - 0.06) & (t[:, :, 2].min(1) < AGUA + 0.06)]:
            corte = []
            for i in range(3):
                a, b = tr[i], tr[(i + 1) % 3]
                if (a[2] - AGUA) * (b[2] - AGUA) < 0:
                    corte.append(a + (b - a) * (AGUA - a[2]) / (b[2] - a[2]))
            if len(corte) == 2:
                for k in np.linspace(0, 1, max(2, int(np.linalg.norm(corte[1] - corte[0]) * 25))):
                    q = corte[0] + (corte[1] - corte[0]) * k
                    i, j = int(q[0] * 10), int(-q[1] * 10)
                    if 0 <= i < w and 0 <= j < h:
                        toca[j, i] = True

    for p in nivel.piezas:
        if p["n"] == "roca":
            cortar("assets/piezas/roca.glb", p["p"][0], p["p"][2], p["p"][1], p["r"], p["e"][0], p["e"][1])
    for e in nivel.entidades:
        if e[0] in ("sumaca", "bergantin"):
            cortar(f"assets/barcos/{e[0]}.glb", float(e[1]), float(e[2]), AGUA, math.radians(float(e[3])), 1.0, 1.0)
    d = np.full((h, w), alcance)
    k = int(alcance * 10)
    for dy in range(-k, k + 1):
        for dx in range(-k, k + 1):
            r = math.hypot(dx, dy) / 10
            if r < alcance:
                a = toca[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)]
                v = d[max(0, dy):h - max(0, -dy), max(0, dx):w - max(0, -dx)]
                v[a] = np.minimum(v[a], r)
    g = (d / alcance * 255).astype(np.uint8)
    filas = b"".join(b"\0" + f.tobytes() for f in g)
    trozo = lambda n, c: struct.pack(">I", len(c)) + n + c + struct.pack(">I", zlib.crc32(n + c))
    with open(ruta, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + trozo(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 0, 0, 0, 0)) + trozo(b"IDAT", zlib.compress(filas, 9)) + trozo(b"IEND", b""))
    print("CONTACTO", int(toca.sum()))


def main():
    ruta_mision, salida = comun.argumentos()[:2]
    comun.escena_vacia()
    capas, entidades = cn.leer_mision(ruta_mision)
    nivel = Rio(capas, entidades)
    objetos = nivel.construir()
    for o in objetos:
        if not o.name.startswith("verde"):
            liso = any(m in o.name for m in ("_arena", "_limo", "_tierra", "_pasto"))
            for p in o.data.polygons:
                p.use_smooth = liso
    comun.exportar_glb(salida)
    base = os.path.splitext(salida)[0]
    json.dump(nivel.piezas, open(base + "_piezas.json", "w"))
    cn.huella(nivel, [o for o in objetos if o.name.startswith("nivel")], base + "_huella.json")
    huella_bote(nivel, base + "_huella.json")
    contacto(nivel, base + "_agua.png")
    print(f"RIO OK: {len(objetos)} objetos, {sum(len(o.data.vertices) for o in objetos)} vertices, {len(nivel.piezas)} piezas, {os.path.getsize(salida) // 1024} KB")


if __name__ == "__main__":
    main()
