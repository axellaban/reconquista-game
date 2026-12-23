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
    "farol": (0.16, 0.15, 0.15),
    "barro": (0.47, 0.37, 0.27),
    "ladrillo": (0.68, 0.38, 0.27),
    "baldosa": (0.62, 0.42, 0.32),
    "azotea": (0.94, 0.50, 0.30),
    "piedra": (0.55, 0.54, 0.50),
    "ventana": (0.10, 0.10, 0.13),
    "luz": (1.00, 0.80, 0.45),
    "agua": (0.10, 0.11, 0.10),
    "cuero": (0.35, 0.22, 0.12),
    "paja": (0.78, 0.66, 0.38),
    "casaca": (0.62, 0.10, 0.09),
    "casaca_azul": (0.10, 0.14, 0.27),
    "piel_oso": (0.05, 0.04, 0.035),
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
    "cal_celeste": (0.80, 0.83, 0.82),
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
    "arena": (0.62, 0.52, 0.38), "limo": (0.42, 0.34, 0.25), "tierra": (0.45, 0.35, 0.25),
    "vereda": (0.66, 0.42, 0.31),
    "cornisa": (0.95, 0.93, 0.86),
    # vestuario
    "pelo": (0.16, 0.10, 0.07), "pelo_negro": (0.07, 0.06, 0.07), "pelo_cano": (0.66, 0.64, 0.60),
    "vivos": (0.93, 0.80, 0.50), "manta": (0.52, 0.54, 0.58), "faja": (0.62, 0.10, 0.14),
    "camisa": (0.93, 0.88, 0.76), "camisa_ocre": (0.80, 0.60, 0.34), "chaleco": (0.24, 0.32, 0.30),
    "calzon": (0.44, 0.34, 0.25), "azul": (0.24, 0.38, 0.58), "capote": (0.24, 0.27, 0.40), "esclavina": (0.33, 0.37, 0.52),
    "gris": (0.62, 0.62, 0.66), "ojo": (0.04, 0.03, 0.04),
    "naranja": (0.92, 0.50, 0.12),
    "papel": (0.93, 0.88, 0.74),
    "pollera": (0.13, 0.28, 0.30), "delantal": (0.80, 0.74, 0.62), "corpino": (0.30, 0.13, 0.18), "rebozo": (0.62, 0.40, 0.17),
    # ajuar
    "casaca_vieja": (0.45, 0.16, 0.13), "arpillera": (0.62, 0.52, 0.36), "lona": (0.76, 0.72, 0.60),
    "alfombra_roja": (0.52, 0.16, 0.13), "alfombra_azul": (0.16, 0.22, 0.32), "alfombra_crema": (0.74, 0.65, 0.47),
    # follaje (tarjetas con recorte)
    "hojas": (0.36, 0.50, 0.24),
    "hojas_ombu": (0.30, 0.46, 0.22),
    "hojas_sauce": (0.46, 0.56, 0.27),
    "hojas_parra": (0.42, 0.52, 0.22),
    "hojas_malvon": (0.40, 0.55, 0.30),
    "pastito": (0.44, 0.52, 0.24),
    "junco": (0.42, 0.46, 0.22),
    "flor": (0.86, 0.22, 0.20),
}


def ruido(x, y):
    from mathutils import noise
    return noise.noise(Vector((x, y, 0.37)))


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

    def cono(self, mat, base, r1, r2, alto, lados=12, rot=None):
        bm = self.bm(mat)
        res = bmesh.ops.create_cone(bm, cap_ends=True, segments=lados,
                                    radius1=r1, radius2=r2, depth=alto)
        if rot is not None:
            bmesh.ops.transform(bm, matrix=rot, verts=res["verts"])
        bmesh.ops.translate(bm, vec=Vector(base), verts=res["verts"])

    def bola(self, mat, centro, radio):
        bm = self.bm(mat)
        res = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=radio)
        bmesh.ops.translate(bm, vec=Vector(centro), verts=res["verts"])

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

    def crear_objetos(self, prefijo, coleccion=None, suavizar=False, trozo=0.0):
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
            capa = bm.loops.layers.color.get("Col")
            sectores = {}
            for f in bm.faces:
                c = f.calc_center_median()
                clave = (0, 0) if not trozo else (math.floor(c.x / trozo), math.floor(c.y / trozo))
                sectores.setdefault(clave, []).append(f)
            for clave, caras in sorted(sectores.items()):
                indice, verts, polis, cols = {}, [], [], []
                for f in caras:
                    poli = []
                    for loop in f.loops:
                        v = loop.vert
                        if v not in indice:
                            indice[v] = len(verts)
                            verts.append(v.co.copy())
                        poli.append(indice[v])
                        if capa:
                            cols.append(tuple(loop[capa]))
                    polis.append(poli)
                nombre = f"{prefijo}_{mat}" + (f"_{clave[0]}_{clave[1]}" if trozo else "")
                malla = bpy.data.meshes.new(nombre)
                malla.from_pydata(verts, [], polis)
                if capa:
                    at = malla.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
                    for i, col in enumerate(cols):
                        at.data[i].color = col
                malla.materials.append(material(mat))
                malla.update()
                obj = bpy.data.objects.new(nombre, malla)
                (coleccion or bpy.context.scene.collection).objects.link(obj)
                objetos.append(obj)
            bm.free()
        self.mallas = {}
        return objetos


class Follaje:
    """Hojas como tarjetas con recorte: cada una mira hacia afuera de la copa y lleva la
    normal de la copa entera, así el árbol se ilumina como un volumen y no como papelitos.
    Color de vértice: R = sombra interior, G = cuánto la mueve el viento."""

    def __init__(self, rng):
        self.rng = rng
        self.t = {}

    def tarjeta(self, mat, c, derecha, arriba, normal, uv, sombra=1.0, viento=(0.0, 1.0)):
        c, d, a, n = Vector(c), Vector(derecha), Vector(arriba), Vector(normal).normalized()
        u0, v0, u1, v1 = uv
        self.t.setdefault(mat, []).append((
            [c - d - a, c + d - a, c + d + a, c - d + a],
            [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], n, sombra, viento))

    def cuarto(self):
        q = self.rng.randint(0, 3)
        x, y = (q % 2) * 0.5, (q // 2) * 0.5
        return (x + 0.004, y + 0.004, x + 0.496, y + 0.496)

    def copa(self, mat, c, radios, n, tam, viento=1.0, abajo=-0.35):
        r = self.rng
        c = Vector(c)
        for _ in range(n):
            while True:
                z = r.uniform(abajo, 1.0)
                a = r.uniform(0, 2 * math.pi)
                k = math.sqrt(max(0.0, 1 - z * z))
                dir_ = Vector((math.cos(a) * k, math.sin(a) * k, z))
                if dir_.length > 0.5:
                    break
            hondo = r.uniform(0.62, 1.0)
            p = c + Vector((dir_.x * radios[0], dir_.y * radios[1], dir_.z * radios[2])) * hondo
            n_t = (dir_ + Vector((r.uniform(-0.55, 0.55), r.uniform(-0.55, 0.55), r.uniform(-0.2, 0.7)))).normalized()
            t = n_t.cross(Vector((0, 0, 1)))
            t = t.normalized() if t.length > 0.05 else Vector((1, 0, 0))
            b = n_t.cross(t)
            g = r.uniform(0, 2 * math.pi)
            s = tam * r.uniform(0.75, 1.25) * 0.5
            d = (t * math.cos(g) + b * math.sin(g)) * s
            u = (b * math.cos(g) - t * math.sin(g)) * s
            luz = 0.45 + 0.55 * max(0.0, (hondo - 0.62) / 0.38) * (0.55 + 0.45 * (dir_.z * 0.5 + 0.5))
            self.tarjeta(mat, p, d, u, dir_ + Vector((0, 0, 0.35)), self.cuarto(), luz, (viento, viento))

    def cortina(self, mat, c, radio, largo, n, ancho=0.9):
        """Ramas de sauce que cuelgan alrededor de la copa."""
        r = self.rng
        c = Vector(c)
        for _ in range(n):
            a = r.uniform(0, 2 * math.pi)
            rad = radio * r.uniform(0.55, 1.05)
            l = largo * r.uniform(0.65, 1.1) * (0.75 + 0.35 * rad / radio)
            p = c + Vector((math.cos(a) * rad, math.sin(a) * rad, -l / 2 + r.uniform(-0.1, 0.35)))
            t = Vector((-math.sin(a), math.cos(a), 0)) * ancho * 0.5 * r.uniform(0.8, 1.2)
            q = self.rng.randint(0, 3)
            x, y = (q % 2) * 0.5, (q // 2) * 0.5
            self.tarjeta(mat, p, t, Vector((math.cos(a) * 0.12, math.sin(a) * 0.12, l / 2)), Vector((math.cos(a), math.sin(a), 0.5)),
                         (x + 0.004, y + 0.004, x + 0.496, y + 0.496), r.uniform(0.6, 1.0), (1.6, 0.3))

    def mata(self, mat, c, alto, n=2, atlas=4):
        """Yuyos: tarjetas verticales cruzadas."""
        r = self.rng
        g = r.uniform(0, math.pi)
        for k in range(n):
            a = g + k * math.pi / n
            q = r.randint(0, atlas - 1)
            t = Vector((math.cos(a), math.sin(a), 0)) * alto * 0.5
            self.tarjeta(mat, Vector(c) + Vector((0, 0, alto * 0.5)), t, Vector((0, 0, alto * 0.5)), (0, 0, 1),
                         (q / atlas + 0.004, 0.004, (q + 1) / atlas - 0.004, 0.99), r.uniform(0.7, 1.0), (0.0, 0.5))

    def crear_objetos(self, prefijo, trozo=18.0):
        objetos = []
        for mat, lista in self.t.items():
            sect = {}
            for t in lista:
                c = t[0][0]
                sect.setdefault((math.floor(c.x / trozo), math.floor(c.y / trozo)), []).append(t)
            for clave, ts in sorted(sect.items()):
                verts, polis, uvs, normales, cols = [], [], [], [], []
                for esq, uv, n, sombra, viento in ts:
                    i = len(verts)
                    verts += esq
                    polis.append([i, i + 1, i + 2, i + 3])
                    uvs += uv
                    normales += [n] * 4
                    cols += [(sombra, viento[0] * 0.5, 0, 1)] * 2 + [(sombra, viento[1] * 0.5, 0, 1)] * 2
                nombre = f"{prefijo}_{mat}_{clave[0]}_{clave[1]}"
                m = bpy.data.meshes.new(nombre)
                m.from_pydata(verts, [], polis)
                capa = m.uv_layers.new(name="UVMap")
                for i, uv in enumerate(uvs):
                    capa.data[i].uv = uv
                at = m.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
                for i, c in enumerate(cols):
                    at.data[i].color = c
                m.materials.append(material(mat))
                m.update()
                m.normals_split_custom_set([tuple(n) for n in normales])
                o = bpy.data.objects.new(nombre, m)
                bpy.context.scene.collection.objects.link(o)
                objetos.append(o)
        return objetos


def exportar_glb(ruta, animaciones=False, seleccion=None, **extra):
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
        export_vertex_color="ACTIVE",
        **extra,
    )


def azar(semilla):
    return random.Random(semilla)
