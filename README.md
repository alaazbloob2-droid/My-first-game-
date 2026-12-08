# Panzerwagen (Godot 4.x, GL Compatibility)

A War Thunder style tank combat game for **Android phones first** — real armor
ballistics, internal modules and crew, no health bars. Built from code, no
editor scenes to configure: open `project.godot` in Godot 4.2+ and press F5.

**Status: v0.1 "proving ground"** — the test range with your tank and one
idle target, plus the full damage model underneath.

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
and a watchtower. Your **Panther Ausf. G** (7.5 cm KwK 42 L/70) against an
idle **T-34-85**. RESET respawns the target and repairs your tank.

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
| `tank_model.gd` | Procedural tank meshes (plates, running gear, turret, gun, details) |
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
