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


def main():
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


if __name__ == "__main__":
    main()
