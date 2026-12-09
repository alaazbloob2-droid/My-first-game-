# Panzerwagen (Godot 4.x, GL Compatibility)

A War Thunder style tank combat game for **Android phones first** — real armor
ballistics, internal modules and crew, no health bars. Built from code, no
editor scenes to configure: open `project.godot` in Godot 4.2+ and press F5.

**Status: v0.1 "proving ground"** — the test range, four real tanks across
two tiers and the full damage model underneath.

## The garage: tiers and tanks

You start in tier 1. Win **3 battles** to unlock the tier 3 mediums.
Every fight is mirrored against its historical peer.

| Tier | Tank | Gun | Peer |
|---|---|---|---|
| 1 | Panzer 38(t) Ausf. E/F | 3.7 cm KwK 38(t) | T-70B |
| 1 | T-70B | 45 mm 20-K | Panzer 38(t) |
| 3 | Panther Ausf. G | 7.5 cm KwK 42 L/70 | T-34-85 |
| 3 | T-34-85 | 85 mm ZiS-S-53 | Panther Ausf. G |

A 37 mm AP shell (48 mm of pen) barely scratches a T-70's sloped 35 mm glacis
at range, while a Panther's L/70 (180 mm) goes through anything on the tier 1
tanks from any angle — tiers matter, just like in War Thunder.

## Real 3D models

Tanks are imported **GLB assets** (Quaternius Animated Tanks Pack, CC0 1.0 —
see `models/LICENSES.md`), recolored per faction by
`tools/process_tank_glb.py`. The game rewires each model's turret and gun
nodes into its own aiming rig at load time, measures the real barrel-tip
position from the mesh vertices, and drives the skinned track animations from
the throttle.

## The damage model (the core)

Every tank is plates + modules + crew. There is no HP bar anywhere.

* **Armor**: every plate has a real thickness in mm. Shells compute impact
  angle against the plate, line-of-sight thickness (`t / cos(angle)`),
  AP normalization, overmatch (big guns ignore angle on thin plates),
  ricochets above ~70°, and a ±10% penetration roll.
* **Penetration**: the shell continues inside the tank along its flight path
  and damages the first module/crew box it touches, then spalls on with
  reduced energy into whatever is behind it.
* **Modules (10)**: engine, transmission, tracks L/R, turret ring, gun breech,
  ammo rack, fuel tanks L/R, gunner optics, radio, driver periscope. Each one
  changes gameplay when damaged: engine -> slower, tracks -> immobilized on
  that side, breech -> 3x reload, ammo rack destroyed -> 75% chance of a full
  detonation with a turret toss, fuel/engine -> fires.
* **Crew (4)**: commander, gunner, driver, loader. Wounded crew work worse,
  dead crew are never replaced. The tank dies when all four are gone or the
  rack detonates. Dead driver can barely drive, dead gunner barely traverses,
  dead loader reloads 2.6x slower.
* **Repair**: modules repair themselves over time (speed depends on living
  crew); ammo racks, fuel tanks and crew never recover.
* **HE**: low penetration, but blast chips optics/radio, throws tracks and
  concusses crew near the impact.

## The v0.1 test range

Flat grid floor with ramps, concrete blocks, breakable fences, target boards
and a watchtower. Your selected tank against its idle tier peer. RESET
respawns the target and repairs your tank.

## Controls (touch)

* Left side: drive joystick (up = forward, real differential track steering)
* Right side: drag to aim turret + gun, pinch to zoom
* FIRE button (hold to keep firing), AP/HE shell toggle
* RESET, pause ||

Keyboard/mouse also works for desktop testing: WASD, hold-LMB aim, wheel
zoom, Space fire, T shell, R reset, Esc pause.

## Gunnery

Shells fly with real gravity and travel time — lead moving targets and aim
slightly high at range. No rangefinder, no lead marker: it's all you.

## Files

| file | purpose |
|---|---|
| `data.gd` | All content: tanks, plates, modules, crew, guns, shells + ballistics math |
| `tank.gd` | Damage model, armor resolution, interior spall, driving, gun handling |
| `tank_model.gd` | GLB tank assets wired to the aiming rig (procedural fallback builder) |
| `models/*.glb` | Quaternius CC0 tank models, faction-recolored |
| `player.gd` | Touch joystick + drag aim + keyboard fallback |
| `ai_tank.gd` | Target brain (idle in v0.1, tactical AI planned) |
| `main.gd` | Game states, ballistic shell flight, hit resolution wiring, effects |
| `world.gd` | Proving ground: grid floor, props, ground height, obstacles |
| `hud.gd` | Crosshair, reload ring, compass, damage panel, popups, X-ray replay |
| `menu_ui.gd` | Garage, settings, controls, pause |
| `camera_rig.gd` | Chase camera with zoom |
| `audio.gd` | WAV playback, engine RPM sim, dynamic music crossfade, haptics |
| `settings.gd` | Options saved to `user://panzerwagen.cfg` |
| `effects.gd` | Particles, blob shadows, decals |
| `grid.gdshader` | The grid floor shader |
| `tools/gen_audio.py` | Regenerates every WAV in `audio/` (all sounds are synthesized) |
| `tools/process_tank_glb.py` | Recolors the source Quaternius GLBs into `models/` |
| `audio/*.wav` | 13 generated sounds, 2.2 MB total |

## Android

1. Open the project in Godot 4.2+ (4.3/4.4 fine), install the Android build
   templates (`Project > Install Android Build Template`) and the export
   templates.
2. `Project > Export > Android` — a preset is included (`export_presets.cfg`),
   landscape, GL Compatibility.
3. Export an APK and sideload it.

## Roadmap

* Tactical AI (flanking, hull angling, weak-point aiming, shell choice)
* More tanks + fictional tech tree progression
* Bigger mixed terrain maps (hills + villages)
* Sniper mode, more shell types, armor inspector
