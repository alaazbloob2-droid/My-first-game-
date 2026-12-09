extends Node3D
# game.gd - FRONTLINES single orchestrator. Story-driven 3D FPS base defense.
# Wire order matters: settings -> audio -> world -> structures -> units -> story -> save -> player -> hud.

const DataScript := preload("res://scripts/data.gd")
const WorldScript := preload("res://scripts/world.gd")
const StructuresScript := preload("res://scripts/structures.gd")
const UnitsScript := preload("res://scripts/units.gd")
const StoryScript := preload("res://scripts/story.gd")
const SaveScript := preload("res://scripts/savegame.gd")
const SettingsScript := preload("res://scripts/settings.gd")
const PlayerScript := preload("res://scripts/player.gd")
const HudScript := preload("res://scripts/hud.gd")

var D: RefCounted
var settings: RefCounted
var audio: Node
var world: Node3D
var structures: Node3D
var units: Node3D
var story: RefCounted
var save_game: RefCounted
var player: CharacterBody3D
var hud: CanvasLayer

var coins := 250
var resources := {"materials": 80, "fuel": 20, "ammo": 150}
var ammo_pouch := {"pistol": 45, "rifle": 90, "rocket": 0, "grenade": 2}
var inventory: Array = []
var hotbar: Array = [0, 1, -1, -1, -1, -1, -1, -1, -1]
var hot_sel := 0
var owned_guns: Array = ["m9", "m4"]
var story_unlocks: Array = []
var research := 0
var day_time := 0.3
var night_locked := false

var sun: DirectionalLight3D
var env: WorldEnvironment
var vehicles: Array = []
var build_idx := 0
var build_rot := 0
var ghost_type := ""
var ghost: Node3D = null
var ghost_cell := Vector2i(9999, 9999)
var ghost_ok := false
var stream_cd := 0.0
var hud_cd := 0.0
var defeat_cd := 0.0
var loading := false

func _ready() -> void:
	randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS
	D = DataScript.new()
	settings = SettingsScript.new()
	settings.load_settings()
	audio = Node.new()
	audio.set_script(load("res://scripts/audio.gd"))
	add_child(audio)
	audio.volumes = settings.volumes.duplicate()
	audio.apply_volumes()
	world = Node3D.new()
	world.name = "World"
	world.set_script(WorldScript)
	add_child(world)
	world.build(self)
	structures = Node3D.new()
	structures.name = "Structures"
	structures.set_script(StructuresScript)
	add_child(structures)
	structures.setup(self)
	units = Node3D.new()
	units.name = "Units"
	units.set_script(UnitsScript)
	add_child(units)
	units.setup(self)
	units.spawn_dog()
	story = StoryScript.new(self)
	save_game = SaveScript.new(self)
	structures.build_starting_base()
	_setup_environment()
	_fresh_state()
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PlayerScript)
	add_child(player)
	player.setup(self)
	player.position = Vector3(0, world.ground_height(Vector3(0, 0, 16)) + 0.5, 16)
	player.rotation.y = PI
	hud = CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(HudScript)
	add_child(hud)
	hud.build(self)
	var cp: Dictionary = save_game.load_checkpoint()
	loading = true
	if not cp.is_empty():
		save_game.apply(cp)
		hud.toast("CHECKPOINT LOADED", Color(0.7, 1, 0.7))
	loading = false
	_apply_time()
	set_scheme(settings.control_scheme)
	hud.refresh_hotbar()
	if story.story_idx == 0:
		story.start()
	else:
		story.advance()

func _fresh_state() -> void:
	inventory = [
		{"kind": "gun", "id": "m9", "mag": 15},
		{"kind": "gun", "id": "m4", "mag": 30},
	]
	hotbar = [0, 1, -1, -1, -1, -1, -1, -1, -1]
	hot_sel = 0
	owned_guns = ["m9", "m4"]

func _setup_environment() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.58, 0.62)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.62, 0.66)
	e.ambient_light_energy = 0.7
	e.fog_enabled = true
	e.fog_light_color = Color(0.55, 0.58, 0.62)
	e.fog_density = 0.012
	e.fog_sky_affect = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	add_child(sun)

# ==================== LOOP ====================
func _process(delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		toggle_pause()
	if get_tree().paused:
		return
	if not night_locked:
		day_time = fmod(day_time + delta / 480.0, 1.0)
		_apply_time()
	stream_cd -= delta
	if stream_cd <= 0.0:
		stream_cd = 0.4
		world.update_streaming(player.position)
	units.tick(delta)
	structures.tick(delta)
	tick_vehicles(delta)
	story.tick(delta)
	save_game.tick(delta)
	hud.tick(delta)
	defeat_cd = maxf(0.0, defeat_cd - delta)
	hud_cd -= delta
	if hud_cd <= 0.0:
		hud_cd = 0.25
		hud.refresh_hotbar()
		_update_prompt()
		update_build_ghost(false)
	_handle_keys()

func _handle_keys() -> void:
	if Input.is_action_just_pressed("pause"):
		toggle_pause()
	for i in 9:
		if Input.is_action_just_pressed("slot_%d" % (i + 1)):
			hot_sel = i
			hud.refresh_hotbar()
			player.refresh_gun_model()
			player.aiming = false
	if Input.is_action_just_pressed("inventory"):
		var on: bool = not hud.inv_panel.visible
		hud.open_panel("inv" if on else "")
	if Input.is_action_just_pressed("build_mode"):
		player.set_building(not player.building)
	if Input.is_action_just_pressed("interact"):
		try_interact()
	if Input.is_action_just_pressed("reload") and player.building:
		rotate_build()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.apply_look(event.relative.x, event.relative.y)
	elif event is InputEventScreenDrag:
		player.apply_look(event.relative.x * 1.7, event.relative.y * 1.7)
	elif event is InputEventMouseButton and player.building:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			cycle_build_type(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			cycle_build_type(1)

# ==================== DAY / NIGHT ====================
func set_night(n: bool) -> void:
	night_locked = n
	day_time = 0.9 if n else 0.35
	_apply_time()

func _apply_time() -> void:
	var elev := sin((day_time - 0.25) * TAU)
	var day_f := clampf(elev * 1.6, 0.0, 1.0)
	var day_col := Color(0.55, 0.58, 0.62)
	var night_col := Color(0.06, 0.07, 0.11)
	var fog_col := night_col.lerp(day_col, day_f)
	env.environment.background_color = fog_col
	env.environment.fog_light_color = fog_col
	env.environment.ambient_light_color = fog_col.lightened(0.15)
	env.environment.ambient_light_energy = 0.25 + day_f * 0.5
	sun.light_energy = 0.05 + day_f * 1.05
	sun.light_color = Color(1.0, 0.96, 0.88).lerp(Color(0.5, 0.6, 1.0), 1.0 - day_f)
	if day_f <= 0.01:
		sun.rotation_degrees = Vector3(-35, 40, 0)

# ==================== ECONOMY / SHOP ====================
func add_coins(n: int) -> void:
	coins += n

func _gun_available(id: String) -> bool:
	var d: Dictionary = D.WEAPONS[id]
	return d["cost"] == 0 or id in story_unlocks

func buy_gun(id: String) -> void:
	if id in owned_guns:
		hud.toast("ALREADY OWNED", Color(1, 0.8, 0.4))
		return
	if not _gun_available(id):
		hud.toast("LOCKED — STORY", Color(1, 0.6, 0.4))
		audio.sfx("deny", -8.0)
		return
	var cost: int = int(D.WEAPONS[id]["cost"])
	if coins < cost:
		hud.toast("NOT ENOUGH COINS", Color(1, 0.6, 0.4))
		audio.sfx("deny", -8.0)
		return
	coins -= cost
	owned_guns.append(id)
	inventory.append({"kind": "gun", "id": id, "mag": int(D.WEAPONS[id]["mag"])})
	assign_to_hotbar(inventory.size() - 1)
	audio.sfx("coin", -4.0)
	hud.toast("%s PURCHASED" % String(D.WEAPONS[id]["name"]).to_upper(), Color(0.7, 1, 0.7))
	hud.refresh_shop()

func buy_ammo(type: String) -> void:
	var cost: int = int(D.AMMO_BUY[type])
	if coins < cost:
		hud.toast("NOT ENOUGH COINS", Color(1, 0.6, 0.4))
		audio.sfx("deny", -8.0)
		return
	coins -= cost
	inventory.append({"kind": "ammo_box", "n": 30, "ammo_type": type, "type": type})
	audio.sfx("coin", -6.0)
	hud.toast("+30 %s (USE ITEM TO LOAD POUCH)" % String(D.AMMO_NAMES[type]).to_upper(), Color(0.9, 1, 0.7))
	hud.refresh_shop()

func buy_armor() -> void:
	if coins < 500:
		hud.toast("NOT ENOUGH COINS", Color(1, 0.6, 0.4))
		audio.sfx("deny", -8.0)
		return
	coins -= 500
	inventory.append({"kind": "armor", "n": 1})
	audio.sfx("coin", -4.0)
	hud.toast("ARMOR PLATE PURCHASED", Color(0.7, 0.9, 1))
	hud.refresh_shop()

func buy_research() -> void:
	if research >= 2:
		hud.toast("RESEARCH COMPLETE", Color(0.8, 0.9, 1))
		return
	if coins < 1200:
		hud.toast("NOT ENOUGH COINS (1200)", Color(1, 0.6, 0.4))
		audio.sfx("deny", -8.0)
		return
	coins -= 1200
	research += 1
	audio.sfx("coin", -2.0)
	hud.big_alert("DEFENSE RESEARCH LEVEL %d" % research, Color(0.8, 0.9, 1))
	hud.refresh_office()

func buy_vehicle(id: String) -> void:
	var v: Dictionary = D.VEHICLES[id]
	if not (id in story_unlocks):
		hud.toast("LOCKED — STORY", Color(1, 0.6, 0.4))
		audio.sfx("deny", -8.0)
		return
	if coins < int(v["cost"]):
		hud.toast("NOT ENOUGH COINS", Color(1, 0.6, 0.4))
		audio.sfx("deny", -8.0)
		return
	coins -= int(v["cost"])
	inventory.append({"kind": "vehicle", "id": id})
	assign_to_hotbar(inventory.size() - 1)
	audio.sfx("coin", -2.0)
	hud.toast("%s ORDERED — SELECT IT AND FIRE TO DEPLOY" % String(v["name"]).to_upper(), Color(0.8, 0.9, 1))
	hud.refresh_shop()

func assign_to_hotbar(idx: int) -> void:
	for i in 9:
		if int(hotbar[i]) == idx:
			return
	var slot := -1
	for i in 9:
		if int(hotbar[i]) < 0 or int(hotbar[i]) >= inventory.size():
			slot = i
			break
	if slot < 0:
		slot = hot_sel
	hotbar[slot] = idx
	hud.refresh_hotbar()
	if player != null:
		player.refresh_gun_model()

func cycle_soldier_role(i: int) -> void:
	if i < 0 or i >= units.soldiers.size():
		return
	var s: Dictionary = units.soldiers[i]
	match String(s["role"]):
		"garrison":
			s["role"] = "follow"
		"follow":
			s["role"] = "runner"
		_:
			s["role"] = "garrison"
	hud.toast("%s -> %s" % [String(s["name"]).to_upper(), String(s["role"]).to_upper()], Color(0.8, 0.9, 1))
	hud.refresh_office()

func deliver_ammo_box(it: Dictionary) -> bool:
	var at: String = String(it.get("ammo_type", it.get("type", "rifle")))
	var best := -1
	var bd := 6.0
	for i in structures.placed.size():
		var s: Dictionary = structures.placed[i]
		if s.get("destroyed", false) or s["ruin"]:
			continue
		var d: Dictionary = D.STRUCTURES[s["type"]]
		if not d.has("turret"):
			continue
		var dd: float = (s["pos"] - player.position).length()
		if dd < bd:
			bd = dd
			best = i
	if best < 0:
		hud.toast("NO TURRET NEARBY — WALK UP TO ONE", Color(1, 0.6, 0.4))
		return false
	if structures.ammo_run(best, 30):
		hud.toast("TURRET RESUPPLIED (+30)", Color(0.7, 1, 0.7))
		return true
	return false

# ==================== VEHICLES (AI-manned) ====================
func deploy_vehicle(id: String) -> void:
	var v: Dictionary = D.VEHICLES[id]
	var origin: Vector3 = player.global_position - player.global_transform.basis.z * 8.0
	origin.y = world.ground_height(origin)
	var root := Node3D.new()
	root.position = origin
	add_child(root)
	var model: Node3D = null
	if String(v.get("model", "")) != "":
		var path := "res://assets/models/vehicles/%s.glb" % v["model"]
		if ResourceLoader.exists(path):
			var ps: PackedScene = load(path)
			model = ps.instantiate()
			root.add_child(model)
			_fit_model(model, 16.0 if v.get("heli", false) else 7.5)
	if model == null:
		model = world.box(root, Vector3(0, 0.8, 0), Vector3(2.2, 1.4, 4.6), Color(0.3, 0.36, 0.28))
	root.rotation.y = player.rotation.y
	if v.get("heli", false):
		root.position.y += 15.0
	vehicles.append({"id": id, "spec": v, "node": root, "cd": 1.0, "hp": float(v["hp"])})
	audio.sfx("radio_beep", -6.0)
	hud.big_alert("%s DEPLOYED" % String(v["name"]).to_upper(), Color(0.7, 0.9, 1))

func _fit_model(model: Node3D, target_len: float) -> void:
	var aabb := AABB()
	var first := true
	var stack: Array = [model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var ab := mi.get_aabb()
			if first:
				aabb = ab
				first = false
			else:
				aabb = aabb.merge(ab)
	if first:
		return
	var len_f: float = maxf(aabb.size.x, aabb.size.z)
	if len_f > 0.1:
		var s: float = target_len / len_f
		model.scale = Vector3(s, s, s)

func tick_vehicles(delta: float) -> void:
	for v in vehicles:
		var spec: Dictionary = v["spec"]
		var n: Node3D = v["node"]
		if spec.get("heli", false):
			n.position.y = world.ground_height(n.position) + 15.0 + sin(Time.get_ticks_msec() * 0.001) * 0.6
		n.rotate_y(0.0)
		v["cd"] = float(v["cd"]) - delta
		var bd: float = float(spec["range"])
		var tgt: Dictionary = {}
		for e in units.enemies:
			if not e.get("alive", false):
				continue
			var is_air: bool = e.get("heli", false) or e.get("jet", false)
			if is_air and not spec.get("anti_air", false):
				continue
			var dd: float = (Vector3(e["pos"].x, n.position.y, e["pos"].z) - n.position).length()
			if dd < bd:
				bd = dd
				tgt = e
		if tgt.is_empty() or float(v["cd"]) > 0.0:
			continue
		v["cd"] = float(spec.get("rof", 0.5)) if spec.has("dmg") else 0.5
		var from: Vector3 = n.position + Vector3(0, 1.2, 0)
		units.tracer(from, Vector3(tgt["pos"]) + Vector3(0, 1.0, 0))
		if spec.has("dmg"):
			units.damage_enemy(tgt, float(spec["dmg"]), "us")
			audio.sfx_3d("tank_cannon", from, 260.0, -2.0, randf_range(0.9, 1.1))
			player.add_shake(0.06)
		else:
			units.damage_enemy(tgt, float(spec["dps"]) * 0.5, "us")
			audio.sfx_3d("shot-2", from, 160.0, -6.0)

# ==================== BUILD MODE ====================
func build_type() -> String:
	return String(D.BUILD_ORDER[build_idx % D.BUILD_ORDER.size()])

func cycle_build_type(dir: int = 1) -> void:
	build_idx = (build_idx + dir + D.BUILD_ORDER.size()) % D.BUILD_ORDER.size()
	hud.toast("BUILD: " + String(D.STRUCTURES[build_type()]["name"]).to_upper(), Color(0.8, 0.9, 1))
	update_build_ghost(true)

func rotate_build() -> void:
	build_rot = (build_rot + 1) % 4
	audio.sfx("ui_click", -12.0)

func _structure_allowed(type: String) -> bool:
	var d: Dictionary = D.STRUCTURES[type]
	if type in story_unlocks:
		return true
	match int(d.get("tier", 0)):
		0:
			return true
		1:
			return research >= 1
		_:
			return research >= 2

func _ray_hit() -> Vector3:
	var origin: Vector3 = player.cam.global_position
	var dir: Vector3 = -player.cam.global_transform.basis.z
	for t in range(2, 70, 1):
		var p: Vector3 = origin + dir * float(t)
		if p.y <= world.ground_height(p) + 0.05:
			p.y = world.ground_height(p)
			return p
	return origin + dir * 60.0

func update_build_ghost(rebuild: bool) -> void:
	if not player.building:
		if ghost != null:
			ghost.queue_free()
			ghost = null
		return
	var t := build_type()
	var d: Dictionary = D.STRUCTURES[t]
	var hit := _ray_hit()
	var cell: Vector2i = structures.cell_of(hit)
	ghost_ok = _structure_allowed(t) and structures.can_place(t, cell, build_rot)
	if ghost == null or rebuild or ghost_type != t:
		if ghost != null:
			ghost.queue_free()
		ghost = Node3D.new()
		ghost_type = t
		add_child(ghost)
		var g: Vector2i = d["grid"]
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(g.x, d["h"], g.y)
		m.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.4, 1, 0.4, 0.4)
		m.material_override = mat
		ghost.add_child(m)
	ghost.visible = true
	var g2: Vector2i = d["grid"]
	if build_rot % 2 == 1:
		g2 = Vector2i(g2.y, g2.x)
	ghost.position = Vector3(float(cell.x) + g2.x * 0.5, world.ground_height(Vector3(float(cell.x) + g2.x * 0.5, 0, float(cell.y) + g2.y * 0.5)), float(cell.y) + g2.y * 0.5)
	ghost.rotation.y = -build_rot * PI * 0.5
	var mat2: StandardMaterial3D = ghost.get_child(0).material_override
	mat2.albedo_color = Color(0.4, 1, 0.4, 0.4) if ghost_ok else Color(1, 0.3, 0.25, 0.4)

func try_place_build() -> void:
	var t := build_type()
	if not _structure_allowed(t):
		hud.toast("NEEDS RESEARCH (OFFICE) OR STORY UNLOCK", Color(1, 0.6, 0.4))
		audio.sfx("deny", -8.0)
		return
	var cell: Vector2i = structures.cell_of(_ray_hit())
	if structures.try_place(t, cell, build_rot):
		hud.toast("BUILT " + String(D.STRUCTURES[t]["name"]).to_upper(), Color(0.7, 1, 0.7))
		update_build_ghost(true)
	else:
		hud.toast("CANNOT PLACE HERE", Color(1, 0.6, 0.4))

# ==================== INTERACTION ====================
func try_interact() -> void:
	if story.interact_field_target():
		return
	var it: Dictionary = structures.find_interactable(player.position)
	if it.is_empty():
		hud.toast("NOTHING TO INTERACT WITH", Color(1, 1, 1, 0.7))
		return
	match String(it["type"]):
		"radio_station":
			audio.sfx("radio_ring", -4.0)
			var m: Dictionary = story.current_mission()
			if not m.is_empty() and m.has("brief"):
				for line in m["brief"]:
					hud.radio_line(String(line))
			elif not m.is_empty() and m.has("text"):
				for line in m["text"]:
					hud.radio_line(String(line))
			else:
				hud.radio_line("General Halloway: ...hill, hold fast. Reinforcements are not coming. You ARE the line.")
			if randf() < 0.5:
				story.offer_side_quest()
		"shop":
			hud.open_panel("shop")
		"office":
			hud.open_panel("office")
		"med_tent":
			if player.health < 100.0:
				player.health = 100.0
				audio.sfx("heal", -2.0)
				hud.toast("FULLY HEALED", Color(0.6, 1, 0.6))
			else:
				hud.toast("ALREADY HEALTHY", Color(1, 1, 1, 0.7))
		_:
			if bool(it.get("ruin", false)):
				structures.salvage_ruin(int(it["idx"]))
			else:
				structures.repair_nearest(player.position)

func _update_prompt() -> void:
	if story.cutscene or hud.cut_box.visible:
		hud.set_prompt("")
		return
	if player.building:
		var d: Dictionary = D.STRUCTURES[build_type()]
		var afford := true
		for k in d["cost"]:
			if resources.get(k, 0) < int(d["cost"][k]):
				afford = false
		hud.set_prompt("BUILD: %s %s\nFIRE place / AIM next type / RLD rotate / BLD exit" % [d["name"], "" if afford else "(lack resources)"])
		return
	var it: Dictionary = structures.find_interactable(player.position)
	if not it.is_empty():
		match String(it["type"]):
			"radio_station":
				hud.set_prompt("📻 RADIO — PRESS USE TO LISTEN")
			"shop":
				hud.set_prompt("QUARTERMASTER SHOP — PRESS USE TO BROWSE")
			"office":
				hud.set_prompt("COMMAND OFFICE — PRESS USE TO MANAGE SQUAD")
			"med_tent":
				hud.set_prompt("MEDICAL TENT — PRESS USE TO HEAL")
			_:
				if bool(it.get("ruin", false)):
					hud.set_prompt("RUBBLE — PRESS USE TO SALVAGE (+10 MATERIALS)")
				else:
					hud.set_prompt("PRESS USE TO REPAIR (5 MATERIALS)")
				return
	for ft in story.field_targets:
		if not ft["got"] and (Vector3(ft["pos"]) - player.position).length() < 3.0:
			hud.set_prompt("SALVAGE — PRESS USE TO RECOVER")
			return

# ==================== SYSTEMS ====================
func check_defeat() -> void:
	if defeat_cd > 0.0 or loading:
		return
	var destroyed := 0
	var intact := 0
	for s in structures.placed:
		if s["ruin"]:
			continue
		if s.get("destroyed", false):
			destroyed += 1
		else:
			intact += 1
	if destroyed >= 8 and destroyed > intact:
		defeat_cd = 20.0
		hud.big_alert("LOST — BASE DEFEAT", Color(1, 0.3, 0.2))
		audio.sfx("boom-2", 0.0)
		var cp: Dictionary = save_game.load_checkpoint()
		loading = true
		if not cp.is_empty():
			save_game.apply(cp)
			hud.toast("CHECKPOINT RESTORED — REBUILD AND HOLD!", Color(1, 0.8, 0.5))
		loading = false

func on_player_death() -> void:
	hud.big_alert("YOU DIED — BACK TO CHECKPOINT", Color(1, 0.3, 0.2))
	audio.sfx("downed", 0.0)
	var cp: Dictionary = save_game.load_checkpoint()
	loading = true
	if not cp.is_empty():
		save_game.apply(cp)
	player.health = 100.0
	player.armor = 0.0
	loading = false

func toggle_pause(on := true) -> void:
	hud.toggle_pause(on)
	if get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif settings.control_scheme == "pc":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func set_scheme(s: String) -> void:
	settings.control_scheme = s
	settings.save_settings()
	hud.touch_root.visible = s == "phone"
	if s == "pc":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.toast("CONTROLS: " + s.to_upper(), Color(0.8, 0.9, 1))

func quit_game() -> void:
	save_game.manual_save()
	get_tree().quit()
