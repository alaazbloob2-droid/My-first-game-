#!/usr/bin/env python3
"""Generates synthesized WAV assets for FRONTLINES (CC0, generated in-repo)."""
import numpy as np, wave, os, struct

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1944)

def t(d): return np.arange(int(SR * d)) / SR

def env(n, a, r, hold=1.0):
    e = np.ones(n) * hold
    an = max(1, int(a * SR)); rn = max(1, int(r * SR))
    e[:an] *= np.linspace(0, 1, an)
    e[-rn:] *= np.linspace(1, 0, rn) ** 1.5
    return e

def lowpass(x, alpha):
    y = np.empty_like(x); acc = 0.0
    for i in range(len(x)):
        acc += alpha * (x[i] - acc); y[i] = acc
    return y

def lowpass_fast(x, cutoff):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    H = 1.0 / (1.0 + (f / max(20.0, cutoff)) ** 2)
    return np.fft.irfft(X * H, len(x))

def highpass_fast(x, cutoff):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    H = (f / max(20.0, cutoff)) ** 2 / (1.0 + (f / max(20.0, cutoff)) ** 2)
    return np.fft.irfft(X * H, len(x))

def sweep(f0, f1, d, shape="exp"):
    tt = t(d)
    if shape == "exp":
        fr = f0 * (f1 / f0) ** (tt / d)
    else:
        fr = np.linspace(f0, f1, len(tt))
    ph = 2 * np.pi * np.cumsum(fr) / SR
    return np.sin(ph)

def noise(d): return rng.standard_normal(int(SR * d))

def normalize(x, peak=0.85):
    m = np.max(np.abs(x)) or 1.0
    return (x / m * peak).astype(np.float32)

def save(name, x, stereo=False):
    x = normalize(np.asarray(x, dtype=np.float64))
    path = os.path.join(OUT, name)
    if stereo:
        data = (x.T * 32767).astype(np.int16).T
        with wave.open(path, "w") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes(data.reshape(-1).tobytes() if data.ndim == 1 else data.flatten().tobytes())
    else:
        with wave.open(path, "w") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((x * 32767).astype(np.int16).tobytes())
    print("wrote", name, f"{os.path.getsize(path)/1e6:.1f}MB")

# ---------------- tank cannon ----------------
def tank_cannon():
    d = 2.2; n = int(SR * d)
    body = lowpass_fast(noise(d), 300) * np.exp(-t(d) * 3.2)
    crack = highpass_fast(noise(d), 1800) * np.exp(-t(d) * 22)
    sub = sweep(70, 28, d) * np.exp(-t(d) * 2.6)
    tail = lowpass_fast(noise(d), 900) * np.exp(-t(d) * 1.6) * 0.4
    mech = highpass_fast(noise(0.08), 3000) * env(int(0.08 * SR), 0.001, 0.06) * 0.5
    x = np.zeros(n); x[: len(body)] += body * 1.0; x[: len(crack)] += crack * 0.7
    x[: len(sub)] += sub * 1.1; x[: len(tail)] += tail
    x[: len(mech)] += mech
    save("tank_cannon.wav", x)

# ---------------- artillery distant + incoming ----------------
def artillery():
    d = 3.0
    boom = lowpass_fast(noise(d), 180) * np.exp(-t(d) * 1.4)
    rum = sweep(45, 22, d) * np.exp(-t(d) * 1.1)
    x = boom * 1.0 + rum * 0.8
    save("artillery_fire.wav", x)
    d2 = 3.4; tt = t(d2)
    whistle = sweep(1900, 320, d2) * env(len(tt), 0.4, 0.15)
    det = int(d2 * SR)
    bang = lowpass_fast(np.concatenate([noise(1.2), np.zeros(det - int(1.2 * SR))]), 400) * np.exp(-t(d2) * 2.8)
    x2 = np.zeros(det); x2 += whistle * 0.8; x2[: len(bang)] += bang * 1.2
    save("artillery_incoming.wav", x2)

# ---------------- helicopter rotor loop ----------------
def helicopter():
    d = 2.0; n = int(SR * d); tt = t(d)
    blade = 13.0
    ph = np.sin(2 * np.pi * blade * tt) ** 8
    thump = lowpass_fast(ph, 200) * 1.2
    turb = lowpass_fast(noise(d), 500) * (0.35 + 0.2 * np.sin(2 * np.pi * 2.2 * tt))
    whine = np.sin(2 * np.pi * 210 * tt) * 0.06 + np.sin(2 * np.pi * 331 * tt) * 0.04
    x = (thump + turb * 0.7 + whine) * env(n, 0.05, 0.05)
    save("helicopter_loop.wav", x[: n - SR // 50])

# ---------------- jet flyby ----------------
def jet_flyby():
    d = 6.0; n = int(SR * d); tt = t(d)
    dop = 60 + 480 * np.exp(-((tt - 2.6) ** 2) / 1.2)
    roarness = np.exp(-((tt - 2.6) ** 2) / 1.4)
    X = np.fft.rfft(noise(d))
    f = np.fft.rfftfreq(n, 1 / SR)
    H = np.exp(-f / 1400.0) * (1 + roarness[: len(f)] * 2)
    x = np.fft.irfft(X * H, n) * (0.25 + roarness)
    x += np.sin(2 * np.pi * np.cumsum(dop) / SR) * 0.08 * (0.2 + roarness)
    save("jet_flyby.wav", x * env(n, 0.5, 1.5))

# ---------------- ricochet / impacts / casing ----------------
def impacts():
    d = 0.5; n = int(SR * d)
    ping = sweep(4200, 900, d) * np.exp(-t(d) * 14)
    x = ping * 0.8 + highpass_fast(noise(d), 2500) * np.exp(-t(d) * 30) * 0.4
    save("ricochet.wav", x)
    con = lowpass_fast(noise(d), 900) * np.exp(-t(d) * 18)
    save("impact_concrete.wav", con + highpass_fast(noise(d), 1200) * np.exp(-t(d) * 40) * 0.5)
    met = (sweep(2400, 1400, d) * np.exp(-t(d) * 12) + lowpass_fast(noise(d), 2000) * np.exp(-t(d) * 25) * 0.6)
    save("impact_metal.wav", met)
    fl = lowpass_fast(noise(d), 500) * np.exp(-t(d) * 26) * 0.7 + lowpass_fast(noise(d), 150) * np.exp(-t(d) * 10) * 0.5
    save("impact_flesh.wav", fl)
    tink = sweep(6000, 4200, 0.25) * np.exp(-t(0.25) * 20) * 0.5
    save("casing.wav", tink)
    save("dry_fire.wav", highpass_fast(noise(0.05), 2000) * env(int(0.05 * SR), 0.0005, 0.04))
    save("hit_armor.wav", (sweep(700, 350, 0.4) * np.exp(-t(0.4) * 10) + highpass_fast(noise(0.4), 1600) * np.exp(-t(0.4) * 24) * 0.5))

# ---------------- radio / UI ----------------
def radio_ui():
    d = 2.0
    stat = highpass_fast(noise(d), 1500) * (0.4 + 0.3 * rng.random(int(SR * d)))
    garble = lowpass_fast(noise(d), 700) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 3.2 * t(d))))
    voice = lowpass_fast(garble, 1800) * env(int(SR * d), 0.1, 0.1)
    x = stat * 0.35 + np.abs(voice) * 0.6
    save("radio_chatter.wav", x)
    save("radio_beep.wav", np.sin(2 * np.pi * 880 * t(0.12)) * env(int(0.12 * SR), 0.005, 0.05))
    ring = np.sin(2 * np.pi * 660 * t(0.4)) * env(int(0.4 * SR), 0.01, 0.1) * (0.6 + 0.4 * np.sin(2 * np.pi * 14 * t(0.4)))
    save("radio_ring.wav", ring)
    save("ui_click.wav", highpass_fast(noise(0.04), 3000) * env(int(0.04 * SR), 0.001, 0.03) * 0.7 + np.sin(2 * np.pi * 1500 * t(0.04)) * env(int(0.04 * SR), 0.001, 0.03) * 0.3)
    save("ui_open.wav", sweep(400, 900, 0.18) * env(int(0.18 * SR), 0.01, 0.1) * 0.5)
    save("ui_close.wav", sweep(900, 400, 0.18) * env(int(0.18 * SR), 0.01, 0.1) * 0.5)
    save("checkpoint.wav", (np.sin(2 * np.pi * 523 * t(0.5)) + np.sin(2 * np.pi * 784 * t(0.5)) * 0.7 + np.sin(2 * np.pi * 1046 * t(0.5)) * 0.4) * env(int(0.5 * SR), 0.02, 0.4))
    save("coin.wav", (np.sin(2 * np.pi * 1245 * t(0.25)) + np.sin(2 * np.pi * 1660 * t(0.25)) * 0.6) * env(int(0.25 * SR), 0.005, 0.2))
    save("deny.wav", (np.sin(2 * np.pi * 220 * t(0.2)) + np.sin(2 * np.pi * 207 * t(0.2)) * 0.8) * env(int(0.2 * SR), 0.005, 0.15))

# ---------------- building ----------------
def building():
    d = 0.8
    thunk = lowpass_fast(noise(d), 350) * np.exp(-t(d) * 8) + sweep(120, 60, d) * np.exp(-t(d) * 9) * 0.7
    save("build_place.wav", thunk)
    d2 = 1.6
    crumble = np.zeros(int(SR * d2))
    for _ in range(26):
        st = rng.integers(0, int(SR * (d2 - 0.2)))
        seg = lowpass_fast(noise(0.12), rng.integers(300, 1500)) * np.exp(-t(0.12) * 20) * rng.uniform(0.2, 0.6)
        crumble[st: st + len(seg)] += seg
    save("build_demolish.wav", crumble + lowpass_fast(noise(d2), 250) * env(int(SR * d2), 0.05, 0.8) * 0.8)

# ---------------- player / vitals ----------------
def vitals():
    d = 4.0
    beat = np.zeros(int(SR * d))
    for st in np.arange(0, d - 0.4, 60 / 74.0):
        st = int(st * SR)
        th = sweep(58, 40, 0.18) * env(int(0.18 * SR), 0.005, 0.12)
        beat[st: st + len(th)] += th
        th2 = sweep(50, 36, 0.14) * env(int(0.14 * SR), 0.005, 0.1) * 0.7
        b2 = st + int(0.19 * SR)
        if b2 + len(th2) < len(beat): beat[b2: b2 + len(th2)] += th2
    save("heartbeat.wav", beat[: int(SR * d) - 100])
    save("hurt.wav", lowpass_fast(noise(0.5), 600) * env(int(0.5 * SR), 0.004, 0.4) + sweep(160, 70, 0.5) * env(int(0.5 * SR), 0.004, 0.35) * 0.8)
    save("heal.wav", (sweep(300, 600, 0.6) + sweep(450, 900, 0.6) * 0.5) * env(int(0.6 * SR), 0.05, 0.4) * 0.4)
    save("downed.wav", sweep(300, 90, 1.2) * env(int(1.2 * SR), 0.01, 0.9) * 0.7)

# ---------------- ambience ----------------
def ambience():
    d = 12.0; n = int(SR * d); tt = t(d)
    X = np.fft.rfft(noise(d)); f = np.fft.rfftfreq(n, 1 / SR)
    H = 1.0 / (1.0 + (f / 420.0) ** 2)
    wind = np.fft.irfft(X * H, n) * (0.8 + 0.25 * np.sin(2 * np.pi * 0.07 * tt) + 0.15 * np.sin(2 * np.pi * 0.13 * tt + 1.0))
    save("wind_loop.wav", wind[: n - SR])
    d2 = 16.0; n2 = int(SR * d2); tt2 = t(d2)
    far = np.zeros(n2)
    for _ in range(22):
        st = rng.integers(0, n2 - SR)
        L = rng.uniform(0.05, 0.5)
        g = lowpass_fast(noise(L), rng.integers(150, 700)) * np.exp(-t(L) * rng.uniform(4, 12)) * rng.uniform(0.05, 0.22)
        far[st: st + len(g)] += g
    X2 = np.fft.rfft(far); f2 = np.fft.rfftfreq(n2, 1 / SR)
    far = np.fft.irfft(X2 * (1.0 / (1.0 + (f2 / 800.0) ** 2)), n2)
    save("battle_ambience.wav", far[: n2 - SR])

# ---------------- screams (stylized, distant) ----------------
def scream(name, f0, d):
    tt = t(d)
    vib = 1 + 0.05 * np.sin(2 * np.pi * 5.5 * tt)
    fr = f0 * vib * (1 + 0.9 * tt / d)
    ph = 2 * np.pi * np.cumsum(fr) / SR
    x = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph)
    x += lowpass_fast(noise(d), 1800) * 0.4
    x *= env(len(tt), 0.05, d * 0.4)
    save(name, lowpass_fast(x, 2400) * 0.8)

# ---------------- music ----------------
def music(name, bpm, bars, mood):
    spb = 60.0 / bpm
    total = bars * 4 * spb
    n = int(SR * total)
    x = np.zeros(n)
    def add(sig, at):
        i = int(at * SR)
        e = min(n, i + len(sig))
        if i < n: x[i:e] += sig[: e - i]
    kick = sweep(120, 38, 0.28) * env(int(0.28 * SR), 0.002, 0.24)
    hat = highpass_fast(noise(0.07), 6000) * env(int(0.07 * SR), 0.001, 0.06) * 0.25
    snare = lowpass_fast(noise(0.16), 3500) * env(int(0.16 * SR), 0.001, 0.13) * 0.5
    def saw(f, d):
        tt = t(d)
        return 2 * ((f * tt) % 1.0) - 1.0
    root = [55, 55, 62, 58] if mood == "action" else [41, 41, 46, 43]
    for bar in range(bars):
        bt = bar * 4 * spb; r = root[bar % 4]
        for b in range(4):
            add(kick, bt + b * spb)
            add(snare, bt + (b + 0.5) * spb)
            add(hat, bt + b * spb + spb * 0.25); add(hat, bt + b * spb + spb * 0.75)
        bass_d = spb * 4
        bs = saw(r, bass_d) * 0.5 + saw(r * 1.005, bass_d) * 0.5
        bs = lowpass_fast(bs, 260) * env(int(bass_d * SR), 0.01, 0.2) * 0.5
        add(bs, bt)
        for step in range(8):
            note = r * (2 ** (([0, 0, 7, 0, 10, 0, 7, 12][step]) / 12.0)) * 4
            if mood == "action" or step % 2 == 0:
                ost = (saw(note, spb * 0.5) * 0.3 + saw(note * 1.007, spb * 0.5) * 0.3)
                ost = lowpass_fast(ost, 2200 if mood == "action" else 900)
                ost *= env(int(spb * 0.5 * SR), 0.02, spb * 0.3) * (0.28 if mood == "action" else 0.16)
                add(ost, bt + step * spb * 0.5)
        if mood != "calm":
            stab_f = r * 4
            stab = (saw(stab_f, spb) * 0.2 + saw(stab_f * 1.26, spb) * 0.16 + saw(stab_f * 1.5, spb) * 0.12)
            stab = lowpass_fast(stab, 3000) * env(int(spb * SR), 0.03, spb * 0.7)
            add(stab, bt + spb * 2)
    x = x[: n - int(SR * 0.01)]
    if len(x) % 2: x = x[:-1]
    save(name, x)

# ---------------- run all ----------------
tank_cannon(); artillery(); helicopter(); jet_flyby(); impacts(); radio_ui(); building(); vitals(); ambience()
scream("scream_1.wav", 220, 1.1); scream("scream_2.wav", 300, 0.9); scream("scream_3.wav", 180, 1.3)
music("music_action.wav", 128, 16, "action")
music("music_calm.wav", 84, 12, "calm")
music("music_tense.wav", 100, 14, "action")
print("ALL DONE")
