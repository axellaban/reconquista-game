"""Arma los atlas de follaje con hojas fotografiadas CC0 de ambientCG.

    python3 herramientas/follaje_foto.py assets/texturas [carpeta_cache]

Cada rama se compone con hojas sueltas de verdad, de atrás (oscuras) hacia adelante (claras).
"""
import io
import math
import os
import random
import subprocess
import sys
import zipfile

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

SAL = sys.argv[1]
CACHE = sys.argv[2] if len(sys.argv) > 2 else "/tmp/ambientcg"


def hojas_de(conjunto, vertical=True):
    """Recorta cada hoja del conjunto y la deja apuntando hacia arriba."""
    ruta = os.path.join(CACHE, conjunto + ".zip")
    if not os.path.exists(ruta):
        subprocess.run(["curl", "-sfL", "-m", "200", "-o", ruta, f"https://ambientcg.com/get?file={conjunto}_1K-JPG.zip"], check=True)
    z = zipfile.ZipFile(ruta)
    n = {k: next(x for x in z.namelist() if x.endswith(f"_{k}.jpg")) for k in ("Color", "Opacity")}
    c = Image.open(io.BytesIO(z.read(n["Color"]))).convert("RGB")
    a = Image.open(io.BytesIO(z.read(n["Opacity"]))).convert("L").resize(c.size)
    im = np.dstack([np.asarray(c), np.asarray(a)])
    et, cant = ndimage.label(im[..., 3] > 90)
    sal = []
    for i, s in enumerate(ndimage.find_objects(et)):
        if (et[s] == i + 1).sum() < 1500:
            continue
        rec = im[s].copy()
        rec[..., 3] = np.where(et[s] == i + 1, rec[..., 3], 0)
        h = Image.fromarray(rec, "RGBA")
        if h.width > h.height:
            h = h.rotate(90, expand=True)
        sal.append(h)
    return sal


def pegar(lienzo, hoja, x, y, largo, ang, luz, ancho=1.0):
    k = largo / hoja.height
    h = hoja.resize((max(3, int(hoja.width * k * ancho)), max(3, int(largo))), Image.LANCZOS)
    # el pecíolo queda en el centro del giro
    m = Image.new("RGBA", (h.width, h.height * 2), (0, 0, 0, 0))
    m.paste(h, (0, 0))
    m = m.rotate(-math.degrees(ang), expand=True, resample=Image.BICUBIC)
    arr = np.asarray(m).astype(np.float32)
    arr[..., :3] *= luz
    m = Image.fromarray(arr.clip(0, 255).astype(np.uint8), "RGBA")
    lienzo.alpha_composite(m, (int(x - m.width / 2), int(y - m.height / 2)))


def rama_copa(hojas, r, largo, cant, ancho=1.0):
    L = 1024
    im = Image.new("RGBA", (L * 2, L * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = L
    puntas = []
    for k in range(9):
        a = k * 0.70 + r.uniform(-0.3, 0.3)
        x, y = c, c
        for t in range(6):
            a += r.uniform(-0.25, 0.25)
            nx, ny = x + math.sin(a) * L * 0.058, y - math.cos(a) * L * 0.058
            d.line([(x, y), (nx, ny)], fill=(74, 58, 42, 255), width=max(2, 9 - t))
            x, y = nx, ny
            puntas.append((x, y, a, t))
    for i in range(cant):
        x, y, a, t = r.choice(puntas)
        f = i / cant
        pegar(im, r.choice(hojas), x + r.uniform(-26, 26), y + r.uniform(-26, 26), largo * r.uniform(0.7, 1.15),
              a + r.uniform(-1.3, 1.3), 0.38 + 0.72 * f * r.uniform(0.8, 1.15), ancho * r.uniform(0.6, 1.0))
    return im.crop((c - L // 2, c - L // 2, c + L // 2, c + L // 2))


def rama_sauce(hojas, r):
    L = 1024
    im = Image.new("RGBA", (L * 2, L * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    hebras = []
    for k in range(13):
        x, y = L // 2 + 60 + (L - 120) * (k + r.uniform(0.2, 0.8)) / 13, L // 2 + 4
        largo = r.uniform(0.6, 0.97) * L
        fase = r.uniform(0, 6)
        pts = [(x + math.sin(fase + t * 2.2) * 20 * t, y + largo * t) for t in np.linspace(0, 1, 24)]
        d.line(pts, fill=(96, 86, 50, 255), width=3)
        hebras += [(p[0], p[1], j / 24) for j, p in enumerate(pts)]
    r.shuffle(hebras)
    n = len(hebras) * 3
    for i in range(n):
        x, y, t = hebras[i % len(hebras)]
        lado = r.choice((-1, 1))
        pegar(im, r.choice(hojas), x, y, r.uniform(62, 96) * (1.05 - 0.4 * t), math.pi - lado * r.uniform(0.15, 0.6), 0.45 + 0.65 * i / n, 0.75)
    return im.crop((L // 2, L // 2, L // 2 + L, L // 2 + L))


def mata(hojas, r):
    L = 1024
    im = Image.new("RGBA", (L * 2, L * 2), (0, 0, 0, 0))
    for i in range(34):
        f = i / 34
        ang = r.gauss(0, 0.42)
        pegar(im, r.choice(hojas), L + r.uniform(-150, 150), L + L // 2 - 6, L * r.uniform(0.4, 0.93) * (1 - 0.25 * abs(ang)), ang, 0.4 + 0.65 * f, r.uniform(0.5, 0.9))
    return im.crop((L // 2, L // 2, L + L // 2, L + L // 2))


def guardar(nombre, cuadros, col, fil):
    q = 512
    at = Image.new("RGBA", (q * col, q * fil))
    for i, c in enumerate(cuadros):
        at.paste(c.resize((q, q), Image.LANCZOS), ((i % col) * q, (i // col) * q))
    a = np.asarray(at).astype(np.float32) / 255
    lin = np.where(a[..., :3] <= 0.04045, a[..., :3] / 12.92, ((a[..., :3] + 0.055) / 1.055) ** 2.4)
    m = a[..., 3] > 0.5
    # color de la foto con brillo medio parejo: el color del material solo lo tiñe
    gris = (lin @ np.float32([0.2126, 0.7152, 0.0722]))[..., None]
    lin = np.clip((gris + (lin - gris) * 0.85) / gris[m].mean() * 0.25, 0, 1)
    # el color se derrama hacia lo transparente: sin borde negro en los mipmaps
    idx = ndimage.distance_transform_edt(~m, return_distances=False, return_indices=True)
    lin = lin[idx[0], idx[1]]
    s = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055)
    out = (np.dstack([s, a[..., 3]]) * 255 + 0.5).clip(0, 255).astype(np.uint8)
    Image.fromarray(out, "RGBA").save(os.path.join(SAL, nombre + ".webp"), quality=86, method=5, exact=True)
    print(nombre, "cubre", round(float(m.mean()), 2))


if __name__ == "__main__":
    os.makedirs(CACHE, exist_ok=True)
    r = random.Random(1806)
    guardar("hojas", [rama_copa(hojas_de("LeafSet022"), r, 118, 430) for _ in range(4)], 2, 2)
    guardar("parra", [rama_copa(hojas_de("LeafSet025"), r, 180, 130) for _ in range(4)], 2, 2)
    guardar("sauce", [rama_sauce(hojas_de("LeafSet013"), r) for _ in range(4)], 2, 2)
    guardar("pastito", [mata(hojas_de("Foliage001"), r) for _ in range(4)], 4, 1)
