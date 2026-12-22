"""Retratos de la interfaz: saca un busto de cada personaje y lo pasa a grabado (tinta y aguada).

Uso:
    blender -b --python blender/retratos.py -- assets/personajes assets/ui [tipo,tipo]
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402

import comun  # noqa: E402

N = 512
TIPOS = {"pocero": 24, "aguatero": -22, "soldado": 28, "soldado_b": -24, "oficial": -26, "sereno": 20}


def ruido(n, esc, semilla):
    r = np.random.default_rng(semilla)
    g = r.random((esc + 2, esc + 2))
    x = np.linspace(0, esc, n)
    i = x.astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    a = g[i][:, i] * (1 - f) + g[i][:, i + 1] * f
    b = g[i + 1][:, i] * (1 - f) + g[i + 1][:, i + 1] * f
    return a * (1 - f[:, None]) + b * f[:, None]


def grabado(rgba, semilla):
    a = rgba[..., 3]
    c = rgba[..., :3]
    lum = (c @ np.array([0.3, 0.59, 0.11]))
    lum = np.clip((lum - 0.04) / 0.80, 0, 1) ** 0.8
    # la cara a la sombra del sombrero también se tiene que leer: se reparte el tono de cada figura
    p0, p1 = np.percentile(lum[a > 0.5], [4, 90])
    lum = np.clip(0.35 * lum + 0.65 * np.clip((lum - p0) / (p1 - p0), 0, 1) ** 0.62, 0, 1)
    y, x = np.mgrid[0:N, 0:N].astype(float)
    # la línea del buril acompaña el volumen: se curva con la luz
    fase = (x * 0.55 + y) / 5.6 + lum * 2.6 + (ruido(N, 9, semilla) - 0.5) * 1.1
    fase2 = (x * 1.0 - y * 0.62) / 5.6 - lum * 2.0
    w = np.clip(0.70 - lum * 0.98, 0, 1)
    raya = np.clip(((1 - np.abs((fase % 1) * 2 - 1)) - (1 - w)) * 3.0, 0, 1)
    w2 = np.clip(0.22 - lum * 0.85, 0, 1)
    cruz = np.clip(((1 - np.abs((fase2 % 1) * 2 - 1)) - (1 - w2)) * 3.0, 0, 1)
    tinta = np.maximum(raya, cruz)
    # contornos por salto de color y de transparencia
    borde = np.zeros((N, N))
    for canal in (a * 1.4, c[..., 0], c[..., 1], c[..., 2]):
        gx = np.zeros((N, N)); gy = np.zeros((N, N))
        gx[:, 1:-1] = canal[:, 2:] - canal[:, :-2]
        gy[1:-1] = canal[2:] - canal[:-2]
        borde = np.maximum(borde, np.hypot(gx, gy))
    borde = np.clip((borde - 0.10) * 5, 0, 1)
    tinta = np.clip(np.maximum(tinta * a * 0.85, borde), 0, 1)
    papel = np.array([0.93, 0.87, 0.73])
    grano = (ruido(N, 90, semilla + 1) - 0.5) * 0.05 + (ruido(N, 6, semilla + 2) - 0.5) * 0.09
    # fondo: aguada azul noche que se deshace en los bordes
    r = np.hypot((x - N / 2) / (N / 2), (y - N * 0.55) / (N / 2)) + (ruido(N, 7, semilla + 3) - 0.5) * 0.5
    ag = np.clip(1.12 - r, 0, 1) ** 0.7 * 0.62
    fondo = papel * (1 - ag[..., None]) + np.array([0.33, 0.42, 0.52]) * ag[..., None]
    fr = np.clip(1 - np.abs(((x - y * 0.12) / 7.0 % 1) * 2 - 1) - 0.74, 0, 1) * 2 * ag
    fondo = fondo * (1 - fr[..., None] * 0.5)
    lav = np.clip(c, 0, 1) ** 0.50
    figura = papel * 0.30 + lav * 0.74
    out = fondo * (1 - a[..., None]) + figura * a[..., None]
    out = out * (1 + grano[..., None])
    out = out * (1 - tinta[..., None]) + np.array([0.13, 0.085, 0.07]) * tinta[..., None]
    return np.clip(out, 0, 1)


def main():
    args = comun.argumentos()
    tipos = args[2].split(",") if len(args) > 2 else list(TIPOS)
    os.makedirs(args[1], exist_ok=True)
    for k, t in enumerate(tipos):
        comun.escena_vacia()
        bpy.ops.import_scene.gltf(filepath=os.path.join(args[0], t + ".glb"))
        for o in list(bpy.data.objects):
            if o.name.startswith("Icosphere"):
                bpy.data.objects.remove(o)
        arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        act = next(a for a in bpy.data.actions if a.name.startswith(("Idle_Loop", "Firme_Loop")))
        arm.animation_data_create()
        for tr in list(arm.animation_data.nla_tracks):
            arm.animation_data.nla_tracks.remove(tr)
        arm.animation_data.action = act
        if act.slots:
            arm.animation_data.action_slot = act.slots[0]
        esc = bpy.context.scene
        esc.frame_set(3)
        arm.rotation_mode = "XYZ"
        arm.rotation_euler = (0, 0, math.radians(TIPOS[t]))
        cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = 0.57 if t == "aguatero" else 0.50
        e = Vector((0, -5, 0.25))
        cam.location = Vector((0, -0.05, 1.70)) + e
        cam.rotation_euler = (-e).to_track_quat("-Z", "Y").to_euler()
        esc.collection.objects.link(cam)
        esc.camera = cam
        for col, en, rot in (((1, 0.86, 0.66), 5.0, (1.50, 0.0, -0.75)), ((1, 0.86, 0.72), 3.0, (1.78, 0, 0.35)), ((0.5, 0.65, 1), 2.4, (1.2, 0, 2.2))):
            l = bpy.data.lights.new("l", "SUN")
            l.energy, l.color = en, col
            o = bpy.data.objects.new("l", l)
            o.rotation_euler = rot
            esc.collection.objects.link(o)
        w = bpy.data.worlds.new("w")
        esc.world = w
        w.color = (0.26, 0.28, 0.34)
        r = esc.render
        r.engine = "CYCLES"
        esc.cycles.samples = 24
        esc.cycles.use_denoising = False
        r.film_transparent = True
        r.resolution_x = r.resolution_y = N
        esc.view_settings.view_transform = "Raw"
        r.image_settings.file_format = "OPEN_EXR"
        ruta = os.path.join(bpy.app.tempdir, t + ".exr")
        r.filepath = ruta
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(ruta)
        d = np.array(img.pixels[:], np.float32).reshape(N, N, 4)[::-1]
        g = grabado(d.astype(float), 11 + k)
        sal = bpy.data.images.new("s", N, N)
        sal.pixels = np.dstack([g, np.ones((N, N))])[::-1].astype(np.float32).ravel().tolist()
        sal.filepath_raw = os.path.join(args[1], f"retrato_{t}.png")
        sal.file_format = "PNG"
        sal.save()
        print("RETRATO OK", t)


if __name__ == "__main__":
    main()
