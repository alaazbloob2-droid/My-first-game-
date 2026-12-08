class_name GameData
## Panzerwagen content database — MODERN tech-tree roster.
##
## The roster is built entirely from the 15 user-provided modern GLB models
## (models/*.glb, Vehicle -> Tank_Turret -> Tank_Gun convention, metric scale,
## barrel along -Z in model space -> +Z forward in game space).
##
## Nations and tech trees: Germany, America, Russia. TREES maps nation ->
## ordered tank ids, weakest (level 1) to strongest. menu_ui.gd renders one
## garage tab per nation and sorts cards by "level".
##
## Shell "mechanic": "ke" (APFSDS long rod), "ce" (HEAT / ATGM shaped charge),
## "he" (high explosive). Legacy "type" strings still route: heat/atgm -> ce,
## he -> he, everything else -> ke.
## Gun "kind": "cannon" (main gun), "mg" (machine gun, rapid small shells),
## "launcher" (rocket/missile launcher, fires ATGM shells).
##
## Modern sim features honored by tank.gd:
##   - add-on armor boxes ("era" one-shot vs CE + ke_mult, "skirt" ce_mult,
##     "slat" fuse_chance) that shells must defeat before base plates
##   - machine guns (tank "mg" -> HUD MG button), missile launchers
##   - modules placed like the real vehicle (front-drive IFVs/APCs, ammo
##     carousel + autoloader instead of a loader, blowout ammo stowage)
##   - crews may omit the loader (autoloader tanks)
##
## Plate convention (game space, front = +Z, turret plates relative to the
## turret pivot): composite armor fronts carry "thick" = flat effective mm
## RHA and "normalize" ~= the built-in slope benefit (55-60), while "rot" is
## the physical face slope (-60..-80) so frontal hits see ~thick and angled
## hits gain line-of-sight thickness beyond it. Raw steel plates use
## normalize 0 with the true thickness.
## Ballistics helpers below are roster-independent.

const GRID_MINOR := 10.0
const GRID_MAJOR := 50.0

const TANK_ORDER: Array[String] = [
	"leopard_1", "leopard_2a4", "leopard_2a6",
	"m60a3", "sheridan", "m10_booker", "m2_bradley", "m1a2", "m109a3",
	"btr82a", "btr4e", "t64b", "t64bv", "rusart", "t84bm",
]

## Nation -> ordered tank ids (weakest to strongest).
const TREES := {
	"Germany": ["leopard_1", "leopard_2a4", "leopard_2a6"],
	"America": ["m60a3", "sheridan", "m10_booker", "m2_bradley", "m1a2", "m109a3"],
	"Russia": ["btr82a", "btr4e", "t64b", "t64bv", "rusart", "t84bm"],
}

## Nation-agnostic peer used when a nation tree runs dry of opponents.
const PEER := {
	"leopard_1": "m60a3",
	"m60a3": "leopard_1",
	"leopard_2a4": "t64bv",
	"t64bv": "leopard_2a4",
	"leopard_2a6": "m1a2",
	"m1a2": "leopard_2a6",
	"sheridan": "btr82a",
	"btr82a": "sheridan",
	"m10_booker": "t64b",
	"t64b": "m10_booker",
	"m2_bradley": "btr4e",
	"btr4e": "m2_bradley",
	"m109a3": "rusart",
	"rusart": "m109a3",
	"t84bm": "m1a2",
}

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

const SHELLS := {
	"dm23": {
		"name": "105 mm DM23 APFSDS", "short": "KE", "type": "ap", "mechanic": "ke",
		"caliber": 22.0, "pen_10m": 420.0, "pen_500m": 390.0, "pen_range_scale": 1500.0,
		"normalize": 2.0, "roll": 0.03, "damage": 380.0, "spall_factor": 0.55,
		"tracer": Color(1, 1, 0.7), "vel": 1455.0,
	},
	"m735": {
		"name": "105 mm M735 APFSDS", "short": "KE", "type": "ap", "mechanic": "ke",
		"caliber": 22.0, "pen_10m": 400.0, "pen_500m": 380.0, "pen_range_scale": 1500.0,
		"normalize": 2.0, "roll": 0.03, "damage": 390.0, "spall_factor": 0.55,
		"tracer": Color(1, 1, 0.7), "vel": 1500.0,
	},
	"m900": {
		"name": "105 mm M900 APFSDS", "short": "KE", "type": "ap", "mechanic": "ke",
		"caliber": 22.0, "pen_10m": 530.0, "pen_500m": 510.0, "pen_range_scale": 2000.0,
		"normalize": 2.0, "roll": 0.03, "damage": 470.0, "spall_factor": 0.55,
		"tracer": Color(1, 1, 0.7), "vel": 1500.0,
	},
	"dm33": {
		"name": "120 mm DM33 APFSDS", "short": "KE", "type": "ap", "mechanic": "ke",
		"caliber": 22.0, "pen_10m": 560.0, "pen_500m": 540.0, "pen_range_scale": 2500.0,
		"normalize": 2.0, "roll": 0.03, "damage": 490.0, "spall_factor": 0.55,
		"tracer": Color(1, 1, 0.7), "vel": 1650.0,
	},
	"dm53": {
		"name": "120 mm DM53 APFSDS", "short": "KE", "type": "ap", "mechanic": "ke",
		"caliber": 22.0, "pen_10m": 680.0, "pen_500m": 660.0, "pen_range_scale": 3000.0,
		"normalize": 2.0, "roll": 0.03, "damage": 520.0, "spall_factor": 0.55,
		"tracer": Color(1, 1, 0.7), "vel": 1750.0,
	},
	"m829a2": {
		"name": "120 mm M829A2 APFSDS", "short": "KE", "type": "ap", "mechanic": "ke",
		"caliber": 24.0, "pen_10m": 700.0, "pen_500m": 680.0, "pen_range_scale": 3000.0,
		"normalize": 2.0, "roll": 0.03, "damage": 530.0, "spall_factor": 0.55,
		"tracer": Color(1, 1, 0.7), "vel": 1680.0,
	},
	"3bm42": {
		"name": "125 mm 3BM42 Mango APFSDS", "short": "KE", "type": "ap", "mechanic": "ke",
		"caliber": 24.0, "pen_10m": 480.0, "pen_500m": 460.0, "pen_range_scale": 2200.0,
		"normalize": 2.0, "roll": 0.03, "damage": 480.0, "spall_factor": 0.55,
		"tracer": Color(1, 1, 0.7), "vel": 1700.0,
	},
	"3bm60": {
		"name": "125 mm 3BM60 Svinets-2 APFSDS", "short": "KE", "type": "ap", "mechanic": "ke",
		"caliber": 22.0, "pen_10m": 610.0, "pen_500m": 590.0, "pen_range_scale": 2500.0,
		"normalize": 2.0, "roll": 0.03, "damage": 520.0, "spall_factor": 0.55,
		"tracer": Color(1, 1, 0.7), "vel": 1750.0,
	},
	"m919": {
		"name": "25 mm M919 APFSDS", "short": "KE", "type": "ap", "mechanic": "ke",
		"caliber": 25.0, "pen_10m": 90.0, "pen_500m": 75.0, "pen_range_scale": 1200.0,
		"normalize": 2.0, "roll": 0.05, "damage": 45.0, "spall_factor": 0.4,
		"tracer": Color(1, 1, 0.7), "vel": 1345.0,
	},
	"30ap": {
		"name": "30 mm AP-T", "short": "KE", "type": "ap", "mechanic": "ke",
		"caliber": 30.0, "pen_10m": 70.0, "pen_500m": 55.0, "pen_range_scale": 1000.0,
		"normalize": 2.0, "roll": 0.05, "damage": 50.0, "spall_factor": 0.4,
		"tracer": Color(1, 0.95, 0.6), "vel": 1120.0,
	},
	"mg762": {
		"name": "7.62 mm AP", "short": "MG", "type": "ap", "mechanic": "ke",
		"caliber": 7.62, "pen_10m": 12.0, "pen_500m": 8.0, "pen_range_scale": 900.0,
		"normalize": 0.0, "roll": 0.2, "damage": 5.0, "spall_factor": 0.3,
		"tracer": Color(1, 0.9, 0.5), "vel": 860.0,
	},
	"dm12_105": {
		"name": "105 mm DM12 HEAT-MP", "short": "HEAT", "type": "heat", "mechanic": "ce",
		"caliber": 105.0, "pen": 400.0, "roll": 0.03, "damage": 360.0, "spall_factor": 0.5,
		"blast_radius": 3.5, "tracer": Color(1, 0.7, 0.4), "vel": 1170.0,
	},
	"dm12": {
		"name": "120 mm DM12 HEAT-MP", "short": "HEAT", "type": "heat", "mechanic": "ce",
		"caliber": 120.0, "pen": 620.0, "roll": 0.03, "damage": 430.0, "spall_factor": 0.5,
		"blast_radius": 4.0, "tracer": Color(1, 0.7, 0.4), "vel": 1140.0,
	},
	"m830": {
		"name": "120 mm M830 HEAT-MP", "short": "HEAT", "type": "heat", "mechanic": "ce",
		"caliber": 120.0, "pen": 600.0, "roll": 0.03, "damage": 420.0, "spall_factor": 0.5,
		"blast_radius": 4.0, "tracer": Color(1, 0.7, 0.4), "vel": 1140.0,
	},
	"3bk18m": {
		"name": "125 mm 3BK18M HEAT", "short": "HEAT", "type": "heat", "mechanic": "ce",
		"caliber": 125.0, "pen": 550.0, "roll": 0.03, "damage": 420.0, "spall_factor": 0.5,
		"blast_radius": 4.0, "tracer": Color(1, 0.7, 0.4), "vel": 905.0,
	},
	"shillelagh": {
		"name": "MGM-51 Shillelagh ATGM", "short": "ATGM", "type": "atgm", "mechanic": "ce",
		"caliber": 152.0, "pen": 600.0, "roll": 0.03, "damage": 450.0, "spall_factor": 0.5,
		"blast_radius": 3.5, "tracer": Color(1, 0.6, 0.3), "vel": 300.0,
	},
	"heat152": {
		"name": "152 mm HEAT-MP", "short": "HEAT", "type": "heat", "mechanic": "ce",
		"caliber": 152.0, "pen": 400.0, "roll": 0.03, "damage": 400.0, "spall_factor": 0.5,
		"blast_radius": 4.5, "tracer": Color(1, 0.7, 0.4), "vel": 700.0,
	},
	"9m112": {
		"name": "9M112 Kobra ATGM", "short": "ATGM", "type": "atgm", "mechanic": "ce",
		"caliber": 125.0, "pen": 500.0, "roll": 0.03, "damage": 420.0, "spall_factor": 0.5,
		"blast_radius": 3.5, "tracer": Color(1, 0.6, 0.3), "vel": 250.0,
	},
	"9m119": {
		"name": "9M119 Svir ATGM", "short": "ATGM", "type": "atgm", "mechanic": "ce",
		"caliber": 125.0, "pen": 650.0, "roll": 0.03, "damage": 450.0, "spall_factor": 0.5,
		"blast_radius": 3.5, "tracer": Color(1, 0.6, 0.3), "vel": 300.0,
	},
	"m792": {
		"name": "25 mm M792 HEI", "short": "HE", "type": "he", "mechanic": "he",
		"caliber": 25.0, "pen": 20.0, "roll": 0.0, "damage": 55.0, "spall_factor": 0.45,
		"blast_radius": 1.5, "tracer": Color(1, 0.6, 0.3), "vel": 1100.0,
	},
	"30he": {
		"name": "30 mm HE-T", "short": "HE", "type": "he", "mechanic": "he",
		"caliber": 30.0, "pen": 20.0, "roll": 0.0, "damage": 60.0, "spall_factor": 0.45,
		"blast_radius": 2.0, "tracer": Color(1, 0.6, 0.3), "vel": 960.0,
	},
	"he105": {
		"name": "105 mm HE", "short": "HE", "type": "he", "mechanic": "he",
		"caliber": 105.0, "pen": 30.0, "roll": 0.0, "damage": 420.0, "spall_factor": 0.45,
		"blast_radius": 6.0, "tracer": Color(1, 0.6, 0.3), "vel": 730.0,
	},
	"m456": {
		"name": "105 mm M456 HE-T", "short": "HE", "type": "he", "mechanic": "he",
		"caliber": 105.0, "pen": 35.0, "roll": 0.0, "damage": 400.0, "spall_factor": 0.45,
		"blast_radius": 5.5, "tracer": Color(1, 0.6, 0.3), "vel": 730.0,
	},
	"he120": {
		"name": "120 mm HE", "short": "HE", "type": "he", "mechanic": "he",
		"caliber": 120.0, "pen": 40.0, "roll": 0.0, "damage": 480.0, "spall_factor": 0.45,
		"blast_radius": 7.5, "tracer": Color(1, 0.6, 0.3), "vel": 950.0,
	},
	"m908": {
		"name": "120 mm M908 HE-OR", "short": "HE", "type": "he", "mechanic": "he",
		"caliber": 120.0, "pen": 45.0, "roll": 0.0, "damage": 520.0, "spall_factor": 0.45,
		"blast_radius": 8.0, "tracer": Color(1, 0.6, 0.3), "vel": 1000.0,
	},
	"3of26": {
		"name": "125 mm 3OF26 HE", "short": "HE", "type": "he", "mechanic": "he",
		"caliber": 125.0, "pen": 40.0, "roll": 0.0, "damage": 460.0, "spall_factor": 0.45,
		"blast_radius": 7.0, "tracer": Color(1, 0.6, 0.3), "vel": 850.0,
	},
	"he152": {
		"name": "152 mm HE", "short": "HE", "type": "he", "mechanic": "he",
		"caliber": 152.0, "pen": 40.0, "roll": 0.0, "damage": 450.0, "spall_factor": 0.45,
		"blast_radius": 7.0, "tracer": Color(1, 0.6, 0.3), "vel": 700.0,
	},
	"m107": {
		"name": "155 mm M107 HE", "short": "HE", "type": "he", "mechanic": "he",
		"caliber": 155.0, "pen": 50.0, "roll": 0.0, "damage": 700.0, "spall_factor": 0.45,
		"blast_radius": 12.0, "tracer": Color(1, 0.5, 0.3), "vel": 560.0,
	},
	"203he": {
		"name": "203 mm HE", "short": "HE", "type": "he", "mechanic": "he",
		"caliber": 203.0, "pen": 60.0, "roll": 0.0, "damage": 900.0, "spall_factor": 0.45,
		"blast_radius": 16.0, "tracer": Color(1, 0.5, 0.3), "vel": 700.0,
	},
}

# ------------------------------------------------------------------- guns ----

const GUNS := {
	"l7a3": {
		"name": "10.5 cm L7A3", "kind": "cannon", "length": 5.6, "barrel_d": 0.12,
		"mantlet": true, "traverse_speed": 28.0, "traverse_accel": 110.0,
		"elev_min": -10.0, "elev_max": 20.0, "elev_speed": 22.0,
		"reload": 7.0, "shells": ["dm23", "dm12_105", "he105"],
	},
	"m68": {
		"name": "105 mm M68", "kind": "cannon", "length": 5.6, "barrel_d": 0.12,
		"mantlet": true, "traverse_speed": 26.0, "traverse_accel": 100.0,
		"elev_min": -10.0, "elev_max": 20.0, "elev_speed": 20.0,
		"reload": 8.0, "shells": ["m735", "dm12_105", "m456"],
	},
	"m35_105": {
		"name": "105 mm M35", "kind": "cannon", "length": 5.3, "barrel_d": 0.12,
		"mantlet": true, "traverse_speed": 30.0, "traverse_accel": 110.0,
		"elev_min": -10.0, "elev_max": 20.0, "elev_speed": 22.0,
		"reload": 7.5, "shells": ["m900", "dm12_105", "m456"],
	},
	"rh120_l44": {
		"name": "12 cm Rheinmetall 120 L/44", "kind": "cannon", "length": 5.3, "barrel_d": 0.09,
		"mantlet": true, "traverse_speed": 32.0, "traverse_accel": 120.0,
		"elev_min": -9.0, "elev_max": 20.0, "elev_speed": 24.0,
		"reload": 6.5, "shells": ["dm33", "dm12", "he120"],
	},
	"rh120_l55": {
		"name": "12 cm Rheinmetall 120 L/55", "kind": "cannon", "length": 6.6, "barrel_d": 0.09,
		"mantlet": true, "traverse_speed": 32.0, "traverse_accel": 120.0,
		"elev_min": -9.0, "elev_max": 20.0, "elev_speed": 24.0,
		"reload": 6.5, "shells": ["dm53", "dm12", "he120"],
	},
	"m256": {
		"name": "120 mm M256", "kind": "cannon", "length": 5.5, "barrel_d": 0.09,
		"mantlet": true, "traverse_speed": 34.0, "traverse_accel": 130.0,
		"elev_min": -10.0, "elev_max": 20.0, "elev_speed": 26.0,
		"reload": 6.0, "shells": ["m829a2", "m830", "m908"],
	},
	"2a46": {
		"name": "125 mm 2A46", "kind": "cannon", "length": 6.0, "barrel_d": 0.10,
		"mantlet": true, "traverse_speed": 20.0, "traverse_accel": 80.0,
		"elev_min": -5.0, "elev_max": 18.0, "elev_speed": 14.0,
		"reload": 7.5, "shells": ["3bm42", "3bk18m", "9m112", "3of26"],
	},
	"2a46v": {
		"name": "125 mm 2A46M-2", "kind": "cannon", "length": 6.0, "barrel_d": 0.10,
		"mantlet": true, "traverse_speed": 22.0, "traverse_accel": 90.0,
		"elev_min": -5.0, "elev_max": 18.0, "elev_speed": 15.0,
		"reload": 7.0, "shells": ["3bm60", "3bk18m", "9m119", "3of26"],
	},
	"kba3": {
		"name": "125 mm KBA3", "kind": "cannon", "length": 6.0, "barrel_d": 0.10,
		"mantlet": true, "traverse_speed": 24.0, "traverse_accel": 100.0,
		"elev_min": -6.0, "elev_max": 18.0, "elev_speed": 18.0,
		"reload": 6.5, "shells": ["3bm60", "3bk18m", "9m119", "3of26"],
	},
	"m81e1": {
		"name": "152 mm M81E1 gun-launcher", "kind": "cannon", "length": 3.0, "barrel_d": 0.15,
		"mantlet": true, "traverse_speed": 30.0, "traverse_accel": 110.0,
		"elev_min": -8.0, "elev_max": 19.0, "elev_speed": 20.0,
		"reload": 9.0, "shells": ["shillelagh", "heat152", "he152"],
	},
	"m242": {
		"name": "25 mm M242 Bushmaster", "kind": "cannon", "length": 2.6, "barrel_d": 0.025,
		"mantlet": true, "traverse_speed": 40.0, "traverse_accel": 160.0,
		"elev_min": -10.0, "elev_max": 60.0, "elev_speed": 40.0,
		"reload": 0.35, "shells": ["m919", "m792"],
	},
	"2a72": {
		"name": "30 mm 2A72", "kind": "cannon", "length": 2.4, "barrel_d": 0.03,
		"mantlet": true, "traverse_speed": 36.0, "traverse_accel": 150.0,
		"elev_min": -5.0, "elev_max": 70.0, "elev_speed": 40.0,
		"reload": 0.3, "shells": ["30ap", "30he"],
	},
	"m185": {
		"name": "155 mm M185 howitzer", "kind": "cannon", "length": 5.6, "barrel_d": 0.155,
		"mantlet": true, "traverse_speed": 12.0, "traverse_accel": 40.0,
		"elev_min": -3.0, "elev_max": 75.0, "elev_speed": 8.0,
		"reload": 12.0, "shells": ["m107"],
	},
	"2a44": {
		"name": "203 mm 2A44 cannon", "kind": "cannon", "length": 9.0, "barrel_d": 0.21,
		"mantlet": true, "traverse_speed": 8.0, "traverse_accel": 25.0,
		"elev_min": 0.0, "elev_max": 60.0, "elev_speed": 5.0,
		"reload": 20.0, "shells": ["203he"],
	},
	"mg3": {
		"name": "7.62 mm MG3 (coax)", "kind": "mg", "length": 0.9, "barrel_d": 0.02,
		"mantlet": false, "traverse_speed": 32.0, "traverse_accel": 120.0,
		"elev_min": -9.0, "elev_max": 20.0, "elev_speed": 24.0,
		"reload": 0.12, "shell": "mg762",
	},
	"m240": {
		"name": "7.62 mm M240 (coax)", "kind": "mg", "length": 0.95, "barrel_d": 0.02,
		"mantlet": false, "traverse_speed": 34.0, "traverse_accel": 130.0,
		"elev_min": -10.0, "elev_max": 60.0, "elev_speed": 30.0,
		"reload": 0.12, "shell": "mg762",
	},
	"m73": {
		"name": "7.62 mm M73 (coax)", "kind": "mg", "length": 0.95, "barrel_d": 0.02,
		"mantlet": false, "traverse_speed": 26.0, "traverse_accel": 100.0,
		"elev_min": -10.0, "elev_max": 20.0, "elev_speed": 20.0,
		"reload": 0.13, "shell": "mg762",
	},
	"pkt": {
		"name": "7.62 mm PKT (coax)", "kind": "mg", "length": 1.0, "barrel_d": 0.02,
		"mantlet": false, "traverse_speed": 22.0, "traverse_accel": 90.0,
		"elev_min": -5.0, "elev_max": 18.0, "elev_speed": 15.0,
		"reload": 0.12, "shell": "mg762",
	},
}

# ------------------------------------------------------------------- tanks ---

const TANKS := {
	"leopard_1": {
		"name": "Leopard 1", "role": "Main battle tank", "tier": 1, "level": 1,
		"nation": "Germany",
		"desc": "Cold War German MBT: fast, hard-hitting 105 mm gun, thin armor.",
		"stats": {"firepower": 0.62, "armor": 0.28, "mobility": 0.78},
		"model": "res://models/leopard_1.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 3.3, "length": 6.9, "bottom": 0.15, "top": 1.5},
		"turret": {"pivot": Vector3(0, 1.60, 0.08), "offset": Vector3.ZERO},
		"track_width": 2.7,
		"max_speed": 18.0, "accel": 3.2, "brake": 6.0,
		"colors": {"hull": Color(0.28, 0.32, 0.22), "turret": Color(0.30, 0.34, 0.24), "hull_dark": Color(0.20, 0.23, 0.16), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.40, 0.44, 0.32)},
		"gun": "l7a3",
		"mg": {"gun": "mg3"},
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 70.0, "normalize": 55.0,
				"pos": Vector3(0, 1.15, 3.2), "size": Vector3(3.1, 0.95, 0.3), "rot": Vector3(-60, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 50.0, "normalize": 0.0,
				"pos": Vector3(0, 0.5, 3.3), "size": Vector3(2.9, 0.8, 0.3), "rot": Vector3(-30, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 35.0, "normalize": 0.0,
				"pos": Vector3(-1.6, 0.85, 0), "size": Vector3(0.25, 1.3, 6.2)},
			{"id": "side_r", "label": "Right side", "thick": 35.0, "normalize": 0.0,
				"pos": Vector3(1.6, 0.85, 0), "size": Vector3(0.25, 1.3, 6.2)},
			{"id": "rear", "label": "Rear", "thick": 30.0, "normalize": 0.0,
				"pos": Vector3(0, 0.85, -3.35), "size": Vector3(2.9, 1.3, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Turret front", "thick": 80.0, "normalize": 0.0,
				"pos": Vector3(0, 0.3, 1.35), "size": Vector3(2.1, 0.65, 0.35)},
			{"id": "tside_l", "label": "Turret side", "thick": 60.0, "normalize": 0.0,
				"pos": Vector3(-1.05, 0.25, 0), "size": Vector3(0.25, 0.6, 2.4)},
			{"id": "tside_r", "label": "Turret side", "thick": 60.0, "normalize": 0.0,
				"pos": Vector3(1.05, 0.25, 0), "size": Vector3(0.25, 0.6, 2.4)},
			{"id": "trear", "label": "Turret rear", "thick": 50.0, "normalize": 0.0,
				"pos": Vector3(0, 0.25, -1.2), "size": Vector3(2.0, 0.6, 0.3)},
		],
		"addon_armor": [
			{"id": "skirt_l", "type": "skirt", "label": "Left skirt", "thick": 10.0,
				"pos": Vector3(-1.72, 0.75, 0), "size": Vector3(0.12, 0.8, 5.6), "ce_mult": 0.6},
			{"id": "skirt_r", "type": "skirt", "label": "Right skirt", "thick": 10.0,
				"pos": Vector3(1.72, 0.75, 0), "size": Vector3(0.12, 0.8, 5.6), "ce_mult": 0.6},
		],
		"modules": [
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 24.0, "repair": 12.0,
				"turret": false, "pos": Vector3(0, 0.8, -2.2), "size": Vector3(1.4, 0.8, 1.6)},
			{"id": "ammo", "name": "Ammo rack", "short": "AMO", "hp": 30.0, "repair": 0.0,
				"turret": false, "pos": Vector3(0, 0.7, -0.6), "size": Vector3(1.4, 0.6, 1.6)},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 18.0, "repair": 10.0,
				"turret": true, "pos": Vector3(0, 0.05, -0.4), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.4, 0.3, 0.4), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.45, 0.5, 0.1), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(-0.5, 0.6, -0.3), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.5, 0.5, 0.0), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "loader", "name": "Loader", "short": "LOA", "turret": true,
				"pos": Vector3(0.25, 0.4, -0.75), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(0, 0.9, 1.9), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.35, 0.45, 0), "size": Vector3(0.8, 0.85, 5.9)},
			{"id": "track_r", "pos": Vector3(1.35, 0.45, 0), "size": Vector3(0.8, 0.85, 5.9)},
		],
	},
	"leopard_2a4": {
		"name": "Leopard 2A4", "role": "Main battle tank", "tier": 2, "level": 2,
		"nation": "Germany",
		"desc": "Layered composite front and a 120 mm smoothbore; blowout ammo stowage.",
		"stats": {"firepower": 0.72, "armor": 0.75, "mobility": 0.80},
		"model": "res://models/leopard_2a4.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 3.66, "length": 7.8, "bottom": 0.15, "top": 1.55},
		"turret": {"pivot": Vector3(0, 1.76, -0.33), "offset": Vector3.ZERO},
		"track_width": 2.8,
		"max_speed": 20.0, "accel": 3.8, "brake": 6.5,
		"colors": {"hull": Color(0.28, 0.32, 0.22), "turret": Color(0.30, 0.34, 0.24), "hull_dark": Color(0.20, 0.23, 0.16), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.40, 0.44, 0.32)},
		"gun": "rh120_l44",
		"mg": {"gun": "mg3"},
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 450.0, "normalize": 55.0,
				"pos": Vector3(0, 1.2, 3.65), "size": Vector3(3.4, 1.0, 0.3), "rot": Vector3(-68, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 70.0, "normalize": 0.0,
				"pos": Vector3(0, 0.55, 3.75), "size": Vector3(3.2, 0.8, 0.3), "rot": Vector3(-30, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 35.0, "normalize": 0.0,
				"pos": Vector3(-1.78, 0.9, 0), "size": Vector3(0.25, 1.4, 7.0)},
			{"id": "side_r", "label": "Right side", "thick": 35.0, "normalize": 0.0,
				"pos": Vector3(1.78, 0.9, 0), "size": Vector3(0.25, 1.4, 7.0)},
			{"id": "rear", "label": "Rear", "thick": 35.0, "normalize": 0.0,
				"pos": Vector3(0, 0.9, -3.8), "size": Vector3(3.2, 1.4, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Turret front", "thick": 550.0, "normalize": 0.0,
				"pos": Vector3(0, 0.3, 1.5), "size": Vector3(2.4, 0.7, 0.35)},
			{"id": "tside_l", "label": "Turret side", "thick": 80.0, "normalize": 0.0,
				"pos": Vector3(-1.2, 0.3, 0), "size": Vector3(0.25, 0.7, 2.8)},
			{"id": "tside_r", "label": "Turret side", "thick": 80.0, "normalize": 0.0,
				"pos": Vector3(1.2, 0.3, 0), "size": Vector3(0.25, 0.7, 2.8)},
			{"id": "trear", "label": "Turret rear", "thick": 60.0, "normalize": 0.0,
				"pos": Vector3(0, 0.25, -1.5), "size": Vector3(2.3, 0.7, 0.3)},
		],
		"addon_armor": [
			{"id": "skirt_l", "type": "skirt", "label": "Left skirt", "thick": 12.0,
				"pos": Vector3(-1.9, 0.8, 0), "size": Vector3(0.12, 0.9, 6.4), "ce_mult": 0.6},
			{"id": "skirt_r", "type": "skirt", "label": "Right skirt", "thick": 12.0,
				"pos": Vector3(1.9, 0.8, 0), "size": Vector3(0.12, 0.9, 6.4), "ce_mult": 0.6},
		],
		"modules": [
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 26.0, "repair": 12.0,
				"turret": false, "pos": Vector3(0, 0.8, -2.7), "size": Vector3(1.5, 0.8, 1.6)},
			{"id": "ammo", "name": "Ammo rack (blowout)", "short": "AMO", "hp": 30.0, "repair": 0.0,
				"turret": false, "pos": Vector3(0, 0.7, -0.9), "size": Vector3(1.6, 0.6, 1.8), "blowout": true},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 18.0, "repair": 10.0,
				"turret": true, "pos": Vector3(0, 0.05, -0.4), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.45, 0.3, 0.4), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.5, 0.5, 0.1), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(-0.55, 0.6, -0.3), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.5, 0.5, 0.1), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "loader", "name": "Loader", "short": "LOA", "turret": true,
				"pos": Vector3(0.3, 0.45, -0.8), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(0, 0.9, 2.1), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.4, 0.45, 0), "size": Vector3(0.85, 0.85, 6.6)},
			{"id": "track_r", "pos": Vector3(1.4, 0.45, 0), "size": Vector3(0.85, 0.85, 6.6)},
		],
	},
	"leopard_2a6": {
		"name": "Leopard 2A6", "role": "Main battle tank", "tier": 3, "level": 3,
		"nation": "Germany",
		"desc": "L/55 120 mm and an up-armored wedge turret; best gun-in-class protection.",
		"stats": {"firepower": 0.80, "armor": 0.85, "mobility": 0.82},
		"model": "res://models/leopard_2a6.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 3.72, "length": 7.8, "bottom": 0.15, "top": 1.55},
		"turret": {"pivot": Vector3(0, 0.90, -0.10), "offset": Vector3.ZERO},
		"track_width": 2.72,
		"max_speed": 20.0, "accel": 4.0, "brake": 6.5,
		"colors": {"hull": Color(0.28, 0.32, 0.22), "turret": Color(0.30, 0.34, 0.24), "hull_dark": Color(0.20, 0.23, 0.16), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.40, 0.44, 0.32)},
		"gun": "rh120_l55",
		"mg": {"gun": "mg3"},
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 620.0, "normalize": 55.0,
				"pos": Vector3(0, 1.2, 3.65), "size": Vector3(3.5, 1.0, 0.3), "rot": Vector3(-68, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 80.0, "normalize": 0.0,
				"pos": Vector3(0, 0.55, 3.75), "size": Vector3(3.3, 0.8, 0.3), "rot": Vector3(-30, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 35.0, "normalize": 0.0,
				"pos": Vector3(-1.81, 0.9, 0), "size": Vector3(0.25, 1.4, 7.0)},
			{"id": "side_r", "label": "Right side", "thick": 35.0, "normalize": 0.0,
				"pos": Vector3(1.81, 0.9, 0), "size": Vector3(0.25, 1.4, 7.0)},
			{"id": "rear", "label": "Rear", "thick": 40.0, "normalize": 0.0,
				"pos": Vector3(0, 0.9, -3.8), "size": Vector3(3.3, 1.4, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Turret front (wedge)", "thick": 950.0, "normalize": 0.0,
				"pos": Vector3(0, 0.25, 1.5), "size": Vector3(2.4, 0.75, 0.35)},
			{"id": "tside_l", "label": "Turret side", "thick": 90.0, "normalize": 0.0,
				"pos": Vector3(-1.22, 0.3, 0), "size": Vector3(0.25, 0.7, 2.8)},
			{"id": "tside_r", "label": "Turret side", "thick": 90.0, "normalize": 0.0,
				"pos": Vector3(1.22, 0.3, 0), "size": Vector3(0.25, 0.7, 2.8)},
			{"id": "trear", "label": "Turret rear", "thick": 70.0, "normalize": 0.0,
				"pos": Vector3(0, 0.25, -1.5), "size": Vector3(2.3, 0.7, 0.3)},
		],
		"addon_armor": [
			{"id": "skirt_l", "type": "skirt", "label": "Left skirt", "thick": 12.0,
				"pos": Vector3(-1.93, 0.8, 0), "size": Vector3(0.12, 0.9, 6.4), "ce_mult": 0.6},
			{"id": "skirt_r", "type": "skirt", "label": "Right skirt", "thick": 12.0,
				"pos": Vector3(1.93, 0.8, 0), "size": Vector3(0.12, 0.9, 6.4), "ce_mult": 0.6},
		],
		"modules": [
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 26.0, "repair": 12.0,
				"turret": false, "pos": Vector3(0, 0.8, -2.7), "size": Vector3(1.5, 0.8, 1.6)},
			{"id": "ammo", "name": "Ammo rack (blowout)", "short": "AMO", "hp": 30.0, "repair": 0.0,
				"turret": false, "pos": Vector3(0, 0.7, -0.9), "size": Vector3(1.6, 0.6, 1.8), "blowout": true},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 18.0, "repair": 10.0,
				"turret": true, "pos": Vector3(0, 0.05, -0.4), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.45, 0.3, 0.4), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.5, 0.5, 0.1), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(-0.55, 0.6, -0.3), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.5, 0.5, 0.1), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "loader", "name": "Loader", "short": "LOA", "turret": true,
				"pos": Vector3(0.3, 0.45, -0.8), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(0, 0.9, 2.1), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.36, 0.45, 0), "size": Vector3(0.85, 0.85, 6.6)},
			{"id": "track_r", "pos": Vector3(1.36, 0.45, 0), "size": Vector3(0.85, 0.85, 6.6)},
		],
	},
	"m60a3": {
		"name": "M60A3 Patton", "role": "Main battle tank", "tier": 1, "level": 1,
		"nation": "America",
		"desc": "Classic US Patton: 105 mm rifle, strong turret front, dated mobility.",
		"stats": {"firepower": 0.55, "armor": 0.40, "mobility": 0.50},
		"model": "res://models/m60a3.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 3.64, "length": 7.1, "bottom": 0.15, "top": 1.5},
		"turret": {"pivot": Vector3(0, 1.42, 0.27), "offset": Vector3.ZERO},
		"track_width": 2.8,
		"max_speed": 15.0, "accel": 2.6, "brake": 5.5,
		"colors": {"hull": Color(0.29, 0.32, 0.23), "turret": Color(0.31, 0.34, 0.25), "hull_dark": Color(0.21, 0.24, 0.17), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.41, 0.44, 0.33)},
		"gun": "m68",
		"mg": {"gun": "m73"},
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 150.0, "normalize": 50.0,
				"pos": Vector3(0, 1.1, 3.3), "size": Vector3(3.4, 1.0, 0.3), "rot": Vector3(-65, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 90.0, "normalize": 0.0,
				"pos": Vector3(0, 0.5, 3.4), "size": Vector3(3.2, 0.8, 0.3), "rot": Vector3(-30, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 50.0, "normalize": 0.0,
				"pos": Vector3(-1.77, 0.85, 0), "size": Vector3(0.25, 1.3, 6.4)},
			{"id": "side_r", "label": "Right side", "thick": 50.0, "normalize": 0.0,
				"pos": Vector3(1.77, 0.85, 0), "size": Vector3(0.25, 1.3, 6.4)},
			{"id": "rear", "label": "Rear", "thick": 40.0, "normalize": 0.0,
				"pos": Vector3(0, 0.85, -3.45), "size": Vector3(3.2, 1.3, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Turret front", "thick": 260.0, "normalize": 0.0,
				"pos": Vector3(0, 0.3, 1.4), "size": Vector3(2.5, 0.75, 0.4)},
			{"id": "tside_l", "label": "Turret side", "thick": 130.0, "normalize": 0.0,
				"pos": Vector3(-1.25, 0.3, 0), "size": Vector3(0.25, 0.7, 2.8)},
			{"id": "tside_r", "label": "Turret side", "thick": 130.0, "normalize": 0.0,
				"pos": Vector3(1.25, 0.3, 0), "size": Vector3(0.25, 0.7, 2.8)},
			{"id": "trear", "label": "Turret rear", "thick": 90.0, "normalize": 0.0,
				"pos": Vector3(0, 0.3, -1.4), "size": Vector3(2.4, 0.7, 0.3)},
		],
		"addon_armor": [
			{"id": "skirt_l", "type": "skirt", "label": "Left skirt", "thick": 10.0,
				"pos": Vector3(-1.9, 0.75, 0), "size": Vector3(0.12, 0.85, 5.8), "ce_mult": 0.65},
			{"id": "skirt_r", "type": "skirt", "label": "Right skirt", "thick": 10.0,
				"pos": Vector3(1.9, 0.75, 0), "size": Vector3(0.12, 0.85, 5.8), "ce_mult": 0.65},
		],
		"modules": [
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 24.0, "repair": 12.0,
				"turret": false, "pos": Vector3(0, 0.8, -2.5), "size": Vector3(1.5, 0.8, 1.6)},
			{"id": "ammo", "name": "Ammo rack", "short": "AMO", "hp": 30.0, "repair": 0.0,
				"turret": false, "pos": Vector3(0, 0.7, -0.5), "size": Vector3(1.5, 0.6, 1.6)},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 18.0, "repair": 10.0,
				"turret": true, "pos": Vector3(0, 0.05, -0.4), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.45, 0.3, 0.4), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.5, 0.5, 0.1), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(-0.55, 0.6, -0.3), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.5, 0.5, 0.0), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "loader", "name": "Loader", "short": "LOA", "turret": true,
				"pos": Vector3(0.3, 0.4, -0.75), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(0, 0.9, 2.0), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.4, 0.45, 0), "size": Vector3(0.85, 0.85, 6.0)},
			{"id": "track_r", "pos": Vector3(1.4, 0.45, 0), "size": Vector3(0.85, 0.85, 6.0)},
		],
	},
	"sheridan": {
		"name": "M551 Sheridan", "role": "Light tank", "tier": 1, "level": 1,
		"nation": "America",
		"desc": "Air-droppable aluminum light tank with the 152 mm gun-launcher.",
		"stats": {"firepower": 0.60, "armor": 0.10, "mobility": 0.85},
		"model": "res://models/sheridan.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 2.86, "length": 6.4, "bottom": 0.15, "top": 1.45},
		"turret": {"pivot": Vector3(0, 1.70, 0.06), "offset": Vector3.ZERO},
		"track_width": 2.3,
		"max_speed": 19.0, "accel": 3.4, "brake": 6.0,
		"colors": {"hull": Color(0.29, 0.32, 0.23), "turret": Color(0.31, 0.34, 0.25), "hull_dark": Color(0.21, 0.24, 0.17), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.41, 0.44, 0.33)},
		"gun": "m81e1",
		"mg": {"gun": "m73"},
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 70.0, "normalize": 45.0,
				"pos": Vector3(0, 1.05, 3.0), "size": Vector3(2.7, 0.9, 0.3), "rot": Vector3(-60, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 30.0, "normalize": 0.0,
				"pos": Vector3(0, 0.45, 3.1), "size": Vector3(2.5, 0.7, 0.3), "rot": Vector3(-25, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 30.0, "normalize": 0.0,
				"pos": Vector3(-1.38, 0.8, 0), "size": Vector3(0.25, 1.2, 5.8)},
			{"id": "side_r", "label": "Right side", "thick": 30.0, "normalize": 0.0,
				"pos": Vector3(1.38, 0.8, 0), "size": Vector3(0.25, 1.2, 5.8)},
			{"id": "rear", "label": "Rear", "thick": 25.0, "normalize": 0.0,
				"pos": Vector3(0, 0.8, -3.1), "size": Vector3(2.5, 1.2, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Turret front", "thick": 70.0, "normalize": 0.0,
				"pos": Vector3(0, 0.25, 1.1), "size": Vector3(1.9, 0.6, 0.3)},
			{"id": "tside_l", "label": "Turret side", "thick": 40.0, "normalize": 0.0,
				"pos": Vector3(-0.95, 0.25, 0), "size": Vector3(0.25, 0.6, 2.0)},
			{"id": "tside_r", "label": "Turret side", "thick": 40.0, "normalize": 0.0,
				"pos": Vector3(0.95, 0.25, 0), "size": Vector3(0.25, 0.6, 2.0)},
			{"id": "trear", "label": "Turret rear", "thick": 30.0, "normalize": 0.0,
				"pos": Vector3(0, 0.2, -1.0), "size": Vector3(1.8, 0.6, 0.3)},
		],
		"modules": [
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 20.0, "repair": 10.0,
				"turret": false, "pos": Vector3(0, 0.75, -2.1), "size": Vector3(1.2, 0.75, 1.5)},
			{"id": "ammo", "name": "Ammo rack (caseless)", "short": "AMO", "hp": 26.0, "repair": 0.0,
				"turret": false, "pos": Vector3(0, 0.65, -0.4), "size": Vector3(1.2, 0.55, 1.4)},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 16.0, "repair": 10.0,
				"turret": true, "pos": Vector3(0, 0.0, -0.35), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.35, 0.3, 0.35), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.4, 0.5, 0.1), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(-0.45, 0.6, -0.2), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.45, 0.5, 0.0), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "loader", "name": "Loader", "short": "LOA", "turret": true,
				"pos": Vector3(0.25, 0.4, -0.6), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(0, 0.85, 1.8), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.15, 0.45, 0), "size": Vector3(0.7, 0.8, 5.4)},
			{"id": "track_r", "pos": Vector3(1.15, 0.45, 0), "size": Vector3(0.7, 0.8, 5.4)},
		],
	},
	"m10_booker": {
		"name": "M10 Booker", "role": "Fire support vehicle", "tier": 2, "level": 2,
		"nation": "America",
		"desc": "Mobile protected firepower: 105 mm gun on a Bradley-derived hull.",
		"stats": {"firepower": 0.68, "armor": 0.50, "mobility": 0.62},
		"model": "res://models/m10_booker.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 2.98, "length": 6.7, "bottom": 0.15, "top": 1.5},
		"turret": {"pivot": Vector3(0, 1.54, -1.11), "offset": Vector3.ZERO},
		"track_width": 2.4,
		"max_speed": 18.0, "accel": 3.0, "brake": 6.0,
		"colors": {"hull": Color(0.29, 0.32, 0.23), "turret": Color(0.31, 0.34, 0.25), "hull_dark": Color(0.21, 0.24, 0.17), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.41, 0.44, 0.33)},
		"gun": "m35_105",
		"mg": {"gun": "m240"},
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 250.0, "normalize": 30.0,
				"pos": Vector3(0, 1.15, 3.15), "size": Vector3(2.8, 1.0, 0.3), "rot": Vector3(-35, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 60.0, "normalize": 0.0,
				"pos": Vector3(0, 0.5, 3.25), "size": Vector3(2.6, 0.8, 0.3), "rot": Vector3(-20, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 45.0, "normalize": 0.0,
				"pos": Vector3(-1.44, 0.85, 0), "size": Vector3(0.25, 1.3, 6.1)},
			{"id": "side_r", "label": "Right side", "thick": 45.0, "normalize": 0.0,
				"pos": Vector3(1.44, 0.85, 0), "size": Vector3(0.25, 1.3, 6.1)},
			{"id": "rear", "label": "Rear", "thick": 40.0, "normalize": 0.0,
				"pos": Vector3(0, 0.85, -3.25), "size": Vector3(2.6, 1.3, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Turret front", "thick": 300.0, "normalize": 0.0,
				"pos": Vector3(0, 0.3, 1.3), "size": Vector3(2.1, 0.7, 0.35)},
			{"id": "tside_l", "label": "Turret side", "thick": 70.0, "normalize": 0.0,
				"pos": Vector3(-1.05, 0.3, 0), "size": Vector3(0.25, 0.65, 2.3)},
			{"id": "tside_r", "label": "Turret side", "thick": 70.0, "normalize": 0.0,
				"pos": Vector3(1.05, 0.3, 0), "size": Vector3(0.25, 0.65, 2.3)},
			{"id": "trear", "label": "Turret rear", "thick": 55.0, "normalize": 0.0,
				"pos": Vector3(0, 0.25, -1.2), "size": Vector3(2.0, 0.65, 0.3)},
		],
		"addon_armor": [
			{"id": "skirt_l", "type": "skirt", "label": "Left skirt", "thick": 10.0,
				"pos": Vector3(-1.55, 0.75, 0), "size": Vector3(0.12, 0.85, 5.4), "ce_mult": 0.65},
			{"id": "skirt_r", "type": "skirt", "label": "Right skirt", "thick": 10.0,
				"pos": Vector3(1.55, 0.75, 0), "size": Vector3(0.12, 0.85, 5.4), "ce_mult": 0.65},
		],
		"modules": [
			{"id": "engine", "name": "Engine (front)", "short": "ENG", "hp": 22.0, "repair": 11.0,
				"turret": false, "pos": Vector3(0, 0.85, 2.1), "size": Vector3(1.3, 0.8, 1.4)},
			{"id": "ammo", "name": "Ammo rack", "short": "AMO", "hp": 30.0, "repair": 0.0,
				"turret": false, "pos": Vector3(0, 0.7, -0.8), "size": Vector3(1.4, 0.6, 1.6)},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 18.0, "repair": 10.0,
				"turret": true, "pos": Vector3(0, 0.0, -0.4), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.4, 0.3, 0.4), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.45, 0.5, 0.1), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(-0.5, 0.6, -0.3), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.5, 0.5, 0.0), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "loader", "name": "Loader", "short": "LOA", "turret": true,
				"pos": Vector3(0.25, 0.4, -0.7), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(-0.9, 0.9, 2.2), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.2, 0.45, 0), "size": Vector3(0.75, 0.85, 5.7)},
			{"id": "track_r", "pos": Vector3(1.2, 0.45, 0), "size": Vector3(0.75, 0.85, 5.7)},
		],
	},
	"m2_bradley": {
		"name": "M2A3 Bradley", "role": "Infantry fighting vehicle", "tier": 2, "level": 2,
		"nation": "America",
		"desc": "TOW-equipped IFV: 25 mm autocannon, aluminum hull, side ERA.",
		"stats": {"firepower": 0.50, "armor": 0.20, "mobility": 0.65},
		"model": "res://models/m2_bradley.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 3.46, "length": 6.4, "bottom": 0.15, "top": 1.6},
		"turret": {"pivot": Vector3(0, 2.08, 0.27), "offset": Vector3.ZERO},
		"track_width": 2.6,
		"max_speed": 18.0, "accel": 3.0, "brake": 6.0,
		"colors": {"hull": Color(0.29, 0.32, 0.23), "turret": Color(0.31, 0.34, 0.25), "hull_dark": Color(0.21, 0.24, 0.17), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.41, 0.44, 0.33)},
		"gun": "m242",
		"mg": {"gun": "m240"},
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 100.0, "normalize": 30.0,
				"pos": Vector3(0, 1.2, 3.05), "size": Vector3(3.2, 1.0, 0.3), "rot": Vector3(-35, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 40.0, "normalize": 0.0,
				"pos": Vector3(0, 0.5, 3.15), "size": Vector3(3.0, 0.8, 0.3), "rot": Vector3(-20, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 35.0, "normalize": 0.0,
				"pos": Vector3(-1.68, 0.9, 0), "size": Vector3(0.25, 1.4, 5.9)},
			{"id": "side_r", "label": "Right side", "thick": 35.0, "normalize": 0.0,
				"pos": Vector3(1.68, 0.9, 0), "size": Vector3(0.25, 1.4, 5.9)},
			{"id": "rear", "label": "Rear ramp", "thick": 30.0, "normalize": 0.0,
				"pos": Vector3(0, 0.9, -3.1), "size": Vector3(3.0, 1.4, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Turret front", "thick": 60.0, "normalize": 0.0,
				"pos": Vector3(0, 0.2, 1.0), "size": Vector3(1.5, 0.5, 0.3)},
			{"id": "tside_l", "label": "Turret side", "thick": 40.0, "normalize": 0.0,
				"pos": Vector3(-0.75, 0.2, 0), "size": Vector3(0.25, 0.5, 1.7)},
			{"id": "tside_r", "label": "Turret side", "thick": 40.0, "normalize": 0.0,
				"pos": Vector3(0.75, 0.2, 0), "size": Vector3(0.25, 0.5, 1.7)},
			{"id": "trear", "label": "Turret rear", "thick": 30.0, "normalize": 0.0,
				"pos": Vector3(0, 0.15, -0.85), "size": Vector3(1.4, 0.5, 0.3)},
		],
		"addon_armor": [
			{"id": "era_side_l", "type": "era", "label": "Left side ERA", "thick": 15.0,
				"pos": Vector3(-1.82, 0.85, 0), "size": Vector3(0.14, 0.9, 4.4), "ke_mult": 0.95},
			{"id": "era_side_r", "type": "era", "label": "Right side ERA", "thick": 15.0,
				"pos": Vector3(1.82, 0.85, 0), "size": Vector3(0.14, 0.9, 4.4), "ke_mult": 0.95},
		],
		"modules": [
			{"id": "engine", "name": "Engine (front)", "short": "ENG", "hp": 22.0, "repair": 11.0,
				"turret": false, "pos": Vector3(0, 0.85, 2.2), "size": Vector3(1.5, 0.8, 1.4)},
			{"id": "ammo", "name": "Ammo rack", "short": "AMO", "hp": 26.0, "repair": 0.0,
				"turret": false, "pos": Vector3(0, 0.7, -0.9), "size": Vector3(1.4, 0.6, 1.6)},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 14.0, "repair": 8.0,
				"turret": true, "pos": Vector3(0, 0.0, -0.3), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.35, 0.25, 0.35), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.4, 0.4, 0.1), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(-0.4, 0.55, -0.15), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.4, 0.45, 0.0), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(-0.95, 0.9, 2.3), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.3, 0.45, 0), "size": Vector3(0.8, 0.85, 5.4)},
			{"id": "track_r", "pos": Vector3(1.3, 0.45, 0), "size": Vector3(0.8, 0.85, 5.4)},
		],
	},
	"m1a2": {
		"name": "M1A2 SEP Abrams", "role": "Main battle tank", "tier": 3, "level": 3,
		"nation": "America",
		"desc": "Turbine-powered heavyweight: Chobham-style armor and a blowout ammo bustle.",
		"stats": {"firepower": 0.92, "armor": 0.90, "mobility": 0.85},
		"model": "res://models/m1a2.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 3.66, "length": 8.0, "bottom": 0.15, "top": 1.55},
		"turret": {"pivot": Vector3(0, 1.46, -0.05), "offset": Vector3.ZERO},
		"track_width": 2.85,
		"max_speed": 19.0, "accel": 4.2, "brake": 6.5,
		"colors": {"hull": Color(0.29, 0.32, 0.23), "turret": Color(0.31, 0.34, 0.25), "hull_dark": Color(0.21, 0.24, 0.17), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.41, 0.44, 0.33)},
		"gun": "m256",
		"mg": {"gun": "m240"},
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 600.0, "normalize": 60.0,
				"pos": Vector3(0, 1.2, 3.75), "size": Vector3(3.4, 1.0, 0.3), "rot": Vector3(-80, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 80.0, "normalize": 0.0,
				"pos": Vector3(0, 0.55, 3.85), "size": Vector3(3.2, 0.8, 0.3), "rot": Vector3(-35, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 45.0, "normalize": 0.0,
				"pos": Vector3(-1.78, 0.9, 0), "size": Vector3(0.25, 1.4, 7.2)},
			{"id": "side_r", "label": "Right side", "thick": 45.0, "normalize": 0.0,
				"pos": Vector3(1.78, 0.9, 0), "size": Vector3(0.25, 1.4, 7.2)},
			{"id": "rear", "label": "Rear", "thick": 50.0, "normalize": 0.0,
				"pos": Vector3(0, 0.9, -3.9), "size": Vector3(3.2, 1.4, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Turret front", "thick": 800.0, "normalize": 0.0,
				"pos": Vector3(0, 0.3, 1.6), "size": Vector3(2.6, 0.75, 0.4)},
			{"id": "tside_l", "label": "Turret side", "thick": 250.0, "normalize": 0.0,
				"pos": Vector3(-1.3, 0.3, 0), "size": Vector3(0.25, 0.7, 3.0)},
			{"id": "tside_r", "label": "Turret side", "thick": 250.0, "normalize": 0.0,
				"pos": Vector3(1.3, 0.3, 0), "size": Vector3(0.25, 0.7, 3.0)},
			{"id": "trear", "label": "Turret rear", "thick": 120.0, "normalize": 0.0,
				"pos": Vector3(0, 0.3, -1.5), "size": Vector3(2.5, 0.7, 0.35)},
		],
		"modules": [
			{"id": "engine", "name": "Gas turbine", "short": "ENG", "hp": 30.0, "repair": 14.0,
				"turret": false, "pos": Vector3(0, 0.8, -3.0), "size": Vector3(1.6, 0.85, 1.7)},
			{"id": "ammo", "name": "Ammo bustle (blowout)", "short": "AMO", "hp": 30.0, "repair": 0.0,
				"turret": true, "pos": Vector3(0, 0.2, -1.6), "size": Vector3(1.8, 0.6, 1.2), "blowout": true},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 18.0, "repair": 10.0,
				"turret": true, "pos": Vector3(0, 0.05, -0.5), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.45, 0.3, 0.5), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.5, 0.5, 0.2), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(0.5, 0.6, -0.35), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.45, 0.5, 0.15), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "loader", "name": "Loader", "short": "LOA", "turret": true,
				"pos": Vector3(-0.5, 0.45, -0.5), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(0, 0.9, 2.3), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.43, 0.45, 0), "size": Vector3(0.85, 0.85, 6.8)},
			{"id": "track_r", "pos": Vector3(1.43, 0.45, 0), "size": Vector3(0.85, 0.85, 6.8)},
		],
	},
	"m109a3": {
		"name": "M109A3", "role": "Self-propelled howitzer", "tier": 3, "level": 3,
		"nation": "America",
		"desc": "155 mm self-propelled howitzer: devastating shells, paper-thin armor.",
		"stats": {"firepower": 0.90, "armor": 0.05, "mobility": 0.40},
		"model": "res://models/m109a3.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 3.36, "length": 7.3, "bottom": 0.15, "top": 1.6},
		"turret": {"pivot": Vector3(0, 1.70, -0.85), "offset": Vector3.ZERO},
		"track_width": 2.72,
		"max_speed": 11.0, "accel": 2.0, "brake": 5.0,
		"colors": {"hull": Color(0.29, 0.32, 0.23), "turret": Color(0.31, 0.34, 0.25), "hull_dark": Color(0.21, 0.24, 0.17), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.41, 0.44, 0.33)},
		"gun": "m185",
		"mg": {"gun": "m73"},
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 32.0, "normalize": 40.0,
				"pos": Vector3(0, 1.2, 3.5), "size": Vector3(3.1, 1.0, 0.3), "rot": Vector3(-40, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 30.0, "normalize": 0.0,
				"pos": Vector3(0, 0.5, 3.55), "size": Vector3(2.9, 0.8, 0.3), "rot": Vector3(-25, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 32.0, "normalize": 0.0,
				"pos": Vector3(-1.63, 0.95, 0), "size": Vector3(0.25, 1.5, 6.6)},
			{"id": "side_r", "label": "Right side", "thick": 32.0, "normalize": 0.0,
				"pos": Vector3(1.63, 0.95, 0), "size": Vector3(0.25, 1.5, 6.6)},
			{"id": "rear", "label": "Rear", "thick": 32.0, "normalize": 0.0,
				"pos": Vector3(0, 0.95, -3.55), "size": Vector3(2.9, 1.5, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Turret front", "thick": 32.0, "normalize": 0.0,
				"pos": Vector3(0, 0.3, 1.3), "size": Vector3(2.4, 0.8, 0.3)},
			{"id": "tside_l", "label": "Turret side", "thick": 32.0, "normalize": 0.0,
				"pos": Vector3(-1.2, 0.3, 0), "size": Vector3(0.25, 0.8, 2.4)},
			{"id": "tside_r", "label": "Turret side", "thick": 32.0, "normalize": 0.0,
				"pos": Vector3(1.2, 0.3, 0), "size": Vector3(0.25, 0.8, 2.4)},
			{"id": "trear", "label": "Turret rear", "thick": 32.0, "normalize": 0.0,
				"pos": Vector3(0, 0.3, -1.3), "size": Vector3(2.3, 0.8, 0.3)},
		],
		"modules": [
			{"id": "engine", "name": "Engine (front)", "short": "ENG", "hp": 22.0, "repair": 11.0,
				"turret": false, "pos": Vector3(0, 0.85, 2.4), "size": Vector3(1.5, 0.8, 1.5)},
			{"id": "ammo", "name": "Ammo rack", "short": "AMO", "hp": 32.0, "repair": 0.0,
				"turret": false, "pos": Vector3(0, 0.8, -1.2), "size": Vector3(1.8, 0.7, 2.0)},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 18.0, "repair": 10.0,
				"turret": true, "pos": Vector3(0, 0.05, -0.4), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.4, 0.3, 0.4), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.45, 0.5, 0.1), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(-0.5, 0.6, -0.3), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.5, 0.5, 0.0), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "loader", "name": "Loader", "short": "LOA", "turret": true,
				"pos": Vector3(0.25, 0.4, -0.7), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(-0.9, 0.9, 2.5), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.36, 0.45, 0), "size": Vector3(0.8, 0.85, 6.2)},
			{"id": "track_r", "pos": Vector3(1.36, 0.45, 0), "size": Vector3(0.8, 0.85, 6.2)},
		],
	},
	"btr82a": {
		"name": "BTR-82A", "role": "Armored personnel carrier", "tier": 1, "level": 1,
		"nation": "Russia",
		"desc": "8x8 wheeled APC with a 30 mm autocannon; armor stops bullets only.",
		"stats": {"firepower": 0.30, "armor": 0.05, "mobility": 0.70},
		"model": "res://models/btr82a.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 2.88, "length": 7.7, "bottom": 0.15, "top": 2.0},
		"turret": {"pivot": Vector3(0, 1.99, 0.72), "offset": Vector3.ZERO},
		"track_width": 2.5,
		"max_speed": 19.0, "accel": 3.6, "brake": 6.0,
		"colors": {"hull": Color(0.34, 0.36, 0.26), "turret": Color(0.36, 0.38, 0.28), "hull_dark": Color(0.25, 0.27, 0.19), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.44, 0.46, 0.34)},
		"gun": "2a72",
		"mg": {"gun": "pkt"},
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 10.0, "normalize": 45.0,
				"pos": Vector3(0, 1.5, 3.7), "size": Vector3(2.7, 1.2, 0.3), "rot": Vector3(-45, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 8.0, "normalize": 0.0,
				"pos": Vector3(0, 0.7, 3.75), "size": Vector3(2.5, 1.0, 0.3), "rot": Vector3(-25, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 7.0, "normalize": 0.0,
				"pos": Vector3(-1.39, 1.1, 0), "size": Vector3(0.25, 1.8, 7.0)},
			{"id": "side_r", "label": "Right side", "thick": 7.0, "normalize": 0.0,
				"pos": Vector3(1.39, 1.1, 0), "size": Vector3(0.25, 1.8, 7.0)},
			{"id": "rear", "label": "Rear", "thick": 6.0, "normalize": 0.0,
				"pos": Vector3(0, 1.1, -3.75), "size": Vector3(2.5, 1.8, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Turret front", "thick": 10.0, "normalize": 0.0,
				"pos": Vector3(0, 0.15, 0.9), "size": Vector3(1.4, 0.5, 0.3)},
			{"id": "tside_l", "label": "Turret side", "thick": 8.0, "normalize": 0.0,
				"pos": Vector3(-0.7, 0.15, 0), "size": Vector3(0.25, 0.5, 1.5)},
			{"id": "tside_r", "label": "Turret side", "thick": 8.0, "normalize": 0.0,
				"pos": Vector3(0.7, 0.15, 0), "size": Vector3(0.25, 0.5, 1.5)},
			{"id": "trear", "label": "Turret rear", "thick": 8.0, "normalize": 0.0,
				"pos": Vector3(0, 0.1, -0.75), "size": Vector3(1.3, 0.5, 0.3)},
		],
		"modules": [
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 18.0, "repair": 9.0,
				"turret": false, "pos": Vector3(0, 0.9, -2.8), "size": Vector3(1.3, 0.8, 1.5)},
			{"id": "ammo", "name": "Ammo rack", "short": "AMO", "hp": 22.0, "repair": 0.0,
				"turret": false, "pos": Vector3(0, 0.9, -0.6), "size": Vector3(1.2, 0.6, 1.4)},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 14.0, "repair": 8.0,
				"turret": true, "pos": Vector3(0, 0.0, -0.25), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.3, 0.2, 0.3), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.35, 0.35, 0.1), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(-0.35, 0.5, -0.1), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.35, 0.45, 0.0), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(0, 1.2, 2.6), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.25, 0.45, 0), "size": Vector3(0.8, 0.85, 6.5)},
			{"id": "track_r", "pos": Vector3(1.25, 0.45, 0), "size": Vector3(0.8, 0.85, 6.5)},
		],
	},
	"btr4e": {
		"name": "BTR-4E", "role": "Infantry fighting vehicle", "tier": 2, "level": 2,
		"nation": "Russia",
		"desc": "Ukrainian 8x8 IFV: front engine, 30 mm weapon module, amphibious.",
		"stats": {"firepower": 0.38, "armor": 0.15, "mobility": 0.68},
		"model": "res://models/btr4e.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 3.18, "length": 7.7, "bottom": 0.15, "top": 2.05},
		"turret": {"pivot": Vector3(0, 2.21, -0.57), "offset": Vector3.ZERO},
		"track_width": 2.6,
		"max_speed": 18.0, "accel": 3.4, "brake": 6.0,
		"colors": {"hull": Color(0.34, 0.36, 0.26), "turret": Color(0.36, 0.38, 0.28), "hull_dark": Color(0.25, 0.27, 0.19), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.44, 0.46, 0.34)},
		"gun": "2a72",
		"mg": {"gun": "pkt"},
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 30.0, "normalize": 40.0,
				"pos": Vector3(0, 1.55, 3.7), "size": Vector3(2.9, 1.2, 0.3), "rot": Vector3(-40, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 15.0, "normalize": 0.0,
				"pos": Vector3(0, 0.7, 3.75), "size": Vector3(2.7, 1.0, 0.3), "rot": Vector3(-25, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 12.0, "normalize": 0.0,
				"pos": Vector3(-1.54, 1.15, 0), "size": Vector3(0.25, 1.9, 7.0)},
			{"id": "side_r", "label": "Right side", "thick": 12.0, "normalize": 0.0,
				"pos": Vector3(1.54, 1.15, 0), "size": Vector3(0.25, 1.9, 7.0)},
			{"id": "rear", "label": "Rear ramp", "thick": 10.0, "normalize": 0.0,
				"pos": Vector3(0, 1.15, -3.75), "size": Vector3(2.7, 1.9, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Module front", "thick": 30.0, "normalize": 0.0,
				"pos": Vector3(0, 0.2, 1.0), "size": Vector3(1.5, 0.55, 0.3)},
			{"id": "tside_l", "label": "Module side", "thick": 20.0, "normalize": 0.0,
				"pos": Vector3(-0.75, 0.2, 0), "size": Vector3(0.25, 0.55, 1.7)},
			{"id": "tside_r", "label": "Module side", "thick": 20.0, "normalize": 0.0,
				"pos": Vector3(0.75, 0.2, 0), "size": Vector3(0.25, 0.55, 1.7)},
			{"id": "trear", "label": "Module rear", "thick": 15.0, "normalize": 0.0,
				"pos": Vector3(0, 0.15, -0.85), "size": Vector3(1.4, 0.55, 0.3)},
		],
		"modules": [
			{"id": "engine", "name": "Engine (front)", "short": "ENG", "hp": 20.0, "repair": 10.0,
				"turret": false, "pos": Vector3(0, 0.95, 2.4), "size": Vector3(1.5, 0.9, 1.4)},
			{"id": "ammo", "name": "Ammo rack", "short": "AMO", "hp": 24.0, "repair": 0.0,
				"turret": false, "pos": Vector3(0, 1.0, -1.0), "size": Vector3(1.3, 0.6, 1.5)},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 14.0, "repair": 8.0,
				"turret": true, "pos": Vector3(0, 0.0, -0.3), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.35, 0.25, 0.35), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.4, 0.4, 0.1), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(-0.4, 0.55, -0.15), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.4, 0.45, 0.0), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(-0.9, 1.25, 2.5), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.3, 0.45, 0), "size": Vector3(0.8, 0.85, 6.5)},
			{"id": "track_r", "pos": Vector3(1.3, 0.45, 0), "size": Vector3(0.8, 0.85, 6.5)},
		],
	},
	"t64b": {
		"name": "T-64B", "role": "Main battle tank", "tier": 2, "level": 2,
		"nation": "Russia",
		"desc": "Soviet composite-armor MBT with autoloader and 125 mm gun-launched missiles.",
		"stats": {"firepower": 0.70, "armor": 0.65, "mobility": 0.60},
		"model": "res://models/t64b.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 3.04, "length": 5.5, "bottom": 0.15, "top": 1.45},
		"turret": {"pivot": Vector3(0, 1.50, -0.20), "offset": Vector3.ZERO},
		"track_width": 2.6,
		"max_speed": 16.0, "accel": 3.0, "brake": 5.5,
		"colors": {"hull": Color(0.34, 0.36, 0.26), "turret": Color(0.36, 0.38, 0.28), "hull_dark": Color(0.25, 0.27, 0.19), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.44, 0.46, 0.34)},
		"gun": "2a46",
		"mg": {"gun": "pkt"},
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 450.0, "normalize": 60.0,
				"pos": Vector3(0, 1.1, 2.55), "size": Vector3(2.85, 0.95, 0.3), "rot": Vector3(-68, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 100.0, "normalize": 0.0,
				"pos": Vector3(0, 0.5, 2.65), "size": Vector3(2.7, 0.8, 0.3), "rot": Vector3(-30, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 80.0, "normalize": 0.0,
				"pos": Vector3(-1.47, 0.8, 0), "size": Vector3(0.25, 1.25, 5.0)},
			{"id": "side_r", "label": "Right side", "thick": 80.0, "normalize": 0.0,
				"pos": Vector3(1.47, 0.8, 0), "size": Vector3(0.25, 1.25, 5.0)},
			{"id": "rear", "label": "Rear", "thick": 60.0, "normalize": 0.0,
				"pos": Vector3(0, 0.8, -2.65), "size": Vector3(2.7, 1.25, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Turret front (composite)", "thick": 500.0, "normalize": 0.0,
				"pos": Vector3(0, 0.25, 1.3), "size": Vector3(2.0, 0.65, 0.35)},
			{"id": "tside_l", "label": "Turret side", "thick": 150.0, "normalize": 0.0,
				"pos": Vector3(-1.0, 0.25, 0), "size": Vector3(0.25, 0.65, 2.2)},
			{"id": "tside_r", "label": "Turret side", "thick": 150.0, "normalize": 0.0,
				"pos": Vector3(1.0, 0.25, 0), "size": Vector3(0.25, 0.65, 2.2)},
			{"id": "trear", "label": "Turret rear", "thick": 100.0, "normalize": 0.0,
				"pos": Vector3(0, 0.2, -1.1), "size": Vector3(1.9, 0.65, 0.3)},
		],
		"modules": [
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 24.0, "repair": 12.0,
				"turret": false, "pos": Vector3(0, 0.8, -2.0), "size": Vector3(1.4, 0.8, 1.5)},
			{"id": "ammo", "name": "Ammo carousel", "short": "AMO", "hp": 30.0, "repair": 0.0,
				"turret": false, "pos": Vector3(0, 0.65, -0.4), "size": Vector3(1.2, 0.55, 1.3)},
			{"id": "autoloader", "name": "Autoloader", "short": "AUT", "hp": 20.0, "repair": 8.0,
				"turret": false, "pos": Vector3(0, 0.55, -0.9), "size": Vector3(1.0, 0.5, 0.8)},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 18.0, "repair": 10.0,
				"turret": true, "pos": Vector3(0, 0.0, -0.35), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.35, 0.3, 0.4), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.4, 0.45, 0.1), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(-0.45, 0.55, -0.2), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.4, 0.45, 0.0), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(0, 0.85, 1.6), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.3, 0.45, 0), "size": Vector3(0.8, 0.85, 4.7)},
			{"id": "track_r", "pos": Vector3(1.3, 0.45, 0), "size": Vector3(0.8, 0.85, 4.7)},
		],
	},
	"t64bv": {
		"name": "T-64BV", "role": "Main battle tank", "tier": 3, "level": 3,
		"nation": "Russia",
		"desc": "T-64B wearing Kontakt-1 ERA tiles over hull and turret.",
		"stats": {"firepower": 0.72, "armor": 0.78, "mobility": 0.60},
		"model": "res://models/t64bv.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 3.68, "length": 6.4, "bottom": 0.15, "top": 1.45},
		"turret": {"pivot": Vector3(0, 1.47, -0.36), "offset": Vector3.ZERO},
		"track_width": 2.8,
		"max_speed": 16.0, "accel": 3.0, "brake": 5.5,
		"colors": {"hull": Color(0.34, 0.36, 0.26), "turret": Color(0.36, 0.38, 0.28), "hull_dark": Color(0.25, 0.27, 0.19), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.44, 0.46, 0.34)},
		"gun": "2a46v",
		"mg": {"gun": "pkt"},
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 500.0, "normalize": 60.0,
				"pos": Vector3(0, 1.1, 2.95), "size": Vector3(3.4, 1.0, 0.3), "rot": Vector3(-68, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 110.0, "normalize": 0.0,
				"pos": Vector3(0, 0.5, 3.1), "size": Vector3(3.2, 0.8, 0.3), "rot": Vector3(-30, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 80.0, "normalize": 0.0,
				"pos": Vector3(-1.79, 0.85, 0), "size": Vector3(0.25, 1.3, 5.8)},
			{"id": "side_r", "label": "Right side", "thick": 80.0, "normalize": 0.0,
				"pos": Vector3(1.79, 0.85, 0), "size": Vector3(0.25, 1.3, 5.8)},
			{"id": "rear", "label": "Rear", "thick": 70.0, "normalize": 0.0,
				"pos": Vector3(0, 0.85, -3.1), "size": Vector3(3.2, 1.3, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Turret front (composite)", "thick": 550.0, "normalize": 0.0,
				"pos": Vector3(0, 0.25, 1.35), "size": Vector3(2.2, 0.7, 0.35)},
			{"id": "tside_l", "label": "Turret side", "thick": 160.0, "normalize": 0.0,
				"pos": Vector3(-1.1, 0.25, 0), "size": Vector3(0.25, 0.7, 2.4)},
			{"id": "tside_r", "label": "Turret side", "thick": 160.0, "normalize": 0.0,
				"pos": Vector3(1.1, 0.25, 0), "size": Vector3(0.25, 0.7, 2.4)},
			{"id": "trear", "label": "Turret rear", "thick": 110.0, "normalize": 0.0,
				"pos": Vector3(0, 0.2, -1.15), "size": Vector3(2.1, 0.7, 0.3)},
		],
		"addon_armor": [
			{"id": "era_tfront", "type": "era", "label": "Turret front ERA", "thick": 25.0,
				"pos": Vector3(0, 0.25, 1.6), "size": Vector3(2.2, 0.7, 0.2), "turret": true, "ke_mult": 0.9},
			{"id": "era_tside_l", "type": "era", "label": "Turret side ERA", "thick": 25.0,
				"pos": Vector3(-1.22, 0.25, 0), "size": Vector3(0.16, 0.7, 2.4), "turret": true, "ke_mult": 0.88},
			{"id": "era_tside_r", "type": "era", "label": "Turret side ERA", "thick": 25.0,
				"pos": Vector3(1.22, 0.25, 0), "size": Vector3(0.16, 0.7, 2.4), "turret": true, "ke_mult": 0.88},
			{"id": "era_side_l", "type": "era", "label": "Hull side ERA", "thick": 25.0,
				"pos": Vector3(-1.92, 0.85, 0), "size": Vector3(0.14, 0.9, 5.0), "ke_mult": 0.85},
			{"id": "era_side_r", "type": "era", "label": "Hull side ERA", "thick": 25.0,
				"pos": Vector3(1.92, 0.85, 0), "size": Vector3(0.14, 0.9, 5.0), "ke_mult": 0.85},
		],
		"modules": [
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 24.0, "repair": 12.0,
				"turret": false, "pos": Vector3(0, 0.8, -2.4), "size": Vector3(1.4, 0.8, 1.5)},
			{"id": "ammo", "name": "Ammo carousel", "short": "AMO", "hp": 30.0, "repair": 0.0,
				"turret": false, "pos": Vector3(0, 0.65, -0.4), "size": Vector3(1.2, 0.55, 1.3)},
			{"id": "autoloader", "name": "Autoloader", "short": "AUT", "hp": 20.0, "repair": 8.0,
				"turret": false, "pos": Vector3(0, 0.55, -0.9), "size": Vector3(1.0, 0.5, 0.8)},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 18.0, "repair": 10.0,
				"turret": true, "pos": Vector3(0, 0.0, -0.35), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.35, 0.3, 0.4), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.4, 0.45, 0.1), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(-0.45, 0.55, -0.2), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.4, 0.45, 0.0), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(0, 0.85, 1.9), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.4, 0.45, 0), "size": Vector3(0.85, 0.85, 5.4)},
			{"id": "track_r", "pos": Vector3(1.4, 0.45, 0), "size": Vector3(0.85, 0.85, 5.4)},
		],
	},
	"rusart": {
		"name": "2S7 Pion", "role": "Heavy artillery", "tier": 3, "level": 3,
		"nation": "Russia",
		"desc": "203 mm self-propelled cannon: one shell obliterates anything it touches.",
		"stats": {"firepower": 0.95, "armor": 0.05, "mobility": 0.35},
		"model": "res://models/rusart.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 3.78, "length": 8.3, "bottom": 0.15, "top": 1.4},
		"turret": {"pivot": Vector3(0, 1.80, 0.0), "offset": Vector3.ZERO},
		"track_width": 3.0,
		"max_speed": 12.0, "accel": 2.2, "brake": 5.0,
		"colors": {"hull": Color(0.34, 0.36, 0.26), "turret": Color(0.36, 0.38, 0.28), "hull_dark": Color(0.25, 0.27, 0.19), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.44, 0.46, 0.34)},
		"gun": "2a44",
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 20.0, "normalize": 30.0,
				"pos": Vector3(0, 1.1, 4.0), "size": Vector3(3.5, 1.0, 0.3), "rot": Vector3(-30, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 15.0, "normalize": 0.0,
				"pos": Vector3(0, 0.5, 4.05), "size": Vector3(3.3, 0.8, 0.3), "rot": Vector3(-20, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 20.0, "normalize": 0.0,
				"pos": Vector3(-1.84, 0.8, 0), "size": Vector3(0.25, 1.2, 7.4)},
			{"id": "side_r", "label": "Right side", "thick": 20.0, "normalize": 0.0,
				"pos": Vector3(1.84, 0.8, 0), "size": Vector3(0.25, 1.2, 7.4)},
			{"id": "rear", "label": "Rear", "thick": 15.0, "normalize": 0.0,
				"pos": Vector3(0, 0.8, -4.05), "size": Vector3(3.3, 1.2, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Turret front", "thick": 20.0, "normalize": 0.0,
				"pos": Vector3(0, 0.35, 1.2), "size": Vector3(2.4, 0.7, 0.3)},
			{"id": "tside_l", "label": "Turret side", "thick": 15.0, "normalize": 0.0,
				"pos": Vector3(-1.2, 0.3, 0), "size": Vector3(0.25, 0.7, 2.2)},
			{"id": "tside_r", "label": "Turret side", "thick": 15.0, "normalize": 0.0,
				"pos": Vector3(1.2, 0.3, 0), "size": Vector3(0.25, 0.7, 2.2)},
			{"id": "trear", "label": "Turret rear", "thick": 15.0, "normalize": 0.0,
				"pos": Vector3(0, 0.25, -1.2), "size": Vector3(2.3, 0.7, 0.3)},
		],
		"modules": [
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 22.0, "repair": 11.0,
				"turret": false, "pos": Vector3(0, 0.75, -3.0), "size": Vector3(1.5, 0.8, 1.6)},
			{"id": "ammo", "name": "Ammo rack", "short": "AMO", "hp": 32.0, "repair": 0.0,
				"turret": false, "pos": Vector3(0, 0.7, -1.5), "size": Vector3(1.6, 0.6, 1.6)},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 18.0, "repair": 10.0,
				"turret": true, "pos": Vector3(0, 0.05, -0.4), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.4, 0.3, 0.4), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.45, 0.5, 0.1), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(-0.5, 0.6, -0.3), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.5, 0.5, 0.0), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "loader", "name": "Loader", "short": "LOA", "turret": true,
				"pos": Vector3(0.25, 0.4, -0.7), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(0, 0.85, 2.6), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.5, 0.45, 0), "size": Vector3(0.9, 0.85, 7.0)},
			{"id": "track_r", "pos": Vector3(1.5, 0.45, 0), "size": Vector3(0.9, 0.85, 7.0)},
		],
	},
	"t84bm": {
		"name": "T-84BM Oplot", "role": "Main battle tank", "tier": 4, "level": 4,
		"nation": "Russia",
		"desc": "Modern Oplot: layered + ERA armor, 125 mm KBA3, tandem ATGMs, no loader.",
		"stats": {"firepower": 0.85, "armor": 0.88, "mobility": 0.78},
		"model": "res://models/t84bm.glb", "model_scale": 1.0, "style": "panther",
		"hull": {"width": 3.7, "length": 9.1, "bottom": 0.15, "top": 1.5},
		"turret": {"pivot": Vector3(0, 1.88, -0.16), "offset": Vector3.ZERO},
		"track_width": 3.56,
		"max_speed": 19.0, "accel": 3.8, "brake": 6.5,
		"colors": {"hull": Color(0.34, 0.36, 0.26), "turret": Color(0.36, 0.38, 0.28), "hull_dark": Color(0.25, 0.27, 0.19), "track": Color(0.22, 0.22, 0.22), "wheel": Color(0.18, 0.18, 0.18), "accent": Color(0.44, 0.46, 0.34)},
		"gun": "kba3",
		"mg": {"gun": "pkt"},
		"plates": [
			{"id": "glacis", "label": "Upper front", "thick": 550.0, "normalize": 60.0,
				"pos": Vector3(0, 1.15, 4.3), "size": Vector3(3.4, 1.0, 0.3), "rot": Vector3(-68, 0, 0)},
			{"id": "lfront", "label": "Lower front", "thick": 120.0, "normalize": 0.0,
				"pos": Vector3(0, 0.5, 4.35), "size": Vector3(3.2, 0.8, 0.3), "rot": Vector3(-30, 0, 0)},
			{"id": "side_l", "label": "Left side", "thick": 80.0, "normalize": 0.0,
				"pos": Vector3(-1.8, 0.85, 0), "size": Vector3(0.25, 1.3, 8.2)},
			{"id": "side_r", "label": "Right side", "thick": 80.0, "normalize": 0.0,
				"pos": Vector3(1.8, 0.85, 0), "size": Vector3(0.25, 1.3, 8.2)},
			{"id": "rear", "label": "Rear", "thick": 70.0, "normalize": 0.0,
				"pos": Vector3(0, 0.85, -4.4), "size": Vector3(3.2, 1.3, 0.25)},
		],
		"turret_plates": [
			{"id": "tfront", "label": "Turret front (composite)", "thick": 750.0, "normalize": 0.0,
				"pos": Vector3(0, 0.3, 1.55), "size": Vector3(2.5, 0.75, 0.35)},
			{"id": "tside_l", "label": "Turret side", "thick": 200.0, "normalize": 0.0,
				"pos": Vector3(-1.25, 0.3, 0), "size": Vector3(0.25, 0.75, 2.8)},
			{"id": "tside_r", "label": "Turret side", "thick": 200.0, "normalize": 0.0,
				"pos": Vector3(1.25, 0.3, 0), "size": Vector3(0.25, 0.75, 2.8)},
			{"id": "trear", "label": "Turret rear", "thick": 130.0, "normalize": 0.0,
				"pos": Vector3(0, 0.25, -1.5), "size": Vector3(2.4, 0.75, 0.3)},
		],
		"addon_armor": [
			{"id": "era_tfront", "type": "era", "label": "Turret front ERA", "thick": 25.0,
				"pos": Vector3(0, 0.3, 1.85), "size": Vector3(2.5, 0.75, 0.2), "turret": true, "ke_mult": 0.9},
			{"id": "era_tside_l", "type": "era", "label": "Turret side ERA", "thick": 25.0,
				"pos": Vector3(-1.37, 0.3, 0), "size": Vector3(0.16, 0.75, 2.8), "turret": true, "ke_mult": 0.88},
			{"id": "era_tside_r", "type": "era", "label": "Turret side ERA", "thick": 25.0,
				"pos": Vector3(1.37, 0.3, 0), "size": Vector3(0.16, 0.75, 2.8), "turret": true, "ke_mult": 0.88},
			{"id": "skirt_l", "type": "skirt", "label": "Left skirt", "thick": 12.0,
				"pos": Vector3(-1.95, 0.85, 0), "size": Vector3(0.12, 0.9, 7.6), "ce_mult": 0.6},
			{"id": "skirt_r", "type": "skirt", "label": "Right skirt", "thick": 12.0,
				"pos": Vector3(1.95, 0.85, 0), "size": Vector3(0.12, 0.9, 7.6), "ce_mult": 0.6},
			{"id": "slat_rear", "type": "slat", "label": "Rear slat cage", "thick": 6.0,
				"pos": Vector3(0, 0.95, -4.62), "size": Vector3(3.3, 1.2, 0.12), "fuse_chance": 0.5},
		],
		"modules": [
			{"id": "engine", "name": "Engine", "short": "ENG", "hp": 26.0, "repair": 12.0,
				"turret": false, "pos": Vector3(0, 0.8, -3.3), "size": Vector3(1.5, 0.8, 1.7)},
			{"id": "ammo", "name": "Ammo carousel", "short": "AMO", "hp": 30.0, "repair": 0.0,
				"turret": false, "pos": Vector3(0, 0.65, -0.4), "size": Vector3(1.2, 0.55, 1.3)},
			{"id": "autoloader", "name": "Autoloader", "short": "AUT", "hp": 20.0, "repair": 8.0,
				"turret": false, "pos": Vector3(0, 0.55, -0.9), "size": Vector3(1.0, 0.5, 0.8)},
			{"id": "breech", "name": "Breech", "short": "BRE", "hp": 18.0, "repair": 10.0,
				"turret": true, "pos": Vector3(0, 0.05, -0.45), "size": Vector3(0.6, 0.5, 0.7)},
			{"id": "optics", "name": "Gunner optics", "short": "OPT", "hp": 8.0, "repair": 6.0,
				"turret": true, "pos": Vector3(0.45, 0.3, 0.45), "size": Vector3(0.3, 0.25, 0.3)},
			{"id": "periscope", "name": "Periscope", "short": "PER", "hp": 6.0, "repair": 4.0,
				"turret": true, "pos": Vector3(-0.5, 0.5, 0.15), "size": Vector3(0.25, 0.2, 0.25)},
		],
		"crew": [
			{"id": "commander", "name": "Commander", "short": "CMD", "turret": true,
				"pos": Vector3(-0.5, 0.6, -0.25), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "gunner", "name": "Gunner", "short": "GUN", "turret": true,
				"pos": Vector3(0.45, 0.5, 0.05), "size": Vector3(0.5, 0.6, 0.5)},
			{"id": "driver", "name": "Driver", "short": "DRI", "turret": false,
				"pos": Vector3(0, 0.9, 3.0), "size": Vector3(0.5, 0.6, 0.5)},
		],
		"track_zones": [
			{"id": "track_l", "pos": Vector3(-1.78, 0.45, 0), "size": Vector3(0.9, 0.85, 7.7)},
			{"id": "track_r", "pos": Vector3(1.78, 0.45, 0), "size": Vector3(0.9, 0.85, 7.7)},
		],
	},
}

# ----------------------------------------------------------- progression ----

## Tech-tree lines per nation. menu_ui.gd renders one column per line inside
## the nation tab; progression.gd uses these to route research points.
const LINES := {
	"Germany": [
		{"id": "mbt", "name": "Main battle tanks", "tanks": ["leopard_1", "leopard_2a4", "leopard_2a6"]},
	],
	"America": [
		{"id": "mbt", "name": "Main battle tanks", "tanks": ["m60a3", "m1a2"]},
		{"id": "light", "name": "Light tanks", "tanks": ["sheridan", "m10_booker"]},
		{"id": "ifv", "name": "Infantry fighting", "tanks": ["m2_bradley"]},
		{"id": "arty", "name": "Artillery", "tanks": ["m109a3"]},
	],
	"Russia": [
		{"id": "mbt", "name": "Main battle tanks", "tanks": ["t64b", "t64bv", "t84bm"]},
		{"id": "apc", "name": "Wheeled / APC", "tanks": ["btr82a", "btr4e"]},
		{"id": "arty", "name": "Artillery", "tanks": ["rusart"]},
	],
}

## Line helper: which line (and column order) a tank sits in.
static func tank_line(tank_id: String) -> Dictionary:
	for nation in LINES:
		for i in range(LINES[nation].size()):
			if tank_id in LINES[nation][i]["tanks"]:
				return {"nation": nation, "line": LINES[nation][i], "column": i}
	return {}

## Economy sizing: getting a new tank must feel earned. RP curve grows fast
## with tier; silver gates the final unlock. Repair bills scale with value.
const ECONOMY := {
	"leopard_1": {"rp": 0, "silver": 0, "repair": 120},
	"m60a3": {"rp": 0, "silver": 0, "repair": 120},
	"btr82a": {"rp": 0, "silver": 0, "repair": 90},
	"sheridan": {"rp": 2400, "silver": 18000, "repair": 160},
	"btr4e": {"rp": 2600, "silver": 20000, "repair": 170},
	"m10_booker": {"rp": 3200, "silver": 26000, "repair": 210},
	"t64b": {"rp": 3800, "silver": 30000, "repair": 250},
	"m2_bradley": {"rp": 4200, "silver": 34000, "repair": 240},
	"m109a3": {"rp": 4800, "silver": 38000, "repair": 230},
	"rusart": {"rp": 4800, "silver": 38000, "repair": 240},
	"leopard_2a4": {"rp": 6400, "silver": 52000, "repair": 330},
	"t64bv": {"rp": 7000, "silver": 56000, "repair": 340},
	"m1a2": {"rp": 9600, "silver": 78000, "repair": 420},
	"leopard_2a6": {"rp": 11000, "silver": 88000, "repair": 460},
	"t84bm": {"rp": 12500, "silver": 99000, "repair": 500},
}

## Module upgrade tree shared by every tank. Each upgrade has tiers with a
## silver price and stat multipliers applied by progression.gd when the
## player fields the tank. "turret": true affects gun handling only.
const MODULE_UPGRADES := {
	"suspension": {
		"name": "Suspension", "short": "SUS",
		"tiers": [
			{"name": "Torsion retune", "cost": 3500, "speed_mult": 1.06, "traverse_mult": 1.05},
			{"name": "Hydro-gas pistons", "cost": 9000, "speed_mult": 1.12, "traverse_mult": 1.10},
		],
	},
	"engine": {
		"name": "Engine", "short": "ENG",
		"tiers": [
			{"name": "Turbo tune", "cost": 4200, "speed_mult": 1.08},
			{"name": "Powerpack swap", "cost": 11000, "speed_mult": 1.16},
		],
	},
	"gun": {
		"name": "Gun", "short": "GUN",
		"tiers": [
			{"name": "Chrome bore", "cost": 5000, "pen_mult": 1.05},
			{"name": "High-pressure tube", "cost": 13000, "pen_mult": 1.10},
		],
	},
	"rammer": {
		"name": "Loader assist", "short": "LDR",
		"tiers": [
			{"name": "Assisted rammer", "cost": 5500, "reload_mult": 0.92},
			{"name": "Auto-rammer drive", "cost": 14000, "reload_mult": 0.85},
		],
	},
	"fcs": {
		"name": "Fire control", "short": "FCS",
		"turret": true,
		"tiers": [
			{"name": "LRF retrofit", "cost": 6000, "dispersion_mult": 0.88, "traverse_mult": 1.08},
			{"name": "Digital ballistic computer", "cost": 15000, "dispersion_mult": 0.75, "traverse_mult": 1.15},
		],
	},
	"optics": {
		"name": "Optics", "short": "OPT",
		"turret": true,
		"tiers": [
			{"name": "Thermal sight", "cost": 7000, "spot_mult": 0.85},
			{"name": "Commander independent sight", "cost": 16000, "spot_mult": 0.7},
		],
	},
	"ammo": {
		"name": "Ammo", "short": "AMO",
		"turret": true,
		"tiers": [
			{"name": "Improved propellant", "cost": 7500, "pen_mult": 1.04, "blast_mult": 1.10},
			{"name": "Top-tier munitions", "cost": 18000, "pen_mult": 1.08, "blast_mult": 1.20},
		],
	},
}

## Crew skills (XP perks). progression.gd buys ranks with crew XP earned in
## battle; tank.gd already multiplies handling by crew skill factors.
const CREW_SKILLS := {
	"driver": {
		"name": "Driver",
		"skills": [
			{"id": "offroad", "name": "Off-road driving", "per_rank": 0.05, "max": 3},
			{"id": "clutch", "name": "Clutch braking", "per_rank": 0.05, "max": 3},
		],
	},
	"gunner": {
		"name": "Gunner",
		"skills": [
			{"id": "aiming", "name": "Smooth aiming", "per_rank": 0.06, "max": 3},
			{"id": "deadeye", "name": "Deadeye", "per_rank": 0.05, "max": 3},
		],
	},
	"commander": {
		"name": "Commander",
		"skills": [
			{"id": "eagle", "name": "Eagle eye", "per_rank": 0.06, "max": 3},
			{"id": "jack", "name": "Jack of all trades", "per_rank": 0.05, "max": 3},
		],
	},
	"loader": {
		"name": "Loader",
		"skills": [
			{"id": "muscle", "name": "Muscle memory", "per_rank": 0.06, "max": 3},
			{"id": "safety", "name": "Ammo handling", "per_rank": 0.05, "max": 3},
		],
	},
}

static func economy(tank_id: String) -> Dictionary:
	return ECONOMY.get(tank_id, {"rp": 3000, "silver": 24000, "repair": 200})

## ------------------------------------------------------------- ballistics ---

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
