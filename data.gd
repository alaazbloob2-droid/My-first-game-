class_name GameData
## Panzerwagen content database.
## Real WWII tanks, armor plates, internal modules, crew and shells.
## Local tank space: +X right, +Y up, +Z forward. Origin sits on the ground under the hull center.
## Turret-local entries are relative to the turret pivot and rotate with the turret.
## Plate boxes are collision + visual armor; thickness is real rolled homogeneous armor mm.
## "model" / "model_scale" select the imported GLB asset and its ground scale.
## Tier 1: Panzer 38(t) vs T-70. Tier 3 (win 3 battles to unlock): Panther vs T-34-85.

const GRID_MINOR := 10.0
const GRID_MAJOR := 50.0

const TANK_ORDER := ["pz38t", "t70", "panther", "t34"]

# ------------------------------------------------------------------ shells ---

const SHELLS := {
	"ap37": {
		"name": "3.7 cm PzGr. (AP)",
		"short": "AP",
		"type": "ap",
		"caliber": 37.0,
		"vel": 780.0,
		"mass_kg": 0.69,
		"pen_10m": 48.0,
		"pen_500m": 38.0,
		"pen_range_scale": 900.0,
		"normalize": 4.0,
		"roll": 0.06,
		"damage": 65.0,
		"spall_factor": 0.65,
		"tracer": Color(1.0, 0.95, 0.72),
	},
	"he37": {
		"name": "3.7 cm SprGr. (HE)",
		"short": "HE",
		"type": "he",
		"caliber": 37.0,
		"vel": 700.0,
		"mass_kg": 0.62,
		"pen": 8.0,
		"blast_radius": 1.5,
		"roll": 0.0,
		"damage": 55.0,
		"tracer": Color(1.0, 0.70, 0.40),
	},
	"ap45": {
		"name": "45 mm BR-240SP (AP)",
		"short": "AP",
		"type": "ap",
		"caliber": 45.0,
		"vel": 760.0,
		"mass_kg": 1.43,
		"pen_10m": 62.0,
		"pen_500m": 50.0,
		"pen_range_scale": 900.0,
		"normalize": 4.0,
		"roll": 0.06,
		"damage": 80.0,
		"spall_factor": 0.70,
		"tracer": Color(1.0, 0.93, 0.55),
	},
	"he45": {
		"name": "45 mm O-240 (HE)",
		"short": "HE",
		"type": "he",
		"caliber": 45.0,
		"vel": 360.0,
		"mass_kg": 2.4,
		"pen": 12.0,
		"blast_radius": 1.9,
		"roll": 0.0,
		"damage": 75.0,
		"tracer": Color(1.0, 0.65, 0.35),
	},
	"ap75": {
		"name": "7.5 cm PzGr.39/42",
		"short": "AP",
		"type": "ap",
		"caliber": 75.0,
		"vel": 700.0,
		"mass_kg": 6.8,
		"pen_10m": 180.0,
		"pen_500m": 150.0,
		"pen_range_scale": 900.0,
		"normalize": 5.0,
		"roll": 0.08,
		"damage": 210.0,
		"spall_factor": 0.75,
		"tracer": Color(1.0, 0.92, 0.55),
	},
	"he75": {
		"name": "7.5 cm SprGr.42",
		"short": "HE",
		"type": "he",
		"caliber": 75.0,
		"vel": 380.0,
		"mass_kg": 5.7,
		"pen": 26.0,
		"blast_radius": 5.0,
		"roll": 0.0,
		"damage": 185.0,
		"tracer": Color(1.0, 0.62, 0.30),
	},
	"ap85": {
		"name": "85 mm BR-365",
		"short": "AP",
		"type": "ap",
		"caliber": 85.0,
		"vel": 640.0,
		"mass_kg": 9.0,
		"pen_10m": 130.0,
		"pen_500m": 104.0,
		"pen_range_scale": 800.0,
		"normalize": 4.0,
		"roll": 0.08,
		"damage": 230.0,
		"spall_factor": 0.75,
		"tracer": Color(1.0, 0.90, 0.50),
	},
	"he85": {
		"name": "85 mm O-365",
		"short": "HE",
		"type": "he",
		"caliber": 85.0,
		"vel": 300.0,
		"mass_kg": 9.0,
		"pen": 30.0,
		"blast_radius": 5.5,
		"roll": 0.0,
		"damage": 200.0,
		"tracer": Color(1.0, 0.62, 0.30),
	},
}

const GUNS := {
	"kwk38": {
		"name": "3.7 cm KwK 38(t) L/47",
		"length": 2.4,
		"barrel_d": 0.055,
		"mantlet": true,
		"traverse_speed": 24.0,
		"traverse_accel": 110.0,
		"elev_min": -8.0,
		"elev_max": 20.0,
		"elev_speed": 26.0,
		"reload": 4.0,
		"shells": ["ap37", "he37"],
		"muzzle_offset": 0.10,
	},
	"zis20k": {
		"name": "45 mm 20-K mod. 1938",
		"length": 2.6,
		"barrel_d": 0.065,
		"mantlet": true,
		"traverse_speed": 18.0,
		"traverse_accel": 80.0,
		"elev_min": -6.0,
		"elev_max": 22.0,
		"elev_speed": 20.0,
		"reload": 5.2,
		"shells": ["ap45", "he45"],
		"muzzle_offset": 0.12,
	},
	"gun75": {
		"name": "7.5 cm KwK 42 L/70",
		"length": 4.5,
		"barrel_d": 0.09,
		"mantlet": true,
		"traverse_speed": 26.0,
		"traverse_accel": 110.0,
		"elev_min": -8.0,
		"elev_max": 18.0,
		"elev_speed": 22.0,
		"reload": 7.4,
		"shells": ["ap75", "he75"],
		"muzzle_offset": 0.20,
	},
	"gun85": {
		"name": "85 mm ZiS-S-53",
		"length": 3.9,
		"barrel_d": 0.10,
		"mantlet": true,
		"traverse_speed": 20.0,
		"traverse_accel": 80.0,
		"elev_min": -5.0,
		"elev_max": 22.0,
		"elev_speed": 15.0,
		"reload": 6.9,
		"shells": ["ap85", "he85"],
		"muzzle_offset": 0.18,
	},
}

# ------------------------------------------------------------------- tanks ---

const TANKS := {
	"pz38t": {
		"name": "Panzer 38(t) Ausf. E/F",
		"role": "Light tank",
		"tier": 1,
		"unlock_wins": 0,
		"nation": "Germany",
		"desc": "Czech-built starter light. Fast, reliable and nimble, but the 3.7 cm gun barely scratches medium armor and the riveted 30 mm plates are paper.",
		"stats": {"firepower": 0.25, "armor": 0.2, "mobility": 0.75},
		"model": "pz38t",
		"model_scale": 0.33,
		"style": "pz38t",
		"hull": {
			"width": 3.4,
			"length": 4.9,
			"bottom": 0.15,
			"top": 1.36,
		},
		"turret": {
			"pivot": Vector3(0.0, 1.27, -0.12),
			"radius": 1.45,
			"height": 0.10,
		},
		"gun": "kwk38",
		"max_speed": 11.6,
		"accel": 3.2,
		"brake": 6.0,
		"track_width": 2.6,
		"colors": {
			"hull": Color(0.47, 0.47, 0.44),
			"hull_dark": Color(0.34, 0.34, 0.32),
			"turret": Color(0.49, 0.49, 0.46),
			"track": Color(0.16, 0.16, 0.15),
			"wheel": Color(0.25, 0.25, 0.22),
			"accent": Color(0.66, 0.62, 0.50),
		},
		"plates": [
			{"id": "glacis_low", "label": "Lower glacis", "thick": 30.0, "zone": "front",
				"pos": Vector3(0, 0.40, 2.45), "size": Vector3(3.4, 0.60, 0.12), "rot": Vector3(20, 0, 0)},
			{"id": "glacis_up", "label": "Upper glacis", "thick": 30.0, "zone": "front",
				"pos": Vector3(0, 0.90, 2.10), "size": Vector3(3.4, 1.00, 0.14), "rot": Vector3(50, 0, 0)},
			{"id": "roof", "label": "Hull roof", "thick": 10.0, "zone": "top",
				"pos": Vector3(0, 1.37, 0), "size": Vector3(3.4, 0.10, 4.8)},
			{"id": "floor", "label": "Hull floor", "thick": 10.0, "zone": "bottom",
				"pos": Vector3(0, 0.14, 0), "size": Vector3(3.4, 0.10, 4.9)},
			{"id": "side_l", "label": "Left hull side", "thick": 15.0, "zone": "side",
				"pos": Vector3(-1.71, 0.75, 0), "size": Vector3(0.14, 1.20, 4.8)},
			{"id": "side_r", "label": "Right hull side", "thick": 15.0, "zone": "side",
				"pos": Vector3(1.71, 0.75, 0), "size": Vector3(0.14, 1.20, 4.8)},
			{"id": "rear", "label": "Hull rear", "thick": 12.0, "zone": "rear",
				"pos": Vector3(0, 0.75, -2.42), "size": Vector3(3.4, 1.20, 0.12), "rot": Vector3(15, 0, 0)},
		],
		"turret_plates": [
			{"id": "tur_front", "label": "Turret front", "thick": 25.0, "zone": "front",
				"pos": Vector3(0, 0.0, 1.42), "size": Vector3(2.2, 0.55, 0.16)},
			{"id": "mantlet", "label": "Gun mantlet", "thick": 35.0, "zone": "front",
				"pos": Vector3(0, 0.03, 1.48), "size": Vector3(1.0, 0.45, 0.26)},
			{"id": "tur_side_l", "label": "Turret left", "thick": 15.0, "zone": "side",
				"pos": Vector3(-1.24, 0.0, 0), "size": Vector3(0.12, 0.50, 2.9)},
			{"id": "tur_side_r", "label": "Turret right", "thick": 15.0, "zone": "side",
				"pos": Vector3(1.24, 0.0, 0), "size": Vector3(0.12, 0.50, 2.9)},
			{"id": "tur_rear", "label": "Turret rear", "thick": 15.0, "zone": "rear",
				"pos": Vector3(0, 0.0, -1.44), "size": Vector3(2.2, 0.50, 0.14)},
			{"id": "tur_roof", "label": "Turret roof", "thick": 10.0, "zone": "top",
				"pos": Vector3(0, 0.27, 0), "size": Vector3(2.3, 0.10, 3.0)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.30, 0.44, 0), "size": Vector3(0.70, 0.90, 4.95)},
			{"id": "track_r", "pos": Vector3(1.30, 0.44, 0), "size": Vector3(0.70, 0.90, 4.95)},
		],
		"modules": [
			{"id": "transmission", "name": "Transmission", "short": "TRAN", "hp": 30, "repair": 11.0,
				"pos": Vector3(0, 0.70, 1.75), "size": Vector3(1.4, 0.50, 0.9), "turret": false},
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 40, "repair": 14.0,
				"pos": Vector3(0, 0.75, -1.65), "size": Vector3(1.6, 0.70, 1.3), "turret": false},
			{"id": "fuel_l", "name": "Left fuel tank", "short": "FUEL", "hp": 30, "repair": 0.0,
				"pos": Vector3(-1.15, 0.65, -0.40), "size": Vector3(0.60, 0.50, 1.2), "turret": false},
			{"id": "fuel_r", "name": "Right fuel tank", "short": "FUEL", "hp": 30, "repair": 0.0,
				"pos": Vector3(1.15, 0.65, -0.40), "size": Vector3(0.60, 0.50, 1.2), "turret": false},
			{"id": "ammo", "name": "Ammo rack", "short": "RACK", "hp": 40, "repair": 0.0,
				"pos": Vector3(0, 0.50, -0.80), "size": Vector3(1.3, 0.40, 1.3), "turret": false},
			{"id": "ring", "name": "Turret ring", "short": "RING", "hp": 30, "repair": 9.0,
				"pos": Vector3(0, 1.27, -0.12), "size": Vector3(2.3, 0.14, 2.3), "turret": false},
			{"id": "optics", "name": "Gunner optics", "short": "OPTC", "hp": 20, "repair": 7.0,
				"pos": Vector3(0.35, 1.42, 0.38), "size": Vector3(0.32, 0.24, 0.38), "turret": true},
			{"id": "radio", "name": "Radio", "short": "RDIO", "hp": 24, "repair": 8.0,
				"pos": Vector3(-0.50, 1.00, 1.40), "size": Vector3(0.45, 0.32, 0.40), "turret": false},
			{"id": "periscope", "name": "Driver periscope", "short": "PRSC", "hp": 20, "repair": 6.0,
				"pos": Vector3(-0.50, 1.10, 1.80), "size": Vector3(0.36, 0.20, 0.26), "turret": false},
			{"id": "breech", "name": "Gun breech", "short": "BRCH", "hp": 34, "repair": 12.0,
				"pos": Vector3(0, 1.27, 0.58), "size": Vector3(0.60, 0.40, 0.90), "turret": true},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD",
				"pos": Vector3(0.50, 1.27, -0.42), "size": Vector3(0.44, 0.50, 0.44), "turret": true},
			{"id": "gunner", "name": "Gunner", "short": "GUN",
				"pos": Vector3(-0.50, 1.27, 0.18), "size": Vector3(0.44, 0.50, 0.44), "turret": true},
			{"id": "driver", "name": "Driver", "short": "DRI",
				"pos": Vector3(-0.65, 0.85, 1.55), "size": Vector3(0.48, 0.58, 0.48), "turret": false},
			{"id": "loader", "name": "Loader", "short": "LOD",
				"pos": Vector3(0.0, 1.27, -0.72), "size": Vector3(0.46, 0.50, 0.46), "turret": true},
		],
	},
	"t70": {
		"name": "T-70B",
		"role": "Light tank",
		"tier": 1,
		"unlock_wins": 0,
		"nation": "USSR",
		"desc": "Soviet two-man light with a punchy 45 mm gun and sloped front armor. Cramped, one-eyed turret and thin sides punish carelessness.",
		"stats": {"firepower": 0.35, "armor": 0.25, "mobility": 0.8},
		"model": "t70",
		"model_scale": 0.30,
		"style": "t70",
		"hull": {
			"width": 3.3,
			"length": 4.5,
			"bottom": 0.14,
			"top": 1.49,
		},
		"turret": {
			"pivot": Vector3(0.0, 1.38, 0.0),
			"radius": 0.9,
			"height": 0.35,
		},
		"gun": "zis20k",
		"max_speed": 12.5,
		"accel": 3.6,
		"brake": 6.0,
		"track_width": 2.36,
		"colors": {
			"hull": Color(0.30, 0.38, 0.27),
			"hull_dark": Color(0.22, 0.28, 0.20),
			"turret": Color(0.32, 0.40, 0.28),
			"track": Color(0.15, 0.15, 0.14),
			"wheel": Color(0.22, 0.23, 0.20),
			"accent": Color(0.70, 0.25, 0.20),
		},
		"plates": [
			{"id": "glacis_low", "label": "Lower glacis", "thick": 45.0, "zone": "front",
				"pos": Vector3(0, 0.42, 2.25), "size": Vector3(3.3, 0.60, 0.12), "rot": Vector3(30, 0, 0)},
			{"id": "glacis_up", "label": "Upper glacis", "thick": 35.0, "zone": "front",
				"pos": Vector3(0, 1.00, 1.95), "size": Vector3(3.3, 1.25, 0.14), "rot": Vector3(60, 0, 0)},
			{"id": "roof", "label": "Hull roof", "thick": 10.0, "zone": "top",
				"pos": Vector3(0, 1.50, 0), "size": Vector3(3.3, 0.10, 4.4)},
			{"id": "floor", "label": "Hull floor", "thick": 10.0, "zone": "bottom",
				"pos": Vector3(0, 0.13, 0), "size": Vector3(3.3, 0.10, 4.5)},
			{"id": "side_l", "label": "Left hull side", "thick": 15.0, "zone": "side",
				"pos": Vector3(-1.66, 0.80, 0), "size": Vector3(0.14, 1.30, 4.4)},
			{"id": "side_r", "label": "Right hull side", "thick": 15.0, "zone": "side",
				"pos": Vector3(1.66, 0.80, 0), "size": Vector3(0.14, 1.30, 4.4)},
			{"id": "rear", "label": "Hull rear", "thick": 25.0, "zone": "rear",
				"pos": Vector3(0, 0.80, -2.20), "size": Vector3(3.3, 1.30, 0.12), "rot": Vector3(25, 0, 0)},
		],
		"turret_plates": [
			{"id": "tur_front", "label": "Turret front", "thick": 35.0, "zone": "front",
				"pos": Vector3(0, 0.05, 0.68), "size": Vector3(1.3, 0.75, 0.16)},
			{"id": "mantlet", "label": "Gun mantlet", "thick": 45.0, "zone": "front",
				"pos": Vector3(0, 0.05, 0.75), "size": Vector3(0.75, 0.50, 0.24)},
			{"id": "tur_side_l", "label": "Turret left", "thick": 15.0, "zone": "side",
				"pos": Vector3(-0.79, 0.05, 0), "size": Vector3(0.12, 0.80, 1.5)},
			{"id": "tur_side_r", "label": "Turret right", "thick": 15.0, "zone": "side",
				"pos": Vector3(0.79, 0.05, 0), "size": Vector3(0.12, 0.80, 1.5)},
			{"id": "tur_rear", "label": "Turret rear", "thick": 15.0, "zone": "rear",
				"pos": Vector3(0, 0.05, -0.75), "size": Vector3(1.3, 0.80, 0.14)},
			{"id": "tur_roof", "label": "Turret roof", "thick": 10.0, "zone": "top",
				"pos": Vector3(0, 0.63, 0), "size": Vector3(1.5, 0.10, 1.6)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.18, 0.40, 0), "size": Vector3(0.64, 0.85, 4.5)},
			{"id": "track_r", "pos": Vector3(1.18, 0.40, 0), "size": Vector3(0.64, 0.85, 4.5)},
		],
		"modules": [
			{"id": "transmission", "name": "Transmission", "short": "TRAN", "hp": 30, "repair": 11.0,
				"pos": Vector3(0, 0.75, 1.60), "size": Vector3(1.4, 0.55, 0.9), "turret": false},
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 42, "repair": 14.0,
				"pos": Vector3(0, 0.80, -1.55), "size": Vector3(1.6, 0.75, 1.4), "turret": false},
			{"id": "fuel_l", "name": "Left fuel tank", "short": "FUEL", "hp": 28, "repair": 0.0,
				"pos": Vector3(-1.10, 0.70, -0.40), "size": Vector3(0.65, 0.55, 1.2), "turret": false},
			{"id": "fuel_r", "name": "Right fuel tank", "short": "FUEL", "hp": 28, "repair": 0.0,
				"pos": Vector3(1.10, 0.70, -0.40), "size": Vector3(0.65, 0.55, 1.2), "turret": false},
			{"id": "ammo", "name": "Ammo rack", "short": "RACK", "hp": 38, "repair": 0.0,
				"pos": Vector3(0, 0.55, -0.75), "size": Vector3(1.3, 0.45, 1.3), "turret": false},
			{"id": "ring", "name": "Turret ring", "short": "RING", "hp": 28, "repair": 9.0,
				"pos": Vector3(0, 1.38, 0), "size": Vector3(1.6, 0.14, 1.6), "turret": false},
			{"id": "optics", "name": "Gunner optics", "short": "OPTC", "hp": 20, "repair": 7.0,
				"pos": Vector3(0.18, 1.55, 0.35), "size": Vector3(0.30, 0.24, 0.36), "turret": true},
			{"id": "radio", "name": "Radio", "short": "RDIO", "hp": 22, "repair": 8.0,
				"pos": Vector3(-0.50, 1.10, 1.30), "size": Vector3(0.45, 0.32, 0.40), "turret": false},
			{"id": "periscope", "name": "Driver periscope", "short": "PRSC", "hp": 20, "repair": 6.0,
				"pos": Vector3(-0.50, 1.20, 1.70), "size": Vector3(0.36, 0.20, 0.26), "turret": false},
			{"id": "breech", "name": "Gun breech", "short": "BRCH", "hp": 32, "repair": 12.0,
				"pos": Vector3(0, 1.38, 0.25), "size": Vector3(0.50, 0.35, 0.60), "turret": true},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD",
				"pos": Vector3(0.28, 1.33, -0.25), "size": Vector3(0.40, 0.45, 0.40), "turret": true},
			{"id": "gunner", "name": "Gunner", "short": "GUN",
				"pos": Vector3(-0.28, 1.33, 0.20), "size": Vector3(0.40, 0.45, 0.40), "turret": true},
			{"id": "driver", "name": "Driver", "short": "DRI",
				"pos": Vector3(-0.65, 0.95, 1.45), "size": Vector3(0.48, 0.58, 0.48), "turret": false},
			{"id": "loader", "name": "Loader", "short": "LOD",
				"pos": Vector3(0.0, 1.30, -0.30), "size": Vector3(0.42, 0.45, 0.42), "turret": true},
		],
	},
	"panther": {
		"name": "Panther Ausf. G",
		"role": "Medium tank",
		"tier": 3,
		"unlock_wins": 3,
		"nation": "Germany",
		"desc": "The 7.5 cm L/70 sniper. 80 mm glacis at 55 degrees bounces almost anything head-on - flank it or die.",
		"stats": {"firepower": 0.9, "armor": 0.55, "mobility": 0.68},
		"model": "panther",
		"model_scale": 0.4462,
		"style": "panther",
		"hull": {
			"width": 4.56,
			"length": 6.5,
			"bottom": 0.19,
			"top": 1.45,
		},
		"turret": {
			"pivot": Vector3(0.0, 1.66, -0.69),
			"radius": 1.3,
			"height": 1.0,
		},
		"gun": "gun75",
		"max_speed": 13.0,
		"accel": 2.4,
		"brake": 5.5,
		"track_width": 3.52,
		"colors": {
			"hull": Color(0.55, 0.48, 0.30),
			"hull_dark": Color(0.40, 0.34, 0.22),
			"turret": Color(0.58, 0.51, 0.32),
			"track": Color(0.16, 0.16, 0.15),
			"wheel": Color(0.25, 0.25, 0.22),
			"accent": Color(0.72, 0.66, 0.45),
		},
		"plates": [
			{"id": "glacis_low", "label": "Lower glacis", "thick": 60.0, "zone": "front",
				"pos": Vector3(0, 0.60, 3.02), "size": Vector3(4.56, 0.75, 0.14), "rot": Vector3(50, 0, 0)},
			{"id": "glacis_up", "label": "Upper glacis", "thick": 80.0, "zone": "front",
				"pos": Vector3(0, 1.10, 2.55), "size": Vector3(4.56, 1.30, 0.14), "rot": Vector3(55, 0, 0)},
			{"id": "roof", "label": "Hull roof", "thick": 16.0, "zone": "top",
				"pos": Vector3(0, 1.46, 0), "size": Vector3(4.56, 0.10, 6.3)},
			{"id": "floor", "label": "Hull floor", "thick": 16.0, "zone": "bottom",
				"pos": Vector3(0, 0.18, 0), "size": Vector3(4.56, 0.10, 6.4)},
			{"id": "side_l", "label": "Left hull side", "thick": 40.0, "zone": "side",
				"pos": Vector3(-2.29, 0.82, 0), "size": Vector3(0.14, 1.30, 6.3)},
			{"id": "side_r", "label": "Right hull side", "thick": 40.0, "zone": "side",
				"pos": Vector3(2.29, 0.82, 0), "size": Vector3(0.14, 1.30, 6.3)},
			{"id": "rear", "label": "Hull rear", "thick": 40.0, "zone": "rear",
				"pos": Vector3(0, 0.85, -3.16), "size": Vector3(4.56, 1.30, 0.14), "rot": Vector3(30, 0, 0)},
		],
		"turret_plates": [
			{"id": "tur_front", "label": "Turret front", "thick": 100.0, "zone": "front",
				"pos": Vector3(0, 0.35, 1.15), "size": Vector3(2.0, 1.20, 0.18), "rot": Vector3(10, 0, 0)},
			{"id": "mantlet", "label": "Gun mantlet", "thick": 110.0, "zone": "front",
				"pos": Vector3(0, 0.15, 1.20), "size": Vector3(1.1, 0.70, 0.30)},
			{"id": "tur_side_l", "label": "Turret left", "thick": 45.0, "zone": "side",
				"pos": Vector3(-1.02, 0.45, -0.05), "size": Vector3(0.14, 1.50, 2.3), "rot": Vector3(0, -20, 0)},
			{"id": "tur_side_r", "label": "Turret right", "thick": 45.0, "zone": "side",
				"pos": Vector3(1.02, 0.45, -0.05), "size": Vector3(0.14, 1.50, 2.3), "rot": Vector3(0, 20, 0)},
			{"id": "tur_rear", "label": "Turret rear", "thick": 45.0, "zone": "rear",
				"pos": Vector3(0, 0.45, -1.15), "size": Vector3(2.0, 1.50, 0.16)},
			{"id": "tur_roof", "label": "Turret roof", "thick": 30.0, "zone": "top",
				"pos": Vector3(0, 1.20, -0.05), "size": Vector3(2.0, 0.12, 2.3)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.76, 0.58, 0), "size": Vector3(0.92, 1.20, 6.7)},
			{"id": "track_r", "pos": Vector3(1.76, 0.58, 0), "size": Vector3(0.92, 1.20, 6.7)},
		],
		"modules": [
			{"id": "transmission", "name": "Transmission", "short": "TRAN", "hp": 46, "repair": 12.0,
				"pos": Vector3(0, 0.85, 2.30), "size": Vector3(1.8, 0.60, 1.3), "turret": false},
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 66, "repair": 15.0,
				"pos": Vector3(0, 0.85, -1.95), "size": Vector3(2.2, 0.80, 2.0), "turret": false},
			{"id": "fuel_l", "name": "Left fuel tank", "short": "FUEL", "hp": 40, "repair": 0.0,
				"pos": Vector3(-1.55, 0.75, -0.60), "size": Vector3(0.80, 0.60, 1.8), "turret": false},
			{"id": "fuel_r", "name": "Right fuel tank", "short": "FUEL", "hp": 40, "repair": 0.0,
				"pos": Vector3(1.55, 0.75, -0.60), "size": Vector3(0.80, 0.60, 1.8), "turret": false},
			{"id": "ammo", "name": "Ammo rack", "short": "RACK", "hp": 55, "repair": 0.0,
				"pos": Vector3(0, 0.55, -1.30), "size": Vector3(1.8, 0.45, 1.9), "turret": false},
			{"id": "ring", "name": "Turret ring", "short": "RING", "hp": 42, "repair": 10.0,
				"pos": Vector3(0, 1.66, -0.69), "size": Vector3(2.2, 0.16, 2.2), "turret": false},
			{"id": "optics", "name": "Gunner optics", "short": "OPTC", "hp": 26, "repair": 8.0,
				"pos": Vector3(0.50, 2.81, 0.06), "size": Vector3(0.36, 0.26, 0.42), "turret": true},
			{"id": "radio", "name": "Radio", "short": "RDIO", "hp": 32, "repair": 9.0,
				"pos": Vector3(-0.60, 1.10, 2.20), "size": Vector3(0.5, 0.36, 0.44), "turret": false},
			{"id": "periscope", "name": "Driver periscope", "short": "PRSC", "hp": 26, "repair": 7.0,
				"pos": Vector3(-0.60, 1.20, 2.60), "size": Vector3(0.4, 0.22, 0.28), "turret": false},
			{"id": "breech", "name": "Gun breech", "short": "BRCH", "hp": 48, "repair": 13.0,
				"pos": Vector3(0, 1.74, 0.25), "size": Vector3(0.75, 0.50, 1.2), "turret": true},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD",
				"pos": Vector3(0.42, 2.71, -1.04), "size": Vector3(0.48, 0.60, 0.48), "turret": true},
			{"id": "gunner", "name": "Gunner", "short": "GUN",
				"pos": Vector3(-0.42, 2.66, -0.39), "size": Vector3(0.48, 0.60, 0.48), "turret": true},
			{"id": "driver", "name": "Driver", "short": "DRI",
				"pos": Vector3(-0.80, 0.95, 2.10), "size": Vector3(0.52, 0.64, 0.52), "turret": false},
			{"id": "loader", "name": "Loader", "short": "LOD",
				"pos": Vector3(0.0, 2.71, -1.24), "size": Vector3(0.54, 0.60, 0.54), "turret": true},
		],
	},
	"t34": {
		"name": "T-34-85",
		"role": "Medium tank",
		"tier": 3,
		"unlock_wins": 3,
		"nation": "USSR",
		"desc": "Reliable sloped armor and an 85 mm gun. Fast, but the turret is cramped and the gun lags.",
		"stats": {"firepower": 0.72, "armor": 0.58, "mobility": 0.78},
		"model": "t34",
		"model_scale": 0.4057,
		"style": "t34",
		"hull": {
			"width": 4.06,
			"length": 6.1,
			"bottom": 0.17,
			"top": 1.80,
		},
		"turret": {
			"pivot": Vector3(0.0, 2.00, -0.60),
			"radius": 0.9,
			"height": 0.05,
		},
		"gun": "gun85",
		"max_speed": 14.5,
		"accel": 2.7,
		"brake": 5.5,
		"track_width": 3.2,
		"colors": {
			"hull": Color(0.30, 0.37, 0.26),
			"hull_dark": Color(0.22, 0.27, 0.19),
			"turret": Color(0.32, 0.39, 0.27),
			"track": Color(0.15, 0.15, 0.14),
			"wheel": Color(0.22, 0.23, 0.20),
			"accent": Color(0.70, 0.25, 0.20),
		},
		"plates": [
			{"id": "glacis_low", "label": "Lower glacis", "thick": 45.0, "zone": "front",
				"pos": Vector3(0, 0.55, 2.70), "size": Vector3(4.06, 0.75, 0.14), "rot": Vector3(45, 0, 0)},
			{"id": "glacis_up", "label": "Upper glacis", "thick": 45.0, "zone": "front",
				"pos": Vector3(0, 1.30, 2.40), "size": Vector3(4.06, 1.55, 0.14), "rot": Vector3(60, 0, 0)},
			{"id": "roof", "label": "Hull roof", "thick": 20.0, "zone": "top",
				"pos": Vector3(0, 1.81, 0), "size": Vector3(4.06, 0.10, 5.8)},
			{"id": "floor", "label": "Hull floor", "thick": 15.0, "zone": "bottom",
				"pos": Vector3(0, 0.16, 0), "size": Vector3(4.06, 0.10, 5.9)},
			{"id": "side_l", "label": "Left hull side", "thick": 45.0, "zone": "side",
				"pos": Vector3(-2.04, 1.0, 0), "size": Vector3(0.14, 1.65, 5.8), "rot": Vector3(0, 0, 40)},
			{"id": "side_r", "label": "Right hull side", "thick": 45.0, "zone": "side",
				"pos": Vector3(2.04, 1.0, 0), "size": Vector3(0.14, 1.65, 5.8), "rot": Vector3(0, 0, -40)},
			{"id": "rear", "label": "Hull rear", "thick": 45.0, "zone": "rear",
				"pos": Vector3(0, 1.0, -2.90), "size": Vector3(4.06, 1.60, 0.14), "rot": Vector3(45, 0, 0)},
		],
		"turret_plates": [
			{"id": "tur_front", "label": "Turret front", "thick": 90.0, "zone": "front",
				"pos": Vector3(0, -0.25, 0.42), "size": Vector3(0.80, 0.70, 0.18)},
			{"id": "mantlet", "label": "Gun mantlet", "thick": 90.0, "zone": "front",
				"pos": Vector3(0, -0.20, 0.48), "size": Vector3(0.70, 0.50, 0.24)},
			{"id": "tur_side_l", "label": "Turret left", "thick": 75.0, "zone": "side",
				"pos": Vector3(-0.37, -0.20, -0.05), "size": Vector3(0.12, 0.75, 0.9)},
			{"id": "tur_side_r", "label": "Turret right", "thick": 75.0, "zone": "side",
				"pos": Vector3(0.37, -0.20, -0.05), "size": Vector3(0.12, 0.75, 0.9)},
			{"id": "tur_rear", "label": "Turret rear", "thick": 75.0, "zone": "rear",
				"pos": Vector3(0, -0.20, -0.45), "size": Vector3(0.80, 0.75, 0.16)},
			{"id": "tur_roof", "label": "Turret roof", "thick": 20.0, "zone": "top",
				"pos": Vector3(0, 0.17, -0.05), "size": Vector3(0.80, 0.10, 0.95)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.60, 0.53, 0), "size": Vector3(0.86, 1.10, 6.0)},
			{"id": "track_r", "pos": Vector3(1.60, 0.53, 0), "size": Vector3(0.86, 1.10, 6.0)},
		],
		"modules": [
			{"id": "transmission", "name": "Transmission", "short": "TRAN", "hp": 44, "repair": 12.0,
				"pos": Vector3(0, 0.95, 2.15), "size": Vector3(1.8, 0.60, 1.2), "turret": false},
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 64, "repair": 15.0,
				"pos": Vector3(0, 1.00, -1.75), "size": Vector3(2.0, 0.85, 1.8), "turret": false},
			{"id": "fuel_l", "name": "Left fuel tank", "short": "FUEL", "hp": 38, "repair": 0.0,
				"pos": Vector3(-1.35, 0.85, -0.55), "size": Vector3(0.70, 0.60, 1.6), "turret": false},
			{"id": "fuel_r", "name": "Right fuel tank", "short": "FUEL", "hp": 38, "repair": 0.0,
				"pos": Vector3(1.35, 0.85, -0.55), "size": Vector3(0.70, 0.60, 1.6), "turret": false},
			{"id": "ammo", "name": "Ammo rack", "short": "RACK", "hp": 52, "repair": 0.0,
				"pos": Vector3(0, 0.60, -1.10), "size": Vector3(1.6, 0.50, 1.7), "turret": false},
			{"id": "ring", "name": "Turret ring", "short": "RING", "hp": 40, "repair": 10.0,
				"pos": Vector3(0, 2.00, -0.60), "size": Vector3(1.3, 0.16, 1.3), "turret": false},
			{"id": "optics", "name": "Gunner optics", "short": "OPTC", "hp": 26, "repair": 8.0,
				"pos": Vector3(0.14, 2.25, -0.30), "size": Vector3(0.32, 0.24, 0.36), "turret": true},
			{"id": "radio", "name": "Radio", "short": "RDIO", "hp": 30, "repair": 9.0,
				"pos": Vector3(-0.60, 1.20, 2.15), "size": Vector3(0.5, 0.36, 0.44), "turret": false},
			{"id": "periscope", "name": "Driver periscope", "short": "PRSC", "hp": 26, "repair": 7.0,
				"pos": Vector3(-0.60, 1.35, 2.40), "size": Vector3(0.4, 0.22, 0.28), "turret": false},
			{"id": "breech", "name": "Gun breech", "short": "BRCH", "hp": 46, "repair": 13.0,
				"pos": Vector3(0, 1.85, -0.45), "size": Vector3(0.50, 0.35, 0.70), "turret": true},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD",
				"pos": Vector3(0.15, 1.90, -0.75), "size": Vector3(0.40, 0.45, 0.40), "turret": true},
			{"id": "gunner", "name": "Gunner", "short": "GUN",
				"pos": Vector3(-0.15, 1.85, -0.50), "size": Vector3(0.40, 0.45, 0.40), "turret": true},
			{"id": "driver", "name": "Driver", "short": "DRI",
				"pos": Vector3(-0.80, 1.05, 2.05), "size": Vector3(0.52, 0.64, 0.52), "turret": false},
			{"id": "loader", "name": "Loader", "short": "LOD",
				"pos": Vector3(0.0, 1.82, -0.85), "size": Vector3(0.42, 0.45, 0.42), "turret": true},
		],
	},
}

# ------------------------------------------------------------- ballistics ---

## Effective line-of-sight thickness of a plate in mm, after normalization.
static func los_thickness(thick: float, angle_deg: float, normalize_deg: float, caliber: float) -> float:
	var ang := maxf(0.0, angle_deg - normalize_deg)
	if caliber >= thick * 2.0:
		ang = maxf(0.0, ang - minf(30.0, 18.0 * (caliber / maxf(1.0, thick) - 1.0)))
	return thick / maxf(0.12, cos(deg_to_rad(ang)))

## Penetration in mm at a distance in meters.
static func pen_at(shell: Dictionary, dist: float) -> float:
	var pen10: float = shell["pen_10m"]
	var pen500: float = shell["pen_500m"]
	var scale: float = shell["pen_range_scale"]
	var d := maxf(0.0, dist - 10.0)
	return pen500 + (pen10 - pen500) * exp(-d / scale)

## Resolve an armor-piercing impact against one plate.
## Returns {result: "pen"/"ric"/"nonpen", angle, los, pen_roll}
static func resolve_ap(shell: Dictionary, plate: Dictionary, angle_deg: float, dist: float, rng: RandomNumberGenerator) -> Dictionary:
	var thick: float = plate["thick"]
	var caliber: float = shell["caliber"]
	var overmatched := caliber >= thick * 2.0
	if angle_deg > 70.0 and not overmatched:
		return {"result": "ric", "angle": angle_deg, "los": -1.0, "pen_roll": 0.0}
	var los := los_thickness(thick, angle_deg, shell["normalize"], caliber)
	var pen := pen_at(shell, dist) * (1.0 + rng.randf_range(-shell["roll"], shell["roll"]))
	if angle_deg > 68.0 and pen < los:
		return {"result": "ric", "angle": angle_deg, "los": los, "pen_roll": pen}
	if pen >= los:
		return {"result": "pen", "angle": angle_deg, "los": los, "pen_roll": pen}
	return {"result": "nonpen", "angle": angle_deg, "los": los, "pen_roll": pen}

## Deterministic AP probe (no dice): used by the aiming penetration indicator.
static func probe_ap(shell: Dictionary, plate: Dictionary, angle_deg: float, dist: float) -> Dictionary:
	var thick: float = plate["thick"]
	var caliber: float = shell["caliber"]
	if angle_deg > 70.0 and caliber < thick * 2.0:
		return {"result": "ric", "los": -1.0, "pen": pen_at(shell, dist)}
	var los := los_thickness(thick, angle_deg, shell["normalize"], caliber)
	var pen := pen_at(shell, dist)
	if pen >= los * 1.08:
		return {"result": "pen", "los": los, "pen": pen}
	if pen >= los * 0.92:
		return {"result": "marg", "los": los, "pen": pen}
	return {"result": "nonpen", "los": los, "pen": pen}

## Deterministic HE probe / resolver against one plate.
## HE penetrates by explosive power against thin armor; a big caliber against
## very thin plate slices straight through regardless of angle (overmatch).
static func resolve_he(shell: Dictionary, thick: float, angle_deg: float) -> Dictionary:
	var los := los_thickness(thick, angle_deg, 0.0, shell["caliber"])
	var pen: float = shell["pen"]
	var overmatch: bool = shell["caliber"] >= los * 1.5
	if angle_deg > 78.0 and not overmatch:
		return {"result": "ric", "los": los, "pen": pen}
	if overmatch or pen >= los:
		return {"result": "pen", "los": los, "pen": pen}
	return {"result": "nonpen", "los": los, "pen": pen}

## Ray vs axis-aligned box (slab method) in a shared local space.
## Returns t of nearest positive intersection or -1.0.
## Slab test returning (entry_t, exit_t) along the ray, or (-1, -1) on miss.
## An origin inside the box yields entry_t <= 0 and the real exit distance.
static func ray_box_span(origin: Vector3, dir: Vector3, center: Vector3, size: Vector3) -> Vector2:
	var half := size * 0.5
	var tmin := -INF
	var tmax := INF
	for i in 3:
		if absf(dir[i]) < 0.00001:
			if absf(origin[i] - center[i]) > half[i]:
				return Vector2(-1.0, -1.0)
			continue
		var t1 := (center[i] - half[i] - origin[i]) / dir[i]
		var t2 := (center[i] + half[i] - origin[i]) / dir[i]
		if t1 > t2:
			var tmp := t1
			t1 = t2
			t2 = tmp
		tmin = maxf(tmin, t1)
		tmax = minf(tmax, t2)
	if tmax < 0.0 or tmin > tmax:
		return Vector2(-1.0, -1.0)
	return Vector2(tmin, tmax)

static func ray_box_t(origin: Vector3, dir: Vector3, center: Vector3, size: Vector3) -> float:
	var span := ray_box_span(origin, dir, center, size)
	if span.x < 0.0:
		return -1.0
	if span.x > 0.0:
		return span.x
	return 0.0
