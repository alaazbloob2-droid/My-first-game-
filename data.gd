class_name Data
## Low-Poly Warfare - all game content lives here.
## Weapons, killstreaks, modes, maps, ranks and bot names.

const WEAPONS := {
	"ar": {
		"name": "R-4 RANGER", "cls": "ASSAULT RIFLE",
		"dmg": 26.0, "hs": 1.6, "rpm": 700.0, "mag": 30, "reserve": 150,
		"reload": 2.1, "auto": true, "pellets": 1, "range": 180.0,
		"spread": 2.6, "ads_spread": 0.35, "recoil": 1.0, "zoom": 1.30,
		"sfx": 0, "kick": 0.9, "scope": false,
	},
	"smg": {
		"name": "V-9 VIPER", "cls": "SMG",
		"dmg": 21.0, "hs": 1.5, "rpm": 900.0, "mag": 32, "reserve": 160,
		"reload": 1.8, "auto": true, "pellets": 1, "range": 110.0,
		"spread": 3.4, "ads_spread": 0.8, "recoil": 0.8, "zoom": 1.20,
		"sfx": 1, "kick": 0.7, "scope": false,
	},
	"shot": {
		"name": "BR-12 BREACHER", "cls": "SHOTGUN",
		"dmg": 13.0, "hs": 1.3, "rpm": 78.0, "mag": 6, "reserve": 36,
		"reload": 2.6, "auto": false, "pellets": 8, "range": 38.0,
		"spread": 6.5, "ads_spread": 4.2, "recoil": 2.6, "zoom": 1.10,
		"sfx": 2, "kick": 1.8, "scope": false,
	},
	"sniper": {
		"name": "LB-338 LONGBOW", "cls": "SNIPER RIFLE",
		"dmg": 95.0, "hs": 2.0, "rpm": 48.0, "mag": 5, "reserve": 30,
		"reload": 3.1, "auto": false, "pellets": 1, "range": 400.0,
		"spread": 7.0, "ads_spread": 0.03, "recoil": 3.4, "zoom": 3.2,
		"sfx": 3, "kick": 2.6, "scope": true,
	},
	"lmg": {
		"name": "G-60 GRINDER", "cls": "LMG",
		"dmg": 29.0, "hs": 1.5, "rpm": 570.0, "mag": 100, "reserve": 200,
		"reload": 4.3, "auto": true, "pellets": 1, "range": 200.0,
		"spread": 3.8, "ads_spread": 0.7, "recoil": 1.35, "zoom": 1.25,
		"sfx": 4, "kick": 1.2, "scope": false,
	},
	"pistol": {
		"name": "P-9 SIDEARM", "cls": "PISTOL",
		"dmg": 24.0, "hs": 1.7, "rpm": 420.0, "mag": 12, "reserve": 60,
		"reload": 1.5, "auto": false, "pellets": 1, "range": 90.0,
		"spread": 2.2, "ads_spread": 0.5, "recoil": 0.9, "zoom": 1.15,
		"sfx": 5, "kick": 0.8, "scope": false,
	},
}

const PRIMARIES := ["ar", "smg", "shot", "sniper", "lmg"]
const SECONDARIES := ["pistol"]

# Attachments - per-slot options. "fits" lists compatible weapon ids.
# stats are multiplicative modifiers applied on top of base weapon data.
const ATTACHMENTS := {
	"optic": {
		"order": ["iron", "red_dot", "acog", "sniper_scope"],
		"iron": {"name": "IRON SIGHTS", "desc": "Standard sights.", "zoom": 1.0, "fits": "all"},
		"red_dot": {"name": "K-9 RED DOT", "desc": "Clean 1x sight - crisp target picture.", "zoom": 1.12, "fits": ["ar", "smg", "shot", "lmg", "pistol"]},
		"acog": {"name": "VK-4 ACOG", "desc": "4x magnified combat optic.", "zoom": 1.85, "fits": ["ar", "lmg"]},
		"sniper_scope": {"name": "LB-8x LONGSHOT", "desc": "8x mil-dot scope.", "zoom": 2.2, "fits": ["sniper"], "scope": true},
	},
	"muzzle": {
		"order": ["none", "comp", "suppressor"],
		"none": {"name": "BARREL", "desc": "Factory muzzle.", "fits": "all"},
		"comp": {"name": "COMPENSATOR", "desc": "-18% recoil.", "recoil": 0.82, "fits": "all"},
		"suppressor": {"name": "SUPPRESSOR", "desc": "Quieter shots, hides muzzle flash.", "recoil": 0.92, "stealth": true, "fits": "all"},
	},
	"grip": {
		"order": ["none", "vert_grip", "ranger"],
		"none": {"name": "NO GRIP", "desc": "No underbarrel.", "fits": "all"},
		"vert_grip": {"name": "VERTICAL GRIP", "desc": "-12% recoil, steadier ADS.", "recoil": 0.88, "fits": ["ar", "smg", "lmg"]},
		"ranger": {"name": "RANGER GRIP", "desc": "-20% recoil while moving.", "recoil": 0.80, "fits": ["ar", "smg", "shot", "lmg"]},
	},
	"mag": {
		"order": ["std", "ext"],
		"std": {"name": "STANDARD MAG", "desc": "Factory magazine.", "fits": "all"},
		"ext": {"name": "EXTENDED MAG", "desc": "+45% mag size, slower reload.", "mag": 1.45, "reload": 1.15, "fits": "all"},
	},
	"stock": {
		"order": ["std", "heavy"],
		"std": {"name": "STANDARD STOCK", "desc": "Factory stock.", "fits": "all"},
		"heavy": {"name": "HEAVY STOCK", "desc": "-10% recoil, -4% move speed.", "recoil": 0.90, "speed": 0.96, "fits": ["ar", "sniper", "lmg"]},
	},
}
const ATT_SLOTS := ["optic", "muzzle", "grip", "mag", "stock"]

# Killstreaks: armed after N kills without dying. Press 3 / 4 / 5 to call in.
const STREAKS := [
	{"id": "ammo", "name": "AMMO DROP", "need": 3, "desc": "Resupply all ammunition + grenades."},
	{"id": "uav", "name": "UAV RECON", "need": 4, "desc": "Reveal every enemy on the minimap for 25 s."},
	{"id": "strike", "name": "AIRSTRIKE", "need": 6, "desc": "Mark a target - jets carpet-bomb the area."},
	{"id": "heli", "name": "ATTACK HELI", "need": 8, "desc": "An armed helicopter patrols and fires for 40 s."},
]

const MODES := {
	"tdm": {"name": "TEAM DEATHMATCH", "limit": 40, "time": 600, "teams": true, "desc": "First squad to 40 eliminations wins."},
	"ffa": {"name": "FREE-FOR-ALL", "limit": 20, "time": 600, "teams": false, "desc": "Everyone for themselves - 20 eliminations wins."},
	"dom": {"name": "DOMINATION", "limit": 150, "time": 720, "teams": true, "desc": "Hold flags A, B and C to earn ticks. 150 points wins."},
}
const MODE_ORDER := ["tdm", "ffa", "dom"]

const MAPS := {
	"outpost": {
		"name": "DUST OUTPOST", "desc": "Sun-baked desert compound - long sightlines.", "ground_tex": "sand", "size": 210.0, "blocks": 6,
		"pal": {
			"ground": Color(0.76, 0.66, 0.47), "road": Color(0.55, 0.47, 0.33),
			"bld_a": Color(0.82, 0.72, 0.54), "bld_b": Color(0.66, 0.55, 0.39),
			"trim": Color(0.42, 0.34, 0.24), "prop": Color(0.55, 0.42, 0.28),
			"sky_hi": Color(0.55, 0.68, 0.82), "sky_lo": Color(0.93, 0.82, 0.62),
			"fog": Color(0.85, 0.74, 0.55), "sun": Color(1.0, 0.92, 0.75),
			"sun_dir": Vector3(-0.5, -0.75, 0.35), "energy": 1.25,
		},
	},
	"yard": {
		"name": "CONTAINER YARD", "desc": "Tight industrial yard - close-quarters fights.", "ground_tex": "asphalt", "size": 190.0, "blocks": 5,
		"pal": {
			"ground": Color(0.42, 0.44, 0.46), "road": Color(0.30, 0.31, 0.33),
			"bld_a": Color(0.52, 0.54, 0.56), "bld_b": Color(0.40, 0.42, 0.45),
			"trim": Color(0.28, 0.30, 0.32), "prop": Color(0.62, 0.36, 0.22),
			"sky_hi": Color(0.45, 0.52, 0.60), "sky_lo": Color(0.72, 0.72, 0.70),
			"fog": Color(0.58, 0.60, 0.62), "sun": Color(0.95, 0.93, 0.85),
			"sun_dir": Vector3(0.4, -0.8, -0.3), "energy": 1.0,
		},
	},
	"rubble": {
		"name": "RUBBLE DISTRICT", "desc": "Bombed-out city blocks - vertical cover everywhere.", "ground_tex": "rock", "size": 230.0, "blocks": 7,
		"pal": {
			"ground": Color(0.47, 0.45, 0.42), "road": Color(0.33, 0.32, 0.31),
			"bld_a": Color(0.58, 0.55, 0.50), "bld_b": Color(0.44, 0.42, 0.40),
			"trim": Color(0.30, 0.29, 0.28), "prop": Color(0.52, 0.48, 0.44),
			"sky_hi": Color(0.50, 0.42, 0.42), "sky_lo": Color(0.85, 0.62, 0.45),
			"fog": Color(0.62, 0.50, 0.44), "sun": Color(1.0, 0.72, 0.5),
			"sun_dir": Vector3(-0.7, -0.55, -0.4), "energy": 1.15,
		},
	},
}
const MAP_ORDER := ["outpost", "yard", "rubble"]

# Account levels: xp thresholds. Level 1 starts at 0.
static func level_of(xp: int) -> int:
	var lvl := 1
	var need := 0
	for i in range(1, 40):
		need += 400 + (i - 1) * 250
		if xp >= need:
			lvl = i + 1
		else:
			break
	return lvl

static func xp_for_level(lvl: int) -> int:
	var need := 0
	for i in range(1, maxi(lvl, 1)):
		need += 400 + (i - 1) * 250
	return need

const RANK_NAMES := [
	"RECRUIT", "PRIVATE", "CORPORAL", "SERGEANT", "STAFF SGT",
	"GUNNERY SGT", "LIEUTENANT", "CAPTAIN", "MAJOR", "COLONEL",
	"COMMANDER", "BRIGADIER", "GENERAL", "COMMANDANT", "WARLORD",
	"REAPER", "GHOST", "VIPER", "RAVEN", "LEGEND",
]

const BOT_NAMES := [
	"Viper", "Reaper", "Ghost", "Frost", "Havoc", "Bishop", "Rook",
	"Jackal", "Mantis", "Nomad", "Titan", "Wraith", "Cobra", "Sable",
	"Drifter", "Hound", "Onyx", "Pyro", "Slate", "Talon", "Vega",
	"Wolfe", "Zulu", "Ash", "Brick", "Cinder", "Dice", "Echo",
	"Flint", "Gauge", "Hex", "Ivory", "Jinx", "Kilo", "Lurch",
	"Moose", "Nyx", "Orbit", "Pike", "Quill",
]
