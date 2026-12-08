class_name PlayerProgress
extends Node
## Persistent player economy and progression (user://panzerwagen_save.json).
##
## Flow per the player's spec: battles earn research points (RP) and silver.
## The player picks which locked tank receives RP in the tech-tree menu.
## When a tank's RP bar is full it counts as "researched"; the player then
## pays silver to own it. Garage slots are bought with silver. Each owned
## tank also accumulates crew XP (skill ranks) and a module-upgrade tree
## paid in silver. Repair bills are deducted in the after-match results.

const SAVE_PATH := "user://panzerwagen_save.json"

const SLOT_BASE_COST := 20000
const SLOT_STEP_COST := 9000
const START_SLOTS := 3
const START_SILVER := 2500

signal changed

var save_dirty := false

var silver: int = START_SILVER
var rp: Dictionary = {}
var researched: Array = []
var owned: Array = []
var slots: int = START_SLOTS
var selected: String = ""
var crew_xp: Dictionary = {}
var crew_ranks: Dictionary = {}
var upgrades: Dictionary = {}
var career: Dictionary = {
	"battles": 0, "wins": 0, "losses": 0, "kills": 0, "deaths": 0,
	"silver_earned": 0, "rp_earned": 0, "damage": 0.0,
}

## Player-chosen research target in the tech-tree menu. Earned RP flows here
## when the battled tank is already fully researched.
var rp_focus := ""

func _ready() -> void:
	load_save()

# ------------------------------------------------------------------ storage --

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		_ensure_starter_fleet()
		save()
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		_ensure_starter_fleet()
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		_ensure_starter_fleet()
		return
	var d: Dictionary = parsed
	silver = int(d.get("silver", START_SILVER))
	slots = int(d.get("slots", START_SLOTS))
	selected = str(d.get("selected", ""))
	rp = d.get("rp", {})
	researched = d.get("researched", [])
	owned = d.get("owned", [])
	rp_focus = str(d.get("rp_focus", ""))
	crew_xp = d.get("crew_xp", {})
	crew_ranks = d.get("crew_ranks", {})
	upgrades = d.get("upgrades", {})
	var c: Dictionary = d.get("career", {})
	for k in career:
		career[k] = c.get(k, career[k])
	_ensure_starter_fleet()

func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"version": 2, "silver": silver, "slots": slots, "selected": selected,
		"rp": rp, "researched": researched, "owned": owned, "rp_focus": rp_focus,
		"crew_xp": crew_xp, "crew_ranks": crew_ranks, "upgrades": upgrades,
		"career": career,
	}))

func _ensure_starter_fleet() -> void:
	for id in ["leopard_1", "m60a3", "btr82a"]:
		if not owned.has(id):
			owned.append(id)
			save_dirty = true
	if selected == "" or not owned.has(selected):
		selected = owned[0]
		save_dirty = true
	if save_dirty:
		save_dirty = false
		save()

func mark_changed() -> void:
	save()
	changed.emit()

# ------------------------------------------------------------------ economy --

static func slot_cost_for(slots_now: int) -> int:
	return SLOT_BASE_COST + int(maxf(0.0, float(slots_now - START_SLOTS)) * float(SLOT_STEP_COST))

func slot_cost() -> int:
	return slot_cost_for(slots)

func can_buy_slot() -> bool:
	return silver >= slot_cost()

func buy_slot() -> bool:
	var c := slot_cost()
	if silver < c:
		return false
	silver -= c
	slots += 1
	mark_changed()
	return true

# -------------------------------------------------------------- progression --

func rp_needed(tank_id: String) -> int:
	return int(GameData.economy(tank_id)["rp"])

func rp_progress(tank_id: String) -> float:
	return float(rp.get(tank_id, 0.0))

func is_researched(tank_id: String) -> bool:
	if rp_needed(tank_id) <= 0:
		return true
	return researched.has(tank_id) or owned.has(tank_id)

func is_owned(tank_id: String) -> bool:
	return owned.has(tank_id)

func add_rp(tank_id: String, amount: float) -> void:
	rp[tank_id] = minf(rp_progress(tank_id) + amount, float(rp_needed(tank_id)))
	if rp_progress(tank_id) >= float(rp_needed(tank_id)) and not researched.has(tank_id):
		researched.append(tank_id)
	mark_changed()

func tank_cost(tank_id: String) -> int:
	return int(GameData.economy(tank_id)["silver"])

func can_buy_tank(tank_id: String) -> bool:
	return is_researched(tank_id) and not is_owned(tank_id) \
		and silver >= tank_cost(tank_id) and owned.size() < slots

func buy_tank(tank_id: String) -> bool:
	if not can_buy_tank(tank_id):
		return false
	silver -= tank_cost(tank_id)
	owned.append(tank_id)
	mark_changed()
	return true

func select_tank(tank_id: String) -> void:
	if is_owned(tank_id):
		selected = tank_id
		mark_changed()

func set_rp_focus(tank_id: String) -> void:
	if GameData.TANKS.has(tank_id) and not is_researched(tank_id):
		rp_focus = tank_id
		mark_changed()

# ---------------------------------------------------------------- crew / xp --

func add_crew_xp(tank_id: String, amount: float) -> void:
	crew_xp[tank_id] = float(crew_xp.get(tank_id, 0.0)) + amount

static func skill_cost(rank: int) -> int:
	return 250 * (rank + 1)

func skill_rank(tank_id: String, skill_id: String) -> int:
	var per: Dictionary = crew_ranks.get(tank_id, {})
	return int(per.get(skill_id, 0))

func skill_max(skill_id: String) -> int:
	for crew_id in GameData.CREW_SKILLS:
		for s in GameData.CREW_SKILLS[crew_id]["skills"]:
			if s["id"] == skill_id:
				return int(s["max"])
	return 0

func buy_skill(tank_id: String, skill_id: String) -> bool:
	var rank := skill_rank(tank_id, skill_id)
	var mx := skill_max(skill_id)
	if mx <= 0 or rank >= mx:
		return false
	var cost := skill_cost(rank)
	var xp := float(crew_xp.get(tank_id, 0.0))
	if xp < cost:
		return false
	crew_xp[tank_id] = xp - cost
	if not crew_ranks.has(tank_id):
		crew_ranks[tank_id] = {}
	crew_ranks[tank_id][skill_id] = rank + 1
	mark_changed()
	return true

# ------------------------------------------------------------- module tree ---

func upgrade_tier(tank_id: String, up_id: String) -> int:
	var per: Dictionary = upgrades.get(tank_id, {})
	return int(per.get(up_id, 0))

func upgrade_cost(tank_id: String, up_id: String) -> int:
	var tier := upgrade_tier(tank_id, up_id)
	var def: Dictionary = GameData.MODULE_UPGRADES.get(up_id, {})
	var tiers: Array = def.get("tiers", [])
	if tier >= tiers.size():
		return -1
	return int(tiers[tier]["cost"])

func buy_upgrade(tank_id: String, up_id: String) -> bool:
	var cost := upgrade_cost(tank_id, up_id)
	if cost < 0 or silver < cost:
		return false
	silver -= cost
	if not upgrades.has(tank_id):
		upgrades[tank_id] = {}
	upgrades[tank_id][up_id] = upgrade_tier(tank_id, up_id) + 1
	mark_changed()
	return true

## Combined multipliers from bought module tiers, per tank. Defaults of 1.0
## mean "stock". tank.gd reads this dict off data["upgrades"].
func upgrade_mults(tank_id: String) -> Dictionary:
	var out := {
		"speed_mult": 1.0, "traverse_mult": 1.0, "reload_mult": 1.0,
		"pen_mult": 1.0, "dispersion_mult": 1.0, "spot_mult": 1.0,
		"blast_mult": 1.0,
	}
	var per: Dictionary = upgrades.get(tank_id, {})
	for up_id in per:
		var tiers: Array = GameData.MODULE_UPGRADES.get(up_id, {}).get("tiers", [])
		var t := int(per[up_id])
		for i in range(mini(t, tiers.size())):
			for k in tiers[i]:
				if k in ["name", "cost"]:
					continue
				var v: float = tiers[i][k]
				if k == "reload_mult" or k == "dispersion_mult" or k == "spot_mult":
					out[k] = out[k] * v
				elif k == "pen_mult":
					out[k] = out[k] * v
				elif k == "blast_mult":
					out[k] = out[k] * v
				else:
					out[k] = out[k] * v
	return out

## Crew skill ranks -> handling multipliers (stacks with module upgrades).
func crew_mults(tank_id: String) -> Dictionary:
	var out := {
		"speed_mult": 1.0, "traverse_mult": 1.0, "reload_mult": 1.0,
		"pen_mult": 1.0, "dispersion_mult": 1.0, "spot_mult": 1.0,
		"blast_mult": 1.0,
	}
	var ranks: Dictionary = crew_ranks.get(tank_id, {})
	for skill_id in ranks:
		var r := int(ranks[skill_id])
		match skill_id:
			"offroad":
				out["speed_mult"] *= 1.0 + 0.05 * r
			"clutch":
				out["traverse_mult"] *= 1.0 + 0.05 * r
			"aiming":
				out["dispersion_mult"] *= 1.0 - 0.05 * r
			"deadeye":
				out["pen_mult"] *= 1.0 + 0.02 * r
			"eagle":
				out["spot_mult"] *= 1.0 - 0.05 * r
			"muscle":
				out["reload_mult"] *= 1.0 - 0.04 * r
			"safety":
				out["blast_mult"] *= 1.0 + 0.03 * r
			"jack":
				out["reload_mult"] *= 1.0 - 0.015 * r
				out["traverse_mult"] *= 1.0 + 0.015 * r
	return out

## Duplicate a roster entry and inject this tank's upgrades + crew skill
## multipliers as data["upgrades"]. tank.gd applies them to handling, reload,
## dispersion and ballistics on the duplicated shell per shot.
func apply_to_data(tank_id: String, base: Dictionary) -> Dictionary:
	var d: Dictionary = base.duplicate(true)
	var u := upgrade_mults(tank_id)
	var c := crew_mults(tank_id)
	for k in c:
		u[k] = u.get(k, 1.0) * c[k]
	d["upgrades"] = u
	return d

# ------------------------------------------------------------- match rewards --

## perf: {tank_id, win, kills, assists, damage, spots, repair_bill, crew_alive}
## Returns a breakdown for the results screen; applies silver/RP/XP and stats.
func apply_match_rewards(perf: Dictionary) -> Dictionary:
	var kills := int(perf.get("kills", 0))
	var damage := float(perf.get("damage", 0.0))
	var spots := int(perf.get("spots", 0))
	var win := bool(perf.get("win", false))
	var bill := int(perf.get("repair_bill", 0))

	var silver_earned := int(300.0 + damage * 0.9 + kills * 320.0 + spots * 90.0)
	var rp_earned := int(140.0 + damage * 0.35 + kills * 110.0 + spots * 35.0)
	if win:
		silver_earned = int(silver_earned * 1.5) + 400
		rp_earned = int(rp_earned * 1.4) + 120
	var net := maxi(0, silver_earned - bill)

	var tank_id: String = perf.get("tank_id", selected)
	var crew_mult := 1.0 + clampf(float(perf.get("crew_alive", 4)) / 4.0 - 0.5, 0.0, 0.5)
	var xp := float(kills * 45 + damage * 0.1 + (80 if win else 30)) * crew_mult

	silver += net
	career["battles"] = int(career["battles"]) + 1
	career["wins"] = int(career["wins"]) + (1 if win else 0)
	career["losses"] = int(career["losses"]) + (0 if win else 1)
	career["kills"] = int(career["kills"]) + kills
	career["damage"] = float(career["damage"]) + damage
	career["silver_earned"] = int(career["silver_earned"]) + net
	career["rp_earned"] = int(career["rp_earned"]) + rp_earned

	var rp_target: String = tank_id
	if is_researched(tank_id):
		rp_target = rp_focus if rp_focus != "" and not is_researched(rp_focus) \
			else next_research_candidate()
	add_rp(rp_target, rp_earned)
	add_crew_xp(tank_id, xp)
	mark_changed()
	return {
		"silver_gross": silver_earned, "repair_bill": bill, "silver_net": net,
		"rp": rp_earned, "rp_target": rp_target, "crew_xp": int(xp),
	}

## Where unassigned RP goes: first locked tank on the selected tank's line,
## else the cheapest locked tank anywhere.
func next_research_candidate() -> String:
	var line := GameData.tank_line(selected)
	if not line.is_empty():
		for id in line["line"]["tanks"]:
			if not is_researched(id):
				return id
	var best := ""
	var best_cost := 1 << 30
	for id in GameData.TANK_ORDER:
		if is_owned(id) or is_researched(id):
			continue
		var c := rp_needed(id)
		if c < best_cost:
			best_cost = c
			best = id
	return best
