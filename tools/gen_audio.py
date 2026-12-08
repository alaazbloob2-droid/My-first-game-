#!/usr/bin/env python3
"""Generates all Panzerwagen audio as small 16-bit mono WAV files (22050 Hz).
Everything is synthesized so the repo stays free of licensed assets."""
import math
import os
import random
import struct
import wave

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "audio")


def write_wav(name, samples):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    peak = max(1e-9, max(abs(s) for s in samples))
    norm = 0.88 / peak if peak > 0.88 else 1.0
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        frames = b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, s * norm)) * 32767))
            for s in samples
        )
        w.writeframes(frames)
    print("wrote", path, round(len(samples) / SR, 2), "s")


def env_exp(t, k):
    return math.exp(-k * t)


def loop_fade(samples, fade=0.05):
    n = int(SR * fade)
    for i in range(n):
        a = i / n
        samples[i] = samples[i] * a + samples[-n + i] * (1 - a)
    return samples[:-n]


def noise():
    return random.uniform(-1, 1)


# ---------------------------------------------------------------- engine loop
def gen_engine():
    dur = 2.4
    n = int(SR * dur)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        rumble = (
            0.5 * math.sin(2 * math.pi * 52 * t)
            + 0.3 * math.sin(2 * math.pi * 104 * t + 0.7)
            + 0.18 * math.sin(2 * math.pi * 157 * t + 1.3)
            + 0.1 * math.sin(2 * math.pi * 209 * t + 0.2)
        )
        chug = 0.22 * math.sin(2 * math.pi * 13 * t) ** 2
        raw = noise()
        lp += 0.06 * (raw - lp)
        s = rumble * (0.75 + chug) + lp * 0.5
        out.append(s * 0.8)
    write_wav("engine_loop", loop_fade(out))


# ---------------------------------------------------------------- cannon shot
def gen_shot():
    dur = 0.85
    n = int(SR * dur)
    out = []
    lp = 0.0
    lp2 = 0.0
    for i in range(n):
        t = i / SR
        crack = noise() * env_exp(t, 45)
        boom = math.sin(2 * math.pi * (70 - 30 * t) * t) * env_exp(t, 7)
        lp += 0.04 * (noise() - lp)
        rumble = lp * env_exp(t, 5) * 1.4
        lp2 += 0.012 * (noise() - lp2)
        tail = lp2 * env_exp(t, 1.8)
        s = crack * 0.9 + boom * 1.1 + rumble + tail * 0.9
        out.append(s)
    write_wav("shot", out)


# ------------------------------------------------------------------ explosion
def gen_explosion():
    dur = 1.5
    n = int(SR * dur)
    out = []
    lp = 0.0
    lp2 = 0.0
    for i in range(n):
        t = i / SR
        lp += 0.05 * (noise() - lp)
        lp2 += 0.01 * (noise() - lp2)
        body = lp * env_exp(t, 4.5) * 1.6
        sub = math.sin(2 * math.pi * (48 - 18 * t) * t) * env_exp(t, 3.5)
        crackle = noise() * env_exp(t, 18) * 0.7
        s = body + sub * 0.9 + crackle + lp2 * env_exp(t, 1.6)
        out.append(s)
    write_wav("explosion", out)


def gen_ammo_det():
    n = int(SR * 2.2)
    out = [0.0] * n
    lp = 0.0
    for i in range(n):
        t = i / SR
        lp += 0.05 * (noise() - lp)
        body = lp * env_exp(t, 3.0) * 1.7
        sub = math.sin(2 * math.pi * (55 - 20 * t) * t) * env_exp(t, 2.6)
        out[i] += body + sub
    random.seed(7)
    for k in range(6):
        start = int(SR * random.uniform(0.25, 1.3))
        for i in range(int(SR * 0.25)):
            if start + i < n:
                t = i / SR
                out[start + i] += noise() * env_exp(t, 22) * 0.5
    write_wav("ammo_det", out)


# ------------------------------------------------------------------- ricochet
def gen_ricochet():
    dur = 0.45
    n = int(SR * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = 1600 * math.exp(-t * 9) + 280
        phase += 2 * math.pi * f / SR
        ring = math.sin(phase) * env_exp(t, 9)
        ring2 = math.sin(phase * 2.31) * env_exp(t, 12) * 0.4
        hiss = noise() * env_exp(t, 30) * 0.35
        out.append((ring + ring2 + hiss) * 0.8)
    write_wav("ricochet", out)


# ------------------------------------------------------------------ pen / clank
def gen_pen():
    dur = 0.5
    n = int(SR * dur)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        thud = math.sin(2 * math.pi * (130 - 60 * t) * t) * env_exp(t, 12)
        lp += 0.2 * (noise() - lp)
        burst = lp * env_exp(t, 35) * 1.2
        out.append(thud * 0.9 + burst + noise() * env_exp(t, 60) * 0.3)
    write_wav("pen", out)


def gen_clank():
    dur = 0.35
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        a = math.sin(2 * math.pi * 420 * t) * env_exp(t, 16)
        b = math.sin(2 * math.pi * 640 * t + 0.5) * env_exp(t, 20) * 0.7
        c = math.sin(2 * math.pi * 1180 * t + 1.1) * env_exp(t, 26) * 0.35
        atk = noise() * env_exp(t, 90) * 0.8
        out.append(a + b + c + atk)
    write_wav("clank", out)


# ------------------------------------------------------------------- track / dirt
def gen_track():
    n = int(SR * 0.6)
    out = [0.0] * n
    random.seed(3)
    for k in range(7):
        start = int(SR * (0.03 + k * 0.06 * random.uniform(0.7, 1.3)))
        f = 700 - k * 60
        for i in range(int(SR * 0.06)):
            if start + i < n:
                t = i / SR
                out[start + i] += math.sin(2 * math.pi * f * t) * env_exp(t, 40) * 0.7
    write_wav("track", out)


def gen_dirt():
    dur = 0.5
    n = int(SR * dur)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        lp += 0.08 * (noise() - lp)
        out.append(lp * env_exp(t, 7) * 1.5)
    write_wav("dirt", out)


def gen_fire_loop():
    dur = 1.6
    n = int(SR * dur)
    out = []
    lp = 0.0
    lp2 = 0.0
    for i in range(n):
        lp += 0.02 * (noise() - lp)
        lp2 += 0.15 * (noise() - lp2)
        crackle = 0.0
        if random.random() < 0.004:
            crackle = noise() * 0.9
        out.append(lp * 1.6 + lp2 * 0.35 + crackle)
    write_wav("fire_loop", loop_fade(out))


# -------------------------------------------------------------------- music
def add_pad(out, start, dur, freqs, amp, lfo=0.15):
    n = len(out)
    for i in range(int(dur * SR)):
        idx = start + i
        if idx >= n:
            break
        t = i / SR
        trem = 1.0 + lfo * math.sin(2 * math.pi * 0.35 * t)
        s = 0.0
        for j, f in enumerate(freqs):
            s += math.sin(2 * math.pi * f * t + j * 1.7) / (j + 1.6)
        out[idx] += s * amp * trem


def gen_music_calm():
    dur = 24.0
    n = int(SR * dur)
    out = [0.0] * n
    Am = [110.0, 130.81, 164.81, 220.0]
    F = [87.31, 110.0, 130.81, 174.61]
    C = [98.0, 130.81, 164.81, 196.0]
    G = [98.0, 123.47, 146.83, 196.0]
    chords = [Am, F, C, G]
    seg = int(6.0 * SR)
    for c in range(4):
        add_pad(out, c * seg, 6.3, chords[c], 0.16)
    lp = 0.0
    for i in range(n):
        lp += 0.01 * (noise() - lp)
        out[i] += lp * 0.25
    write_wav("music_calm", loop_fade(out, 0.4))


def gen_music_tension():
    dur = 16.0
    n = int(SR * dur)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        drone = (
            0.5 * math.sin(2 * math.pi * 55 * t)
            + 0.3 * math.sin(2 * math.pi * 82.5 * t + 0.6)
            + 0.15 * math.sin(2 * math.pi * 110.3 * t + 1.2)
        )
        pulse = 1.0 + 0.4 * math.sin(2 * math.pi * 2.0 * t) ** 2
        out[i] = drone * pulse * 0.3
    random.seed(11)
    for k in range(8):
        start = int(SR * (k * 2.0 + 0.05))
        for i in range(int(SR * 0.5)):
            if start + i < n:
                t = i / SR
                out[start + i] += math.sin(2 * math.pi * (58 - 20 * t) * t) * env_exp(t, 8) * 0.55
    write_wav("music_tension", loop_fade(out, 0.3))


def gen_ui_click():
    n = int(SR * 0.07)
    out = []
    for i in range(n):
        t = i / SR
        s = math.sin(2 * math.pi * 900 * t) * env_exp(t, 70)
        s += noise() * env_exp(t, 120) * 0.4
        out.append(s)
    write_wav("ui_click", out)


if __name__ == "__main__":
    random.seed(42)
    gen_engine()
    gen_shot()
    gen_explosion()
    gen_ammo_det()
    gen_ricochet()
    gen_pen()
    gen_clank()
    gen_track()
    gen_dirt()
    gen_fire_loop()
    gen_music_calm()
    gen_music_tension()
    gen_ui_click()
    print("all audio generated")
