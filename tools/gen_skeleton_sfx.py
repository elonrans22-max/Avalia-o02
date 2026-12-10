#!/usr/bin/env python3
"""Sons do esqueleto, sintetizados (sem gravações):
  bone_rattle.wav   ossos batendo uns nos outros (cliques secos de osso oco)
  teeth_chatter.wav dentes batendo de medo (cliques rápidos e regulares)
  skel_whistle.wav  assobio de uma melodiazinha de faroeste (seno com
                    vibrato, sopro e deslizes entre as notas)
Uso: python3 tools/gen_skeleton_sfx.py   (precisa de numpy)
"""
import os
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR = 22050
rng = np.random.default_rng(7)


def save(name, x):
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.85
    with wave.open(os.path.join(ROOT, "audio", name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def click(freqs, dur, decay):
    """Clique de osso: ressonâncias curtas sobre um estalo de ruído."""
    t = np.arange(int(dur * SR)) / SR
    env = np.exp(-t / decay)
    s = rng.normal(0, 1, len(t)) * np.exp(-t / (decay * 0.25)) * 0.6
    for f in freqs:
        s += np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * rng.uniform(0.4, 1.0)
    return s * env


def place(buf, snd, at, gain):
    i = int(at * SR)
    j = min(len(buf), i + len(snd))
    buf[i:j] += snd[: j - i] * gain


def rattle():
    buf = np.zeros(int(0.7 * SR))
    t = 0.0
    while t < 0.55:
        f0 = rng.uniform(900, 2600)
        place(buf, click([f0, f0 * 1.63, f0 * 2.7], 0.06, rng.uniform(0.004, 0.012)), t, rng.uniform(0.3, 1.0))
        t += rng.exponential(0.035) + 0.008
    return buf


def chatter():
    buf = np.zeros(int(1.0 * SR))
    t = 0.0
    k = 0
    while t < 0.95:
        f0 = 2200 + 300 * np.sin(k)
        place(buf, click([f0, f0 * 1.4], 0.03, 0.004), t, 0.7 + 0.3 * rng.random())
        t += 0.052 + rng.normal(0, 0.004)
        k += 1
    return buf


def whistle():
    # (nota MIDI, duração em batidas)
    tune = [(76, 1), (79, 0.5), (81, 0.5), (83, 1.5), (81, 0.5), (79, 1), (76, 1),
            (74, 1), (76, 0.5), (79, 0.5), (76, 2)]
    beat = 0.36
    total = sum(d for _, d in tune) * beat + 0.4
    n = int(total * SR)
    f = np.zeros(n)
    a = np.zeros(n)
    i = 0
    prev = None
    for note, d in tune:
        m = int(d * beat * SR)
        hz = 440.0 * 2 ** ((note - 69) / 12)
        seg = np.full(m, hz)
        if prev is not None:
            g = min(m, int(0.045 * SR))
            seg[:g] = np.linspace(prev, hz, g)
        f[i:i + m] = seg
        env = np.ones(m)
        att = int(0.03 * SR)
        env[:att] = np.linspace(0.3, 1, att)
        env[-int(0.05 * SR):] *= np.linspace(1, 0.55, int(0.05 * SR))
        a[i:i + m] = env
        prev = hz
        i += m
    t = np.arange(n) / SR
    vib = 1 + 0.012 * np.sin(2 * np.pi * 5.5 * t) * np.clip(t * 2, 0, 1)
    ph = 2 * np.pi * np.cumsum(f * vib) / SR
    s = np.sin(ph) + 0.08 * np.sin(2 * ph)
    breath = rng.normal(0, 1, n)
    breath = np.convolve(breath, np.ones(6) / 6, mode="same") * 0.12
    out = (s + breath) * a
    fade = int(0.3 * SR)
    out[-fade:] *= np.linspace(1, 0, fade)
    return out


if __name__ == "__main__":
    save("bone_rattle.wav", rattle())
    save("teeth_chatter.wav", chatter())
    save("skel_whistle.wav", whistle())
    print("ok")
