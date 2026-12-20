"""Viste al maniquí CC0 de Quaternius (Universal Animation Library) y exporta un GLB
animado por personaje.

Uso:
    blender -b --python blender/personajes.py -- assets/personajes/ual/AnimationLibrary_Godot_Standard.gltf assets/personajes

Cada polígono del maniquí se pinta según el hueso que más lo deforma (cabeza, brazos,
torso, piernas, pies). Los accesorios (sombreros, mosquete, pala) se modelan acá y se
emparentan a huesos, así siguen las animaciones sin trabajo extra en Godot.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import comun  # noqa: E402

ANIMACIONES = [
    "Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Crouch_Fwd_Loop", "Crouch_Idle_Loop",
    "Fixing_Kneeling", "Interact", "Death01", "Idle_Torch_Loop", "Pistol_Aim_Neutral",
    "Idle_Talking_Loop", "PickUp_Table", "Punch_Cross", "Hit_Chest", "Pistol_Shoot",
    "Sitting_Idle_Loop", "Swim_Fwd_Loop", "Swim_Idle_Loop", "Roll",
]

REGIONES = {
    "cabeza": ("DEF-head", "DEF-neck"),
    "manos": ("DEF-hand", "DEF-f_", "DEF-thumb"),
    "antebrazo": ("DEF-forearm",),
    "brazo": ("DEF-upper_arm", "DEF-shoulder"),
    "torso": ("DEF-spine",),
    "cadera": ("DEF-hips",),
    "muslo": ("DEF-thigh",),
    "pierna": ("DEF-shin",),
    "pies": ("DEF-foot", "DEF-toe"),
}

# Vestuario: región del cuerpo -> material de la paleta
VESTUARIO = {
    "soldado": {"cabeza": "piel", "manos": "piel", "antebrazo": "casaca", "brazo": "casaca",
                "torso": "casaca", "cadera": "casaca", "muslo": "blanco", "pierna": "negro", "pies": "negro"},
    "oficial": {"cabeza": "piel", "manos": "blanco", "antebrazo": "casaca", "brazo": "casaca",
                "torso": "casaca", "cadera": "blanco", "muslo": "blanco", "pierna": "negro", "pies": "negro"},
    "pocero": {"cabeza": "piel", "manos": "piel", "antebrazo": "piel", "brazo": "madera_clara",
               "torso": "madera_clara", "cadera": "cuero", "muslo": "cuero", "pierna": "cuero", "pies": "negro"},
    "sereno": {"cabeza": "piel", "manos": "piel", "antebrazo": "poncho", "brazo": "poncho",
               "torso": "poncho", "cadera": "poncho", "muslo": "cuero", "pierna": "negro", "pies": "negro"},
    "aguatero": {"cabeza": "piel_oscura", "manos": "piel_oscura", "antebrazo": "blanco", "brazo": "blanco",
                 "torso": "blanco", "cadera": "agua", "muslo": "agua", "pierna": "piel_oscura", "pies": "piel_oscura"},
}


def region_de(nombre_grupo):
    for region, prefijos in REGIONES.items():
        if any(nombre_grupo.startswith(p) for p in prefijos):
            return region
    return "torso"


def vestir(malla_obj, vestuario):
    malla = malla_obj.data
    malla.materials.clear()
    mats = sorted(set(vestuario.values()))
    for m in mats:
        malla.materials.append(comun.material(m))
    grupos = {g.index: g.name for g in malla_obj.vertex_groups}
    # hueso dominante por vértice
    dominante = []
    for v in malla.vertices:
        mejor, peso = None, -1.0
        for g in v.groups:
            if g.weight > peso and g.group in grupos:
                mejor, peso = grupos[g.group], g.weight
        dominante.append(region_de(mejor) if mejor else "torso")
    for p in malla.polygons:
        votos = {}
        for vi in p.vertices:
            votos[dominante[vi]] = votos.get(dominante[vi], 0) + 1
        region = max(votos, key=votos.get)
        p.material_index = mats.index(vestuario[region])


def emparentar(obj, arm, hueso):
    obj.parent = arm
    obj.parent_type = "BONE"
    obj.parent_bone = hueso
    b = arm.data.bones[hueso]
    m = arm.matrix_world @ b.matrix_local @ Matrix.Translation((0, b.length, 0))
    obj.matrix_parent_inverse = m.inverted()


def accesorio(nombre, construir, arm, hueso):
    c = comun.Constructor()
    construir(c)
    objs = c.crear_objetos(nombre)
    for o in objs:
        emparentar(o, arm, hueso)
    return objs


def cabeza_tope(arm):
    b = arm.data.bones["DEF-head"]
    return Vector(b.head_local) + Vector((0, 0, 0.20))


def chaco(c, tope):
    """Chacó británico de 1806 ("stovepipe") con chapa y penacho."""
    x, y, z = tope
    c.cilindro("negro", (x, y, z + 0.08), 0.115, 0.22, lados=14)
    c.cilindro("negro", (x, y - 0.06, z - 0.02), 0.12, 0.02, lados=14)
    c.caja("bronce", (x, y - 0.115, z + 0.06), (0.09, 0.01, 0.11))
    c.cilindro("blanco", (x, y - 0.07, z + 0.24), 0.025, 0.12, lados=6)


def correaje(c, arm):
    """Correas blancas cruzadas sobre el pecho."""
    b = arm.data.bones["DEF-spine.003"]
    x, y, z = b.head_local
    for s in (1, -1):
        rot = Matrix.Rotation(math.radians(38 * s), 4, "Y")
        c.cilindro("blanco", (x, y - 0.115, z - 0.08), 0.022, 0.62, lados=4, rot=rot)
        c.cilindro("blanco", (x, y + 0.11, z - 0.08), 0.022, 0.62, lados=4, rot=rot)


def bicornio(c, tope):
    """Bicornio de oficial, puesto "de través", con escarapela negra y presilla dorada."""
    x, y, z = tope
    c.cilindro("negro", (x, y, z + 0.02), 0.13, 0.42, lados=12, eje="x")
    c.caja("negro", (x, y, z - 0.03), (0.3, 0.24, 0.06))
    c.cilindro("bronce", (x, y - 0.12, z + 0.07), 0.035, 0.012, lados=10, eje="y")


def charreteras(c, arm):
    b = arm.data.bones["DEF-spine.003"]
    x, y, z = b.tail_local
    for s in (1, -1):
        c.caja("bronce", (x + s * 0.17, y, z - 0.03), (0.12, 0.1, 0.025))
    b = arm.data.bones["DEF-spine.003"]
    x, y, z = b.head_local
    rot = Matrix.Rotation(math.radians(-35), 4, "Y")
    c.cilindro("bronce", (x, y - 0.12, z - 0.05), 0.03, 0.6, lados=4, rot=rot)


def sable(c, arm):
    b = arm.data.bones["DEF-hips"]
    x, y, z = b.head_local
    rot = Matrix.Rotation(math.radians(-20), 4, "Y")
    c.cilindro("negro", (x - 0.17, y + 0.05, z - 0.32), 0.022, 0.75, lados=6, rot=rot)
    c.caja("bronce", (x - 0.12, y + 0.05, z + 0.06), (0.09, 0.03, 0.03))


def mosquete(c, arm):
    b = arm.data.bones["DEF-spine.003"]
    x, y, z = b.head_local
    rot = Matrix.Rotation(math.radians(28), 4, "Y")
    c.cilindro("madera", (x, y + 0.16, z - 0.1), 0.03, 1.15, lados=6, rot=rot)
    c.cilindro("hierro", (x + 0.12, y + 0.16, z + 0.28), 0.014, 0.55, lados=6, rot=rot)


def sombrero_ala(c, tope, mat_ala, mat_copa, ala=0.21, copa=0.1, alto=0.1):
    x, y, z = tope
    c.cilindro(mat_ala, (x, y, z - 0.03), ala, 0.02, lados=18)
    c.cono(mat_copa, (x, y, z + alto / 2 - 0.02), copa * 1.05, copa * 0.85, alto, lados=14)


def sombrero_paja(c, tope):
    x, y, z = tope
    c.cono("paja", (x, y, z - 0.01), 0.2, 0.07, 0.12, lados=16)


def pala(c, arm):
    b = arm.data.bones["DEF-spine.003"]
    x, y, z = b.head_local
    rot = Matrix.Rotation(math.radians(-24), 4, "Y")
    c.cilindro("madera_clara", (x, y + 0.15, z - 0.12), 0.022, 1.1, lados=6, rot=rot)
    c.caja("hierro", (x + 0.2, y + 0.15, z - 0.58), (0.2, 0.03, 0.26))


def farol_mano(c, arm, lado):
    """Farol de hojalata con vela, colgando de la mano."""
    b = arm.data.bones[f"DEF-hand.{lado}"]
    x, y, z = b.tail_local
    c.cilindro("hierro", (x, y, z - 0.08), 0.008, 0.14, lados=4)
    c.caja("hierro", (x, y, z - 0.17), (0.13, 0.13, 0.03))
    c.caja("luz", (x, y, z - 0.27), (0.1, 0.1, 0.17))
    c.cono("hierro", (x, y, z - 0.15), 0.08, 0.01, 0.07, lados=4)


def pica(c, arm, lado):
    """La pica (chuzo) del sereno, apoyada en el suelo."""
    b = arm.data.bones[f"DEF-hand.{lado}"]
    x, y, z = b.tail_local
    c.cilindro("madera", (x, y, z - 0.25), 0.018, 1.75, lados=6)
    c.cono("hierro", (x, y, z + 0.66), 0.03, 0.0, 0.14, lados=4)


def crear(tipo, ruta_ual, carpeta):
    comun.escena_vacia()
    bpy.ops.import_scene.gltf(filepath=ruta_ual)
    for o in list(bpy.data.objects):
        if o.type == "MESH" and o.name.startswith("Icosphere"):
            bpy.data.objects.remove(o)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    cuerpo = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Mannequin"))
    vestir(cuerpo, VESTUARIO[tipo])
    tope = cabeza_tope(arm)
    if tipo == "soldado":
        accesorio("chaco", lambda c: chaco(c, tope), arm, "DEF-head")
        accesorio("mosquete", lambda c: mosquete(c, arm), arm, "DEF-spine.003")
    elif tipo == "oficial":
        accesorio("bicornio", lambda c: bicornio(c, tope), arm, "DEF-head")
        accesorio("charreteras", lambda c: charreteras(c, arm), arm, "DEF-spine.003")
        accesorio("sable", lambda c: sable(c, arm), arm, "DEF-hips")
    elif tipo == "pocero":
        accesorio("sombrero", lambda c: sombrero_ala(c, tope, "cuero", "cuero"), arm, "DEF-head")
        accesorio("pala", lambda c: pala(c, arm), arm, "DEF-spine.003")
    elif tipo == "aguatero":
        accesorio("sombrero", lambda c: sombrero_paja(c, tope), arm, "DEF-head")
    elif tipo == "sereno":
        accesorio("sombrero", lambda c: sombrero_ala(c, tope, "negro", "negro", ala=0.23, alto=0.13), arm, "DEF-head")
        accesorio("farol", lambda c: farol_mano(c, arm, "R"), arm, "DEF-hand.R")
        accesorio("pica", lambda c: pica(c, arm, "L"), arm, "DEF-hand.L")
    # solo las animaciones que usa el juego, para que el archivo pese poco
    for accion in list(bpy.data.actions):
        if accion.name not in ANIMACIONES:
            bpy.data.actions.remove(accion)
    if arm.animation_data:
        arm.animation_data.action = None
    ruta = os.path.join(carpeta, f"{tipo}.glb")
    comun.exportar_glb(ruta, animaciones=True)
    print(f"PERSONAJE OK: {tipo} -> {ruta} ({len(bpy.data.actions)} animaciones)")


def main():
    ruta_ual, carpeta = comun.argumentos()[:2]
    for tipo in VESTUARIO:
        crear(tipo, ruta_ual, carpeta)


if __name__ == "__main__":
    main()
