"""Mosquete, pistola, pala y porrón: lo que cada uno lleva en su hueso "arma".

Marco propio: Y hacia la boca (o la hoja), Z hacia la mira. En reposo van colgados del cuerpo;
las animaciones los pasan a las manos.
"""
import math

import numpy as np
from mathutils import Matrix, Vector

V = np.array


def cano(secciones, lados=10, eje=1):
    """Tubo por secciones elípticas (a lo largo, centro x, centro z, radio x, radio z), con tapas."""
    vs, fs = [], []
    for s in secciones:
        y, cx, cz, rx, rz = s
        for k in range(lados):
            a = 2 * math.pi * k / lados
            vs.append((cx + rx * math.cos(a), y, cz + rz * math.sin(a)))
    n = len(secciones)
    for i in range(n - 1):
        for k in range(lados):
            q = (k + 1) % lados
            fs.append((i * lados + k, (i + 1) * lados + k, (i + 1) * lados + q, i * lados + q))
    fs.append(tuple(range(lados)))
    fs.append(tuple((n - 1) * lados + k for k in reversed(range(lados))))
    return V(vs, float), fs


def tubo(y0, y1, r, x=0.0, z=0.0, lados=8, r1=None):
    r1 = r if r1 is None else r1
    return cano([(y0, x, z, r, r), (y1, x, z, r1, r1)], lados)


def bloque(c, m):
    cx, cy, cz = c
    a, b, d = (k / 2 for k in m)
    vs = V([(cx + i * a, cy + j * b, cz + k * d) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)], float)
    return vs, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]


def cinta(puntos, ancho, grueso=0.004):
    """Correa: una tira gruesa que pasa por los puntos (en el plano YZ)."""
    vs, fs = [], []
    p = V(puntos, float)
    for i, q in enumerate(p):
        t = p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]
        t /= np.linalg.norm(t)
        n = np.cross(t, (1, 0, 0))
        for s, g in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            vs.append(q + V([s * ancho / 2, 0, 0]) + n * g * grueso / 2)
    for i in range(len(p) - 1):
        for k in range(4):
            q = (k + 1) % 4
            fs.append((i * 4 + k, i * 4 + q, i * 4 + 4 + q, i * 4 + 4 + k))
    fs += [(3, 2, 1, 0), tuple(len(vs) - 4 + k for k in range(4))]
    return V(vs, float), fs


def torno(perfil, lados=16):
    """Pieza de alfarero: (altura, radio) alrededor de Z."""
    vs, fs = cano([(z, 0, 0, r, r) for z, r in perfil], lados)
    return V([(x, -z, y) for x, y, z in vs]), fs


def mosquete():
    r = []
    r.append(("madera", cano([(-0.402, 0, -0.078, 0.0225, 0.060), (-0.36, 0, -0.074, 0.0240, 0.060), (-0.25, 0, -0.056, 0.0225, 0.046), (-0.15, 0, -0.038, 0.0205, 0.033),
                              (-0.07, 0, -0.018, 0.0185, 0.0215), (-0.02, 0, -0.010, 0.0180, 0.0190), (0.03, 0, -0.004, 0.0225, 0.0250), (0.14, 0, -0.004, 0.0225, 0.0240),
                              (0.22, 0, -0.002, 0.0195, 0.0190), (0.60, 0, 0.0, 0.0170, 0.0160), (0.96, 0, 0.002, 0.0150, 0.0135)], 12), True))
    r.append(("hierro", tubo(0.045, 1.07, 0.0135, 0, 0.0150, 10, 0.0105), True))
    r.append(("hierro", tubo(0.30, 1.03, 0.0035, 0, -0.0135, 5), True))                         # baqueta
    r.append(("bronce", cano([(-0.408, 0, -0.078, 0.0235, 0.062), (-0.396, 0, -0.078, 0.0240, 0.0615)], 12), False))
    for y, k in ((0.31, 0.0215), (0.58, 0.0200), (0.86, 0.0180)):
        r.append(("bronce", cano([(y, 0, 0.002, k, k + 0.004), (y + 0.020, 0, 0.002, k, k + 0.004)], 10), False))
    # llave de chispa: platina, cazoleta, pie de gato y rastrillo
    r.append(("hierro", bloque((0.0225, 0.060, 0.002), (0.006, 0.130, 0.024)), False))
    r.append(("bronce", bloque((0.0290, 0.082, 0.014), (0.012, 0.022, 0.008)), False))
    r.append(("hierro", cano([(0.030, 0.0275, 0.010, 0.004, 0.007), (0.034, 0.0275, 0.034, 0.004, 0.006), (0.050, 0.0275, 0.046, 0.004, 0.006), (0.060, 0.0275, 0.044, 0.003, 0.004)], 6), False))
    r.append(("hierro", bloque((0.0275, 0.092, 0.036), (0.012, 0.005, 0.038)), False))
    # guardamonte y gatillo
    r.append(("bronce", cinta([(0, -0.055, -0.030), (0, -0.030, -0.046), (0, 0.005, -0.056), (0, 0.040, -0.052), (0, 0.066, -0.030)], 0.012, 0.004), False))
    r.append(("hierro", bloque((0, 0.006, -0.036), (0.004, 0.005, 0.026)), False))
    # portafusil de cuero blanco
    r.append(("blanco", cinta([(0, -0.17, -0.076), (0, -0.05, -0.094), (0, 0.12, -0.098), (0, 0.32, -0.074), (0, 0.50, -0.036), (0, 0.585, -0.018)], 0.024, 0.0035), True))
    # bayoneta de cubo
    r.append(("hierro", tubo(1.015, 1.085, 0.0145, 0, 0.0150, 8), True))
    r.append(("hierro", cano([(1.055, 0.018, 0.015, 0.004, 0.006), (1.095, 0.030, 0.015, 0.005, 0.008), (1.38, 0.030, 0.015, 0.0035, 0.0065), (1.455, 0.030, 0.015, 0.0006, 0.0008)], 4), False))
    return r


def carabina():
    """El mosquete de la caballería: mismo mecanismo, un tercio más corto y sin bayoneta."""
    r = []
    for mat, (vs, fs), s in mosquete()[:-2]:
        vs = V(vs, float).copy()
        k = vs[:, 1] > 0.12
        vs[k, 1] = 0.12 + (vs[k, 1] - 0.12) * 0.58
        r.append((mat, (vs, fs), s))
    return r


def pistola():
    r = []
    r.append(("madera", cano([(-0.110, 0, -0.105, 0.018, 0.018), (-0.092, 0, -0.082, 0.0155, 0.020), (-0.060, 0, -0.045, 0.0145, 0.022), (-0.025, 0, -0.016, 0.0155, 0.020),
                              (0.03, 0, -0.004, 0.0165, 0.0165), (0.14, 0, -0.002, 0.0145, 0.0130), (0.225, 0, 0.0, 0.0125, 0.0110)], 10), True))
    r.append(("hierro", tubo(-0.010, 0.255, 0.0115, 0, 0.0125, 9, 0.0100), True))
    r.append(("bronce", cano([(-0.126, 0, -0.112, 0.013, 0.013), (-0.114, 0, -0.106, 0.0205, 0.0205), (-0.104, 0, -0.099, 0.0190, 0.0195)], 10), True))
    r.append(("hierro", bloque((0.0170, 0.012, 0.0), (0.005, 0.085, 0.018)), False))
    r.append(("hierro", cano([(-0.012, 0.0205, 0.006, 0.003, 0.005), (-0.008, 0.0205, 0.024, 0.003, 0.005), (0.004, 0.0205, 0.032, 0.003, 0.004)], 6), False))
    r.append(("hierro", bloque((0.0205, 0.030, 0.026), (0.009, 0.004, 0.026)), False))
    r.append(("bronce", cinta([(0, -0.045, -0.040), (0, -0.030, -0.052), (0, 0.0, -0.052), (0, 0.022, -0.036), (0, 0.030, -0.016)], 0.009, 0.003), False))
    r.append(("bronce", cano([(0.150, 0, 0.004, 0.0165, 0.019), (0.164, 0, 0.004, 0.0165, 0.019)], 10), False))
    return r


def pala():
    r = []
    r.append(("madera_clara", cano([(-0.53, 0, 0, 0.0155, 0.0155), (-0.2, 0.001, 0.001, 0.0170, 0.0170), (0.2, -0.001, 0, 0.0175, 0.0175), (0.50, 0, 0, 0.0170, 0.0170)], 9), True))
    vs, fs = tubo(-0.075, 0.075, 0.0165, 0, 0, 8)
    r.append(("madera_clara", (V([(y, x - 0.53, z) for x, y, z in vs]), [f[::-1] for f in fs]), True))
    r.append(("hierro", tubo(0.38, 0.55, 0.0195, 0, 0, 9, 0.0225), True))
    # hoja apenas cóncava, con el filo en punta redonda
    arr, n = [], 8
    for y, w, h in ((0.53, 0.050, 0.004), (0.555, 0.093, 0.010), (0.66, 0.096, 0.016), (0.76, 0.088, 0.016), (0.82, 0.060, 0.010), (0.855, 0.018, 0.004)):
        for cara in (1, -1):
            for k in range(n + 1):
                x = -1 + 2 * k / n
                arr.append((x * w, y, h * (x * x) + cara * 0.0035 * (1 - 0.6 * x * x)))
    m = n + 1
    fs = []
    for i in range(5):
        for k in range(n):
            a, b = i * 2 * m + k, (i + 1) * 2 * m + k
            fs += [(a, a + 1, b + 1, b), (a + m, b + m, b + m + 1, a + m + 1)]
        for k, inv in ((0, 1), (n, 0)):
            a, b = i * 2 * m + k, (i + 1) * 2 * m + k
            q = (a, b, b + m, a + m)
            fs.append(q if inv else q[::-1])
    u = 5 * 2 * m
    fs += [(k + 1, k, k + m, k + m + 1) for k in range(n)] + [(u + k, u + k + 1, u + k + m + 1, u + k + m) for k in range(n)]
    r.append(("hierro", (V(arr, float), fs), False))
    return r


def porron():
    r = [("terracota", torno([(-0.135, 0.050), (-0.130, 0.062), (-0.06, 0.098), (0.0, 0.104), (0.05, 0.088), (0.085, 0.052), (0.105, 0.030), (0.125, 0.028), (0.140, 0.036), (0.146, 0.034), (0.135, 0.022)], 16), True)]
    for s in (1, -1):
        vs, fs = cano([(0.0, 0.050, 0.092, 0.008, 0.010), (0.014, 0.082, 0.108, 0.008, 0.010), (0.034, 0.090, 0.088, 0.008, 0.010), (0.040, 0.084, 0.055, 0.008, 0.010)], 6)
        r.append(("terracota", (V([(s * x, 0.0 + (y - 0.02) * 0.2, z) for x, y, z in vs]), fs), True))
    r.append(("cuero", torno([(0.052, 0.090), (0.064, 0.080)], 16), False))
    return r


def orientar(vs, fs):
    """Caras hacia afuera: volumen positivo."""
    vol = 0.0
    c = vs.mean(0)
    for f in fs:
        a = vs[f[0]] - c
        for i in range(1, len(f) - 1):
            vol += np.dot(a, np.cross(vs[f[i]] - c, vs[f[i + 1]] - c))
    return fs if vol > 0 else [f[::-1] for f in fs]


def colgar(m, piezas, reposo, padre="DEF-spine.003"):
    """Agrega el arma al muñeco: 'reposo' es el marco donde descansa sobre el cuerpo."""
    m.arma = (reposo.copy(), padre)
    r = V(reposo)
    for mat, (vs, fs), s in piezas:
        fs = orientar(vs, fs)
        m.partes.append((mat, vs @ r[:3, :3].T + r[:3, 3], fs, {"arma": np.ones(len(vs))}, s, None, None))
