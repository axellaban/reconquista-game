"""Pinta las texturas del juego: todas propias, sin costuras y con mipmaps.

    python3 herramientas/texturas.py assets/texturas

De cada material salen dos imágenes:
  <nombre>_color.webp   RGB: pigmento (multiplica el color del material; 0,5 = neutro) · A: altura
  <nombre>_relieve.webp RG: normal · B: brillo (mojado, pulido) 
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SAL = sys.argv[1] if len(sys.argv) > 1 else "assets/texturas"


# ------------------------------------------------------------------ ruido sin costuras
def reticula(n, f, semilla):
    """Ruido de valor periódico con f (fx, fy) celdas a lo ancho y alto."""
    fx, fy = (f, f) if np.isscalar(f) else f
    r = np.random.default_rng(semilla).random((fy, fx))
    x = np.arange(n) * fx / n
    y = np.arange(n) * fy / n
    xi, yi = x.astype(int), y.astype(int)
    u, v = x - xi, y - yi
    u = u * u * u * (u * (u * 6 - 15) + 10)
    v = (v * v * v * (v * (v * 6 - 15) + 10))[:, None]
    a = r[np.ix_(yi % fy, xi % fx)]
    b = r[np.ix_(yi % fy, (xi + 1) % fx)]
    c = r[np.ix_((yi + 1) % fy, xi % fx)]
    d = r[np.ix_((yi + 1) % fy, (xi + 1) % fx)]
    return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v


def fbm(n, f, oct=5, semilla=0, k=0.5):
    fx, fy = (f, f) if np.isscalar(f) else f
    s, a, t = 0, 1.0, 0
    for i in range(oct):
        if max(fx, fy) * 2 ** i > n // 2:
            break
        s = s + a * reticula(n, (fx * 2 ** i, fy * 2 ** i), semilla * 31 + i)
        t += a
        a *= k
    s = s / t
    return (s - s.min()) / (s.max() - s.min())


def voronoi(n, puntos):
    """Distancias a los dos puntos más cercanos (periódico) y el índice del primero."""
    y, x = np.mgrid[0:n, 0:n] / n
    d1 = np.full((n, n), 9.0)
    d2 = np.full((n, n), 9.0)
    ide = np.zeros((n, n), int)
    for i, (px, py) in enumerate(puntos):
        dx = np.abs(x - px)
        dy = np.abs(y - py)
        dx = np.minimum(dx, 1 - dx)
        dy = np.minimum(dy, 1 - dy)
        d = np.sqrt(dx * dx + dy * dy)
        cerca = d < d1
        d2 = np.where(cerca, d1, np.minimum(d2, d))
        d1 = np.where(cerca, d, d1)
        ide = np.where(cerca, i, ide)
    return d1, d2, ide


def puntos_grilla(k, semilla, jitter=0.8):
    r = np.random.default_rng(semilla)
    p = []
    for j in range(k):
        for i in range(k):
            p.append((((i + 0.5 + (r.random() - 0.5) * jitter + 0.5 * (j % 2)) / k) % 1, ((j + 0.5 + (r.random() - 0.5) * jitter) / k) % 1))
    return p


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def deformar(img, dx, dy):
    n = img.shape[0]
    y, x = np.mgrid[0:n, 0:n]
    xs, ys = x + dx, y + dy
    x0, y0 = np.floor(xs).astype(int), np.floor(ys).astype(int)
    fx, fy = xs - x0, ys - y0
    if img.ndim == 3:
        fx, fy = fx[..., None], fy[..., None]
    g = lambda a, b: img[b % n, a % n]
    return (g(x0, y0) * (1 - fx) + g(x0 + 1, y0) * fx) * (1 - fy) + (g(x0, y0 + 1) * (1 - fx) + g(x0 + 1, y0 + 1) * fx) * fy


def tinte(m, rgb):
    return m[..., None] * np.array(rgb)[None, None]


def mezclar(a, b, k):
    return a * (1 - k[..., None]) + b * k[..., None]


# ------------------------------------------------------------------ salida
def guardar(nombre, mult, alto, metros, hondo=0.02, brillo=None, calidad=88):
    """mult: multiplicador lineal RGB (1 = color del material). alto: 0..1. hondo: relieve en metros."""
    n = alto.shape[0]
    m = np.clip(mult / 2.0, 0, 1)
    srgb = np.where(m <= 0.0031308, m * 12.92, 1.055 * np.power(np.maximum(m, 1e-6), 1 / 2.4) - 0.055)
    a = np.clip(alto, 0, 1)
    rgba = np.dstack([srgb, a])
    Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA").save(f"{SAL}/{nombre}_color.webp", quality=calidad, method=6, exact=True, alpha_quality=80)
    px = metros / n
    dx = (np.roll(alto, -1, 1) - np.roll(alto, 1, 1)) * hondo / (2 * px)
    dy = (np.roll(alto, -1, 0) - np.roll(alto, 1, 0)) * hondo / (2 * px)
    l = np.sqrt(dx * dx + dy * dy + 1)
    b = np.zeros_like(alto) if brillo is None else brillo
    nor = np.dstack([-dx / l * 0.5 + 0.5, -dy / l * 0.5 + 0.5, np.clip(b, 0, 1)])
    Image.fromarray((nor * 255 + 0.5).astype(np.uint8), "RGB").save(f"{SAL}/{nombre}_relieve.webp", quality=90, method=6)
    print(f"  {nombre}: {n} px, {metros} m, media {mult.mean():.2f}")


# ------------------------------------------------------------------ materiales
def revoque():
    n, T = 1024, 6.0
    llana = fbm(n, (5, 14), 4, 1)                # pasadas de llana, casi horizontales
    grano = fbm(n, 90, 3, 2)
    mancha = fbm(n, 3, 5, 3)
    nube = fbm(n, 7, 5, 4)
    d1, d2, _ = voronoi(n, puntos_grilla(5, 5, 1.0))
    desvio = fbm(n, 12, 4, 6)
    borde = deformar(d2 - d1, (desvio - 0.5) * 90, (fbm(n, 12, 4, 7) - 0.5) * 90)
    grieta = (1 - suave(0.0, 0.0055, borde)) * suave(0.52, 0.68, fbm(n, 4, 3, 8))
    alto = 0.55 + (llana - 0.5) * 0.5 + (grano - 0.5) * 0.16 + (nube - 0.5) * 0.3 - grieta * 0.45
    k = 1.0 + (mancha - 0.5) * 0.18 + (nube - 0.5) * 0.12 + (llana - 0.5) * 0.10 + (grano - 0.5) * 0.06
    mult = tinte(k, (1.0, 1.0, 1.0))
    humedad = suave(0.58, 0.85, fbm(n, 4, 5, 9))
    mult = mezclar(mult, mult * np.array([0.82, 0.80, 0.74]), humedad * 0.6)
    mult = mezclar(mult, mult * 0.45, grieta * 0.8)
    guardar("revoque", mult, alto, T, 0.022)


def _hilada(n, cols, filas, junta_x, junta_y, traba, semilla, redondeo=0.25):
    """Aparejo de ladrillos: devuelve máscara 0..1 (1 = cara del ladrillo), ids y coords locales."""
    y, x = np.mgrid[0:n, 0:n] / n
    wx = (fbm(n, 9, 4, semilla) - 0.5) * 0.006
    wy = (fbm(n, 9, 4, semilla + 1) - 0.5) * 0.006
    fy = ((y + wy) % 1) * filas
    fila = np.floor(fy).astype(int) % filas
    fx = ((x + wx) % 1) * cols + traba * (fila % 2)
    col = np.floor(fx).astype(int) % cols
    u, v = fx - np.floor(fx), fy - np.floor(fy)
    rng = np.random.default_rng(semilla + 2)
    ju = junta_x * (0.8 + 0.5 * rng.random((filas, cols)))[fila, col]
    jv = junta_y * (0.8 + 0.5 * rng.random((filas, cols)))[fila, col]
    bu = np.minimum(u, 1 - u) / ju
    bv = np.minimum(v, 1 - v) / jv
    # esquinas redondeadas
    d = np.minimum(bu, bv)
    esquina = np.sqrt(np.clip(2 - bu, 0, 2) ** 2 + np.clip(2 - bv, 0, 2) ** 2)
    d = np.minimum(d, 2.4 - esquina * 0.9)
    cara = suave(0.35, 1.25, d)
    return cara, rng.random((filas, cols, 4))[fila, col], u, v


def ladrillo():
    n, T = 1024, 3.0
    cara, r, u, v = _hilada(n, 10, 24, 0.035, 0.085, 0.5, 20)
    grano = fbm(n, 60, 4, 23)
    poro = suave(0.72, 0.85, fbm(n, 110, 2, 24))
    quemado = suave(0.8, 0.95, r[..., 1])
    k = 0.78 + r[..., 0] * 0.42 + (grano - 0.5) * 0.3
    lad = tinte(k, (1.0, 1.0, 1.0)) * (1 + (r[..., 2:3] - 0.5) * np.array([0.05, 0.22, 0.25]))
    lad = mezclar(lad, lad * np.array([0.55, 0.52, 0.6]), quemado * 0.8)
    lad = mezclar(lad, lad * 0.6, poro * 0.7)
    mort = tinte(0.95 + (fbm(n, 50, 3, 25) - 0.5) * 0.4, (0.95, 1.45, 1.7))
    mult = mezclar(mort, lad, cara)
    alto = cara * (0.72 + (r[..., 3] - 0.5) * 0.22 + (grano - 0.5) * 0.2 - poro * 0.2) + (1 - cara) * 0.22
    guardar("ladrillo", mult, alto, T, 0.022, cara * 0.25)


def azotea():
    """Tejuelas de la azotea: juntas finas de cal, gastadas por la lluvia y con verdín."""
    n, T = 1024, 4.0
    cara, r, u, v = _hilada(n, 14, 14, 0.028, 0.028, 0.5, 40)
    grano = fbm(n, 70, 4, 43)
    k = 0.86 + r[..., 0] * 0.26 + (grano - 0.5) * 0.22
    lad = tinte(k, (1, 1, 1)) * (1 + (r[..., 2:3] - 0.5) * np.array([0.04, 0.12, 0.16]))
    lava = fbm(n, 3, 5, 44)
    junta = tinte(np.full((n, n), 0.72), (1.0, 1.08, 1.12))
    mult = mezclar(junta, lad, np.clip(cara + suave(0.55, 0.8, fbm(n, 5, 4, 45)) * 0.5, 0, 1))
    verdin = suave(0.62, 0.85, fbm(n, 4, 6, 46)) * (0.45 + 0.55 * (1 - cara))
    mult = mezclar(mult, mult * np.array([0.62, 0.78, 0.55]), verdin * 0.75)
    mult *= (0.9 + lava * 0.2)[..., None]
    alto = cara * (0.62 + (r[..., 3] - 0.5) * 0.16 + (grano - 0.5) * 0.16) + (1 - cara) * 0.36
    guardar("azotea", mult, alto, T, 0.012, cara * (0.25 + 0.5 * suave(0.5, 0.8, fbm(n, 4, 4, 47))))


def baldosa():
    n, T = 1024, 3.2
    cara, r, u, v = _hilada(n, 8, 8, 0.02, 0.02, 0.0, 50)
    y, x = np.mgrid[0:n, 0:n] * 8 // n
    damero = ((x + y) % 2).astype(float)
    grano = fbm(n, 50, 4, 53)
    gasto = suave(0.45, 0.8, fbm(n, 5, 5, 54))
    k = 0.92 + (r[..., 0] - 0.5) * 0.2 + (grano - 0.5) * 0.2 - damero * 0.16 + gasto * 0.12
    mult = mezclar(tinte(np.full((n, n), 0.5), (1, 1, 1)), tinte(k, (1, 1, 1)) * (1 + (r[..., 2:3] - 0.5) * np.array([0.03, 0.12, 0.14])), cara)
    alto = cara * (0.7 + (r[..., 3] - 0.5) * 0.1 + (grano - 0.5) * 0.12) + (1 - cara) * 0.3
    guardar("baldosa", mult, alto, T, 0.01, cara * (0.35 + 0.3 * gasto))


def barro():
    n, T = 1024, 8.0
    base = fbm(n, 5, 7, 60, 0.55)
    terron = fbm(n, 26, 5, 61, 0.6)
    fino = fbm(n, 120, 2, 62)
    # guijarros sueltos
    d1, d2, ide = voronoi(n, [tuple(p) for p in np.random.default_rng(63).random((420, 2))])
    rad = np.random.default_rng(64).uniform(0.002, 0.0068, 420)[ide]
    ped = 1 - suave(rad * 0.75, rad, d1)
    dom = np.sqrt(np.clip(1 - (d1 / rad) ** 2, 0, 1))
    tono_p = np.random.default_rng(65).uniform(0.85, 1.6, 420)[ide]
    k = 0.82 + (base - 0.5) * 0.45 + (terron - 0.5) * 0.35 + (fino - 0.5) * 0.12
    mult = tinte(k, (1.0, 1.0, 1.0))
    seco = suave(0.5, 0.8, fbm(n, 6, 5, 66))
    mult = mezclar(mult, mult * np.array([1.18, 1.14, 1.05]), seco)
    mult = mezclar(mult, tinte(tono_p, (0.95, 1.05, 1.2)), ped * 0.8)
    alto = 0.12 + base * 0.45 + terron * 0.3 + fino * 0.05 + ped * dom * 0.18
    guardar("barro", mult, alto, T, 0.10, (1 - seco) * 0.35 + ped * 0.3)


def madera():
    n, T = 1024, 1.8
    tablas = 9
    y, x = np.mgrid[0:n, 0:n] / n
    fx = x * tablas
    t = np.floor(fx).astype(int) % tablas
    u = fx - np.floor(fx)
    r = np.random.default_rng(70).random((tablas, 4))[t]
    veta = np.zeros((n, n))
    ond = fbm(n, (18, 3), 4, 71)
    for i in range(tablas):
        campo = fbm(n, (40, 2), 5, 72 + i)
        veta = np.where(t == i, campo, veta)
    anillo = 0.5 + 0.5 * np.sin((u * 7 + ond * 5 + r[..., 0] * 9) * 6.283)
    fibra = fbm(n, (170, 5), 2, 90)
    junta = 1 - suave(0.0, 0.055, np.minimum(u, 1 - u))
    k = 0.72 + r[..., 1] * 0.3 + (veta - 0.5) * 0.5 + anillo * 0.12 + (fibra - 0.5) * 0.28
    mult = tinte(k, (1, 1, 1)) * (1 + (r[..., 2:3] - 0.5) * np.array([0.0, 0.1, 0.18]))
    # clavos en los cabezales
    for i in range(tablas):
        for yy in (0.08, 0.58):
            for du in (0.25, 0.75):
                d = np.hypot((x - (i + du) / tablas), (y - yy - (i % 3) * 0.01)) * T
                mult = mezclar(mult, np.full((n, n, 3), 0.22), 1 - suave(0.007, 0.012, d))
    mult = mezclar(mult, mult * 0.28, junta)
    alto = 0.6 + (veta - 0.5) * 0.4 + (fibra - 0.5) * 0.3 + anillo * 0.06 - junta * 0.55
    guardar("madera", mult, alto, T, 0.012, np.full((n, n), 0.12))


def piedra():
    n, T = 1024, 4.0
    d1, d2, ide = voronoi(n, puntos_grilla(8, 100, 0.75))
    des = (fbm(n, 14, 4, 101) - 0.5) * 26, (fbm(n, 14, 4, 102) - 0.5) * 26
    e = deformar(d2 - d1, *des)
    ide = np.round(deformar(ide.astype(float), np.round(des[0]), np.round(des[1]))).astype(int)
    r = np.random.default_rng(103).random((64, 3))[ide % 64]
    cara = suave(0.004, 0.02, e)
    grano = fbm(n, 40, 5, 104)
    k = 0.78 + r[..., 0] * 0.4 + (grano - 0.5) * 0.4
    pie = tinte(k, (1, 1, 1)) * (1 + (r[..., 1:2] - 0.5) * np.array([0.12, 0.05, -0.1]))
    mult = mezclar(tinte(np.full((n, n), 0.62), (1.1, 1.05, 0.95)), pie, cara)
    musgo = suave(0.6, 0.85, fbm(n, 5, 6, 105))
    mult = mezclar(mult, mult * np.array([0.7, 0.86, 0.6]), musgo * 0.6)
    alto = suave(0.0, 0.06, e) * 0.6 + (grano - 0.5) * 0.3 + 0.2 + (r[..., 2] - 0.5) * 0.15
    guardar("piedra", mult, alto, T, 0.05, cara * 0.3)


def tosca():
    """La tosca de la costa: placas de roca blanda en capas, no adoquines."""
    n, T = 1024, 8.0
    capa = fbm(n, 4, 6, 110, 0.55)
    escal = capa * 6
    piso = np.floor(escal)
    fr = escal - piso
    grano = fbm(n, 34, 5, 111)
    labio = 1 - suave(0.0, 0.10, fr)
    k = 0.8 + ((piso * 0.37) % 1) * 0.22 + (grano - 0.5) * 0.4
    mult = tinte(k, (1, 1, 1))
    mult = mezclar(mult, mult * 0.45, labio * 0.8)
    alga = suave(0.55, 0.8, fbm(n, 6, 6, 112))
    mult = mezclar(mult, mult * np.array([0.62, 0.85, 0.55]), alga * 0.7)
    alto = (piso + suave(0, 0.2, fr)) / 7 + (grano - 0.5) * 0.12
    guardar("tosca", mult, alto, T, 0.22, 0.25 + alga * 0.5)


def teja():
    """Tejas musleras: canal y cobija, cada hilada pisa a la de abajo. v crece hacia abajo."""
    n, T = 1024, 1.92
    cols, filas = 8, 5
    y, x = np.mgrid[0:n, 0:n] / n
    fx = x * cols
    c = np.floor(fx).astype(int) % cols
    u = fx - np.floor(fx)
    desf = np.random.default_rng(120).random(cols)[c] * 0.35
    fy = y * filas + desf
    f = np.floor(fy).astype(int) % filas
    v = fy - np.floor(fy)
    r = np.random.default_rng(121).random((filas, cols, 4))[f, c]
    # cobija: medio caño angosto que se afina hacia arriba; entre cobijas, la canal en sombra
    ancho = 0.36 + 0.05 * v
    du = np.abs(u - 0.5) / ancho
    cob = np.sqrt(np.clip(1 - du * du, 0, 1))
    es = (du < 1).astype(float)
    canal = np.clip(np.abs(u - 0.5) - ancho, 0, 1) / 0.15
    grano = fbm(n, 60, 4, 122)
    # boca de la teja (abajo): el borde grueso proyecta sombra sobre la de abajo
    boca = suave(0.93, 0.985, v)
    sombra = 1 - suave(0.0, 0.14, v)
    k = (0.75 + r[..., 0] * 0.45 + (grano - 0.5) * 0.3) * (0.62 + 0.42 * cob)
    tej = tinte(k, (1, 1, 1)) * (1 + (r[..., 1:2] - 0.5) * np.array([0.08, 0.3, 0.32]))
    tej = mezclar(tej, tej * 1.25, boca * 0.5)
    tej = mezclar(tej, tej * 0.42, sombra * 0.9)
    can = tinte(0.26 + 0.1 * (1 - canal), (1.0, 0.95, 0.95))
    mult = mezclar(can, tej, es)
    liquen = suave(0.58, 0.8, fbm(n, 6, 6, 123)) * (0.4 + 0.6 * cob)
    mult = mezclar(mult, tinte(0.85 + grano * 0.4, (0.72, 1.35, 1.25)), liquen * 0.5)
    alto = es * (0.3 + cob * 0.55 + v * 0.14 + (grano - 0.5) * 0.06) + (1 - es) * 0.1
    guardar("teja", mult, alto, T, 0.075, es * 0.45)


def pasto():
    n, T = 1024, 4.0
    img = Image.new("RGB", (n, n), (70, 70, 70))
    d = ImageDraw.Draw(img)
    r = np.random.default_rng(130)
    for i in range(26000):
        x, y = r.random(2) * n
        a = r.normal(-1.57, 0.55)
        l = r.uniform(8, 26)
        g = int(np.clip(60 + i / 26000 * 90 + r.normal(0, 22), 25, 230))
        dx, dy = np.cos(a) * l, np.sin(a) * l
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                if -40 < x + ox < n + 40 and -40 < y + oy < n + 40:
                    d.line([(x + ox, y + oy), (x + ox + dx, y + oy + dy)], fill=(g, min(255, int(g * r.uniform(1.0, 1.06))), int(g * 0.9)), width=2)
    a = np.asarray(img).astype(float) / 128.0
    mata = fbm(n, 5, 5, 131)
    a = a * (0.7 + mata * 0.6)[..., None]
    a = mezclar(a, a * np.array([1.35, 1.12, 0.8]), suave(0.55, 0.8, fbm(n, 4, 5, 132)))
    guardar("pasto", a, np.clip(a.mean(2) / 2, 0, 1), T, 0.08)


def paja():
    n, T = 1024, 2.0
    img = Image.new("L", (n, n), 60)
    d = ImageDraw.Draw(img)
    r = np.random.default_rng(140)
    for i in range(9000):
        x, y = r.random(2) * n
        a = r.normal(1.57, 0.16)
        l = r.uniform(60, 190)
        g = int(np.clip(60 + i / 9000 * 100 + r.normal(0, 26), 20, 250))
        dx, dy = np.cos(a) * l, np.sin(a) * l
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                if -200 < x + ox < n + 200 and -200 < y + oy < n + 200:
                    d.line([(x + ox, y + oy), (x + ox + dx, y + oy + dy)], fill=g, width=3)
    a = np.asarray(img).astype(float) / 128.0
    guardar("paja", tinte(a, (1, 1, 1)), np.clip(a / 2, 0, 1), T, 0.03)


def tela():
    n, T = 512, 1.2
    y, x = np.mgrid[0:n, 0:n]
    trama = 0.5 + 0.25 * np.sin(x * 2 * np.pi * 96 / n) + 0.25 * np.sin(y * 2 * np.pi * 96 / n)
    plie = fbm(n, (5, 2), 4, 150)
    k = 0.82 + (trama - 0.5) * 0.22 + (plie - 0.5) * 0.5
    guardar("tela", tinte(k, (1, 1, 1)), plie * 0.8 + trama * 0.1, T, 0.09)


def macro():
    """Ruidos suaves en RGBA: variación a gran escala, charcos, humedad y manchas."""
    n = 512
    can = [fbm(n, 4, 6, 200), fbm(n, 6, 5, 201, 0.45), fbm(n, 9, 6, 202), fbm(n, (6, 3), 6, 203, 0.6)]
    Image.fromarray((np.dstack(can) * 255).astype(np.uint8), "RGBA").save(f"{SAL}/macro.png")


# ------------------------------------------------------------------ follaje (con transparencia)
def _hoja(d, x, y, largo, ang, ancho, col, nervio):
    pts = []
    for i in range(13):
        t = i / 12
        w = np.sin(np.pi * t ** 0.8) * ancho * largo
        pts.append((t * largo, w))
    for i in range(12, -1, -1):
        t = i / 12
        w = np.sin(np.pi * t ** 0.8) * ancho * largo
        pts.append((t * largo, -w))
    c, s = np.cos(ang), np.sin(ang)
    q = [(x + a * c - b * s, y + a * s + b * c) for a, b in pts]
    d.polygon(q, fill=col)
    d.line([(x, y), (x + largo * c, y + largo * s)], fill=nervio, width=3)


def follaje(nombre, semilla, cant, largo, ancho, dispersion=0.36, colgante=False):
    """Atlas de 2x2 ramilletes. RGB = tono (0,5 neutro), A = recorte."""
    n = 1024
    m = n // 2
    r = np.random.default_rng(semilla)
    atlas = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    for q in range(4):
        im = Image.new("RGBA", (m, m), (96, 96, 96, 0))
        d = ImageDraw.Draw(im)
        if not colgante:
            for k in range(5):
                a = r.uniform(0, 6.283)
                d.line([(m / 2, m / 2), (m / 2 + np.cos(a) * m * 0.32, m / 2 + np.sin(a) * m * 0.32)], fill=(60, 52, 40, 255), width=5)
        for i in range(cant):
            if colgante:
                x = r.uniform(0.15, 0.85) * m
                y = r.uniform(0.02, 0.72) * m
                a = 1.57 + r.normal(0, 0.28)
            else:
                rad = np.sqrt(r.random()) * dispersion * m
                a0 = r.uniform(0, 6.283)
                x, y = m / 2 + np.cos(a0) * rad, m / 2 + np.sin(a0) * rad
                a = a0 + r.normal(0, 0.7)
            L = largo * m * r.uniform(0.7, 1.25)
            fx, fy = x + np.cos(a) * L, y + np.sin(a) * L
            if not (4 < fx < m - 4 and 4 < fy < m - 4):
                continue
            g = int(np.clip(70 + 95 * i / cant + r.normal(0, 14), 40, 220))
            col = (int(g * r.uniform(0.9, 1.08)), g, int(g * r.uniform(0.78, 0.95)), 255)
            _hoja(d, x, y, L, a, ancho, col, (int(g * 1.2) if g < 200 else 240, min(255, int(g * 1.22)), g, 255))
        atlas.paste(im, ((q % 2) * m, (q // 2) * m))
    # sangrar el color bajo la transparencia para que los mipmaps no hagan halo oscuro
    a = np.asarray(atlas).astype(float)
    rgb, al = a[..., :3].copy(), a[..., 3:] / 255
    bor = Image.fromarray(a.astype(np.uint8), "RGBA")
    acum, peso = rgb * al, al.copy()
    for s in (4, 12, 40):
        ac = np.dstack([np.asarray(Image.fromarray(np.clip(rgb[..., c] * al[..., 0], 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(s))).astype(float) for c in range(3)])
        pe = np.asarray(Image.fromarray((al[..., 0] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(s))).astype(float)[..., None] / 255
        falta = peso < 0.02
        acum = np.where(falta, ac, acum)
        peso = np.where(falta, pe, peso)
    rgb = np.where(peso > 0.004, acum / np.maximum(peso, 0.004), 105)
    Image.fromarray(np.dstack([np.clip(rgb, 0, 255), al * 255]).astype(np.uint8), "RGBA").save(f"{SAL}/{nombre}.webp", quality=90, method=6, exact=True)
    print(f"  {nombre}: atlas de follaje")


def pastito():
    """Matas de pasto y yuyos para el pie de los muros. Atlas 4x1."""
    n, m = 1024, 256
    r = np.random.default_rng(170)
    im = Image.new("RGBA", (n, m), (100, 105, 90, 0))
    d = ImageDraw.Draw(im)
    for q in range(4):
        for i in range(46):
            x = (q + r.uniform(0.3, 0.7)) * m
            a = r.normal(0, 0.42)
            h = r.uniform(0.35, 0.92) * m
            g = int(np.clip(60 + i * 2.6 + r.normal(0, 14), 40, 220))
            pts_i, pts_d = [], []
            for k in range(9):
                t = k / 8
                px = x + np.sin(a) * h * t * t * 0.75 + a * 20 * t
                py = m - h * t * np.cos(a * t)
                w = 5.0 * (1 - t) + 0.4
                pts_i.append((np.clip(px - w, q * m + 2, (q + 1) * m - 2), py))
                pts_d.append((np.clip(px + w, q * m + 2, (q + 1) * m - 2), py))
            d.polygon(pts_i + pts_d[::-1], fill=(int(g * r.uniform(0.85, 1.15)), g, int(g * 0.7), 255))
    a = np.asarray(im).astype(float)
    rgb = np.where(a[..., 3:] > 0, a[..., :3], np.array([95, 105, 70]))
    Image.fromarray(np.dstack([rgb, a[..., 3]]).astype(np.uint8), "RGBA").save(f"{SAL}/pastito.webp", quality=90, method=6, exact=True)


if __name__ == "__main__":
    import os
    os.makedirs(SAL, exist_ok=True)
    solo = sys.argv[2].split(",") if len(sys.argv) > 2 else None
    tareas = {"revoque": revoque, "ladrillo": ladrillo, "azotea": azotea, "baldosa": baldosa, "barro": barro, "madera": madera,
              "piedra": piedra, "tosca": tosca, "teja": teja, "pasto": pasto, "paja": paja, "tela": tela, "macro": macro,
              "hojas": lambda: follaje("hojas", 160, 190, 0.13, 0.2), "parra": lambda: follaje("parra", 161, 60, 0.2, 0.42, 0.34),
              "sauce": lambda: follaje("sauce", 162, 240, 0.2, 0.085, colgante=True), "pastito": pastito}
    for k, f in tareas.items():
        if solo is None or k in solo:
            f()
