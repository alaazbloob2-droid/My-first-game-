#!/usr/bin/env python3
"""Regenerates the Panzerwagen combat SFX as 16-bit mono WAVs (22050 Hz).
Everything is synthesized (no licensed assets). Layered design:
sub-sweep body + noise crack + mid transient + filtered rumble tails.
Music files are NOT touched by this script."""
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


def silence(dur):
    return [0.0] * int(SR * dur)


def env_exp(t, k):
    return math.exp(-k * t)


def loop_fade(samples, fade=0.05):
    n = int(SR * fade)
    for i in range(n):
        a = i / n
        samples[i] = samples[i] * a + samples[-n + i] * (1 - a)
    return samples[:-n]


def add_into(dst, src, at=0.0, gain=1.0):
    off = int(at * SR)
    for i, s in enumerate(src):
        j = off + i
        if 0 <= j < len(dst):
            dst[j] += s * gain
    return dst


def sine_sweep(f0, f1, dur, decay, wob=0.0):
    out = []
    phase = 0.0
    n = int(SR * dur)
    for i in range(n):
        t = i / SR
        f = f0 + (f1 - f0) * (i / n)
        if wob > 0.0:
            f *= 1.0 + wob * math.sin(2 * math.pi * 9.0 * t)
        phase += 2 * math.pi * f / SR
        out.append(math.sin(phase) * env_exp(t, decay))
    return out


def noise_burst(dur, decay, lp=0.25, hp=0.0):
    out = []
    y = 0.0
    prev = 0.0
    n = int(SR * dur)
    for i in range(n):
        t = i / SR
        x = random.uniform(-1, 1)
        y += lp * (x - y)
        v = y
        if hp > 0.0:
            v = v - prev + hp * prev
        prev = v
        out.append(v * env_exp(t, decay))
    return out


def metallic_partials(freqs, dur, decay, detune=1.0):
    out = silence(dur)
    for f in freqs:
        fr = f * detune * random.uniform(0.98, 1.02)
        n = int(SR * dur)
        ph = random.uniform(0, 6.28)
        for i in range(n):
            out[i] += math.sin(2 * math.pi * fr * i / SR + ph) * env_exp(i / SR, decay) / len(freqs)
    return out


def lowpass(samples, a):
    y = 0.0
    for i, x in enumerate(samples):
        y += a * (x - y)
        samples[i] = y
    return samples


# ---------------------------------------------------------------- cannon shot
def gen_shot():
    dur = 2.0
    out = silence(dur)
    add_into(out, sine_sweep(68, 26, 1.4, 4.5), 0.0, 1.0)
    add_into(out, noise_burst(0.28, 22.0, lp=0.5), 0.0, 1.15)
    add_into(out, noise_burst(0.09, 55.0, lp=0.95), 0.0, 0.9)
    add_into(out, sine_sweep(320, 140, 0.35, 16.0), 0.0, 0.55)
    add_into(out, noise_burst(1.5, 3.2, lp=0.10), 0.05, 0.5)
    add_into(out, sine_sweep(50, 22, 1.2, 6.0), 0.12, 0.6)
    return out


def gen_explosion():
    dur = 2.6
    out = silence(dur)
    add_into(out, sine_sweep(55, 18, 1.8, 3.2), 0.0, 1.0)
    add_into(out, noise_burst(0.5, 10.0, lp=0.35), 0.0, 1.0)
    add_into(out, noise_burst(2.2, 1.6, lp=0.08), 0.03, 0.85)
    add_into(out, metallic_partials([410, 730, 1290], 0.8, 9.0), 0.02, 0.25)
    for k in range(7):
        add_into(out, noise_burst(0.05, 40.0, lp=0.6), 0.25 + k * 0.16 + random.uniform(0, 0.1), 0.30)
    return out


def gen_ammo_det():
    dur = 3.4
    out = silence(dur)
    add_into(out, sine_sweep(60, 16, 2.4, 2.2), 0.0, 1.05)
    add_into(out, noise_burst(0.6, 9.0, lp=0.4), 0.0, 1.1)
    add_into(out, metallic_partials([780, 1240, 2100, 3160], 2.2, 3.4), 0.01, 0.4)
    add_into(out, sine_sweep(48, 14, 2.6, 2.8), 0.55, 0.75)
    add_into(out, noise_burst(2.6, 1.2, lp=0.07), 0.5, 0.9)
    for k in range(10):
        add_into(out, noise_burst(0.06, 30.0, lp=0.55), 0.3 + k * 0.22 + random.uniform(0, 0.12), 0.28)
    return out


def gen_ricochet():
    dur = 1.0
    out = silence(dur)
    add_into(out, sine_sweep(2500, 500, 0.7, 6.5, wob=0.25), 0.0, 0.8)
    add_into(out, noise_burst(0.22, 18.0, lp=0.5, hp=0.2), 0.0, 0.55)
    add_into(out, metallic_partials([1900, 2600], 0.5, 10.0), 0.0, 0.35)
    return out


def gen_pen():
    dur = 0.9
    out = silence(dur)
    add_into(out, noise_burst(0.10, 45.0, lp=0.8), 0.0, 1.0)
    add_into(out, sine_sweep(180, 70, 0.5, 12.0), 0.0, 0.85)
    add_into(out, metallic_partials([880, 1320, 1750], 0.55, 11.0), 0.0, 0.5)
    add_into(out, noise_burst(0.4, 9.0, lp=0.18), 0.03, 0.45)
    return out


def gen_clank():
    dur = 0.5
    out = silence(dur)
    add_into(out, noise_burst(0.07, 55.0, lp=0.7), 0.0, 0.9)
    add_into(out, sine_sweep(150, 90, 0.28, 20.0), 0.0, 0.8)
    add_into(out, metallic_partials([520, 840], 0.25, 22.0), 0.0, 0.3)
    return out


def gen_track():
    dur = 0.8
    out = silence(dur)
    for k in range(9):
        add_into(out, noise_burst(0.05, 35.0, lp=0.35), k * 0.075 + random.uniform(0, 0.03), 0.5)
        add_into(out, metallic_partials([300 + random.uniform(0, 300)], 0.12, 30.0), k * 0.075, 0.25)
    return out


def gen_dirt():
    dur = 0.6
    out = silence(dur)
    add_into(out, noise_burst(0.4, 9.0, lp=0.12), 0.0, 1.0)
    add_into(out, noise_burst(0.1, 30.0, lp=0.4), 0.0, 0.5)
    return out


def gen_fire_loop():
    dur = 2.8
    out = silence(dur)
    n = int(SR * dur)
    y = 0.0
    for i in range(n):
        t = i / SR
        x = random.uniform(-1, 1)
        y += 0.06 * (x - y)
        wob = 0.7 + 0.3 * math.sin(2 * math.pi * 0.7 * t)
        out[i] = y * 1.6 * wob
    for k in range(26):
        add_into(out, noise_burst(0.03, 60.0, lp=0.8), random.uniform(0, dur - 0.1), random.uniform(0.2, 0.6))
    return loop_fade(out, 0.3)


def gen_engine_loop():
    dur = 2.0
    out = silence(dur)
    n = int(SR * dur)
    ph1 = ph2 = ph3 = 0.0
    y = 0.0
    for i in range(n):
        t = i / SR
        wob = 1.0 + 0.02 * math.sin(2 * math.pi * 1.3 * t) + 0.012 * math.sin(2 * math.pi * 4.1 * t)
        ph1 += 2 * math.pi * 52.0 * wob / SR
        ph2 += 2 * math.pi * 104.5 * wob / SR
        ph3 += 2 * math.pi * 157.0 * wob / SR
        v = (
            0.55 * math.sin(ph1)
            + 0.30 * math.sin(ph2)
            + 0.16 * math.sin(ph3)
            + 0.22 * (0.5 * math.sin(ph1) + 0.5 * max(-0.6, min(0.6, math.sin(ph1 * 0.5))))
        )
        x = random.uniform(-1, 1)
        y += 0.09 * (x - y)
        out[i] = v * 0.8 + y * 0.55
    return loop_fade(out, 0.25)


def gen_ui_click():
    dur = 0.09
    out = silence(dur)
    add_into(out, sine_sweep(1400, 900, 0.05, 60.0), 0.0, 0.7)
    add_into(out, noise_burst(0.02, 120.0, lp=0.9), 0.0, 0.5)
    return out


GEN = {
    "shot": gen_shot,
    "explosion": gen_explosion,
    "ammo_det": gen_ammo_det,
    "ricochet": gen_ricochet,
    "pen": gen_pen,
    "clank": gen_clank,
    "track": gen_track,
    "dirt": gen_dirt,
    "fire_loop": gen_fire_loop,
    "engine_loop": gen_engine_loop,
    "ui_click": gen_ui_click,
}


if __name__ == "__main__":
    for name, fn in GEN.items():
        write_wav(name, fn())
