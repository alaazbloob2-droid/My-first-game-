# FRONTLINES 🎖️

A story-driven 3D first-person base-defense game built in **Godot 4.3+** (GL Compatibility renderer, PS2-era visual style, heavy distance fog).

You are the last officer of **Outpost Hill** — an American base on a hill above a fog-choked, ruined city. Surrounded. Cut off. Restore the connection, survive the assaults, and then face Act 2: *The Extraction* — because the enemy knows exactly who you are.

## How to run

1. Install any official Godot 4.x from [godotengine.org/download](https://godotengine.org/download) — tested target 4.3+, current stable 4.7.x works (standard build, no .NET needed).
2. **Old GPU? (Intel HD 4000 and friends)** — Godot tries Vulkan first, which your GPU does not support (grey screen / nothing loads). Launch with OpenGL instead:
   - **Windows:** double-click `OPEN_PROJECT_WINDOWS.bat` (auto-detects any Godot exe in the same folder and writes `godot_log.txt`)
3. First import of ~150 MB of vehicle models takes **5–15 minutes on old hardware** — watch the Output panel; deleting the `.godot` cache folder fixes a stuck import.
4. Press **F5** (Play). That's it.

## Controls

### PC (Settings → CONTROLS: PC)
| Key | Action |
|---|---|
| W A S D | Move |
| Mouse | Look |
| Left click | Fire / place building |
| Right click | Aim (ADS) |
| Space | Jump |
| Shift | Sprint |
| R | Reload (rotate building in build mode) |
| E | Interact (radio 📻, shop, office, salvage, repair, heal) |
| B | Build mode (mouse wheel cycles blueprints) |
| T | Inventory / backpack |
| 1–9 | Hotbar slots |
| Esc | Pause / settings |

### Phone (Settings → CONTROLS: PHONE)
- Left stick (bottom-left) — move, drag right half of screen — look
- FIRE / ADS / JUMP / RLD / USE / BLD / BAG / II touch buttons bottom-right
- Top-right **II** button — pause (save, settings, quit)

Toggle PHONE ↔ PC any time in **Settings** (works with finger or mouse).

## Playing on your phone (Helio G37 and friends) 📱

The Godot **editor does not run on phones** — build on a PC once, then play the APK on the phone:

1. On the PC: open the project (see launchers above), then **Editor → Manage Export Templates → Download and Install** (~1 GB, one time).
2. Install **Java JDK 17** and the **Android SDK** ( easiest: install Android Studio once, open it, let it install the default SDK; you don't need to use it after).
3. In Godot: **Editor → Editor Settings → Export → Android** → set the SDK path, then click **Create debug keystore** if asked.
4. **Project → Export… → Android** (preset included in this repo) → **Export Project** → `builds/FRONTLINES.apk`.
5. Copy the APK to the phone, open it, allow "install unknown apps". Play. 🎖️

The game is designed FOR that phone: 1 m grid, fog-culled world, tiered 650-enemy simulation, touch controls with the PHONE/PC toggle in Settings.

## The loop

1. **Build** — press B, pick from 20 blueprints (walls, gates, sandbags, wire, mines, tank traps, MG nests, sniper towers, AT cannons, AA guns, artillery pits, towers, bunkers, repair station, scrap yard, fuel refinery, ammo press, barracks, generator, med tent). 1 m snap grid, ghost preview, rotate with R.
2. **Radio 📻** — every mission brief comes through the physical radio in the base. Walk over, press USE to listen. Rusty barks when a wave is coming.
3. **Fight** — waves attack after story beats (never on timers). Muzzle flash, recoil, tracers, ricochets, camera shake, real gunfire audio.
4. **Earn & shop** — kills and missions pay **coins**. Spend them at the 3D quartermaster shop (walk in, press USE): guns with scopes, rocket launchers, armor, medkits, riflemen, medics — and the **vehicle board**: Abrams, Bradley, Paladin, Apache, Little Bird and more (AI-manned — place them and they fight).
5. **Manage the squad** — the Command Office shows every soldier, their veteran rank (they grow stronger over time, max x5), and their role: garrison / follow / runner. Runners haul ammo to turrets so you don't have to.
6. **Two economies** — coins buy guns/soldiers/vehicles. **Materials / fuel / ammo stores** run the base: buildings cost materials, turrets eat ammo stores, refineries and scrap yards produce.

## Systems

- **Day/night cycle** — story beats force the time of day ("the next fight is at night").
- **Checkpoints** — auto every ~3 minutes, after every story beat, plus a manual SAVE in the pause menu. Death or base defeat → respawn at checkpoint. Base layout auto-saves separately.
- **650+ enemies on peak assaults** — tiered simulation: full AI near you, cheap crowd simulation beyond the fog. Waves never vanish mid-fight.
- **Chunk streaming** — the ruined city streams in 40 m chunks and pre-buffers ahead of you; fog hides the horizon (and saves your Helio G37 / HD 4000).
- **Choice-based ending** — board with the artillery maps, or go back for Wexler.

## Cast

General Halloway (radio) · Danny (your friend, day one) · Cpt. Reyes (nurse) · Sgt. Braun (quartermaster) · Chief Wexler (engineer) · Yuri (defector) · Stork (pilot) · **Rusty** 🐕 (barks before every wave)

## Tech notes

- Godot 4.3+, GL Compatibility, 1280×720 canvas scaling, fullscreen on mobile.
- All content data-driven in `scripts/data.gd` — add guns, structures, enemies, missions by editing dicts.
- Vehicle/aircraft models: optimized GLBs in `assets/models/vehicles/`. Audio: 61 real & synthesized WAVs in `assets/audio/`.
- Single orchestrator `game.gd`; systems in `scripts/` (world, structures, units, story, hud, player, audio, savegame, settings).
