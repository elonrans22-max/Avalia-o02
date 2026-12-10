#!/usr/bin/env python3
"""Sons refeitos para soar mais reais: tiros, passos (terra e madeira),
esporas e vento. Tudo sintetizado aqui (sem samples externos).

Uso:  python3 tools/gen_audio_real.py   -> escreve os .wav em audio/

Diferenças em relação ao gerador antigo:
- filtros causais (biquads), então nada "vaza" antes do ataque;
- cada som é gravado num nível de pico próprio (não tudo no máximo);
- tiros com estalo, estampido, corpo grave, reflexões da rua e eco dos
  morros, em três variações cada;
- passos com calcanhar e ponta (terra com cascalho, tábuas ocas);
- vento como ruído largo com rajadas lentas, sem assobio artificial.
"""
import os
import wave
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")


def write(name, x, sr, peak=0.9):
    x = np.asarray(x, dtype=np.float64)
    x = x - np.mean(x)
    m = np.max(np.abs(x)) or 1.0
    x = x / m * peak
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(data.tobytes())
    print("escrito", path, f"{len(x)/sr:.2f}s {sr}Hz pico {peak}")


# ---------------------------------------------------------------- filtros
def _biquad_coefs(kind, f, q, sr, gain_db=0.0):
    w0 = 2 * np.pi * f / sr
    cw, sw = np.cos(w0), np.sin(w0)
    al = sw / (2 * q)
    A = 10 ** (gain_db / 40)
    if kind == "lp":
        b = [(1 - cw) / 2, 1 - cw, (1 - cw) / 2]
        a = [1 + al, -2 * cw, 1 - al]
    elif kind == "hp":
        b = [(1 + cw) / 2, -(1 + cw), (1 + cw) / 2]
        a = [1 + al, -2 * cw, 1 - al]
    elif kind == "bp":
        b = [al, 0.0, -al]
        a = [1 + al, -2 * cw, 1 - al]
    elif kind == "peak":
        b = [1 + al * A, -2 * cw, 1 - al * A]
        a = [1 + al / A, -2 * cw, 1 - al / A]
    else:
        raise ValueError(kind)
    b = np.array(b) / a[0]
    a = np.array(a) / a[0]
    return b, a


def biquad(x, kind, f, sr, q=0.707, gain_db=0.0):
    b, a = _biquad_coefs(kind, f, q, sr, gain_db)
    y = np.zeros(len(x))
    x1 = x2 = y1 = y2 = 0.0
    b0, b1, b2 = b
    _, a1, a2 = a
    for i in range(len(x)):
        xi = x[i]
        yi = b0 * xi + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1 = x1, xi
        y2, y1 = y1, yi
        y[i] = yi
    return y


def lp(x, f, sr, n=1):
    for _ in range(n):
        x = biquad(x, "lp", f, sr)
    return x


def hp(x, f, sr, n=1):
    for _ in range(n):
        x = biquad(x, "hp", f, sr)
    return x


def tv_filter(x, sr, lo_curve, hi_curve, frame=4096, hop=1024):
    """Filtro que muda no tempo (passa-faixa com cortes por quadro), em
    blocos sobrepostos. Bom para vento: as rajadas abrem o agudo."""
    n = len(x)
    win = np.hanning(frame)
    y = np.zeros(n + frame)
    norm = np.zeros(n + frame)
    xp = np.concatenate([x, np.zeros(frame)])
    f = np.fft.rfftfreq(frame, 1 / sr)
    for s in range(0, n, hop):
        c = min(n - 1, s + frame // 2)
        lo = lo_curve[c]
        hi = hi_curve[c]
        seg = xp[s:s + frame] * win
        H = 1 / np.sqrt(1 + (f / hi) ** 4)
        if lo > 0:
            H = H * (1 - 1 / np.sqrt(1 + (f / lo) ** 4))
        y[s:s + frame] += np.fft.irfft(np.fft.rfft(seg) * H, frame) * win
        norm[s:s + frame] += win ** 2
    return (y / np.maximum(norm, 1e-6))[:n]


def env(t, attack, tau):
    a = np.clip(t / max(attack, 1e-6), 0, 1)
    return a * np.exp(-t / tau)


def place(track, sig, start_s, sr):
    k = int(start_s * sr)
    if k >= len(track):
        return
    m = min(len(sig), len(track) - k)
    track[k:k + m] += sig[:m]


def smooth_noise(r, n, sr, rate_hz):
    """Curva aleatória lenta (0..1) para rajadas de vento."""
    pts = int(n / sr * rate_hz) + 4
    v = r.uniform(0, 1, pts)
    xs = np.linspace(0, pts - 1, n)
    i = np.floor(xs).astype(int)
    fr = xs - i
    fr = fr * fr * (3 - 2 * fr)
    return v[i] * (1 - fr) + v[np.minimum(i + 1, pts - 1)] * fr


def loop_xfade(x, sr, secs):
    m = int(secs * sr)
    head = x[:m].copy()
    x = x[m:].copy()
    w = np.sin(np.linspace(0, np.pi / 2, m)) ** 2
    x[-m:] = x[-m:] * (1 - w) + head * w
    return x


# ---------------------------------------------------------------- tiros
def gunshot(seed, rifle=False):
    sr = 44100
    r = np.random.default_rng(seed)
    dur = 3.4 if rifle else 2.8
    n = int(dur * sr)
    t = np.arange(n) / sr
    x = np.zeros(n)
    # 1) estalo inicial (onda de choque em N)
    nw = int((0.0009 if rifle else 0.0005) * sr) + 2
    nwave = np.linspace(1.0, -0.8, nw)
    place(x, nwave * (1.0 if rifle else 0.8), 0.0, sr)
    # 2) estampido: ruído com ataque instantâneo e queda rápida
    w = r.standard_normal(n)
    blast_env = env(t, 0.00012, 0.0045 if not rifle else 0.006) + 0.32 * env(t, 0.0004, 0.028 if not rifle else 0.04)
    blast = w * blast_env
    blast = hp(blast, 110, sr)
    blast = biquad(blast, "peak", r.uniform(800, 1100) if not rifle else r.uniform(600, 850), sr, 0.8, 6.0)
    blast = biquad(blast, "peak", 2400, sr, 1.0, 1.5 if not rifle else 0.5)
    blast = lp(blast, 6000 if not rifle else 5200, sr, 2)
    # 3) corpo grave (o "soco" do disparo)
    boom = lp(r.standard_normal(n), 170 if not rifle else 130, sr, 3)
    boom *= env(t, 0.0012, 0.06 if not rifle else 0.095)
    boom /= np.max(np.abs(boom)) + 1e-9
    near = blast / (np.max(np.abs(blast)) + 1e-9) + boom * (0.75 if not rifle else 0.95) + x
    near = np.tanh(near * 1.8) / np.tanh(1.8)
    out = near.copy()
    # 4) reflexões próximas (fachadas da rua), cada vez mais abafadas
    soft = lp(near, 3800, sr)
    for d, g in ((0.009, 0.32), (0.017, 0.25), (0.031, 0.2), (0.047, 0.15), (0.066, 0.12), (0.089, 0.08)):
        place(out, soft * g * r.uniform(0.8, 1.1), d + r.uniform(-0.002, 0.002), sr)
    # 5) cauda difusa: o estrondo rolando pelo vale
    tail_env = np.clip(t / 0.035, 0, 1) * np.exp(-t / (0.55 if not rifle else 0.8))
    tail_lo = lp(r.standard_normal(n), 380, sr, 2) * tail_env
    tail_mid = lp(hp(r.standard_normal(n), 400, sr), 1300, sr, 2) * np.clip(t / 0.02, 0, 1) * np.exp(-t / (0.28 if not rifle else 0.4))
    tail = tail_lo / (np.max(np.abs(tail_lo)) + 1e-9) * 0.24 + tail_mid / (np.max(np.abs(tail_mid)) + 1e-9) * 0.1
    out += tail * (1.0 if not rifle else 1.25)
    # 6) ecos dos morros: o disparo volta abafado e espalhado
    far = lp(near, 1100, sr, 2)
    smear = r.standard_normal(int(0.04 * sr)) * np.exp(-np.arange(int(0.04 * sr)) / (0.012 * sr))
    far = np.convolve(far, smear)[:n]
    far /= np.max(np.abs(far)) + 1e-9
    echoes = ((0.43, 0.15), (0.92, 0.09), (1.6, 0.055)) if not rifle else ((0.5, 0.18), (1.05, 0.11), (1.8, 0.065), (2.5, 0.035))
    for d, g in echoes:
        place(out, far * g, d + r.uniform(-0.03, 0.03), sr)
    # fim suave
    fade = int(0.3 * sr)
    out[-fade:] *= np.linspace(1, 0, fade) ** 2
    return out, sr


# ---------------------------------------------------------------- passos
def _grains(r, n, sr, count, t0, t1, lo, hi, amp):
    g = np.zeros(n)
    for _ in range(count):
        L = int(r.uniform(0.0008, 0.004) * sr)
        burst = r.standard_normal(L) * np.exp(-np.arange(L) / (L * 0.3))
        place(g, burst * r.uniform(0.2, 1.0) * amp, r.uniform(t0, t1) ** 1.0, sr)
    g = hp(g, lo, sr, 2)
    return lp(g, hi, sr, 1)


def step_dirt(seed, heavy=False):
    """Bota na terra batida com cascalho: calcanhar abafado, areia
    rangendo e a ponta do pé logo depois."""
    sr = 44100
    r = np.random.default_rng(seed)
    n = int(0.34 * sr)
    t = np.arange(n) / sr
    x = np.zeros(n)
    heel = lp(r.standard_normal(n), 220, sr, 2) * env(t, 0.003, 0.02 if not heavy else 0.028)
    heel /= np.max(np.abs(heel)) + 1e-9
    x += heel * (0.9 if not heavy else 1.0)
    x += _grains(r, n, sr, 34 if not heavy else 48, 0.0, 0.07, 900, 4500, 0.22)
    toe_t = r.uniform(0.07, 0.1) if not heavy else r.uniform(0.045, 0.06)
    toe = lp(r.standard_normal(n), 300, sr, 2) * env(t, 0.002, 0.014)
    toe /= np.max(np.abs(toe)) + 1e-9
    place(x, toe * 0.4, toe_t, sr)
    x += _grains(r, n, sr, 16, toe_t, toe_t + 0.06, 1000, 5000, 0.14)
    # arrasto curto da sola na areia
    scuff = hp(lp(r.standard_normal(n), 3000, sr), 700, sr) * np.exp(-((t - toe_t - 0.03) / 0.03) ** 2) * 0.06
    x += scuff
    x = hp(x, 45, sr)
    x[-int(0.02 * sr):] *= np.linspace(1, 0, int(0.02 * sr))
    return x, sr


def step_wood(seed, heavy=False):
    """Bota nas tábuas da calçada ou do assoalho: batida oca com a
    ressonância das tábuas, estalo do salto e a ponta."""
    sr = 44100
    r = np.random.default_rng(seed)
    n = int(0.4 * sr)
    t = np.arange(n) / sr

    def knock(gain, decay_k):
        exc = r.standard_normal(int(0.003 * sr)) * np.exp(-np.arange(int(0.003 * sr)) / (0.0008 * sr))
        e = np.zeros(n)
        e[:len(exc)] = exc
        y = np.zeros(n)
        for f, q, g in ((r.uniform(150, 190), 7, 1.0), (r.uniform(290, 340), 9, 0.7), (r.uniform(480, 560), 10, 0.45),
                        (r.uniform(820, 950), 12, 0.3), (r.uniform(1350, 1550), 12, 0.18)):
            y += biquad(e, "bp", f, sr, q * decay_k) * g
        y /= np.max(np.abs(y)) + 1e-9
        click = lp(hp(e, 1800, sr), 3500, sr)
        click /= np.max(np.abs(click)) + 1e-9
        return (y + click * 0.04) * gain

    x = knock(1.0 if not heavy else 1.15, 1.0)
    thump = lp(r.standard_normal(n), 160, sr, 2) * env(t, 0.002, 0.018)
    x += thump / (np.max(np.abs(thump)) + 1e-9) * 0.5
    toe_t = r.uniform(0.075, 0.1) if not heavy else r.uniform(0.05, 0.065)
    place(x, knock(0.45, 0.8), toe_t, sr)
    x = hp(x, 60, sr)
    x[-int(0.03 * sr):] *= np.linspace(1, 0, int(0.03 * sr))
    return x, sr


def spur(seed):
    """Tilintar das esporas: a roseta e a correntinha balançando."""
    sr = 44100
    r = np.random.default_rng(seed)
    n = int(0.35 * sr)
    t = np.arange(n) / sr
    x = np.zeros(n)
    for k in range(r.integers(2, 4)):
        t0 = r.uniform(0.0, 0.05) + k * 0.012
        y = np.zeros(n)
        for f in (r.uniform(2900, 3300), r.uniform(4300, 4700), r.uniform(5800, 6300), r.uniform(7300, 7900)):
            y += np.sin(2 * np.pi * f * t + r.uniform(0, 6.28)) * np.exp(-t / r.uniform(0.04, 0.12)) * r.uniform(0.3, 1.0)
        y *= np.clip(t / 0.0005, 0, 1)
        place(x, y * r.uniform(0.5, 1.0), t0, sr)
    return x, sr


# ---------------------------------------------------------------- vento
def pink(r, n):
    X = np.fft.rfft(r.standard_normal(n))
    f = np.arange(len(X))
    f[0] = 1
    X = X / np.sqrt(f)
    y = np.fft.irfft(X, n)
    return y / (np.std(y) + 1e-9)


def wind_loop(seed=901, dur=32.0):
    """Vento do deserto: ruído largo e grave; as rajadas lentas abrem o
    agudo (areia e mato balançando). Sem assobio."""
    sr = 22050
    r = np.random.default_rng(seed)
    n = int((dur + 2.0) * sr)
    gust = 0.55 * smooth_noise(r, n, sr, 0.12) + 0.45 * smooth_noise(r, n, sr, 0.35)
    gust = 0.3 + 0.7 * gust
    base = pink(r, n)
    body = tv_filter(base, sr, np.full(n, 35.0), 220 + 650 * gust ** 1.5)
    rustle = tv_filter(r.standard_normal(n), sr, np.full(n, 1400.0), 2500 + 3000 * gust)
    x = body * (0.45 + 0.55 * gust) + rustle * 0.05 * gust ** 2.5
    return loop_xfade(x, sr, 2.0), sr


def wind_howl_loop(seed=902, dur=24.0):
    """Ventania: o ar zunindo nas quinas das casas, uma ressonância larga e
    instável que sobe e desce devagar."""
    sr = 22050
    r = np.random.default_rng(seed)
    n = int((dur + 2.0) * sr)
    g = smooth_noise(r, n, sr, 0.25)
    center = 380 + 320 * smooth_noise(r, n, sr, 0.18)
    base = pink(r, n)
    band = tv_filter(base, sr, center * 0.75, center * 1.3)
    low = tv_filter(base, sr, np.full(n, 30.0), np.full(n, 260.0))
    x = band * (0.25 + 0.75 * g ** 2) + low * 0.5
    return loop_xfade(x, sr, 2.0), sr


def wind_gust(seed=903):
    """Lufada que passa: cresce, sopra forte e vai embora."""
    sr = 22050
    r = np.random.default_rng(seed)
    dur = 4.5
    n = int(dur * sr)
    t = np.arange(n) / sr
    e = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 2.2
    base = pink(r, n)
    body = tv_filter(base, sr, np.full(n, 40.0), 250 + 1100 * e)
    rustle = tv_filter(r.standard_normal(n), sr, np.full(n, 1500.0), 3000 + 2500 * e)
    return body * e + rustle * 0.08 * e ** 2, sr


SOUNDS = [
    # nome, função, pico
    ("revolver", lambda: gunshot(1101), 0.89),
    ("revolver_1", lambda: gunshot(1102), 0.89),
    ("revolver_2", lambda: gunshot(1103), 0.89),
    ("rifle", lambda: gunshot(1201, True), 0.89),
    ("rifle_1", lambda: gunshot(1202, True), 0.89),
    ("rifle_2", lambda: gunshot(1203, True), 0.89),
] + [("step_dirt_%d" % i, (lambda i=i: step_dirt(1300 + i)), 0.6) for i in range(5)] \
  + [("step_dirt_h_%d" % i, (lambda i=i: step_dirt(1350 + i, True)), 0.7) for i in range(3)] \
  + [("step_wood_%d" % i, (lambda i=i: step_wood(1400 + i)), 0.6) for i in range(5)] \
  + [("step_wood_h_%d" % i, (lambda i=i: step_wood(1450 + i, True)), 0.7) for i in range(3)] \
  + [("spur_%d" % i, (lambda i=i: spur(1500 + i)), 0.35) for i in range(3)] \
  + [
    ("step", lambda: step_dirt(1300), 0.6),
    ("wind_loop", wind_loop, 0.5),
    ("wind_howl_loop", wind_howl_loop, 0.45),
    ("wind_gust", wind_gust, 0.6),
]


def main():
    import sys
    only = [a for a in sys.argv[1:] if not a.startswith("-")]
    os.makedirs(OUT, exist_ok=True)
    for name, fn, peak in SOUNDS:
        if only and not any(name.startswith(o) for o in only):
            continue
        x, sr = fn()
        write(name, x, sr, peak)


if __name__ == "__main__":
    main()
