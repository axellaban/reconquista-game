"""Oleaje corto de río, sin costuras: suma de ondas con un espectro de viento (como las que se miden en el agua),
con las crestas afiladas. RG = pendiente · B = altura · A = dónde rompe la cresta.

    python3 herramientas/olas.py assets/texturas/olas.png
"""
import sys
import numpy as np
from PIL import Image

N, LADO = 512, 8.0                       # píxeles y metros que cubre
VIENTO = np.deg2rad(28.0)
azar = np.random.default_rng(1806)

k1 = np.fft.fftfreq(N, d=LADO / N) * 2 * np.pi
kx, ky = np.meshgrid(k1, k1)
k = np.hypot(kx, ky)
k[0, 0] = 1.0
pico = 2 * np.pi / 2.1                   # olas de unos dos metros de cresta a cresta
espectro = np.exp(-1.25 * (pico / k) ** 2) / k ** 4.6
cos = (kx * np.cos(VIENTO) + ky * np.sin(VIENTO)) / k
espectro *= 0.18 + np.clip(cos, 0, 1) ** 3          # casi todas corren con el viento; algunas cruzan
espectro *= np.exp(-(k * 0.030) ** 2)
espectro[0, 0] = 0.0
fase = azar.normal(size=(N, N)) + 1j * azar.normal(size=(N, N))
H = np.sqrt(espectro) * fase
h = np.fft.ifft2(H).real
esc = 1.0 / h.std()
# el agua se junta en la cresta: valles anchos y lomos finos
dx = np.fft.ifft2(1j * kx / k * H).real * esc
dy = np.fft.ifft2(1j * ky / k * H).real * esc
h *= esc
paso = LADO / N
y, x = np.mgrid[0:N, 0:N].astype(float)
CORRE = -0.050
xs, ys = x + dx * CORRE / paso, y + dy * CORRE / paso


def muestra(a, u, v):
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    f, g = u - i, v - j
    q = lambda b, c: a[c % N, b % N]
    return (q(i, j) * (1 - f) + q(i + 1, j) * f) * (1 - g) + (q(i, j + 1) * (1 - f) + q(i + 1, j + 1) * f) * g


h2 = muestra(h, xs, ys)
d = lambda a, e: (np.roll(a, -1, e) - np.roll(a, 1, e)) / (2 * paso)
px, py = d(h2, 1), d(h2, 0)
p = np.percentile(np.abs(np.stack([px, py])), 99.6)
rompe = np.clip((h2 - 1.1) / 1.6, 0, 1)
sal = np.stack([0.5 + 0.5 * np.clip(px / p, -1, 1), 0.5 + 0.5 * np.clip(py / p, -1, 1), np.clip(0.5 + h2 / 6.5, 0, 1), rompe], -1)
Image.fromarray((sal * 255 + 0.5).astype(np.uint8), "RGBA").save(sys.argv[1])
print("olas: pendiente de referencia %.2f, altura %.2f a %.2f" % (p, h2.min(), h2.max()))
