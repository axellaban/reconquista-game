"""El carro del aguatero: pipa de roble sobre dos ruedas de rayos, con varas para tirar de él.
Las ruedas van sueltas para que giren. Frente hacia -Y (en Godot, +Z).

    blender -b --python blender/carro.py -- assets/piezas assets/texturas
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import comun  # noqa: E402

RADIO = 0.62
TROCHA = 0.62


def material(nombre, color=None, normal=None, tinte=(1, 1, 1, 1), rug=0.8, tono=(1, 1, 1)):
    m = bpy.data.materials.new(nombre)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = rug
    b.inputs["Base Color"].default_value = tinte
    if color:
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = imagen(color, "color", tono)
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
        r = m.node_tree.nodes.new("ShaderNodeTexImage")
        r.image = imagen(normal, "normal")
        n = m.node_tree.nodes.new("ShaderNodeNormalMap")
        m.node_tree.links.new(r.outputs["Color"], n.inputs["Color"])
        m.node_tree.links.new(n.outputs["Normal"], b.inputs["Normal"])
        o = imagen(normal, "rugosidad")
        k = m.node_tree.nodes.new("ShaderNodeTexImage")
        k.image = o
        sep = m.node_tree.nodes.new("ShaderNodeSeparateColor")
        m.node_tree.links.new(k.outputs["Color"], sep.inputs["Color"])
        m.node_tree.links.new(sep.outputs["Green"], b.inputs["Roughness"])
    return m


def imagen(ruta, que="color", tinte=(1, 1, 1)):
    """Las texturas del juego vienen empaquetadas: el color en gris con la altura en alfa, y el relieve
    con la normal en RG y la rugosidad en B. Acá se separan para el glTF."""
    a = bpy.data.images.load(ruta, check_existing=False)
    a.alpha_mode = "CHANNEL_PACKED"
    a.scale(512, 512)
    px = np.empty(512 * 512 * 4, dtype=np.float32)
    a.pixels.foreach_get(px)
    px = px.reshape(-1, 4)
    if que == "color":
        px[:, :3] = np.clip(px[:, :3] * np.array(tinte), 0, 1)
    elif que == "normal":
        x, y = px[:, 0] * 2 - 1, px[:, 1] * 2 - 1
        px[:, 2] = np.sqrt(np.clip(1 - x * x - y * y, 0.04, 1)) * 0.5 + 0.5
    else:
        px[:, 1] = np.clip(px[:, 2] * 0.35 + 0.62, 0, 1)
        px[:, 0], px[:, 2] = 1.0, 0.0
    px[:, 3] = 1.0
    b = bpy.data.images.new(os.path.basename(ruta).split(".")[0] + "_" + que, 512, 512)
    if que != "color":
        b.colorspace_settings.name = "Non-Color"
    b.pixels.foreach_set(px.ravel())
    b.pack()
    return b


class Armado:
    def __init__(self):
        self.v, self.f, self.uv, self.m = [], [], [], []

    def cara(self, ps, uvs, mat):
        i = len(self.v)
        self.v += [tuple(p) for p in ps]
        self.f.append(tuple(range(i, i + len(ps))))
        self.uv += uvs
        self.m.append(mat)

    def viga(self, a, b, ancho, alto, mat=0, arriba=(0, 0, 1), punta=1.0):
        """Listón de a hasta b: la veta corre a lo largo."""
        a, b = Vector(a), Vector(b)
        e = (b - a).normalized()
        u = Vector(arriba)
        s = e.cross(u).normalized()
        u = s.cross(e)
        largo = (b - a).length
        def q(p, sx, sz, k):
            return p + s * sx * ancho / 2 * k + u * sz * alto / 2 * k
        c0 = [q(a, x, z, 1) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        c1 = [q(b, x, z, punta) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        d = (a.x * 1.7 + a.y * 2.3 + a.z * 3.1) % 1.0
        for i in range(4):
            j = (i + 1) % 4
            w = ancho if i % 2 == 0 else alto
            self.cara([c0[i], c0[j], c1[j], c1[i]], [(d + i * .13, d), (d + i * .13 + w, d), (d + i * .13 + w, d + largo), (d + i * .13, d + largo)], mat)
        for c in (c0[::-1], c1):
            self.cara(c, [(d, d), (d + ancho, d), (d + ancho, d + alto), (d, d + alto)], mat)

    def aro(self, r0, r1, x0, x1, n, mat):
        """Corona alrededor del eje X."""
        for i in range(n):
            a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            p = lambda r, t, x: Vector((x, r * math.cos(t), r * math.sin(t)))
            l = r1 * (b - a)
            v = i * l
            w, h = x1 - x0, r1 - r0
            self.cara([p(r1, a, x0), p(r1, b, x0), p(r1, b, x1), p(r1, a, x1)], [(0, v), (0, v + l), (w, v + l), (w, v)], mat)
            self.cara([p(r0, a, x1), p(r0, b, x1), p(r0, b, x0), p(r0, a, x0)], [(0, v), (0, v + l), (w, v + l), (w, v)], mat)
            self.cara([p(r1, a, x1), p(r1, b, x1), p(r0, b, x1), p(r0, a, x1)], [(0, v), (0, v + l), (h, v + l), (h, v)], mat)
            self.cara([p(r0, a, x0), p(r0, b, x0), p(r1, b, x0), p(r1, a, x0)], [(0, v), (0, v + l), (h, v + l), (h, v)], mat)

    def objeto(self, nombre, mats):
        me = bpy.data.meshes.new(nombre)
        me.from_pydata(self.v, [], self.f)
        for m in mats:
            me.materials.append(m)
        uv = me.uv_layers.new()
        for i, t in enumerate(self.uv):
            uv.data[i].uv = t
        for p, m in zip(me.polygons, self.m):
            p.material_index = m
        o = bpy.data.objects.new(nombre, me)
        bpy.context.scene.collection.objects.link(o)
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode="OBJECT")
        bi = o.modifiers.new("b", "BEVEL")
        bi.width, bi.segments, bi.limit_method = 0.006, 1, "ANGLE"
        o.select_set(False)
        return o


def rueda():
    a = Armado()
    a.aro(RADIO - 0.085, RADIO - 0.012, -0.035, 0.035, 28, 0)     # camas de madera
    a.aro(RADIO - 0.012, RADIO, -0.030, 0.030, 28, 1)             # llanta de hierro
    a.aro(0.0, 0.095, -0.10, 0.10, 12, 0)                         # maza
    a.aro(0.095, 0.105, 0.055, 0.08, 12, 1)
    a.aro(0.095, 0.105, -0.08, -0.055, 12, 1)
    a.aro(0.0, 0.035, -0.13, 0.13, 8, 1)
    for i in range(12):
        t = 2 * math.pi * (i + 0.5) / 12
        d = Vector((0, math.cos(t), math.sin(t)))
        a.viga(d * 0.08, d * (RADIO - 0.07), 0.045, 0.038, 0, arriba=(1, 0, 0), punta=0.8)
    return a


def main():
    salida, tex = comun.argumentos()[:2]
    comun.escena_vacia()
    madera = material("carro_madera", f"{tex}/mueble_color.webp", f"{tex}/mueble_relieve.webp", tono=(0.56, 0.42, 0.30))
    hierro = material("carro_hierro", None, None, (0.055, 0.050, 0.047, 1), 0.5)
    mats = [madera, hierro]
    raiz = bpy.data.objects.new("carro", None)
    bpy.context.scene.collection.objects.link(raiz)
    for lado, n in ((-1, "rueda_i"), (1, "rueda_d")):
        o = rueda().objeto(n, mats)
        o.location = (lado * TROCHA, 0, RADIO)
        o.parent = raiz
    c = Armado()
    c.viga((-TROCHA + 0.05, 0, RADIO), (TROCHA - 0.05, 0, RADIO), 0.09, 0.09)                      # eje
    for s in (-1, 1):
        c.viga((s * 0.36, 0.80, RADIO + 0.09), (s * 0.36, -0.75, RADIO + 0.09), 0.075, 0.10)      # largueros
        c.viga((s * 0.36, -0.74, RADIO + 0.09), (s * 0.27, -1.72, RADIO + 0.24), 0.055, 0.065, punta=0.75)   # varas
        c.viga((s * 0.34, 0.60, RADIO + 0.12), (s * 0.40, 0.60, RADIO + 0.62), 0.05, 0.06, arriba=(0, 1, 0))      # estacas
        c.viga((s * 0.34, -0.52, RADIO + 0.12), (s * 0.40, -0.52, RADIO + 0.62), 0.05, 0.06, arriba=(0, 1, 0))
        c.viga((s * 0.30, -0.70, RADIO + 0.05), (s * 0.30, -0.74, 0.06), 0.045, 0.045, arriba=(0, 1, 0), punta=0.8)   # pie de apoyo
    for y in (-0.72, -0.30, 0.28, 0.72):
        c.viga((-0.40, y, RADIO + 0.15), (0.40, y, RADIO + 0.15), 0.10, 0.045)
    c.viga((-0.33, -1.58, RADIO + 0.22), (0.33, -1.58, RADIO + 0.22), 0.045, 0.045)                 # travesaño para empujar
    cuerpo = c.objeto("cuerpo", mats)
    cuerpo.parent = raiz
    # la pipa: el barril escaneado, acostado
    bpy.ops.import_scene.gltf(filepath=f"{salida}/barril.glb")
    b = [o for o in bpy.context.selected_objects if o.type == "MESH"][0]
    b.data.transform(b.matrix_world)
    b.parent = None
    b.matrix_world = Matrix.Identity(4)
    largo = max(v.co.z for v in b.data.vertices)
    diam = max(v.co.x for v in b.data.vertices) * 2
    b.data.transform(Matrix.Translation((0, 0.66, RADIO + 0.56)) @ Matrix.Rotation(math.radians(90), 4, "X") @
                     Matrix.Diagonal((0.80 / diam, 0.80 / diam, 1.32 / largo, 1)))
    b.name = "pipa"
    b.parent = raiz
    ruta = f"{salida}/carro_agua.glb"
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=ruta, export_format="GLB", export_yup=True, export_apply=True, export_animations=False,
                              export_image_format="WEBP", export_image_quality=85)
    print("CARRO", os.path.getsize(ruta) // 1024, "KB")
    heno(salida, tex)


def heno(salida, tex):
    """La carreta de heno de la calle: una sola malla, porque queda quieta. Largo sobre el eje X."""
    comun.escena_vacia()
    madera = material("carro_madera", f"{tex}/mueble_color.webp", f"{tex}/mueble_relieve.webp", tono=(0.56, 0.42, 0.30))
    hierro = material("carro_hierro", None, None, (0.055, 0.050, 0.047, 1), 0.5)
    paja = material("carro_paja", f"{tex}/paja_color.webp", f"{tex}/paja_relieve.webp", tono=(0.98, 0.80, 0.46))
    mats = [madera, hierro, paja]
    partes = []
    for s in (-1, 1):
        o = rueda().objeto("r", mats)
        o.data.transform(Matrix.Translation((s * 0.60, 0, RADIO)))
        partes.append(o)
    c = Armado()
    c.viga((-0.58, 0, RADIO), (0.58, 0, RADIO), 0.10, 0.10)
    h = RADIO + 0.12
    for i in range(6):
        x = -0.40 + i * 0.16
        c.viga((x, 1.05, h), (x, -1.05, h), 0.15, 0.04)
    for y in (-0.9, 0.0, 0.9):
        c.viga((-0.52, y, h - 0.06), (0.52, y, h - 0.06), 0.08, 0.08)
    for s in (-1, 1):
        for z in (0.20, 0.42):
            c.viga((s * 0.53, 1.06, h + z), (s * 0.53, -1.06, h + z), 0.035, 0.12)
        for y in (-1.0, -0.35, 0.35, 1.0):
            c.viga((s * 0.50, y, h - 0.05), (s * 0.56, y, h + 0.62), 0.05, 0.05, arriba=(0, 1, 0), punta=0.8)
        c.viga((s * 0.36, -1.0, h - 0.06), (s * 0.30, -2.05, 0.10), 0.06, 0.07, punta=0.75)
    partes.append(c.objeto("cuerpo", mats))
    # el heno: montón irregular
    import random
    from mathutils import noise
    random.seed(4)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=16)
    m = bpy.context.view_layer.objects.active
    for v in m.data.vertices:
        q = v.co.copy()
        k = 1.0 + 0.16 * noise.noise(q * 2.2) + 0.09 * noise.noise(q * 6.0)
        v.co = Vector((math.copysign(abs(q.x) ** 0.7, q.x) * 0.50 * k, math.copysign(abs(q.y) ** 0.7, q.y) * 1.08 * k, max(q.z, -0.12) * 0.72 * k + h + 0.12))
    for f in m.data.polygons:
        f.use_smooth = True
    uv = m.data.uv_layers.active
    for l in m.data.loops:
        q = m.data.vertices[l.vertex_index].co
        uv.data[l.index].uv = (q.y * 0.9, (q.x + q.z) * 0.9)
    a = Armado()
    for _ in range(420):                     # pajas sueltas que rompen la silueta
        v = random.choice(m.data.vertices)
        if v.co.z < h + 0.15:
            continue
        n = Vector((v.co.x, v.co.y * 0.4, v.co.z - h)).normalized()
        d = (n * 0.5 + Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.7, 0.5)))).normalized() * random.uniform(0.12, 0.30)
        t = d.cross(n).normalized() * 0.010
        p = v.co
        a.cara([p - t, p + t, p + d + t * 0.4, p + d - t * 0.4], [(p.y, p.x), (p.y + 0.03, p.x), (p.y + 0.03, p.x + 0.3), (p.y, p.x + 0.3)], 2)
    m.data.materials.clear()
    for x in mats:
        m.data.materials.append(x)
    for f in m.data.polygons:
        f.material_index = 2
    partes.append(m)
    me = bpy.data.meshes.new("pajas")
    me.from_pydata(a.v, [], a.f)
    for x in mats:
        me.materials.append(x)
    u = me.uv_layers.new()
    for i, t in enumerate(a.uv):
        u.data[i].uv = t
    for f in me.polygons:
        f.material_index = 2
    o = bpy.data.objects.new("pajas", me)
    bpy.context.scene.collection.objects.link(o)
    partes.append(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in partes:
        bpy.context.view_layer.objects.active = o
        for mod in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
    for o in partes:
        for l in o.data.uv_layers:
            l.name = "UVMap"
        o.select_set(True)
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = o.data.name = "carro_heno"
    o.data.transform(Matrix.Rotation(math.radians(90), 4, "Z"))
    ruta = f"{salida}/carro_heno.glb"
    bpy.ops.export_scene.gltf(filepath=ruta, export_format="GLB", export_yup=True, export_apply=True, export_animations=False,
                              export_image_format="WEBP", export_image_quality=85)
    print("HENO", os.path.getsize(ruta) // 1024, "KB", len(o.data.polygons))


if __name__ == "__main__":
    main()
