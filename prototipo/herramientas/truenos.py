"""Sintetiza los truenos y el aguacero (ruido filtrado, sin grabaciones).

    python3 herramientas/truenos.py assets/audio/sfx
"""
import subprocess
import sys

import numpy as np

FS = 44100
r = np.random.default_rng(1806)


def filtrar(x, bajo, alto, orden=2):
    f = np.fft.rfftfreq(len(x), 1 / FS)
    h = 1 / (1 + (f / alto) ** (2 * orden)) * (1 - 1 / (1 + (f / max(bajo, 1)) ** (2 * orden)))
    return np.fft.irfft(np.fft.rfft(x) * h, len(x))


def guardar(n, x, pico=0.85, q=4):
    x = np.tanh(x / np.abs(x).max() * 1.6)
    x = x / np.abs(x).max() * pico
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(FS), "-ac", "1", "-i", "-", "-c:a", "libvorbis",
                    "-q:a", str(q), f"{sys.argv[1]}/{n}.ogg"], input=x.astype(np.float32).tobytes(), check=True)


for k in (1, 2):
    n = int(FS * (6.5 + k))
    t = np.arange(n) / FS
    env = np.zeros(n)
    for _ in range(9 + 4 * k):       # el rayo se oye por tramos: varios golpes que se pisan
        a = r.uniform(0, 3.2)
        env += r.uniform(0.3, 1.0) * np.exp(-np.clip(t - a, 0, None) / r.uniform(0.25, 1.3)) * np.clip((t - a) / 0.05, 0, 1)
    retumbo = filtrar(r.standard_normal(n), 22, 130) * env
    cuerpo = filtrar(r.standard_normal(n), 90, 700) * env * np.exp(-t / 1.4) * 0.22
    chas = filtrar(r.standard_normal(n), 900, 5000) * np.exp(-t / 0.18) * (0.10 if k == 1 else 0.0)
    guardar(f"trueno_{k}", (retumbo + cuerpo + chas) * np.clip((n / FS - t) / 2.0, 0, 1))

n = FS * 12
x = filtrar(r.standard_normal(n), 350, 7500, 1) + 0.6 * filtrar(r.standard_normal(n), 60, 420, 1)
x *= 1 + 0.18 * filtrar(r.standard_normal(n), 0.05, 0.6) / 0.004 * 0.02
gotas = np.zeros(n)
for i in r.integers(0, n - 900, 2600):
    m = 900
    gotas[i:i + m] += r.uniform(0.2, 1.0) * np.sin(2 * np.pi * r.uniform(700, 2600) * np.arange(m) / FS) * np.exp(-np.arange(m) / 90)
x = x / x.std() + gotas * 1.6
c = FS                                # cruza el final con el principio: el bucle no se nota
w = np.linspace(0, 1, c)
x[:c] = x[:c] * w ** 0.5 + x[-c:] * (1 - w) ** 0.5
guardar("aguacero", x[:-c], 0.5, 5)
print("truenos y aguacero")
