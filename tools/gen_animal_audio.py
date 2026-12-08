#!/usr/bin/env python3
"""Sons do gado, dos urubus e das moscas (tudo sintetizado aqui, sem gravações
de fora).

Uso:  python3 tools/gen_animal_audio.py   -> escreve os .wav em audio/

- cow_moo_0..4: mugidos. Fonte glotal (pulsos com harmônicos até ~5 kHz,
  tremor, aspereza de subharmônico no meio) passando por formantes que mudam
  com a boca: começa de boca fechada ("mmm", ressonância nasal grave), abre
  ("ôôô/ááá") e fecha no fim, com a nota subindo um pouco e caindo. Variantes:
  vaca grave, vaca média, vaca chamando (mais longa e aflita), boi rouco e
  bezerro (agudo e curto).
- cow_snort_0..1: bufo pelas narinas.
- grass_tear_0..2: o capim arrancado pela boca (estalos de fibra rompendo).
- vulture_hiss_0..2: urubu chiando (eles não cantam: só chiam e grunhem).
- wing_flap_0..2: uma batida de asa grande (baque grave + farfalhar das penas).
- flies_loop: enxame de moscas zunindo em volta da carniça (laço sem emenda).
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_audio_real import write, biquad, lp, hp, env, place, smooth_noise, loop_xfade  # noqa: E402

SR = 44100


def t_of(n):
    return np.arange(n) / SR


def _formant_stft(x, curves, nasal, frame=2048, hop=512):
    """Filtra x por formantes variáveis: curves(t) -> [(f, banda, ganho)],
    nasal(t) -> 0..1 (boca fechada: só a ressonância grave)."""
    win = np.hanning(frame)
    out = np.zeros(len(x) + frame)
    norm = np.zeros(len(x) + frame)
    freqs = np.fft.rfftfreq(frame, 1.0 / SR)
    for s in range(0, len(x), hop):
        seg = np.zeros(frame)
        m = min(frame, len(x) - s)
        seg[:m] = x[s:s + m]
        tc = (s + frame / 2) / SR
        spec = np.fft.rfft(seg * win)
        envl = np.zeros_like(freqs) + 0.02
        for f, bw, g in curves(tc):
            envl += g * np.exp(-0.5 * ((freqs - f) / bw) ** 2)
        nz = nasal(tc)
        nasal_env = 1.2 * np.exp(-0.5 * ((freqs - 230.0) / 90.0) ** 2) + 0.05 * np.exp(-freqs / 900.0)
        envl = envl * (1.0 - nz) + nasal_env * nz
        y = np.fft.irfft(spec * envl, frame)
        out[s:s + frame] += y * win
        norm[s:s + frame] += win * win
    norm[norm < 1e-6] = 1.0
    return (out / norm)[:len(x)]


def moo(seed, f0=118.0, dur=1.9, rough=0.35, rise=0.12, calf=False, plead=False):
    r = np.random.default_rng(seed)
    n = int(dur * SR)
    t = t_of(n)
    u = t / dur
    # contorno da nota: sobe um pouco no começo, segura, cai no fim
    contour = 1.0 + rise * np.sin(np.pi * np.clip(u * 1.15, 0, 1)) ** 0.8 - 0.18 * np.clip((u - 0.78) / 0.22, 0, 1) ** 1.5
    if plead:
        contour += 0.09 * np.sin(np.pi * np.clip((u - 0.35) / 0.4, 0, 1))
    vib = 1.0 + 0.012 * np.sin(2 * np.pi * 5.3 * t) + 0.02 * (smooth_noise(r, n, SR, 9.0) - 0.5)
    f = f0 * contour * vib
    ph = np.cumsum(f) / SR
    # fonte: harmônicos com queda de -10 dB/oitava e um pouco de pulso
    src = np.zeros(n)
    kmax = int(5200 / f0)
    for k in range(1, kmax + 1):
        a = k ** -1.25
        src += a * np.sin(2 * np.pi * k * ph + r.uniform(0, 6.28))
    # aspereza (voz "rachada"): subharmônico no meio do mugido
    sub = np.sin(np.pi * ph) * rough * np.clip(np.sin(np.pi * u) * 1.3, 0, 1) ** 2
    src *= 1.0 + 0.6 * sub
    breath = hp(r.normal(0, 1, n), 400, SR) * 0.06
    src = src / (np.max(np.abs(src)) + 1e-9) + breath
    # boca: fechada -> abre -> fecha
    mouth = np.clip(np.minimum((u - 0.08) / 0.22, (1.0 - u) / 0.2), 0, 1)
    mouth_s = lambda tc: float(np.interp(tc, t, mouth))
    scale = 1.35 if calf else 1.0

    def curves(tc):
        m = mouth_s(tc)
        return [
            ((300 + 430 * m) * scale, 90 + 60 * m, 1.0),
            ((820 + 380 * m) * scale, 140, 0.55 + 0.2 * m),
            ((2300 + 300 * m) * scale, 260, 0.18 * m + 0.03),
            (3400 * scale, 400, 0.06 * m),
        ]

    y = _formant_stft(src, curves, lambda tc: 1.0 - mouth_s(tc) ** 0.7)
    amp = np.clip(t / 0.12, 0, 1) * np.clip((dur - t) / 0.35, 0, 1) ** 1.2
    amp *= 0.85 + 0.15 * np.sin(np.pi * u)
    y *= amp
    # ar livre: um eco curto de chão/encosta
    out = np.zeros(n + int(0.5 * SR))
    place(out, y, 0.0, SR)
    place(out, lp(y, 2500, SR) * 0.18, 0.09, SR)
    place(out, lp(y, 1500, SR) * 0.08, 0.31, SR)
    return lp(hp(out, 60, SR), 7000, SR)


def snort(seed):
    r = np.random.default_rng(seed)
    dur = 0.55
    n = int(dur * SR)
    t = t_of(n)
    x = r.normal(0, 1, n)
    x = biquad(x, "bp", 700 + 200 * r.uniform(), SR, q=0.9) + 0.4 * biquad(x, "bp", 2200, SR, q=1.2)
    flutter = 1.0 + 0.5 * np.sin(2 * np.pi * 34 * t) * np.exp(-t / 0.12)
    x *= env(t, 0.015, 0.16) * flutter
    return lp(x, 6000, SR)


def grass_tear(seed):
    r = np.random.default_rng(seed)
    dur = 0.32
    n = int(dur * SR)
    out = np.zeros(n)
    k = r.integers(9, 18)
    for i in range(k):
        st = r.uniform(0.0, 0.16) + (i / k) * 0.08
        ln = int(r.uniform(0.002, 0.007) * SR)
        g = r.normal(0, 1, ln) * np.exp(-np.arange(ln) / (ln * 0.3))
        g = biquad(g, "bp", r.uniform(1800, 5500), SR, q=1.5)
        place(out, g * r.uniform(0.4, 1.0), st, SR)
    t = t_of(n)
    # o puxão (grave abafado) e o roçar das folhas
    tug = lp(r.normal(0, 1, n), 350, SR) * env(t, 0.01, 0.06) * 0.8
    rustle = biquad(r.normal(0, 1, n), "bp", 3000, SR, q=0.6) * env(t, 0.02, 0.1) * 0.25
    return out + tug + rustle


def vulture_hiss(seed):
    r = np.random.default_rng(seed)
    dur = r.uniform(0.6, 1.1)
    n = int(dur * SR)
    t = t_of(n)
    x = r.normal(0, 1, n)
    x = biquad(x, "bp", r.uniform(2600, 3600), SR, q=0.8) + 0.5 * biquad(x, "bp", 5200, SR, q=1.0)
    rasp = 0.55 + 0.45 * np.sin(2 * np.pi * r.uniform(38, 55) * t) ** 2
    shape = np.clip(t / 0.05, 0, 1) * np.clip((dur - t) / 0.25, 0, 1)
    x *= rasp * shape
    x = lp(x, 5500, SR, n=2)
    # grunhido grave no começo
    gn = int(0.18 * SR)
    gt = t_of(gn)
    g = np.zeros(gn)
    for k in range(1, 14):
        g += np.sin(2 * np.pi * 72 * k * gt + r.uniform(0, 6)) / k
    g = lp(g * env(gt, 0.01, 0.06), 900, SR) * 0.6
    place(x, g, 0.0, SR)
    return x


def wing_flap(seed):
    r = np.random.default_rng(seed)
    dur = 0.42
    n = int(dur * SR)
    t = t_of(n)
    whoomp = lp(r.normal(0, 1, n), 260, SR, n=2) * env(t, 0.03, 0.08) * 2.2
    feather = biquad(r.normal(0, 1, n), "bp", r.uniform(1500, 2600), SR, q=0.7)
    feather *= env(t, 0.04, 0.12) * (0.7 + 0.3 * np.sin(2 * np.pi * 60 * t))
    # o vento passando pela ponta das penas na volta
    up = biquad(r.normal(0, 1, n), "bp", 900, SR, q=0.8) * env(np.maximum(t - 0.16, 0), 0.05, 0.08) * 0.4
    return whoomp + 0.5 * feather + up


def flies_loop(seed=4711, dur=9.0):
    r = np.random.default_rng(seed)
    n = int(dur * SR)
    t = t_of(n)
    out = np.zeros(n)
    for i in range(14):
        f0 = r.uniform(165, 245)
        drift = 1.0 + 0.08 * (smooth_noise(r, n, SR, r.uniform(0.6, 1.6)) - 0.5) + 0.015 * np.sin(2 * np.pi * r.uniform(4, 9) * t)
        ph = np.cumsum(f0 * drift) / SR
        tone = np.zeros(n)
        for k in range(1, 9):
            tone += np.sin(2 * np.pi * k * ph + r.uniform(0, 6)) / (k ** 0.9)
        # cada mosca chega perto, se afasta e pousa (some) de vez em quando
        near = smooth_noise(r, n, SR, r.uniform(0.3, 0.9))
        land = np.clip((smooth_noise(r, n, SR, 0.2) - 0.25) * 4.0, 0, 1)
        out += tone * (0.15 + near ** 2) * land
    out = biquad(out, "bp", 900, SR, q=0.5) + 0.3 * lp(out, 600, SR)
    return loop_xfade(out, SR, 0.8)


def main():
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
    os.makedirs(out, exist_ok=True)
    moos = [
        dict(seed=11, f0=112.0, dur=2.0, rough=0.35),                 # vaca grave
        dict(seed=12, f0=128.0, dur=1.6, rough=0.25, rise=0.16),      # vaca média
        dict(seed=13, f0=136.0, dur=2.6, rough=0.3, plead=True),      # chamando
        dict(seed=14, f0=92.0, dur=1.8, rough=0.6, rise=0.08),        # boi rouco
        dict(seed=15, f0=225.0, dur=1.1, rough=0.15, rise=0.2, calf=True),  # bezerro
    ]
    for i, kw in enumerate(moos):
        write("cow_moo_%d" % i, moo(**kw), SR, 0.85)
    for i in range(2):
        write("cow_snort_%d" % i, snort(30 + i), SR, 0.6)
    for i in range(3):
        write("grass_tear_%d" % i, grass_tear(40 + i), SR, 0.55)
        write("vulture_hiss_%d" % i, vulture_hiss(50 + i), SR, 0.6)
        write("wing_flap_%d" % i, wing_flap(60 + i), SR, 0.7)
    write("flies_loop", flies_loop(), SR, 0.5)


if __name__ == "__main__":
    main()
