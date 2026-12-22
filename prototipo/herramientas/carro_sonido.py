"""Sintetiza el rodar del carro: traqueteo de las llantas en el barro y el chirrido del eje (sin grabaciones).

    python3 herramientas/carro_sonido.py assets/audio/sfx
"""
import subprocess
import sys

import numpy as np

FS = 44100
r = np.random.default_rng(71)
n = FS * 6
t = np.arange(n) / FS


def filtrar(x, bajo, alto):
    f = np.fft.rfftfreq(len(x), 1 / FS)
    return np.fft.irfft(np.fft.rfft(x) / (1 + (f / alto) ** 4) * (1 - 1 / (1 + (f / bajo) ** 4)), len(x))


roda = filtrar(r.standard_normal(n), 40, 260)
roda *= 0.7 + 0.3 * np.sin(2 * np.pi * t * 0.5)
golpes = np.zeros(n)
for i in range(30):                       # los rayos y las piedras: golpecitos de madera
    a = (i / 30 * 6 + r.uniform(-0.06, 0.06)) % 6
    d = (t - a) % 6
    golpes += r.uniform(0.3, 1.0) * np.exp(-d / 0.035) * np.sin(2 * np.pi * r.uniform(120, 210) * d)
chirrido = np.zeros(n)
for i in range(4):                        # el eje pide grasa
    d = (t - i * 1.5 - 0.3) % 6
    env = np.exp(-((d - 0.22) / 0.11) ** 2)
    fr = 620 + 90 * np.sin(2 * np.pi * d * 2.1) + 40 * i
    chirrido += env * np.sign(np.sin(2 * np.pi * np.cumsum(fr) / FS)) * (0.6 + 0.4 * r.random())
chirrido = filtrar(chirrido, 500, 2400)
x = roda / np.abs(roda).max() + 0.55 * golpes + 0.16 * chirrido
x = x / np.abs(x).max() * 0.8
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(FS), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4",
                f"{sys.argv[1]}/carro.ogg"], input=x.astype(np.float32).tobytes(), check=True)
