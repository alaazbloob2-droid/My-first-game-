#!/usr/bin/env python3
"""Bakes the full soundtrack + SFX set for Low-Poly Warfare as
44.1 kHz stereo 16-bit WAVs into assets/audio/.
Run from the repo root:  python3 tools/gen_audio.py
"""
import os
import wave
import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(20240)


def t_axis(sec):
    return np.arange(int(sec * RATE), dtype=np.float64) / RATE


def colored_noise(sec, alpha=1.0, seed=0):
    """1/f^alpha noise via FFT shaping."""
    n = int(sec * RATE)
    r = np.random.default_rng(seed)
    white = r.standard_normal(n)
    spec = np.fft.rfft(white)
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    f[0] = f[1]
    spec = spec * (1.0 / np.maximum(f, 20.0) ** (alpha / 2.0))
    out = np.fft.irfft(spec, n)
    m = np.max(np.abs(out)) + 1e-9
    return (out / m).astype(np.float32)


def lowpass(x, cutoff):
    n = len(x)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    spec = spec / (1.0 + (f / max(cutoff, 1.0)) ** 4)
    return np.fft.irfft(spec, n).astype(np.float32)


def highpass(x, cutoff):
    n = len(x)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    spec = spec * (1.0 - 1.0 / (1.0 + (f / max(cutoff, 1.0)) ** 4))
    return np.fft.irfft(spec, n).astype(np.float32)


def env_ad(n, attack, decay_pow):
    t = np.linspace(0, 1, n)
    a = np.clip(t / max(attack, 1e-5), 0, 1)
    d = (1 - t) ** decay_pow
    return (a * d).astype(np.float32)


def sweep(f0, f1, sec, curve=1.0):
    t = t_axis(sec)
    k = (t / t[-1]) ** curve
    f = f0 + (f1 - f0) * k
    ph = 2 * np.pi * np.cumsum(f) / RATE
    return np.sin(ph)


def softclip(x, drive=1.4):
    return np.tanh(x * drive) / np.tanh(drive)


def stereoize(mono, width=0.25, seed=0):
    r = np.random.default_rng(seed)
    d = int(RATE * (0.0004 + 0.0008 * r.random()))
    right = np.concatenate([np.zeros(d, dtype=np.float32), mono[:-d]]) \
        if d > 0 else mono.copy()
    amb = colored_noise(len(mono) / RATE, 0.5, seed + 7) * width * 0.15
    left = mono * (1 - width * 0.3) + amb
    right = right * (1 - width * 0.3) - amb
    return np.stack([left, right], axis=1)


def write_wav(name, stereo, gain=1.0):
    os.makedirs(OUT, exist_ok=True)
    data = np.clip(stereo * gain, -1, 1)
    pcm = (data * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())
    print("wrote", name, "%.1fs" % (len(pcm) / RATE / 2))


# ------------------------------------------------------------------ guns
def gunshot(kind, distant=False):
    secs = 0.9 if not distant else 0.7
    n = int(secs * RATE)
    out = np.zeros(n, dtype=np.float32)
    cfg = {
        0: (6500, 2.0, 330, 85, 1.5),   # ar
        1: (8200, 2.3, 460, 120, 1.7),  # smg
        2: (4600, 1.4, 210, 52, 1.1),   # shotgun
        3: (7800, 1.2, 150, 40, 0.9),   # sniper
        4: (5600, 1.8, 250, 66, 1.4),   # lmg
        5: (7200, 2.5, 400, 105, 1.8),  # pistol
    }[kind]
    crack_f, crack_dec, body_f0, body_f1, body_dec = cfg
    if distant:
        crack = colored_noise(0.35, 1.2, 100 + kind) * env_ad(int(0.35 * RATE), 0.02, 3.5) * 0.5
        thump = sweep(95, 34, 0.30, 0.7) * env_ad(int(0.30 * RATE), 0.004, 2.2) * 0.9
        tail = colored_noise(0.6, 2.2, 300 + kind) * env_ad(int(0.6 * RATE), 0.05, 2.0) * 0.30
        for s in (crack, thump, tail):
            out[:len(s)] += s[:n]
        out = lowpass(out, 2600)
        out[:int(0.01 * RATE)] *= np.linspace(0.2, 1, int(0.01 * RATE))
        return stereoize(softclip(out, 1.2), 0.35, kind)
    crack = colored_noise(0.10, 0.8, 100 + kind) * env_ad(int(0.10 * RATE), 0.0015, crack_dec)
    body = sweep(body_f0, body_f1, 0.16, 0.5) * env_ad(int(0.16 * RATE), 0.001, body_dec)
    mech = highpass(colored_noise(0.03, 0.2, 400 + kind), 5000) * env_ad(int(0.03 * RATE), 0.0005, 3.0) * 0.8
    tail = colored_noise(0.75, 2.0, 200 + kind) * env_ad(int(0.75 * RATE), 0.03, 2.4) * 0.35
    sub = sweep(120, 45, 0.20, 0.6) * env_ad(int(0.20 * RATE), 0.001, 2.0) * 0.7
    for s in (crack, body * 1.3, mech, tail, sub):
        out[:len(s)] += s[:n]
    out = softclip(out, 1.6)
    return stereoize(out, 0.3, kind + 50)


def ricochet(idx):
    secs = 0.55
    t = t_axis(secs)
    f = 2800 * (0.12 + 2.4 * (1 - (t / t[-1]) ** 0.5)) * (1 + 0.06 * np.sin(2 * np.pi * 55 * t + idx))
    ph = 2 * np.pi * np.cumsum(f) / RATE
    whine = (np.sin(ph) * 0.55 + np.sin(ph * 0.5) * 0.2) * (1 - t / t[-1]) ** 1.4
    air = colored_noise(secs, 1.6, 410 + idx) * (1 - t / t[-1]) ** 2.0 * 0.35
    out = softclip(whine + air, 1.2)
    return stereoize(out, 0.6, 420 + idx)


def explosion(idx):
    secs = 3.2
    n = int(secs * RATE)
    boom = sweep(120, 22, 1.6, 0.4) * env_ad(int(1.6 * RATE), 0.004, 1.1)
    crack = colored_noise(0.5, 0.7, 500 + idx) * env_ad(int(0.5 * RATE), 0.001, 2.6)
    rumble = colored_noise(secs, 2.4, 520 + idx) * env_ad(n, 0.01, 1.3)
    debris = colored_noise(secs, 1.4, 560 + idx) * env_ad(n, 0.15, 1.6) * 0.4
    r = np.random.default_rng(700 + idx)
    debris *= (r.random(n) > 0.995).astype(np.float32) * 8 + 0.25
    def _pad(x):
        y = np.zeros(n, dtype=np.float32)
        y[:min(len(x), n)] += x[:n]
        return y
    out = softclip(_pad(boom) * 1.5 + _pad(crack) * 1.2 + rumble * 1.3 + _pad(debris), 1.5)
    return stereoize(out, 0.45, 600 + idx)


def ui_tone(f0, f1, sec, kind="sin", gain=0.5):
    t = t_axis(sec)
    ph = 2 * np.pi * (f0 * t + (f1 - f0) * t * t / (2 * t[-1]))
    s = np.sin(ph)
    if kind == "square":
        s = np.sign(s) * 0.3 + s * 0.5
    e = env_ad(len(s), 0.004, 2.2)
    return stereoize((s * e).astype(np.float32), 0.15, int(f0) % 97) * gain


def reload_seq():
    secs = 1.05
    n = int(secs * RATE)
    out = np.zeros(n, dtype=np.float32)
    for at, dur, cut, seed, g in [(0.06, 0.05, 4200, 81, 1.3), (0.44, 0.07, 3400, 82, 1.2), (0.80, 0.05, 5400, 83, 1.4)]:
        c = colored_noise(dur, 0.5, seed) * env_ad(int(dur * RATE), 0.001, 3.5) * g
        i = int(at * RATE)
        out[i:i + len(c)] += c[:n - i]
    return stereoize(softclip(out, 1.3), 0.2, 85)


def footstep(run, idx):
    secs = 0.16 if run else 0.13
    body = colored_noise(secs, 1.8, 610 + idx + (10 if run else 0))
    heel = sweep(150 if run else 120, 55, secs * 0.6, 0.8) * env_ad(int(secs * 0.6 * RATE), 0.001, 2.5) * 0.5
    e = env_ad(len(body), 0.001, 3.0 if run else 3.6)
    out = (body * e + np.pad(heel, (0, max(0, len(body) - len(heel))))[:len(body)]) * (1.25 if run else 0.85)
    return stereoize(out.astype(np.float32), 0.3, 620 + idx)


def hurt_sound():
    secs = 0.30
    grunt = lowpass(colored_noise(secs, 1.2, 91), 900) * env_ad(int(secs * RATE), 0.01, 1.8) * 1.2
    thud = sweep(180, 70, 0.15, 0.8) * env_ad(int(0.15 * RATE), 0.001, 2.2) * 0.8
    out = grunt.copy()
    out[:len(thud)] += thud
    return stereoize(softclip(out, 1.4), 0.3, 92)


def die_sound():
    secs = 1.0
    n = int(secs * RATE)
    body = sweep(220, 50, secs, 0.7) * env_ad(n, 0.01, 1.4) * 0.8
    ring = np.sin(2 * np.pi * 3200 * t_axis(secs)) * env_ad(n, 0.005, 3.5) * 0.12
    rumble = colored_noise(secs, 2.2, 93) * env_ad(n, 0.02, 1.6) * 0.7
    out = softclip(body + ring + rumble, 1.4)
    return stereoize(out, 0.4, 94)


def hitmarker(hs):
    secs = 0.14
    n = int(secs * RATE)
    f1, f2 = (2900, 4300) if hs else (2100, 2700)
    a = np.sin(2 * np.pi * f1 * t_axis(0.05)) * env_ad(int(0.05 * RATE), 0.001, 2.5)
    b = np.sin(2 * np.pi * f2 * t_axis(0.07)) * env_ad(int(0.07 * RATE), 0.001, 2.5)
    out = np.zeros(n, dtype=np.float32)
    out[:len(a)] += a * 0.6
    i = int(0.035 * RATE)
    out[i:i + len(b)] += b[:n - i] * 0.55
    return stereoize(out, 0.2, 95 + int(hs))


def kill_confirm():
    secs = 0.35
    n = int(secs * RATE)
    a = sweep(480, 660, 0.12, 1.0) * env_ad(int(0.12 * RATE), 0.004, 1.8) * 0.7
    b = sweep(760, 980, 0.20, 1.0) * env_ad(int(0.20 * RATE), 0.004, 1.8) * 0.7
    out = np.zeros(n, dtype=np.float32)
    out[:len(a)] += a
    i = int(0.10 * RATE)
    out[i:i + len(b)] += b[:n - i]
    return stereoize(softclip(out, 1.3), 0.25, 97)


def bounce():
    secs = 0.10
    n = int(secs * RATE)
    tick = np.sin(2 * np.pi * 1450 * t_axis(0.045)) * env_ad(int(0.045 * RATE), 0.0005, 3.5) * 0.8
    click = highpass(colored_noise(0.03, 0.3, 98), 3800) * env_ad(int(0.03 * RATE), 0.0005, 4.0) * 0.5
    out = np.zeros(n, dtype=np.float32)
    out[:len(tick)] += tick
    out[:len(click)] += click[:n]
    return stereoize(out, 0.2, 99)


def pin_sound():
    secs = 0.28
    n = int(secs * RATE)
    a = np.sin(2 * np.pi * 3300 * t_axis(0.06)) * env_ad(int(0.06 * RATE), 0.001, 2.8) * 0.5
    b = colored_noise(0.08, 0.6, 100) * env_ad(int(0.08 * RATE), 0.002, 3.5) * 0.7
    out = np.zeros(n, dtype=np.float32)
    out[:len(a)] += a
    i = int(0.09 * RATE)
    out[i:i + len(b)] += b[:n - i]
    return stereoize(out, 0.2, 101)


def knife_sound():
    secs = 0.24
    swish = colored_noise(secs, 1.0, 102) * env_ad(int(secs * RATE), 0.02, 2.4)
    swish = highpass(swish, 2400) * 1.3
    thunk = sweep(900, 280, 0.12, 0.8) * env_ad(int(0.12 * RATE), 0.001, 2.8) * 0.5
    out = np.zeros(int(secs * RATE), dtype=np.float32)
    out[:len(swish)] += swish
    i = int(0.03 * RATE)
    out[i:i + len(thunk)] += thunk[:len(out) - i]
    return stereoize(softclip(out, 1.2), 0.3, 103)


def streak_ready():
    secs = 0.55
    n = int(secs * RATE)
    a = np.sin(2 * np.pi * 660 * t_axis(0.12)) * env_ad(int(0.12 * RATE), 0.006, 2.0) * 0.6
    b = np.sin(2 * np.pi * 990 * t_axis(0.16)) * env_ad(int(0.16 * RATE), 0.006, 2.0) * 0.6
    c = np.sin(2 * np.pi * 1320 * t_axis(0.22)) * env_ad(int(0.22 * RATE), 0.006, 2.0) * 0.6
    out = np.zeros(n, dtype=np.float32)
    for s, at in ((a, 0.0), (b, 0.12), (c, 0.24)):
        i = int(at * RATE)
        out[i:i + len(s)] += s[:n - i]
    return stereoize(out, 0.3, 104)


def uav_ping():
    secs = 0.7
    n = int(secs * RATE)
    out = np.zeros(n, dtype=np.float32)
    for r in range(3):
        f = sweep(2300, 1900, 0.09, 1.0) * env_ad(int(0.09 * RATE), 0.004, 2.2) * 0.5
        i = int(r * 0.18 * RATE)
        out[i:i + len(f)] += f[:n - i]
    return stereoize(out, 0.35, 105)


def flag_sound():
    secs = 0.55
    n = int(secs * RATE)
    a = sweep(500, 640, 0.25, 1.0) * env_ad(int(0.25 * RATE), 0.01, 1.6) * 0.55
    b = sweep(760, 950, 0.28, 1.0) * env_ad(int(0.28 * RATE), 0.01, 1.6) * 0.55
    out = np.zeros(n, dtype=np.float32)
    out[:len(a)] += a
    i = int(0.05 * RATE)
    out[i:i + len(b)] += b[:n - i]
    return stereoize(out, 0.3, 106)


# ------------------------------------------------------------------ loops
def _drone_track(secs, chord, seed, kick_beat, rumble_every, character):
    n = int(secs * RATE)
    t = t_axis(secs)
    r = np.random.default_rng(seed)
    out = np.zeros(n, dtype=np.float32)
    for ci, f in enumerate(chord):
        det = 1.0 + 0.0025 * np.sin(t * (0.11 + 0.031 * ci) + ci * 2.1)
        ph = 2 * np.pi * np.cumsum(f * det) / RATE
        amp = 0.16 if ci < 2 else 0.085
        lfo = 0.75 + 0.25 * np.sin(t * (0.05 + 0.017 * ci) + ci)
        out += np.sin(ph) * amp * lfo
        out += np.sin(ph * 0.5) * amp * 0.35
        if character == "combat":
            saw = ((ph / np.pi) % 2.0 - 1.0) * 0.05
            out += lowpass(saw, 800)
    if kick_beat > 0:
        beat_t = t % kick_beat
        kick = np.exp(-beat_t * 7.0) * np.sin(2 * np.pi * 52 * beat_t) * 0.42
        out += kick
        tick_i = (r.random(n) > 0.9992).astype(np.float32)
        hat = highpass(colored_noise(secs, 0.2, seed + 3), 7000) * tick_i * 0.5
        hat *= (np.sin(2 * np.pi * t / kick_beat) > 0).astype(np.float32) * 0.6 + 0.4
        out += hat * (0.12 if character != "menu" else 0.05)
    for k in range(int(secs / rumble_every)):
        at = int((k + 0.5) * rumble_every * RATE + r.uniform(-1, 1) * RATE)
        dur = int(1.4 * RATE)
        boom = sweep(48, 22, 1.4, 0.5) * env_ad(dur, 0.05, 1.6) * 0.5
        i = max(0, min(at, n - dur))
        out[i:i + dur] += boom[:max(0, min(dur, n - i))]
    wind = colored_noise(secs, 1.1, seed + 5) * (0.05 + 0.03 * np.sin(t * 0.13 + 1.0))
    out += wind
    out = softclip(out, 1.25)
    return out


def fade_loop_seam(stereo, sec=1.0):
    f = int(sec * RATE)
    n = len(stereo)
    ramp = np.linspace(0, 1, f)[:, None]
    stereo[:f] = stereo[:f] * ramp + stereo[n - f:] * (1 - ramp)
    return stereo[:n - f]


if __name__ == "__main__":
    for k in range(6):
        write_wav("shot_%d" % k, gunshot(k))
        write_wav("shot_far_%d" % k, gunshot(k, True))
    for i in range(3):
        write_wav("ricochet_%d" % i, ricochet(i))
        write_wav("step_%d" % i, footstep(False, i))
        write_wav("step_run_%d" % i, footstep(True, i))
    for i in range(2):
        write_wav("boom_%d" % i, explosion(i))
    write_wav("hit", hitmarker(False))
    write_wav("headshot", hitmarker(True))
    write_wav("kill", kill_confirm())
    write_wav("die", die_sound())
    write_wav("hurt", hurt_sound())
    write_wav("reload", reload_seq())
    write_wav("bounce", bounce())
    write_wav("pin", pin_sound())
    write_wav("knife", knife_sound())
    write_wav("streak", streak_ready())
    write_wav("uav", uav_ping())
    write_wav("flag", flag_sound())
    write_wav("click", ui_tone(1900, 1500, 0.05, gain=0.55))
    write_wav("open", ui_tone(900, 1400, 0.09, gain=0.5))
    write_wav("back", ui_tone(1400, 800, 0.09, gain=0.5))
    # ambience loops (30 s each, seamless)
    for name, chord, beat, every, ch in [
        ("amb", [55.0, 82.4, 110.0], 0, 11.0, "calm"),
        ("amb_industrial", [49.0, 73.4, 98.0], 0, 9.0, "combat"),
        ("amb_rubble", [58.3, 87.3, 116.5], 0, 7.5, "combat"),
    ]:
        m = _drone_track(30.0, chord, 910 + len(name), beat, every, ch)
        st = fade_loop_seam(stereoize(m, 0.4, len(name)))
        write_wav(name, st, 0.85)
    # menu music: two 100 s themes, seamless loop
    for idx, (chord, beat, ch) in enumerate([
        ([55.0, 82.4, 110.0, 164.8], 2.0, "menu"),
        ([61.7, 92.5, 123.5, 185.0], 1.6, "combat"),
    ]):
        m = _drone_track(100.0, chord, 930 + idx, beat, 16.0, ch)
        st = fade_loop_seam(stereoize(m, 0.35, 940 + idx))
        write_wav("music_%d" % idx, st, 0.9)
    print("done ->", os.path.abspath(OUT))
