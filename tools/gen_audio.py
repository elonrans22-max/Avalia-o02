#!/usr/bin/env python3
"""Gera todos os sons do jogo de forma procedural (sem samples externos).

Uso:  python3 tools/gen_audio.py  -> escreve arquivos .wav em audio/

Tudo aqui é síntese original: tiros (ruído filtrado), cascos, vento,
uivo de coiote, apito de trem e uma trilha sonora composta para o jogo
(violão em Karplus-Strong + assobio com vibrato + piano de saloon).
"""
import os
import wave
import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
rng = np.random.default_rng(1873)


def write(name, x, sr=SR):
    x = np.asarray(x, dtype=np.float64)
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * 0.92
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(data.tobytes())
    print("escrito", path, f"{len(x)/sr:.2f}s")


def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def lowpass(x, cutoff):
    # filtro de um polo simples
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y


def lowpass_fast(x, cutoff):
    # filtro via FFT (rápido para sinais longos)
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    H = 1 / np.sqrt(1 + (f / cutoff) ** 4)
    return np.fft.irfft(X * H, len(x))


def bandpass_fast(x, lo, hi):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    H = 1 / np.sqrt(1 + (f / hi) ** 4) * (1 - 1 / np.sqrt(1 + (f / lo) ** 4))
    return np.fft.irfft(X * H, len(x))


def reverb(x, decay=0.5, length=1.2):
    n = int(length * SR)
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / (decay * SR))
    ir = lowpass_fast(ir, 3500)
    ir[0] = 6.0
    y = np.convolve(x, ir)[: len(x) + n]
    return y


def env_exp(t, k):
    return np.exp(-t * k)


# ---------------------------------------------------------------- efeitos
def gunshot(heavy=False):
    dur = 2.2 if heavy else 1.6
    t = t_axis(dur)
    n = rng.standard_normal(len(t))
    crack = n * env_exp(t, 60 if not heavy else 45)
    body = lowpass_fast(n, 900 if heavy else 1300) * env_exp(t, 14 if heavy else 18)
    thump = np.sin(2 * np.pi * (70 if heavy else 95) * t * (1 - t * 0.6)) * env_exp(t, 22)
    x = crack * 0.9 + body * 1.4 + thump * 1.2
    # eco no cânion
    for d, g in ((0.23, 0.25), (0.47, 0.14), (0.81, 0.08)):
        k = int(d * SR)
        x[k:] += lowpass_fast(x[: len(x) - k], 1400) * g
    return reverb(x, 0.35, 0.9)[: int(dur * SR)]


def ricochet():
    t = t_axis(0.7)
    f = 2600 * np.exp(-t * 2.4) + 600
    ph = np.cumsum(2 * np.pi * f / SR)
    x = np.sin(ph) * env_exp(t, 4) * (1 + 0.3 * np.sin(2 * np.pi * 30 * t))
    x += rng.standard_normal(len(t)) * env_exp(t, 60) * 0.6
    return x


def click(freq=3200, dur=0.06, k=120):
    t = t_axis(dur)
    return (np.sin(2 * np.pi * freq * t) + rng.standard_normal(len(t)) * 0.7) * env_exp(t, k)


def lever():
    a = click(2400, 0.08, 90)
    gap = np.zeros(int(0.09 * SR))
    b = click(1700, 0.1, 70)
    return np.concatenate([a, gap, b])


def reload_snd():
    parts = []
    for i in range(3):
        parts.append(click(2800 + i * 300, 0.05, 140))
        parts.append(np.zeros(int(0.06 * SR)))
    return np.concatenate(parts)


def hoof():
    t = t_axis(0.18)
    thud = np.sin(2 * np.pi * 120 * t * (1 - t)) * env_exp(t, 35)
    grit = lowpass_fast(rng.standard_normal(len(t)), 2500) * env_exp(t, 50)
    return thud + grit * 0.6


def footstep():
    t = t_axis(0.16)
    grit = bandpass_fast(rng.standard_normal(len(t)), 400, 3500) * env_exp(t, 30)
    return grit


def wind_loop(dur=12.0):
    t = t_axis(dur)
    n = rng.standard_normal(len(t))
    base = lowpass_fast(n, 500)
    gust = 0.6 + 0.4 * np.sin(2 * np.pi * t / dur * 3) * np.sin(2 * np.pi * t / dur * 2 + 1)
    whistle = bandpass_fast(n, 700, 900) * (0.3 + 0.3 * np.sin(2 * np.pi * t / dur * 2))
    x = base * gust + whistle * 0.5
    # faz loop perfeito (crossfade)
    fade = int(1.0 * SR)
    head = x[:fade].copy()
    x = x[fade:]
    w = np.linspace(0, 1, fade)
    x[-fade:] = x[-fade:] * (1 - w) + head * w
    return x


def crickets_loop(dur=8.0):
    t = t_axis(dur)
    x = np.zeros(len(t))
    for c in range(5):
        f = 4200 + c * 330
        rate = 14 + c * 3
        gate = (np.sin(2 * np.pi * rate * t + c) > 0.6).astype(float)
        chirp_env = (np.sin(2 * np.pi * (0.35 + c * 0.07) * t + c * 2) > -0.1).astype(float)
        x += np.sin(2 * np.pi * f * t) * gate * chirp_env * (0.4 + 0.15 * c)
    x = lowpass_fast(x, 6000)
    x += lowpass_fast(rng.standard_normal(len(t)), 300) * 0.15
    return x


def coyote_howl():
    t = t_axis(2.6)
    f = 520 + 380 * np.sin(np.pi * np.clip(t / 2.2, 0, 1)) ** 0.7 - 120 * t
    f += 12 * np.sin(2 * np.pi * 6 * t)
    ph = np.cumsum(2 * np.pi * f / SR)
    x = np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.12 * np.sin(3 * ph)
    e = np.clip(t / 0.25, 0, 1) * np.clip((2.6 - t) / 0.6, 0, 1)
    x = x * e
    return reverb(x, 0.8, 1.8)


def horse_neigh():
    t = t_axis(1.4)
    f = 380 + 300 * np.exp(-t * 2) + 60 * np.sin(2 * np.pi * 9 * t) * np.clip(t * 2, 0, 1)
    ph = np.cumsum(2 * np.pi * f / SR)
    x = np.sign(np.sin(ph)) * 0.3 + np.sin(ph) + 0.5 * np.sin(2 * ph)
    x = bandpass_fast(x, 300, 2800)
    x *= np.clip(t / 0.05, 0, 1) * np.clip((1.4 - t) / 0.5, 0, 1)
    x += lowpass_fast(rng.standard_normal(len(t)), 1800) * env_exp(t, 3) * 0.3
    return x


def whistle_call():
    t = t_axis(1.0)
    f = np.where(t < 0.35, 1400 + t * 1800, np.where(t < 0.5, 1700, 1500 + (t - 0.5) * 900))
    ph = np.cumsum(2 * np.pi * f / SR)
    e = np.clip(np.sin(np.pi * t / 1.0) * 2, 0, 1) * (1 - ((t > 0.36) & (t < 0.48)) * 0.85)
    x = np.sin(ph) * e + rng.standard_normal(len(t)) * 0.05 * e
    return x


def bell():
    t = t_axis(2.5)
    x = np.zeros(len(t))
    for r, a, k in ((1.0, 1.0, 1.4), (2.76, 0.5, 2.5), (5.4, 0.25, 4), (8.93, 0.12, 6)):
        x += a * np.sin(2 * np.pi * 620 * r * t) * env_exp(t, k)
    return x


def cash():
    t = t_axis(0.9)
    x = np.sin(2 * np.pi * 2100 * t) * env_exp(t, 6) + 0.5 * np.sin(2 * np.pi * 3150 * t) * env_exp(t, 8)
    return np.concatenate([click(1500, 0.05, 90), x])


def hurt():
    t = t_axis(0.35)
    f = 210 - 80 * t
    ph = np.cumsum(2 * np.pi * f / SR)
    x = np.sin(ph) + 0.4 * np.sin(2 * ph) + 0.2 * np.sign(np.sin(3 * ph))
    x = bandpass_fast(x, 150, 1800) * np.clip(t / 0.03, 0, 1) * env_exp(t, 7)
    return x


def train_whistle():
    t = t_axis(2.8)
    x = np.zeros(len(t))
    for f in (392, 466, 587):
        x += np.sin(2 * np.pi * f * t + 0.3 * np.sin(2 * np.pi * 5 * t))
    x += bandpass_fast(rng.standard_normal(len(t)), 500, 1500) * 0.6
    e = np.clip(t / 0.15, 0, 1) * np.clip((2.8 - t) / 0.4, 0, 1)
    return reverb(x * e, 0.9, 2.0)


def train_chug(dur=4.0):
    t = t_axis(dur)
    x = np.zeros(len(t))
    n = rng.standard_normal(len(t))
    puff_rate = 4.0
    ph = (t * puff_rate) % 1.0
    x += lowpass_fast(n, 900) * np.exp(-ph * 9)
    x += np.sin(2 * np.pi * 55 * t) * 0.2
    clack = np.zeros(len(t))
    for s in np.arange(0, dur, 0.5):
        k = int(s * SR)
        c = click(900, 0.05, 80)
        clack[k: k + len(c)] += c[: len(clack) - k] * 0.4
    return x + clack


def fire_loop(dur=6.0):
    t = t_axis(dur)
    x = lowpass_fast(rng.standard_normal(len(t)), 800) * 0.5
    pops = np.zeros(len(t))
    for _ in range(int(dur * 9)):
        k = rng.integers(0, len(t) - 800)
        c = click(rng.uniform(800, 2500), 0.03, 200)
        pops[k: k + len(c)] += c * rng.uniform(0.2, 0.8)
    return x + pops


def scream():
    t = t_axis(0.9)
    f = 700 + 250 * np.sin(np.pi * t / 0.9) + 25 * np.sin(2 * np.pi * 7 * t)
    ph = np.cumsum(2 * np.pi * f / SR)
    x = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph)
    x = bandpass_fast(x, 400, 3500) * np.clip(t / 0.05, 0, 1) * np.clip((0.9 - t) / 0.3, 0, 1)
    return x


def punch():
    t = t_axis(0.25)
    return np.sin(2 * np.pi * 90 * t) * env_exp(t, 25) + lowpass_fast(rng.standard_normal(len(t)), 1500) * env_exp(t, 40)


# ---------------------------------------------------------------- armas (detalhe)
def biquad_bp(x, f, q):
    """Passa-banda ressonante (f e q podem variar por amostra)."""
    n = len(x)
    f = np.broadcast_to(np.asarray(f, dtype=np.float64), (n,))
    w = 2 * np.pi * f / SR
    alpha = np.sin(w) / (2 * q)
    a0 = 1 + alpha
    b0 = alpha / a0
    a1 = -2 * np.cos(w) / a0
    a2 = (1 - alpha) / a0
    y = np.zeros(n)
    x1 = x2 = y1 = y2 = 0.0
    for i in range(n):
        yi = b0[i] * (x[i] - x2) - a1[i] * y1 - a2[i] * y2
        x2 = x1
        x1 = x[i]
        y2 = y1
        y1 = yi
        y[i] = yi
    return y


def place_at(track, sig, t):
    k = int(t * SR)
    if k >= len(track):
        return
    n = min(len(sig), len(track) - k)
    track[k:k + n] += sig[:n]


def metal_click(freq, dur=0.04, k=180, ring=0.4):
    t = t_axis(dur)
    x = rng.standard_normal(len(t)) * env_exp(t, k * 1.5)
    for r, a in ((1.0, 1.0), (1.47, 0.6), (2.31, 0.35)):
        x += ring * a * np.sin(2 * np.pi * freq * r * t) * env_exp(t, k)
    return x


def hammer_cock():
    """Cão do revólver: estalos do entalhe de segurança e do disparo."""
    x = np.zeros(int(0.32 * SR))
    place_at(x, metal_click(1900, 0.05, 160) * 0.5, 0.0)
    place_at(x, lowpass_fast(rng.standard_normal(int(0.09 * SR)), 1800) * 0.08, 0.02)
    place_at(x, metal_click(2600, 0.05, 170) * 0.8, 0.09)
    place_at(x, metal_click(3300, 0.06, 150) * 1.0, 0.17)
    return x


def gate_click():
    return np.concatenate([metal_click(2200, 0.05, 200) * 0.7, np.zeros(int(0.05 * SR))])


def lever_action():
    """Alavanca: abre (ferrolho desliza), estalo, fecha, trava."""
    x = np.zeros(int(0.5 * SR))
    slide = bandpass_fast(rng.standard_normal(int(0.1 * SR)), 900, 5000)
    slide *= np.sin(np.pi * np.linspace(0, 1, len(slide))) * 0.25
    place_at(x, metal_click(1700, 0.05, 120), 0.0)
    place_at(x, slide, 0.03)
    place_at(x, metal_click(2300, 0.06, 110) * 1.1, 0.13)
    place_at(x, slide[::-1] * 0.9, 0.2)
    place_at(x, metal_click(1500, 0.07, 90) * 1.3, 0.3)
    place_at(x, metal_click(3100, 0.04, 200) * 0.6, 0.33)
    return x


def casing_tink():
    """Estojo de latão quicando no chão."""
    x = np.zeros(int(0.7 * SR))
    for t0, g in ((0.0, 1.0), (0.13, 0.5), (0.22, 0.28), (0.28, 0.15)):
        t = t_axis(0.25)
        s = np.zeros(len(t))
        for f, a in ((4150, 1.0), (6720, 0.6), (9050, 0.35), (2600, 0.3)):
            s += a * np.sin(2 * np.pi * f * (1 + rng.uniform(-0.01, 0.01)) * t) * env_exp(t, 28 + f / 400)
        s += rng.standard_normal(len(t)) * env_exp(t, 400) * 0.5
        place_at(x, s * g, t0)
    return x


def bullet_whiz():
    """Bala passando perto: estalo supersônico e o assobio do ar."""
    x = np.zeros(int(0.35 * SR))
    n = int(0.0008 * SR) + 2
    place_at(x, np.linspace(1, -1, n) * 1.4, 0.0)
    t = t_axis(0.3)
    tail = biquad_bp(rng.standard_normal(len(t)), 3200 * np.exp(-t * 3) + 900, 3.0)
    place_at(x, tail * env_exp(t, 14) * 0.8, 0.002)
    return x


# ---------------------------------------------------------------- vento e poeira
def wind_gust():
    t = t_axis(3.5)
    n = rng.standard_normal(len(t))
    env = np.sin(np.pi * t / 3.5) ** 2
    rush = lowpass_fast(n, 700) * env
    whistle = biquad_bp(n * 0.3, 650 + 350 * np.sin(np.pi * t / 3.5), 9.0) * env ** 2
    return rush + whistle * 1.5


def wind_howl_loop(dur=10.0):
    t = t_axis(dur)
    n = rng.standard_normal(len(t))
    a = bandpass_fast(n, 520, 640) * (0.6 + 0.4 * np.sin(2 * np.pi * t * 2 / dur))
    b = bandpass_fast(n, 820, 980) * (0.5 + 0.5 * np.sin(2 * np.pi * t * 3 / dur + 1))
    c = lowpass_fast(n, 300) * 0.8
    return a * 1.6 + b + c


def dust_loop(dur=6.0):
    """Areia batendo e o redemoinho girando."""
    t = t_axis(dur)
    n = rng.standard_normal(len(t))
    hiss = bandpass_fast(n, 2500, 9000) * (0.6 + 0.4 * np.sin(2 * np.pi * t * 18 / dur))
    swirl = lowpass_fast(n, 400) * (0.7 + 0.3 * np.sin(2 * np.pi * t * 12 / dur))
    grains = np.zeros(len(t))
    for _ in range(int(dur * 60)):
        k = rng.integers(0, len(t) - 200)
        grains[k:k + 60] += rng.standard_normal(60) * np.exp(-np.arange(60) / 8) * rng.uniform(0.1, 0.5)
    return hiss + swirl * 0.8 + bandpass_fast(grains, 3000, 10000)


def windmill_loop(dur=6.0):
    """Catavento: rangido do eixo, batida da haste da bomba e o ar nas pás."""
    t = t_axis(dur)
    x = lowpass_fast(rng.standard_normal(len(t)), 500) * 0.25 * (0.8 + 0.2 * np.sin(2 * np.pi * t * 6 / dur))
    for k in range(3):
        t0 = k * dur / 3
        tt = t_axis(0.7)
        f = 420 + 160 * np.sin(np.pi * tt / 0.7) + 30 * np.sin(2 * np.pi * 9 * tt)
        stick = np.sign(np.sin(np.cumsum(2 * np.pi * f / SR))) * (0.5 + 0.5 * (rng.random(len(tt)) > 0.3))
        creak = bandpass_fast(stick, 300, 2500) * np.sin(np.pi * tt / 0.7) ** 2
        place_at(x, creak * 0.5, t0 + 0.3)
        place_at(x, metal_click(700, 0.12, 40, 1.0) * 0.6, t0 + 1.4)
    return x


# ---------------------------------------------------------------- trem e estação
def bronze_strike(f0, dur=2.5):
    t = t_axis(dur)
    x = np.zeros(len(t))
    for r, a, k in ((0.5, 0.5, 0.8), (1.0, 1.0, 1.2), (1.19, 0.6, 1.6), (1.56, 0.4, 2.2), (2.0, 0.35, 2.8), (2.74, 0.2, 4.0)):
        x += a * np.sin(2 * np.pi * f0 * r * t) * env_exp(t, k)
    x += rng.standard_normal(len(t)) * env_exp(t, 300) * 0.5
    return x


def train_bell():
    return bronze_strike(430, 1.6)


def station_bell():
    """Sineta da plataforma sendo tocada rápido pelo agente."""
    x = np.zeros(int(3.0 * SR))
    for i in range(10):
        place_at(x, bronze_strike(910 + rng.uniform(-8, 8), 0.9) * rng.uniform(0.7, 1.0), i * 0.22)
    return x


def steam_hiss():
    t = t_axis(3.0)
    n = rng.standard_normal(len(t))
    e = np.clip(t / 0.05, 0, 1) * np.exp(-t * 1.1)
    return (bandpass_fast(n, 1500, 9000) * 1.2 + lowpass_fast(n, 600) * 0.4) * e


def brake_squeal():
    t = t_axis(3.2)
    f = 2900 + 120 * np.sin(2 * np.pi * 6 * t) + 300 * t
    sq = np.sin(np.cumsum(2 * np.pi * f / SR)) + 0.4 * np.sin(np.cumsum(2 * np.pi * f * 1.5 / SR))
    e = np.clip(t / 0.3, 0, 1) * np.clip((3.2 - t) / 0.8, 0, 1) * (0.6 + 0.4 * np.sin(2 * np.pi * 1.3 * t))
    grind = bandpass_fast(rng.standard_normal(len(t)), 400, 2500) * 0.4
    return sq * e * 0.6 + grind * e


def train_idle_loop(dur=4.0):
    """Locomotiva parada: bomba de ar (tum-chiado) e o vapor respirando."""
    t = t_axis(dur)
    n = rng.standard_normal(len(t))
    x = lowpass_fast(n, 250) * 0.3 + np.sin(2 * np.pi * 48 * t) * 0.08
    for k in range(4):
        t0 = k * dur / 4
        tt = t_axis(0.5)
        thump = np.sin(2 * np.pi * 70 * tt) * env_exp(tt, 18)
        hiss = bandpass_fast(rng.standard_normal(len(tt)), 2000, 7000) * np.sin(np.pi * tt / 0.5) * 0.35
        place_at(x, thump, t0)
        place_at(x, hiss, t0 + 0.12)
    return x


# ---------------------------------------------------------------- vozes (murmúrio)
VOWELS = [(730, 1090, 2440), (530, 1840, 2480), (300, 2200, 2950), (570, 840, 2410), (330, 900, 2300), (650, 1500, 2500)]


def babble(female=False, dur=2.2, shout=False, seed=0):
    """Fala sem palavras (o texto aparece em legenda): sílabas com vogais por
    formantes, consoantes de ruído, entonação que cai no fim da frase."""
    r = np.random.default_rng(seed)
    n = int(dur * SR)
    t = np.arange(n) / SR
    f0b = (205 if female else 112) * (1.25 if shout else 1.0)
    # sílabas
    seg = []
    pos = 0.05
    while pos < dur - 0.15:
        L = r.uniform(0.11, 0.2)
        seg.append((pos, L, r.integers(0, len(VOWELS)), r.random()))
        pos += L + (r.uniform(0.05, 0.12) if r.random() < 0.25 else 0.0)
    f1 = np.full(n, 500.0)
    f2 = np.full(n, 1500.0)
    f3 = np.full(n, 2500.0)
    amp = np.zeros(n)
    cons = np.zeros(n)
    pitch = np.full(n, f0b)
    for (p0, L, v, acc) in seg:
        a = int(p0 * SR)
        b = min(int((p0 + L) * SR), n)
        fv = VOWELS[v]
        sc = 1.17 if female else 1.0
        f1[a:b] = fv[0] * sc
        f2[a:b] = fv[1] * sc
        f3[a:b] = fv[2] * sc
        k = np.arange(b - a) / max(1, b - a)
        amp[a:b] = np.clip(k / 0.25, 0, 1) * np.clip((1 - k) / 0.3, 0, 1)
        cl = int(0.035 * SR)
        if r.random() < 0.7 and a + cl < n:
            cons[a:a + cl] = (0.5 if r.random() < 0.5 else 0.25)
        pitch[a:b] = f0b * (1.0 + 0.12 * acc - 0.18 * (p0 / dur)) * (1 + 0.03 * np.sin(2 * np.pi * 3 * k))
    # suaviza as transições
    for arr in (f1, f2, f3, pitch, amp):
        arr[:] = np.convolve(arr, np.ones(220) / 220, mode="same")
    ph = np.cumsum(2 * np.pi * pitch * (1 + r.normal(0, 0.004, n)) / SR)
    src = (2 * ((ph / (2 * np.pi)) % 1.0) - 1)
    src = lowpass_fast(src, 3000 if shout else 2200)
    v = biquad_bp(src, f1, 6.0) + 0.7 * biquad_bp(src, f2, 8.0) + 0.35 * biquad_bp(src, f3, 10.0)
    v *= amp
    noise = bandpass_fast(r.standard_normal(n), 2500, 7500) * np.convolve(cons, np.ones(60) / 60, mode="same")
    x = v + noise * 0.25
    return reverb(x, 0.12, 0.3)[:n]


# ---------------------------------------------------------------- música
def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def karplus(freq, dur, bright=0.5, decay=0.996):
    n = int(dur * SR)
    period = max(2, int(SR / freq))
    buf = rng.uniform(-1, 1, period)
    buf = lowpass(buf, 1500 + bright * 4000)
    out = np.zeros(n)
    idx = 0
    for i in range(n):
        v = buf[idx]
        nxt = buf[(idx + 1) % period]
        buf[idx] = decay * 0.5 * (v + nxt)
        out[i] = v
        idx = (idx + 1) % period
    return out


def whistle_note(freq, dur, vib=5.5):
    t = t_axis(dur)
    vibr = np.clip(t / 0.25, 0, 1) * 0.012 * np.sin(2 * np.pi * vib * t)
    ph = np.cumsum(2 * np.pi * freq * (1 + vibr) / SR)
    x = np.sin(ph) + 0.08 * np.sin(2 * ph)
    breath = bandpass_fast(rng.standard_normal(len(t)), freq * 0.8, freq * 1.3) * 0.05
    e = np.clip(t / 0.06, 0, 1) * np.clip((dur - t) / 0.12, 0, 1)
    return (x + breath) * e


def piano_note(freq, dur):
    t = t_axis(dur)
    x = np.zeros(len(t))
    for h, a in ((1, 1.0), (2, 0.45), (3, 0.25), (4, 0.12), (5, 0.06)):
        for det in (-0.0035, 0.0035):  # desafinado tipo "honky-tonk"
            x += a * np.sin(2 * np.pi * freq * h * (1 + det) * t) * env_exp(t, 2.2 + h * 0.9)
    x *= np.clip(t / 0.004, 0, 1)
    return x * 0.5


def place(track, sig, start):
    k = int(start * SR)
    end = min(len(track), k + len(sig))
    track[k:end] += sig[: end - k]


def theme():
    """Tema principal original em Lá menor, 'lento e empoeirado'."""
    bpm = 84
    beat = 60 / bpm
    bars = 16
    total = bars * 4 * beat
    track = np.zeros(int((total + 3) * SR))
    # progressão: Am | Am | G | G | F | F | E | E | Am | C | G | E | F | G | E | Am
    chords = [
        [57, 64, 69, 72], [57, 64, 69, 72], [55, 62, 67, 71], [55, 62, 67, 71],
        [53, 60, 65, 69], [53, 60, 65, 69], [52, 59, 64, 68], [52, 59, 64, 68],
        [57, 64, 69, 72], [48, 55, 64, 67], [55, 62, 67, 71], [52, 59, 64, 68],
        [53, 60, 65, 69], [55, 62, 67, 71], [52, 59, 64, 68], [57, 64, 69, 72],
    ]
    # dedilhado em 8 colcheias por compasso
    pattern = [0, 2, 1, 3, 2, 1, 3, 2]
    for b, ch in enumerate(chords):
        for i, p in enumerate(pattern):
            st = (b * 4 + i * 0.5) * beat
            note = ch[p] if i else ch[0] - 12
            sig = karplus(midi(note), beat * 2.5, bright=0.35 if i else 0.2, decay=0.995)
            place(track, sig * (0.55 if i else 0.8), st)
    # melodia do assobio (composição original) — (nota MIDI, início em tempos, duração em tempos)
    melody = [
        (76, 4, 2.5), (74, 6.5, 0.5), (72, 7, 1), (76, 8, 3), (79, 11, 1),
        (77, 16, 2), (76, 18, 1), (74, 19, 1), (72, 20, 4),
        (71, 24, 1.5), (72, 25.5, 0.5), (74, 26, 2), (68, 28, 4),
        (69, 32, 3), (72, 35, 1), (76, 36, 2), (79, 38, 2),
        (81, 40, 4), (79, 44, 1.5), (77, 45.5, 0.5), (76, 46, 2),
        (77, 48, 2), (79, 50, 2), (76, 52, 1.5), (74, 53.5, 0.5), (71, 54, 2),
        (69, 56, 6),
    ]
    for n, st, d in melody:
        place(track, whistle_note(midi(n), d * beat) * 0.5, st * beat)
    # baixo/percussão suave (bumbo abafado tipo cavalgada)
    for b in range(bars * 4):
        t = t_axis(0.3)
        kick = np.sin(2 * np.pi * 60 * t) * env_exp(t, 18)
        place(track, kick * (0.35 if b % 2 == 0 else 0.2), b * beat)
        place(track, kick * 0.15, (b + 0.75) * beat)
    track = reverb(track, 0.6, 1.8)[: int(total * SR)]
    return track


def saloon_piano():
    """Ragtime original curto para o saloon."""
    bpm = 120
    beat = 60 / bpm
    total = 16 * 4 * beat
    track = np.zeros(int((total + 2) * SR))
    prog = [(48, [64, 67, 72]), (48, [64, 67, 72]), (53, [65, 69, 72]), (53, [65, 69, 72]),
            (55, [62, 65, 71]), (55, [62, 67, 71]), (48, [64, 67, 72]), (43, [62, 67, 71])] * 2
    for b, (bass, ch) in enumerate(prog):
        for q in range(4):
            st = (b * 4 + q) * beat
            if q % 2 == 0:
                place(track, piano_note(midi(bass - (0 if q == 0 else 7)), beat * 0.9), st)
            else:
                for n in ch:
                    place(track, piano_note(midi(n - 12), beat * 0.5) * 0.5, st)
    mel = [72, 74, 76, 79, 76, 74, 72, 69, 71, 72, 74, 77, 76, 74, 72, 71,
           72, 76, 79, 81, 79, 77, 76, 74, 72, 74, 71, 67, 72, 0, 72, 0]
    for i, n in enumerate(mel * 2):
        if n:
            sync = 0.25 if i % 4 == 1 else 0.0
            place(track, piano_note(midi(n), beat * 0.7) * 0.7, (i * 2 + sync) * beat)
    return reverb(track, 0.3, 0.6)[: int(total * SR)]


def duel_theme():
    """Tensão do duelo: notas longas e um sino distante."""
    dur = 12.0
    t = t_axis(dur)
    x = np.zeros(len(t))
    for f, a in ((110, 0.5), (164.8, 0.3), (220 * 1.06, 0.15)):
        x += a * np.sin(2 * np.pi * f * t + 0.2 * np.sin(2 * np.pi * 0.3 * t))
    x *= 0.5 + 0.5 * np.sin(2 * np.pi * t / dur)
    for st in (0, 3, 6, 9):
        place(x, karplus(midi(45), 3.0, 0.2, 0.997) * 1.2, st)
        place(x, karplus(midi(52), 2.0, 0.3, 0.996) * 0.6, st + 1.5)
    return reverb(x, 0.9, 2.0)[: len(t)]


# ---------------------------------------------------------------- carroça
def wagon_loop(dur=4.0):
    """Carroça andando: rodas com aro de ferro no chão de terra, cascalho,
    rangido da madeira do leito, solavancos e o tilintar das correntes."""
    t = t_axis(dur)
    n = rng.standard_normal(len(t))
    # rolar: ronco grave com batidas das juntas do aro (rodas giram ~1 volta/s)
    roll = lowpass_fast(n, 180) * (0.75 + 0.25 * np.sin(2 * np.pi * t * 4 / dur))
    x = roll * 0.9
    grit = bandpass_fast(rng.standard_normal(len(t)), 1500, 6000) * 0.08
    x += grit * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * t * 2 / dur)))
    # pedrinhas esmagadas pelo aro
    for _ in range(int(dur * 14)):
        k = rng.uniform(0, dur - 0.05)
        place_at(x, bandpass_fast(rng.standard_normal(400), 1200, 5000) * np.exp(-np.arange(400) / 60) * rng.uniform(0.1, 0.35), k)
    # solavancos: baque surdo da madeira
    for k in range(5):
        tt = t_axis(0.3)
        thud = np.sin(2 * np.pi * (70 + 20 * rng.random()) * tt) * env_exp(tt, 18) + lowpass_fast(rng.standard_normal(len(tt)), 400) * env_exp(tt, 25) * 0.6
        place_at(x, thud * rng.uniform(0.4, 0.8), k * dur / 5 + rng.uniform(0, 0.4))
    # rangidos da madeira (atrito "stick-slip")
    for k in range(3):
        d = rng.uniform(0.35, 0.6)
        tt = t_axis(d)
        f = rng.uniform(180, 320) + 60 * np.sin(np.pi * tt / d) + 15 * np.sin(2 * np.pi * 13 * tt)
        stick = np.sign(np.sin(np.cumsum(2 * np.pi * f / SR))) * (0.5 + 0.5 * (rng.random(len(tt)) > 0.4))
        place_at(x, bandpass_fast(stick, 250, 2200) * np.sin(np.pi * tt / d) ** 2 * 0.22, k * dur / 3 + rng.uniform(0.2, 0.9))
    # correntes e argolas do arreio
    for _ in range(int(dur * 5)):
        place_at(x, metal_click(rng.uniform(1800, 3200), 0.08, 90, 0.6) * rng.uniform(0.05, 0.14), rng.uniform(0, dur - 0.1))
    return x


# ---------------------------------------------------------------- cidade viva
# (cada som tem sua própria semente: gerar só estes não muda os anteriores)
def church_bell():
    """Sino grande de bronze: parciais inarmônicos (hum, prima, terça menor,
    quinta, nominal...) com batimento lento e uma cauda longa."""
    r = np.random.default_rng(501)
    dur = 7.0
    t = t_axis(dur)
    f0 = 196.0
    x = np.zeros(len(t))
    for ratio, a, k in ((0.5, 0.55, 0.35), (1.0, 0.8, 0.55), (1.183, 0.6, 0.8), (1.506, 0.35, 1.1),
                        (2.0, 0.7, 1.0), (2.51, 0.3, 1.6), (2.66, 0.25, 1.9), (3.01, 0.2, 2.4), (4.07, 0.12, 3.5)):
        beat = 1 + 0.25 * np.sin(2 * np.pi * r.uniform(0.6, 1.6) * t + r.uniform(0, 6))
        x += a * np.sin(2 * np.pi * f0 * ratio * t + r.uniform(0, 6)) * env_exp(t, k) * beat
    # batida do badalo
    x += bandpass_fast(r.standard_normal(len(t)), 600, 5000) * env_exp(t, 160) * 0.8
    return reverb(x, 1.2, 2.5)[: len(t)]


def _creak(r, dur, f_lo, f_hi, rough=0.35):
    tt = t_axis(dur)
    f = r.uniform(f_lo, f_hi) + (f_hi - f_lo) * 0.4 * np.sin(np.pi * tt / dur) + 12 * np.sin(2 * np.pi * 9 * tt)
    stick = np.sign(np.sin(np.cumsum(2 * np.pi * f / SR))) * (0.5 + 0.5 * (r.random(len(tt)) > rough))
    return bandpass_fast(stick, 200, 2600) * np.sin(np.pi * tt / dur) ** 1.5


def door_open():
    """Trinco que solta e a dobradiça rangendo."""
    r = np.random.default_rng(511)
    x = np.zeros(int(1.3 * SR))
    place_at(x, metal_click(1500, 0.05, 160, 0.4) * 0.7, 0.0)
    place_at(x, metal_click(900, 0.06, 120, 0.3) * 0.5, 0.06)
    place_at(x, _creak(r, 0.85, 260, 520) * 0.6, 0.15)
    return reverb(x, 0.15, 0.4)[: len(x)]


def door_close():
    """Folha de madeira batendo no batente e o trinco entrando."""
    r = np.random.default_rng(512)
    x = np.zeros(int(0.9 * SR))
    tt = t_axis(0.5)
    thud = np.sin(2 * np.pi * 85 * tt) * env_exp(tt, 14) + lowpass_fast(r.standard_normal(len(tt)), 700) * env_exp(tt, 30) * 0.8
    place_at(x, _creak(r, 0.25, 300, 420) * 0.25, 0.0)
    place_at(x, thud, 0.2)
    place_at(x, metal_click(1300, 0.05, 140, 0.5) * 0.5, 0.23)
    return reverb(x, 0.2, 0.5)[: len(x)]


def door_swing():
    """Portas vaivém do saloon: bate-volta das folhas e um rangido curto."""
    r = np.random.default_rng(513)
    x = np.zeros(int(1.4 * SR))
    for i, (t0, a) in enumerate(((0.0, 0.8), (0.35, 0.45), (0.62, 0.25), (0.82, 0.12))):
        tt = t_axis(0.2)
        flap = lowpass_fast(r.standard_normal(len(tt)), 1200) * env_exp(tt, 40) + np.sin(2 * np.pi * (140 + 20 * i) * tt) * env_exp(tt, 30) * 0.6
        place_at(x, flap * a, t0)
    place_at(x, _creak(r, 0.4, 420, 700) * 0.3, 0.05)
    return x


def door_locked():
    """Maçaneta sacudida numa porta trancada."""
    r = np.random.default_rng(514)
    x = np.zeros(int(0.7 * SR))
    for i in range(4):
        place_at(x, metal_click(r.uniform(700, 1100), 0.06, 110, 0.5) * r.uniform(0.5, 0.9), i * 0.13 + r.uniform(0, 0.02))
        tt = t_axis(0.1)
        place_at(x, lowpass_fast(r.standard_normal(len(tt)), 500) * env_exp(tt, 50) * 0.5, i * 0.13 + 0.01)
    return x


def laugh(female=False, seed=0):
    """Risada: "ha-ha-ha" com ataques aspirados, altura que sobe e desce."""
    r = np.random.default_rng(seed)
    n_s = r.integers(4, 7)
    dur = 0.25 + n_s * 0.2 + 0.4
    n = int(dur * SR)
    t = np.arange(n) / SR
    f0b = (240 if female else 125) * r.uniform(0.95, 1.08)
    amp = np.zeros(n)
    asp = np.zeros(n)
    pitch = np.full(n, f0b)
    pos = 0.05
    for i in range(n_s):
        L = r.uniform(0.11, 0.16)
        a = int(pos * SR)
        b = min(n, int((pos + L) * SR))
        k = np.arange(b - a) / max(1, b - a)
        amp[a:b] = np.clip(k / 0.15, 0, 1) * np.clip((1 - k) / 0.5, 0, 1) * (1.0 - 0.1 * i)
        ha = min(n, a + int(0.04 * SR))
        asp[a:ha] = 1.0
        pitch[a:b] = f0b * (1.35 - 0.06 * i) * (1 - 0.15 * k)
        pos += L + r.uniform(0.05, 0.09)
    for arr in (amp, pitch, asp):
        arr[:] = np.convolve(arr, np.ones(120) / 120, mode="same")
    ph = np.cumsum(2 * np.pi * pitch * (1 + r.normal(0, 0.01, n)) / SR)
    src = lowpass_fast(2 * ((ph / (2 * np.pi)) % 1.0) - 1, 2500)
    sc = 1.17 if female else 1.0
    v = biquad_bp(src, np.full(n, 760.0 * sc), 5.0) + 0.6 * biquad_bp(src, np.full(n, 1250.0 * sc), 7.0) + 0.3 * biquad_bp(src, np.full(n, 2600.0 * sc), 9.0)
    breath = bandpass_fast(r.standard_normal(n), 600, 4000)
    x = v * amp + breath * (asp * 0.6 + amp * 0.08)
    return reverb(x, 0.1, 0.3)[:n]


def glass_clink():
    r = np.random.default_rng(520)
    t = t_axis(0.8)
    x = np.zeros(len(t))
    for f, a in ((2650, 1.0), (4210, 0.5), (6100, 0.3), (3330, 0.35)):
        x += a * np.sin(2 * np.pi * f * r.uniform(0.98, 1.02) * t) * env_exp(t, 7 + f / 900)
    return x * np.clip(t / 0.001, 0, 1)


def saloon_crowd_loop(dur=10.0):
    """Burburinho do saloon: várias conversas sobrepostas, risadas, copos."""
    r = np.random.default_rng(530)
    n = int(dur * SR)
    x = np.zeros(n)
    for i in range(9):
        fem = i % 3 == 0
        pos = r.uniform(-1.0, 1.0)
        while pos < dur:
            L = r.uniform(1.4, 3.2)
            b = babble(fem, L, False, 600 + i * 31 + int(pos * 10))
            place_at(x, b * r.uniform(0.25, 0.55), max(0.0, pos))
            pos += L + r.uniform(0.2, 1.5)
    for k in range(4):
        place_at(x, laugh(k % 2 == 1, 640 + k) * r.uniform(0.3, 0.5), r.uniform(0, dur - 2.0))
    for k in range(10):
        place_at(x, glass_clink() * r.uniform(0.05, 0.15), r.uniform(0, dur - 0.8))
    x = x[:n]
    # emenda do laço: mistura o fim com o começo
    m = int(0.5 * SR)
    fade = np.linspace(0, 1, m)
    x[:m] = x[:m] * fade + x[-m:] * (1 - fade)
    return reverb(x, 0.35, 0.8)[:n]


def rain_loop(dur=8.0):
    """Chuva: chiado largo, gotas grossas no telhado e na terra."""
    r = np.random.default_rng(540)
    n = int(dur * SR)
    x = bandpass_fast(r.standard_normal(n), 400, 9000) * 0.35
    x += lowpass_fast(r.standard_normal(n), 300) * 0.25
    for _ in range(int(dur * 70)):
        L = 220
        drop = bandpass_fast(r.standard_normal(L), 1500, 7000) * np.exp(-np.arange(L) / 30)
        place_at(x, drop * r.uniform(0.1, 0.5), r.uniform(0, dur - 0.02))
    m = int(0.4 * SR)
    fade = np.linspace(0, 1, m)
    x[:m] = x[:m] * fade + x[-m:] * (1 - fade)
    return x


def thunder():
    """Trovão: estalo do raio e o ronco longo que rola pelos morros."""
    r = np.random.default_rng(550)
    dur = 6.0
    t = t_axis(dur)
    rum = lowpass_fast(r.standard_normal(len(t)), 120) * 2.0
    env = np.clip(t / 0.3, 0, 1) * env_exp(t, 0.7)
    for _ in range(6):
        c = r.uniform(0.3, 4.0)
        env += np.exp(-((t - c) / r.uniform(0.15, 0.5)) ** 2) * r.uniform(0.3, 0.8)
    x = rum * env
    crack = bandpass_fast(r.standard_normal(len(t)), 200, 5000) * env_exp(t, 9) * 0.9
    return reverb(x + crack, 0.8, 1.5)[: len(t)]


def rain_roof_loop(dur=6.0):
    """Chuva no telhado ouvida de dentro: abafada e cheia de batidinhas."""
    r = np.random.default_rng(560)
    n = int(dur * SR)
    x = lowpass_fast(r.standard_normal(n), 900) * 0.5
    for _ in range(int(dur * 110)):
        L = 300
        tap = lowpass_fast(r.standard_normal(L), 2500) * np.exp(-np.arange(L) / 45)
        place_at(x, tap * r.uniform(0.1, 0.4), r.uniform(0, dur - 0.02))
    m = int(0.4 * SR)
    fade = np.linspace(0, 1, m)
    x[:m] = x[:m] * fade + x[-m:] * (1 - fade)
    return x


NEW_SOUNDS = {
    "church_bell": church_bell, "door_open": door_open, "door_close": door_close,
    "door_swing": door_swing, "door_locked": door_locked,
    "laugh_m": lambda: laugh(False, 571), "laugh_f": lambda: laugh(True, 572),
    "laugh_m2": lambda: laugh(False, 573), "laugh_f2": lambda: laugh(True, 574),
    "glass_clink": glass_clink, "saloon_crowd_loop": saloon_crowd_loop,
    "rain_loop": rain_loop, "rain_roof_loop": rain_roof_loop, "thunder": thunder,
}


def main():
    import sys
    if "--new" in sys.argv:
        os.makedirs(OUT, exist_ok=True)
        for k, f in NEW_SOUNDS.items():
            write(k, f())
        return
    os.makedirs(OUT, exist_ok=True)
    write("revolver", gunshot(False))
    write("rifle", gunshot(True))
    write("ricochet", ricochet())
    write("empty", click(1800, 0.05, 150))
    write("reload", reload_snd())
    write("lever", lever())
    write("hoof", hoof())
    write("step", footstep())
    write("wind_loop", wind_loop())
    write("crickets_loop", crickets_loop())
    write("coyote", coyote_howl())
    write("neigh", horse_neigh())
    write("whistle", whistle_call())
    write("bell", bell())
    write("cash", cash())
    write("hurt", hurt())
    write("scream", scream())
    write("punch", punch())
    write("train_whistle", train_whistle())
    write("train_loop", train_chug())
    write("fire_loop", fire_loop())
    write("music_theme", theme())
    write("music_saloon", saloon_piano())
    write("music_duel", duel_theme())
    # sons acrescentados depois (no fim, para não mudar a semente dos anteriores)
    write("lever", lever_action())
    write("cock", hammer_cock())
    write("gate", gate_click())
    write("casing", casing_tink())
    write("whiz", bullet_whiz())
    write("wind_gust", wind_gust())
    write("wind_howl_loop", wind_howl_loop())
    write("dust_loop", dust_loop())
    write("windmill_loop", windmill_loop())
    write("train_bell", train_bell())
    write("station_bell", station_bell())
    write("steam_hiss", steam_hiss())
    write("brake_squeal", brake_squeal())
    write("train_idle_loop", train_idle_loop())
    for i in range(3):
        write("talk_m%d" % i, babble(False, 2.0 + 0.3 * i, False, 10 + i))
        write("talk_f%d" % i, babble(True, 1.9 + 0.3 * i, False, 20 + i))
    write("conductor", babble(False, 1.8, True, 31))
    write("wagon_loop", wagon_loop())
    for k, f in NEW_SOUNDS.items():
        write(k, f())
    # tiros, passos, esporas e vento refeitos (substituem as versões acima)
    import gen_audio_real
    gen_audio_real.main()
    # sons do trem refeitos (baforadas, trilhos, apito de três tubos...)
    import gen_train_audio
    gen_train_audio.main()
    # gado, urubus e moscas
    import gen_animal_audio
    gen_animal_audio.main()


if __name__ == "__main__":
    main()
