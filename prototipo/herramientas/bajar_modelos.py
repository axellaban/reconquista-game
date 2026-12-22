"""Baja modelos CC0 (dominio público) de Poly Haven en glTF a 1k, para que blender/piezas.py los prepare.

    python3 herramientas/bajar_modelos.py carpeta nombre [nombre...]
"""
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor


def curl(url, ruta=None):
    r = subprocess.run(["curl", "-sfL", "-m", "240", "--retry", "3"] + (["-o", ruta] if ruta else []) + [url], capture_output=True)
    return r.stdout


def bajar(n):
    d = os.path.join(sys.argv[1], n)
    g = json.loads(curl("https://api.polyhaven.com/files/" + n))["gltf"]["1k"]["gltf"]
    pedidos = [(g["url"], n + ".gltf")] + [(v["url"], k) for k, v in g.get("include", {}).items()]
    for url, rel in pedidos:
        # las rutas vienen de afuera: solo se aceptan nombres dentro de la carpeta
        ruta = os.path.normpath(os.path.join(d, rel))
        if not ruta.startswith(os.path.normpath(d) + os.sep):
            continue
        os.makedirs(os.path.dirname(ruta), exist_ok=True)
        if not os.path.exists(ruta) or os.path.getsize(ruta) == 0:
            curl(url, ruta)
    return n


if __name__ == "__main__":
    with ThreadPoolExecutor(10) as ex:
        for n in ex.map(bajar, sys.argv[2:]):
            print("ok", n)
