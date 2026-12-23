"""El ajuar: lo que hace que un cuarto parezca vivido. Cada casa cuenta quién la usa.

Mezcla para la clase Nivel (construir_nivel.py). Las coordenadas (x, y) son las del mapa de texto; y crece al sur.
"""
import math

import bmesh
from mathutils import Matrix, Vector


class Ajuar:
    # ------------------------------------------------------------------ piezas chicas
    def saco(self, x, y, z=0.0, ang=0.0, e=1.0, parado=False):
        """Bolsa de arpillera, panzona y aplastada abajo."""
        bm = self.c.bm("arpillera")
        v = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)["verts"]
        a, b, c = (0.20, 0.17, 0.30) if parado else (0.34, 0.22, 0.14)
        rot = Matrix.Rotation(ang, 3, "Z")
        for w in v:
            p = w.co.copy()
            p.z = max(p.z, -0.72)
            borde = 1.0 + 0.10 * math.sin(p.x * 5.0 + ang) * (1.0 - abs(p.z))
            q = rot @ Vector((p.x * a * borde * e, p.y * b * borde * e, 0.0))
            w.co = Vector((x + q.x, -y + q.y, z + (p.z + 0.72) * c * e))
        if parado:
            self.c.cono("arpillera", (x, -y, z + 0.55 * e), 0.05 * e, 0.10 * e, 0.12 * e, lados=9)

    def pila_sacos(self, x, y, n, alto, a_lo_x=True):
        for f in range(alto):
            for k in range(n - f):
                d = (k + f * 0.5) * 0.62
                self.saco(x + (d if a_lo_x else 0.0), y + (0.0 if a_lo_x else d), f * 0.215, (0.0 if a_lo_x else math.pi / 2) + self.rng.uniform(-0.1, 0.1), self.rng.uniform(0.94, 1.04))

    def alfombra(self, x, y, largo, ancho, campo="alfombra_roja", guarda="alfombra_azul", ang=0.0):
        """Tejido de telar: campo, guardas, rombos escalonados y flecos."""
        rot = Matrix.Rotation(ang, 3, "Z")

        def lista(mat, cx, cy, l, a, z):
            q = rot @ Vector((cx, cy, 0.0))
            self.c.caja(mat, (x + q.x, -y + q.y, z + 0.028), (l, a, 0.006), rot_z=ang, caras={"+z", "+x", "-x", "+y", "-y"})
        lista(guarda, 0, 0, largo, ancho, 0.012)
        lista("alfombra_crema", 0, 0, largo - 0.14, ancho - 0.14, 0.015)
        lista(campo, 0, 0, largo - 0.22, ancho - 0.22, 0.018)
        n = max(1, int((largo - 0.5) / 0.75))
        for k in range(n):
            cx = (k - (n - 1) / 2) * 0.75
            for i, (m, t) in enumerate(((guarda, 0.56), ("alfombra_crema", 0.40), (campo, 0.24))):
                for s in range(3):       # rombo escalonado
                    lista(m, cx, 0, t * (1 - s / 3), t * (s + 1) / 3 * min(1.3, (ancho - 0.4) / 0.6), 0.0205 + i * 0.0025 + s * 0.0004)
        for lado in (-1, 1):
            for cy in (-1, 1):
                lista(guarda, lado * (largo / 2 - 0.26), cy * (ancho / 2 - 0.26), 0.12, 0.12, 0.021)
            k = -ancho / 2 + 0.04
            while k < ancho / 2:
                lista("alfombra_crema", lado * (largo / 2 + 0.05), k, 0.10, 0.022, 0.008)
                k += 0.065

    def pano(self, mat, x0, cy, alto, ancho, largo):
        """Tela tendida: cuelga en pliegues, más hondos abajo. (Coordenadas de Blender.)"""
        r, bm = self.rng, self.c.bm(mat)
        alto += getattr(self.c, "_z", 0.0)       # en las azoteas
        n, f, g = 14, r.uniform(0, 6.28), r.uniform(8.0, 13.0)
        filas = []
        for j in range(5):
            v = j / 4
            fila = []
            for i in range(n + 1):
                u = i / n
                hondo = 0.012 + 0.050 * v
                x = x0 + ancho * (0.5 + (u - 0.5) * (1.0 - 0.07 * v))
                y = cy + hondo * math.sin(u * g + f) + 0.018 * v * math.sin(u * g * 2.1 + f * 2)
                fila.append(bm.verts.new((x, y, alto - largo * v - 0.02 * math.sin(u * math.pi) * (v > 0.9))))
            filas.append(fila)
        for j in range(4):
            for i in range(n):
                q = (filas[j][i], filas[j][i + 1], filas[j + 1][i + 1], filas[j + 1][i])
                bm.faces.new(q)
        # el revés, para que tape la luz de los dos lados
        atras = [[bm.verts.new((v.co.x, v.co.y + 0.008, v.co.z)) for v in fila] for fila in filas]
        for j in range(4):
            for i in range(n):
                bm.faces.new((atras[j][i], atras[j + 1][i], atras[j + 1][i + 1], atras[j][i + 1]))

    def brasero(self, x, y):
        self.c.cono("bronce", (x, -y, 0.16), 0.13, 0.27, 0.14, lados=16)
        self.c.cilindro("bronce", (x, -y, 0.235), 0.31, 0.02, lados=16)
        self.c.cilindro("bronce", (x, -y, 0.05), 0.17, 0.05, lados=12)
        self.c.cilindro("negro", (x, -y, 0.248), 0.23, 0.02, lados=12)
        for k in range(9):
            a, r = k * 2.4, 0.05 + 0.018 * k
            self.c.caja("luz" if k % 2 else "negro", (x + math.cos(a) * r, -y + math.sin(a) * r, 0.268), (0.07, 0.05, 0.035), rot_z=a)

    def tierra_suelta(self, x, y, r, h):
        """Montón de tierra recién sacada: es la prueba del túnel."""
        bm = self.c.bm("tierra")
        n, anillos = 16, 5
        filas = []
        for i in range(anillos + 1):
            t = i / anillos
            fila = []
            for k in range(n):
                a = 2 * math.pi * k / n
                rr = r * (1 - t) * (1 + 0.16 * math.sin(a * 3 + x) + 0.08 * math.sin(a * 5 + y))
                fila.append(bm.verts.new((x + math.cos(a) * rr, -y + math.sin(a) * rr, h * (1 - (1 - t) ** 2) * (1 + 0.05 * math.sin(a * 4)) + 0.004)))
            filas.append(fila)
        for i in range(anillos):
            for k in range(n):
                j = (k + 1) % n
                bm.faces.new((filas[i][k], filas[i][j], filas[i + 1][j], filas[i + 1][k]))

    def botas(self, x, y, ang=0.0):
        for s in (-0.08, 0.08):
            dx, dy = math.cos(ang) * s, math.sin(ang) * s
            self.c.cilindro("negro", (x + dx, -y + dy, 0.17), 0.055, 0.34, lados=9)
            self.c.caja("negro", (x + dx + math.sin(ang) * 0.06, -y + dy - math.cos(ang) * 0.06, 0.035), (0.09, 0.20, 0.07), rot_z=ang)

    def tambor(self, x, y, z=0.0):
        self.c.cilindro("casaca", (x, -y, z + 0.21), 0.21, 0.34, lados=18)
        for d in (0.05, 0.37):
            self.c.cilindro("alfombra_crema", (x, -y, z + d), 0.225, 0.045, lados=18)
        self.c.cilindro("blanco", (x, -y, z + 0.40), 0.205, 0.012, lados=18)
        for k in range(8):
            a = k * math.pi / 4
            self.c.caja("alfombra_crema", (x + math.cos(a) * 0.215, -y + math.sin(a) * 0.215, z + 0.21), (0.012, 0.03, 0.28), rot_z=a)
        for s in (-0.05, 0.05):
            self.c.cilindro("madera", (x + s, -y, z + 0.415), 0.011, 0.34, lados=5, eje="y")

    def tabla(self, x, y, z, largo, ang=0.0, ancho=0.18):
        self.c.caja("madera_clara", (x, -y, z), (largo, ancho, 0.035), rot_z=ang)

    def rollo_soga(self, x, y, z=0.0):
        for k in range(4):
            self.c.cilindro("arpillera", (x, -y, z + 0.025 + k * 0.042), 0.19 - (k % 2) * 0.012, 0.04, lados=14)
        self.c.cilindro("negro", (x, -y, z + 0.175), 0.09, 0.012, lados=10)

    def damajuana(self, x, y, z=0.0, e=1.0):
        self.c.cono("paja", (x, -y, z + 0.14 * e), 0.17 * e, 0.19 * e, 0.28 * e, lados=12)
        self.c.cono("verde_puerta", (x, -y, z + 0.33 * e), 0.18 * e, 0.045 * e, 0.12 * e, lados=12)
        self.c.cilindro("verde_puerta", (x, -y, z + 0.44 * e), 0.035 * e, 0.12 * e, lados=8)

    def cuadro(self, x, y, z, ancho, alto, lado):
        """Cuadro colgado; `lado` es hacia dónde mira ('n','s','e','o')."""
        dx, dy = {"n": (0, 1), "s": (0, -1), "e": (1, 0), "o": (-1, 0)}[lado]
        for mat, a, h, g in (("bronce", ancho, alto, 0.03), ("poncho", ancho - 0.09, alto - 0.09, 0.045)):
            self.c.caja(mat, (x + dx * g / 2, -y + dy * g / 2, z), (g if dx else a, a if dx else g, h))

    def carpa(self, x, y, largo, ancho, alto, ang_x=True):
        """Carpa de campaña de lona, con vientos y estacas; una punta abierta."""
        e = 0.03
        bm = self.c.bm("lona")
        n = 6
        for s in (-1, 1):
            grilla = []
            for i in range(n + 1):
                t = i / n
                u = (t - 0.5) * largo
                fila = []
                for k in range(5):
                    w = k / 4
                    comba = -0.05 * math.sin(math.pi * w) * (0.6 + 0.4 * math.cos(2 * math.pi * t))
                    lat, z = s * (ancho / 2 * w + comba * 0.8), alto * (1 - w) + comba * 0.5
                    p = (u, lat) if ang_x else (lat, u)
                    fila.append(bm.verts.new((x + p[0], -y + p[1], max(z, 0.02))))
                grilla.append(fila)
            for i in range(n):
                for k in range(4):
                    bm.faces.new((grilla[i][k], grilla[i + 1][k], grilla[i + 1][k + 1], grilla[i][k + 1]))
        for cual, u in enumerate((-largo / 2, largo / 2)):
            for s in (-1, 1):
                corte = 0.42 if cual else 0.02           # la boca queda abierta de un lado
                base = [(u, s * corte * ancho / 2, 0.02), (u, s * ancho / 2, 0.02), (u, 0.0, alto)]
                bm.faces.new([bm.verts.new((x + (a if ang_x else b), -y + (b if ang_x else a), z)) for a, b, z in base])
            p = (u, 0.0) if ang_x else (0.0, u)
            self.c.cilindro("madera", (x + p[0], -y + p[1], alto / 2 + 0.06), 0.03, alto + 0.12, lados=6)
        self.c.caja("paja", (x, -y, e), (largo * 0.8 if ang_x else ancho * 0.6, ancho * 0.6 if ang_x else largo * 0.8, 0.05))

    def balas(self, x, y, lado=4, r=0.085):
        for f in range(lado):
            m = lado - f
            for i in range(m):
                for j in range(m):
                    self.c.bola("hierro", (x + (i - (m - 1) / 2) * r * 2, -y + (j - (m - 1) / 2) * r * 2, r + f * r * 1.42), r)

    def repisas(self, x, y, ang, e, que):
        """Llena un estante: `que` es 'libros', 'cocina' o 'lana'. Los pisos están donde los tiene la pieza."""
        r = self.rng
        u = Vector((math.cos(ang), math.sin(ang)))
        for fila, z in enumerate((0.36, 0.62, 0.88, 1.18, 1.53)):
            t = -0.46
            while t < 0.44:
                c = (x + u.x * t * e, -y + u.y * t * e)
                z0 = z * e
                if que == "libros":
                    a, h = r.uniform(0.035, 0.065), r.uniform(0.17, 0.225)
                    if r.random() < 0.85:
                        self.c.caja(r.choice(["cuero", "casaca_vieja", "alfombra_azul", "verde_puerta", "alfombra_crema", "poncho"]), (c[0], c[1], z0 + h / 2), (a, 0.15, h), rot_z=ang)
                    t += a + 0.006
                    continue
                if que == "lana":
                    self.c.bola(r.choice(["alfombra_crema", "alfombra_roja", "alfombra_azul", "arpillera"]), (c[0], c[1], z0 + 0.075), 0.08)
                    t += 0.185
                    continue
                k = r.random()
                if k < 0.4:
                    self.c.cono("terracota", (c[0], c[1], z0 + 0.08), 0.055, 0.085, 0.16, lados=10)
                elif k < 0.6:
                    self.pieza("cuenco", c[0], c[1], z0, r.uniform(0, 6), 0.6)
                elif k < 0.85:
                    self.c.cilindro("verde_puerta", (c[0], c[1], z0 + 0.08), 0.045, 0.16, lados=8)
                    self.c.cilindro("verde_puerta", (c[0], c[1], z0 + 0.185), 0.016, 0.06, lados=6)
                t += r.uniform(0.17, 0.26)

    # ------------------------------------------------------------------ cada casa
    def ajuar_las_minas(self):
        r = self.rng
        p = lambda n, x, y, z=0.0, a=0.0, e=1.0, ez=None: self.pieza(n, x, -y, z, a, e, ez)
        # 1 · una familia de hilanderas: rueca, lana, canastos y brasero
        self.alfombra(4.4, 18.1, 2.7, 1.7, "alfombra_roja", "alfombra_azul", 0.03)
        p("rueca", 6.0, 16.55, 0, 1.9, 0.92)
        p("banco", 5.45, 17.2, 0, 0.4)
        p("canasta", 6.75, 17.55, 0, 0.5, 0.95)
        for k, m in enumerate(("alfombra_crema", "alfombra_roja", "alfombra_azul", "alfombra_crema")):
            self.c.bola(m, (6.62 + (k % 2) * 0.22, -17.46 - (k // 2) * 0.18, 0.17), 0.10)
        p("estante", 1.05, 18.0, 0, math.pi / 2, 0.86)
        self.repisas(1.05, 18.0, math.pi / 2, 0.86, "lana")
        self.brasero(3.0, 17.0)
        p("arcon", 6.6, 19.9, 0, math.pi, 0.9)
        p("balde", 3.3, 19.95)
        self.cuadro(8.24, 17.5, 1.12, 0.46, 0.36, "o")
        # 2 · la casa alquilada: nadie vive acá; se cava. Tierra embolsada, tablas de apuntalar, sogas y faroles
        self.pila_sacos(9.12, 20.0, 2, 3)
        self.pila_sacos(9.05, 17.35, 2, 2, a_lo_x=False)
        self.tierra_suelta(9.75, 19.2, 0.55, 0.26)
        p("pala", 9.5, 19.15, 0.10, 0.5)
        p("balde", 11.2, 20.0, 0, 0.7)
        p("balde", 9.32, 18.45, 0, 2.0, 0.95)
        for k in range(5):
            self.tabla(14.0 + r.uniform(-0.05, 0.05), 20.02 - k * 0.035, 0.03 + k * 0.038, 1.7, r.uniform(-0.03, 0.03))
        self.rollo_soga(13.0, 16.1)
        p("farol", 9.30, 16.75, 0, 0.3, 0.9)
        p("cajon", 14.6, 16.12, 0, 0.06)
        p("cajon", 14.5, 16.1, 0.36, -0.12, 0.92)
        self.rollo_soga(14.45, 16.1, 0.69)
        self.damajuana(15.25, 16.05)
        self.alfombra(15.0, 18.35, 1.5, 0.95, "alfombra_azul", "alfombra_roja", 1.5)
        # 3 · la sala de una casa con plata: estrado, libros, cuadros y plantas
        self.alfombra(21.9, 18.4, 3.5, 2.3, "alfombra_roja", "alfombra_azul")
        p("estante", 23.4, 16.05, 0, 0.0, 0.9)
        p("estante", 18.05, 18.6, 0, math.pi / 2, 0.9)
        self.repisas(23.4, 16.05, 0.0, 0.9, "libros")
        self.repisas(18.05, 18.6, math.pi / 2, 0.9, "cocina")
        p("sillon", 24.9, 17.6, 0, -2.2)
        p("sillon", 25.4, 18.7, 0, -1.4)
        self.brasero(24.4, 18.55)
        p("planta_1", 18.15, 19.85, 0, 0.0, 0.9)
        p("planta_2", 25.85, 17.0, 0, 1.0, 0.9)
        p("arcon", 19.8, 19.92, 0, math.pi, 0.92)
        p("candelero", 19.6, 19.95, 0.60)
        self.c.cono("luz", (19.6, -19.95, 0.955), 0.018, 0.0, 0.06, lados=6)
        for x, a in ((19.4, 0.62), (20.35, 0.44)):
            self.cuadro(x, 20.24, 1.10, a, 0.42, "n")
        # 4 · la pulpería: barriles, damajuanas, cueros, yerba y la mesa del truco
        for x, y in ((27.15, 19.85), (27.95, 19.9), (27.2, 19.05)):
            p("barril", x, y, 0, r.uniform(0, 6), 0.9)
        p("barril", 27.55, 19.55, 0.80, 0.4, 0.86)
        for k in range(4):
            self.damajuana(28.75 + k * 0.40, 19.98, 0, 0.92)
        self.pila_sacos(30.0, 16.1, 1, 1)
        self.saco(29.4, 16.1, 0, 0.3, 1.0, True)
        self.saco(28.95, 16.15, 0, 1.0, 0.95, True)
        p("cajon", 32.6, 16.1, 0, 0.0)
        p("cajon", 32.55, 16.1, 0.36, 0.08, 0.95)
        p("canasta", 32.55, 16.1, 0.68, 0.2, 0.9)
        p("tina", 34.75, 18.0, 0, 0.0, 0.85)
        p("cesto", 34.8, 17.2, 0, 1.6)
        self.c.caja("cuero", (31.5, -18.45, 0.042), (1.7, 1.2, 0.012), rot_z=0.25)            # cuero de vaca en el piso
        for dx, dy in ((-0.85, 0.55), (0.85, 0.6), (-0.8, -0.6), (0.9, -0.5)):
            self.c.caja("cuero", (31.5 + dx * 0.97, -18.45 + dy * 0.85, 0.041), (0.55, 0.22, 0.010), rot_z=0.25 + math.atan2(dy, dx))
        self.cuadro(35.24, 16.9, 1.1, 0.4, 0.5, "o")
        # la cuadra: petates, botas alineadas, el tambor y una partida de naipes sobre un cajón
        for x in (7.55, 23.55, 28.3):
            p("arcon", x, 8.12, 0, 0.0, 0.82)
        for x in (7.35, 7.7, 23.3, 28.1):
            self.botas(x, 8.62, 0.0)
        p("cajon", 10.3, 8.25, 0, 0.0, 1.0, 1.35)
        p("candelero", 10.5, 8.25, 0.485)
        self.c.cono("luz", (10.5, -8.25, 0.84), 0.018, 0.0, 0.06, lados=6)
        for k in range(6):
            self.c.caja("papel", (10.12 + (k % 3) * 0.09, -8.17 - (k // 3) * 0.13, 0.492 + k * 0.001), (0.06, 0.09, 0.002), rot_z=k * 0.7)
        p("banquito", 9.55, 8.2, 0, 0.6, 0.9)
        p("banquito", 11.05, 8.15, 0, 2.0, 0.9)
        self.tambor(25.0, 8.1)
        for x0, x1 in ((8.0, 9.4), (15.3, 16.6), (24.0, 26.0)):             # percha con casacas
            self.c.caja("madera", ((x0 + x1) / 2, -7.80, 1.22), (x1 - x0, 0.05, 0.07))
        # el patio de la Ranchería: vivac del 71
        self.carpa(8.6, 3.6, 2.7, 2.1, 1.95, ang_x=False)
        self.carpa(11.6, 2.2, 2.7, 2.1, 1.95, ang_x=False)
        p("fogon", 13.9, 4.0, 0, 0.0, 1.0)
        for k in range(5):
            self.c.caja("luz" if k % 2 else "negro", (13.9 + math.cos(k * 2.4) * 0.14, -4.0 + math.sin(k * 2.4) * 0.14, 0.17), (0.22, 0.07, 0.07), rot_z=k * 1.3)
        for a in (0.5, 2.6, 4.7):
            rot = Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(math.radians(24), 4, "Y")
            self.c.cilindro("hierro", (13.9 - math.cos(a) * 0.30, -4.0 - math.sin(a) * 0.30, 0.70), 0.018, 1.5, lados=5, rot=rot)
        self.c.cono("hierro", (13.9, -4.0, 0.58), 0.15, 0.20, 0.24, lados=12)
        for x, y, a in ((12.9, 4.9, 0.6), (14.9, 5.0, -0.7), (13.9, 2.85, 0.1)):
            self.c.cilindro("madera", (x, -y, 0.17), 0.17, 1.15, lados=9, rot=Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "Y"))
        self.ropa_tropa(21.6, 27.0, 1.7)
        self.balas(20.4, 6.15)
        for x, y, z, a in ((25.0, 5.9, 0, 0.0), (25.9, 5.85, 0, 0.1), (25.45, 5.9, 0.36, -0.08), (24.9, 5.35, 0, 0.0)):
            p("cajon", x, y, z, a)
        for x, y, z in ((29.35, 1.3, 0), (29.35, 2.2, 0), (28.5, 1.35, 0), (29.3, 1.7, 0.5)):
            self.c.caja("paja", (x, -y, z + 0.25), (0.8, 0.86, 0.5), rot_z=r.uniform(-0.12, 0.12))
        self.c.caja("madera", (29.65, -3.9, 0.30), (0.55, 1.7, 0.42))                          # bebedero
        self.c.caja("agua", (29.65, -3.9, 0.515), (0.42, 1.55, 0.01))
        for x, y in ((27.3, 3.5), (26.0, 3.9)):                                                # muñecos de paja para la bayoneta
            self.c.cilindro("madera", (x, -y, 0.75), 0.045, 1.5, lados=6)
            self.c.caja("madera", (x, -y, 1.28), (0.95, 0.05, 0.05))
            self.c.cono("arpillera", (x, -y, 1.02), 0.17, 0.25, 0.62, lados=10)
            self.c.bola("arpillera", (x, -y, 1.52), 0.15)
            self.c.caja("casaca", (x, -y - 0.24, 1.10), (0.12, 0.02, 0.12))
        self.tambor(15.9, 5.9)
        self.pila_sacos(6.2, 5.9, 3, 2)

    def ropa_tropa(self, x0, x1, y):
        """Casacas y camisas del regimiento secándose."""
        for x in (x0, x1):
            self.c.cilindro("madera", (x, -y, 1.0), 0.04, 2.0, lados=6)
        self.c.caja("arpillera", ((x0 + x1) / 2, -y, 1.92), (x1 - x0, 0.014, 0.014))
        x, k = x0 + 0.55, 0
        while x < x1 - 0.4:
            roja = k % 3 != 1
            m = "casaca_vieja" if roja else "tela_1"
            g = self.rng.uniform(-0.12, 0.12)
            largo = self.rng.uniform(0.60, 0.74)
            z = 1.91 - largo / 2
            self.c.caja(m, (x, -y, z), (0.44, 0.06, largo), rot_z=g)
            for s in (-1, 1):                       # las mangas cuelgan, un poco abiertas
                rot = Matrix.Rotation(g, 4, "Z") @ Matrix.Rotation(s * -0.16, 4, "Y")
                self.c.cono(m, (x + s * 0.29, -y, 1.60), 0.055, 0.075, 0.58, lados=7, rot=rot)
                if roja:
                    self.c.cono("vivos", (x + s * 0.335, -y, 1.335), 0.062, 0.062, 0.08, lados=7, rot=rot)
            if roja:
                for s in (-1, 1):
                    self.c.caja("tela_1", (x + s * 0.05, -y - 0.034, z + 0.06), (0.035, 0.010, largo - 0.16), rot_z=g)
            x += 0.88 + self.rng.uniform(-0.06, 0.10)
            k += 1
