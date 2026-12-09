extends Node3D
# units.gd - friendly soldiers, enemy waves with tiered simulation, vehicles, tracers, explosions.

const Humanoid := preload("res://scripts/humanoid.gd")

var game: Node = null
var enemies: Array = []
var soldiers: Array = []
var crowd: MultiMeshInstance3D
var tracers: Array = []
var tracer_pool: Array = []
var fx_pool: Array = []
var wave_active := false
var wave_spec := {}
var spawn_queue: Array = []
var spawn_timer := 0.0
var sim_timer := 0.0
var dog: Node3D = null
var dog_bark_cd := 0.0

const SPAWN_R_MIN := 170.0
const SPAWN_R_MAX := 230.0

func setup(g: Node) -> void:
	game = g
	crowd = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.7
	mm.mesh = cap
	mm.instance_count = 700
	mm.visible_instance_count = 0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.32, 0.26)
	m.roughness = 1.0
	crowd.material_override = m
	crowd.multimesh = mm
	add_child(crowd)
	for i in 24:
		var tm := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.02
		cm.height = 1.0
		cm.radial_segments = 4
		tm.mesh = cm
		tm.visible = false
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.9, 0.5)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.85, 0.4)
		mat.emission_energy_multiplier = 2.0
		tm.material_override = mat
		add_child(tm)
		tracer_pool.append(tm)
	for i in 12:
		var fx := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		fx.mesh = sm
		fx.visible = false
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(1.0, 0.6, 0.25)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.5, 0.2)
		fx.material_override = fmat
		add_child(fx)
		fx_pool.append({"node": fx, "t": 0.0})

func spawn_pos(min_r := SPAWN_R_MIN, max_r := SPAWN_R_MAX) -> Vector3:
	var ang := randf() * TAU
	var r := randf_range(min_r, max_r)
	var p := Vector3(cos(ang) * r, 0, sin(ang) * r)
	p.y = game.world.ground_height(p)
	return p

# ==================== WAVES ====================
func start_wave(spec: Dictionary) -> void:
	wave_spec = spec
	wave_active = true
	spawn_queue.clear()
	var inf_total: int = int(spec.get("inf", 0)) + int(spec.get("smg", 0)) + int(spec.get("heavy", 0)) + int(spec.get("sniper", 0))
	for i in int(spec.get("inf", 0)):
		spawn_queue.append("rifleman")
	for i in int(spec.get("smg", 0)):
		spawn_queue.append("smg")
	for i in int(spec.get("heavy", 0)):
		spawn_queue.append("heavy")
	for i in int(spec.get("sniper", 0)):
		spawn_queue.append("sniper")
	for i in int(spec.get("at", 0)):
		spawn_queue.append("at_soldier")
	for i in int(spec.get("apc", 0)):
		spawn_queue.append("apc" if randf() < 0.5 else "btr4")
	for i in int(spec.get("tank", 0)):
		var tanks := ["tank64", "tank64bv", "tank84"]
		spawn_queue.append(tanks[mini(int(spec.get("tier", 2)) - 2, 2)] if spec.get("tier", 2) >= 2 else "tank64")
	for i in int(spec.get("arty", 0)):
		spawn_queue.append("arty")
	for i in int(spec.get("heli", 0)):
		spawn_queue.append("heli_ka52")
	# pad with extra riflemen for the 650+ peak feel (crowd bodies)
	if spec.get("kind", "") == "peak":
		for i in 600:
			spawn_queue.append("crowd")
	spawn_queue.shuffle()
	spawn_timer = 0.0
	var total := spawn_queue.size()
	game.hud.big_alert("WAVE INCOMING — %d HOSTILES" % total, Color(1, 0.4, 0.3))
	game.audio.sfx("radio_ring", -2.0)
	if dog:
		game.audio.sfx_3d("hit_armor", dog.position, 40.0, 0.0, 1.8)
	game.audio.play_music("music_tense" if spec.get("kind", "") != "peak" else "music_action")

func tick_wave(delta: float) -> void:
	if not wave_active:
		return
	spawn_timer -= delta
	if spawn_timer <= 0.0 and not spawn_queue.is_empty():
		spawn_timer = 0.12
		var kind: String = spawn_queue.pop_back()
		_spawn_enemy(kind)
	if spawn_queue.is_empty() and _alive_count() == 0:
		wave_active = false
		_end_wave()

func _alive_count() -> int:
	var n := 0
	for e in enemies:
		if e.get("alive", false):
			n += 1
	return n

func _end_wave() -> void:
	game.hud.big_alert("WAVE CLEARED", Color(0.6, 1, 0.6))
	game.audio.play_music("music_calm", 4.0)
	game.story.on_wave_cleared()

func _spawn_enemy(kind: String) -> void:
	if kind == "crowd":
		var e := _make_enemy("rifleman")
		e["crowd"] = true
		enemies.append(e)
		return
	var d: Dictionary = game.D.ENEMIES[kind]
	var e2 := _make_enemy(kind)
	enemies.append(e2)

func _make_enemy(kind: String) -> Dictionary:
	var d: Dictionary = game.D.ENEMIES[kind]
	var e := {
		"kind": kind, "d": d, "hp": float(d["hp"]), "pos": spawn_pos(),
		"vel": Vector3.ZERO, "alive": true, "active": false, "node": null,
		"cd": randf() * 1.0, "walk_t": randf() * 10.0, "heli": d.get("heli", false),
		"jet": d.get("jet", false), "vehicle": d.get("vehicle", false),
		"artillery": d.get("artillery", false), "target_str": "wall", "side": randi() % 4,
	}
	return e

# ==================== ENEMY SIM ====================
func tick_enemies(delta: float) -> void:
	var pp: Vector3 = game.player.position
	var act_budget := 60
	sim_timer += delta
	var do_far := sim_timer >= 0.2
	if do_far:
		sim_timer = 0.0
	# wake / sleep
	for e in enemies:
		if not e.get("alive", false):
			continue
		var dist: float = (e["pos"] - pp).length()
		var want_active: bool = dist < 110.0 and act_budget > 0 and not e.get("crowd", false)
		if want_active and not e["active"]:
			act_budget -= 1
			_activate(e)
		elif not want_active and e["active"]:
			_deactivate(e)
		if e["active"]:
			_sim_active(e, delta)
		elif do_far:
			_sim_far(e, 0.2)
	_update_crowd()

func _activate(e: Dictionary) -> void:
	e["active"] = true
	if e["node"] == null:
		if e["vehicle"]:
			var model: String = e["d"].get("model", "")
			var path := "res://assets/models/vehicles/%s.glb" % model
			if ResourceLoader.exists(path):
				var inst: Node3D = load(path).instantiate()
				e["node"] = inst
				add_child(inst)
			else:
				e["node"] = Humanoid.build("ru")
				add_child(e["node"])
		elif e["heli"] or e["jet"]:
			var model2: String = e["d"].get("model", "")
			var path2 := "res://assets/models/vehicles/%s.glb" % model2
			if ResourceLoader.exists(path2):
				var inst2: Node3D = load(path2).instantiate()
				e["node"] = inst2
				add_child(inst2)
			else:
				e["node"] = Humanoid.build("ru")
				add_child(e["node"])
		else:
			var h: Node3D = Humanoid.build("ru")
			e["node"] = h
			add_child(h)
	e["node"].visible = true

func _deactivate(e: Dictionary) -> void:
	e["active"] = false
	if e["node"]:
		e["node"].visible = false

func _sim_active(e: Dictionary, delta: float) -> void:
	var d: Dictionary = e["d"]
	var speed: float = float(d["speed"])
	var e_pos: Vector3 = e["pos"]
	var base_center := Vector3(0, 0, 0)
	var to_base := base_center - e_pos
	var dist_base := to_base.length()
	var shoot_from := e_pos + Vector3(0, 1.4, 0)

	if e["heli"]:
		e_pos.y = game.world.ground_height(e_pos) + 22.0
		var target_p := Vector3(0, game.world.ground_height(Vector3.ZERO) + 22.0, 0) - to_base.normalized() * 60.0
		e_pos = e_pos.move_toward(target_p, speed * delta)
	elif e["jet"]:
		e_pos.y = game.world.ground_height(e_pos) + 40.0
		e_pos += to_base.normalized() * speed * delta
		if dist_base < 20.0:
			game.units.explosion(Vector3(randf_range(-10, 10), 2, randf_range(-10, 10)), float(d["dmg"]), 10.0, "ru")
			e["alive"] = false
			_kill_visual(e)
			game.audio.sfx("boom-1", 0.0)
			return
	elif e["artillery"]:
		if dist_base > 160.0:
			e_pos += to_base.normalized() * speed * delta
		else:
			e["cd"] -= delta
			if e["cd"] <= 0.0:
				e["cd"] = float(d["rof"])
				var tgt := Vector3(randf_range(-25, 25), 0, randf_range(-25, 25))
				game.audio.sfx_3d("artillery_incoming", tgt, 260.0)
				var timer := get_tree().create_timer(2.0)
				timer.timeout.connect(func():
					if e.get("alive", false):
						explosion(tgt, float(d["dmg"]), 8.0, "ru"))
	else:
		var stop_at: float = 60.0 if e["vehicle"] else 34.0
		if dist_base > stop_at:
			var dir := to_base.normalized()
			dir += Vector3(sin(e["walk_t"] * 0.7) * 0.3, 0, cos(e["walk_t"] * 0.7) * 0.3)
			e_pos += dir.normalized() * speed * delta
		e["cd"] -= delta
		if e["cd"] <= 0.0 and dist_base < float(d["range"]):
			e["cd"] = float(d["rof"])
			_enemy_attack(e, shoot_from)

	# wire / mine interaction when on foot near base ring
	if not e["vehicle"] and not e["heli"] and not e["jet"]:
		for s in game.structures.placed:
			if s["type"] == "mines" and (s["pos"] - e_pos).length() < 2.0:
				explosion(s["pos"], 120.0, 5.0, "us")
				damage_enemy(e, 400.0, "us")
				game.structures.damage(game.structures.placed.find(s), 60.0)
				break

	e["walk_t"] += delta * speed
	e["pos"] = e_pos
	if e["node"]:
		e["node"].position = e_pos
		if not e["heli"] and not e["jet"]:
			e["node"].rotation.y = atan2(to_base.x, to_base.z)
			Humanoid.animate_walk(e["node"], e["walk_t"], 1.0, dist_base < float(d["range"]))
		elif e["heli"]:
			e["node"].rotation.y = atan2(to_base.x, to_base.z)

func _sim_far(e: Dictionary, delta: float) -> void:
	var d: Dictionary = e["d"]
	var to_base: Vector3 = -e["pos"]
	e["pos"] += to_base.normalized() * float(d["speed"]) * delta

func _enemy_attack(e: Dictionary, from: Vector3) -> void:
	var d: Dictionary = e["d"]
	if e["artillery"]:
		return
	var roll := randi() % 3
	if roll == 0:
		# shoot a structure
		var s_idx := _nearest_structure(from, 50.0)
		if s_idx >= 0:
			var s: Dictionary = game.structures.placed[s_idx]
			game.structures.damage(s_idx, float(d["dmg"]))
			tracer(from, s["pos"] + Vector3(0, 1.0, 0))
			game.audio.sfx_3d("shot-2", from, 130.0, -6.0, 0.9)
			return
	# shoot player or a soldier
	var target_pos: Vector3 = game.player.position
	var tp: bool = game.player.take_damage(float(d["dmg"]) * randf_range(0.7, 1.1), from)
	if not tp:
		for sld in soldiers:
			if sld.get("alive", false) and (sld["pos"] - from).length() < float(d["range"]):
				sld["hp"] -= float(d["dmg"]) * randf_range(0.6, 1.0)
				tracer(from, sld["pos"] + Vector3(0, 1.2, 0))
				if sld["hp"] <= 0:
					_soldier_down(sld)
				break
	else:
		tracer(from, target_pos + Vector3(0, 1.4, 0))

func _nearest_structure(from: Vector3, max_d: float) -> int:
	var best := -1
	var bd := max_d
	for i in game.structures.placed.size():
		var s: Dictionary = game.structures.placed[i]
		if s.get("destroyed", false) or s["ruin"]:
			continue
		var dd: float = (s["pos"] - from).length()
		if dd < bd:
			bd = dd
			best = i
	return best

func _kill_visual(e: Dictionary) -> void:
	if e["node"]:
		e["node"].queue_free()
		e["node"] = null

func damage_enemy(e: Dictionary, dmg: float, faction: String) -> void:
	if not e.get("alive", false):
		return
	e["hp"] -= dmg
	if e["active"] and e["node"]:
		var head: Node = e["node"].get_node_or_null("Head")
		if head:
			head.position.y += 0.02
	if e["hp"] <= 0.0:
		e["alive"] = false
		_kill_visual(e)
		var coins: int = int(e["d"]["coins"]) * (2 if e["vehicle"] or e["heli"] or e["jet"] else 1)
		game.add_coins(coins)
		game.audio.sfx_3d("impact_flesh" if not e["vehicle"] else "boom-2", e["pos"], 100.0, -6.0)
		game.story.on_kill(e["kind"])
		if randf() < 0.25:
			game.audio.sfx_3d(["scream_1", "scream_2", "scream_3"][randi() % 3], e["pos"], 70.0, -8.0)

func explosion(pos: Vector3, dmg: float, radius: float, faction: String) -> void:
	game.audio.sfx_3d("boom-1", pos, 200.0, 0.0)
	_spawn_fx(pos, radius * 0.5)
	for e in enemies:
		if e.get("alive", false) and (e["pos"] - pos).length() < radius:
			damage_enemy(e, dmg * (1.0 - (e["pos"] - pos).length() / radius), faction)
	var pd: float = (game.player.position - pos).length()
	if pd < radius:
		game.player.take_damage(dmg * (1.0 - pd / radius) * 0.6, pos)
	for sld in soldiers:
		if sld.get("alive", false) and (sld["pos"] - pos).length() < radius:
			sld["hp"] -= dmg * 0.5
			if sld["hp"] <= 0:
				_soldier_down(sld)
	var shake: float = clamp(1.0 - pd / 60.0, 0.0, 1.0)
	game.player.add_shake(shake * 0.5)
	game.structures.damage_nearest_by_blast(pos, radius, dmg * 0.8)

func _spawn_fx(pos: Vector3, size: float) -> void:
	for f in fx_pool:
		if f["t"] <= 0.0:
			f["t"] = 0.5
			f["node"].position = pos
			f["node"].scale = Vector3.ONE * size * 0.3
			f["node"].visible = true
			f["size"] = size
			return

func tracer(from: Vector3, to: Vector3) -> void:
	for tm in tracer_pool:
		if not tm.visible:
			tm.visible = true
			var mid := (from + to) * 0.5
			var dir := to - from
			tm.position = mid
			tm.scale = Vector3(1, dir.length(), 1)
			tm.look_at_from_position(mid, to, Vector3.UP)
			tm.rotation.x = PI * 0.5
			tm.set_meta("life", 0.06)
			return

func _update_fx(delta: float) -> void:
	for f in fx_pool:
		if f["t"] > 0.0:
			f["t"] -= delta
			var k: float = 1.0 - f["t"] / 0.5
			f["node"].scale = Vector3.ONE * (f["size"] * (0.3 + k * 1.4))
			if f["t"] <= 0.0:
				f["node"].visible = false
	for tm in tracer_pool:
		if tm.visible:
			var life := float(tm.get_meta("life")) - delta
			tm.set_meta("life", life)
			if life <= 0.0:
				tm.visible = false

# ==================== CROWD RENDER ====================
func _update_crowd() -> void:
	var mm: MultiMesh = crowd.multimesh
	var idx := 0
	for e in enemies:
		if not e.get("alive", false) or e["active"]:
			continue
		if (e["pos"] - game.player.position).length() > 200.0:
			continue
		if idx >= mm.instance_count:
			break
		var xf := Transform3D(Basis.IDENTITY, e["pos"])
		mm.set_instance_transform(idx, xf)
		idx += 1
	mm.visible_instance_count = idx

# ==================== FRIENDLY SOLDIERS ====================
func hire_soldier(medic := false) -> bool:
	var cost: int = game.D.MEDIC_COST if medic else game.D.SOLDIER_COST
	if game.coins < cost:
		game.hud.toast("NOT ENOUGH COINS", Color(1, 0.6, 0.4))
		game.audio.sfx("deny", -8.0)
		return false
	if soldiers.size() >= 24:
		game.hud.toast("SQUAD FULL (24)", Color(1, 0.6, 0.4))
		return false
	game.coins -= cost
	var s := {
		"name": ("Medic %d" % (soldiers.size() + 1)) if medic else ("Rifleman %d" % (soldiers.size() + 1)),
		"medic": medic, "vet": 0, "hp": 90.0 if medic else 100.0,
		"pos": game.player.position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)),
		"alive": true, "downed": false, "role": "garrison", "walk_t": randf() * 9.0,
		"node": null, "target_idx": -1, "cd": 0.0,
	}
	s["pos"].y = game.world.ground_height(s["pos"])
	soldiers.append(s)
	game.audio.sfx("coin", -4.0)
	game.hud.toast(("%s HIRED" % s["name"].to_upper()), Color(0.7, 1, 0.7))
	return true

func _soldier_node(s: Dictionary) -> Node3D:
	if s["node"] == null:
		s["node"] = Humanoid.build("medic" if s["medic"] else "us")
		add_child(s["node"])
	return s["node"]

func _soldier_down(s: Dictionary) -> void:
	if s["medic"]:
		s["alive"] = false
		if s["node"]:
			s["node"].queue_free()
			s["node"] = null
		game.hud.toast("%s KIA" % s["name"].to_upper(), Color(1, 0.4, 0.4))
		return
	if not s.get("downed", false):
		s["downed"] = true
		s["hp"] = 25.0
		game.hud.toast("%s IS DOWN — SEND A MEDIC" % s["name"].to_upper(), Color(1, 0.8, 0.3))
	else:
		s["alive"] = false
		if s["node"]:
			s["node"].queue_free()
			s["node"] = null
		game.hud.toast("%s KIA" % s["name"].to_upper(), Color(1, 0.4, 0.4))

func tick_soldiers(delta: float) -> void:
	var pp: Vector3 = game.player.position
	for s in soldiers:
		if not s.get("alive", false):
			continue
		var node := _soldier_node(s)
		var medic: bool = s["medic"]
		# medic auto-heal nearby
		if medic:
			var healed := false
			for s2 in soldiers:
				if s2 != s and s2.get("alive", false) and (s2["pos"] - s["pos"]).length() < 8.0 and s2["hp"] < 100.0:
					s2["hp"] = minf(100.0, s2["hp"] + 8.0 * delta)
					healed = true
			if game.player.health < 100.0 and (pp - s["pos"]).length() < 8.0:
				game.player.health = minf(100.0, game.player.health + 6.0 * delta)
				healed = true
			if s.get("downed", false) and healed:
				pass
			for s2b in soldiers:
				if s2b.get("downed", false) and s2b.get("alive", false) and (s2b["pos"] - s["pos"]).length() < 6.0:
					s2b["downed"] = false
					s2b["hp"] = 50.0
					game.hud.toast("%s RESCUED" % s2b["name"].to_upper(), Color(0.6, 1, 0.6))
					break
		# behavior
		var goal: Vector3
		match s["role"]:
			"follow":
				goal = pp + Vector3(sin(s["walk_t"] * 0.3) * 3.0, 0, cos(s["walk_t"] * 0.3) * 3.0)
			"runner":
				var tgt := _runner_target(s)
				goal = tgt
			_:
				goal = Vector3(cos(s["walk_t"] * 0.11 + float(s["name"].hash())) * 25.0, 0, sin(s["walk_t"] * 0.13) * 25.0)
				goal.y = game.world.ground_height(goal)
		var d: Vector3 = goal - s["pos"]
		if d.length() > 2.0:
			s["pos"] += d.normalized() * 3.2 * delta
			s["walk_t"] += delta
		s["pos"].y = game.world.ground_height(s["pos"])
		node.position = s["pos"]
		# fight nearby enemies
		s["cd"] -= delta
		var tgt_e: Dictionary = {}
		var bd := 95.0
		for e in enemies:
			if e.get("alive", false) and (e["pos"] - s["pos"]).length() < bd:
				bd = (e["pos"] - s["pos"]).length()
				tgt_e = e
		if not tgt_e.is_empty():
			node.rotation.y = atan2(tgt_e["pos"].x - s["pos"].x, tgt_e["pos"].z - s["pos"].z)
			if s["cd"] <= 0.0:
				s["cd"] = 0.45
				var from: Vector3 = s["pos"] + Vector3(0, 1.3, 0)
				tracer(from, tgt_e["pos"] + Vector3(0, 1.2, 0))
				damage_enemy(tgt_e, 10.0 + s["vet"] * 3.0, "us")
				game.audio.sfx_3d("shot-1", s["pos"], 100.0, -10.0)
		Humanoid.animate_walk(node, s["walk_t"], 0.8, not tgt_e.is_empty())

func _runner_target(s: Dictionary) -> Vector3:
	if s.get("target_idx", -1) >= 0 and s["target_idx"] < game.structures.placed.size():
		var t: Dictionary = game.structures.placed[s["target_idx"]]
		if int(t["ammo"]) >= int(game.D.STRUCTURES[t["type"]].get("ammo", 1)) or t.get("destroyed", false):
			s["target_idx"] = -1
		else:
			if (t["pos"] - s["pos"]).length() < 3.0:
				game.structures.ammo_run(s["target_idx"], 50)
				s["target_idx"] = -1
			return t["pos"] + Vector3(1.5, 0, 0)
	var stores := Vector3(0, 0, 0)
	return stores

func find_runner() -> Dictionary:
	for s in soldiers:
		if s.get("alive", false) and s["role"] == "runner" and not s.get("downed", false):
			return s
	return {}

func dispatch_runner(runner: Dictionary, struct_idx: int) -> void:
	runner["target_idx"] = struct_idx

# ==================== TICK ====================
func tick(delta: float) -> void:
	tick_wave(delta)
	tick_enemies(delta)
	tick_soldiers(delta)
	_update_fx(delta)
	dog_bark_cd -= delta
	if dog and wave_active and dog_bark_cd <= 0.0:
		dog_bark_cd = 12.0
		game.audio.sfx_3d("hit_armor", dog.position, 50.0, 0.0, 1.9)

func spawn_dog() -> void:
	dog = Humanoid.build_dog()
	dog.position = Vector3(6, game.world.ground_height(Vector3(6, 0, 6)), 8)
	add_child(dog)

func tick_dog(delta: float) -> void:
	if dog == null:
		return
	var pp: Vector3 = game.player.position
	var goal := pp + Vector3(1.5, 0, 1.5)
	var d := goal - dog.position
	if d.length() > 2.5:
		dog.position += d.normalized() * 5.0 * delta
	dog.position.y = game.world.ground_height(dog.position)
