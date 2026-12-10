#!/usr/bin/env python3
"""Sons do trem a vapor refeitos para soar reais (tudo sintetizado aqui,
sem gravações de fora).

Uso:  python3 tools/gen_train_audio.py   -> escreve os .wav em audio/

O que cada som imita:
- train_chuff_0..3: uma baforada da chaminé (o vapor de escape de um
  cilindro). Na arrancada o jogo toca uma a uma, no ritmo das rodas:
  quatro por volta da roda motriz. Ataque seco, "tchff" largo, ronco grave
  da chaminé e cauda de vapor.
- train_loop: a locomotiva já rodando: baforadas rápidas que quase se
  juntam (com uma mais forte a cada volta), as bielas batendo e o ronco
  da fornalha. Fecha em laço sem emenda.
- rail_loop: as rodas dos vagões passando nas juntas dos trilhos
  ("ta-tac ... ta-tac") e o rolar de ferro no ferro.
- train_whistle: apito de três tubos (acorde), com o "sopro" do vapor, a
  nota que sobe quando a válvula abre e cai quando fecha, e o eco dos
  morros.
- steam_hiss: as torneiras dos cilindros soltando vapor.
- brake_squeal: o ar do freio escapando e as sapatas guinchando nas rodas.
- train_idle_loop: locomotiva parada: bomba de ar (tum... tchff), o fogo
  da fornalha e a válvula de segurança chiando de leve.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_audio_real import write, biquad, lp, hp, env, place, smooth_noise, pink  # noqa: E402

SR = 44100
# raio da roda motriz no jogo (train.gd gira as rodas com speed / 0.75)
WHEEL_R = 0.75
LOOP_SPEED = 12.0             # m/s em que o train_loop toca com pitch 1
RAIL_SPEED = 15.0             # m/s em que o rail_loop toca com pitch 1


def t_of(n):
    return np.arange(n) / SR


def place_wrap(track, sig, start_s):
    """Soma um som no laço; o que passa do fim volta para o começo."""
    n = len(track)
    k = int(start_s * SR) % n
    m = len(sig)
    idx = (np.arange(m) + k) % n
    np.add.at(track, idx, sig)


def resonate(x, freqs, qs, gains):
    y = np.zeros(len(x))
    for f, q, g in zip(freqs, qs, gains):
        y += biquad(x, "bp", f, SR, q) * g
    return y


# ---------------------------------------------------------------- baforada
def chuff(r, dur=0.62, weight=1.0, tau=0.16):
    """Uma baforada: estouro de vapor que sai pela chaminé."""
    n = int(dur * SR)
    t = t_of(n)
    noise = r.standard_normal(n)
    # turbulência: o jato não é liso, "rasga" em pedaços
    rough = 0.65 + 0.35 * smooth_noise(r, n, SR, 55.0)
    e = env(t, 0.006, tau) * rough
    # corpo: ruído largo com o ronco da chaminé (tubo curto, ~85 e ~170 Hz)
    body = lp(noise, 2200, SR, 2) * 0.9
    stack = resonate(noise, [82.0, 165.0, 410.0], [6.0, 5.0, 3.0], [2.6, 1.4, 0.7])
    hiss = lp(hp(noise, 1800, SR, 2), 6500, SR) * 0.45 * env(t, 0.003, tau * 0.6)
    x = (body + stack) * e + hiss
    # empurrão grave do ar (o "tum" que se sente no peito)
    thump = np.sin(2 * np.pi * (58 + 20 * np.exp(-t * 30)) * t) * env(t, 0.004, 0.06) * 0.35
    x = x + thump * weight
    # cauda: o vapor ainda saindo e se espalhando
    tail = lp(noise, 900, SR) * env(t, 0.05, tau * 2.2) * 0.25
    x = x + tail
    # fim suave
    x *= np.clip((dur - t) / 0.08, 0, 1)
    return x


def train_chuffs():
    out = []
    for i in range(4):
        r = np.random.default_rng(700 + i)
        x = chuff(r, 0.7, 1.0 - 0.12 * (i % 2), 0.15 + 0.02 * i)
        out.append(("train_chuff_%d" % i, x, 0.55 + 0.05 * (i % 2)))
    return out


# ---------------------------------------------------------------- em movimento
def train_loop():
    """Locomotiva rodando a LOOP_SPEED: 4 baforadas por volta da roda."""
    r = np.random.default_rng(711)
    per_rev = 2 * np.pi * WHEEL_R / LOOP_SPEED       # segundos por volta
    revs = 12
    dur = per_rev * revs
    n = int(round(dur * SR))
    x = np.zeros(n)
    accent = [1.0, 0.72, 0.9, 0.66]                    # um lado bate mais forte
    for k in range(revs * 4):
        tk = k * per_rev / 4 + r.uniform(-0.004, 0.004)
        c = chuff(r, 0.36, 0.55, 0.055) * accent[k % 4] * r.uniform(0.9, 1.05)
        place_wrap(x, c, tk)
    # bielas e cruzetas: batidas metálicas surdas, duas por volta
    for k in range(revs * 2):
        m = int(0.12 * SR)
        tt = t_of(m)
        nz = r.standard_normal(m)
        knock = resonate(nz, [420.0, 1130.0, 2400.0], [12.0, 18.0, 25.0], [1.0, 0.6, 0.3]) * env(tt, 0.001, 0.025)
        place_wrap(x, knock * 0.35, k * per_rev / 2 + per_rev * 0.13)
    # ronco contínuo: fornalha, caldeira e o peso da máquina
    rumble = lp(pink(r, n), 180, SR, 2)
    rumble = rumble / (np.max(np.abs(rumble)) + 1e-9)
    # o ronco foi gerado sem laço: mistura o fim no começo
    m = int(0.4 * SR)
    w = np.linspace(0, 1, m)
    rumble[:m] = rumble[:m] * w + rumble[-m:] * (1 - w)
    x += rumble * 0.22
    return x


def rail_loop():
    """Rodas dos vagões nas juntas dos trilhos (trilho de 12 m) a 15 m/s."""
    r = np.random.default_rng(722)
    gap = 12.0 / RAIL_SPEED                    # uma junta a cada 0,8 s
    joints = 6
    dur = gap * joints
    n = int(round(dur * SR))
    x = np.zeros(n)

    def clack(amp):
        m = int(0.25 * SR)
        tt = t_of(m)
        nz = r.standard_normal(m)
        hit = hp(lp(nz, 1800, SR), 250, SR) * env(tt, 0.001, 0.025)
        thud = np.sin(2 * np.pi * 95 * tt) * env(tt, 0.002, 0.04)
        ring = resonate(nz, [1650.0, 2730.0, 4100.0], [40.0, 50.0, 60.0], [3.0, 2.0, 1.0]) * env(tt, 0.001, 0.08)
        return (hit * 1.2 + thud * 0.35 + ring) * amp

    for j in range(joints):
        t0 = j * gap
        # truque da frente do vagão (2 eixos, 1,8 m) e o de trás do vagão
        # seguinte, mais longe do ouvido
        for off, a in ((0.0, 1.0), (0.12, 0.85), (0.43, 0.6), (0.55, 0.5)):
            place_wrap(x, clack(a * r.uniform(0.85, 1.1)), t0 + off + r.uniform(-0.006, 0.006))
    # rolar de ferro no ferro e o "canto" fino do trilho
    nz = r.standard_normal(n)
    roll = lp(pink(r, n), 380, SR, 2)
    roll /= np.max(np.abs(roll)) + 1e-9
    sing = biquad(nz, "bp", 1900, SR, 25.0)
    sing /= np.max(np.abs(sing)) + 1e-9
    m = int(0.4 * SR)
    w = np.linspace(0, 1, m)
    for s in (roll, sing):
        s[:m] = s[:m] * w + s[-m:] * (1 - w)
    x += roll * 0.12 + sing * 0.04
    return x


# ---------------------------------------------------------------- apito
def train_whistle():
    """Apito de três tubos soando juntos (acorde de sexta), com sopro."""
    r = np.random.default_rng(733)
    dur = 4.6
    n = int(dur * SR)
    t = t_of(n)
    on, hold, off = 0.22, 1.35, 0.45
    a = np.clip(t / on, 0, 1) ** 1.5
    a *= np.clip((on + hold + off - t) / off, 0, 1) ** 1.3
    # a nota sobe ao abrir a válvula e cai ao fechar
    bend = 1.0 - 0.07 * np.exp(-t / 0.09) - 0.05 * np.clip((t - on - hold) / off, 0, 1)
    wob = 1.0 + 0.004 * (smooth_noise(r, n, SR, 6.0) - 0.5)
    x = np.zeros(n)
    noise = r.standard_normal(n)
    for f0, g in ((349.0, 1.0), (440.0, 0.85), (587.0, 0.7)):
        ph = np.cumsum(2 * np.pi * f0 * bend * wob * r.uniform(0.998, 1.002) / SR)
        tone = np.sin(ph) + 0.18 * np.sin(2 * ph + 0.4) + 0.06 * np.sin(3 * ph + 1.1)
        # sopro: ruído preso em volta da nota (o que dá o som de vapor)
        breath = biquad(noise, "bp", f0, SR, 18.0)
        breath /= np.std(breath) + 1e-9
        x += (tone * 0.8 + breath * 0.45) * g
    # chiado do vapor saindo, mais forte na abertura
    rush = hp(lp(noise, 6000, SR), 900, SR)
    rush /= np.std(rush) + 1e-9
    x = x * a + rush * 0.18 * (a * 0.6 + 0.6 * np.exp(-t / 0.12) * (t < 0.6))
    # eco nos morros: duas reflexões, mais graves e fracas
    dry = x.copy()
    for d, g, cut in ((0.38, 0.32, 1800), (0.95, 0.2, 1200), (1.7, 0.1, 900)):
        k = int(d * SR)
        e = np.zeros(n)
        e[k:] = dry[:n - k]
        x += lp(e, cut, SR) * g
    x *= np.clip((dur - t) / 0.3, 0, 1)
    return x


# ---------------------------------------------------------------- vapor e freio
def steam_hiss():
    """Torneiras dos cilindros abertas: vapor forte, áspero, que vai cedendo."""
    r = np.random.default_rng(744)
    dur = 3.2
    n = int(dur * SR)
    t = t_of(n)
    nz = r.standard_normal(n)
    rough = 0.6 + 0.4 * smooth_noise(r, n, SR, 30.0)
    e = np.clip(t / 0.04, 0, 1) * (0.35 + 0.65 * np.exp(-t / 0.9)) * np.clip((dur - t) / 0.7, 0, 1)
    hiss = lp(hp(nz, 1500, SR, 2), 8000, SR, 2)
    hiss = biquad(hiss, "peak", 4200, SR, 0.8, 6.0)
    roar = lp(nz, 500, SR, 2) * 1.6
    return (hiss + roar) * e * rough


def brake_squeal():
    """Ar do freio escapando, depois as sapatas guinchando nas rodas."""
    r = np.random.default_rng(755)
    dur = 3.6
    n = int(dur * SR)
    t = t_of(n)
    nz = r.standard_normal(n)
    air = lp(hp(nz, 1300, SR, 2), 7000, SR) * env(t, 0.02, 0.35) * 0.9
    x = air
    sq_env = np.clip((t - 0.35) / 0.5, 0, 1) * np.clip((dur - t) / 0.6, 0, 1)
    for f0, g, rate in ((2350.0, 1.0, 0.9), (3480.0, 0.55, 1.4), (1610.0, 0.35, 0.6)):
        wav = smooth_noise(r, n, SR, 3.0) - 0.5
        f = f0 * (1.0 + 0.018 * wav + 0.004 * np.sin(2 * np.pi * 7.0 * t))
        flutter = 0.4 + 0.6 * smooth_noise(r, n, SR, rate * 4.0) ** 1.5
        x += np.sin(np.cumsum(2 * np.pi * f / SR)) * g * flutter * sq_env * 0.35
    grind = biquad(nz, "bp", 900, SR, 1.5) * sq_env * 0.4
    return x + grind


def train_idle_loop():
    """Parada: bomba de ar alternando (tum ... tchff), fogo e vapor."""
    r = np.random.default_rng(766)
    dur = 9.0
    n = int(dur * SR)
    t = t_of(n)
    x = np.zeros(n)
    # bomba de ar: golpes alternados, cada um com um sopro
    k = 0
    tk = 0.2
    while tk < dur:
        m = int(0.6 * SR)
        tt = t_of(m)
        nz = r.standard_normal(m)
        thump = (np.sin(2 * np.pi * 64 * tt) + 0.4 * lp(nz, 300, SR)) * env(tt, 0.003, 0.06)
        puff = hp(nz, 1400, SR) * np.sin(np.pi * np.clip(tt / 0.4, 0, 1)) * 0.28
        clank = resonate(nz, [780.0, 1900.0], [15.0, 22.0], [0.5, 0.25]) * env(tt, 0.001, 0.03)
        place_wrap(x, (thump + puff + clank) * (1.0 if k % 2 == 0 else 0.75), tk)
        tk += (0.95 if k % 2 == 0 else 1.3) + r.uniform(-0.05, 0.05)
        k += 1
    # fogo da fornalha e válvula de segurança chiando
    nz = r.standard_normal(n)
    fire = lp(pink(r, n), 220, SR, 2)
    fire /= np.max(np.abs(fire)) + 1e-9
    simmer = lp(hp(nz, 3000, SR, 2), 8000, SR) * (0.5 + 0.5 * smooth_noise(r, n, SR, 0.7))
    simmer /= np.max(np.abs(simmer)) + 1e-9
    m = int(0.5 * SR)
    w = np.linspace(0, 1, m)
    for s in (fire, simmer):
        s[:m] = s[:m] * w + s[-m:] * (1 - w)
    x += fire * 0.35 + simmer * 0.06
    return x


def main():
    only = [a for a in sys.argv[1:] if not a.startswith("-")]
    jobs = [
        ("train_loop", train_loop, 0.8),
        ("rail_loop", rail_loop, 0.7),
        ("train_whistle", train_whistle, 0.85),
        ("steam_hiss", steam_hiss, 0.7),
        ("brake_squeal", brake_squeal, 0.6),
        ("train_idle_loop", train_idle_loop, 0.7),
    ]
    os.makedirs(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio"), exist_ok=True)
    if not only or any("train_chuff".startswith(o) or o.startswith("train_chuff") for o in only):
        for name, x, peak in train_chuffs():
            write(name, lp(x, 9500, SR), SR, peak)
    for name, fn, peak in jobs:
        if only and not any(name.startswith(o) for o in only):
            continue
        x = fn()
        if name != "train_whistle":
            # ar livre: o agudo extremo some com a distância
            x = lp(x, 9500, SR)
        write(name, x, SR, peak)


if __name__ == "__main__":
    main()
