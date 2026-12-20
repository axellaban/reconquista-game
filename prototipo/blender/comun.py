"""Utilidades compartidas por los scripts de Blender de RECONQUISTA.

Se ejecutan con Blender en modo sin interfaz, por ejemplo:
    blender -b --python blender/construir_nivel.py -- misiones/las_minas.txt assets/niveles/las_minas.glb
"""
import math
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

# Paleta de acuarela: los nombres de material se respetan en Godot.
PALETA = {
    "cal": (0.93, 0.90, 0.82),
    "cal_sombra": (0.80, 0.76, 0.68),
    "zocalo": (0.55, 0.47, 0.38),
    "madera": (0.42, 0.28, 0.17),
    "madera_clara": (0.60, 0.45, 0.28),
    "hierro": (0.16, 0.15, 0.15),
    "barro": (0.47, 0.37, 0.27),
    "ladrillo": (0.68, 0.38, 0.27),
    "baldosa": (0.62, 0.42, 0.32),
    "azotea": (0.70, 0.53, 0.37),
    "piedra": (0.55, 0.54, 0.50),
    "ventana": (0.10, 0.10, 0.13),
    "luz": (1.00, 0.80, 0.45),
    "agua": (0.25, 0.32, 0.36),
    "cuero": (0.35, 0.22, 0.12),
    "paja": (0.78, 0.66, 0.38),
    "casaca": (0.62, 0.10, 0.09),
    "blanco": (0.90, 0.88, 0.82),
    "negro": (0.10, 0.09, 0.09),
    "bronce": (0.75, 0.58, 0.25),
    "piel": (0.72, 0.53, 0.40),
    "piel_oscura": (0.40, 0.26, 0.18),
    "poncho": (0.45, 0.20, 0.13),
    "hoja": (0.30, 0.42, 0.22),
    "terracota": (0.66, 0.40, 0.27),
    "tela_1": (0.80, 0.76, 0.66),
    "tela_2": (0.52, 0.60, 0.70),
    "tela_3": (0.72, 0.46, 0.40),
    # fachadas encaladas con algo de pigmento, como las de la época
    "cal_ocre": (0.90, 0.76, 0.52),
    "cal_rosa": (0.90, 0.68, 0.60),
    "cal_celeste": (0.74, 0.82, 0.86),
    "verde_puerta": (0.20, 0.36, 0.28),
    "teja": (0.66, 0.34, 0.22),
    # barcos
    "casco": (0.12, 0.11, 0.11),
    "ocre": (0.82, 0.62, 0.28),
    "cubierta": (0.62, 0.52, 0.38),
    "vela": (0.86, 0.82, 0.70),
    "cabo": (0.30, 0.24, 0.17),
    "bandera_roja": (0.70, 0.12, 0.10),
    "tosca": (0.55, 0.50, 0.42),
    "pasto": (0.33, 0.40, 0.24),
}


def argumentos():
    """Devuelve los argumentos que siguen a '--' en la línea de comandos."""
    if "--" in sys.argv:
        return sys.argv[sys.argv.index("--") + 1:]
    return []


def escena_vacia():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def a_lineal(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(nombre):
    mat = bpy.data.materials.get(nombre)
    if mat is None:
        mat = bpy.data.materials.new(nombre)
        # PALETA está en sRGB (como se ve); Blender y glTF trabajan en lineal
        r, g, b = (a_lineal(c) for c in PALETA[nombre])
        mat.diffuse_color = (r, g, b, 1.0)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
            bsdf.inputs["Roughness"].default_value = 0.95
            if nombre == "luz":
                bsdf.inputs["Emission Color"].default_value = (r, g, b, 1.0)
                bsdf.inputs["Emission Strength"].default_value = 3.0
    return mat


class Constructor:
    """Acumula geometría por material en bmesh separados y al final crea objetos."""

    def __init__(self):
        self.mallas = {}

    def bm(self, mat):
        if mat not in self.mallas:
            self.mallas[mat] = bmesh.new()
        return self.mallas[mat]

    def caja(self, mat, centro, medidas, rot_z=0.0, caras=None):
        """Caja centrada en `centro` (x, y, z de Blender) con `medidas` (sx, sy, sz).
        `caras` es un conjunto opcional con las caras a emitir: '+x','-x','+y','-y','+z','-z'."""
        bm = self.bm(mat)
        cx, cy, cz = centro
        sx, sy, sz = (m / 2 for m in medidas)
        rot = Matrix.Rotation(rot_z, 4, "Z")
        def v(x, y, z):
            p = rot @ Vector((x, y, z))
            return bm.verts.new((cx + p.x, cy + p.y, cz + p.z))
        pts = {}
        for ix in (-1, 1):
            for iy in (-1, 1):
                for iz in (-1, 1):
                    pts[(ix, iy, iz)] = v(ix * sx, iy * sy, iz * sz)
        definicion = {
            "+x": [(1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1)],
            "-x": [(-1, 1, -1), (-1, -1, -1), (-1, -1, 1), (-1, 1, 1)],
            "+y": [(1, 1, -1), (-1, 1, -1), (-1, 1, 1), (1, 1, 1)],
            "-y": [(-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)],
            "+z": [(-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)],
            "-z": [(-1, 1, -1), (1, 1, -1), (1, -1, -1), (-1, -1, -1)],
        }
        for nombre, esquinas in definicion.items():
            if caras is not None and nombre not in caras:
                continue
            bm.faces.new([pts[e] for e in esquinas])
        usados = set()
        for cara in definicion.values():
            usados.update(cara)
        for clave, vert in pts.items():
            if not vert.link_faces:
                bm.verts.remove(vert)

    def cilindro(self, mat, base, radio, alto, lados=10, eje="z", rot=None):
        bm = self.bm(mat)
        res = bmesh.ops.create_cone(bm, cap_ends=True, segments=lados,
                                    radius1=radio, radius2=radio, depth=alto)
        m = Matrix.Identity(4)
        if eje == "x":
            m = Matrix.Rotation(math.pi / 2, 4, "Y")
        elif eje == "y":
            m = Matrix.Rotation(math.pi / 2, 4, "X")
        if rot is not None:
            m = rot @ m
        bmesh.ops.transform(bm, matrix=m, verts=res["verts"])
        bmesh.ops.translate(bm, vec=Vector(base), verts=res["verts"])

    def cono(self, mat, base, r1, r2, alto, lados=12):
        bm = self.bm(mat)
        res = bmesh.ops.create_cone(bm, cap_ends=True, segments=lados,
                                    radius1=r1, radius2=r2, depth=alto)
        bmesh.ops.translate(bm, vec=Vector(base), verts=res["verts"])

    def quad(self, mat, esquinas, colores=None):
        bm = self.bm(mat)
        marca = bm.faces.layers.int.get("plano") or bm.faces.layers.int.new("plano")
        capa_col = None
        if colores is not None:
            capa_col = bm.loops.layers.color.get("Col") or bm.loops.layers.color.new("Col")
        verts = [bm.verts.new(p) for p in esquinas]
        cara = bm.faces.new(verts)
        cara[marca] = 1
        if colores is not None:
            for loop, col in zip(cara.loops, colores):
                loop[capa_col] = col

    def crear_objetos(self, prefijo, coleccion=None, suavizar=False):
        objetos = []
        for mat, bm in self.mallas.items():
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            # los planos sueltos (pisos, barranca, tosca) siempre miran hacia arriba
            marca = bm.faces.layers.int.get("plano")
            if marca is not None:
                for f in bm.faces:
                    if f[marca] == 1:
                        f.normal_update()
                        if f.normal.z < 0:
                            f.normal_flip()
            malla = bpy.data.meshes.new(f"{prefijo}_{mat}")
            bm.to_mesh(malla)
            bm.free()
            malla.materials.append(material(mat))
            obj = bpy.data.objects.new(f"{prefijo}_{mat}", malla)
            (coleccion or bpy.context.scene.collection).objects.link(obj)
            objetos.append(obj)
        self.mallas = {}
        return objetos


def exportar_glb(ruta, animaciones=False, seleccion=None):
    if seleccion is not None:
        bpy.ops.object.select_all(action="DESELECT")
        for o in seleccion:
            o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=ruta,
        export_format="GLB",
        use_selection=seleccion is not None,
        export_animations=animaciones,
        export_animation_mode="ACTIONS",
        export_yup=True,
        export_apply=True,
    )


def azar(semilla):
    return random.Random(semilla)
