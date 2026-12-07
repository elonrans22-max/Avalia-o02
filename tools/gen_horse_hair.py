#!/usr/bin/env python3
"""Gera a textura de pelo curto de cavalo (textures/horse_hair.png),
repetível nas duas direções. Os fios correm na vertical da imagem (o
shader alinha com o sentido do pelo na malha).

Canais: R = tom de cada fio (claro/escuro), G = relevo (altura dos fios e
das mechas), B = número sorteado de cada fio (usado para fios brancos do
rosilho), A = brilho (fios bem deitados refletem mais).
"""
import os
import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(2024)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures", "horse_hair.png")


def blur_wrap(a, rx, ry):
    """Desfoque gaussiano com borda periódica (via FFT)."""
    fy = np.fft.fftfreq(a.shape[0])[:, None]
    fx = np.fft.fftfreq(a.shape[1])[None, :]
    H = np.exp(-2 * (np.pi ** 2) * ((fx * rx) ** 2 + (fy * ry) ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * H))


def norm(a):
    a = a - a.min()
    return a / (a.max() + 1e-9)


# mechas: o pelo se junta em faixas alongadas no sentido dos fios
clumps = norm(blur_wrap(rng.standard_normal((N, N)), 3.0, 18.0))
broad = norm(blur_wrap(rng.standard_normal((N, N)), 22.0, 60.0))

tone = np.full((N, N), 0.5)
height = np.zeros((N, N))
ident = rng.uniform(0, 1, (N, N))
shine = np.zeros((N, N))

count = 16000
for _ in range(count):
    x0 = rng.uniform(0, N)
    y0 = rng.uniform(0, N)
    L = int(rng.uniform(22, 64))
    w = rng.uniform(0.8, 1.9)
    drift = rng.uniform(-2.5, 2.5)
    val = rng.uniform(-1, 1)
    sid = rng.uniform(0, 1)
    t = np.arange(L) / max(L - 1, 1)
    ys = (y0 + np.arange(L)).astype(int) % N
    xc = x0 + drift * t + 0.8 * np.sin(t * np.pi + rng.uniform(0, 6))
    # o fio afina na ponta e fica mais alto no meio
    prof = np.sin(np.pi * np.clip(t * 1.1, 0, 1)) ** 0.6
    for dx in (-1, 0, 1):
        xs = (np.floor(xc).astype(int) + dx) % N
        d = np.abs(xs + 0.5 - (xc % N))
        d = np.minimum(d, N - d)
        cov = np.clip(1.0 - d / (w * 0.5 + 0.5), 0, 1) * prof
        sel = cov > 0.05
        yy, xx, cv = ys[sel], xs[sel], cov[sel]
        h_old = height[yy, xx]
        newer = cv > h_old
        height[yy[newer], xx[newer]] = cv[newer]
        tone[yy[newer], xx[newer]] = 0.5 + 0.5 * val * cv[newer]
        ident[yy[newer], xx[newer]] = sid
        shine[yy[newer], xx[newer]] = cv[newer] * (1.0 - abs(drift) / 3.0)

height = norm(height * 0.7 + clumps * 0.3)
tone = np.clip(tone * 0.6 + clumps * 0.25 + broad * 0.15, 0, 1)
shine = norm(shine * 0.6 + clumps * 0.4)

img = np.stack([tone, height, ident, shine], axis=-1)
img = (np.clip(img, 0, 1) * 255).astype(np.uint8)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
Image.fromarray(img, "RGBA").save(OUT)
print("escrito", OUT)
