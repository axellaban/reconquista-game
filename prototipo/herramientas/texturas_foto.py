"""Baja texturas fotográficas CC0 (dominio público) de Poly Haven y las deja en el formato del juego.

    python3 herramientas/texturas_foto.py assets/texturas [carpeta_cache]

De cada material salen dos imágenes:
  <nombre>_color.webp    RGB: foto / color medio (0,5 lineal = neutro; el color del material manda) · A: altura
  <nombre>_relieve.webp  RG: normal (x hacia la derecha, y hacia abajo) · B: lisura (1 - rugosidad)
"""
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from PIL import Image

SAL = sys.argv[1]
CACHE = sys.argv[2] if len(sys.argv) > 2 else "/tmp/polyhaven"
API = "https://api.polyhaven.com/files/"
CLAVES = {"diff": ("Diffuse", "diffuse", "Color", "col_01", "col_1", "col"), "nor_gl": ("nor_gl",), "rough": ("Rough", "rough"),
          "disp": ("Displacement", "disp"), "ao": ("AO", "ao")}
# nombre en el juego: (textura de Poly Haven, contraste del color, cuánto conserva el tono de la foto)
MATERIALES = {
    "revoque": ("white_rough_plaster", 0.9, 1.0),
    "muro_ladrillo": ("medieval_red_brick", 1.0, 1.0),
    "ladrillo": ("square_brick_floor", 0.9, 0.55),
    "vereda": ("worn_brick_floor", 1.0, 0.8),
    "azotea": ("terracotta_floor_tiles", 1.0, 0.8),
    "baldosa": ("brown_floor_tiles", 1.0, 0.9),
    "barro": ("brown_mud", 1.0, 1.0),
    "tierra": ("excavated_soil_wall", 1.0, 1.0),
    "madera": ("old_planks_02", 1.0, 1.0),
    "mueble": ("wood_table_worn", 1.0, 1.0),
    "piedra": ("large_sandstone_blocks_01", 1.0, 0.8),
    "tosca": ("rock_face_03", 1.0, 1.0),
    "teja": ("clay_roof_tiles_02", 0.95, 0.9),
    "pasto": ("grass_path_2", 1.0, 1.0),
    "paja": ("thatch_roof_angled", 1.0, 0.6),
    "tela": ("rough_linen", 1.0, 0.3),
    "lana": ("cotton_jersey", 1.0, 0.3),
    "cuero": ("brown_leather", 1.0, 0.8),
}
CHICAS = ("tela", "lana", "cuero", "mueble", "paja")      # objetos chicos: alcanza con 512 px
MAPAS = ("diff", "nor_gl", "rough", "disp", "ao")


def bajar(n):
    idx = json.loads(subprocess.run(["curl", "-sfL", "-m", "60", "--retry", "3", API + n], capture_output=True).stdout)
    for m in MAPAS:
        ruta = os.path.join(CACHE, f"{n}_{m}.jpg")
        if os.path.exists(ruta) and os.path.getsize(ruta) > 5000:
            continue
        for k in CLAVES[m]:
            if k in idx and "jpg" in idx[k].get("1k", {}):
                subprocess.run(["curl", "-sfL", "-m", "120", "--retry", "3", "-o", ruta, idx[k]["1k"]["jpg"]["url"]], check=False)
                break


def leer(n, m, modo="RGB", lado=1024):
    ruta = os.path.join(CACHE, f"{n}_{m}.jpg")
    if not os.path.exists(ruta):
        return None
    im = Image.open(ruta)
    if im.mode.startswith("I"):
        im = Image.fromarray((np.asarray(im).astype(float) / 257).astype(np.uint8))
    return np.asarray(im.convert(modo).resize((lado, lado), Image.LANCZOS)).astype(np.float32) / 255


def convertir(par):
    nombre, (n, contraste, tono) = par
    lado = 512 if nombre in CHICAS else 1024
    c = leer(n, "diff", lado=lado)
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    ao = leer(n, "ao", "L", lado)
    if ao is not None:
        lin = lin * (0.45 + 0.55 * ao[..., None])
    r = lin / lin.reshape(-1, 3).mean(0)
    gris = (lin @ np.float32([0.2126, 0.7152, 0.0722]))
    gris = (gris / gris.mean())[..., None]
    r = gris + (r - gris) * tono
    r = np.clip(np.maximum(r, 1e-3) ** contraste, 0, 2.0) * 0.5
    s = np.where(r <= 0.0031308, r * 12.92, 1.055 * r ** (1 / 2.4) - 0.055)
    h = leer(n, "disp", "L", lado)
    h = np.full(s.shape[:2], 0.5, np.float32) if h is None else (h - h.min()) / max(np.ptp(h), 1e-3)
    img = (np.dstack([s, h]) * 255 + 0.5).clip(0, 255).astype(np.uint8)
    Image.fromarray(img, "RGBA").save(os.path.join(SAL, f"{nombre}_color.webp"), quality=86, method=5, exact=True)
    nor = leer(n, "nor_gl", lado=lado)
    rug = leer(n, "rough", "L", lado)
    rug = np.full(nor.shape[:2], 0.8, np.float32) if rug is None else rug
    rel = np.dstack([nor[..., 0], 1 - nor[..., 1], 1 - rug])
    Image.fromarray((rel * 255 + 0.5).clip(0, 255).astype(np.uint8)).save(os.path.join(SAL, f"{nombre}_relieve.webp"), quality=88, method=5)
    faltan = [m for m in MAPAS if leer(n, m) is None]
    return f"{nombre:14s} <- {n:28s} rugosidad {rug.mean():.2f} altura {h.std():.2f} {'FALTA ' + str(faltan) if faltan else ''}"


if __name__ == "__main__":
    os.makedirs(CACHE, exist_ok=True)
    with ThreadPoolExecutor(12) as ex:
        list(ex.map(bajar, sorted({v[0] for v in MATERIALES.values()})))
    with ThreadPoolExecutor(4) as ex:
        print("\n".join(ex.map(convertir, MATERIALES.items())))
