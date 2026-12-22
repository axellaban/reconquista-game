"""Cascos, relincho, resoplido, cacareo, maullido y aleteo, sintetizados desde cero.

  python3 audio/animales.py assets/audio/sfx      (necesita numpy y ffmpeg)
"""
import os
import subprocess
import sys
import wave

import numpy as np

SR = 44100
R = np.random.default_rng(1806)


def t(d):
    return np.arange(int(d * SR)) / SR


def banda(x, a, b):
    f = np.fft.rfft(x)
    w = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (a / np.maximum(w, 1)) ** 4) / (1 + (w / b) ** 4)
    return np.fft.irfft(f, len(x))


def ruido(d):
    return R.standard_normal(int(d * SR))


def formantes(x, fs):
    f = np.fft.rfft(x)
    w = np.fft.rfftfreq(len(x), 1 / SR)
    g = sum(k / (1 + ((w - c) / q) ** 2) for c, q, k in fs)
    return np.fft.irfft(f * g, len(x))


def voz(freq, dureza=1.0, armonicos=26):
    """Tren de armónicos con la frecuencia dada en cada muestra."""
    fase = 2 * np.pi * np.cumsum(freq) / SR
    s = np.zeros(len(freq))
    for n in range(1, armonicos + 1):
        s += np.sin(n * fase) / n ** dureza * (freq * n < SR * .45)
    return s


def env(x, puntos):
    a = np.array(puntos, float)
    return np.interp(np.linspace(0, 1, len(x)), a[:, 0], a[:, 1]) * x


def casco(k):
    x = t(.22)
    piedra = sum(np.sin(2 * np.pi * f * x + R.random() * 6) * np.exp(-x * d) * g
                 for f, d, g in ((620 + 90 * k, 60, .9), (1130 + 140 * k, 85, .55), (1980 + 60 * k, 120, .28), (3300, 170, .14)))
    golpe = np.sin(2 * np.pi * (95 + 60 * np.exp(-x * 60)) * x) * np.exp(-x * 32) * 1.1
    roce = banda(ruido(.22), 900, 5200) * np.exp(-x * 70) * .5
    barro = banda(ruido(.22), 200, 1400) * np.exp(-np.abs(x - .035) * 60) * .18
    return piedra + golpe + roce + barro


def relincho():
    d = 1.75
    x = t(d)
    u = x / d
    f = np.interp(u, [0, .06, .16, .30, .55, .80, 1], [520, 900, 1240, 1130, 880, 640, 430])
    prof = np.interp(u, [0, .12, .3, 1], [0, .02, .10, .16])
    vib = 11.5 - 3.5 * u
    trem = np.sin(2 * np.pi * np.cumsum(vib) / SR)
    f = f * (1 + prof * trem) * (1 + .012 * np.interp(x, np.linspace(0, d, 90), R.standard_normal(90)))
    s = voz(f, .85, 22) * (.62 + .38 * trem * np.interp(u, [0, .2, 1], [0, .7, 1]))
    s = formantes(s, ((1150, 420, 1.0), (2300, 520, .75), (3500, 700, .38), (600, 260, .4)))
    s = s / np.abs(s).max() + banda(ruido(d), 1200, 6500) * .05
    s = env(s, ((0, 0), (.04, .8), (.18, 1), (.5, .8), (.8, .45), (1, 0)))
    r = resoplido() * .35
    return np.concatenate([s, np.zeros(int(.05 * SR)), r])


def resoplido():
    d = .62
    x = t(d)
    ale = .5 + .5 * np.sign(np.sin(2 * np.pi * np.cumsum(31 - 9 * x / d) / SR))
    ale = np.convolve(ale, np.ones(260) / 260, "same")
    s = formantes(ruido(d), ((420, 260, 1), (1300, 500, .5), (2800, 900, .25))) * (.25 + .75 * ale)
    return env(s / np.abs(s).max(), ((0, 0), (.08, 1), (.45, .8), (1, 0)))


def cacareo():
    s = np.zeros(0)
    for i, (d, f0, f1, g) in enumerate(((.085, 520, 430, .6), (.080, 540, 440, .7), (.09, 560, 450, .75), (.34, 620, 900, 1.0), (.10, 560, 440, .6))):
        x = t(d)
        f = np.interp(x / d, [0, .35, 1], [f0, max(f0, f1), f1 * .8])
        v = voz(f * (1 + .02 * np.sin(2 * np.pi * 34 * x)), .55, 18)
        v = formantes(v, ((1250, 380, 1), (2500, 600, .7), (4200, 900, .3))) + banda(ruido(d), 1500, 6000) * .4
        v = env(v / np.abs(v).max(), ((0, 0), (.12, 1), (.6, .7), (1, 0))) * g
        s = np.concatenate([s, v, np.zeros(int((.055 + .03 * R.random()) * SR))])
    return s


def maullido():
    d = .85
    x = t(d)
    u = x / d
    f = np.interp(u, [0, .15, .4, .75, 1], [430, 620, 700, 560, 400]) * (1 + .01 * np.sin(2 * np.pi * 6 * x))
    v = voz(f, .9, 24)
    a = formantes(v, ((500, 160, 1), (2400, 400, .6)))
    b = formantes(v, ((1000, 260, 1), (1700, 400, .8), (3200, 600, .3)))
    k = np.interp(u, [0, .3, .6, 1], [0, 1, .8, .1])
    s = a / np.abs(a).max() * (1 - k) + b / np.abs(b).max() * k
    return env(s, ((0, 0), (.12, .7), (.4, 1), (.8, .5), (1, 0)))


def aleteo():
    d = 1.6
    x = t(d)
    s = np.zeros(len(x))
    for _ in range(9):
        w = 9 + 4 * R.random()
        ini = R.random() * .35
        g = np.clip(np.sin(2 * np.pi * w * (x - ini)), 0, 1) ** 3 * (x > ini) * np.exp(-(x - ini) * (1.2 + R.random()))
        s += banda(ruido(d), 350, 3200) * g
    return s


def guardar(carpeta, nombre, s, pico=.8):
    s = s / np.abs(s).max() * pico
    n = int(.004 * SR)
    s[-n:] *= np.linspace(1, 0, n)
    p = subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "4",
                        os.path.join(carpeta, nombre + ".ogg")], input=(s * 32767).astype("<i2").tobytes())
    print(nombre, round(len(s) / SR, 2), "s", p.returncode)


c = sys.argv[1]
for i in range(3):
    guardar(c, f"casco_{i + 1}", casco(i - 1))
for f in (relincho, resoplido, cacareo, maullido, aleteo):
    guardar(c, f.__name__, f())


# ---------------------------------------------------------------- puertas
def puerta_abre():
    """Pestillo y quejido corto de bisagra."""
    d = .75
    x = t(d)
    p = sum(np.sin(2 * np.pi * f * x) * np.exp(-x * 70) * g for f, g in ((880, .6), (1740, .4), (2650, .25)))
    f = np.interp(x / d, [0, .2, .5, .8, 1], [310, 390, 470, 420, 330]) * (1 + .05 * np.interp(x, np.linspace(0, d, 40), R.standard_normal(40)))
    q = formantes(voz(f, .55, 20), ((900, 300, 1), (2100, 500, .7), (3600, 700, .4)))
    raspa = .4 + .6 * (np.sin(2 * np.pi * np.cumsum(np.interp(x / d, [0, 1], [42, 24])) / SR) > 0)
    q = env(q / np.abs(q).max() * raspa, ((0, 0), (.18, 0), (.32, .5), (.7, .32), (1, 0)))
    return p * .8 + q * .5 + banda(ruido(d), 200, 1800) * np.exp(-np.abs(x - .05) * 30) * .12


def puerta_cierra():
    d = .45
    x = t(d)
    golpe = sum(np.sin(2 * np.pi * f * x + i) * np.exp(-x * k) * g for i, (f, k, g) in enumerate(((92, 16, 1), (168, 24, .7), (310, 38, .4), (520, 60, .25))))
    y = np.maximum(x - .07, 0)
    pest = sum(np.sin(2 * np.pi * f * y) * np.exp(-y * 90) * g for f, g in ((1250, .35), (2300, .25))) * (x > .07)
    return golpe + banda(ruido(d), 150, 2600) * np.exp(-x * 45) * .5 + pest


for f in (puerta_abre, puerta_cierra):
    guardar(c, f.__name__, f())
