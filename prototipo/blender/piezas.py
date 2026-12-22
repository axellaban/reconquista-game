"""Prepara piezas CC0 de Poly Haven para el juego: elige objetos, simplifica la malla, la pone a escala
y achica las texturas. Sale un GLB por pieza en assets/piezas.

    blender -b --python blender/piezas.py -- carpeta_modelos assets/piezas [pieza,pieza]
"""
import math
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import comun  # noqa: E402

# pieza: (modelo, qué objetos, triángulos, medida final en metros, eje de esa medida, giro en Z, textura)
PIEZAS = {
    "canon": ("cannon_01", "", 5200, 2.1, "x", 0, 512),
    "barril": ("wine_barrel_01", "", 900, 0.88, "z", 0, 512),
    "cajon": ("wooden_crate_01", "", 700, 0.85, "x", 0, 512),
    "balde": ("wooden_bucket_01", "", 700, 0.46, "z", 0, 256),
    "tina": ("wooden_bucket_02", "", 900, 0.80, "x", 0, 256),
    "canasta": ("wicker_basket_01", "", 1100, 0.62, "x", 0, 256),
    "cesto": ("wicker_basket_02", "", 1100, 0.70, "x", 0, 256),
    "baul": ("treasure_chest", "", 2600, 0.95, "x", 0, 512),
    "cama": ("GothicBed_01", "", 3200, 2.0, "y", 0, 512),
    "mesa": ("WoodenTable_01", "", 900, 1.65, "x", 0, 512),
    "sillon": ("gallinera_chair", "", 1700, 1.05, "z", 0, 512),
    "arcon": ("gallinera_table", "", 1500, 1.1, "x", 0, 512),
    "banco": ("wooden_stool_02", "", 700, 0.62, "x", 0, 256),
    "banquito": ("wooden_stool_01", "", 900, 0.50, "z", 0, 256),
    "rueca": ("spinning_wheel_01", "", 4200, 1.35, "z", 0, 512),
    "aparador": ("vintage_cabinet_01", "", 3000, 1.95, "z", 0, 512),
    "estante": ("wooden_bookshelf_worn", "", 1000, 1.9, "z", 0, 512),
    "candelero": ("brass_candleholders", "01|_a", 700, 0.34, "z", 0, 256),
    "maceta": ("planter_pot_clay", "", 420, 0.34, "z", 0, 256),
    "planta_1": ("potted_plant_01", "", 5000, 0.95, "z", 0, 512),
    "planta_2": ("potted_plant_02", "", 5000, 0.70, "z", 0, 512),
    "olla": ("ceramic_pot", "", 500, 0.32, "x", 0, 256),
    "cacerola": ("brass_pot_01", "", 500, 0.30, "x", 0, 256),
    "farol": ("wooden_lantern_01", "", 1300, 0.62, "z", 0, 256),
    "fogon": ("stone_fire_pit", "", 1200, 1.1, "x", 0, 512),
    "roca": ("boulder_01", "", 1600, 1.8, "x", 0, 512),
    "pala": ("rusted_spade_01", "", 500, 1.15, "z", 0, 256),
    "cuenco": ("wooden_bowl_01", "", 400, 0.34, "x", 0, 256),
    "tocon": ("tree_stump_01", "", 1100, 1.1, "x", 0, 512),
}


def hacer(nombre, origen, carpeta):
    modelo, cuales, tris, medida, eje, giro, lado = PIEZAS[nombre]
    comun.escena_vacia()
    bpy.ops.import_scene.gltf(filepath=os.path.join(origen, modelo, modelo + ".gltf"))
    mallas = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    nombres = [o.name for o in mallas]
    if cuales:
        elegidas = [o for o in mallas if re.search(cuales, o.name)] or mallas[:1]
        mallas = elegidas
    total = 0
    for o in mallas:
        o.data = o.data.copy()
        o.data.transform(o.matrix_world)
        total += sum(len(p.vertices) - 2 for p in o.data.polygons)
    for o in mallas:
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
    bpy.ops.object.select_all(action="DESELECT")
    for o in mallas:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mallas[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    if total > tris:
        mod = o.modifiers.new("d", "DECIMATE")
        mod.ratio = tris / total
        bpy.ops.object.modifier_apply(modifier="d")
    me = o.data
    me.transform(Matrix.Rotation(math.radians(giro), 4, "Z"))
    vs = [v.co for v in me.vertices]
    lo = Vector([min(v[i] for v in vs) for i in range(3)])
    hi = Vector([max(v[i] for v in vs) for i in range(3)])
    k = medida / max((hi - lo)["xyz".index(eje)], 1e-4)
    me.transform(Matrix.Scale(k, 4) @ Matrix.Translation(-Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))))
    for otro in list(bpy.data.objects):
        if otro != o:
            bpy.data.objects.remove(otro)
    o.name = me.name = nombre
    for im in bpy.data.images:
        if im.size[0] > lado:
            im.scale(lado, int(lado * im.size[1] / im.size[0]))
    ruta = os.path.join(carpeta, nombre + ".glb")
    bpy.ops.export_scene.gltf(filepath=ruta, export_format="GLB", export_yup=True, export_apply=True, export_animations=False,
                              export_image_format="WEBP", export_image_quality=85)
    d = (hi - lo) * k
    print(f"PIEZA {nombre:10s} {total:7d} -> {sum(len(p.vertices) - 2 for p in me.polygons):5d} tris  {d.x:.2f} x {d.y:.2f} x {d.z:.2f} m  "
          f"{os.path.getsize(ruta) // 1024} KB  mats {len(me.materials)}  {nombres[:4]}")


def main():
    a = comun.argumentos()
    os.makedirs(a[1], exist_ok=True)
    for n in (a[2].split(",") if len(a) > 2 else PIEZAS):
        hacer(n, a[0], a[1])


if __name__ == "__main__":
    main()
