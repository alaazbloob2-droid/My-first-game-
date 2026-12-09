extends RefCounted
# data.gd - all static content for FRONTLINES (weapons, structures, enemies, shop, story).
# Pure data + helpers. Edit this file to add guns, structures, missions.

# ---------------- WEAPONS ----------------
# feel: {kick (cam deg), shake, model_kick}
const WEAPONS := {
	"m9": {"name": "M9 Sidearm", "kind": "gun", "dmg": 16, "rpm": 340, "mag": 15, "reload": 1.4,
		"spread": 1.4, "ads_spread": 0.35, "range": 90, "ads_zoom": 1.15, "auto": false,
		"ammo_type": "pistol", "cost": 0, "tier": 0, "scope": false,
		"feel": {"kick": 0.55, "shake": 0.10, "model_kick": 0.10}},
	"m4": {"name": "M4A1 Carbine", "kind": "gun", "dmg": 24, "rpm": 700, "mag": 30, "reload": 2.1,
		"spread": 1.8, "ads_spread": 0.28, "range": 160, "ads_zoom": 1.6, "auto": true,
		"ammo_type": "rifle", "cost": 0, "tier": 0, "scope": false,
		"feel": {"kick": 0.45, "shake": 0.09, "model_kick": 0.09}},
	"mp5": {"name": "MP5 SMG", "kind": "gun", "dmg": 17, "rpm": 800, "mag": 30, "reload": 1.8,
		"spread": 2.4, "ads_spread": 0.6, "range": 90, "ads_zoom": 1.3, "auto": true,
		"ammo_type": "pistol", "cost": 450, "tier": 0, "scope": false,
		"feel": {"kick": 0.3, "shake": 0.07, "model_kick": 0.07}},
	"m249": {"name": "M249 LMG", "kind": "gun", "dmg": 26, "rpm": 750, "mag": 100, "reload": 4.6,
		"spread": 3.2, "ads_spread": 0.9, "range": 180, "ads_zoom": 1.4, "auto": true,
		"ammo_type": "rifle", "cost": 1400, "tier": 1, "scope": false,
		"feel": {"kick": 0.5, "shake": 0.12, "model_kick": 0.11}},
	"m110": {"name": "M110 Sniper", "kind": "gun", "dmg": 95, "rpm": 60, "mag": 10, "reload": 2.8,
		"spread": 3.5, "ads_spread": 0.02, "range": 400, "ads_zoom": 5.0, "auto": false,
		"ammo_type": "rifle", "cost": 1900, "tier": 1, "scope": true,
		"feel": {"kick": 1.6, "shake": 0.28, "model_kick": 0.3}},
	"barrett": {"name": "Barrett .50", "kind": "gun", "dmg": 180, "rpm": 40, "mag": 10, "reload": 3.4,
		"spread": 4.0, "ads_spread": 0.03, "range": 600, "ads_zoom": 7.0, "auto": false,
		"ammo_type": "rifle", "cost": 3200, "tier": 2, "scope": true, "pierce": true,
		"feel": {"kick": 2.4, "shake": 0.4, "model_kick": 0.45}},
	"at4": {"name": "AT4 Rocket Launcher", "kind": "rocket", "dmg": 240, "rpm": 30, "mag": 1, "reload": 3.0,
		"spread": 1.0, "ads_spread": 0.2, "range": 350, "ads_zoom": 1.4, "auto": false,
		"ammo_type": "rocket", "cost": 2600, "tier": 2, "scope": false, "blast": 6.0,
		"feel": {"kick": 3.0, "shake": 0.5, "model_kick": 0.5}},
	"rpg7": {"name": "RPG-7", "kind": "rocket", "dmg": 220, "rpm": 30, "mag": 1, "reload": 3.2,
		"spread": 1.4, "ads_spread": 0.3, "range": 300, "ads_zoom": 1.4, "auto": false,
		"ammo_type": "rocket", "cost": 2400, "tier": 2, "scope": false, "blast": 6.0,
		"feel": {"kick": 2.8, "shake": 0.5, "model_kick": 0.5}},
	"frag": {"name": "Frag Grenade", "kind": "grenade", "dmg": 130, "rpm": 60, "mag": 1, "reload": 0.8,
		"spread": 0.0, "ads_spread": 0.0, "range": 40, "ads_zoom": 1.0, "auto": false,
		"ammo_type": "grenade", "cost": 150, "tier": 0, "scope": false, "blast": 7.0,
		"feel": {"kick": 0.6, "shake": 0.1, "model_kick": 0.2}},
}
const GUN_ORDER := ["m9", "m4", "mp5", "m249", "m110", "barrett", "at4", "rpg7", "frag"]
const AMMO_NAMES := {"pistol": "9mm", "rifle": "5.56 / 7.62", "rocket": "Rockets", "grenade": "Grenades"}
const AMMO_BUY := {"pistol": 60, "rifle": 90, "rocket": 300, "grenade": 100}

# ---------------- STRUCTURES ----------------
const STRUCTURES := {
	"wall": {"name": "Concrete Wall", "hp": 700, "cost": {"materials": 20}, "grid": Vector2i(2, 1), "h": 3.0, "blocks": true, "tier": 0},
	"wall_ruin": {"name": "Collapsed Wall", "hp": 300, "cost": {"materials": 0}, "grid": Vector2i(2, 1), "h": 1.6, "blocks": true, "tier": 0},
	"gate": {"name": "Steel Gate", "hp": 900, "cost": {"materials": 35}, "grid": Vector2i(2, 1), "h": 3.0, "blocks": true, "tier": 0},
	"sandbags": {"name": "Sandbag Line", "hp": 350, "cost": {"materials": 10}, "grid": Vector2i(2, 1), "h": 1.1, "blocks": true, "tier": 0},
	"wire": {"name": "Barbed Wire", "hp": 200, "cost": {"materials": 8}, "grid": Vector2i(2, 1), "h": 0.9, "blocks": false, "slow": 3.0, "dmg_ps": 4.0, "tier": 0},
	"mines": {"name": "Mine Strip", "hp": 60, "cost": {"materials": 15}, "grid": Vector2i(2, 1), "h": 0.1, "blocks": false, "mine": true, "tier": 0},
	"tank_trap": {"name": "Tank Trap", "hp": 1200, "cost": {"materials": 30}, "grid": Vector2i(1, 1), "h": 1.4, "blocks": true, "anti_tank": true, "tier": 1},
	"mg_nest": {"name": "MG Nest", "hp": 500, "cost": {"materials": 45, "ammo": 100}, "grid": Vector2i(2, 2), "h": 2.0, "turret": "m249", "range": 120, "dps": 22, "tier": 0},
	"sniper_tower": {"name": "Sniper Tower", "hp": 400, "cost": {"materials": 60, "ammo": 60}, "grid": Vector2i(2, 2), "h": 6.5, "turret": "m110", "range": 260, "dps": 30, "climbable": true, "tier": 1},
	"at_cannon": {"name": "AT Cannon", "hp": 600, "cost": {"materials": 80, "ammo": 80}, "grid": Vector2i(2, 2), "h": 1.6, "turret": "at_gun", "range": 220, "dmg": 160, "rof": 4.0, "anti_tank": true, "tier": 1},
	"aa_gun": {"name": "AA Gun", "hp": 550, "cost": {"materials": 75, "ammo": 120}, "grid": Vector2i(2, 2), "h": 2.2, "turret": "aa", "range": 200, "dps": 40, "anti_air": true, "tier": 2},
	"artillery_pit": {"name": "Artillery Pit", "hp": 500, "cost": {"materials": 110, "ammo": 150}, "grid": Vector2i(3, 3), "h": 1.2, "turret": "arty", "range": 400, "dmg": 180, "rof": 9.0, "tier": 2},
	"watchtower": {"name": "Watchtower", "hp": 350, "cost": {"materials": 40}, "grid": Vector2i(2, 2), "h": 9.0, "climbable": true, "spot": true, "tier": 0},
	"bunker": {"name": "Concrete Bunker", "hp": 2200, "cost": {"materials": 120}, "grid": Vector2i(3, 2), "h": 2.6, "blocks": true, "tier": 2},
	"repair_station": {"name": "Repair Station", "hp": 400, "cost": {"materials": 70}, "grid": Vector2i(2, 2), "h": 2.4, "repairs": true, "tier": 1},
	"scrap_yard": {"name": "Scrap Yard", "hp": 400, "cost": {"materials": 55}, "grid": Vector2i(3, 2), "h": 2.2, "produces": "materials", "rate": 4.0, "tier": 1},
	"fuel_refinery": {"name": "Fuel Refinery", "hp": 450, "cost": {"materials": 90}, "grid": Vector2i(3, 2), "h": 3.0, "produces": "fuel", "rate": 2.0, "tier": 2},
	"ammo_factory": {"name": "Ammo Press", "hp": 450, "cost": {"materials": 85, "fuel": 20}, "grid": Vector2i(2, 2), "h": 2.4, "produces": "ammo", "rate": 6.0, "tier": 2},
	"barracks": {"name": "Barracks", "hp": 500, "cost": {"materials": 65}, "grid": Vector2i(3, 2), "h": 3.2, "barracks": true, "tier": 0},
	"generator": {"name": "Generator", "hp": 350, "cost": {"materials": 50, "fuel": 10}, "grid": Vector2i(2, 2), "h": 1.6, "heater": true, "tier": 0},
	"med_tent": {"name": "Medical Tent", "hp": 350, "cost": {"materials": 45}, "grid": Vector2i(3, 2), "h": 2.6, "heal_zone": true, "tier": 0},
	"radio_station": {"name": "Radio Station", "hp": 800, "cost": {"materials": 0}, "grid": Vector2i(2, 2), "h": 3.4, "radio": true, "tier": 0, "fixed": true},
	"office": {"name": "Command Office", "hp": 900, "cost": {"materials": 0}, "grid": Vector2i(4, 3), "h": 3.6, "office": true, "tier": 0, "fixed": true},
	"shop": {"name": "Quartermaster Shop", "hp": 900, "cost": {"materials": 0}, "grid": Vector2i(5, 3), "h": 3.8, "shop": true, "tier": 0, "fixed": true},
}
const BUILD_ORDER := ["wall", "gate", "sandbags", "wire", "mines", "tank_trap", "mg_nest", "sniper_tower", "at_cannon", "aa_gun", "artillery_pit", "watchtower", "bunker", "repair_station", "scrap_yard", "fuel_refinery", "ammo_factory", "barracks", "generator", "med_tent"]

# ---------------- VEHICLES (buy & place, AI-manned) ----------------
const VEHICLES := {
	"humvee": {"name": "HMMWV (M2 Mount)", "model": "", "hp": 500, "cost": 1800, "faction": "us",
		"gun": "m2_mount", "dps": 24, "range": 130, "soldiers": 2, "tier": 0},
	"bradley": {"name": "M2 Bradley", "model": "us_m2_bradley", "hp": 1400, "cost": 4500, "faction": "us",
		"gun": "bushmaster", "dps": 45, "range": 180, "anti_tank": true, "soldiers": 3, "tier": 1},
	"abrams": {"name": "M1A2 Abrams", "model": "us_m1a2_abrams", "hp": 2600, "cost": 9000, "faction": "us",
		"gun": "120mm", "dmg": 420, "rof": 5.0, "range": 260, "anti_tank": true, "soldiers": 4, "tier": 2},
	"paladin": {"name": "M109 Paladin", "model": "us_m109_paladin", "hp": 900, "cost": 7000, "faction": "us",
		"gun": "155mm", "dmg": 300, "rof": 12.0, "range": 420, "artillery": true, "soldiers": 4, "tier": 2},
	"booker": {"name": "M10 Booker", "model": "us_m10_booker", "hp": 1700, "cost": 6000, "faction": "us",
		"gun": "105mm", "dmg": 300, "rof": 6.0, "range": 240, "anti_tank": true, "soldiers": 4, "tier": 1},
	"sheridan": {"name": "M551 Sheridan", "model": "us_m551_sheridan", "hp": 1100, "cost": 3800, "faction": "us",
		"gun": "152mm", "dmg": 240, "rof": 7.0, "range": 220, "anti_tank": true, "soldiers": 4, "tier": 1},
	"m60": {"name": "M60A3 Patton", "model": "us_m60a3", "hp": 1500, "cost": 4200, "faction": "us",
		"gun": "105mm", "dmg": 280, "rof": 6.5, "range": 230, "anti_tank": true, "soldiers": 4, "tier": 1},
	"littlebird": {"name": "MH-6 Little Bird", "model": "us_mh6_littlebird", "hp": 350, "cost": 3400, "faction": "us",
		"gun": "m2_mount", "dps": 30, "range": 140, "heli": true, "soldiers": 2, "tier": 2},
	"apache": {"name": "AH-64 Apache", "model": "us_ah64_apache", "hp": 900, "cost": 11000, "faction": "us",
		"gun": "30mm", "dps": 60, "range": 240, "anti_tank": true, "heli": true, "rockets": true, "soldiers": 2, "tier": 3},
}

# ---------------- ENEMY UNITS ----------------
const ENEMIES := {
	"rifleman": {"name": "Enemy Rifleman", "hp": 70, "dmg": 8, "rof": 0.5, "range": 90, "speed": 3.2, "coins": 25, "tier": 0},
	"smg": {"name": "Enemy SMG Rusher", "hp": 55, "dmg": 5, "rof": 0.16, "range": 45, "speed": 4.4, "coins": 20, "tier": 0},
	"sniper": {"name": "Enemy Sniper", "hp": 60, "dmg": 34, "rof": 2.4, "range": 240, "speed": 2.6, "coins": 45, "tier": 1},
	"heavy": {"name": "Enemy Heavy", "hp": 220, "dmg": 14, "rof": 0.4, "range": 70, "speed": 2.4, "coins": 70, "tier": 1},
	"at_soldier": {"name": "Enemy AT Soldier", "hp": 90, "dmg": 150, "rof": 6.0, "range": 150, "speed": 2.8, "coins": 90, "rocket": true, "tier": 1},
	"apc": {"name": "BTR-82A", "model": "ru_btr82a", "hp": 1100, "dmg": 26, "rof": 0.2, "range": 130, "speed": 6.0, "coins": 220, "vehicle": true, "tier": 1},
	"btr4": {"name": "BTR-4E", "model": "ru_btr4e", "hp": 1250, "dmg": 30, "rof": 0.18, "range": 140, "speed": 6.2, "coins": 260, "vehicle": true, "tier": 1},
	"tank64": {"name": "T-64B", "model": "ru_t64b", "hp": 2000, "dmg": 380, "rof": 5.5, "range": 200, "speed": 4.6, "coins": 380, "vehicle": true, "anti_tank": true, "tier": 2},
	"tank64bv": {"name": "T-64BV", "model": "ru_t64bv", "hp": 2400, "dmg": 400, "rof": 5.0, "range": 210, "speed": 4.8, "coins": 440, "vehicle": true, "anti_tank": true, "tier": 2},
	"tank84": {"name": "T-84BM", "model": "ru_t84bm", "hp": 3000, "dmg": 460, "rof": 4.5, "range": 230, "speed": 5.2, "coins": 560, "vehicle": true, "anti_tank": true, "tier": 3},
	"arty": {"name": "Russian Artillery", "model": "ru_artillery", "hp": 700, "dmg": 160, "rof": 10.0, "range": 400, "speed": 3.5, "coins": 400, "vehicle": true, "artillery": true, "tier": 2},
	"heli_ka52": {"name": "Ka-52 Alligator", "model": "ru_ka52_alligator", "hp": 800, "dmg": 40, "rof": 0.25, "range": 220, "speed": 14.0, "coins": 600, "heli": true, "tier": 3},
	"heli_su30": {"name": "Su-30 Strike", "model": "ru_su30_flanker", "hp": 600, "dmg": 220, "rof": 8.0, "range": 400, "speed": 30.0, "coins": 700, "jet": true, "tier": 3},
}

# ---------------- SOLDIER HIRE ----------------
const SOLDIER_COST := 350
const MEDIC_COST := 700
const SOLDIER_BASE := {"name": "Rifleman", "hp": 100, "dmg": 10, "rof": 0.45, "range": 95, "speed": 3.4}
const MEDIC := {"name": "Medic", "hp": 90, "heal": 8.0, "range": 14}
const VETERAN_MAX := 5

# ---------------- CHARACTERS ----------------
const CHARACTERS := {
	"general": {"name": "General Halloway", "role": "radio"},
	"friend": {"name": "Danny", "role": "squad"},
	"nurse": {"name": "Cpt. Reyes", "role": "base"},
	"quartermaster": {"name": "Sgt. Braun", "role": "shop"},
	"engineer": {"name": "Chief Wexler", "role": "base"},
	"defector": {"name": "Yuri", "role": "squad"},
	"pilot": {"name": "Stork", "role": "radio"},
	"dog": {"name": "Rusty", "role": "dog"},
}

# ---------------- STORY ----------------
const STORY := [
	{"id": "intro", "act": 1, "kind": "cutscene", "title": "THE DAY IT FELL",
		"text": ["HQ, this is Outpost Hill... we are overrun...", "Say again, Hill? You're breaking up—", "*static*", "...connection lost."],
		"cam": "intro"},
	{"id": "wake", "act": 1, "kind": "cutscene", "title": "AFTERMATH",
		"text": ["Danny: You're awake. Good. Because nothing here works anymore.", "Danny: The radio's dead, the walls are rubble, and half the garrison is gone.",
			"Reyes: I saved what I could. Med tent is up. Don't die on me — I'm low on supplies.", "Braun: Quartermaster's shack still stands. Bring coins, I bring guns. Kill Russians, you get coins. Simple."],
		"cam": "wake"},
	{"id": "m1_first_blood", "act": 1, "kind": "wave", "title": "FIRST BLOOD",
		"brief": ["Braun: Recon says a probing party hits us at dawn. Scrap together a wall or two, kid.", "Danny: I'll cover the west side. You hold the front."],
		"wave": {"inf": 8, "kind": "probe", "night": false},
		"reward": {"coins": 400, "materials": 60},
		"unlock": ["mp5"]},
	{"id": "m2_scavenge", "act": 1, "kind": "field", "title": "SCAVENGE RUN",
		"brief": ["Wexler: The radio transmitter needs a new power cell. I marked three wrecks in the city that might have one.", "Reyes: Take it slow out there. The fog is thick and they patrol in twos."],
		"field": {"salvage_targets": 3, "guards": 6},
		"reward": {"coins": 500, "materials": 40, "fuel": 20},
		"unlock": ["m249"]},
	{"id": "m3_power", "act": 1, "kind": "wave", "title": "HOLD THE LINE",
		"brief": ["Wexler: Cell's in! But I need the generator running and I need TIME — patch the fuel line while I work.", "General (crackle): ...anyone on this frequency... Outpost Hill, do you copy..."],
		"wave": {"inf": 18, "smg": 6, "kind": "assault", "night": true},
		"reward": {"coins": 700, "ammo": 150},
		"unlock": ["at4"]},
	{"id": "m4_contact", "act": 1, "kind": "cutscene", "title": "CONTACT",
		"text": ["*The radio crackles to life — a real voice.*", "General Halloway: OUTPOST HILL! God, it's good to hear a living voice.",
			"General Halloway: Listen carefully. Command thought you were KIA. You are NOT forgotten — but son... they know your name too.", "General Halloway: The enemy wants you alive. That makes you the most important man on this hill.",
			"General Halloway: Stay put, fortify, and we will get you out. Halloway out."],
		"cam": "contact"},
	{"id": "m5_at", "act": 2, "kind": "wave", "title": "ARMOR MOVING IN",
		"brief": ["General Halloway: Satellite shows armor — T-64s — rolling your way. Get AT guns and tank traps on that road.", "Yuri: I was their driver. The T-64 engine deck is thin from behind. Remember that."],
		"wave": {"inf": 20, "apc": 2, "tank": 1, "kind": "assault", "night": false},
		"reward": {"coins": 900, "materials": 80},
		"unlock": ["aa_gun", "artillery_pit"]},
	{"id": "m6_defector", "act": 2, "kind": "field", "title": "THE DEFECTOR",
		"brief": ["Yuri: I can prove myself. There is a forward command post in the city — I know the way in the dark.", "Reyes: If this is a trap, we're all dead. If it's not... their artillery maps are inside."],
		"field": {"stealth": true, "salvage_targets": 1, "guards": 8, "night": true},
		"reward": {"coins": 800},
		"unlock": ["apache"]},
	{"id": "m7_artillery", "act": 2, "kind": "wave", "title": "HELL RAIN",
		"brief": ["General Halloway: They found your position. Everything they have, all at once. This is it, son — the big one.", "Danny: Then let's give them the loudest welcome of their lives!"],
		"wave": {"inf": 40, "heavy": 8, "apc": 3, "tank": 2, "arty": 2, "heli": 1, "kind": "peak", "night": true},
		"reward": {"coins": 1500, "ammo": 300, "materials": 120},
		"unlock": ["barrett"]},
	{"id": "m8_evac", "act": 2, "kind": "cutscene", "title": "EXTRACTION",
		"text": ["Stork: This is Stork, wheels up in ten. LZ is your hill — I'm landing IN the fire, so clear it for me.", "General Halloway: Son... one last thing. The artillery maps Yuri stole — Command wants them. But Wexler is still on the hill...",
			"CHOICE: Board with the maps (leave Wexler's crew to hold out) — or delay the bird and carry Wexler out yourself.", "Danny: Whatever you choose... I'm with you."],
		"cam": "evac"},
	{"id": "end_maps", "act": 2, "kind": "cutscene", "title": "THE PRICE OF DUTY",
		"text": ["The helicopter lifts through the smoke. Below, the hill burns — and holds.", "General Halloway: The maps changed the whole front. You did your duty, soldier.",
			"Danny: ...we left them. We left them and the hill still stands. I hope.", "ENDING: DUTY"],
		"cam": "end"},
	{"id": "end_hero", "act": 2, "kind": "cutscene", "title": "NO ONE LEFT BEHIND",
		"text": ["You carried Wexler through the fire. The helicopter lifts heavy and slow — and full.", "Stork: Nice of you to join us. All souls aboard. Let's go home.",
			"Wexler: ...told you I'd finish the fuel line. Tell the pilot to watch the torque.", "ENDING: NO ONE LEFT BEHIND"],
		"cam": "end"},
]

const SIDE_QUESTS := [
	{"id": "sq_reyes", "giver": "Reyes", "title": "Bandage Run", "text": "Reyes: I'm short on gauze. There's a downed aid chopper east of the walls — grab what's left?", "goal": "salvage", "n": 2, "reward": {"coins": 300}, "refusable": true},
	{"id": "sq_danny", "giver": "Danny", "title": "Old Rivalry", "text": "Danny: Bet you 300 coins you can't drop more Russians than me this next assault.", "goal": "kills", "n": 12, "reward": {"coins": 300}, "refusable": true},
	{"id": "sq_wexler", "giver": "Wexler", "title": "Wire Me Up", "text": "Wexler: Scavenge me 40 more materials and I'll fast-track your turret research.", "goal": "materials", "n": 40, "reward": {"coins": 350, "materials": 30}, "refusable": true},
]

const RADIO_TIPS := [
	"General Halloway: Keep your walls patched. A breach is how outposts die.",
	"Braun: Coins from kills. Missions pay triple. Side jobs pay if you've got the guts.",
	"Wexler: Ammo doesn't walk to turrets by itself. You carry it — or assign a runner.",
	"Reyes: Medics can drag your wounded back. Keep at least one alive.",
	"Rusty: (barks twice at the fog)",
	"General Halloway: Night assaults are their favorite. Watchtowers and flares, son.",
	"Yuri: The enemy probes where your defenses look thin. They watch. They count.",
]

# ---------------- PERFORMANCE ----------------
const ACTIVE_RADIUS := 110.0
const WAKE_RADIUS := 90.0
const MAX_ACTIVE := 60
const FOG_FAR := 260.0
const CHUNK := 40.0
const CHUNK_KEEP := 160.0
const CHUNK_PRELOAD := 190.0
