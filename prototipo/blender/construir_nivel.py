"""Construye la geometría de un nivel a partir del archivo de misión.

Uso:
    blender -b --python blender/construir_nivel.py -- misiones/las_minas.txt assets/niveles/las_minas.glb

El archivo de misión es la única fuente de verdad: Godot lee el mismo texto para la
lógica del juego, así que el arte y la jugabilidad no pueden desincronizarse.
Convención: la celda (x, y) ocupa en Blender X=[x, x+1], Y=[-y-1, -y]. Al exportar a
glTF (Y arriba) queda en Godot como X=[x, x+1], Z=[y, y+1].
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import comun  # noqa: E402

ALTO = 4.0          # altura de muros y azoteas
PRETIL = 0.55       # altura del pretil de las azoteas
MUROS = set("#WDG")
MUEBLES = "kmualro"
RIO_X = 50.0       # donde empieza el agua
RIO_Z = -3.25      # nivel del río (debajo de la barranca)


def leer_mision(ruta):
    capas, entidades, actual = {}, [], None
    for linea in open(ruta, encoding="utf-8"):
        linea = linea.rstrip("\n")
        if linea.startswith("#") and actual != "superficie" and actual != "subsuelo":
            continue
        if linea.startswith("[") and linea.endswith("]"):
            actual = linea[1:-1]
            capas.setdefault(actual, [])
            continue
        if not linea.strip() or actual is None:
            continue
        if actual == "entidades":
            if not linea.startswith("#"):
                entidades.append(linea.split())
        else:
            capas[actual].append(linea)
    return capas, entidades


class Nivel:
    def __init__(self, capas, entidades):
        self.sup = capas["superficie"]
        self.az = capas["azotea"]
        self.alto = len(self.sup)
        self.ancho = len(self.sup[0])
        self.entidades = entidades
        self.rng = comun.azar(1806)
        self.c = comun.Constructor()

    def s(self, x, y):
        if 0 <= y < self.alto and 0 <= x < self.ancho:
            return self.sup[y][x]
        return "~"

    def techo(self, x, y):
        if 0 <= y < self.alto and 0 <= x < self.ancho:
            return self.az[y][x] in "=R"
        return False

    @staticmethod
    def centro(x, y, z=0.0):
        return (x + 0.5, -(y + 0.5), z)

    # ------------------------------------------------------------------ suelo
    def suelo(self):
        colores = {".": "barro", "c": "barro", "L": "barro", "P": "ladrillo", "A": "ladrillo",
                   "b": "ladrillo", "_": "baldosa", "T": "baldosa", "D": "baldosa", "G": "barro"}
        for ch in MUEBLES:
            colores[ch] = "baldosa"
        for y in range(self.alto):
            for x in range(self.ancho):
                ch = self.s(x, y)
                if ch in "#W":
                    continue
                mat = colores.get(ch, "barro")
                if ch == "D":
                    mat = "baldosa" if self.s(x, y + 1) == "_" or self.s(x, y - 1) == "_" else "barro"
                z = 0.0 if mat == "barro" else 0.03
                def tono(px, py):
                    n = (math.sin(px * 1.7 + py * 0.9) + math.sin(px * 0.6 - py * 1.3)) * 0.05
                    k = 0.92 + n + self.rng.uniform(-0.04, 0.04)
                    if mat == "ladrillo" and (int(px) + int(py)) % 2 == 0:
                        k *= 0.94
                    return (k, k, k, 1.0)
                esquinas = [(x, -y - 1, z), (x + 1, -y - 1, z), (x + 1, -y, z), (x, -y, z)]
                self.c.quad(mat, esquinas, [tono(p[0], p[1]) for p in esquinas])

    def tinte(self, x, y):
        """Cada casa de la cuadra de enfrente con su lechada: blanca, ocre, rosa o celeste."""
        if y < 15:
            return "cal"
        return ["cal_ocre", "cal", "cal_rosa", "cal_celeste"][min(max(x, 0) // 9, 3)]

    def pintura(self, y):
        return "verde_puerta" if y >= 15 else "madera"

    # ------------------------------------------------------------------ muros
    def muros(self):
        for y in range(self.alto):
            for x in range(self.ancho):
                ch = self.s(x, y)
                if ch not in MUROS:
                    continue
                cx, cy, _ = self.centro(x, y)
                if ch in "#W":
                    caras = {"+z"}
                    for nombre, (dx, dy) in {"+x": (1, 0), "-x": (-1, 0), "-y": (0, 1), "+y": (0, -1)}.items():
                        if self.s(x + dx, y + dy) not in "#W":
                            caras.add(nombre)
                    altura = ALTO + (0.0 if self.techo(x, y) else self.rng.uniform(-0.04, 0.04))
                    self.c.caja(self.tinte(x, y), (cx, cy, altura / 2), (1.0, 1.0, altura), caras=caras)
                    # zócalo oscuro al pie del muro, solo en las caras que dan afuera
                    for nombre, (dx, dy) in {"+x": (1, 0), "-x": (-1, 0), "-y": (0, 1), "+y": (0, -1)}.items():
                        if nombre in caras:
                            ox, oy = dx * 0.51, -dy * 0.51
                            sx = 0.02 if dx else 1.0
                            sy = 0.02 if dy else 1.0
                            self.c.caja("zocalo", (cx + ox, cy + oy, 0.3), (sx, sy, 0.6))
                    if ch == "W":
                        self.ventana(x, y, caras)
                elif ch == "D":
                    self.puerta(x, y)
                elif ch == "G":
                    self.porton(x, y)

    def orientacion(self, x, y):
        """True si el vano corre de este a oeste (muro horizontal en el mapa)."""
        return self.s(x - 1, y) in MUROS or self.s(x + 1, y) in MUROS

    def ventana(self, x, y, caras):
        cx, cy, _ = self.centro(x, y)
        for nombre in caras:
            if nombre == "+z":
                continue
            eje_x = nombre in ("+y", "-y")
            signo = 1 if nombre[0] == "+" else -1
            off = 0.52 * signo
            pos = (cx, cy + off, 2.0) if eje_x else (cx + off, cy, 2.0)
            medidas = (0.7, 0.03, 1.2) if eje_x else (0.03, 0.7, 1.2)
            encendida = self.rng.random() < (0.3 if y < 11 else 0.22)
            self.c.caja("luz" if encendida else "ventana", pos, medidas)
            # marco de madera y reja de hierro
            marco = (0.86, 0.05, 0.1) if eje_x else (0.05, 0.86, 0.1)
            for dz in (-0.65, 0.65):
                p = (pos[0], pos[1], 2.0 + dz)
                self.c.caja("madera", p, marco)
            # postigos abiertos contra la pared, pintados
            for lado in (-1, 1):
                if eje_x:
                    pp = (cx + lado * 0.62, cy + off * 1.06, 2.0)
                    mm = (0.36, 0.04, 1.25)
                else:
                    pp = (cx + off * 1.06, cy + lado * 0.62, 2.0)
                    mm = (0.04, 0.36, 1.25)
                self.c.caja(self.pintura(y), pp, mm)
            for i in range(5):
                t = -0.28 + i * 0.14
                p = (cx + t, cy + off * 1.05, 2.0) if eje_x else (cx + off * 1.05, cy + t, 2.0)
                self.c.cilindro("hierro", p, 0.015, 1.2, lados=5)
            barra = (0.7, 0.03, 0.03) if eje_x else (0.03, 0.7, 0.03)
            for dz in (-0.3, 0.3):
                p = (pos[0] + (0 if eje_x else off * 0.03), pos[1] + (off * 0.03 if eje_x else 0), 2.0 + dz)
                self.c.caja("hierro", p, barra)

    def puerta(self, x, y):
        cx, cy, _ = self.centro(x, y)
        horizontal = self.orientacion(x, y)
        dintel = 2.45
        self.c.caja(self.tinte(x, y), (cx, cy, (ALTO + dintel) / 2), (1.0, 1.0, ALTO - dintel))
        viga = (1.05, 1.02, 0.14)
        self.c.caja("madera", (cx, cy, dintel + 0.07), viga if horizontal else (viga[1], viga[0], viga[2]))
        # hoja de la puerta abierta contra la jamba
        if horizontal:
            self.c.caja(self.pintura(y), (cx - 0.42, cy - 0.3, dintel / 2), (0.07, 0.6, dintel - 0.05))
        else:
            self.c.caja(self.pintura(y), (cx - 0.3, cy - 0.42, dintel / 2), (0.6, 0.07, dintel - 0.05))

    def porton(self, x, y):
        cx, cy, _ = self.centro(x, y)
        dintel = 3.0
        self.c.caja("cal", (cx, cy, (ALTO + dintel) / 2), (1.0, 1.0, ALTO - dintel))
        self.c.caja("madera", (cx, cy, dintel + 0.09), (1.02, 1.1, 0.18))
        if self.s(x - 1, y) != "G":
            self.c.caja("madera", (cx - 0.45, cy - 0.45, dintel / 2), (0.08, 0.9, dintel - 0.05))
        if self.s(x + 1, y) != "G":
            self.c.caja("madera", (cx + 0.45, cy - 0.45, dintel / 2), (0.08, 0.9, dintel - 0.05))

    # ------------------------------------------------------------------ techos
    def techos(self):
        for y in range(self.alto):
            for x in range(self.ancho):
                if not self.techo(x, y):
                    continue
                cx, cy, _ = self.centro(x, y)
                if self.s(x, y) not in "#W":
                    self.c.caja("cal", (cx, cy, ALTO - 0.4), (1.0, 1.0, 0.8), caras={"-z"})
                k = 0.95 + self.rng.uniform(-0.05, 0.05)
                esquinas = [(x, -y - 1, ALTO + 0.01), (x + 1, -y - 1, ALTO + 0.01), (x + 1, -y, ALTO + 0.01), (x, -y, ALTO + 0.01)]
                self.c.quad("azotea", esquinas, [(k, k, k, 1.0)] * 4)
                # pretil en los bordes que dan al vacío
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if not self.techo(x + dx, y + dy):
                        px = cx + dx * 0.43
                        py = cy - dy * 0.43
                        medidas = (0.14, 1.0, PRETIL) if dx else (1.0, 0.14, PRETIL)
                        self.c.caja(self.tinte(x, y), (px, py, ALTO + PRETIL / 2), medidas)
                        self.c.caja("ladrillo", (px, py, ALTO + PRETIL + 0.03), (medidas[0] + 0.04, medidas[1] + 0.04, 0.06))
                # bajada de agua (gárgola) de madera hacia la calle, de vez en cuando
                if self.s(x, y + 1) == "." and self.rng.random() < 0.12:
                    self.c.caja("madera", (cx, cy - 0.75, ALTO - 0.15), (0.12, 0.6, 0.1))

    # ------------------------------------------------------------------ utilería
    def utileria(self):
        for y in range(self.alto):
            for x in range(self.ancho):
                ch = self.s(x, y)
                cx, cy, _ = self.centro(x, y)
                if ch == "A":
                    self.c.cilindro("cal", (cx, cy, 0.42), 0.46, 0.84, lados=14)
                    self.c.cilindro("agua", (cx, cy, 0.85), 0.36, 0.02, lados=14)
                    for dx in (-0.4, 0.4):
                        self.c.caja("madera", (cx + dx, cy, 1.25), (0.08, 0.08, 1.7))
                    self.c.caja("madera", (cx, cy, 2.1), (0.95, 0.1, 0.1))
                    self.c.cilindro("madera_clara", (cx, cy, 1.55), 0.12, 0.18, lados=8)
                elif ch == "b":
                    for i, (dx, dy) in enumerate(((-0.2, -0.18), (0.22, 0.16))):
                        self.c.cilindro("madera_clara", (cx + dx, cy + dy, 0.42), 0.3, 0.84, lados=12)
                        for dz in (0.15, 0.69):
                            self.c.cilindro("hierro", (cx + dx, cy + dy, dz), 0.31, 0.05, lados=12)
                elif ch == "c":
                    self.c.caja("madera_clara", (cx, cy, 0.75), (1.6, 0.9, 0.12))
                    for dy in (-0.42, 0.42):
                        self.c.caja("madera", (cx, cy + dy, 0.95), (1.6, 0.06, 0.4))
                    for dy in (-0.52, 0.52):
                        self.c.cilindro("madera", (cx, cy + dy, 0.6), 0.6, 0.08, lados=14, eje="y")
                    self.c.caja("madera", (cx + 1.3, cy, 0.6), (1.4, 0.08, 0.08))
                elif ch == "L":
                    self.c.cilindro("madera", (cx, cy, 1.4), 0.06, 2.8, lados=6)
                    self.c.caja("hierro", (cx, cy, 2.85), (0.3, 0.3, 0.06))
                    self.c.caja("luz", (cx, cy, 3.05), (0.22, 0.22, 0.34))
                    self.c.cono("hierro", (cx, cy, 3.3), 0.2, 0.02, 0.16, lados=4)
                elif ch == "T":
                    self.c.caja("madera", (cx, cy, 0.05), (0.9, 0.9, 0.06))
                    self.c.caja("hierro", (cx + 0.25, cy, 0.09), (0.08, 0.3, 0.03))

    def escaleras(self):
        for e in self.entidades:
            if e[0] != "escalera":
                continue
            x1, y1, x2, y2 = map(int, e[1:5])
            base = self.centro(x1, y1)
            tope = self.centro(x2, y2)
            dx, dy = tope[0] - base[0], tope[1] - base[1]
            ang = math.atan2(dy, dx)
            # la escalera se apoya contra el muro, entre el centro de la celda y la pared
            bx, by = base[0] + dx * 0.05, base[1] + dy * 0.05
            tx, ty = base[0] + dx * 0.48, base[1] + dy * 0.48
            largo = math.dist((bx, by, 0), (tx, ty, ALTO + 0.4))
            inclin = math.atan2(math.dist((bx, by), (tx, ty)), ALTO + 0.4)
            perp = (-math.sin(ang), math.cos(ang))
            for s in (-0.22, 0.22):
                mx = (bx + tx) / 2 + perp[0] * s
                my = (by + ty) / 2 + perp[1] * s
                rot = comun.Matrix.Rotation(ang, 4, "Z") @ comun.Matrix.Rotation(inclin, 4, "Y")
                self.c.cilindro("madera", (mx, my, (ALTO + 0.4) / 2), 0.035, largo, lados=6, rot=rot)
            for i in range(1, 12):
                t = i / 12
                px, py, pz = bx + (tx - bx) * t, by + (ty - by) * t, (ALTO + 0.4) * t
                rot = comun.Matrix.Rotation(ang + math.pi / 2, 4, "Z")
                self.c.cilindro("madera_clara", (px, py, pz), 0.025, 0.46, lados=5, eje="x", rot=rot)

    # ------------------------------------------------------------------ vecindario
    def entidades_de(self, tipo):
        return [e for e in self.entidades if e[0] == tipo]

    def canon(self, x, y):
        cx, cy, _ = self.centro(x, y)
        for dy in (-0.42, 0.42):
            self.c.cilindro("madera", (cx, cy + dy, 0.45), 0.45, 0.08, lados=14, eje="y")
        self.c.caja("madera", (cx - 0.3, cy, 0.5), (1.3, 0.55, 0.22))
        rot = comun.Matrix.Rotation(math.radians(90 - 8), 4, "Y")
        self.c.cilindro("bronce", (cx + 0.25, cy, 0.78), 0.16, 1.7, lados=12, rot=rot)
        for dx in (1.05, 1.18):
            self.c.cilindro("bronce", (cx + dx, cy, 0.8), 0.19, 0.06, lados=12, eje="x")
        for i, (dx, dy) in enumerate(((-0.9, 0.5), (-0.75, 0.68), (-0.9, 0.86))):
            self.c.cilindro("hierro", (cx + dx, cy + dy, 0.1), 0.1, 0.2, lados=8)

    def pabellon(self, x, y):
        """Tres fusiles apoyados formando una pirámide, como en los cuarteles."""
        cx, cy, _ = self.centro(x, y)
        for k in range(3):
            a = k * 2 * math.pi / 3
            rot = comun.Matrix.Rotation(a, 4, "Z") @ comun.Matrix.Rotation(math.radians(18), 4, "Y")
            px, py = cx + math.cos(a) * 0.2, cy + math.sin(a) * 0.2
            self.c.cilindro("madera", (px, py, 0.7), 0.025, 1.45, lados=5, rot=rot)

    def garita(self, x, y):
        cx, cy, _ = self.centro(x, y)
        self.c.caja("cal", (cx, cy + 0.0, 1.15), (0.9, 0.9, 2.3), caras={"+x", "-x", "+y", "+z"})
        self.c.caja("madera", (cx, cy, 2.36), (1.05, 1.05, 0.1))
        self.c.cono("hierro", (cx, cy, 2.6), 0.7, 0.05, 0.4, lados=4)
        self.c.caja("casaca", (cx, cy - 0.46, 1.9), (0.9, 0.02, 0.18))

    def parra(self, x0, y0, x1, y1):
        """Parral sobre el patio: postes, alambres y matas de hojas."""
        alto = 2.4
        for x, y in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
            cx, cy, _ = self.centro(x, y)
            self.c.cilindro("madera", (cx, cy, alto / 2), 0.05, alto, lados=6)
        for y in range(y0, y1 + 1):
            cx0, cy, _ = self.centro(x0, y)
            cx1, _, _ = self.centro(x1, y)
            self.c.caja("madera", ((cx0 + cx1) / 2, cy, alto), (cx1 - cx0, 0.04, 0.04))
            for x in range(x0, x1 + 1):
                if self.rng.random() < 0.75:
                    cx, cy2, _ = self.centro(x, y)
                    r = self.rng.uniform(0.35, 0.55)
                    self.c.cilindro("hoja", (cx + self.rng.uniform(-0.2, 0.2), cy2, alto + 0.08), r, 0.16, lados=7)
        cx, cy, _ = self.centro(x0, y1)
        self.c.cilindro("madera", (cx + 0.15, cy, alto / 2), 0.09, alto, lados=6)   # el tronco de la parra

    def ropa(self, x0, y, x1):
        alto = 2.0
        a, cy, _ = self.centro(x0, y)
        b, _, _ = self.centro(x1, y)
        self.c.cilindro("madera", (a, cy, alto / 2), 0.035, alto, lados=5)
        self.c.cilindro("madera", (b, cy, alto / 2), 0.035, alto, lados=5)
        self.c.caja("tela_1", ((a + b) / 2, cy, alto - 0.02), (b - a, 0.012, 0.012))
        x = a + 0.4
        while x < b - 0.5:
            ancho = self.rng.uniform(0.4, 0.8)
            largo = self.rng.uniform(0.5, 0.95)
            tela = self.rng.choice(["tela_1", "tela_2", "tela_3", "blanco"])
            self.c.caja(tela, (x + ancho / 2, cy, alto - largo / 2), (ancho, 0.02, largo))
            x += ancho + self.rng.uniform(0.15, 0.4)

    def maceta(self, cx, cy):
        r = self.rng.uniform(0.14, 0.22)
        self.c.cono("terracota", (cx, cy, 0.15), r * 0.8, r, 0.3, lados=9)
        self.c.cilindro("hoja", (cx, cy, 0.42), r * 1.4, 0.3, lados=7)

    def tinaja(self, cx, cy):
        self.c.cilindro("terracota", (cx, cy, 0.45), 0.32, 0.9, lados=12)
        self.c.cilindro("terracota", (cx, cy, 0.95), 0.2, 0.1, lados=12)

    def lena(self, cx, cy):
        for fila in range(3):
            for k in range(4 - fila):
                self.c.cilindro("madera", (cx + (k - (3 - fila) / 2) * 0.17, cy, 0.09 + fila * 0.15), 0.075, 0.8,
                                lados=6, eje="y")

    def cucha(self, x, y):
        cx, cy, _ = self.centro(x, y)
        cx, cy = cx - 0.35, cy + 0.35
        self.c.caja("madera_clara", (cx, cy, 0.3), (0.6, 0.7, 0.6))
        for s in (-1, 1):
            rot = comun.Matrix.Rotation(math.radians(38 * s), 4, "X")
            self.c.caja("madera", (cx, cy + s * 0.18, 0.72), (0.66, 0.46, 0.04), rot_z=0)
        self.c.caja("ventana", (cx + 0.31, cy, 0.25), (0.02, 0.3, 0.36))

    def chimenea(self, x, y):
        cx, cy, _ = self.centro(x, y)
        cx, cy = cx + 0.25, cy + 0.25
        self.c.caja("cal", (cx, cy, ALTO + 0.55), (0.45, 0.45, 1.1))
        self.c.caja("ladrillo", (cx, cy, ALTO + 1.13), (0.55, 0.55, 0.08))
        self.c.caja("ventana", (cx, cy, ALTO + 1.18), (0.3, 0.3, 0.04))

    def carro_agua(self, x, y):
        """El carro del aguatero: una pipa acostada sobre dos ruedas grandes."""
        cx, cy, _ = self.centro(x, y)
        for dy in (-0.55, 0.55):
            self.c.cilindro("madera", (cx, cy + dy, 0.75), 0.75, 0.08, lados=16, eje="y")
            self.c.cilindro("hierro", (cx, cy + dy, 0.75), 0.12, 0.12, lados=8, eje="y")
        self.c.cilindro("madera_clara", (cx, cy, 1.15), 0.48, 1.25, lados=14, eje="x")
        for dx in (-0.45, 0.0, 0.45):
            self.c.cilindro("hierro", (cx + dx, cy, 1.15), 0.5, 0.05, lados=14, eje="x")
        for dy in (-0.35, 0.35):
            self.c.caja("madera", (cx + 1.2, cy + dy, 0.85), (1.6, 0.07, 0.07))
        self.c.cilindro("cuero", (cx - 0.6, cy, 0.95), 0.08, 0.6, lados=6)

    def vecindario(self):
        # cuartel: cañón, pabellones de armas y garita junto al portón
        self.canon(22, 6)
        for x in (9, 12, 27):
            self.pabellon(x, 6)
        self.garita(20, 11)
        # patios de las casas
        self.parra(1, 21, 6, 23)
        self.ropa(9, 22, 15)
        self.lena(self.centro(33, 24)[0], self.centro(33, 24)[1])
        self.tinaja(*self.centro(27, 21)[:2])
        self.tinaja(*self.centro(24, 24)[:2])
        for e in self.entidades_de("perro"):
            self.cucha(int(e[1]), int(e[2]))
        for e in self.entidades_de("chimenea"):
            self.chimenea(int(e[1]), int(e[2]))
        # macetas contra las paredes de los patios
        for y in range(21, 25):
            for x in range(self.ancho):
                if self.s(x, y) == "P" and self.rng.random() < 0.16:
                    junto = [(dx, dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if self.s(x + dx, y + dy) == "#"]
                    if junto:
                        dx, dy = junto[0]
                        cx, cy, _ = self.centro(x, y)
                        self.maceta(cx + dx * 0.32, cy - dy * 0.32)
        # carro de aguatero en la carreta suelta de la calle
        for y in range(self.alto):
            for x in range(self.ancho):
                if self.s(x, y) == "c" and "c" not in (self.s(x - 1, y), self.s(x + 1, y)):
                    self.carro_agua(x, y)

    # ------------------------------------------------------------------ muebles
    def muebles(self):
        hechos = set()
        for y in range(self.alto):
            for x in range(self.ancho):
                ch = self.s(x, y)
                if ch not in MUEBLES or (x, y) in hechos:
                    continue
                # tramo de celdas iguales (una cama o una mesa ocupan dos)
                celdas = [(x, y)]
                if ch != "u":
                    if self.s(x + 1, y) == ch:
                        k = x + 1
                        while self.s(k, y) == ch:
                            celdas.append((k, y))
                            k += 1
                    elif self.s(x, y + 1) == ch:
                        k = y + 1
                        while self.s(x, k) == ch:
                            celdas.append((x, k))
                            k += 1
                if ch in "kl" and len(celdas) > 2:
                    celdas = celdas[:2]
                hechos.update(celdas)
                xs = [c[0] for c in celdas]
                ys = [c[1] for c in celdas]
                cx = (min(xs) + max(xs) + 1) / 2
                cy = -(min(ys) + max(ys) + 1) / 2
                a_lo_x = len(set(xs)) > 1
                largo = len(celdas)
                # hacia dónde está la pared más cercana (para apoyar el mueble)
                pared = (0, 0)
                for dx, dy in ((0, -1), (0, 1), (-1, 0), (1, 0)):
                    if all(self.s(c[0] + dx, c[1] + dy) in "#W" for c in celdas):
                        pared = (dx, dy)
                        break
                {"k": self.cama, "m": self.mesa, "u": self.baul, "a": self.aparador,
                 "l": self.litera, "r": self.armero, "o": self.mostrador}[ch](cx, cy, a_lo_x, largo, pared)

    def cama(self, cx, cy, a_lo_x, largo, pared):
        L, A = (1.9, 0.95) if a_lo_x else (0.95, 1.9)
        self.c.caja("madera", (cx, cy, 0.25), (L, A, 0.12))
        for sx in (-1, 1):
            for sy in (-1, 1):
                self.c.caja("madera", (cx + sx * (L / 2 - 0.05), cy + sy * (A / 2 - 0.05), 0.25), (0.08, 0.08, 0.5))
        self.c.caja("tela_1", (cx, cy, 0.38), (L - 0.08, A - 0.08, 0.16))
        manta = (L * 0.6, A - 0.02, 0.06) if a_lo_x else (L - 0.02, A * 0.6, 0.06)
        ox, oy = (L * 0.18, 0) if a_lo_x else (0, -A * 0.18)
        self.c.caja(self.rng.choice(["tela_3", "poncho", "tela_2"]), (cx + ox, cy + oy, 0.48), manta)
        px, py = (-L / 2 + 0.25, 0) if a_lo_x else (0, A / 2 - 0.25)
        self.c.caja("blanco", (cx + px, cy + py, 0.5), (0.3 if a_lo_x else 0.6, 0.6 if a_lo_x else 0.3, 0.1))
        hx, hy = (-L / 2, 0) if a_lo_x else (0, A / 2)
        self.c.caja("madera", (cx + hx, cy + hy, 0.55), (0.06 if a_lo_x else A, A if a_lo_x else 0.06, 1.1))

    def silla(self, x, y, ang):
        self.c.caja("madera", (x, y, 0.45), (0.42, 0.42, 0.05), rot_z=ang)
        for sx in (-1, 1):
            for sy in (-1, 1):
                self.c.caja("madera", (x + sx * 0.17, y + sy * 0.17, 0.22), (0.04, 0.04, 0.45))
        # respaldo del lado opuesto a la mesa
        bx, by = math.cos(ang) * 0.2, math.sin(ang) * 0.2
        self.c.caja("madera", (x + bx, y + by, 0.75), (0.04, 0.42, 0.6), rot_z=ang)

    def vela(self, x, y, z):
        self.c.cilindro("bronce", (x, y, z + 0.03), 0.06, 0.06, lados=8)
        self.c.cilindro("blanco", (x, y, z + 0.14), 0.025, 0.18, lados=6)
        self.c.cono("luz", (x, y, z + 0.27), 0.03, 0.0, 0.08, lados=5)

    def mesa(self, cx, cy, a_lo_x, largo, pared):
        L, A = (1.5, 0.8) if a_lo_x else (0.8, 1.5)
        self.c.caja("madera_clara", (cx, cy, 0.76), (L, A, 0.06))
        for sx in (-1, 1):
            for sy in (-1, 1):
                self.c.caja("madera", (cx + sx * (L / 2 - 0.07), cy + sy * (A / 2 - 0.07), 0.37), (0.07, 0.07, 0.74))
        if a_lo_x:
            for dx in (-0.4, 0.4):
                self.silla(cx + dx, cy + 0.65, math.pi / 2)
            self.silla(cx + L / 2 + 0.35, cy, 0.0)
        else:
            for dy in (-0.4, 0.4):
                self.silla(cx + 0.65, cy + dy, 0.0)
            self.silla(cx, cy - A / 2 - 0.35, -math.pi / 2)
        self.vela(cx, cy, 0.79)
        self.c.cilindro("terracota", (cx + 0.3, cy + 0.1, 0.9), 0.08, 0.22, lados=8)
        self.c.cilindro("blanco", (cx - 0.3, cy - 0.1, 0.8), 0.13, 0.02, lados=10)
        self.c.cilindro("hierro", (cx - 0.1, cy + 0.2, 0.84), 0.07, 0.1, lados=8)   # el mate de calabaza y bombilla
        self.c.cilindro("bronce", (cx - 0.08, cy + 0.2, 0.93), 0.008, 0.12, lados=4)

    def baul(self, cx, cy, a_lo_x, largo, pared):
        self.c.caja("cuero", (cx, cy, 0.25), (0.85, 0.5, 0.5))
        self.c.cilindro("cuero", (cx, cy, 0.5), 0.25, 0.85, lados=8, eje="x")
        for dx in (-0.3, 0.3):
            self.c.caja("hierro", (cx + dx, cy, 0.3), (0.05, 0.52, 0.52))

    def aparador(self, cx, cy, a_lo_x, largo, pared):
        dx, dy = pared
        x, y = cx + dx * 0.25, cy - dy * 0.25
        horiz = dy != 0 or pared == (0, 0)
        self.c.caja("madera", (x, y, 0.9), (1.0 if horiz else 0.45, 0.45 if horiz else 1.0, 1.8))
        for k in range(3):
            ox = -0.3 + k * 0.3
            px, py = (x + ox, y - dy * 0.2) if horiz else (x - dx * 0.2, y + ox)
            self.c.cilindro("blanco", (px, py, 1.55), 0.12, 0.25, lados=10, eje="y" if horiz else "x")
        self.vela(x, y, 1.8)

    def litera(self, cx, cy, a_lo_x, largo, pared):
        L, A = (1.9, 0.9) if a_lo_x else (0.9, 1.9)
        for sx in (-1, 1):
            for sy in (-1, 1):
                self.c.caja("madera", (cx + sx * (L / 2 - 0.05), cy + sy * (A / 2 - 0.05), 0.9), (0.08, 0.08, 1.8))
        for z in (0.35, 1.3):
            self.c.caja("madera", (cx, cy, z), (L, A, 0.08))
            self.c.caja("paja", (cx, cy, z + 0.1), (L - 0.1, A - 0.1, 0.12))
            self.c.caja("tela_2", (cx + (0.2 if a_lo_x else 0), cy + (0 if a_lo_x else -0.2), z + 0.18),
                        (L * 0.6 if a_lo_x else A - 0.1, A - 0.1 if a_lo_x else L * 0.6, 0.05))
        # mochila y chacó colgados
        self.c.caja("blanco", (cx - L / 2 + 0.3, cy, 1.75), (0.3, 0.2, 0.3))
        self.c.cilindro("negro", (cx + L / 2 - 0.3, cy, 1.8), 0.13, 0.2, lados=8)

    def armero(self, cx, cy, a_lo_x, largo, pared):
        self.c.caja("madera", (cx, cy, 0.15), (0.9, 0.5, 0.1))
        self.c.caja("madera", (cx, cy, 1.2), (0.9, 0.1, 0.06))
        for k in range(5):
            x = cx - 0.36 + k * 0.18
            self.c.cilindro("madera", (x, cy, 0.8), 0.022, 1.3, lados=5)
            self.c.cilindro("hierro", (x, cy, 1.62), 0.012, 0.35, lados=4)

    def mostrador(self, cx, cy, a_lo_x, largo, pared):
        L = float(largo) if a_lo_x else 0.8
        A = 0.8 if a_lo_x else float(largo)
        self.c.caja("madera", (cx, cy, 0.5), (L, A, 1.0))
        self.c.caja("madera_clara", (cx, cy, 1.02), (L + 0.1, A + 0.1, 0.05))
        # la reja de la pulpería entre el pulpero y los parroquianos
        for k in range(int(largo * 6)):
            t = -0.5 * largo + (k + 0.5) / 6
            p = (cx + t, cy - 0.38) if a_lo_x else (cx + 0.38, cy + t)
            self.c.cilindro("hierro", (p[0], p[1], 1.65), 0.012, 1.2, lados=4)
        self.c.caja("hierro", (cx, cy - 0.38, 2.26), (L, 0.04, 0.04)) if a_lo_x else None
        for k in range(int(largo * 2)):
            t = -0.5 * largo + (k + 0.5) / 2
            p = (cx + t, cy + 0.1) if a_lo_x else (cx, cy + t)
            col = self.rng.choice(["verde_puerta", "ventana", "terracota"])
            self.c.cilindro(col, (p[0], p[1], 1.17), 0.05, 0.25, lados=6)
        # damajuanas y barriles detrás
        for k in range(int(largo)):
            t = -0.5 * largo + k + 0.5
            p = (cx + t, cy + 0.75) if a_lo_x else (cx + 0.75, cy + t)
            self.c.cilindro("madera_clara", (p[0], p[1], 0.35), 0.26, 0.7, lados=10)
        self.vela(cx, cy, 1.05)

    # ------------------------------------------------------------------ ciudad alrededor
    def prisma(self, mat, x0, x1, y0, y1, z0, h, eje_x=True):
        """Prisma triangular cerrado (techo a dos aguas), cumbrera a lo largo de X o de Y."""
        bm = self.c.bm(mat)
        if eje_x:
            ym = (y0 + y1) / 2
            p = [(x0, y0, z0), (x0, y1, z0), (x0, ym, z0 + h), (x1, y0, z0), (x1, y1, z0), (x1, ym, z0 + h)]
        else:
            xm = (x0 + x1) / 2
            p = [(x0, y0, z0), (x1, y0, z0), (xm, y0, z0 + h), (x0, y1, z0), (x1, y1, z0), (xm, y1, z0 + h)]
        v = [bm.verts.new(q) for q in p]
        for cara in ((0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)):
            bm.faces.new([v[i] for i in cara])

    def tejado(self, x0, x1, ya, yb, alto, pared):
        sal = 0.35   # alero
        self.prisma("teja", x0 - 0.05, x1 + 0.05, -yb - sal, -ya + sal, alto - 0.05, 1.7)
        # hastiales (las paredes triangulares de las puntas)
        self.prisma(pared, x0 + 0.02, x0 + 0.12, -yb, -ya, alto - 0.05, 1.6)
        self.prisma(pared, x1 - 0.12, x1 - 0.02, -yb, -ya, alto - 0.05, 1.6)
        self.c.caja("teja", ((x0 + x1) / 2, -(ya + yb) / 2, alto + 1.68), (x1 - x0 + 0.1, 0.22, 0.12))

    def chimenea_libre(self, cx, cy, alto):
        self.c.caja("cal", (cx, cy, alto + 0.55), (0.45, 0.45, 1.1))
        self.c.caja("ladrillo", (cx, cy, alto + 1.13), (0.55, 0.55, 0.08))

    def manzana(self, x0, y0, x1, y1):
        """Una manzana de fondo: casas bajas de azotea, alguna con altos, puertas y ventanas."""
        x = x0
        while x < x1:
            ancho = min(self.rng.randint(4, 8), x1 - x)
            alto = ALTO + self.rng.uniform(-0.4, 0.4)
            if self.rng.random() < 0.15:
                alto += 3.0
            for (ya, yb) in ((y0, y0 + 5), (y1 - 5, y1)):
                cx, cy = x + ancho / 2, -(ya + yb) / 2
                pared = self.rng.choice(["cal", "cal", "cal_ocre", "cal_rosa", "cal_celeste", "cal_ocre"])
                self.c.caja(pared, (cx, cy, alto / 2), (ancho, yb - ya, alto))
                if self.rng.random() < 0.38 and alto < ALTO + 2:
                    # techo de tejas a dos aguas (las casas más viejas y las de los pudientes)
                    self.tejado(x, x + ancho, ya, yb, alto, pared)
                else:
                    self.c.caja(pared, (cx, cy - (yb - ya) / 2 + 0.07, alto + 0.25), (ancho, 0.14, 0.5))
                    self.c.caja(pared, (cx, cy + (yb - ya) / 2 - 0.07, alto + 0.25), (ancho, 0.14, 0.5))
                    self.c.quad("azotea", [(x, -yb, alto + 0.01), (x + ancho, -yb, alto + 0.01),
                                           (x + ancho, -ya, alto + 0.01), (x, -ya, alto + 0.01)])
                    if self.rng.random() < 0.35:
                        self.chimenea_libre(x + self.rng.uniform(0.8, ancho - 0.8), -(ya + yb) / 2 + self.rng.uniform(-1.5, 1.5), alto)
                for fy, sig in ((-ya, 1), (-yb, -1)):
                    px = x + 1.2
                    while px < x + ancho - 0.8:
                        mat = self.rng.choice(["madera", "verde_puerta"]) if self.rng.random() < 0.25 else ("luz" if self.rng.random() < 0.2 else "ventana")
                        h = 2.2 if mat in ("madera", "verde_puerta") else 1.1
                        z = h / 2 if mat in ("madera", "verde_puerta") else 1.9
                        self.c.caja(mat, (px, fy + sig * 0.02, z), (0.75, 0.04, h))
                        if alto > ALTO + 2:
                            self.c.caja("luz" if self.rng.random() < 0.3 else "ventana", (px, fy + sig * 0.02, 5.0), (0.6, 0.04, 1.0))
                        px += self.rng.uniform(1.8, 2.6)
                    self.c.caja("zocalo", (x + ancho / 2, fy + sig * 0.03, 0.3), (ancho, 0.04, 0.6))
            x += ancho
        # tapa del centro de la manzana (huertas y patios que no se ven)
        self.c.quad("hoja", [(x0, -(y1 - 5), 0.02), (x1, -(y1 - 5), 0.02), (x1, -(y0 + 5), 0.02), (x0, -(y0 + 5), 0.02)])

    def iglesia(self, x, y):
        """Iglesia con campanario: de ahí vienen las campanas que tapan el ruido."""
        cx, cy = x, -y
        self.c.caja("cal", (cx, cy, 4.5), (6.0, 12.0, 9.0))
        self.c.caja("cal", (cx + 3.5, cy - 5.5, 8.0), (3.0, 3.0, 16.0))
        self.c.caja("cal", (cx + 3.5, cy - 5.5, 16.6), (3.4, 3.4, 0.4))
        for dx, dy in ((0, 1.51), (0, -1.51), (1.51, 0), (-1.51, 0)):
            self.c.caja("ventana", (cx + 3.5 + dx, cy - 5.5 + dy, 14.3), (1.0 if dy else 0.02, 0.02 if dy else 1.0, 2.0))
        self.c.cilindro("bronce", (cx + 3.5, cy - 5.5, 14.0), 0.5, 0.9, lados=10)
        self.c.cono("azotea", (cx + 3.5, cy - 5.5, 17.7), 1.7, 0.1, 1.8, lados=8)
        self.c.cilindro("hierro", (cx + 3.5, cy - 5.5, 19.0), 0.04, 1.0, lados=4)
        self.c.cilindro("cal", (cx, cy + 2.5, 9.6), 2.6, 1.2, lados=16)
        self.c.cono("azotea", (cx, cy + 2.5, 11.2), 2.6, 0.4, 2.0, lados=16)
        self.c.caja("madera", (cx, cy - 6.02, 1.8), (1.6, 0.04, 3.6))
        self.prisma("teja", cx - 3.3, cx + 3.3, cy - 6.1, cy + 6.1, 9.0, 2.4, eje_x=False)

    def ciudad(self):
        x0, y0, x1, y1 = -18, -44, 44, self.alto + 18
        self.c.quad("barro", [(x0, -y1, -0.03), (x1, -y1, -0.03), (x1, -y0, -0.03), (x0, -y0, -0.03)])
        manzanas = [
            (-15, -17, 0, -4), (4, -17, 32, -4),
            (-15, 0, 0, 11),
            (-15, 15, 0, 26),
            (-15, 30, 0, 44), (4, 30, 32, 44),
        ]
        for m in manzanas:
            if m == (4, -17, 32, -4):
                self.manzana(4, -17, 12, -4)
                self.manzana(23, -17, 32, -4)
                self.iglesia(17.5, -10.5)
            else:
                self.manzana(*m)
        self.rio()

    # ------------------------------------------------------------------ el río
    def arbol(self, cx, cy, z=0.0, escala=1.0):
        """Ombú o sauce de la Alameda: tronco grueso y copa de matas."""
        self.c.cilindro("madera", (cx, cy, z + 1.3 * escala), 0.28 * escala, 2.6 * escala, lados=7)
        for k in range(5):
            a = k * 1.3 + self.rng.uniform(0, 0.6)
            r = self.rng.uniform(0.6, 1.0) * escala
            ox, oy = math.cos(a) * 0.9 * escala, math.sin(a) * 0.9 * escala
            self.c.cono("hoja", (cx + ox, cy + oy, z + 3.0 * escala + self.rng.uniform(-0.3, 0.4)), r * 1.5, r * 0.6, r * 1.3, lados=7)
        self.c.cono("hoja", (cx, cy, z + 3.6 * escala), 1.4 * escala, 0.4 * escala, 1.6 * escala, lados=8)

    def buey(self, cx, cy, z, ang, pelo):
        rot = ang
        dx, dy = math.cos(rot), math.sin(rot)
        self.c.caja(pelo, (cx, cy, z + 1.0), (1.9, 0.75, 0.8), rot_z=rot)
        self.c.caja(pelo, (cx + dx * 1.15, cy + dy * 1.15, z + 1.05), (0.55, 0.42, 0.45), rot_z=rot)
        for s in (-1, 1):
            self.c.cono("blanco", (cx + dx * 1.2 - dy * s * 0.3, cy + dy * 1.2 + dx * s * 0.3, z + 1.35), 0.05, 0.01, 0.35, lados=4)
        for fx in (-0.7, 0.7):
            for fy in (-0.25, 0.25):
                self.c.caja(pelo, (cx + dx * fx - dy * fy, cy + dy * fx + dx * fy, z + 0.3), (0.16, 0.16, 0.6), rot_z=rot)

    def carreta_grande(self, cx, cy, z, ang):
        """Carreta de ruedas altísimas: así se bajaba a la gente y la carga de los botes."""
        dx, dy = math.cos(ang), math.sin(ang)
        self.c.caja("madera_clara", (cx, cy, z + 1.5), (2.6, 1.3, 0.12), rot_z=ang)
        self.c.caja("paja", (cx, cy, z + 2.2), (2.5, 1.3, 1.2), rot_z=ang)          # techo de cuero y paja
        for s in (-1, 1):
            ox, oy = -dy * s * 0.75, dx * s * 0.75
            rot = comun.Matrix.Rotation(ang, 4, "Z")
            self.c.cilindro("madera", (cx + ox, cy + oy, z + 1.2), 1.2, 0.12, lados=16, eje="y", rot=rot)
            self.c.cilindro("hierro", (cx + ox, cy + oy, z + 1.2), 0.18, 0.16, lados=8, eje="y", rot=rot)
        lanza = comun.Matrix.Rotation(ang, 4, "Z")
        self.c.cilindro("madera", (cx + dx * 2.8, cy + dy * 2.8, z + 1.1), 0.06, 3.2, lados=5, eje="x", rot=lanza)
        for s in (-1, 1):
            self.buey(cx + dx * 4.0 - dy * s * 0.6, cy + dy * 4.0 + dx * s * 0.6, z, ang,
                      self.rng.choice(["cuero", "madera_clara", "blanco", "negro"]))
        self.c.caja("madera", (cx + dx * 4.6, cy + dy * 4.6, z + 1.25), (0.12, 1.8, 0.12), rot_z=ang)   # yugo

    def ropa_en(self, x0, x1, y, z):
        self.c.cilindro("madera", (x0, y, z + 0.9), 0.03, 1.8, lados=5)
        self.c.cilindro("madera", (x1, y, z + 0.9), 0.03, 1.8, lados=5)
        self.c.caja("tela_1", ((x0 + x1) / 2, y, z + 1.78), (x1 - x0, 0.012, 0.012), rot_z=0)
        x = x0 + 0.3
        while x < x1 - 0.4:
            ancho = self.rng.uniform(0.35, 0.7)
            largo = self.rng.uniform(0.4, 0.9)
            self.c.caja(self.rng.choice(["blanco", "blanco", "tela_1", "tela_2", "tela_3"]), (x + ancho / 2, y, z + 1.78 - largo / 2), (ancho, 0.02, largo))
            x += ancho + self.rng.uniform(0.1, 0.3)

    def fuerte(self, x0, y0, x1, y1):
        """El Fuerte de Buenos Aires sobre la barranca, con la bandera inglesa desde el 27 de junio."""
        h = 5.5
        X0, X1, Y0, Y1 = x0, x1, -y1, -y0
        cx, cy = (X0 + X1) / 2, (Y0 + Y1) / 2
        for (a, b, c_, d) in ((X0, Y0, X1, Y0), (X0, Y1, X1, Y1), (X0, Y0, X0, Y1), (X1, Y0, X1, Y1)):
            mx, my = (a + c_) / 2, (b + d) / 2
            L = math.dist((a, b), (c_, d))
            horiz = b == d
            self.c.caja("piedra", (mx, my, h / 2), (L, 1.6, h) if horiz else (1.6, L, h))
            self.c.caja("piedra", (mx, my, h + 0.4), (L, 0.5, 0.8) if horiz else (0.5, L, 0.8))
        for (bx, by) in ((X0, Y0), (X1, Y0), (X0, Y1), (X1, Y1)):
            self.c.caja("piedra", (bx, by, h / 2), (4.6, 4.6, h), rot_z=math.pi / 4)
            # garita en la punta del bastión
            gx = bx + (2.9 if bx == X1 else -2.9)
            gy = by + (2.9 if by == Y1 else -2.9)
            self.c.cilindro("cal", (gx, gy, h + 0.8), 0.45, 1.6, lados=10)
            self.c.cono("cal", (gx, gy, h + 1.9), 0.55, 0.05, 0.6, lados=10)
            for k in range(2):
                a = math.atan2(gy - by, gx - bx) + (k - 0.5) * 0.9
                rot = comun.Matrix.Rotation(a, 4, "Z") @ comun.Matrix.Rotation(math.radians(90 - 6), 4, "Y")
                self.c.cilindro("bronce", (bx + math.cos(a) * 1.6, by + math.sin(a) * 1.6, h + 0.55), 0.14, 1.8, lados=8, rot=rot)
        # portón hacia la plaza (oeste) y la casa de los virreyes adentro
        self.c.caja("madera", (X0 - 0.82, cy, 1.6), (0.1, 2.6, 3.2))
        self.c.caja("cal", (X0 - 0.85, cy, 4.0), (0.3, 3.2, 1.6))
        self.c.caja("cal", (cx, cy, 3.5), (X1 - X0 - 5, (Y1 - Y0) * 0.45, 7.0))
        self.prisma("teja", cx - (X1 - X0 - 5) / 2 - 0.3, cx + (X1 - X0 - 5) / 2 + 0.3,
                    cy - (Y1 - Y0) * 0.225 - 0.3, cy + (Y1 - Y0) * 0.225 + 0.3, 6.95, 2.2)
        for k in range(6):
            x = cx - (X1 - X0 - 5) / 2 + 1.0 + k * (X1 - X0 - 7) / 5
            self.c.caja("luz" if self.rng.random() < 0.4 else "ventana", (x, cy - (Y1 - Y0) * 0.225 - 0.02, 4.8), (0.7, 0.04, 1.2))
        self.c.quad("ladrillo", [(X0, Y0, 0.02), (X1, Y0, 0.02), (X1, Y1, 0.02), (X0, Y1, 0.02)])

    def rio(self):
        top, bajo = 0.0, RIO_Z + 0.2
        ya, yb = -44, self.alto + 18
        # Alameda: paseo de tierra apisonada con árboles, faroles y bancos, y un murete sobre la barranca
        for y in range(ya, yb, 4):
            if -34 <= y <= -10:
                continue
            self.arbol(41.5 + self.rng.uniform(-0.3, 0.3), -y - self.rng.uniform(0, 1.5), escala=self.rng.uniform(0.8, 1.15))
            if y % 8 == 0:
                self.c.caja("madera", (43.0, -y - 2.0, 0.42), (0.5, 1.6, 0.08))
                self.c.cilindro("madera", (39.6, -y - 2.0, 1.4), 0.06, 2.8, lados=6)
                self.c.caja("luz", (39.6, -y - 2.0, 3.05), (0.22, 0.22, 0.34))
                self.c.cono("hierro", (39.6, -y - 2.0, 3.3), 0.2, 0.02, 0.16, lados=4)
        self.c.caja("cal", (44.1, -(ya + yb) / 2, 0.35), (0.35, yb - ya, 0.7))
        self.c.caja("ladrillo", (44.1, -(ya + yb) / 2, 0.73), (0.45, yb - ya, 0.06))
        # barranca: pasto que baja hasta la tosca, con el borde comido por la lluvia
        paso = 2.0
        y = ya
        while y < yb:
            j1, j2 = self.rng.uniform(-0.4, 0.4), self.rng.uniform(-0.4, 0.4)
            self.c.quad("pasto", [(44.3, -y, top - 0.02), (44.3, -y - paso, top - 0.02),
                                  (48.0 + j2, -y - paso, bajo + 0.1), (48.0 + j1, -y, bajo + 0.1)])
            y += paso
        # la tosca: playa de roca blanda que entra mansa al río
        self.c.quad("tosca", [(47.6, -yb, bajo + 0.12), (47.6, -ya, bajo + 0.12), (52.0, -ya, RIO_Z - 0.15), (52.0, -yb, RIO_Z - 0.15)])
        self.c.quad("tosca", [(52.0, -yb, RIO_Z - 0.15), (52.0, -ya, RIO_Z - 0.15), (70.0, -ya, RIO_Z - 1.2), (70.0, -yb, RIO_Z - 1.2)])
        for k in range(70):
            x = self.rng.uniform(47.8, 55.0)
            y = self.rng.uniform(ya + 2, yb - 2)
            z = bajo + 0.1 - (x - 47.6) / 4.4 * (bajo - RIO_Z + 0.25)
            t = self.rng.uniform(0.3, 1.2)
            self.c.caja("tosca", (x, -y, z), (t * 1.4, t, t * 0.5), rot_z=self.rng.uniform(0, 3))
        # lavanderas: tinas, ropa tendida sobre las piedras y en sogas
        for y0 in (-2.0, 9.0, 21.0, 33.0):
            self.ropa_en(48.5, 51.5, -y0, bajo - 0.2)
            for k in range(3):
                x = self.rng.uniform(48.6, 51.0)
                yy = -y0 - self.rng.uniform(1.0, 3.0)
                z = bajo + 0.1 - (x - 47.6) / 4.4 * (bajo - RIO_Z + 0.25)
                self.c.cilindro("madera_clara", (x, yy, z + 0.2), 0.35, 0.4, lados=10)
                self.c.cilindro("agua", (x, yy, z + 0.41), 0.3, 0.02, lados=10)
                self.c.caja(self.rng.choice(["blanco", "tela_1", "tela_3"]), (x + 0.8, yy, z + 0.05), (0.9, 0.6, 0.03), rot_z=self.rng.uniform(0, 3))
        # carretas metidas en el agua esperando a los botes
        for (x, y, a) in ((53.5, 4.0, 0.1), (55.5, 15.0, -0.2), (53.0, 27.0, 0.25)):
            z = RIO_Z - 0.15 - (x - 52.0) / 18.0 * 1.05
            self.carreta_grande(x, -y, z, math.pi + a)
        # rampa del fuerte y el fuerte
        self.fuerte(33.5, -30.0, 44.0, -14.5)

    def construir(self):
        self.suelo()
        self.muros()
        self.techos()
        self.utileria()
        self.escaleras()
        self.vecindario()
        self.muebles()
        self.ciudad()
        return self.c.crear_objetos("nivel")


def main():
    args = comun.argumentos()
    ruta_mision, ruta_salida = args[0], args[1]
    comun.escena_vacia()
    capas, entidades = leer_mision(ruta_mision)
    objetos = Nivel(capas, entidades).construir()
    for o in objetos:
        for poly in o.data.polygons:
            poly.use_smooth = False
    os.makedirs(os.path.dirname(os.path.abspath(ruta_salida)), exist_ok=True)
    comun.exportar_glb(ruta_salida)
    verts = sum(len(o.data.vertices) for o in objetos)
    print(f"NIVEL OK: {len(objetos)} objetos, {verts} vertices -> {ruta_salida}")


if __name__ == "__main__":
    main()
