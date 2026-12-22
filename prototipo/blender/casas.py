"""Las casas que rodean el nivel: fachadas con rejas, postigos y balcones, azoteas con vida, patios y huertas.
Se arman por manzana y van en trozos grandes, así una vista general no multiplica los dibujos."""
import math

import comun

ALTO = 4.0
PINTURAS = ["verde_puerta", "madera", "verde_puerta", "madera_clara"]


class Casas:
    # ------------------------------------------------------------------ fachada
    @staticmethod
    def marco(ox, oy, nx, ny):
        """Marco de una pared: l corre a lo largo, a sale hacia afuera (nx, ny), h sube."""
        if ny:
            return (lambda l, a, h: (ox + l, oy + ny * a, h)), (lambda l, a, h: (l, a, h))
        return (lambda l, a, h: (ox + nx * a, oy + l, h)), (lambda l, a, h: (a, l, h))

    def vano(self, p, m, l, z, alto, ancho, estilo, pintura):
        """Una ventana: vidrio hundido, marco de revoque, y reja volada, postigos o tejadillo según la casa."""
        r = self.rng
        luz = r.random() < 0.24
        cerrada = estilo == "postigos" and r.random() < 0.45
        if not cerrada:
            self.c.caja("luz" if luz else "ventana", p(l, 0.015, z), m(ancho, 0.03, alto))
            self.c.caja("madera", p(l, 0.04, z), m(0.05, 0.03, alto))
            for h in (-0.17, 0.17):
                self.c.caja("madera", p(l, 0.04, z + h * alto), m(ancho, 0.03, 0.035))
        for s in (-1, 1):
            self.c.caja("cornisa", p(l + s * (ancho / 2 + 0.05), 0.045, z), m(0.11, 0.09, alto + 0.16))
        self.c.caja("cornisa", p(l, 0.09, z - alto / 2 - 0.08), m(ancho + 0.36, 0.22, 0.10))
        self.c.caja("cornisa", p(l, 0.08, z + alto / 2 + 0.10), m(ancho + 0.40, 0.18, 0.14))
        if estilo == "reja":
            n = 5
            for k in range(n + 1):
                self.c.caja("hierro", p(l + (k / n - 0.5) * ancho, 0.22, z), m(0.025, 0.025, alto + 0.1), caras=None)
            for h in (-0.42, 0.0, 0.42):
                self.c.caja("hierro", p(l, 0.22, z + h * alto), m(ancho + 0.03, 0.02, 0.03))
                for s in (-1, 1):
                    self.c.caja("hierro", p(l + s * ancho / 2, 0.11, z + h * alto), m(0.02, 0.22, 0.03))
            if r.random() < 0.7:
                self.c.caja("teja", p(l, 0.17, z + alto / 2 + 0.21), m(ancho + 0.45, 0.38, 0.08))
        elif estilo == "postigos":
            if cerrada:
                for s in (-1, 1):
                    self.c.caja(pintura, p(l + s * ancho / 4, 0.03, z), m(ancho / 2 - 0.02, 0.05, alto))
                    for h in (-0.22, 0.22):
                        self.c.caja(pintura, p(l + s * ancho / 4, 0.065, z + h * alto), m(ancho / 2 - 0.14, 0.02, alto * 0.36))
            else:
                for s in (-1, 1):
                    self.c.caja(pintura, p(l + s * (ancho * 0.75 + 0.12), 0.05, z), m(ancho / 2, 0.04, alto))
                    for h in (-0.22, 0.22):
                        self.c.caja(pintura, p(l + s * (ancho * 0.75 + 0.12), 0.08, z + h * alto), m(ancho / 2 - 0.12, 0.02, alto * 0.36))

    def puerta_vecina(self, p, m, l, pintura):
        """Puerta de dos hojas con tableros, umbral y portada."""
        self.c.caja(pintura, p(l, 0.02, 1.2), m(1.0, 0.05, 2.4))
        for s in (-1, 1):
            for h, k in ((0.6, 0.75), (1.62, 1.0)):
                self.c.caja(pintura, p(l + s * 0.25, 0.055, h), m(0.36, 0.03, k))
            self.c.caja("cornisa", p(l + s * 0.62, 0.07, 1.3), m(0.2, 0.14, 2.6))
            self.c.caja("cornisa", p(l + s * 0.62, 0.10, 0.18), m(0.27, 0.2, 0.36))
        self.c.caja("ventana", p(l, 0.05, 1.2), m(0.025, 0.02, 2.36))
        self.c.caja("cornisa", p(l, 0.09, 2.72), m(1.56, 0.22, 0.22))
        self.c.caja("cornisa", p(l, 0.13, 2.88), m(1.74, 0.3, 0.09))
        self.c.caja("piedra", p(l, 0.16, 0.05), m(1.25, 0.4, 0.12))
        if self.rng.random() < 0.4:
            self.c.caja("cornisa", p(l, 0.08, 3.08), m(0.6, 0.16, 0.32))

    def balcon(self, p, m, l, z, pintura):
        self.c.caja("cornisa", p(l, 0.36, z - 0.06), m(1.6, 0.74, 0.12))
        for s in (-1, 1):
            self.c.caja("cornisa", p(l + s * 0.55, 0.22, z - 0.24), m(0.14, 0.42, 0.26))
        for k in range(10):
            self.c.caja("hierro", p(l + (k / 9 - 0.5) * 1.5, 0.68, z + 0.45), m(0.022, 0.022, 0.9))
        for s in (-1, 1):
            for a in (0.2, 0.44):
                self.c.caja("hierro", p(l + s * 0.75, a, z + 0.45), m(0.022, 0.022, 0.9))
            self.c.caja("hierro", p(l + s * 0.75, 0.34, z + 0.92), m(0.03, 0.7, 0.03))
        self.c.caja("hierro", p(l, 0.68, z + 0.92), m(1.54, 0.035, 0.035))
        luz = self.rng.random() < 0.35
        self.c.caja("luz" if luz else "ventana", p(l, 0.015, z + 1.05), m(0.8, 0.03, 2.1))
        self.c.caja("madera", p(l, 0.04, z + 1.05), m(0.06, 0.03, 2.1))
        for h in (0.55, 1.1, 1.6):
            self.c.caja("madera", p(l, 0.04, z + h), m(0.8, 0.03, 0.04))
        for s in (-1, 1):
            self.c.caja("cornisa", p(l + s * 0.46, 0.05, z + 1.05), m(0.12, 0.1, 2.2))
            self.c.caja(pintura, p(l + s * 0.74, 0.05, z + 1.05), m(0.4, 0.04, 2.05))
        self.c.caja("cornisa", p(l, 0.1, z + 2.24), m(1.3, 0.22, 0.16))

    def fachada(self, ox, oy, nx, ny, largo, alto, altos, estilo, pintura, puerta=True, fina=True):
        """Pared a la calle, desde (ox, oy) hacia +x o +y: zócalo, molduras y vanos a compás."""
        r = self.rng
        p, m = self.marco(ox, oy, nx, ny)
        self.c.caja("zocalo", p(largo / 2, 0.02, 0.35), m(largo, 0.05, 0.7))
        tope = alto + (3.3 if altos else 0.0)
        self.c.caja("cornisa", p(largo / 2, 0.08, tope - 0.03), m(largo + 0.06, 0.2, 0.13))
        self.c.caja("cornisa", p(largo / 2, 0.13, tope + 0.08), m(largo + 0.12, 0.3, 0.1))
        if fina:
            self.c.caja("cornisa", p(largo / 2, 0.04, tope - 0.45), m(largo, 0.09, 0.07))
        if altos:
            self.c.caja("cornisa", p(largo / 2, 0.09, alto + 0.05), m(largo + 0.06, 0.2, 0.16))
        n = max(1, int(largo / 2.15))
        paso = largo / n
        cual = r.randrange(n) if puerta else -1
        for k in range(n):
            l = (k + 0.5) * paso
            if k == cual:
                self.puerta_vecina(p, m, l, pintura)
            elif r.random() < 0.9:
                self.vano(p, m, l, 1.9, 1.45, 0.86, estilo, pintura)
            if altos:
                if fina and (k == cual or (n > 2 and k % 2 == 0)):
                    self.balcon(p, m, l, alto + 0.16, pintura)
                else:
                    self.vano(p, m, l, alto + 1.55, 1.3, 0.8, "postigos", pintura)
        # pilastras en las puntas de las casas buenas
        if fina and (altos or r.random() < 0.35):
            for l in (0.16, largo - 0.16):
                self.c.caja("cornisa", p(l, 0.05, tope / 2), m(0.32, 0.1, tope))
        if fina and r.random() < 0.6:                 # caño de madera que escupe la lluvia
            l = r.uniform(0.8, largo - 0.8)
            self.c.caja("madera", p(l, 0.42, tope - 0.22), m(0.12, 0.8, 0.09))

    def vereda_vecina(self, ox, oy, nx, ny, largo):
        p, m = self.marco(ox, oy, nx, ny)
        self.c.caja("vereda", p(largo / 2, 0.45, 0.02), m(largo, 0.9, 0.09))
        self.c.caja("piedra", p(largo / 2, 0.96, 0.03), m(largo, 0.14, 0.11))
        l = 1.0
        while l < largo - 0.4:
            q = p(l, 0.96, 0)
            if not (0 < q[0] < self.ancho and 0 < -q[1] < self.alto):      # en la zona de juego no van: estorban el paso
                self.c.cilindro("madera", (q[0], q[1], 0.48), 0.075, 1.0, lados=6)
            l += self.rng.uniform(2.6, 3.4)

    # ------------------------------------------------------------------ techos
    def techo_plano(self, x0, x1, y0, y1, z, pared, vida=True):
        """Azotea de baldosas con pretil, y lo que la gente deja arriba. (y0 < y1 en Blender)"""
        r = self.rng
        k = r.uniform(0.86, 1.04)
        self.c.quad("azotea", [(x0, y0, z + 0.01), (x1, y0, z + 0.01), (x1, y1, z + 0.01), (x0, y1, z + 0.01)], [(k, k, k, 1.0)] * 4)
        h = r.uniform(0.42, 0.62)
        balaustres = r.random() < 0.22
        for (cx, cy, lx, ly) in (((x0 + x1) / 2, y0 + 0.08, x1 - x0, 0.16), ((x0 + x1) / 2, y1 - 0.08, x1 - x0, 0.16),
                                 (x0 + 0.08, (y0 + y1) / 2, 0.16, y1 - y0), (x1 - 0.08, (y0 + y1) / 2, 0.16, y1 - y0)):
            if balaustres and lx > ly:
                n = max(2, int(lx / 0.34))
                for i in range(n):
                    self.c.cilindro("cornisa", (cx - lx / 2 + (i + 0.5) * lx / n, cy, z + 0.26), 0.055, 0.46, lados=6)
                self.c.caja("cornisa", (cx, cy, z + 0.53), (lx, 0.2, 0.09))
                for s in (-1, 0, 1):
                    self.c.caja(pared, (cx + s * (lx / 2 - 0.14), cy, z + 0.33), (0.28, 0.24, 0.66))
            else:
                self.c.caja(pared, (cx, cy, z + h / 2), (lx, ly, h))
                self.c.caja("ladrillo", (cx, cy, z + h + 0.03), (lx + 0.04, ly + 0.05, 0.06))
        if not vida:
            return
        ancho, hondo = x1 - x0, y1 - y0
        cy = (y0 + y1) / 2
        suelto = lambda: (r.uniform(x0 + 0.7, x1 - 0.7), r.uniform(y0 + 0.7, y1 - 0.7))
        if r.random() < 0.65:
            x, y = suelto()
            self.chimenea_libre(x, y, z)
        if r.random() < 0.5:
            x, y = suelto()
            self.c.caja("cal", (x, y, z + 0.16), (1.0, 0.8, 0.32))
            self.c.caja("luz" if r.random() < 0.35 else "ventana", (x, y, z + 0.34), (0.82, 0.62, 0.04))
            for d in (-0.2, 0.2):
                self.c.caja("hierro", (x + d, y, z + 0.37), (0.03, 0.66, 0.03))
        if r.random() < 0.55 and ancho > 3.6:
            self.ropa_en(x0 + 0.6, x1 - 0.6, cy + r.uniform(-hondo * 0.3, hondo * 0.3), z)
        for _ in range(r.randint(0, 2)):
            x, y = suelto()
            for z0, z1, r0, r1 in ((0.0, 0.25, 0.17, 0.30), (0.25, 0.55, 0.30, 0.35), (0.55, 0.85, 0.35, 0.18), (0.85, 0.95, 0.18, 0.22)):
                self.c.cono("terracota", (x, y, z + (z0 + z1) / 2), r0, r1, z1 - z0, lados=10)

    def mirador(self, x, y, z, pared):
        """La torrecita desde donde se miraba llegar los barcos."""
        w, h = 2.3, 2.6
        self.c.caja(pared, (x, y, z + h / 2), (w, w, h))
        self.c.caja("cornisa", (x, y, z + h), (w + 0.32, w + 0.32, 0.14))
        self.c.caja(pared, (x, y, z + h + 0.25), (w, w, 0.4))
        self.c.caja("ladrillo", (x, y, z + h + 0.47), (w + 0.06, w + 0.06, 0.06))
        for nx, ny in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            p, m = self.marco(x + nx * w / 2, y + ny * w / 2, nx, ny)
            self.vano(p, m, 0, z + 1.35, 1.2, 0.75, "liso", "madera")

    def tejado_bueno(self, x0, x1, y0, y1, z, pared):
        """Techo a dos aguas con alero, canes de madera, cumbrera y lomos de teja."""
        sal, alto = 0.42, min(1.9, (y1 - y0) * 0.36)
        self.prisma("teja", x0 - 0.12, x1 + 0.12, y0 - sal, y1 + sal, z - 0.02, alto)
        for x in (x0, x1):
            s = 1 if x == x1 else -1
            self.prisma(pared, x - 0.07 + s * 0.06, x + 0.07 + s * 0.06, y0, y1, z - 0.05, alto - 0.16)
        ym = (y0 + y1) / 2
        n = max(3, int((x1 - x0) / 0.42))
        for i in range(n + 1):
            self.c.cilindro("teja", (x0 + (x1 - x0) * i / n, ym, z + alto - 0.03), 0.12, 0.36, lados=6, eje="x")
        for i in range(max(2, int((x1 - x0) / 0.7)) + 1):
            x = x0 + 0.1 + (x1 - x0 - 0.2) * i / max(2, int((x1 - x0) / 0.7))
            for y, s in ((y0, -1), (y1, 1)):
                self.c.caja("madera", (x, y + s * 0.2, z - 0.07), (0.09, 0.4, 0.1))
        if self.rng.random() < 0.6:
            self.chimenea_libre(self.rng.uniform(x0 + 0.8, x1 - 0.8), ym + (y1 - y0) * 0.22, z + alto * 0.25)

    # ------------------------------------------------------------------ patios
    def aljibe_vecino(self, x, y):
        self.c.cilindro("piedra", (x, y, 0.4), 0.52, 0.8, lados=12)
        self.c.cilindro("cornisa", (x, y, 0.83), 0.6, 0.08, lados=12)
        self.c.cilindro("agua", (x, y, 0.875), 0.42, 0.02, lados=12)
        for s in (-1, 1):
            self.c.cilindro("hierro", (x + s * 0.5, y, 1.45), 0.025, 1.3, lados=5)
        self.c.cilindro("hierro", (x, y, 2.08), 0.025, 1.0, lados=5, eje="x")
        self.c.cilindro("madera", (x, y, 1.9), 0.13, 0.08, lados=8, eje="x")

    def patio(self, x0, x1, y0, y1, principal):
        """Lo que queda entre casa y casa: patio de ladrillo con aljibe, o huerta con frutales y surcos."""
        r = self.rng
        if x1 - x0 < 1.6 or y1 - y0 < 1.6:
            return
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        if principal:
            self.c.quad("ladrillo", [(x0, y0, 0.02), (x1, y0, 0.02), (x1, y1, 0.02), (x0, y1, 0.02)], [(0.85, 0.85, 0.85, 1.0)] * 4)
            if y1 - y0 > 2.4:
                self.aljibe_vecino(cx, cy)
            for _ in range(3):
                self.f.copa("hojas_malvon", (r.choice((x0 + 0.35, x1 - 0.35)), r.uniform(y0 + 0.3, y1 - 0.3), 0.5), (0.3, 0.3, 0.3), 10, 0.34, 0.2)
        else:
            self.c.quad("barro", [(x0, y0, 0.02), (x1, y0, 0.02), (x1, y1, 0.02), (x0, y1, 0.02)], [(0.8, 0.8, 0.8, 1.0)] * 4)
            y = y0 + 0.5
            while y < y1 - 0.4:
                self.c.caja("barro", (cx, y, 0.06), (x1 - x0 - 0.8, 0.28, 0.12))
                x = x0 + 0.6
                while x < x1 - 0.5:
                    self.f.mata("pastito", (x, y, 0.08), r.uniform(0.2, 0.42))
                    x += r.uniform(0.35, 0.6)
                y += 0.75
        if r.random() < 0.75 and (x1 - x0) > 2.4:
            x, y, e = r.uniform(x0 + 0.9, x1 - 0.9), r.uniform(y0 + 0.8, y1 - 0.8), r.uniform(0.85, 1.25)
            self.c.cilindro("madera", (x, y, 1.1 * e), 0.09, 2.2 * e, lados=6)
            self.f.copa("hojas", (x, y, 2.7 * e), (1.15 * e, 1.15 * e, 0.95 * e), 60, 0.8, 0.5, abajo=-0.7)
        for _ in range(int((x1 - x0) * 1.5)):
            self.f.mata("pastito", (r.uniform(x0, x1), r.choice((y0 + 0.15, y1 - 0.15)), 0.02), r.uniform(0.2, 0.5))

    def tapia(self, x0, y0, x1, y1, alto=2.5):
        lx, ly = abs(x1 - x0) + 0.24, abs(y1 - y0) + 0.24
        self.c.caja("cal_sombra", ((x0 + x1) / 2, (y0 + y1) / 2, alto / 2), (lx, ly, alto))
        self.c.caja("ladrillo", ((x0 + x1) / 2, (y0 + y1) / 2, alto + 0.04), (lx + 0.1, ly + 0.1, 0.08))

    # ------------------------------------------------------------------ la manzana
    def manzana(self, x0, y0, x1, y1, fina=True):
        """Casas a las dos calles, con patios y huertas en el medio. (y crece hacia el sur, como en el mapa)"""
        r = self.rng
        hondo = min(4.8, (y1 - y0) * 0.42)
        fondo = []
        for norte in (True, False):
            ya, yb = (y0, y0 + hondo) if norte else (y1 - hondo, y1)
            by0, by1 = -yb, -ya
            frente, ny = (by1, 1) if norte else (by0, -1)
            atras = by0 if norte else by1
            x = x0
            cortes = [x0]
            anterior = None
            while x < x1 - 0.01:
                ancho = min(r.uniform(5.0, 8.6), x1 - x)
                if x1 - x - ancho < 4.0:
                    ancho = x1 - x
                    if ancho > 9.5:
                        ancho /= 2
                pared = r.choice([c for c in ("cal", "cal_ocre", "cal_rosa", "cal_celeste", "cal", "cal_ocre") if c != anterior])
                anterior = pared
                alto = ALTO + r.uniform(-0.35, 0.35)
                tipo = r.random()
                altos = tipo < 0.16
                tejas = not altos and tipo < 0.48
                estilo = r.choice(["reja", "reja", "postigos"])
                pintura = r.choice(PINTURAS)
                a, b = x, x + ancho
                tope = alto + (3.3 if altos else 0.0)
                self.c.caja(pared, ((a + b) / 2, (by0 + by1) / 2, tope / 2), (ancho, by1 - by0, tope))
                self.fachada(a, frente, 0, ny, ancho, alto, altos, estilo, pintura, True, fina)
                self.vereda_vecina(a, frente, 0, ny, ancho)
                self.fachada(a, atras, 0, -ny, ancho, alto, altos, "postigos", pintura, True, False)
                for borde, nx in ((a, -1), (b, 1)):          # la que da a la otra calle también tiene ventanas
                    if abs(borde - (x0 if nx < 0 else x1)) < 0.02:
                        self.fachada(borde, by0, nx, 0, by1 - by0, alto, altos, estilo, pintura, False, fina)
                if tejas:
                    self.tejado_bueno(a, b, by0, by1, tope, pared)
                else:
                    self.techo_plano(a, b, by0, by1, tope, pared, fina)
                    if fina and not altos and r.random() < 0.18 and ancho > 5.5:
                        self.mirador(a + 1.6 if r.random() < 0.5 else b - 1.6, atras + (1.3 if norte else -1.3), tope, pared)
                x = b
                cortes.append(x)
            fondo.append(cortes)
        # el corazón de la manzana
        m0, m1 = -(y1 - hondo), -(y0 + hondo)
        medio = (m0 + m1) / 2
        for x in (x0 + 0.12, x1 - 0.12):
            self.tapia(x, m0, x, m1, 2.7)
            nx = -1 if x < (x0 + x1) / 2 else 1
            self.c.caja("zocalo", (x + nx * 0.13, medio, 0.3), (0.03, m1 - m0, 0.6))
        if m1 - m0 > 4.5:
            self.tapia(x0 + 0.24, medio, x1 - 0.24, medio)
            franjas = ((fondo[0], medio + 0.12, m1), (fondo[1], m0, medio - 0.12))
        else:
            franjas = ((fondo[0], m0, m1),)
        for cortes, b0, b1 in franjas:
            for i in range(len(cortes) - 1):
                self.patio(cortes[i] + 0.24, cortes[i + 1] - 0.12, b0, b1, i % 2 == 0)
                if 0 < i:
                    self.tapia(cortes[i], b0, cortes[i], b1)
        for a, b, nx in ((x0, -y1, -1), (x1, -y1, 1)):
            self.vereda_vecina(a, b, nx, 0, y1 - y0)

    # ------------------------------------------------------------------ la iglesia
    def iglesia(self, x, y):
        """Iglesia con campanario: de ahí vienen las campanas que tapan el ruido."""
        cx, cy = x, -y
        c = self.c
        # nave con contrafuertes, ventanas altas y cornisa
        c.caja("cal", (cx, cy, 4.0), (5.6, 12.0, 8.0))
        c.caja("zocalo", (cx, cy, 0.45), (5.72, 12.1, 0.9))
        c.caja("cornisa", (cx, cy, 7.9), (6.0, 12.3, 0.26))
        c.caja("cornisa", (cx, cy, 7.5), (5.78, 12.1, 0.12))
        for s in (-1, 1):
            for k in range(4):
                yy = cy - 3.6 + k * 2.9
                if s > 0 and k == 0:
                    continue
                c.caja("cal", (cx + s * 3.05, yy, 2.9), (0.55, 0.6, 5.8))
                c.caja("ladrillo", (cx + s * 3.05, yy, 5.85), (0.66, 0.7, 0.1))
                if k < 3:
                    p, m = self.marco(cx + s * 2.8, yy + 1.45, s, 0)
                    c.caja("luz" if self.rng.random() < 0.5 else "ventana", p(0, 0.02, 5.6), m(0.8, 0.04, 1.6))
                    c.cilindro("ventana", p(0, 0.0, 6.4), 0.4, 0.09, lados=16, eje="x")
                    c.caja("cornisa", p(0, 0.08, 4.72), m(1.1, 0.2, 0.12))
                    for l in (-0.47, 0.47):
                        c.caja("cornisa", p(l, 0.05, 5.6), m(0.12, 0.1, 1.7))
        self.prisma("teja", cx - 3.15, cx + 3.15, cy - 5.4, cy + 6.2, 8.0, 2.1, eje_x=False)
        for k in range(28):
            c.cilindro("teja", (cx, cy - 5.3 + k * 0.42, 10.06), 0.12, 0.36, lados=6, eje="y")
        # fachada a la calle: dos cuerpos con pilastras, portal en arco y frontón
        fy = cy - 6.0
        c.caja("cal", (cx - 0.1, fy - 0.15, 4.5), (5.9, 0.5, 9.0))
        p, m = self.marco(cx - 0.1, fy - 0.4, 0, -1)
        for l in (-2.7, -1.45, 1.45):
            c.caja("cornisa", p(l, 0.08, 4.3), m(0.46, 0.2, 7.6))
            c.caja("cornisa", p(l, 0.12, 0.5), m(0.62, 0.3, 1.0))
            c.caja("cornisa", p(l, 0.12, 8.0), m(0.62, 0.3, 0.3))
        for h, a, g in ((4.9, 0.14, 0.22), (5.12, 0.2, 0.1), (8.3, 0.2, 0.3), (8.55, 0.28, 0.12)):
            c.caja("cornisa", p(0, a, h), m(6.1, a * 2, g))
        c.caja("madera", p(0, 0.03, 1.55), m(1.8, 0.08, 3.1))
        c.cilindro("madera", p(0, 0.0, 3.1), 0.9, 0.14, lados=24, eje="y")
        for s in (-1, 1):
            for h in (0.7, 1.7, 2.6):
                c.caja("madera_clara", p(s * 0.45, 0.09, h), m(0.62, 0.05, 0.72))
            c.caja("cornisa", p(s * 1.02, 0.1, 1.6), m(0.22, 0.24, 3.2))
        c.caja("ventana", p(0, 0.09, 1.6), m(0.04, 0.05, 3.2))
        for k in range(13):                                    # arco de dovelas
            t = math.pi * k / 12
            c.caja("cornisa", p(math.cos(t) * 1.02, 0.1, 3.1 + math.sin(t) * 1.02), m(0.27, 0.24, 0.27))
        c.caja("piedra", p(0, 0.5, 0.1), m(3.4, 1.2, 0.2))
        c.caja("piedra", p(0, 0.35, 0.27), m(2.8, 0.8, 0.16))
        c.cilindro("luz", p(0, 0.02, 6.6), 0.62, 0.1, lados=24, eje="y")      # óculo
        for k in range(16):
            t = 2 * math.pi * k / 16
            c.caja("cornisa", p(math.cos(t) * 0.72, 0.08, 6.6 + math.sin(t) * 0.72), m(0.3, 0.2, 0.3))
        for l in (-0.3, 0, 0.3):
            c.caja("hierro", p(l, 0.09, 6.6), m(0.04, 0.03, 1.1 if l == 0 else 0.95))
        for k in range(9):                                      # frontón escalonado con volutas
            w = 5.6 - k * 0.58
            c.caja("cal", p(0, -0.2, 8.75 + k * 0.2), m(w, 0.45, 0.22))
        c.caja("cornisa", p(0, -0.2, 10.5), m(1.2, 0.6, 0.14))
        c.caja("hierro", p(0, -0.2, 11.2), m(0.07, 0.07, 1.4))
        c.caja("hierro", p(0, -0.2, 11.45), m(0.7, 0.07, 0.07))
        for l in (-2.7, 2.6):
            q = p(l, -0.15, 9.2)
            c.caja("cornisa", (q[0], q[1], 8.85), (0.5, 0.5, 0.5))
            c.cono("cornisa", (q[0], q[1], 9.45), 0.22, 0.03, 0.75, lados=8)
        # campanario de tres cuerpos
        tx, ty = cx + 4.2, cy - 4.8
        for z0, z1, w in ((0.0, 8.8, 2.9), (8.8, 12.6, 2.6)):
            c.caja("cal", (tx, ty, (z0 + z1) / 2), (w, w, z1 - z0))
            c.caja("cornisa", (tx, ty, z1), (w + 0.5, w + 0.5, 0.22))
            c.caja("cornisa", (tx, ty, z1 - 0.3), (w + 0.2, w + 0.2, 0.12))
            for sx in (-1, 1):
                for sy in (-1, 1):
                    c.caja("cornisa", (tx + sx * (w / 2 - 0.14), ty + sy * (w / 2 - 0.14), (z0 + z1) / 2), (0.42, 0.42, z1 - z0))
        c.caja("zocalo", (tx, ty, 0.45), (3.1, 3.1, 0.9))
        for z in (3.4, 6.4, 10.7):
            for nx, ny in ((0, -1), (1, 0), (0, 1), (-1, 0)):
                w = 1.3 if z > 9 else 1.45
                q, mm = self.marco(tx + nx * w, ty + ny * w, nx, ny)
                c.caja("ventana", q(0, 0.02, z), mm(0.42, 0.05, 1.2))
                c.caja("cornisa", q(0, 0.06, z + 0.7), mm(0.75, 0.14, 0.12))
                c.caja("cornisa", q(0, 0.06, z - 0.68), mm(0.75, 0.14, 0.1))
        for sx in (-1, 1):                                     # el cuerpo de campanas, abierto a los cuatro vientos
            for sy in (-1, 1):
                c.caja("cal", (tx + sx * 0.92, ty + sy * 0.92, 14.1), (0.62, 0.62, 2.9))
        c.caja("cal", (tx, ty, 15.35), (2.46, 2.46, 0.6))
        for nx, ny in ((0, -1), (1, 0), (0, 1), (-1, 0)):
            c.caja("cal", (tx + nx * 1.1, ty + ny * 1.1, 13.0), (0.2 if nx else 1.3, 0.2 if ny else 1.3, 0.6))
        c.caja("madera", (tx, ty, 14.95), (1.9, 0.16, 0.16))
        c.cono("bronce", (tx, ty, 14.35), 0.52, 0.24, 0.85, lados=16)
        c.cilindro("bronce", (tx, ty, 13.9), 0.56, 0.08, lados=16)
        c.caja("cornisa", (tx, ty, 15.72), (2.95, 2.95, 0.2))
        for r0, r1, z0, z1 in ((1.3, 1.22, 15.8, 16.3), (1.22, 0.95, 16.3, 16.9), (0.95, 0.5, 16.9, 17.35), (0.5, 0.12, 17.35, 17.6)):
            c.cono("terracota", (tx, ty, (z0 + z1) / 2), r0, r1, z1 - z0, lados=16)
        c.cono("cornisa", (tx, ty, 17.85), 0.14, 0.05, 0.6, lados=8)
        c.caja("hierro", (tx, ty, 18.6), (0.06, 0.06, 1.1))
        c.caja("hierro", (tx, ty, 18.75), (0.55, 0.06, 0.06))
        # media naranja del crucero, con linterna
        dx, dy = cx, cy + 2.6
        c.cilindro("cal", (dx, dy, 10.0), 2.2, 1.9, lados=24)
        c.cilindro("cornisa", (dx, dy, 11.0), 2.4, 0.18, lados=24)
        for k in range(8):
            t = math.pi * k / 4
            c.caja("ventana", (dx + math.cos(t) * 2.18, dy + math.sin(t) * 2.18, 10.2), (0.14, 0.5, 0.95), rot_z=t)
        ant = 2.2
        for k in range(1, 7):
            t = math.pi / 2 * k / 7
            rr = 2.2 * math.cos(t)
            z0, z1 = 11.05 + 2.0 * math.sin(math.pi / 2 * (k - 1) / 7), 11.05 + 2.0 * math.sin(t)
            c.cono("terracota", (dx, dy, (z0 + z1) / 2), ant, rr, z1 - z0, lados=24)
            ant = rr
        c.cilindro("cal", (dx, dy, 13.35), 0.42, 0.9, lados=10)
        c.cono("terracota", (dx, dy, 14.05), 0.52, 0.05, 0.5, lados=10)
