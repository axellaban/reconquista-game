"""Construye el nivel de La Defensa (misiones/la_defensa.txt): cuatro casas con azotea en una bocacalle, con la plaza al este.

    blender -b --python blender/construir_defensa.py -- misiones/la_defensa.txt assets/niveles/la_defensa.glb

Las zanjas ya están hechas, tapadas por un pedazo de calle suelto (`tapa_z1`) que el juego saca cuando Bautista cava.
La tierra que sale queda en `monte_z1`. Los pozos dejan un agujero de verdad en el piso.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import comun  # noqa: E402
import construir_nivel as cn  # noqa: E402
from construir_nivel import ALTO, Elevado  # noqa: E402

HONDO = 1.05          # profundidad de la zanja
CALLE = (10, 16)      # la calle larga, de norte a sur
BOCA = (20, 26)       # la bocacalle, de oeste a este


class Defensa(cn.Nivel):
    def __init__(self, capas, entidades):
        super().__init__(capas, entidades)
        self.zanjas = {}                     # nombre -> (x0, y0, x1, y1) en el mapa
        for e in entidades:
            if e[0] == "obra" and e[1] == "zanja":
                x, y = int(e[3]), int(e[4])
                self.zanjas[e[2]] = (x, y, x + 2, y + 4) if CALLE[0] <= y < CALLE[1] else (x, y, x + 4, y + 2)
        self.tapas = {}

    def tinte(self, x, y):
        return [["cal", "cal_rosa"], ["cal_ocre", "cal"], ["cal_celeste", "cal_ocre"], ["cal", "cal_rosa"]][0 if x <= 10 else 1 if x < 23 else 2 if x <= 36 else 3][y > 12]

    def pintura(self, y):
        return "verde_puerta" if y >= 15 else "madera"

    # ------------------------------------------------------------------ suelo con pozos
    def suelo(self):
        super().suelo()
        # el pedazo de calle de cada zanja pasa a ser una tapa suelta
        for nombre, (x0, y0, x1, y1) in self.zanjas.items():
            bm = self.c.bm("barro")
            fuera = [f for f in bm.faces if x0 < f.calc_center_median().x < x1 and y0 < -f.calc_center_median().y < y1 and abs(f.calc_center_median().z) < 0.01]
            cn.bmesh.ops.delete(bm, geom=fuera, context="FACES")
            tapa = comun.Constructor()
            for y in range(y0, y1):
                for x in range(x0, x1):
                    tapa.quad("barro", [(x, -y - 1, 0.0), (x + 1, -y - 1, 0.0), (x + 1, -y, 0.0), (x, -y, 0.0)], [(0.92, 0.92, 0.92, 1.0)] * 4)
            self.tapas["tapa_" + nombre] = tapa
            self.pozo(x0, y0, x1, y1)
            self.monte(nombre, x0, y0, x1, y1)

    def pozo(self, x0, y0, x1, y1):
        """Paredes de tierra en talud, irregulares, y fondo con barro."""
        a_lo_y = (y1 - y0) > (x1 - x0)
        n, r = 12, comun.azar(int(x0 * 31 + y0))
        corte = [(0.0, 0.0), (0.16, -0.30), (0.34, -0.80), (0.62, -HONDO), (1.38, -HONDO), (1.66, -0.80), (1.84, -0.30), (2.0, 0.0)]
        filas = []
        for i in range(n + 1):
            t = i / n
            largo = (y1 - y0) if a_lo_y else (x1 - x0)
            punta = min(1.0, 8.0 * min(t, 1 - t))
            fila = []
            for u, z in corte:
                borde = u in (0.0, 2.0)
                u2 = u + (0 if borde else r.uniform(-0.06, 0.06))
                z2 = 0.0 if borde else z * punta + (0 if punta == 0 else r.uniform(-0.05, 0.05))
                fila.append((x0 + u2, -(y0 + t * largo), z2) if a_lo_y else (x0 + t * largo, -(y0 + u2), z2))
            filas.append(fila)
        for i in range(n):
            for k in range(len(corte) - 1):
                q = [filas[i][k], filas[i + 1][k], filas[i + 1][k + 1], filas[i][k + 1]]
                tono = [(max(0.42, 1.0 + p[2] * 0.42),) * 3 + (1.0,) for p in q]
                self.c.quad("tierra", q, tono)

    def monte(self, nombre, x0, y0, x1, y1):
        """El parapeto de tierra del lado de la plaza, con palas clavadas y tablas."""
        c, self.c = self.c, comun.Constructor()
        r = comun.azar(int(x0 * 7 + y0))
        a_lo_y = (y1 - y0) > (x1 - x0)
        largo = (y1 - y0) if a_lo_y else (x1 - x0)
        for k in range(int(largo / 0.42) + 1):
            for f in range(2):
                t = k * 0.42 + r.uniform(-0.1, 0.1)
                rr = r.uniform(0.34, 0.52) if f == 0 else r.uniform(0.2, 0.32)
                d = 2.42 + r.uniform(-0.08, 0.08) if f == 0 else r.choice((-0.22, 2.95)) + r.uniform(-0.05, 0.1)
                p = (x0 + d, y0 + t) if a_lo_y else (x0 + t, y0 + d)
                self.tierra_suelta(p[0], p[1], rr, rr * r.uniform(0.62, 0.8))
        self.tapas["monte_" + nombre] = self.c
        self.c = c

    # ------------------------------------------------------------------ los techos
    def azoteas(self):
        r = self.rng
        suelo_c, suelo_f = self.c, self.f
        self.c, self.f = Elevado(suelo_c, ALTO), Elevado(suelo_f, ALTO)
        for x, y0, y1 in ((10, 4, 9), (10, 16, 21), (36, 4, 9), (36, 16, 21)):
            for y in range(y0, y1 + 1):
                self.c.caja("cal_sombra", (x + 0.5, -y - 0.5, 0.09), (0.26, 1.0, 0.18))
                self.c.caja("ladrillo", (x + 0.5, -y - 0.5, 0.20), (0.32, 1.0, 0.05))
        for x0, x1, y in ((1.4, 5.2, 5.5), (38.5, 43.6, 5.4), (2.0, 6.6, 20.4), (39.0, 43.6, 20.3), (11.6, 14.8, 5.6)):
            self.ropa_en(x0, x1, -y, 0.0)
        for x, y in ((0.75, 5.0), (1.5, 4.8), (18.9, 20.9), (18.2, 21.1), (45.1, 5.0), (27.0, 4.9), (27.0, 21.0), (45.0, 20.6), (44.3, 21.0)):
            self.tinaja(x, -y)
        for x, y in ((3.0, 4.55), (3.7, 4.55), (12.9, 21.4), (13.8, 21.4), (29.6, 4.55), (30.4, 4.55), (41.2, 21.4), (45.4, 18.2), (45.4, 7.0), (0.55, 18.5), (0.55, 19.4)):
            self.maceta(x, -y)
        for k, (x, y) in enumerate(((3.5, 7.0), (14.5, 7.2), (31.5, 6.6), (41.0, 7.0), (5.0, 18.6), (15.0, 19.0), (31.0, 18.8), (41.5, 18.8))):
            self.c.caja("cal", (x, -y, 0.16), (1.0, 0.8, 0.32))
            self.c.caja("luz" if k % 3 != 1 else "ventana", (x, -y, 0.34), (0.82, 0.62, 0.04))
            for d in (-0.2, 0.2):
                self.c.caja("hierro", (x + d, -y, 0.37), (0.03, 0.66, 0.03))
        self.lena(9.0, -5.2)
        self.lena(35.0, -20.8)
        self.lena(43.6, -8.4)
        for i in range(5):
            self.c.caja("teja", (17.4 + (i % 2) * 0.03, -5.4, 0.05 + i * 0.07), (0.62, 0.42, 0.06), rot_z=0.06 * (i % 3))
        for _ in range(60):
            x, y = r.uniform(0.6, 45.4), r.choice((4.45, 9.45, 16.45, 21.5))
            if self.techo(int(x), int(y)):
                self.f.mata("pastito", (x, -y, 0.02), r.uniform(0.12, 0.26))
        self.c, self.f = suelo_c, suelo_f

    # ------------------------------------------------------------------ las casas y los patios
    def vecindario(self):
        self.parra(28, 24, 31, 26)
        self.parra(2, 24, 6, 26)
        self.ropa(12, 24, 17)
        self.ropa(37, 24, 43)
        self.ropa(28, 1, 33)
        self.lena(*self.centro(44, 1)[:2])
        self.lena(*self.centro(11, 1)[:2])
        for x, y in ((35, 27), (1, 27), (17, 1), (44, 27)):
            self.tinaja(*self.centro(x, y)[:2])
        for x, y in ((3.2, 1.9), (13.4, 24.2 - 22.0), (38.9, 1.8), (17.0, 27.0), (43.4, 26.6)):
            self.naranjo(x, -y)
        for e in self.entidades_de("perro"):
            self.cucha(int(e[1]), int(e[2]))
        for e in self.entidades_de("chimenea"):
            self.chimenea(int(e[1]), int(e[2]))
        # la última defensa, contra la plaza: bolsas, tercios de yerba y barriles, con un paso en el medio
        for y0, n in ((10.4, 3), (14.2, 3)):
            self.pila_sacos(44.9, y0, n, 3, a_lo_x=False)
        self.balas(44.6, 13.2)
        p = lambda n, x, y, z=0.0, a=0.0, e=1.0: self.pieza(n, x, -y, z, a, e)
        p("barril", 45.6, 10.6, 0, 0.3, 0.9)
        p("barril", 45.5, 15.5, 0, 1.3, 0.9)
        p("cajon", 45.7, 11.6, 0, 0.2)

    def ajuar_las_minas(self):
        r = self.rng
        p = lambda n, x, y, z=0.0, a=0.0, e=1.0: self.pieza(n, x, -y, z, a, e)
        # la pulpería de Rufina
        for x, y in ((26.95, 17.3), (26.95, 18.1)):
            p("barril", x, y, 0, r.uniform(0, 6), 0.9)
        for k in range(4):
            self.damajuana(32.9 + k * 0.42, 20.95, 0, 0.92)
        self.pila_sacos(31.9, 20.8, 1, 2)
        p("cajon", 35.5, 17.0, 0, 0.0)
        p("banquito", 32.6, 17.35, 0, 0.4)
        self.alfombra(33.6, 18.7, 1.8, 1.2, "alfombra_azul", "alfombra_roja")
        # las otras casas: gente que vive
        self.alfombra(6.0, 6.2, 2.6, 1.6)
        self.alfombra(14.6, 5.9, 2.4, 1.5, "alfombra_azul", "alfombra_roja")
        self.alfombra(33.0, 7.6, 2.6, 1.6)
        self.alfombra(41.0, 6.4, 2.6, 1.6, "alfombra_azul", "alfombra_roja")
        self.alfombra(5.2, 18.9, 2.6, 1.6, "alfombra_azul", "alfombra_roja")
        self.alfombra(14.0, 18.6, 2.6, 1.6)
        self.alfombra(41.0, 19.4, 2.4, 1.6)
        for x, y, a in ((12.0, 6.0, 0.6), (17.0, 8.4, 2.0), (30.8, 7.4, 1.2), (43.4, 7.4, 3.0), (3.2, 17.4, 0.3), (12.2, 18.4, 1.2), (42.6, 18.8, 4.0)):
            p("sillon", x, y, 0, a)
        for x, y in ((7.6, 7.4), (32.0, 5.6), (13.6, 17.6)):
            self.brasero(x, y)
        p("rueca", 8.6, 8.4, 0, 1.9, 0.92)
        p("canasta", 9.2, 7.6)
        p("estante", 14.5, 8.98, 0, math.pi, 0.9)
        p("arcon", 28.8, 8.9, 0, math.pi, 0.9)
        p("arcon", 6.0, 20.9, 0, math.pi, 0.9)
        p("tina", 40.0, 20.6, 0, 0, 0.85)
        p("planta_1", 18.4, 6.9, 0, 0, 0.9)
        p("planta_2", 27.0, 5.0, 0, 1.0, 0.9)

    # ------------------------------------------------------------------ alrededor
    def ciudad(self):
        hoyos = sorted((x0, x1, y0, y1) for x0, y0, x1, y1 in self.zanjas.values())
        xs = sorted({-60, 100, *(v for h in hoyos for v in h[:2])})
        ys = sorted({-52, 82, *(v for h in hoyos for v in h[2:])})
        for x0, x1 in zip(xs, xs[1:]):
            for y0, y1 in zip(ys, ys[1:]):
                if any(a <= x0 and x1 <= b and c <= y0 and y1 <= d for a, b, c, d in hoyos):
                    continue
                self.c.quad("barro", [(x0, -y1, -0.014), (x1, -y1, -0.014), (x1, -y0, -0.014), (x0, -y0, -0.014)], [(0.92, 0.92, 0.92, 1.0)] * 4)
        cerca, azar = self.c, self.rng
        self.c, self.rng = comun.Constructor(), comun.azar(1807)
        for m in ((-21, -4, -6, 9.6), (-21, 16.4, -6, 30), (0, -19, 19.6, -6), (26.4, -19, 46, -6), (0, 35, 19.6, 49), (26.4, 35, 46, 49), (-21, -24, -6, -10), (-21, 36, -6, 50)):
            self.manzana(*m)
        for m in ((-42, -4, -27, 9.6), (-42, 16.4, -27, 30), (0, -38, 19.6, -25), (26.4, -38, 46, -25), (78, -4, 92, 9), (78, 15, 92, 32),
                  (52, -24, 74, -10), (52, 40, 74, 54), (-42, -24, -27, -10), (-42, 36, -27, 50), (0, 55, 46, 68), (-21, -44, -6, -30)):
            self.manzana(*m, fina=False)
        self.iglesia(66, 36)
        self.casas, self.c, self.rng = self.c, cerca, azar

    def construir(self):
        objetos = super().construir()
        for nombre, c in self.tapas.items():
            objetos += c.crear_objetos(nombre)
        return objetos


def main():
    ruta, salida = comun.argumentos()[:2]
    comun.escena_vacia()
    nivel = Defensa(*cn.leer_mision(ruta))
    objetos = nivel.construir()
    for o in objetos:
        liso = o.name.startswith("verde") or any(m in o.name for m in ("arpillera", "lona", "tierra"))
        for p in o.data.polygons:
            p.use_smooth = liso
    comun.exportar_glb(salida)
    base = os.path.splitext(salida)[0]
    json.dump(nivel.piezas, open(base + "_piezas.json", "w"))
    cn.huella(nivel, [o for o in objetos if not o.name.startswith(("tapa_", "monte_"))], base + "_huella.json")
    print(f"DEFENSA OK: {len(objetos)} objetos, {sum(len(o.data.vertices) for o in objetos)} vertices, {len(nivel.piezas)} piezas, {os.path.getsize(salida) // 1024} KB")


if __name__ == "__main__":
    main()
