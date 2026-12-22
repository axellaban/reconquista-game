"""Construye la geometría de un nivel a partir del archivo de misión.

Uso:
    blender -b --python blender/construir_nivel.py -- misiones/las_minas.txt assets/niveles/las_minas.glb

El archivo de misión es la única fuente de verdad: Godot lee el mismo texto para la
lógica del juego, así que el arte y la jugabilidad no pueden desincronizarse.
Convención: la celda (x, y) ocupa en Blender X=[x, x+1], Y=[-y-1, -y]. Al exportar a
glTF (Y arriba) queda en Godot como X=[x, x+1], Z=[y, y+1].
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import comun
from mathutils import Vector  # noqa: E402

ALTO = 4.0          # altura de muros y azoteas
PRETIL = 0.55       # altura del pretil de las azoteas
MUROS = set("#WDG")
MEDIO = 0.25         # media pared: los muros van centrados en su celda y miden 50 cm
LADOS = {"+x": (1, 0), "-x": (-1, 0), "-y": (0, 1), "+y": (0, -1)}
MUEBLES = "kmualro"
RIO_X = 50.0       # donde empieza el agua
RIO_Z = -3.25      # nivel del río (debajo de la barranca)


class Elevado:
    """Constructor corrido en altura: lo que arma casas al ras sirve igual sobre un techo."""

    def __init__(self, c, z):
        self._c, self._z = c, z

    def __getattr__(self, nombre):
        f = getattr(self._c, nombre)
        if nombre in ("caja", "cilindro", "cono", "tarjeta", "copa", "mata", "cortina"):
            return lambda mat, c, *a, **k: f(mat, (c[0], c[1], c[2] + self._z), *a, **k)
        return f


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
        self.f = comun.Follaje(comun.azar(807))
        self.luces = []
        self.piezas = []          # ventanas encendidas: el juego les pone el resplandor en la calle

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

    # ------------------------------------------------------------------ forma de los muros
    def partes(self, x, y):
        """La celda de un muro en nueve partes: {(i, j): (x0, x1, y0, y1, lleno)}, en coordenadas del mapa."""
        cx, cy = x + 0.5, y + 0.5
        t = {-1: (-0.5, -MEDIO), 0: (-MEDIO, MEDIO), 1: (MEDIO, 0.5)}
        r = {}
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                lleno = (i, j) == (0, 0) or (0 in (i, j) and self.s(x + i, y + j) in MUROS)
                r[i, j] = (cx + t[i][0], cx + t[i][1], cy + t[j][0], cy + t[j][1], lleno)
        return r

    def solido(self, x, y):
        """¿Hay pared maciza en ese punto del mapa? (los vanos no cuentan)"""
        a, b = math.floor(x), math.floor(y)
        if self.s(a, b) not in "#W":
            return False
        k = lambda v: -1 if v < -MEDIO else (1 if v > MEDIO else 0)
        return self.partes(a, b)[k(x - a - 0.5), k(y - b - 0.5)][4]

    def tramo(self, x, y, nombre):
        """De dónde a dónde corre la pared en esa cara: hasta el borde si sigue, hasta la esquina si termina."""
        if nombre[1] == "y":
            return (-0.5 if self.s(x - 1, y) in MUROS else -MEDIO), (0.5 if self.s(x + 1, y) in MUROS else MEDIO)
        return (-0.5 if self.s(x, y + 1) in MUROS else -MEDIO), (0.5 if self.s(x, y - 1) in MUROS else MEDIO)

    # ------------------------------------------------------------------ suelo
    def suelo(self):
        colores = {".": "barro", "c": "barro", "p": "barro", "n": "barro", "L": "barro", "P": "ladrillo", "A": "ladrillo",
                   "b": "ladrillo", "_": "baldosa", "T": "baldosa", "D": "baldosa", "G": "barro"}
        for ch in MUEBLES:
            colores[ch] = "baldosa"
        for y in range(self.alto):
            for x in range(self.ancho):
                ch = self.s(x, y)
                if ch in "#W":
                    # al pie de la pared sigue el piso del ambiente de ese lado
                    for (i, j), (x0, x1, y0, y1, lleno) in self.partes(x, y).items():
                        if lleno:
                            continue
                        v = self.s(x + i, y + j)
                        if v in MUROS:
                            v = self.s(x + i, y) if self.s(x + i, y) not in MUROS else self.s(x, y + j)
                        mat = colores.get(v, "barro")
                        z = 0.0 if mat == "barro" else 0.03
                        self.c.quad(mat, [(x0, -y1, z), (x1, -y1, z), (x1, -y0, z), (x0, -y0, z)], [(0.86, 0.86, 0.86, 1.0)] * 4)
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
                    caras = {n for n, (dx, dy) in LADOS.items() if self.s(x + dx, y + dy) not in MUROS}
                    altura = ALTO + (0.0 if self.techo(x, y) else self.rng.uniform(-0.04, 0.04))
                    partes = self.partes(x, y)
                    for (i, j), (x0, x1, y0, y1, lleno) in partes.items():
                        if not lleno:
                            continue
                        libres = {"+z"}
                        for nombre, (dx, dy) in LADOS.items():
                            otra = partes.get((i + dx, j + dy))
                            if (not otra[4]) if otra else self.s(x + dx, y + dy) not in "#W":
                                libres.add(nombre)
                        mx, my, lx, ly = (x0 + x1) / 2, -(y0 + y1) / 2, x1 - x0, y1 - y0
                        # hacia un vano la pared se ve solo hasta el dintel: lo de más arriba queda adentro del muro
                        vanos = {n for n in libres - {"+z"} if (i + LADOS[n][0], j + LADOS[n][1]) not in partes}
                        self.c.caja(self.tinte(x, y), (mx, my, altura / 2), (lx, ly, altura), caras=libres - vanos)
                        for n in vanos:
                            h = 3.0 if self.s(x + LADOS[n][0], y + LADOS[n][1]) == "G" else 2.45
                            self.c.caja(self.tinte(x, y), (mx, my, h / 2), (lx, ly, h), caras={n})
                        # zócalo oscuro al pie del muro
                        for nombre in libres - {"+z"}:
                            dx, dy = LADOS[nombre]
                            self.c.caja("zocalo", (mx + dx * (lx / 2 + 0.01), my - dy * (ly / 2 + 0.01), 0.3), (0.02 if dx else lx, 0.02 if dy else ly, 0.6))
                    if ch == "W":
                        self.ventana(x, y, caras)
                elif ch == "D":
                    self.puerta(x, y)
                elif ch == "G":
                    self.porton(x, y)

    def orientacion(self, x, y):
        """True si el vano corre de este a oeste (muro horizontal en el mapa)."""
        return self.s(x - 1, y) in MUROS or self.s(x + 1, y) in MUROS

    def es_calle(self, x, y):
        return self.s(x, y) in ".Lc"

    def en_cara(self, x, y, nombre):
        """Marco local de una cara de muro: devuelve f(lado, afuera, alto) -> posición y g(l, a, h) -> medidas."""
        cx, cy, _ = self.centro(x, y)
        signo = 1 if nombre[0] == "+" else -1
        if nombre[1] == "y":
            return (lambda l, a, h: (cx + l, cy + signo * (MEDIO + a), h)), (lambda l, a, h: (l, a, h))
        return (lambda l, a, h: (cx + signo * (MEDIO + a), cy + l, h)), (lambda l, a, h: (a, l, h))

    def ventana(self, x, y, caras):
        for nombre in sorted(caras):
            if nombre == "+z":
                continue
            p, m = self.en_cara(x, y, nombre)
            dx, dy = {"+x": (1, 0), "-x": (-1, 0), "-y": (0, 1), "+y": (0, -1)}[nombre]
            calle = self.es_calle(x + dx, y + dy)
            encendida = self.rng.random() < (0.3 if y < 11 else 0.34)
            self.c.caja("luz" if encendida else "ventana", p(0, 0.02, 1.95), m(0.74, 0.03, 1.3))
            if encendida:
                self.luces.append((p(0, 0.02, 1.95), (dx, -dy)))
            # bastidor de la hoja: cruz de madera sobre el vidrio
            self.c.caja("madera", p(0, 0.045, 1.95), m(0.05, 0.03, 1.3))
            for h in (1.72, 2.18):
                self.c.caja("madera", p(0, 0.045, h), m(0.74, 0.03, 0.035))
            for l in (-0.39, 0.39):
                self.c.caja("cornisa", p(l, 0.04, 1.95), m(0.1, 0.09, 1.5))
            # antepecho y tejadillo de tejas sobre la reja
            self.c.caja("cornisa", p(0, 0.13, 1.23), m(1.02, 0.3, 0.09))
            self.c.caja("cornisa", p(0, 0.09, 1.14), m(0.86, 0.2, 0.09))
            self.c.caja("cornisa", p(0, 0.12, 2.72), m(1.04, 0.28, 0.08))
            if calle:
                self.c.caja("teja", p(0, 0.15, 2.8), m(1.1, 0.36, 0.07))
                # reja volada: la jaula de hierro típica de las casas porteñas
                for k in range(6):
                    l = -0.375 + k * 0.15
                    self.c.cilindro("hierro", p(l, 0.23, 1.97), 0.014, 1.42, lados=5)
                for l in (-0.39, 0.39):
                    for a in (0.08, 0.15):
                        self.c.cilindro("hierro", p(l, a, 1.97), 0.012, 1.42, lados=4)
                for h in (1.45, 1.95, 2.45):
                    self.c.caja("hierro", p(0, 0.23, h), m(0.8, 0.022, 0.03))
                    for l in (-0.39, 0.39):
                        self.c.caja("hierro", p(l, 0.12, h), m(0.022, 0.23, 0.03))
            else:
                for lado in (-1, 1):
                    self.c.caja(self.pintura(y), p(lado * 0.62, 0.05, 1.95), m(0.36, 0.04, 1.35))
                    for h in (1.6, 2.3):
                        self.c.caja(self.pintura(y), p(lado * 0.62, 0.075, h), m(0.26, 0.02, 0.5))

    def puerta(self, x, y):
        cx, cy, _ = self.centro(x, y)
        horizontal = self.orientacion(x, y)
        dintel = 2.45
        self.c.caja(self.tinte(x, y), (cx, cy, (ALTO + dintel) / 2), (1.0, 2 * MEDIO, ALTO - dintel) if horizontal else (2 * MEDIO, 1.0, ALTO - dintel),
                    caras={"-z", "+z", "+y", "-y"} if horizontal else {"-z", "+z", "+x", "-x"})
        viga = (1.05, 2 * MEDIO + 0.03, 0.14)
        self.c.caja("madera", (cx, cy, dintel + 0.07), viga if horizontal else (viga[1], viga[0], viga[2]))
        # la hoja no va acá: es un objeto del juego que abre y cierra (scripts/puerta.gd)
        # umbral de piedra gastado y portada con molduras del lado de la calle
        for nombre, (dx, dy) in (("+y", (0, -1)), ("-y", (0, 1)), ("+x", (1, 0)), ("-x", (-1, 0))):
            if self.s(x + dx, y + dy) in "#WD":
                continue
            p, m = self.en_cara(x, y, nombre)
            self.c.caja("piedra", p(0, 0.02, 0.035), m(1.0, 0.36, 0.07))
            if self.es_calle(x + dx, y + dy):
                for l in (-1, 1):
                    self.c.caja("cornisa", p(l * 0.60, 0.05, 1.3), m(0.18, 0.12, 2.6))
                    self.c.caja("cornisa", p(l * 0.63, 0.07, 0.15), m(0.24, 0.17, 0.3))
                    self.c.caja("cornisa", p(l * 0.63, 0.07, 2.52), m(0.24, 0.17, 0.12))
                self.c.caja("cornisa", p(0, 0.08, 2.72), m(1.5, 0.2, 0.2))
                self.c.caja("cornisa", p(0, 0.12, 2.87), m(1.66, 0.28, 0.09))
                self.c.caja("cornisa", p(0, 0.07, 3.05), m(0.5, 0.14, 0.28))
                # farolito y llamador
                self.c.cilindro("bronce", p(0.58, 0.13, 1.5), 0.04, 0.03, lados=8)

    def porton(self, x, y):
        cx, cy, _ = self.centro(x, y)
        dintel = 3.0
        self.c.caja("cal", (cx, cy, (ALTO + dintel) / 2), (1.0, 2 * MEDIO, ALTO - dintel), caras={"-z", "+z", "+y", "-y"})
        self.c.caja("madera", (cx, cy, dintel + 0.09), (1.02, 2 * MEDIO + 0.1, 0.18))
        cy += 0.5 - MEDIO          # la portada va contra la cara de la calle
        izq, der = self.s(x - 1, y) != "G", self.s(x + 1, y) != "G"
        for es, lado in ((izq, -1), (der, 1)):
            if not es:
                continue
            self.c.caja("madera", (cx + lado * 0.45, cy - 0.45, dintel / 2), (0.08, 0.9, dintel - 0.05))
            for h in (0.4, 1.0, 1.6, 2.2, 2.7):
                self.c.caja("hierro", (cx + lado * 0.4, cy - 0.45, h), (0.02, 0.88, 0.07))
            # portada de piedra del cuartel: pilares almohadillados con remate
            px = cx + lado * 0.68
            for k in range(9):
                self.c.caja("piedra", (px, cy - 0.62, 0.2 + k * 0.4), (0.46 if k % 2 else 0.4, 0.3 if k % 2 else 0.25, 0.38))
            self.c.caja("cornisa", (px, cy - 0.64, 3.72), (0.6, 0.42, 0.14))
            self.c.cono("piedra", (px, cy - 0.62, 4.95), 0.16, 0.02, 0.5, lados=8)
            self.c.caja("piedra", (px, cy - 0.62, 4.68), (0.34, 0.34, 0.1))
            self.c.caja("cornisa", (px, cy - 0.62, 4.2), (0.42, 0.42, 0.9))
        # frontis triangular sobre las dos hojas
        if izq:
            mx = cx + 0.5
            self.c.caja("cornisa", (mx, cy - 0.62, 3.85), (2.5, 0.34, 0.14))
            self.prisma("cornisa", mx - 1.15, mx + 1.15, cy - 0.72, cy - 0.52, 3.92, 0.02)
            for k in range(7):
                w = 2.2 - k * 0.32
                self.c.caja("cornisa", (mx, cy - 0.6, 3.98 + k * 0.12), (w, 0.22, 0.12))
            self.c.cilindro("casaca", (mx, cy - 0.74, 4.25), 0.24, 0.05, lados=16, eje="y")
            self.c.cilindro("bronce", (mx, cy - 0.77, 4.25), 0.12, 0.04, lados=12, eje="y")

    # ------------------------------------------------------------------ fachadas y veredas
    def fachadas(self):
        """Cornisas hacia la calle, veredas de ladrillo con cordón y postes de ñandubay, bandos pegados."""
        dirs = {"+x": (1, 0), "-x": (-1, 0), "-y": (0, 1), "+y": (0, -1)}
        for y in range(self.alto):
            for x in range(self.ancho):
                ch = self.s(x, y)
                if ch in "#WDG":
                    for nombre, (dx, dy) in dirs.items():
                        if not (self.es_calle(x + dx, y + dy) and 0 <= y + dy < self.alto and 0 <= x + dx < self.ancho):
                            continue
                        p, m = self.en_cara(x, y, nombre)
                        # las esquinas salientes estiran la moldura para que no quede un hueco
                        l0, l1 = self.tramo(x, y, nombre)
                        for a, h, fondo, grueso in ((0.06, ALTO - 0.02, 0.16, 0.12), (0.1, ALTO + 0.09, 0.24, 0.1), (0.03, ALTO - 0.42, 0.07, 0.06)):
                            i0 = l0 - (a + fondo / 2 if l0 > -0.5 else 0.0)
                            i1 = l1 + (a + fondo / 2 if l1 < 0.5 else 0.0)
                            self.c.caja("cornisa", p((i0 + i1) / 2, a, h), m(i1 - i0, fondo, grueso))
                        if ch in "#W" and self.rng.random() < 0.13:
                            # bando de Beresford, pegado y medio arrancado
                            l, h = self.rng.uniform(-0.25, 0.25), self.rng.uniform(1.35, 1.75)
                            if ch == "#":
                                self.c.caja("papel", p(l, 0.022, h), m(0.42, 0.012, 0.58))
                                for k in range(6):
                                    self.c.caja("ventana", p(l + (0 if k else 0), 0.03, h + 0.2 - k * 0.07), m(0.18 if k == 0 else 0.32, 0.006, 0.03 if k == 0 else 0.012))
                    continue
                if ch != ".":
                    continue
                for nombre, (dx, dy) in dirs.items():
                    v = self.s(x + dx, y + dy)
                    if v not in "#WDG" or not (0 <= x + dx < self.ancho and 0 <= y + dy < self.alto):
                        continue
                    cx, cy, _ = self.centro(x, y)
                    # vereda: ladrillo de canto junto al muro y cordón de piedra
                    self.c.caja("vereda", (cx + dx * 0.175, cy - dy * 0.175, 0.02), (1.15 if dx else 1.0, 1.15 if dy else 1.0, 0.07), caras={"+z", "+x", "-x", "+y", "-y"})
                    self.c.caja("piedra", (cx - dx * 0.42, cy + dy * 0.42, 0.025), (0.14 if dx else 0.98, 0.14 if dy else 0.98, 0.09))
                    k = x if dy else y
                    if k % 3 == 0 and v in "#W":
                        px, py = cx - dx * 0.43, cy + dy * 0.43
                        incl = self.rng.uniform(-0.03, 0.03)
                        if any(self.s(x + i, y + j) == "n" or (self.s(x + i, y + j) == "c" and "c" in (self.s(x + i - 1, y + j), self.s(x + i + 1, y + j)))
                               for i in (-1, 0, 1) for j in (-1, 0, 1)):
                            continue        # ahí está el cañón o la carreta de heno
                        rot = comun.Matrix.Rotation(incl, 4, "X")
                        self.c.cilindro("madera", (px, py, 0.48), 0.075, 1.0, lados=7, rot=rot)
                        self.c.cono("madera", (px, py + incl * 0.4, 1.02), 0.085, 0.03, 0.09, lados=7)
                        self.c.cilindro("hierro", (px, py, 0.82), 0.082, 0.05, lados=7)

    def verde(self):
        """Yuyos al pie de los muros, enredaderas y naranjos en los patios."""
        r = self.rng
        dirs = {"+x": (1, 0), "-x": (-1, 0), "-y": (0, 1), "+y": (0, -1)}
        for y in range(self.alto):
            for x in range(self.ancho):
                ch = self.s(x, y)
                if ch not in ".P":
                    continue
                for nombre, (dx, dy) in dirs.items():
                    if self.s(x + dx, y + dy) != "#":
                        continue
                    cx, cy, _ = self.centro(x, y)
                    for _ in range(3 if ch == "P" else 2):
                        if r.random() < 0.42:
                            t = r.uniform(-0.45, 0.45)
                            self.f.mata("pastito", (cx + dx * 0.68 + (t if dy else 0), cy - dy * 0.68 + (t if dx else 0), 0.02), r.uniform(0.18, 0.42))
        # enredaderas: trepan por algunos muros de patio
        for (x, y, nombre, ancho) in ((16, 22, "-x", 2.6), (26, 23, "+x", 2.2), (31, 2, "-x", 3.0), (4, 4, "+x", 3.2), (8, 23, "+x", 2.0)):
            if self.s(x, y) not in "#W":
                continue
            p, _m = self.en_cara(x, y, nombre)
            eje_y = nombre[1] == "y"
            sg = 1 if nombre[0] == "+" else -1
            n = (0, sg, 0.35) if eje_y else (sg, 0, 0.35)
            for _ in range(70):
                h = r.uniform(0.1, 3.9) ** 1.0
                l = r.gauss(0, ancho * 0.24) * (1.1 - 0.12 * h)
                q = p(l, 0.06 + r.uniform(0, 0.1), h)
                s_ = r.uniform(0.22, 0.4)
                g = r.uniform(-0.6, 0.6)
                t = Vector((math.cos(g), 0, math.sin(g))) if eje_y else Vector((0, math.cos(g), math.sin(g)))
                a = Vector((-math.sin(g), 0, math.cos(g))) if eje_y else Vector((0, -math.sin(g), math.cos(g)))
                self.f.tarjeta("hojas_parra", q, t * s_, a * s_, n, self.f.cuarto(), r.uniform(0.6, 1.0), (0.15, 0.15))
        for (x, y) in ((14, 23), (30, 22), (21, 23)):
            if self.s(x, y) == "P":
                cx, cy, _ = self.centro(x, y)
                self.naranjo(cx + 0.2, cy)

    def naranjo(self, cx, cy):
        """Naranjo amargo en un arriate de ladrillo."""
        r = self.rng
        self.c.cilindro("ladrillo", (cx, cy, 0.14), 0.52, 0.28, lados=12)
        self.c.cilindro("barro", (cx, cy, 0.29), 0.42, 0.02, lados=12)
        self.c.cilindro("madera", (cx, cy, 1.0), 0.07, 1.6, lados=6)
        for a in (0.4, 2.5, 4.6):
            rot = comun.Matrix.Rotation(a, 4, "Z") @ comun.Matrix.Rotation(0.6, 4, "Y")
            self.c.cilindro("madera", (cx + math.cos(a) * 0.22, cy + math.sin(a) * 0.22, 1.95), 0.035, 0.7, lados=5, rot=rot)
        self.f.copa("hojas", (cx, cy, 2.5), (0.95, 0.95, 0.85), 95, 0.62, 0.5, abajo=-0.7)
        for _ in range(16):
            a, z = r.uniform(0, 6.28), r.uniform(-0.6, 0.7)
            k = math.sqrt(1 - z * z)
            self.c.bola("naranja", (cx + math.cos(a) * k * 0.92, cy + math.sin(a) * k * 0.92, 2.5 + z * 0.82), 0.062)

    # ------------------------------------------------------------------ techos
    def techos(self):
        for y in range(self.alto):
            for x in range(self.ancho):
                if not self.techo(x, y):
                    continue
                cx, cy, _ = self.centro(x, y)
                pared = self.s(x, y) in MUROS
                # caminito arriba de una tapia (sin habitación al lado) o borde de un techo de verdad
                tapia = pared and not any(self.techo(x + i, y + j) and self.s(x + i, y + j) not in MUROS for i in (-1, 0, 1) for j in (-1, 0, 1))
                if not pared:
                    self.c.caja("cal", (cx, cy, ALTO - 0.4), (1.0, 1.0, 0.8), caras={"-z"})
                k = 0.92 + self.rng.uniform(-0.05, 0.05) + 0.10 * math.sin(x * 0.7 + math.sin(y * 0.9) * 1.4) * math.cos(y * 0.6 + x * 0.21)
                losas = [(x, x + 1, y, y + 1, True)]
                if pared:
                    losas = []
                    for (i, j), (x0, x1, y0, y1, lleno) in self.partes(x, y).items():
                        cubre = self.techo(x + i, y + j) and self.techo(x + i, y) and self.techo(x, y + j) and self.s(x + i, y + j) not in MUROS
                        if i and j and not cubre:        # rincón: alcanza con que haya cuarto a un costado
                            cubre = any(self.techo(a, b) and self.s(a, b) not in MUROS for a, b in ((x + i, y), (x, y + j), (x + i, y + j)))
                        if lleno or cubre:
                            losas.append((x0, x1, y0, y1, lleno))
                for x0, x1, y0, y1, lleno in losas:
                    self.c.quad("ladrillo" if tapia else "azotea", [(x0, -y1, ALTO + 0.01), (x1, -y1, ALTO + 0.01), (x1, -y0, ALTO + 0.01), (x0, -y0, ALTO + 0.01)], [(k, k, k, 1.0)] * 4)
                    if pared and not lleno:
                        self.c.caja("cal", ((x0 + x1) / 2, -(y0 + y1) / 2, ALTO - 0.4), (x1 - x0, y1 - y0, 0.8), caras={"-z"})
                if tapia:
                    continue        # se camina por el lomo: ahí no va pretil
                # pretil en los bordes que dan al vacío
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if any(e[0] == "escalera" and list(map(int, e[1:5])) == [x + dx, y + dy, x, y] for e in self.entidades):
                        continue        # por ahí se sube: el pretil queda abierto
                    if not self.techo(x + dx, y + dy):
                        nombre = next(n for n, d in LADOS.items() if d == (dx, dy))
                        l0, l1 = self.tramo(x, y, nombre)
                        px = cx + (dx * (MEDIO - 0.07) if dx else (l0 + l1) / 2)
                        py = cy - (dy * (MEDIO - 0.07) if dy else -(l0 + l1) / 2)
                        medidas = (0.14, l1 - l0, PRETIL) if dx else (l1 - l0, 0.14, PRETIL)
                        self.c.caja(self.tinte(x, y), (px, py, ALTO + PRETIL / 2), medidas)
                        self.c.caja("ladrillo", (px, py, ALTO + PRETIL + 0.03), (medidas[0] + 0.04, medidas[1] + 0.04, 0.06))
                # bajada de agua (gárgola) de madera hacia la calle, de vez en cuando
                if self.s(x, y + 1) == "." and self.rng.random() < 0.12:
                    self.c.caja("madera", (cx, cy - 0.5, ALTO - 0.15), (0.12, 0.6, 0.1))

    def azoteas(self):
        """La vida en los techos: medianeras, ropa tendida, tinajas, malvones, claraboyas y palomar."""
        r = self.rng
        suelo_c, suelo_f = self.c, self.f
        self.c, self.f = Elevado(suelo_c, ALTO), Elevado(suelo_f, ALTO)
        # medianeras bajas entre casa y casa (se pisan), con su hilada de ladrillo
        for x in (8, 17, 26):
            for y in range(15, 21):
                self.c.caja("cal_sombra", (x + 0.5, -y - 0.5, 0.09), (0.26, 1.0, 0.18))
                self.c.caja("ladrillo", (x + 0.5, -y - 0.5, 0.20), (0.32, 1.0, 0.05))
        # canaletas de ladrillo que llevan la lluvia al aljibe
        for x0, x1 in ((0.7, 7.9), (9.1, 16.9), (18.1, 25.9), (27.1, 35.3)):
            self.c.caja("ladrillo", ((x0 + x1) / 2, -18.05, 0.03), (x1 - x0, 0.07, 0.05))
            self.c.caja("ladrillo", ((x0 + x1) / 2, -18.30, 0.03), (x1 - x0, 0.07, 0.05))
        for x0, x1, y in ((1.2, 6.2, 19.6), (18.6, 23.4, 16.2), (28.0, 33.6, 19.4), (10.0, 13.4, 19.7)):
            self.ropa_en(x0, x1, -y, 0.0)
        for x, y in ((0.75, 15.9), (1.45, 15.75), (16.2, 15.8), (25.2, 20.2), (24.6, 20.35), (35.2, 15.8), (9.3, 20.2)):
            self.tinaja(x, -y)
        for x, y in ((3.2, 15.45), (4.0, 15.45), (10.4, 15.45), (11.0, 15.45), (12.9, 15.45), (20.2, 15.45), (21.0, 15.45), (29.0, 15.45),
                     (32.4, 15.45), (33.0, 15.45), (35.45, 17.6), (35.45, 18.4), (0.5, 18.2), (0.5, 19.0), (14.6, 20.5), (15.3, 20.5), (22.0, 20.5), (30.6, 20.5)):
            self.maceta(x, -y)
        # claraboyas: la vela de adentro se ve desde arriba
        for k, (x, y) in enumerate(((5.6, 17.2), (15.4, 18.9), (20.4, 18.9), (31.5, 17.2))):
            self.c.caja("cal", (x, -y, 0.16), (1.0, 0.8, 0.32))
            self.c.caja("luz" if k in (1, 3) else "ventana", (x, -y, 0.34), (0.82, 0.62, 0.04))
            for d in (-0.2, 0.2):
                self.c.caja("hierro", (x + d, -y, 0.37), (0.03, 0.66, 0.03))
            self.c.caja("hierro", (x, -y, 0.37), (0.86, 0.03, 0.03))
        # palomar
        x, y = 24.9, -16.0
        for dx in (-0.4, 0.4):
            for dy in (-0.3, 0.3):
                self.c.caja("madera", (x + dx, y + dy, 0.5), (0.07, 0.07, 1.0))
        self.c.caja("madera_clara", (x, y, 1.3), (1.0, 0.8, 0.7))
        for dx in (-0.28, 0.0, 0.28):
            for z in (1.18, 1.44):
                self.c.caja("ventana", (x + dx, y - 0.41, z), (0.14, 0.03, 0.15))
        self.c.caja("madera", (x, y - 0.48, 1.03), (1.0, 0.16, 0.03))
        self.c.cono("teja", (x, y, 1.82), 0.82, 0.06, 0.36, lados=4)
        # trastos: leña, tejas de repuesto, esterilla con banquito, catre y brasero
        self.lena(27.6, -20.0)
        self.lena(8.9 - 1.4, -20.1)
        for i in range(5):
            self.c.caja("teja", (13.9 + (i % 2) * 0.03, -15.7, 0.05 + i * 0.07), (0.62, 0.42, 0.06), rot_z=0.06 * (i % 3))
        self.c.caja("paja", (34.0, -17.4, 0.025), (1.0, 1.7, 0.03), rot_z=0.12)
        self.c.caja("madera_clara", (33.0, -17.2, 0.32), (0.4, 0.4, 0.05))
        for dx in (-0.15, 0.15):
            for dy in (-0.15, 0.15):
                self.c.caja("madera", (33.0 + dx, -17.2 + dy, 0.15), (0.04, 0.04, 0.3))
        self.c.cono("hierro", (2.6, -17.3, 0.2), 0.16, 0.30, 0.18, lados=10)
        self.c.cilindro("ladrillo", (2.6, -17.3, 0.28), 0.24, 0.02, lados=10)
        # el techo del cuartel: baldes de arena, cureña rota, armazón de la bandera y barriles
        for x, y in ((5.2, 7.7), (5.75, 7.65), (31.2, 7.7)):
            self.c.cilindro("madera_clara", (x, -y, 0.42), 0.29, 0.84, lados=12)
            for z in (0.16, 0.68):
                self.c.cilindro("hierro", (x, -y, z), 0.30, 0.05, lados=12)
        for x in (9.2, 9.7, 22.4, 22.9):
            self.c.cono("cuero", (x, -10.4, 0.14), 0.12, 0.16, 0.28, lados=9)
        self.c.caja("madera", (14.4, -7.6, 0.14), (1.9, 0.18, 0.24), rot_z=0.2)
        self.c.cilindro("madera", (15.7, -7.6, 0.06), 0.42, 0.1, lados=14)
        for x in (8.5, 13.5, 19.0, 25.0, 29.5):
            self.c.caja("cal", (x, -8.9, 0.14), (0.9, 0.9, 0.28))
            self.c.caja("ventana", (x, -8.9, 0.30), (0.72, 0.72, 0.04))
            for d in (-0.18, 0.0, 0.18):
                self.c.caja("hierro", (x + d, -8.9, 0.34), (0.03, 0.76, 0.03))
        # yuyos en las juntas
        for _ in range(60):
            x, y = r.uniform(0.6, 35.4), r.choice((15.42, 20.6)) if r.random() < 0.7 else r.uniform(15.6, 20.4)
            self.f.mata("pastito", (x, -y, 0.02), r.uniform(0.12, 0.26))
        self.c, self.f = suelo_c, suelo_f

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
                    self.pieza("barril", cx - 0.22, cy - 0.2, 0, self.rng.uniform(0, 6.28), 0.82)
                    self.pieza("barril", cx + 0.25, cy + 0.2, 0, self.rng.uniform(0, 6.28), 0.80)
                elif ch == "c":
                    # dos celdas seguidas: la carreta de heno. Una sola: el carro del aguatero, que se mueve y lo pone el juego
                    if self.s(x + 1, y) == "c":
                        self.pieza("carro_heno", cx + 0.5, cy - 0.40, 0, 0.04, 1.0)       # contra el cordón: por la calle pasa un caballo
                elif ch == "L":
                    # farol de aceite: la llama y el vidrio los pone el juego, porque se pueden apagar
                    self.c.caja("piedra", (cx, cy, 0.12), (0.36, 0.36, 0.24))
                    self.c.cilindro("madera", (cx, cy, 1.45), 0.07, 2.7, lados=8)
                    self.c.cilindro("hierro", (cx, cy, 0.3), 0.09, 0.12, lados=8)
                    self.c.caja("madera", (cx, cy, 2.3), (0.7, 0.05, 0.05))
                    self.c.caja("farol", (cx, cy, 2.83), (0.34, 0.34, 0.05))
                    for sx in (-0.14, 0.14):
                        for sy in (-0.14, 0.14):
                            self.c.caja("farol", (cx + sx, cy + sy, 3.05), (0.03, 0.03, 0.42))
                    self.c.cono("farol", (cx, cy, 3.35), 0.32, 0.05, 0.2, lados=4)
                    self.c.cilindro("farol", (cx, cy, 3.5), 0.03, 0.12, lados=6)

    def escaleras(self):
        for e in self.entidades:
            if e[0] != "escalera":
                continue
            x1, y1, x2, y2 = map(int, e[1:5])
            base = self.centro(x1, y1)
            tope = self.centro(x2, y2)
            dx, dy = tope[0] - base[0], tope[1] - base[1]
            ang = math.atan2(dy, dx)
            # apoyada contra el muro; los largueros pasan el pretil y sirven de agarre.
            # Pie, inclinación y separación de peldaños son los de la animación de trepar (animaciones.py y comando.gd)
            alto = ALTO + 0.92
            pie = 0.18 + 0.5 - MEDIO
            bx, by = base[0] + dx * pie, base[1] + dy * pie
            tx, ty = bx + dx * 0.059 * alto, by + dy * 0.059 * alto
            largo = math.dist((bx, by, 0), (tx, ty, alto))
            inclin = math.atan2(math.dist((bx, by), (tx, ty)), alto)
            perp = (-math.sin(ang), math.cos(ang))
            for s in (-0.22, 0.22):
                mx = (bx + tx) / 2 + perp[0] * s
                my = (by + ty) / 2 + perp[1] * s
                rot = comun.Matrix.Rotation(ang, 4, "Z") @ comun.Matrix.Rotation(inclin, 4, "Y")
                self.c.cilindro("madera", (mx, my, alto / 2), 0.035, largo, lados=8, rot=rot)
            for i in range(1, int(ALTO / 0.34) + 1):
                t = i * 0.34 / alto
                px, py, pz = bx + (tx - bx) * t, by + (ty - by) * t, i * 0.34
                rot = comun.Matrix.Rotation(ang + math.pi / 2, 4, "Z")
                self.c.cilindro("madera_clara", (px, py, pz), 0.025, 0.46, lados=5, eje="x", rot=rot)

    # ------------------------------------------------------------------ vecindario
    def entidades_de(self, tipo):
        return [e for e in self.entidades if e[0] == tipo]

    def canon(self, x, y):
        cx, cy, _ = self.centro(x, y)
        self.pieza("canon", cx + 0.6, cy + 1.0, 0, -math.pi / 2 - 0.12, ESCALA_CANON)     # la boca mira al portón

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
        cy += 0.5 - MEDIO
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
                cx, cy2, _ = self.centro(x, y)
                for _ in range(9):
                    t = self.rng.uniform(0.3, 0.52)
                    g = self.rng.uniform(0, 6.28)
                    inc = Vector((self.rng.uniform(-0.35, 0.35), self.rng.uniform(-0.35, 0.35), 1)).normalized()
                    u = inc.cross(Vector((math.cos(g), math.sin(g), 0))).normalized()
                    self.f.tarjeta("hojas_parra", (cx + self.rng.uniform(-0.6, 0.6), cy2 + self.rng.uniform(-0.6, 0.6), alto + self.rng.uniform(0.0, 0.22)),
                                   u * t, inc.cross(u) * t, inc, self.f.cuarto(), self.rng.uniform(0.6, 1.0), (0.25, 0.25))
                if self.rng.random() < 0.3:      # racimos
                    for k in range(4):
                        self.c.cono("poncho", (cx + self.rng.uniform(-0.05, 0.05), cy2 + self.rng.uniform(-0.05, 0.05), alto - 0.12 - k * 0.06), 0.06 - k * 0.011, 0.05 - k * 0.011, 0.07, lados=6)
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
        r = self.rng.random()
        if r < 0.55:
            self.pieza("planta_1" if r < 0.3 else "planta_2", cx, cy, 0, self.rng.uniform(0, 6.28), self.rng.uniform(0.75, 1.0))
            return
        e = self.rng.uniform(0.8, 1.05)
        self.pieza("maceta", cx, cy, 0, self.rng.uniform(0, 6.28), e)
        self.f.copa("hojas_malvon", (cx, cy, 0.45 * e), (0.24, 0.24, 0.22), 16, 0.30, 0.2)
        for _ in range(5):
            a = self.rng.uniform(0, 6.28)
            self.c.cono("flor", (cx + math.cos(a) * 0.17, cy + math.sin(a) * 0.17, 0.6 + self.rng.uniform(-0.05, 0.08)), 0.035, 0.015, 0.04, lados=6)

    def tinaja(self, cx, cy):
        for z0, z1, r0, r1 in ((0.0, 0.22, 0.17, 0.29), (0.22, 0.52, 0.29, 0.36), (0.52, 0.76, 0.36, 0.27), (0.76, 0.88, 0.27, 0.17), (0.88, 0.97, 0.18, 0.23)):
            self.c.cono("terracota", (cx, cy, (z0 + z1) / 2), r0, r1, z1 - z0, lados=14)
        self.c.cilindro("ventana", (cx, cy, 0.965), 0.17, 0.02, lados=12)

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
                        self.maceta(cx + dx * 0.55, cy - dy * 0.55)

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
                cx += pared[0] * (0.5 - MEDIO)
                cy -= pared[1] * (0.5 - MEDIO)
                {"k": self.cama, "m": self.mesa, "u": self.baul, "a": self.aparador,
                 "l": self.litera, "r": self.armero, "o": self.mostrador}[ch](cx, cy, a_lo_x, largo, pared)

    def cama(self, cx, cy, a_lo_x, largo, pared):
        self.pieza("cama", cx, cy, 0, math.pi / 2 if a_lo_x else 0.0, 0.80, 0.62)

    def silla(self, x, y, ang):
        # el respaldo queda del lado opuesto a la mesa
        if self.rng.random() < 0.6:
            self.pieza("sillon", x, y, 0, ang + math.pi / 2 + self.rng.uniform(-0.12, 0.12), 0.92)
        else:
            self.pieza("banquito", x, y, 0, self.rng.uniform(0, 6.28), 0.95)

    def vela(self, x, y, z):
        self.pieza("candelero", x, y, z, self.rng.uniform(0, 6.28), 0.9)
        self.c.cono("luz", (x, y, z + 0.335), 0.018, 0.0, 0.06, lados=6)

    def mesa(self, cx, cy, a_lo_x, largo, pared):
        L, A = (1.5, 0.8) if a_lo_x else (0.8, 1.5)
        self.pieza("mesa", cx, cy, 0, 0.0 if a_lo_x else math.pi / 2, 0.98, 1.56)
        if a_lo_x:
            for dx in (-0.4, 0.4):
                self.silla(cx + dx, cy + 0.65, math.pi / 2)
            self.silla(cx + L / 2 + 0.35, cy, 0.0)
        else:
            lado = -1 if pared[0] > 0 else 1        # contra la pared no entran sillas
            for dy in (-0.4, 0.4):
                self.silla(cx + 0.65 * lado, cy + dy, 0.0 if lado > 0 else math.pi)
            if lado > 0:
                self.silla(cx, cy - A / 2 - 0.35, -math.pi / 2)
        self.vela(cx, cy, 0.79)
        self.pieza("olla", cx + 0.28, cy + 0.08, 0.77, 0.6, 0.85)
        self.pieza("cuenco", cx - 0.3, cy - 0.08, 0.77, 1.0, 0.8)
        self.c.cilindro("hierro", (cx - 0.1, cy + 0.2, 0.82), 0.05, 0.09, lados=10)   # el mate de calabaza y bombilla
        self.c.cilindro("bronce", (cx - 0.08, cy + 0.2, 0.90), 0.006, 0.11, lados=4)

    def baul(self, cx, cy, a_lo_x, largo, pared):
        self.pieza("baul", cx, cy, 0, math.pi / 2 if pared[0] else 0.0)

    def aparador(self, cx, cy, a_lo_x, largo, pared):
        dx, dy = pared
        x, y = cx + dx * 0.25, cy - dy * 0.25
        horiz = dy != 0 or pared == (0, 0)
        self.pieza("aparador", x, y, 0, (0.0 if dy <= 0 else math.pi) if horiz else math.pi / 2 * dx, 0.72, 0.92)
        self.pieza("olla", x, y, 1.79, 0.4, 0.9)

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
        self.c.quad("barro", [(x0, -y1, -0.012), (x1, -y1, -0.012), (x1, -y0, -0.012), (x0, -y0, -0.012)], [(0.92, 0.92, 0.92, 1.0)] * 4)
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
    def rama(self, a, b, r1, r2, mat="madera"):
        a, b = Vector(a), Vector(b)
        d = b - a
        bm = self.c.bm(mat)
        import bmesh
        res = bmesh.ops.create_cone(bm, cap_ends=True, segments=7, radius1=r1, radius2=r2, depth=d.length)
        m = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
        bmesh.ops.transform(bm, matrix=m, verts=res["verts"])
        bmesh.ops.translate(bm, vec=(a + b) / 2, verts=res["verts"])

    def arbol(self, cx, cy, z=0.0, escala=1.0):
        """Ombú de la Alameda (tronco ancho, raíces y copa abierta) o sauce llorón."""
        r = self.rng
        e = escala
        if r.random() < 0.4:
            # sauce
            h = 2.9 * e
            self.rama((cx, cy, z - 0.1), (cx + 0.2 * e, cy, z + h), 0.24 * e, 0.14 * e)
            for k in range(4):
                a = k * 1.57 + r.uniform(-0.3, 0.3)
                self.rama((cx + 0.2 * e, cy, z + h * 0.92), (cx + math.cos(a) * 1.2 * e, cy + math.sin(a) * 1.2 * e, z + h + 0.95 * e), 0.09 * e, 0.03 * e)
            # copa en mechones de alturas distintas: cascadas, no un canasto
            for k in range(6):
                a = k * 1.05 + r.uniform(-0.25, 0.25)
                rr = r.uniform(0.75, 1.25) * e
                q = (cx + 0.1 + math.cos(a) * rr, cy + math.sin(a) * rr, z + h + r.uniform(0.35, 1.0) * e)
                self.f.copa("hojas_sauce", q, (0.75 * e, 0.75 * e, 0.42 * e), 12, 0.8 * e, 0.8, abajo=0.0)
                self.f.cortina("hojas_sauce", (q[0], q[1], q[2] + 0.2 * e), 0.72 * e, r.uniform(1.4, 2.7) * e, 13, 0.75 * e)
            self.f.copa("hojas_sauce", (cx + 0.1, cy, z + h + 1.15 * e), (0.95 * e, 0.95 * e, 0.5 * e), 26, 0.9 * e, 0.8, abajo=0.0)
            return
        h = 1.9 * e
        self.rama((cx, cy, z - 0.1), (cx, cy, z + h), 0.42 * e, 0.27 * e)
        for k in range(6):
            a = k * 1.05 + r.uniform(-0.2, 0.2)
            self.rama((cx + math.cos(a) * 0.18 * e, cy + math.sin(a) * 0.18 * e, z + 0.45 * e),
                      (cx + math.cos(a) * 0.85 * e, cy + math.sin(a) * 0.85 * e, z - 0.05), 0.17 * e, 0.05 * e)
        for k in range(5):
            a = k * 1.257 + r.uniform(-0.25, 0.25)
            q = (cx + math.cos(a) * 1.15 * e, cy + math.sin(a) * 1.15 * e, z + h + r.uniform(0.9, 1.4) * e)
            self.rama((cx, cy, z + h * 0.9), q, 0.16 * e, 0.05 * e)
            self.f.copa("hojas_ombu", (q[0], q[1], q[2] + 0.25 * e), (1.15 * e, 1.15 * e, 0.85 * e), 46, 0.95 * e, 0.7)
        self.f.copa("hojas_ombu", (cx, cy, z + h + 1.75 * e), (1.5 * e, 1.5 * e, 1.05 * e), 64, 1.0 * e, 0.8)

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
        """El Fuerte de Buenos Aires sobre la barranca: cortinas en talud, cuatro baluartes con garita,
        cordón de piedra, parapeto con troneras y cañones, y la casa de los virreyes adentro."""
        h, g, f, t = 5.4, 1.9, 0.9, 2.9
        X0, X1, Y0, Y1 = x0, x1, -y1, -y0
        V2 = lambda x, y: comun.Vector((x, y))
        pts = []
        # contorno antihorario; cada baluarte: flanco, cara, punta, cara, flanco
        for (cx, cy, sx, sy) in ((X0, Y0, -1, -1), (X1, Y0, 1, -1), (X1, Y1, 1, 1), (X0, Y1, -1, 1)):
            q = [V2(cx, cy - sy * g), V2(cx + sx * f, cy - sy * g), V2(cx + sx * t, cy + sy * t), V2(cx - sx * g, cy + sy * f), V2(cx - sx * g, cy)]
            pts += q if sx * sy > 0 else q[::-1]
        n = len(pts)
        nor = []
        for i in range(n):
            d = (pts[(i + 1) % n] - pts[i]).normalized()
            nor.append(V2(d.y, -d.x))
        mit = []
        for i in range(n):
            a, b_ = nor[i - 1], nor[i]
            m = (a + b_).normalized()
            mit.append(m / max(0.45, m.dot(b_)))
        en = lambda i, d, z: (pts[i % n].x + mit[i % n].x * d, pts[i % n].y + mit[i % n].y * d, z)
        piso, alto, gr = h - 0.15, 1.15, 0.75
        for i in range(n):
            j = i + 1
            self.c.quad("piedra", [en(i, 1.35, -3.9), en(j, 1.35, -3.9), en(j, 0.55, 0.6), en(i, 0.55, 0.6)])
            self.c.quad("piedra", [en(i, 0.55, 0.6), en(j, 0.55, 0.6), en(j, 0.0, h), en(i, 0.0, h)])
            # cordón
            r = 0.17
            for k in range(6):
                a0, a1 = -math.pi / 2 + math.pi * k / 6, -math.pi / 2 + math.pi * (k + 1) / 6
                self.c.quad("cornisa", [en(i, math.cos(a0) * r, h + math.sin(a0) * r), en(j, math.cos(a0) * r, h + math.sin(a0) * r),
                                        en(j, math.cos(a1) * r, h + math.sin(a1) * r), en(i, math.cos(a1) * r, h + math.sin(a1) * r)])
            # parapeto: merlones con el canto en pendiente y troneras abiertas en abanico
            p0, p1 = pts[i], pts[j % n]
            L = (p1 - p0).length
            tron = max(0, int((L - 1.2) / 2.3))
            cortes = [0.0]
            for k in range(tron):
                c_ = (k + 0.5) / tron
                cortes += [c_ - 0.32 / L, c_ + 0.32 / L]
            cortes.append(1.0)
            def q(s_, d, z):
                a, b_ = comun.Vector(en(i, d, z)), comun.Vector(en(j, d, z))
                return tuple(a.lerp(b_, s_))
            for k in range(0, len(cortes), 2):
                s0, s1 = cortes[k], cortes[k + 1]
                e0 = 0.16 / L if k else 0.0
                e1 = 0.16 / L if k + 2 < len(cortes) else 0.0
                A = [q(s0 + e0, 0, h), q(s1 - e1, 0, h), q(s1 - e1, 0, h + alto - 0.22), q(s0 + e0, 0, h + alto - 0.22)]
                D = [q(s0, -gr, piso), q(s1, -gr, piso), q(s1, -gr, h + alto), q(s0, -gr, h + alto)]
                self.c.quad("piedra", A)
                self.c.quad("piedra", [D[1], D[0], D[3], D[2]])
                self.c.quad("piedra", [A[3], A[2], D[2], D[3]])
                self.c.quad("piedra", [A[1], D[1], D[2], A[2]])
                self.c.quad("piedra", [D[0], A[0], A[3], D[3]])
            for k in range(tron):
                c_ = (k + 0.5) / tron
                self.c.quad("piedra", [q(c_ - 0.5 / L, 0, h + .02), q(c_ + 0.5 / L, 0, h + .02), q(c_ + 0.5 / L, -gr, h + .12), q(c_ - 0.5 / L, -gr, h + .12)])
                if (L > 5 and k % 2 == 0) or (3 < L < 5 and k == 0):
                    m = comun.Vector(q(c_, -gr - 0.35, piso))
                    self.pieza("canon", m.x, m.y, piso, math.atan2(nor[i].y, nor[i].x) + math.pi / 2, 0.52)
        # adarve: explanada de los baluartes y de las cortinas, y el muro que da al patio
        for k in range(4):
            q5 = [pts[k * 5 + j] for j in range(5)]
            ce = V2((X0, X1, X1, X0)[k], (Y0, Y0, Y1, Y1)[k])
            ci = ce + V2((1, -1, -1, 1)[k], (1, 1, -1, -1)[k]) * 2.6
            for j in range(4):
                self.c.quad("ladrillo", [(q5[j].x, q5[j].y, piso), (q5[j + 1].x, q5[j + 1].y, piso), (ci.x, ci.y, piso), (ci.x, ci.y, piso)][:3])
        w = 2.6
        for (a, b_, c_, d) in ((X0, Y0, X1, Y0 + w), (X0, Y1 - w, X1, Y1), (X0, Y0 + w, X0 + w, Y1 - w), (X1 - w, Y0 + w, X1, Y1 - w)):
            self.c.quad("ladrillo", [(a, b_, piso - .02), (c_, b_, piso - .02), (c_, d, piso - .02), (a, d, piso - .02)])
        ix0, ix1, iy0, iy1 = X0 + w, X1 - w, Y0 + w, Y1 - w
        for (a, b_, c_, d) in ((ix0, iy0, ix1, iy0), (ix1, iy0, ix1, iy1), (ix1, iy1, ix0, iy1), (ix0, iy1, ix0, iy0)):
            self.c.quad("piedra", [(a, b_, 0), (c_, d, 0), (c_, d, piso), (a, b_, piso)][::-1])
            m = (comun.Vector((a, b_, 0)) + comun.Vector((c_, d, 0))) / 2
        self.c.quad("ladrillo", [(ix0, iy0, 0.03), (ix1, iy0, 0.03), (ix1, iy1, 0.03), (ix0, iy1, 0.03)])
        # garitas en las puntas
        for k in range(4):
            p = comun.Vector(en(k * 5 + 2, -0.25, 0))
            for r0, r1, z0, z1, mat in ((0.15, 0.62, h - 0.9, h - 0.05, "piedra"), (0.70, 0.70, h - 0.05, h + 0.10, "cornisa"), (0.56, 0.56, h + 0.10, h + 1.95, "cal"),
                                        (0.72, 0.72, h + 1.95, h + 2.08, "cornisa"), (0.66, 0.50, h + 2.08, h + 2.38, "cal"), (0.50, 0.12, h + 2.38, h + 2.66, "cal"), (0.08, 0.08, h + 2.66, h + 2.86, "cornisa")):
                self.c.cono(mat, (p.x, p.y, (z0 + z1) / 2), r0, r1, z1 - z0, lados=14)
            for j in range(5):
                a = 2 * math.pi * j / 5 + 0.3
                self.c.caja("negro", (p.x + math.cos(a) * 0.55, p.y + math.sin(a) * 0.55, h + 1.25), (0.05, 0.16, 0.5), rot_z=a)
        # portón hacia la plaza (oeste), con su frontis y su farol
        cx, cy = (X0 + X1) / 2, (Y0 + Y1) / 2
        self.c.caja("cal", (X0 - 0.55, cy, 2.6), (1.3, 4.4, 6.4))
        self.c.caja("cornisa", (X0 - 0.60, cy, 5.9), (1.7, 4.8, 0.28))
        self.prisma("cornisa", X0 - 1.35, X0 + 0.1, cy - 2.3, cy + 2.3, 6.02, 0.9)
        self.c.caja("madera", (X0 - 1.21, cy, 1.5), (0.1, 2.3, 3.0))
        for s_ in (-1, 1):
            self.c.caja("cornisa", (X0 - 1.25, cy + s_ * 1.55, 2.2), (0.22, 0.5, 4.4))
        self.c.caja("luz", (X0 - 1.5, cy - 1.55, 3.3), (0.22, 0.22, 0.34))
        # casa de los virreyes
        hx, hy = (ix1 - ix0) / 2 - 0.5, (iy1 - iy0) / 2 - 1.6
        self.c.caja("cal", (cx, cy, 3.6), (hx * 2, hy * 2, 7.2))
        self.c.caja("zocalo", (cx, cy, 0.4), (hx * 2 + 0.12, hy * 2 + 0.12, 0.8))
        for z in (3.7, 7.2):
            self.c.caja("cornisa", (cx, cy, z), (hx * 2 + 0.5, hy * 2 + 0.5, 0.2))
        self.prisma("teja", cx - hx - 0.35, cx + hx + 0.35, cy - hy - 0.35, cy + hy + 0.35, 7.3, 1.7)
        self.c.caja("ladrillo", (cx + hx * 0.4, cy + hy * 0.5, 8.9), (0.6, 0.6, 1.8))
        for z in (2.1, 5.4):
            for k in range(3):
                for s_ in (-1, 1):
                    x = cx + (k - 1) * hx * 0.62
                    self.c.caja("luz" if self.rng.random() < 0.45 else "ventana", (x, cy + s_ * (hy + 0.01), z), (0.62, 0.05, 1.15))
                    self.c.caja("cornisa", (x, cy + s_ * (hy + 0.06), z + 0.72), (0.9, 0.16, 0.14))
                    self.c.caja("cornisa", (x, cy + s_ * (hy + 0.06), z - 0.66), (0.9, 0.18, 0.10))
            for k in range(4):
                for s_ in (-1, 1):
                    y = cy + (k - 1.5) * hy * 0.48
                    self.c.caja("luz" if self.rng.random() < 0.45 else "ventana", (cx + s_ * (hx + 0.01), y, z), (0.05, 0.62, 1.15))
                    self.c.caja("cornisa", (cx + s_ * (hx + 0.06), y, z + 0.72), (0.16, 0.9, 0.14))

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
        # barranca: baja hasta la tosca con cárcavas que abrió la lluvia; la costa no es una línea recta
        ruido = lambda x, y, e: comun.ruido(x * e, y * e)
        def suelo(x, y):
            """Alto del terreno de la costa (y del juego)."""
            if x < 48.0:
                f = max(0.0, (x - 44.3) / 3.7)
                z = top - 0.02 + (bajo + 0.12 - top) * (f ** 1.15)
                return z + (0.45 * ruido(x * 0.6, y, 0.55) + 0.16 * ruido(x, y, 1.6)) * math.sin(math.pi * min(1.0, f)) ** 0.7
            f = min(1.0, (x - 48.0) / 4.0)
            z = bajo + 0.12 + (RIO_Z - 0.15 - bajo - 0.12) * f if x < 52.0 else RIO_Z - 0.15 - 1.05 * (x - 52.0) / 18.0
            return z + (0.17 * ruido(x, y, 0.42) + 0.07 * ruido(x + 40, y, 1.3)) * min(1.0, (x - 47.9) * 2)
        xs = [44.3 + 3.7 * k / 7 for k in range(8)] + [48.0 + 0.6 * k for k in range(1, 11)] + [58.0, 70.0]
        y = ya
        while y < yb:
            for x0, x1 in zip(xs, xs[1:]):
                mat = "pasto" if x1 < 47.0 + 0.9 * ruido(3.0, y, 0.5) else "tosca"
                self.c.quad(mat, [(x0, -y, suelo(x0, y)), (x0, -y - 1.0, suelo(x0, y + 1.0)), (x1, -y - 1.0, suelo(x1, y + 1.0)), (x1, -y, suelo(x1, y))])
            y += 1.0
        for _ in range(620):
            t = self.rng.random()
            x = 44.4 + t * 3.7
            yy = self.rng.uniform(ya + 1, yb - 1)
            self.f.mata("pastito", (x, -yy, suelo(x, yy) - 0.04), self.rng.uniform(0.35, 0.85))
        for _ in range(160):
            self.f.mata("pastito", (self.rng.uniform(38.5, 43.8), -self.rng.uniform(ya + 1, yb - 1), -0.03), self.rng.uniform(0.2, 0.4))
        for k in range(58):                       # rocas escaneadas, medio hundidas en la tosca y el agua
            x = self.rng.triangular(47.8, 56.0, 50.0)
            y = self.rng.uniform(ya + 2, yb - 2)
            z = suelo(x, y)
            t = self.rng.choice([0.25, 0.35, 0.45, 0.6, 0.9])
            self.pieza("roca", x, -y, z - 0.16 * t, self.rng.uniform(0, 6.28), t, t * self.rng.uniform(0.45, 0.8))
        # lavanderas: tinas, ropa tendida sobre las piedras y en sogas
        for y0 in (-2.0, 9.0, 21.0, 33.0):
            self.ropa_en(48.5, 51.5, -y0, bajo - 0.2)
            for k in range(3):
                x = self.rng.uniform(48.6, 51.0)
                yy = -y0 - self.rng.uniform(1.0, 3.0)
                z = suelo(x, -yy)
                self.c.cilindro("madera_clara", (x, yy, z + 0.2), 0.35, 0.4, lados=10)
                self.c.cilindro("agua", (x, yy, z + 0.41), 0.3, 0.02, lados=10)
                self.c.caja(self.rng.choice(["blanco", "tela_1", "tela_3"]), (x + 0.8, yy, suelo(x + 0.8, -yy) + 0.05), (0.9, 0.6, 0.03), rot_z=self.rng.uniform(0, 3))
        # las carretas, los bueyes y los botes los pone el juego (assets/barcos)
        # rampa del fuerte y el fuerte
        self.fuerte(33.5, -30.0, 44.0, -14.5)

    # ------------------------------------------------------------------ piezas escaneadas
    def pieza(self, nombre, x, y, z=0.0, ang=0.0, esc=1.0, esc_z=None):
        """Anota una pieza de assets/piezas (coordenadas de Blender); el juego la instancia."""
        if isinstance(self.c, Elevado):
            z += self.c._z
        self.piezas.append({"n": nombre, "p": [round(x, 3), round(z, 3), round(-y, 3)], "r": round(ang, 3), "e": [round(esc, 3), round(esc_z or esc, 3)]})

    def limpiar_enterradas(self):
        """Saca las caras metidas adentro de los muros: al cortarlos quedaban a la vista como lajas sueltas."""
        def macizo(v):
            if not -0.05 < v.z < ALTO - 0.02:
                return False
            return all(self.solido(v.x + a, -v.y + b) for a in (-0.004, 0.004) for b in (-0.004, 0.004))
        n = 0
        for bm in self.c.mallas.values():
            malas = [f for f in bm.faces if all(macizo(v.co) for v in f.verts)]
            n += len(malas)
            bmesh.ops.delete(bm, geom=malas, context="FACES")
            # lo que quedó hundido unos centímetros se saca al ras: si no, asoma como un hilo claro en el corte
            for v in bm.verts:
                if macizo(v.co):
                    # hacia el lado donde de verdad termina el muro
                    for eje in (0, 1):
                        base = math.floor(v.co[eje]) + 0.5
                        d = min((base - MEDIO - v.co[eje], base + MEDIO - v.co[eje]), key=abs)
                        fuera = v.co.copy()
                        fuera[eje] += d + math.copysign(0.01, d)
                        if abs(d) < 0.09 and not self.solido(fuera.x, -fuera.y):
                            v.co[eje] += d + math.copysign(0.003, d)
                            break
        print("ENTERRADAS", n)

    def construir(self):
        self.suelo()
        self.muros()
        self.techos()
        self.azoteas()
        self.utileria()
        self.escaleras()
        self.vecindario()
        self.muebles()
        self.fachadas()
        self.verde()
        self.ciudad()
        self.limpiar_enterradas()
        objetos = self.c.crear_objetos("nivel", trozo=18.0) + self.f.crear_objetos("verde")
        for i, (p, d) in enumerate(self.luces):
            e = bpy.data.objects.new(f"resplandor_{i}", None)
            e.location = p
            e.rotation_euler = (0, 0, math.atan2(d[1], d[0]))
            bpy.context.scene.collection.objects.link(e)
        return objetos


# ---------------------------------------------------------------------- huella
PASO_HUELLA = 0.1
ESCALA_CANON = 0.8         # la misma que scripts/canon.gd
RADIOS_HUELLA = {"persona": 0.26, "jinete": 0.42, "carro": 0.60}
BLANDO = ("hojas", "pastito", "naranja", "agua", "barro")          # se atraviesa sin que se note


def huella(nivel, objetos, ruta):
    """Lo que de verdad ocupa cada cosa a la altura del cuerpo, medido sobre las mallas: por ahí no se camina.
    Se guarda ya engordada con el radio de quien pasa, en cuadraditos de 10 cm, para la calle y para las azoteas."""
    import base64
    import zlib
    import numpy as np
    tris = []

    def agregar(malla, matriz):
        malla.calc_loop_triangles()
        v = np.array([matriz @ x.co for x in malla.vertices], dtype=float)
        if len(malla.loop_triangles):
            t = np.array([x.vertices[:] for x in malla.loop_triangles])
            tris.append(v[t])

    for o in objetos:
        if not o.name.startswith("verde") and not any(b in o.name for b in BLANDO):
            agregar(o.data, o.matrix_world)
    moldes = {}
    for p in nivel.piezas:
        if p["n"] not in moldes:
            antes = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=os.path.join("assets/piezas", p["n"] + ".glb"))
            moldes[p["n"]] = next(o for o in bpy.data.objects if o not in antes and o.type == "MESH").data
        x, z, y = p["p"]
        m = comun.Matrix.Translation((x, -y, z)) @ comun.Matrix.Rotation(p["r"], 4, "Z") @ comun.Matrix.Diagonal((p["e"][0], p["e"][0], p["e"][1], 1.0))
        agregar(moldes[p["n"]], m)
    t = np.concatenate(tris)
    w, h = round(nivel.ancho / PASO_HUELLA), round(nivel.alto / PASO_HUELLA)
    dentro = (t[:, :, 0].max(1) > 0) & (t[:, :, 0].min(1) < nivel.ancho) & (-t[:, :, 1].min(1) > 0) & (-t[:, :, 1].max(1) < nivel.alto)
    t = t[dentro]
    salida = {"ancho": w, "alto": h, "paso": PASO_HUELLA, "radios": RADIOS_HUELLA}
    for capa, z0, z1 in (("calle", 0.28, 1.70), ("azotea", ALTO + 0.38, ALTO + 1.70)):
        ocupa = np.zeros((h, w), bool)
        for a, b, c in t[(t[:, :, 2].max(1) > z0) & (t[:, :, 2].min(1) < z1)]:
            n = max(1, int(math.ceil(max(np.linalg.norm(b - a), np.linalg.norm(c - a), np.linalg.norm(c - b)) / 0.05)))
            i, j = np.meshgrid(np.arange(n + 1), np.arange(n + 1))
            ok = i + j <= n
            i, j = i[ok] / n, j[ok] / n
            q = a + np.outer(i, b - a) + np.outer(j, c - a)
            q = q[(q[:, 2] > z0) & (q[:, 2] < z1)]
            cx, cy = np.floor(q[:, 0] / PASO_HUELLA).astype(int), np.floor(-q[:, 1] / PASO_HUELLA).astype(int)
            ok = (cx >= 0) & (cy >= 0) & (cx < w) & (cy < h)
            ocupa[cy[ok], cx[ok]] = True
        salida[capa] = {}
        for quien, r in RADIOS_HUELLA.items():
            k = int(math.ceil(r / PASO_HUELLA))
            gorda = np.zeros_like(ocupa)
            for dy in range(-k, k + 1):
                for dx in range(-k, k + 1):
                    if math.hypot(dx, dy) * PASO_HUELLA <= r:
                        ys, xs = np.nonzero(ocupa)
                        ys, xs = ys + dy, xs + dx
                        ok = (ys >= 0) & (xs >= 0) & (ys < h) & (xs < w)
                        gorda[ys[ok], xs[ok]] = True
            salida[capa][quien] = base64.b64encode(gorda.astype(np.uint8).tobytes()).decode()
            np.save("/tmp/huella_%s_%s.npy" % (capa, quien), np.stack([ocupa, gorda])) if os.environ.get("VER_HUELLA") else None
    with open(ruta, "w") as f:
        json.dump(salida, f)
    print("HUELLA", w, "x", h, len(t), "triangulos")


def main():
    args = comun.argumentos()
    ruta_mision, ruta_salida = args[0], args[1]
    comun.escena_vacia()
    capas, entidades = leer_mision(ruta_mision)
    nivel = Nivel(capas, entidades)
    objetos = nivel.construir()
    for o in objetos:
        if o.name.startswith("verde"):
            continue
        for poly in o.data.polygons:
            poly.use_smooth = False
    os.makedirs(os.path.dirname(os.path.abspath(ruta_salida)), exist_ok=True)
    comun.exportar_glb(ruta_salida)
    with open(os.path.splitext(ruta_salida)[0] + "_piezas.json", "w") as f:
        json.dump(nivel.piezas, f)
    print("PIEZAS", len(nivel.piezas))
    huella(nivel, objetos, os.path.splitext(ruta_salida)[0] + "_huella.json")
    verts = sum(len(o.data.vertices) for o in objetos)
    print(f"NIVEL OK: {len(objetos)} objetos, {verts} vertices -> {ruta_salida}")


if __name__ == "__main__":
    main()
