"""Una roca de la costa (tosca gastada por el río): bloque quebrado, con cantos redondeados y grietas.
   blender -b --python blender/roca.py -- assets/piezas/roca.glb [solo-medir]"""
import sys

import bmesh
import bpy
from mathutils import Vector, noise

salida = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
if len(salida) > 1:
    bpy.ops.import_scene.gltf(filepath=salida[0])
    for o in bpy.data.objects:
        if o.type == "MESH":
            q = [o.matrix_world @ v.co for v in o.data.vertices]
            print("MEDIDA", [(round(min(p[i] for p in q), 2), round(max(p[i] for p in q), 2)) for i in range(3)], len(q))
    sys.exit()

bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=5, radius=1.0)
# se lo corta con planos (las caras por donde partió) y se gastan los filos
cortes = [(Vector((0.9, 0.2, 0.35)), 0.74), (Vector((-0.7, 0.6, 0.3)), 0.70), (Vector((-0.2, -0.95, 0.25)), 0.72), (Vector((0.15, 0.1, 1.0)), 0.60),
          (Vector((0.5, -0.6, 0.65)), 0.70), (Vector((-0.75, -0.45, 0.5)), 0.72), (Vector((0.35, 0.85, 0.55)), 0.73)]
for v in bm.verts:
    d = v.co.normalized()
    r = 1.0
    for n, k in cortes:
        n = n.normalized()
        c = d.dot(n)
        if c > 0.05:
            # mínimo suave: el filo queda redondeado
            a, b, s = r, k / c, 0.07
            h = max(s - abs(a - b), 0.0) / s
            r = min(a, b) - h * h * s * 0.25
    p = d * r
    r += 0.13 * noise.noise(p * 1.3 + Vector((3, 1, 7))) + 0.055 * noise.noise(p * 3.1) + 0.022 * noise.noise(p * 7.5) + 0.009 * noise.noise(p * 17.0)
    # grietas: donde una capa de ruido cruza el cero
    g = abs(noise.noise(p * 1.9 + Vector((9, 4, 2))))
    r -= 0.055 * max(0.0, 1.0 - g / 0.045)
    v.co = d * r
xs = [v.co for v in bm.verts]
lo = Vector([min(p[i] for p in xs) for i in range(3)]); hi = Vector([max(p[i] for p in xs) for i in range(3)])
for v in bm.verts:
    # apoyada, de las mismas medidas que usan los niveles
    v.co = Vector(((v.co.x - (lo.x + hi.x) / 2) / (hi.x - lo.x) * 1.9, (v.co.y - (lo.y + hi.y) / 2) / (hi.y - lo.y) * 1.75, (v.co.z - lo.z) / (hi.z - lo.z) * 1.6))
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0.17), plane_no=(0, 0, 1), clear_inner=True)
for v in bm.verts:
    v.co.z = (v.co.z - 0.17)
for f in bm.faces:
    f.smooth = True
m = bpy.data.meshes.new("roca")
bm.to_mesh(m)
m.materials.append(bpy.data.materials.new("tosca"))
o = bpy.data.objects.new("roca", m)
bpy.context.collection.objects.link(o)
bpy.context.view_layer.objects.active = o
mod = o.modifiers.new("d", "DECIMATE")
mod.ratio = 0.35
bpy.ops.export_scene.gltf(filepath=salida[0], export_apply=True, export_yup=True)
