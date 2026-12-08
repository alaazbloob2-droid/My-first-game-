class_name GameData
## Panzerwagen content database.
## Roster is currently EMPTY ahead of the modern-tanks overhaul:
## the user will upload new GLB models and the game becomes a tech-tree game
## with a dedicated game mode. Tank/gun/shell entries will be rebuilt from
## those models using the same Vehicle -> Tank_Turret -> Tank_Gun GLB
## convention, metric scale, barrel along -X.
## Modern-warfare schema (applies to every tank added to the tech trees):
##   Shell "mechanic": "ke" (APFSDS long rod), "ce" (HEAT / ATGM shaped
##   charge), "he" (high explosive). Legacy "type" strings still route:
##   heat/atgm -> ce, he -> he, everything else -> ke.
##   Gun "kind": "cannon" (main gun), "mg" (machine gun, fires rapid small
##   shells), "launcher" (rocket/missile launcher, fires ATGM shells).
##   Tank optional "addon_armor": array of boxes in tank space
##   ({"id", "type": "era"|"skirt"|"slat", "label", "thick",
##     "pos", "size", "turret": bool}). ERA blocks are one-shot vs CE;
##   skirts punish shaped charges; slat cages can pre-detonate them.
##   Tank optional "mg": {"gun": <gun id>} gives the tank a working coax
##   machine gun (HUD MG button). Modern crews may omit the loader
##   (autoloader) and may flag the ammo rack with "blowout": true.
##   Tech trees: "nation" + "level" (1 = weakest). TREES maps nation ->
##   ordered tank ids, weakest to strongest.
## The ballistics helpers below are roster-independent and stay.

const GRID_MINOR := 10.0
const GRID_MAJOR := 50.0

const TANK_ORDER: Array[String] = []

## Nation -> ordered tank ids (weakest to strongest). Filled when the
## modern tanks are baked in.
const TREES := {}

## Runtime-registered tanks (used by test rigs only, never in the shipped
## roster).
static var extra_tanks := {}
static var extra_guns := {}
static var extra_shells := {}

static func tank_entry(id: String) -> Dictionary:
	if TANKS.has(id):
		return TANKS[id]
	return extra_tanks.get(id, {})

static func gun_entry(id: String) -> Dictionary:
	if GUNS.has(id):
		return GUNS[id]
	return extra_guns.get(id, {})

static func shell_entry(id: String) -> Dictionary:
	if SHELLS.has(id):
		return SHELLS[id]
	return extra_shells.get(id, {})

static func register_test_content(guns: Dictionary, shells: Dictionary) -> void:
	extra_guns.merge(guns, true)
	extra_shells.merge(shells, true)

static func has_tank(id: String) -> bool:
	return TANKS.has(id) or extra_tanks.has(id)

static func register_test_tank(id: String, entry: Dictionary) -> void:
	extra_tanks[id] = entry

# ------------------------------------------------------------------ shells ---

const SHELLS := {}

# ------------------------------------------------------------------- guns ----

const GUNS := {}

# ------------------------------------------------------------------- tanks ---

const TANKS := {}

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

# ------------------------------------------------------- modern mechanics ---

## Shell mechanic class: "ke" (long-rod APFSDS), "ce" (shaped charge),
## "he" (high explosive). Derived from "mechanic" or the legacy "type".
static func mechanic(shell: Dictionary) -> String:
	var m: String = shell.get("mechanic", "")
	if m == "ke" or m == "ce" or m == "he":
		return m
	var t: String = shell.get("type", "ap")
	if t == "heat" or t == "atgm":
		return "ce"
	if t == "he":
		return "he"
	return "ke"

## Flat penetration of a shaped charge (no range decay, no overmatch).
static func ce_pen(shell: Dictionary) -> float:
	return shell.get("pen", shell.get("pen_10m", 0.0))

## Resolve a chemical-energy (HEAT / ATGM) impact against one plate.
## The jet does not ricochet like a kinetic round; it simply loses power
## with obliquity (LOS only) and fails below ~80 deg.
static func resolve_ce(shell: Dictionary, plate: Dictionary, angle_deg: float, rng: RandomNumberGenerator) -> Dictionary:
	var thick: float = plate["thick"]
	var los := thick / maxf(0.12, cos(deg_to_rad(maxf(0.0, angle_deg))))
	var pen := ce_pen(shell) * (1.0 + rng.randf_range(-shell.get("roll", 0.03), shell.get("roll", 0.03)))
	if angle_deg > 80.0:
		return {"result": "ric", "angle": angle_deg, "los": los, "pen_roll": pen}
	if pen >= los:
		return {"result": "pen", "angle": angle_deg, "los": los, "pen_roll": pen}
	return {"result": "nonpen", "angle": angle_deg, "los": los, "pen_roll": pen}

## Deterministic CE probe (no dice): used by the aiming indicator.
static func probe_ce(shell: Dictionary, plate: Dictionary, angle_deg: float) -> Dictionary:
	var thick: float = plate["thick"]
	var los := thick / maxf(0.12, cos(deg_to_rad(maxf(0.0, angle_deg))))
	var pen := ce_pen(shell)
	if pen >= los * 1.08:
		return {"result": "pen", "los": los, "pen": pen}
	if pen >= los * 0.92:
		return {"result": "marg", "los": los, "pen": pen}
	return {"result": "nonpen", "los": los, "pen": pen}
