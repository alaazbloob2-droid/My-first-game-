class_name GameData
## Panzerwagen content database.
## All tanks, armor plates, internal modules, crew and shells are defined here.
## Local tank space: +X right, +Y up, +Z forward. Origin sits on the ground under the hull center.
## Turret-local entries are relative to the turret pivot and rotate with the turret.
## Plate boxes are collision + visual armor; thickness is real rolled homogeneous armor mm.

const GRID_MINOR := 10.0
const GRID_MAJOR := 50.0

# ------------------------------------------------------------------ shells ---

const SHELLS := {
	"ap47": {
		"name": "47mm AP",
		"short": "AP",
		"type": "ap",
		"caliber": 47.0,
		"vel": 380.0,
		"mass_kg": 1.45,
		"pen_10m": 82.0,
		"pen_500m": 61.0,
		"pen_range_scale": 320.0,
		"normalize": 4.0,
		"roll": 0.10,
		"damage": 110.0,
		"spall_factor": 0.72,
		"tracer": Color(1.0, 0.92, 0.55),
	},
	"he47": {
		"name": "47mm HE",
		"short": "HE",
		"type": "he",
		"caliber": 47.0,
		"vel": 260.0,
		"mass_kg": 2.30,
		"pen": 13.0,
		"blast_radius": 4.2,
		"roll": 0.0,
		"damage": 120.0,
		"tracer": Color(1.0, 0.62, 0.30),
	},
}

const GUNS := {
	"gun47": {
		"name": "4.7 cm KwK L/43",
		"length": 3.45,
		"barrel_d": 0.10,
		"mantlet": true,
		"traverse_speed": 30.0,
		"traverse_accel": 90.0,
		"elev_min": -8.0,
		"elev_max": 20.0,
		"elev_speed": 22.0,
		"reload": 6.6,
		"shells": ["ap47", "he47"],
		"muzzle_offset": 0.18,
	},
}

# ------------------------------------------------------------------- tanks ---

const TANKS := {
	"pw5": {
		"name": "PW-5 \"Grauwolf\"",
		"role": "Light tank",
		"tier": 1,
		"nation": "Rhine Federation",
		"desc": "Fast, thinly armored scout-killer built around a hard-hitting 47mm gun.",
		"stats": {"firepower": 0.55, "armor": 0.28, "mobility": 0.82},
		"hull": {
			"width": 3.0,
			"length": 5.9,
			"bottom": 0.55,
			"top": 1.75,
		},
		"turret": {
			"pivot": Vector3(0.0, 1.82, 0.40),
			"radius": 1.05,
			"height": 0.72,
		},
		"gun": "gun47",
		"max_speed": 13.5,
		"accel": 2.6,
		"brake": 5.0,
		"track_width": 2.55,
		"colors": {
			"hull": Color(0.42, 0.45, 0.35),
			"hull_dark": Color(0.30, 0.32, 0.25),
			"turret": Color(0.45, 0.48, 0.37),
			"track": Color(0.16, 0.16, 0.15),
			"wheel": Color(0.24, 0.25, 0.22),
			"accent": Color(0.72, 0.66, 0.45),
		},
		"plates": [
			{"id": "glacis_low", "label": "Lower glacis", "thick": 20.0, "zone": "front",
				"pos": Vector3(0, 0.86, 2.78), "size": Vector3(3.0, 0.85, 0.14), "rot": Vector3(38, 0, 0)},
			{"id": "glacis_up", "label": "Upper glacis", "thick": 30.0, "zone": "front",
				"pos": Vector3(0, 1.47, 2.58), "size": Vector3(3.0, 0.95, 0.14), "rot": Vector3(26, 0, 0)},
			{"id": "roof", "label": "Hull roof", "thick": 10.0, "zone": "top",
				"pos": Vector3(0, 1.76, 0.10), "size": Vector3(3.0, 0.10, 5.4)},
			{"id": "floor", "label": "Hull floor", "thick": 8.0, "zone": "bottom",
				"pos": Vector3(0, 0.53, 0.10), "size": Vector3(3.0, 0.10, 5.6)},
			{"id": "side_l", "label": "Left hull side", "thick": 20.0, "zone": "side",
				"pos": Vector3(-1.5, 1.15, 0.10), "size": Vector3(0.12, 1.22, 5.4)},
			{"id": "side_r", "label": "Right hull side", "thick": 20.0, "zone": "side",
				"pos": Vector3(1.5, 1.15, 0.10), "size": Vector3(0.12, 1.22, 5.4)},
			{"id": "rear", "label": "Hull rear", "thick": 15.0, "zone": "rear",
				"pos": Vector3(0, 1.15, -2.83), "size": Vector3(3.0, 1.22, 0.14)},
		],
		"turret_plates": [
			{"id": "tur_front", "label": "Turret front", "thick": 55.0, "zone": "front",
				"pos": Vector3(0, 0.34, 0.98), "size": Vector3(1.7, 0.74, 0.14), "rot": Vector3(8, 0, 0)},
			{"id": "mantlet", "label": "Gun mantlet", "thick": 62.0, "zone": "front",
				"pos": Vector3(0, 0.30, 1.10), "size": Vector3(0.95, 0.58, 0.20)},
			{"id": "tur_side_l", "label": "Turret left", "thick": 25.0, "zone": "side",
				"pos": Vector3(-1.0, 0.34, 0.05), "size": Vector3(0.12, 0.74, 2.0)},
			{"id": "tur_side_r", "label": "Turret right", "thick": 25.0, "zone": "side",
				"pos": Vector3(1.0, 0.34, 0.05), "size": Vector3(0.12, 0.74, 2.0)},
			{"id": "tur_rear", "label": "Turret rear", "thick": 20.0, "zone": "rear",
				"pos": Vector3(0, 0.34, -0.95), "size": Vector3(1.7, 0.74, 0.14)},
			{"id": "tur_roof", "label": "Turret roof", "thick": 10.0, "zone": "top",
				"pos": Vector3(0, 0.72, 0.05), "size": Vector3(1.9, 0.10, 1.9)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.62, 0.36, 0.10), "size": Vector3(0.36, 0.76, 5.7)},
			{"id": "track_r", "pos": Vector3(1.62, 0.36, 0.10), "size": Vector3(0.36, 0.76, 5.7)},
		],
		"modules": [
			{"id": "transmission", "name": "Transmission", "short": "TRAN", "hp": 42, "repair": 12.0,
				"pos": Vector3(0, 1.02, 2.30), "size": Vector3(1.6, 0.55, 1.2), "turret": false},
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 62, "repair": 15.0,
				"pos": Vector3(0, 1.05, -1.70), "size": Vector3(1.8, 0.72, 1.8), "turret": false},
			{"id": "fuel_l", "name": "Left fuel tank", "short": "FUEL", "hp": 38, "repair": 0.0,
				"pos": Vector3(-1.02, 0.92, -0.60), "size": Vector3(0.62, 0.52, 1.6), "turret": false},
			{"id": "fuel_r", "name": "Right fuel tank", "short": "FUEL", "hp": 38, "repair": 0.0,
				"pos": Vector3(1.02, 0.92, -0.60), "size": Vector3(0.62, 0.52, 1.6), "turret": false},
			{"id": "ammo", "name": "Ammo rack", "short": "RACK", "hp": 52, "repair": 0.0,
				"pos": Vector3(0, 0.76, -1.20), "size": Vector3(1.4, 0.36, 1.6), "turret": false},
			{"id": "ring", "name": "Turret ring", "short": "RING", "hp": 40, "repair": 10.0,
				"pos": Vector3(0, 1.82, 0.40), "size": Vector3(1.55, 0.16, 1.55), "turret": false},
			{"id": "optics", "name": "Gunner optics", "short": "OPTC", "hp": 24, "repair": 8.0,
				"pos": Vector3(0.45, 2.28, 1.05), "size": Vector3(0.36, 0.26, 0.40), "turret": true},
			{"id": "radio", "name": "Radio", "short": "RDIO", "hp": 30, "repair": 9.0,
				"pos": Vector3(-0.52, 1.50, 2.45), "size": Vector3(0.5, 0.36, 0.44), "turret": false},
			{"id": "periscope", "name": "Driver periscope", "short": "PRSC", "hp": 24, "repair": 7.0,
				"pos": Vector3(-0.55, 1.62, 2.60), "size": Vector3(0.4, 0.22, 0.28), "turret": false},
			{"id": "breech", "name": "Gun breech", "short": "BRCH", "hp": 46, "repair": 13.0,
				"pos": Vector3(0, 2.08, 0.15), "size": Vector3(0.72, 0.42, 0.95), "turret": true},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD",
				"pos": Vector3(0.38, 2.22, 0.10), "size": Vector3(0.46, 0.58, 0.46), "turret": true},
			{"id": "gunner", "name": "Gunner", "short": "GUN",
				"pos": Vector3(-0.38, 2.22, 0.35), "size": Vector3(0.46, 0.58, 0.46), "turret": true},
			{"id": "driver", "name": "Driver", "short": "DRI",
				"pos": Vector3(-0.72, 1.08, 2.30), "size": Vector3(0.5, 0.62, 0.5), "turret": false},
			{"id": "loader", "name": "Loader", "short": "LOD",
				"pos": Vector3(0.0, 2.22, -0.32), "size": Vector3(0.52, 0.58, 0.52), "turret": true},
		],
	},
	"kt6": {
		"name": "KT-6 \"Maulwurf\"",
		"role": "Medium tank",
		"tier": 1,
		"nation": "Vostok Union",
		"desc": "Stolid boxy medium with thick frontal armor and a matched 47mm gun.",
		"stats": {"firepower": 0.52, "armor": 0.48, "mobility": 0.52},
		"hull": {
			"width": 3.1,
			"length": 6.1,
			"bottom": 0.58,
			"top": 1.80,
		},
		"turret": {
			"pivot": Vector3(0.0, 1.85, 0.30),
			"radius": 1.15,
			"height": 0.80,
		},
		"gun": "gun47",
		"max_speed": 11.0,
		"accel": 2.1,
		"brake": 4.4,
		"track_width": 2.6,
		"colors": {
			"hull": Color(0.38, 0.42, 0.33),
			"hull_dark": Color(0.27, 0.30, 0.23),
			"turret": Color(0.41, 0.45, 0.35),
			"track": Color(0.15, 0.15, 0.14),
			"wheel": Color(0.22, 0.23, 0.20),
			"accent": Color(0.68, 0.35, 0.28),
		},
		"plates": [
			{"id": "glacis_low", "label": "Lower glacis", "thick": 22.0, "zone": "front",
				"pos": Vector3(0, 0.92, 2.88), "size": Vector3(3.1, 0.95, 0.14), "rot": Vector3(45, 0, 0)},
			{"id": "glacis_up", "label": "Upper glacis", "thick": 35.0, "zone": "front",
				"pos": Vector3(0, 1.55, 2.72), "size": Vector3(3.1, 0.95, 0.14), "rot": Vector3(20, 0, 0)},
			{"id": "roof", "label": "Hull roof", "thick": 12.0, "zone": "top",
				"pos": Vector3(0, 1.81, 0.10), "size": Vector3(3.1, 0.10, 5.6)},
			{"id": "floor", "label": "Hull floor", "thick": 9.0, "zone": "bottom",
				"pos": Vector3(0, 0.56, 0.10), "size": Vector3(3.1, 0.10, 5.8)},
			{"id": "side_l", "label": "Left hull side", "thick": 25.0, "zone": "side",
				"pos": Vector3(-1.55, 1.18, 0.10), "size": Vector3(0.12, 1.24, 5.6)},
			{"id": "side_r", "label": "Right hull side", "thick": 25.0, "zone": "side",
				"pos": Vector3(1.55, 1.18, 0.10), "size": Vector3(0.12, 1.24, 5.6)},
			{"id": "rear", "label": "Hull rear", "thick": 18.0, "zone": "rear",
				"pos": Vector3(0, 1.18, -2.93), "size": Vector3(3.1, 1.24, 0.14)},
		],
		"turret_plates": [
			{"id": "tur_front", "label": "Turret front", "thick": 50.0, "zone": "front",
				"pos": Vector3(0, 0.38, 1.05), "size": Vector3(1.8, 0.82, 0.14), "rot": Vector3(5, 0, 0)},
			{"id": "mantlet", "label": "Gun mantlet", "thick": 58.0, "zone": "front",
				"pos": Vector3(0, 0.32, 1.16), "size": Vector3(0.95, 0.60, 0.20)},
			{"id": "tur_side_l", "label": "Turret left", "thick": 28.0, "zone": "side",
				"pos": Vector3(-1.08, 0.38, 0.05), "size": Vector3(0.12, 0.82, 2.1)},
			{"id": "tur_side_r", "label": "Turret right", "thick": 28.0, "zone": "side",
				"pos": Vector3(1.08, 0.38, 0.05), "size": Vector3(0.12, 0.82, 2.1)},
			{"id": "tur_rear", "label": "Turret rear", "thick": 22.0, "zone": "rear",
				"pos": Vector3(0, 0.38, -1.0), "size": Vector3(1.8, 0.82, 0.14)},
			{"id": "tur_roof", "label": "Turret roof", "thick": 12.0, "zone": "top",
				"pos": Vector3(0, 0.80, 0.05), "size": Vector3(2.0, 0.10, 2.0)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.68, 0.38, 0.10), "size": Vector3(0.36, 0.80, 5.9)},
			{"id": "track_r", "pos": Vector3(1.68, 0.38, 0.10), "size": Vector3(0.36, 0.80, 5.9)},
		],
		"modules": [
			{"id": "transmission", "name": "Transmission", "short": "TRAN", "hp": 46, "repair": 12.0,
				"pos": Vector3(0, 1.05, 2.40), "size": Vector3(1.7, 0.55, 1.2), "turret": false},
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 66, "repair": 15.0,
				"pos": Vector3(0, 1.08, -1.75), "size": Vector3(1.9, 0.75, 1.9), "turret": false},
			{"id": "fuel_l", "name": "Left fuel tank", "short": "FUEL", "hp": 40, "repair": 0.0,
				"pos": Vector3(-1.08, 0.95, -0.60), "size": Vector3(0.66, 0.55, 1.6), "turret": false},
			{"id": "fuel_r", "name": "Right fuel tank", "short": "FUEL", "hp": 40, "repair": 0.0,
				"pos": Vector3(1.08, 0.95, -0.60), "size": Vector3(0.66, 0.55, 1.6), "turret": false},
			{"id": "ammo", "name": "Ammo rack", "short": "RACK", "hp": 55, "repair": 0.0,
				"pos": Vector3(0, 0.80, -1.25), "size": Vector3(1.5, 0.38, 1.7), "turret": false},
			{"id": "ring", "name": "Turret ring", "short": "RING", "hp": 42, "repair": 10.0,
				"pos": Vector3(0, 1.85, 0.30), "size": Vector3(1.7, 0.16, 1.7), "turret": false},
			{"id": "optics", "name": "Gunner optics", "short": "OPTC", "hp": 26, "repair": 8.0,
				"pos": Vector3(0.48, 2.32, 1.10), "size": Vector3(0.36, 0.26, 0.42), "turret": true},
			{"id": "radio", "name": "Radio", "short": "RDIO", "hp": 32, "repair": 9.0,
				"pos": Vector3(-0.55, 1.52, 2.55), "size": Vector3(0.5, 0.36, 0.44), "turret": false},
			{"id": "periscope", "name": "Driver periscope", "short": "PRSC", "hp": 26, "repair": 7.0,
				"pos": Vector3(-0.58, 1.66, 2.70), "size": Vector3(0.4, 0.22, 0.28), "turret": false},
			{"id": "breech", "name": "Gun breech", "short": "BRCH", "hp": 48, "repair": 13.0,
				"pos": Vector3(0, 2.12, 0.15), "size": Vector3(0.75, 0.44, 1.0), "turret": true},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD",
				"pos": Vector3(0.40, 2.26, 0.10), "size": Vector3(0.48, 0.60, 0.48), "turret": true},
			{"id": "gunner", "name": "Gunner", "short": "GUN",
				"pos": Vector3(-0.40, 2.26, 0.38), "size": Vector3(0.48, 0.60, 0.48), "turret": true},
			{"id": "driver", "name": "Driver", "short": "DRI",
				"pos": Vector3(-0.75, 1.10, 2.40), "size": Vector3(0.52, 0.64, 0.52), "turret": false},
			{"id": "loader", "name": "Loader", "short": "LOD",
				"pos": Vector3(0.0, 2.26, -0.35), "size": Vector3(0.54, 0.60, 0.54), "turret": true},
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
