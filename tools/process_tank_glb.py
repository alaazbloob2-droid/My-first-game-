#!/usr/bin/env python3
"""Recolor Quaternius Animated Tanks Pack GLBs into faction paint schemes.

Source models: Quaternius Animated Tanks Pack (CC0 1.0).
https://quaternius.com/packs/animatedtanks.html

The GLBs have no textures: the palette lives in the material
baseColorFactor of the five materials Main, Main_Light, Main_Dark,
Main_Details and Wheels. This script rewrites those factors per tank,
tones the metallic/roughness down for a painted-steel look and writes
the result into models/.
"""
import json
import struct
import sys
from pathlib import Path

SRC = Path("/tmp/qshow/public/glb/tank_pack")
DST = Path(__file__).resolve().parent.parent / "models"

# Palette per material name: (base color RGB, roughness, metallic).
PALETTES = {
    # Dunkelgrau panzer grey (German).
    "grey": {
        "Main": ((0.30, 0.325, 0.345), 0.82, 0.15),
        "Main_Light": ((0.40, 0.425, 0.445), 0.80, 0.15),
        "Main_Dark": ((0.20, 0.22, 0.235), 0.86, 0.15),
        "Main_Details": ((0.14, 0.15, 0.16), 0.88, 0.20),
        "Wheels": ((0.115, 0.12, 0.125), 0.92, 0.10),
    },
    # Soviet 4BO protective green.
    "green": {
        "Main": ((0.205, 0.285, 0.150), 0.82, 0.12),
        "Main_Light": ((0.27, 0.36, 0.19), 0.80, 0.12),
        "Main_Dark": ((0.135, 0.19, 0.10), 0.86, 0.12),
        "Main_Details": ((0.10, 0.145, 0.075), 0.88, 0.18),
        "Wheels": ((0.10, 0.115, 0.085), 0.92, 0.08),
    },
    # Lighter Czech grey for the Panzer 38(t).
    "czech": {
        "Main": ((0.345, 0.365, 0.375), 0.82, 0.15),
        "Main_Light": ((0.45, 0.465, 0.47), 0.80, 0.15),
        "Main_Dark": ((0.24, 0.255, 0.265), 0.86, 0.15),
        "Main_Details": ((0.16, 0.17, 0.175), 0.88, 0.20),
        "Wheels": ((0.13, 0.135, 0.14), 0.92, 0.10),
    },
    # Brighter wartime green for the T-70.
    "green_light": {
        "Main": ((0.24, 0.33, 0.17), 0.82, 0.12),
        "Main_Light": ((0.32, 0.42, 0.22), 0.80, 0.12),
        "Main_Dark": ((0.16, 0.22, 0.115), 0.86, 0.12),
        "Main_Details": ((0.115, 0.16, 0.085), 0.88, 0.18),
        "Wheels": ((0.11, 0.125, 0.09), 0.92, 0.08),
    },
}

# Output file -> (source file, palette)
JOBS = {
    "panther.glb": ("Tank.glb", "grey"),
    "t34.glb": ("Tank4.glb", "green"),
    "pz38t.glb": ("Tank2.glb", "czech"),
    "t70.glb": ("Tank3.glb", "green_light"),
}


def read_glb(path):
    data = path.read_bytes()
    assert data[:4] == b"glTF", f"{path} is not GLB"
    jlen = struct.unpack("<I", data[12:16])[0]
    js = json.loads(data[20:20 + jlen])
    json_end = 20 + jlen
    blen, _btype = struct.unpack("<II", data[json_end:json_end + 8])
    bin_chunk = data[json_end + 8:json_end + 8 + blen]
    return js, bin_chunk


def write_glb(js, bin_chunk, path):
    json_bytes = json.dumps(js, separators=(",", ":")).encode()
    while len(json_bytes) % 4:
        json_bytes += b" "
    out = bytearray()
    out += b"glTF" + struct.pack("<II", 2, 12 + 8 + len(json_bytes) + 8 + len(bin_chunk))
    out += struct.pack("<II", len(json_bytes), 0x4E4F534A) + json_bytes
    out += struct.pack("<II", len(bin_chunk), 0x004E4942) + bin_chunk
    path.write_bytes(bytes(out))


def recolor(js, palette):
    for mat in js.get("materials", []):
        name = mat.get("name", "")
        if name not in palette:
            print(f"  ! material '{name}' not in palette, left as is")
            continue
        color, rough, metal = palette[name]
        pbr = mat.setdefault("pbrMetallicRoughness", {})
        pbr["baseColorFactor"] = [color[0], color[1], color[2], 1.0]
        pbr["roughnessFactor"] = rough
        pbr["metallicFactor"] = metal


def main():
    DST.mkdir(exist_ok=True)
    for out_name, (src_name, palette_name) in JOBS.items():
        src = SRC / src_name
        if not src.exists():
            sys.exit(f"missing source {src}")
        js, bin_chunk = read_glb(src)
        print(f"{src_name} -> {out_name} ({palette_name})")
        recolor(js, PALETTES[palette_name])
        write_glb(js, bin_chunk, DST / out_name)
    print("done")


if __name__ == "__main__":
    main()
