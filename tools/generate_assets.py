import os
import wave

import numpy as np
from PIL import Image, ImageDraw

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX_DIR = os.path.join(ROOT, "assets", "textures")
AUD_DIR = os.path.join(ROOT, "assets", "audio")
os.makedirs(TEX_DIR, exist_ok=True)
os.makedirs(AUD_DIR, exist_ok=True)

NOTE_OFFSETS = {
    "C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5,
    "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11,
}


def midi(name):
    pitch = name[:-1]
    octave = int(name[-1])
    return 12 * (octave + 1) + NOTE_OFFSETS[pitch]


def freq(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def chord_freqs(root_name, shape, octave):
    base = midi(root_name + "3") + octave
    return [freq(base + s) for s in shape]


def place(buf_l, buf_r, snd, pos, gain_l, gain_r):
    end = min(len(buf_l), pos + len(snd))
    if end <= pos:
        return
    seg = snd[: end - pos]
    buf_l[pos:end] += seg * gain_l
    buf_r[pos:end] += seg * gain_r


def pluck(f, dur, bright=0.82, decay=1.0):
    n_samples = int(dur * SR)
    t = np.arange(n_samples) / SR
    partials = np.arange(1, 26)
    fn = f * partials * (1.0 + 0.0004 * partials * partials)
    keep = fn < 9500.0
    fn = fn[keep]
    partials = partials[keep]
    amps = (bright ** partials.astype(float)) / partials ** 1.25
    amps[0] = 1.0
    env = np.exp(-t * (1.6 + f * 0.006) * decay)
    wave_form = np.sin(2.0 * np.pi * np.outer(t, fn)) @ amps
    return wave_form * env


def pad_tone(f, dur):
    n_samples = int(dur * SR)
    t = np.arange(n_samples) / SR
    out = np.zeros(n_samples)
    for n in range(1, 7):
        out += np.sin(2.0 * np.pi * f * n * t + np.sin(2.0 * np.pi * 0.17 * n * t) * 0.9) / (n * n)
    attack = max(1, int(0.28 * n_samples))
    release = max(1, int(0.38 * n_samples))
    env = np.ones(n_samples)
    env[:attack] = np.linspace(0.0, 1.0, attack)
    env[-release:] *= np.linspace(1.0, 0.0, release)
    return out * env


def bass_note(f, dur):
    n_samples = int(dur * SR)
    t = np.arange(n_samples) / SR
    env = np.exp(-t * 2.2) * np.minimum(1.0, t * 200.0)
    out = np.sin(2.0 * np.pi * f * t) * 0.9 + np.sin(2.0 * np.pi * f * 2.0 * t) * 0.25
    return out * env


def kick_hit():
    dur = 0.42
    t = np.arange(int(dur * SR)) / SR
    sweep = 42.0 + 92.0 * np.exp(-t * 26.0)
    phase = 2.0 * np.pi * np.cumsum(sweep) / SR
    out = np.sin(phase) * np.exp(-t * 10.0)
    click = int(0.004 * SR)
    out[:click] += np.random.default_rng(7).standard_normal(click) * 0.35
    return out


def snare_hit():
    dur = 0.26
    t = np.arange(int(dur * SR)) / SR
    rng = np.random.default_rng(11)
    noise = np.diff(rng.standard_normal(len(t)), prepend=0.0)
    noise /= np.abs(noise).max()
    out = noise * np.exp(-t * 26.0) * 0.85
    out += np.sin(2.0 * np.pi * 186.0 * t) * np.exp(-t * 34.0) * 0.45
    return out


def hat_hit(open_=False):
    dur = 0.22 if open_ else 0.07
    t = np.arange(int(dur * SR)) / SR
    rng = np.random.default_rng(23)
    noise = np.diff(rng.standard_normal(len(t)), prepend=0.0)
    noise /= np.abs(noise).max()
    return noise * np.exp(-t * (38.0 if open_ else 80.0)) * 0.6


def brush_hit():
    dur = 0.5
    t = np.arange(int(dur * SR)) / SR
    rng = np.random.default_rng(31)
    noise = rng.standard_normal(len(t))
    kernel = np.ones(48) / 48.0
    noise = np.convolve(noise, kernel, mode="same")
    return noise * np.exp(-t * 7.0) * 0.5


def build_track(track_name, bpm, bars, prog, style, seed):
    rng = np.random.default_rng(seed)
    spb = 60.0 / bpm
    frame_len = int(bars * 4 * spb * SR)
    total = frame_len + SR * 2
    buf_l = np.zeros(total)
    buf_r = np.zeros(total)

    def pos(bar, beat):
        return int((bar * 4 + beat) * spb * SR)

    shapes = {
        "maj": [0, 4, 7, 12],
        "min": [0, 3, 7, 12],
    }
    guitar_pattern = [0, 1, 2, 3, 2, 1, 3, 2]
    drum_a, drum_b = style["drums_a"], style["drums_b"]
    for bar in range(bars):
        root_name, shape_name = prog[bar % len(prog)]
        tones = shapes[shape_name]
        section = "intro"
        if 4 <= bar < bars - 4:
            section = "b" if (bar // 8) % 2 == 1 else "a"
        pad_oct = style["pad_oct"]
        for j, f in enumerate(chord_freqs(root_name, tones[:3], pad_oct)):
            dur = 4 * spb * 1.05
            snd = pad_tone(f, dur) * 0.11
            det = f * 0.0016
            snd_l = pad_tone(f - det, dur) * 0.09
            snd_r = pad_tone(f + det, dur) * 0.09
            p = pos(bar, 0)
            place(buf_l, buf_r, snd_l, p, 1.0, 0.4)
            place(buf_l, buf_r, snd_r, p, 0.4, 1.0)
            place(buf_l, buf_r, snd, p, 0.35, 0.35)
        if section != "intro":
            pattern = drum_b if section == "b" else drum_a
            for step in pattern["kick"]:
                place(buf_l, buf_r, kick_hit(), pos(bar, step * 0.25), 0.62, 0.62)
            for step in pattern["snare"]:
                place(buf_l, buf_r, snare_hit(), pos(bar, step * 0.25), 0.3, 0.3)
            for i, step in enumerate(pattern["hat"]):
                vel = 0.55 if i % 2 == 0 else 0.3
                snd = hat_hit(section == "b" and i % 8 == 6)
                place(buf_l, buf_r, snd, pos(bar, step * 0.25), vel * 0.55, vel * 0.75)
            if style["brush"]:
                for step in pattern["snare"]:
                    place(buf_l, buf_r, brush_hit(), pos(bar, step * 0.25 - 0.12), 0.2, 0.24)
        guitar_oct = style["guitar_oct"]
        if section == "intro":
            steps = [0, 2, 4, 6]
            vel = 0.16
        elif section == "b":
            steps = [i * 0.5 for i in range(8)]
            vel = 0.2
        else:
            steps = [0, 1, 2, 3, 4, 5, 6, 7]
            vel = 0.18
        for i, step in enumerate(steps):
            tone_idx = guitar_pattern[i % len(guitar_pattern)]
            tone_semitone = tones[tone_idx % len(tones)] + (12 if tone_idx >= 4 else 0)
            f = freq(midi(root_name + "3") + guitar_oct + tone_semitone)
            dur = spb * (1.6 if section == "intro" else 0.9)
            bright = style["bright"]
            snd = pluck(f, dur, bright, style["pluck_decay"]) * vel * (0.85 + 0.3 * rng.random())
            place(buf_l, buf_r, snd, pos(bar, step), 0.55, 0.95)
        if section != "intro":
            bass_oct = style["bass_oct"]
            for step in style["bass_steps"]:
                semitone = tones[0] if step < 8 else tones[2]
                f = freq(midi(root_name + "3") + bass_oct + semitone)
                dur = spb * style["bass_dur"]
                snd = bass_note(f, dur) * 0.3
                place(buf_l, buf_r, snd, pos(bar, step), 0.9, 0.9)
    out_l = buf_l[:frame_len].copy()
    out_r = buf_r[:frame_len].copy()
    overflow = total - frame_len
    if overflow > 0:
        out_l[:overflow] += buf_l[frame_len:total]
        out_r[:overflow] += buf_r[frame_len:total]
    mix = np.stack([out_l, out_r], axis=1)
    peak = np.abs(mix).max()
    if peak > 0:
        mix = mix / peak * 0.88
    path = os.path.join(AUD_DIR, track_name + ".wav")
    data = (np.clip(mix, -1.0, 1.0) * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    return os.path.getsize(path)


def tile_noise(w, h, layers, seed):
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w))
    for cells, amp in layers:
        grid = (rng.random((cells, cells)) * 255).astype(np.uint8)
        im = Image.fromarray(grid, "L").resize((w * 3, h * 3), Image.BICUBIC)
        arr = np.asarray(im, dtype=float) / 255.0
        acc += arr[h:h * 2, w:w * 2] * amp
    acc -= acc.min()
    if acc.max() > 0:
        acc /= acc.max()
    return acc


def save_rgb(arr, path):
    img = Image.fromarray((np.clip(arr, 0.0, 1.0) * 255.0).astype(np.uint8), "RGB")
    img.save(path, optimize=True)
    return os.path.getsize(path)


def make_asphalt():
    n = 2048
    base = 0.30 + tile_noise(n, n, [(6, 0.55), (24, 0.3), (96, 0.15)], 101) * 0.12
    img = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8), "L")
    draw = ImageDraw.Draw(img)
    rng = np.random.default_rng(202)
    for _ in range(26):
        x, y = rng.integers(200, n - 200, 2)
        pts = [(x, y)]
        for _ in range(rng.integers(8, 26)):
            x = (x + int(rng.integers(-70, 70))) % n
            y = (y + int(rng.integers(20, 90))) % n
            pts.append((x, y))
        draw.line(pts, fill=52, width=2)
    speck = rng.random((n, n))
    mask = speck > 0.997
    base[mask] = np.minimum(base[mask] + 0.22, 1.0)
    mask2 = speck < 0.004
    base[mask2] = np.maximum(base[mask2] - 0.12, 0.0)
    rgb = np.stack([base * 1.02, base * 1.0, base * 1.06], axis=1)
    return save_rgb(rgb.reshape(n, n, 3), os.path.join(TEX_DIR, "asphalt.png"))


def make_facade():
    n = 1024
    base = 0.52 + tile_noise(n, n, [(8, 0.5), (48, 0.3)], 303) * 0.1
    floor = np.arange(n) // 64
    floor_tone = 0.5 + (np.sin(floor * 1.7) * 0.5 + 0.5) * 0.05
    base *= floor_tone[:, None]
    base[::64, :] *= 0.82
    base[63::64, :] *= 0.88
    col_grad = np.linspace(1.04, 0.94, n)[None, :]
    base *= col_grad
    rgb = np.stack([base * 1.03, base * 1.0, base * 0.94], axis=1)
    return save_rgb(rgb.reshape(n, n, 3), os.path.join(TEX_DIR, "facade.png"))


def make_ground(name, color, seed, ripples=False):
    n = 1024
    base = tile_noise(n, n, [(8, 0.55), (40, 0.3), (160, 0.15)], seed)
    if ripples:
        x = np.linspace(0, 1, n)
        ripple = (np.sin(x * 34.0) * 0.5 + 0.5) * 0.08
        base = np.clip(base + ripple[None, :] * base, 0, 1)
    rgb = np.zeros((n, n, 3))
    for i, c in enumerate(color):
        rgb[:, :, i] = np.clip(base * c, 0, 1)
    return save_rgb(rgb, os.path.join(TEX_DIR, name))


def make_detail():
    n = 512
    base = 0.78 + tile_noise(n, n, [(10, 0.5), (50, 0.3), (200, 0.2)], 909) * 0.22
    img = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8), "L")
    path = os.path.join(TEX_DIR, "detail_noise.png")
    img.save(path, optimize=True)
    return os.path.getsize(path)


def main():
    sizes = {}
    sizes["asphalt"] = make_asphalt()
    sizes["facade"] = make_facade()
    sizes["grass"] = make_ground("terrain_grass.png", (0.42, 0.52, 0.30), 401)
    sizes["dirt"] = make_ground("terrain_dirt.png", (0.55, 0.42, 0.28), 505)
    sizes["sand"] = make_ground("terrain_sand.png", (0.82, 0.68, 0.45), 601, ripples=True)
    sizes["detail"] = make_detail()

    tracks = [
        ("golden_hour", 88, 62, [("D", "maj"), ("A", "maj"), ("B", "min"), ("G", "maj")], {
            "pad_oct": 0, "guitar_oct": 12, "bass_oct": -12, "bright": 0.8,
            "pluck_decay": 1.0, "bass_steps": [0, 3, 8, 11], "bass_dur": 1.4,
            "brush": False,
            "drums_a": {"kick": [0, 7, 10], "snare": [4, 12], "hat": [i * 0.5 for i in range(8)]},
            "drums_b": {"kick": [0, 6, 7, 10], "snare": [4, 12], "hat": [i * 0.5 for i in range(8)]},
        }, 11),
        ("coastline", 80, 54, [("F#", "min"), ("D", "maj"), ("A", "maj"), ("E", "maj")], {
            "pad_oct": 0, "guitar_oct": 12, "bass_oct": -12, "bright": 0.7,
            "pluck_decay": 0.8, "bass_steps": [0, 8], "bass_dur": 2.6,
            "brush": True,
            "drums_a": {"kick": [0, 10], "snare": [4, 12], "hat": [0, 2, 4, 6, 8, 10, 12, 14]},
            "drums_b": {"kick": [0, 7, 10], "snare": [4, 12], "hat": [i * 0.5 for i in range(8)]},
        }, 22),
        ("dust_roads", 96, 66, [("E", "min"), ("C", "maj"), ("G", "maj"), ("D", "maj")], {
            "pad_oct": 0, "guitar_oct": 12, "bass_oct": -12, "bright": 0.9,
            "pluck_decay": 1.25, "bass_steps": [0, 2, 4, 6, 8, 10, 12, 14], "bass_dur": 0.7,
            "brush": False,
            "drums_a": {"kick": [0, 8, 11], "snare": [4, 12], "hat": [i * 0.5 for i in range(8)]},
            "drums_b": {"kick": [0, 6, 8, 11, 14], "snare": [4, 12], "hat": [i * 0.25 for i in range(16)]},
        }, 33),
    ]
    for name, bpm, bars, prog, style, seed in tracks:
        sizes[name] = build_track(name, bpm, bars, prog, style, seed)
    total = 0
    for k, v in sizes.items():
        print("%-14s %8.2f MB" % (k, v / 1048576.0))
        total += v
    print("TOTAL ASSETS   %8.2f MB" % (total / 1048576.0))


if __name__ == "__main__":
    main()
