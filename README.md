# Sunset City

A full open-world car racing game with missions, built in **Godot 4.3 (GL Compatibility)** with **zero external assets** — every mesh, texture, sound effect, and music track is generated procedurally in code. Designed to run on low-end Android phones (tested against a Helio G37 / PowerVR GE8320 target) as well as desktop.

## Features

- **Open world** — a connected 2.4 km x 2.4 km map: downtown grid, suburbs, elevated ring highway with on-ramps, river with three bridges, desert mesas, a dirt loop, a stadium, and 8 stunt zones (ramps + drift zones).
- **Missions** — 8 street races (checkpoints, laps, 3 rivals), 8 delivery/escort jobs, 3 police-getaway runs, and a 12-chapter story campaign with characters, dialog, and district unlocks.
- **Police & wanted system** — 5-star heat, escalating cop spawns, ramming, cool-down escape logic.
- **25+ cars** — beater to hypercar plus police and traffic vehicles. Garage with buying, tuning (engine/turbo/tires/suspension/brakes/nitrous), paints, rims, spoilers, underglow, and window tint.
- **Physical damage** — body panels deform, performance degrades, smoke appears at heavy damage, and you can repair or tow.
- **Traffic AI** — lane-following traffic, rival racers with rubber-banding, and free-chase police, all on one shared road graph.
- **Day/night cycle & weather** — 12-minute full day cycle, streetlights and headlights at night, plus rain (with wet-road grip), fog, and sandstorms.
- **Controls** — touch buttons, tilt steering, and keyboard (WASD/arrows/space/shift), switchable in settings.
- **Progression** — money, XP levels (up to 50), full save file, fast travel, top-speed / drift / big-air records.
- **Audio** — one synthesized audio mixer: 2-oscillator engine tied to RPM, skids, wind, rain, sirens, crash one-shots, and a synthwave radio sequencer. No audio files.
- **Graphics menu** — draw distance, traffic density, effects, shadows, FPS cap, UI scale; live minimap + full pause map.

## Project layout

| File | Purpose |
| --- | --- |
| `project.godot` | Project config: GL Compatibility, autoloads, 1280x720 canvas, touch emulation |
| `main.tscn` | Entry scene (root `Node3D` + script) |
| `main.gd` | Game orchestrator: state machine, missions, police, weather, day/night, camera, economy |
| `world.gd` | Procedural world: terrain, roads, buildings, MultiMesh batching, shaders, road graph, collisions |
| `data.gd` | Car specs, paints/tuning, races/jobs/getaways, story chapters, districts, world geometry constants |
| `car_factory.gd` | Builds every car visual from spec dictionaries; damage, night lights, sirens, smoke |
| `car_body.gd` | Custom arcade vehicle physics: grip, drifting, airborne, collisions, damage, nitrous |
| `ai_car.gd` | Traffic / police / rival AI on the shared road graph |
| `ui.gd` | Immediate-mode UI: menus, HUD, speedo, minimap, garage, dialogs, touch controls |
| `audio.gd` | Single-stream procedural audio mixer (engine, weather, SFX, music) |
| `settings.gd` | Options + save file persistence, XP curve, owned cars |

## Running

1. Install [Godot 4.3+](https://godotengine.org/download) (standard build; the game uses the GL Compatibility renderer).
2. Open the project folder in Godot and press Play, or:

```
godot --path .
```

### Android export (Helio G37 target)

- Install the Android build template and export with the **GL Compatibility** renderer.
- Recommended on-device settings: draw distance 1-2, traffic 1-2, effects on, shadows off, FPS cap 30-60.
- The project already sets `sensor_landscape` orientation and 60 Hz physics.

### Desktop

- Keyboard: WASD / arrows to drive, Space handbrake, Shift nitrous, Esc pause.
- Mouse emulation of touch is enabled, so UI buttons work with a click.
