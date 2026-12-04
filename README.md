# Low-Poly Warfare

A low-poly, MW3-style multiplayer FPS built in **Godot 4.2+** (GL Compatibility renderer — runs on modest hardware).

![mode](https://img.shields.io/badge/modes-TDM%20%2F%20FFA%20%2F%20Domination-orange) ![net](https://img.shields.io/badge/online-ENet%20P2P%20%2B%20bots-blue)

## Play

Open the project in Godot 4.2+ and press **F5**, or run:

```
godot --path .
```

- **PLAY** — offline vs bots (6 AI soldiers, 3 difficulty levels)
- **ONLINE** — host a lobby (UPnP auto port-forward, UDP 7070) or join by IP, up to 8 players + bots
- **LOADOUT** — 5 primaries (AR / SMG / shotgun / sniper / LMG) + sidearm
- **SETTINGS** — gameplay / graphics / audio / controls tabs, full key rebinding

## Features

- **Rigged 3D soldiers** — jointed humanoid models (hips, torso, head, arms, legs) with procedural run, crouch, slide, jump, reload, aim and death animations; gloved hands on every weapon viewmodel
- **Detailed weapon meshes** — receivers, rails, curved mags, optics, muzzle brakes, bipod on the LMG, brass ejection, and a scoped sniper with lens + mil-dot reticle overlay
- **Realistic sniper scope** — full-screen circular lens cutout, inner shadow rings, mil-dot reticle with hash marks
- **3 game modes** — Team Deathmatch (40), Free-for-All (20), Domination (150, flags A/B/C)
- **3 procedural maps** — Dust Outpost, Container Yard, Rubble District (identical on every peer from the shared seed)
- **4 killstreaks** — Ammo Drop (3), UAV Recon (4), Airstrike (6), Attack Heli (8)
- **Procedural audio** — layered gunshots per weapon class, distant variants, ricochet whines, surface-varied footsteps, grenade bounce ticks, long explosion tails, wind + distant-rumble ambience, menu drone
- **Career system** — 20 ranks, XP, persistent K/D and win stats

## Graphics & performance

- ACES tonemapping, per-map palettes (dusk desert, overcast industrial, burnt rubble), distance fog
- Cached materials, shadow-culling on small props, nametag distance culling, capped shadow draw distance
- Quality presets (LOW / MEDIUM / HIGH), shadow toggle, FPS cap, V-sync

## Tuning

Bots, difficulty, mode and map defaults live in **PLAY**. Match limits are in `data.gd` (`Data.MODES`). Maps and palettes are in `Data.MAPS`.

## Testing

Headless smoke checks used during development:

```
LPW_SMOKE=tdm|ffa|dom  LPW_SMOKE_T=75  godot --headless --path .
LPW_HOST=1  # and in a second process:  LPW_JOIN=1
```

## Repository note

This branch replaces the previous Sunset City project direction. The naval game remains on `main` history.
