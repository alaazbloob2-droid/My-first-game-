extends Node3D
# structures.gd - base building: grid placement, meshes, HP/destruction, turrets, production.

var game: Node = null
var placed: Array[Dictionary] = []
var cell_occupied := {}
var t_timer := 0.0

const GRID := 1.0
const BASE_R := 42.0

func setup(g: Node) -> void:
	game = g
	t_timer = 0.0

func in_base_area(p: Vector3) -> bool:
	return Vector2(p.x, p.z).length() < BASE_R

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / GRID), floori(p.z / GRID))

func can_place(type: String, cell: Vector2i, rot90: int) -> bool:
	var d: Dictionary = game.D.STRUCTURES[type]
	var g: Vector2i = d["grid"]
	if rot90 % 2 == 1:
		g = Vector2i(g.y, g.x)
	for dx in g.x:
		for dz in g.y:
			var c := cell + Vector2i(dx, dz)
			if cell_occupied.has(c):
				return false
			var wp := Vector3((float(c.x) + 0.5) * GRID, 0, (float(c.y) + 0.5) * GRID)
			if not in_base_area(wp):
				return false
	return true

func try_place(type: String, cell: Vector2i, rot90: int) -> bool:
	if not can_place(type, cell, rot90):
		game.hud.toast("CANNOT BUILD HERE", Color(1, 0.5, 0.4))
		game.audio.sfx("deny", -8.0)
		return false
	var d: Dictionary = game.D.STRUCTURES[type]
	for res in d["cost"]:
		if game.resources.get(res, 0) < int(d["cost"][res]):
			game.hud.toast("NOT ENOUGH " + res.to_upper(), Color(1, 0.5, 0.4))
			game.audio.sfx("deny", -8.0)
			return false
	for res in d["cost"]:
		game.resources[res] -= int(d["cost"][res])
	var idx := _spawn(type, cell, rot90, d["hp"])
	game.audio.sfx("build_place", -4.0)
	game.save_game.save_base_only()
	return true

func demolish(idx: int) -> void:
	var s: Dictionary = placed[idx]
	if s["node"]:
		s["node"].queue_free()
	for c in s["cells"]:
		cell_occupied.erase(c)
	placed.remove_at(idx)
	game.audio.sfx("build_demolish", -4.0)
	game.save_game.save_base_only()

func _spawn(type: String, cell: Vector2i, rot90: int, hp: float, ruin := false) -> int:
	var d: Dictionary = game.D.STRUCTURES[type]
	var g: Vector2i = d["grid"]
	if rot90 % 2 == 1:
		g = Vector2i(g.y, g.x)
	var origin := Vector3(float(cell.x) * GRID, 0, float(cell.y) * GRID)
	var center := origin + Vector3(g.x * GRID * 0.5, 0, g.y * GRID * 0.5)
	center.y = game.world.ground_height(center)
	var node := Node3D.new()
	node.position = center
	node.rotation.y = -rot90 * PI * 0.5
	add_child(node)
	var s := {
		"id": type, "type": type, "pos": center, "rot": rot90, "hp": hp if hp > 0 else d["hp"],
		"max": d["hp"], "node": node, "head": null,
		"ammo": (int(d.get("ammo", 0)) if not ruin else 0),
		"cd": 0.0, "cells": [], "ruin": ruin,
	}
	var i := placed.size()
	for dx in g.x:
		for dz in g.y:
			var c := cell + Vector2i(dx, dz)
			cell_occupied[c] = i
			s["cells"].append(c)
	_build_mesh(s)
	placed.append(s)
	return i

func _mk(node: Node3D, pos: Vector3, size: Vector3, col: Color) -> MeshInstance3D:
	return game.world.box(node, pos, size, col, 0.9)

func _mk_cyl(node: Node3D, pos: Vector3, radius: float, height: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius; cm.bottom_radius = radius; cm.height = height; cm.radial_segments = 8
	mi.mesh = cm
	mi.position = pos
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.85; m.metallic = 0.3
	mi.material_override = m
	node.add_child(mi)
	return mi

func _build_mesh(s: Dictionary) -> void:
	var node: Node3D = s["node"]
	var d: Dictionary = game.D.STRUCTURES[s["type"]]
	var g: Vector2i = d["grid"]
	var w := g.x * GRID
	var dep := g.y * GRID
	var h: float = d["h"]
	var ruin: bool = s["ruin"]
	var conc := Color(0.5, 0.49, 0.47) if not ruin else Color(0.38, 0.37, 0.36)
	var steel := Color(0.32, 0.33, 0.35)
	var wood := Color(0.42, 0.33, 0.22)
	match s["type"]:
		"wall":
			_mk(node, Vector3(0, h * 0.5, 0), Vector3(w, h, 0.35), conc)
			_mk(node, Vector3(0, h + 0.06, 0), Vector3(w * 1.02, 0.12, 0.45), conc.darkened(0.15))
		"wall_ruin":
			_mk(node, Vector3(0, h * 0.5, 0), Vector3(w, h, 0.35), conc)
			for i in 3:
				_mk(node, Vector3((randf() - 0.5) * w * 0.8, h * randf_range(0.3, 0.8), 0.2), Vector3(0.6, 0.5 + randf() * 0.8, 0.3), conc.darkened(0.2))
		"gate":
			_mk(node, Vector3(0, h * 0.5, 0), Vector3(w, h, 0.3), steel)
			_mk(node, Vector3(0, h * 0.5, 0), Vector3(0.12, h, 0.4), steel.darkened(0.3))
		"sandbags":
			for r in 2:
				for i in int(w * 2):
					_mk(node, Vector3(-w * 0.5 + 0.5 + i * 0.5, 0.25 + r * 0.45, (randf() - 0.5) * 0.1), Vector3(0.5, 0.4, 0.5), Color(0.45, 0.40, 0.30))
		"wire":
			for i in 4:
				var w1 := _mk(node, Vector3(-w * 0.5 + i * (w / 3.0), 0.45, 0), Vector3(0.05, 0.9, 0.05), steel)
				w1.rotation.z = 0.2 if i % 2 == 0 else -0.2
			_mk(node, Vector3(0, 0.6, 0), Vector3(w, 0.04, 0.04), steel)
			_mk(node, Vector3(0, 0.3, 0), Vector3(w, 0.04, 0.04), steel)
		"mines":
			_mk(node, Vector3(0, 0.06, 0), Vector3(w, 0.1, dep * 0.8), Color(0.16, 0.15, 0.14))
		"tank_trap":
			var t1 := _mk(node, Vector3(0, h * 0.5, 0), Vector3(0.25, h, 0.25), steel)
			t1.rotation.z = 0.6
			var t2 := _mk(node, Vector3(0, h * 0.5, 0), Vector3(0.25, h, 0.25), steel)
			t2.rotation.x = 0.6
			_mk(node, Vector3(0, 0.15, 0), Vector3(1.0, 0.3, 1.0), steel.darkened(0.3))
		"mg_nest":
			_mk(node, Vector3(0, 0.5, 0), Vector3(w, 1.0, dep), conc)
			_mk(node, Vector3(-w * 0.4, 1.0, 0), Vector3(0.25, 1.2, dep), conc)
			_mk(node, Vector3(w * 0.4, 1.0, 0), Vector3(0.25, 1.2, dep), conc)
			var head := Node3D.new()
			head.name = "Head"
			head.position = Vector3(0, 1.6, 0)
			node.add_child(head)
			_mk(head, Vector3(0, 0, 0.3), Vector3(0.08, 0.1, 0.7), steel.darkened(0.2))
			_mk_cyl(head, Vector3(0, 0, 0.65), 0.03, 0.5, steel)
			s["head"] = head
		"sniper_tower", "watchtower":
			var leg_h := h - 1.6
			for cx in [-w * 0.35, w * 0.35]:
				for cz in [-dep * 0.35, dep * 0.35]:
					_mk_cyl(node, Vector3(cx, leg_h * 0.5, cz), 0.09, leg_h, wood)
			_mk(node, Vector3(0, h - 1.1, 0), Vector3(w, 0.15, dep), wood)
			if s["type"] == "sniper_tower":
				_mk(node, Vector3(0, h - 0.5, 0.3), Vector3(w, 0.9, 0.12), wood.darkened(0.2))
				_mk(node, Vector3(-w * 0.5 + 0.06, h - 0.5, 0), Vector3(0.12, 0.9, dep), wood.darkened(0.2))
				_mk(node, Vector3(w * 0.5 - 0.06, h - 0.5, 0), Vector3(0.12, 0.9, dep), wood.darkened(0.2))
				var head2 := Node3D.new()
				head2.name = "Head"
				head2.position = Vector3(0, h - 0.7, 0.1)
				node.add_child(head2)
				_mk(head2, Vector3(0, 0, 0.4), Vector3(0.07, 0.08, 0.9), steel.darkened(0.2))
				s["head"] = head2
			else:
				_mk(node, Vector3(0, h - 0.2, 0), Vector3(w, 0.5, dep * 0.3), wood.darkened(0.25))
		"at_cannon":
			_mk(node, Vector3(0, 0.3, 0), Vector3(w * 0.8, 0.6, dep * 0.7), conc)
			var head3 := Node3D.new()
			head3.name = "Head"
			head3.position = Vector3(0, 0.9, 0)
			node.add_child(head3)
			_mk(head3, Vector3(0, 0.15, 0.2), Vector3(0.5, 0.4, 1.0), steel)
			_mk_cyl(head3, Vector3(0, 0.15, 0.85), 0.06, 1.2, steel.darkened(0.2))
			s["head"] = head3
		"aa_gun":
			_mk(node, Vector3(0, 0.4, 0), Vector3(w * 0.7, 0.8, dep * 0.7), conc)
			var head4 := Node3D.new()
			head4.name = "Head"
			head4.position = Vector3(0, 1.4, 0)
			node.add_child(head4)
			_mk(head4, Vector3(0, 0, 0.2), Vector3(0.4, 0.3, 0.5), steel)
			_mk_cyl(head4, Vector3(-0.1, 0.05, 0.6), 0.04, 0.9, steel)
			_mk_cyl(head4, Vector3(0.1, 0.05, 0.6), 0.04, 0.9, steel)
			s["head"] = head4
		"artillery_pit":
			_mk(node, Vector3(0, 0.2, 0), Vector3(w, 0.4, dep), Color(0.4, 0.37, 0.33))
			var head5 := Node3D.new()
			head5.name = "Head"
			head5.position = Vector3(0, 0.5, 0)
			node.add_child(head5)
			_mk(head5, Vector3(0, 0.1, -0.2), Vector3(0.7, 0.4, 1.0), steel)
			_mk_cyl(head5, Vector3(0, 0.25, 0.5), 0.09, 1.6, steel.darkened(0.15))
			s["head"] = head5
		"bunker":
			_mk(node, Vector3(0, h * 0.5, 0), Vector3(w, h, dep), conc)
			_mk(node, Vector3(0, 1.0, dep * 0.5), Vector3(0.4, 0.5, 0.1), Color(0.1, 0.1, 0.1))
		"repair_station", "scrap_yard", "fuel_refinery", "ammo_factory", "barracks", "med_tent", "generator":
			var bcol := wood if s["type"] in ["repair_station", "barracks"] else steel
			if s["type"] == "med_tent":
				bcol = Color(0.72, 0.72, 0.68)
			_mk(node, Vector3(0, h * 0.5, 0), Vector3(w * 0.9, h, dep * 0.9), bcol)
			_mk(node, Vector3(0, h + 0.05, 0), Vector3(w, 0.12, dep), bcol.darkened(0.2))
			_mk(node, Vector3(0, 0.9, dep * 0.46), Vector3(0.6, 1.2, 0.06), Color(0.12, 0.12, 0.12))
			if s["type"] == "fuel_refinery":
				_mk_cyl(node, Vector3(w * 0.3, h * 0.7, -dep * 0.2), 0.35, h, steel)
			if s["type"] == "scrap_yard":
				for i in 4:
					_mk(node, Vector3((randf() - 0.5) * w * 0.6, 0.3, (randf() - 0.5) * dep * 0.6), Vector3(0.8, 0.6, 0.5), Color(0.35, 0.3, 0.25))
		"radio_station":
			_mk(node, Vector3(0, h * 0.5, 0), Vector3(w, h, dep), Color(0.45, 0.42, 0.38))
			_mk(node, Vector3(0, h + 0.4, 0), Vector3(0.12, 1.0, 0.12), steel)
			_mk(node, Vector3(0.4, h + 0.8, 0), Vector3(0.8, 0.05, 0.05), steel)
			_mk(node, Vector3(-0.4, h + 0.8, 0), Vector3(0.8, 0.05, 0.05), steel)
		"office":
			_mk(node, Vector3(0, h * 0.5, 0), Vector3(w, h, dep), Color(0.48, 0.45, 0.40))
			_mk(node, Vector3(0, h + 0.08, 0), Vector3(w + 0.3, 0.2, dep + 0.3), Color(0.38, 0.36, 0.33))
			_mk(node, Vector3(0, h * 0.55, dep * 0.5), Vector3(1.0, 1.4, 0.08), Color(0.15, 0.15, 0.15))
			_mk(node, Vector3(-w * 0.25, 0.75, -dep * 0.3), Vector3(1.2, 0.08, 0.6), wood)
		"shop":
			_mk(node, Vector3(0, h * 0.5, 0), Vector3(w, h, dep), Color(0.50, 0.44, 0.36))
			_mk(node, Vector3(0, h + 0.08, 0), Vector3(w + 0.3, 0.2, dep + 0.3), Color(0.35, 0.30, 0.25))
			_mk(node, Vector3(0, 1.0, dep * 0.5), Vector3(1.4, 1.6, 0.1), Color(0.2, 0.24, 0.2))
			for i in 3:
				_mk(node, Vector3(-w * 0.3 + i * w * 0.3, 1.2, -dep * 0.4), Vector3(0.8, 0.06, 0.3), wood)
				_mk(node, Vector3(-w * 0.3 + i * w * 0.3, 1.9, -dep * 0.4), Vector3(0.8, 0.06, 0.3), wood)

func build_starting_base() -> void:
	for a in range(0, 360, 8):
		var ang := deg_to_rad(float(a))
		var rr := 40.0
		var p := Vector3(cos(ang) * rr, 0, sin(ang) * rr)
		if absf(ang - deg_to_rad(35.0)) < 0.14:
			continue
		if randf() < 0.25:
			continue
		var cell := cell_of(p)
		var rot := 0 if absi(cell.x) % 2 == 0 else 1
		if can_place("wall_ruin", cell, rot):
			_spawn("wall_ruin", cell, rot, randf_range(120.0, 450.0), true)
	var fixed := [
		["radio_station", Vector2i(-9, -3), 0],
		["office", Vector2i(7, -3), 0],
		["shop", Vector2i(-9, 7), 0],
		["barracks", Vector2i(7, 7), 0],
		["med_tent", Vector2i(0, 12), 0],
		["generator", Vector2i(0, -10), 0],
		["sandbags", Vector2i(-4, 2), 0],
		["sandbags", Vector2i(3, 2), 0],
		["wall_ruin", Vector2i(-2, 20), 0],
		["wall_ruin", Vector2i(0, 20), 0],
		["wall_ruin", Vector2i(2, 20), 0],
	]
	for f in fixed:
		_spawn(f[0], f[1], f[2], game.D.STRUCTURES[f[0]]["hp"])
	var bs: Dictionary = game.save_game.load_base_only()
	if not bs.is_empty() and bs.has("structures"):
		deserialize(bs["structures"], true)

func damage(idx: int, dmg: float) -> void:
	if idx < 0 or idx >= placed.size():
		return
	var s: Dictionary = placed[idx]
	s["hp"] -= dmg
	if s["hp"] <= 0.0:
		if s["ruin"]:
			demolish(idx)
			return
		var node: Node3D = s["node"]
		node.scale = Vector3(1, 0.25, 1)
		node.rotation.z = randf_range(-0.2, 0.2)
		for c in node.get_children():
			if c is StaticBody3D:
				c.queue_free()
		s["hp"] = 0.0
		s["destroyed"] = true
		game.audio.sfx_3d("boom-2", s["pos"], 120.0, -4.0)
		game.check_defeat()

func repair_nearest(p: Vector3) -> void:
	var best := -1
	var bd := 3.5
	for i in placed.size():
		var s: Dictionary = placed[i]
		if s["ruin"] or s.get("destroyed", false):
			continue
		if s["hp"] >= s["max"]:
			continue
		var dd: float = (s["pos"] - p).length()
		if dd < bd:
			bd = dd
			best = i
	if best >= 0:
		var s2: Dictionary = placed[best]
		if game.resources["materials"] >= 5:
			game.resources["materials"] -= 5
			s2["hp"] = minf(s2["max"], s2["hp"] + 120.0)
			game.audio.sfx("build_place", -8.0, 1.2)
			game.hud.toast("REPAIRED " + s2["id"].to_upper(), Color(0.7, 1, 0.7))
		else:
			game.hud.toast("NEED 5 MATERIALS", Color(1, 0.6, 0.4))

func salvage_ruin(idx: int) -> void:
	var s: Dictionary = placed[idx]
	if not s["ruin"]:
		return
	demolish(idx)
	game.resources["materials"] += 10
	game.audio.sfx("build_demolish", -4.0)
	game.hud.toast("+10 MATERIALS", Color(0.8, 0.9, 1.0))

func ammo_run(idx: int, amount: int) -> bool:
	var s: Dictionary = placed[idx]
	if s.get("destroyed", false):
		return false
	var cap: int = int(game.D.STRUCTURES[s["type"]].get("ammo", 0))
	if cap <= 0:
		return false
	var take: int = mini(amount, cap - int(s["ammo"]))
	if take <= 0:
		return false
	if game.resources["ammo"] < take:
		game.hud.toast("NO AMMO IN STORES", Color(1, 0.6, 0.4))
		return false
	game.resources["ammo"] -= take
	s["ammo"] = int(s["ammo"]) + take
	game.audio.sfx("casing", -6.0)
	return true

func tick(delta: float) -> void:
	t_timer += delta
	var produce := t_timer >= 10.0
	if produce:
		t_timer = 0.0
	for i in placed.size():
		var s: Dictionary = placed[i]
		if s.get("destroyed", false):
			continue
		var d: Dictionary = game.D.STRUCTURES[s["type"]]
		if d.has("produces") and produce and not s["ruin"]:
			game.resources[d["produces"]] += int(d["rate"])
		if d.has("turret") and not s["ruin"]:
			_turret(i, s, d, delta)

func _turret(idx: int, s: Dictionary, d: Dictionary, delta: float) -> void:
	s["cd"] = float(s["cd"]) - delta
	var head: Node3D = s["head"]
	if head == null:
		return
	var range_f: float = d["range"]
	var target: Node = null
	var bd := range_f
	var anti_air := bool(d.get("anti_air", false))
	for e in game.units.enemies:
		if not is_instance_valid(e) or not e.get("alive", false):
			continue
		var is_air: bool = e.get("heli", false) or e.get("jet", false)
		if anti_air != is_air:
			continue
		var dd: float = (e["pos"] - s["pos"]).length()
		if dd < bd:
			bd = dd
			target = e
	if target == null:
		return
	var look: Vector3 = target["pos"] - s["pos"]
	head.rotation.y = lerp_angle(head.rotation.y, atan2(look.x, look.z), delta * 4.0)
	if float(s["cd"]) <= 0.0 and int(s["ammo"]) > 0:
		s["cd"] = float(d.get("rof", 0.12))
		s["ammo"] = int(s["ammo"]) - 1
		var from: Vector3 = s["pos"] + Vector3(0, d["h"] * 0.6, 0)
		if s["type"] == "artillery_pit":
			game.units.explosion(target["pos"] + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), float(d["dmg"]), 7.0, "us")
			game.audio.sfx_3d("artillery_fire", from, 250.0)
		else:
			var dmg: float = float(d["dmg"]) if d.has("dmg") else float(d["dps"]) * float(d.get("rof", 0.12))
			game.units.damage_enemy(target, dmg, "us")
			game.units.tracer(from, target["pos"] + Vector3(0, 1.0, 0))
			game.audio.sfx_3d("shot-2", from, 140.0, -4.0, randf_range(0.9, 1.1))
		if int(s["ammo"]) == 0:
			var runner: Dictionary = game.units.find_runner()
			if not runner.is_empty():
				game.units.dispatch_runner(runner, idx)

func damage_nearest_by_blast(pos: Vector3, radius: float, dmg: float) -> void:
	for i in placed.size():
		var s: Dictionary = placed[i]
		if (s["pos"] - pos).length() < radius:
			damage(i, dmg * (1.0 - (s["pos"] - pos).length() / radius))

func find_interactable(p: Vector3) -> Dictionary:
	for i in placed.size():
		var s: Dictionary = placed[i]
		if (s["pos"] - p).length() < 4.0:
			s["idx"] = i
			return s
	return {}

func serialize() -> Array:
	var out := []
	for s in placed:
		out.append({
			"type": s["type"], "cell": [s["cells"][0].x, s["cells"][0].y],
			"rot": s["rot"], "hp": s["hp"], "ammo": s["ammo"], "ruin": s["ruin"],
			"destroyed": s.get("destroyed", false),
		})
	return out

func deserialize(arr: Array, keep_ruin := false) -> void:
	for i in range(placed.size() - 1, -1, -1):
		if keep_ruin and placed[i]["ruin"]:
			continue
		demolish(i)
	for sd in arr:
		var type: String = sd["type"]
		if type == "wall_ruin":
			continue
		var cell := Vector2i(int(sd["cell"][0]), int(sd["cell"][1]))
		var rot: int = int(sd["rot"])
		if not can_place(type, cell, rot):
			continue
		var idx := _spawn(type, cell, rot, float(sd["hp"]), false)
		placed[idx]["ammo"] = int(sd.get("ammo", 0))
		if bool(sd.get("destroyed", false)):
			placed[idx]["hp"] = 0.0
			placed[idx]["destroyed"] = true
			var node: Node3D = placed[idx]["node"]
			node.scale = Vector3(1, 0.25, 1)
