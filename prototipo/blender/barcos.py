"""Barcos de 1806 para el río: la flota británica fondeada frente a Buenos Aires.

Uso:
    blender -b --python blender/barcos.py -- assets/barcos

Genera fragata.glb (tres palos), bergantin.glb (dos palos) y bote.glb. El casco es un
barrido de cuadernas (sección de copa de vino) y la arboladura va con las velas aferradas
en las vergas, como un barco al ancla de noche.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import comun  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402


def casco(c, largo, manga, puntal, arrufo=0.6, mat="casco", banda=None, portas=0):
    """Casco con proa en +X. Devuelve la altura de la cubierta en el centro."""
    bm = c.bm(mat)
    n = 22
    anillos = []
    perfil = [(1.0, 1.0), (1.0, 0.55), (0.86, 0.15), (0.55, -0.45), (0.0, -1.0)]
    for i in range(n + 1):
        t = i / n * 2 - 1                              # -1 popa, +1 proa
        afinar = (1 - abs(t) ** (2.2 if t > 0 else 4.0))
        afinar = max(afinar, 0.04)
        w = manga / 2 * (afinar ** 0.5)
        z_cub = puntal * 0.35 + arrufo * t * t + (0.5 if t < -0.8 else 0.0) * (abs(t) - 0.8) * 5
        x = t * largo / 2
        anillo = []
        lado = []
        for (fw, fz) in perfil:
            z = z_cub if fz >= 1.0 else (-puntal * 0.65) * (1 - fz) / 2 + z_cub * (1 + fz) / 2 if fz > -1 else -puntal * 0.65 * (0.4 + 0.6 * afinar)
            lado.append((fw * w, z))
        for (wy, z) in lado:
            anillo.append(bm.verts.new((x, wy, z)))
        for (wy, z) in reversed(lado[:-1]):
            anillo.append(bm.verts.new((x, -wy, z)))
        anillos.append(anillo)
    k = len(anillos[0])
    for i in range(n):
        a, b = anillos[i], anillos[i + 1]
        for j in range(k - 1):
            bm.faces.new([a[j], b[j], b[j + 1], a[j + 1]])
    bm.faces.new(list(reversed(anillos[0])))
    bm.faces.new(anillos[-1])
    # el casco se cierra por arriba (así las normales quedan para afuera) y encima va la cubierta
    bc = c.bm("cubierta")
    for i in range(n):
        a, b = anillos[i], anillos[i + 1]
        bm.faces.new([a[0], b[0], b[-1], a[-1]])
        arriba = Vector((0, 0, 0.03))
        bc.faces.new([bc.verts.new(a[0].co + arriba), bc.verts.new(b[0].co + arriba),
                      bc.verts.new(b[-1].co + arriba), bc.verts.new(a[-1].co + arriba)])
    # borda (regala) y franja de portas
    for i in range(n):
        for s in (0, -1):
            p1, p2 = anillos[i][s].co, anillos[i + 1][s].co
            m = (p1 + p2) / 2
            d = p2 - p1
            ang = math.atan2(d.y, d.x)
            c.caja(mat, (m.x, m.y, m.z + 0.45), (d.length + 0.05, 0.15, 0.9), rot_z=ang)
            if banda:
                c.caja(banda, (m.x, m.y * 1.02, m.z - 0.55), (d.length + 0.05, 0.12, 0.55), rot_z=ang)
    if portas:
        for j in range(portas):
            x = -largo * 0.36 + j * largo * 0.72 / max(portas - 1, 1)
            t = x / (largo / 2)
            w = manga / 2 * max(1 - abs(t) ** (2.2 if t > 0 else 4.0), 0.04) ** 0.5
            z = puntal * 0.35 + arrufo * t * t - 0.55
            for s in (1, -1):
                c.caja("casco", (x, s * (w + 0.02), z), (0.5, 0.06, 0.4))
                c.cilindro("hierro", (x, s * (w + 0.25), z), 0.09, 0.5, lados=6, eje="y")
    return puntal * 0.35


def palo(c, x, base_z, alto, verga, vergas=3, rng=None):
    c.cilindro("madera", (x, 0, base_z + alto / 2), 0.28 * (alto / 24) + 0.12, alto, lados=8)
    for k in range(vergas):
        z = base_z + alto * (0.38 + k * 0.22)
        ancho = verga * (1 - k * 0.22)
        c.cilindro("madera", (x, 0, z), 0.11, ancho, lados=6, eje="y")
        c.cilindro("vela", (x + 0.12, 0, z - 0.08), 0.22 - k * 0.04, ancho * 0.92, lados=7, eje="y")   # vela aferrada
        c.caja("madera", (x, 0, z + 1.1), (0.9, 0.9, 0.12)) if k == 0 else None                       # cofa
    # obenques: de la cofa a la borda
    for s in (1, -1):
        for d in (-0.8, 0.0, 0.8):
            a = Vector((x + d, s * 2.6, base_z + 0.3))
            b = Vector((x, s * 0.4, base_z + alto * 0.55))
            cabo(c, a, b)


def cabo(c, a, b, r=0.03):
    d = b - a
    largo = d.length
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    c.cilindro("cabo", tuple((a + b) / 2), r, largo, lados=4, rot=rot)


def fragata():
    c = comun.Constructor()
    largo, manga = 40.0, 10.5
    cub = casco(c, largo, manga, 6.0, arrufo=0.9, banda="ocre", portas=13)
    palos = [(-11.0, 26.0, 14.0), (2.0, 32.0, 17.0), (12.5, 28.0, 15.0)]
    for x, alto, verga in palos:
        palo(c, x, cub, alto, verga)
    # bauprés y estays
    rot = Matrix.Rotation(math.radians(70), 4, "Y")
    c.cilindro("madera", (largo / 2 + 4.5, 0, cub + 2.6), 0.3, 12.0, lados=8, rot=rot)
    tope = [Vector((x, 0, cub + a * 0.95)) for x, a, _ in palos]
    cabo(c, tope[2], Vector((largo / 2 + 9.5, 0, cub + 4.4)))
    cabo(c, tope[1], tope[2] - Vector((0, 0, 3)))
    cabo(c, tope[0], tope[1] - Vector((0, 0, 4)))
    # popa: castillo, ventanas encendidas y farol
    c.caja("casco", (-largo / 2 + 3.2, 0, cub + 1.4), (6.0, manga * 0.62, 2.8))
    c.caja("ocre", (-largo / 2 + 0.3, 0, cub + 1.6), (0.3, manga * 0.6, 2.4))
    for j in range(5):
        c.caja("luz", (-largo / 2 + 0.1, -2.4 + j * 1.2, cub + 1.7), (0.1, 0.7, 0.8))
    c.cilindro("luz", (-largo / 2 - 0.6, 0, cub + 4.0), 0.35, 0.9, lados=6)
    c.cilindro("madera", (-largo / 2 - 1.5, 0, cub + 4.5), 0.08, 5.0, lados=5)
    c.caja("bandera_roja", (-largo / 2 - 2.6, 0.2, cub + 6.4), (2.4, 0.05, 1.5))
    c.caja("blanco", (-largo / 2 - 2.0, 0.22, cub + 6.85), (1.1, 0.06, 0.5))
    # botes en la cubierta y anclas
    c.caja("madera_clara", (-2.0, 0, cub + 0.4), (6.0, 2.0, 0.7))
    c.cilindro("hierro", (largo / 2 - 3, manga / 2 + 0.2, cub - 1.0), 0.6, 0.15, lados=8, eje="y")
    return c.crear_objetos("fragata")


def bergantin():
    c = comun.Constructor()
    largo, manga = 26.0, 7.5
    cub = casco(c, largo, manga, 4.5, arrufo=0.6, banda="ocre", portas=8)
    palos = [(-4.5, 21.0, 11.0), (5.5, 23.0, 12.0)]
    for x, alto, verga in palos:
        palo(c, x, cub, alto, verga, vergas=2)
    rot = Matrix.Rotation(math.radians(72), 4, "Y")
    c.cilindro("madera", (largo / 2 + 3.2, 0, cub + 1.6), 0.22, 8.0, lados=7, rot=rot)
    cabo(c, Vector((5.5, 0, cub + 21.0)), Vector((largo / 2 + 6.5, 0, cub + 2.8)))
    c.cilindro("luz", (-largo / 2 - 0.4, 0, cub + 2.8), 0.28, 0.7, lados=6)
    c.caja("bandera_roja", (-largo / 2 - 1.6, 0.2, cub + 4.2), (1.8, 0.05, 1.1))
    c.caja("blanco", (-largo / 2 - 1.2, 0.22, cub + 4.55), (0.8, 0.06, 0.4))
    return c.crear_objetos("bergantin")


def bote():
    c = comun.Constructor()
    cub = casco(c, 6.0, 1.9, 1.0, arrufo=0.25, mat="madera")
    for x in (-1.2, 0.0, 1.2):
        c.caja("madera_clara", (x, 0, cub - 0.1), (0.25, 1.7, 0.06))
    for s in (1, -1):
        rot = Matrix.Rotation(math.radians(15 * s), 4, "Z")
        c.cilindro("madera_clara", (0.4, s * 1.3, cub + 0.05), 0.04, 3.2, lados=5, eje="y", rot=rot)
    c.cilindro("luz", (-2.6, 0, cub + 0.5), 0.12, 0.3, lados=6)
    return c.crear_objetos("bote")


def main():
    carpeta = comun.argumentos()[0]
    os.makedirs(carpeta, exist_ok=True)
    for nombre, fn in (("fragata", fragata), ("bergantin", bergantin), ("bote", bote)):
        comun.escena_vacia()
        objetos = fn()
        for o in objetos:
            for poly in o.data.polygons:
                poly.use_smooth = False
        ruta = os.path.join(carpeta, f"{nombre}.glb")
        comun.exportar_glb(ruta)
        print(f"BARCO OK: {nombre} -> {ruta} ({sum(len(o.data.vertices) for o in objetos)} vértices)")


if __name__ == "__main__":
    main()
