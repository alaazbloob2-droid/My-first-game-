extends Node3D

const COL_GOLD := Color(0.9, 0.72, 0.3)
const COL_ACCENT := Color(0.93, 0.6, 0.22)
const COL_ACCENT2 := Color(0.58, 0.69, 0.8)
const COL_TEXT := Color(0.93, 0.92, 0.9)
const COL_DIM := Color(0.6, 0.62, 0.65)
const COL_GOOD := Color(0.52, 0.74, 0.44)
const COL_BAD := Color(0.85, 0.34, 0.28)

var game_world: GameWorld
var ui: GameUI
var player: CarBody = null
var camera: Camera3D
var rain_particles: CPUParticles3D

var state := "menu"
var traffic: Array[AICar] = []
var police_pool: Array[AICar] = []
var wanted := 0
var wanted_cool := 0.0
var cop_spawn_timer := 0.0

var time_24 := 9.5
var night := 0.0
var weather := "clear"
var weather_timer := 90.0
var wet := 0.0
var fog_now := 0.0012
var sand_tint := 0.0

var cam_shake := 0.0
var menu_orbit_t := 0.4
var preview_orbit_t := 0.0
var preview_car_visual: Node3D = null
var preview_car_id := ""
var light_refresh := 0.0
var menu_car_visual: Node3D = null
var menu_car_pos := Vector3.ZERO

var mission := {}
var mission_kind := ""
var mission_id := ""
var pending_mission := Vector2(-1, -1)
var queued_marker: Dictionary = {}
var checkpoint_node: Node3D = null
var next_checkpoint_node: Node3D = null
var marker_nodes: Array = []
var rivals: Array[AICar] = []
var countdown := 0.0
var free_roam_started := false

var showroom_pos := Vector3(4000, 0, 4000)
var player_finish_prog := 0.0

func _ready() -> void:
	randomize()
	game_world = GameWorld.new()
	add_child(game_world)
	game_world.setup(randi() % 100000)
	ui = GameUI.new()
	add_child(ui)
	ui.game = self
	ui.drive_pressed.connect(start_free_roam)
	ui.mission_selected.connect(start_mission)
	ui.fast_travel_requested.connect(do_fast_travel)
	ui.resume_requested.connect(func(): toggle_pause())
	ui.quit_requested.connect(quit_to_menu)
	ui.car_changed.connect(func(): pass)
	ui.dialog_finished.connect(on_dialog_done)
	ui.results_closed.connect(on_results_closed)
	ui.restart_mission.connect(restart_mission)
	ui.open("main")
	_build_menu_car()
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.far = 600.0
	add_child(camera)
	_build_showroom()
	rain_particles = CPUParticles3D.new()
	rain_particles.emitting = false
	rain_particles.amount = 400
	rain_particles.lifetime = 0.9
	var rmesh := QuadMesh.new()
	rmesh.size = Vector2(0.03, 0.55)
	rain_particles.mesh = rmesh
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.6, 0.7, 0.9, 0.4)
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	rmat.vertex_color_use_as_albedo = true
	rain_particles.material_override = rmat
	rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_particles.emission_box_extents = Vector3(30, 0.5, 30)
	rain_particles.direction = Vector3(0, -1, 0)
	rain_particles.spread = 2.0
	rain_particles.gravity = Vector3(0, -45, 0)
	rain_particles.initial_velocity_min = 8.0
	rain_particles.initial_velocity_max = 14.0
	add_child(rain_particles)
	apply_settings()
	game_world.update_sun(time_24, 0.0)

func _build_showroom() -> void:
	var floor_mi := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 6.0
	fm.bottom_radius = 6.5
	fm.height = 0.3
	floor_mi.mesh = fm
	floor_mi.position = showroom_pos + Vector3(0, -0.15, 0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.08, 0.08, 0.12)
	fmat.metallic = 0.6
	fmat.roughness = 0.25
	floor_mi.material_override = fmat
	add_child(floor_mi)
	for i in range(3):
		var spot := SpotLight3D.new()
		var ang := TAU * float(i) / 3.0
		spot.position = showroom_pos + Vector3(cos(ang) * 6.0, 5.0, sin(ang) * 6.0)
		spot.rotation_degrees = Vector3(-55, -ang * 180.0 / PI, 0)
		spot.spot_range = 16.0
		spot.spot_angle = 50.0
		spot.light_energy = 3.4
		add_child(spot)
	var fill := OmniLight3D.new()
	fill.position = showroom_pos + Vector3(0, 6.0, 0)
	fill.omni_range = 22.0
	fill.light_energy = 1.4
	fill.light_color = Color(1.0, 0.95, 0.88)
	add_child(fill)

func apply_settings() -> void:
	var dd := int(Settings.opts.get("graphics_draw_distance", 2))
	camera.far = [250.0, 420.0, 700.0, 1400.0][clampi(dd, 0, 3)]
	Engine.max_fps = int(Settings.opts.get("graphics_fps_cap", 60)) if int(Settings.opts.get("graphics_fps_cap", 60)) > 0 else 0
	if game_world.sun:
		game_world.sun.shadow_enabled = bool(Settings.opts.get("graphics_shadows", false))
		if game_world.sun.shadow_enabled:
			game_world.sun.directional_shadow_max_distance = 120.0
	Audio.reload_volumes()
	var ui_scale := float(Settings.opts.get("graphics_ui_scale", 1.0))
	ui.transform = Transform2D().scaled(Vector2(ui_scale, ui_scale))

func traffic_target() -> int:
	return [0, 8, 14, 20][clampi(int(Settings.opts.get("graphics_traffic", 2)), 0, 3)]

func _build_menu_car() -> void:
	var spot := game_world.road_snap(Vector2(0, -140))
	menu_car_pos = Vector3(spot["pos"].x, game_world.ground_height(spot["pos"].x, spot["pos"].y), spot["pos"].y)
	menu_car_visual = Node3D.new()
	menu_car_visual.position = menu_car_pos
	menu_car_visual.rotation.y = 0.6
	var car_id := Settings.current_car_id()
	menu_car_visual.add_child(CarFactory.build_car(Data.get_car(car_id), Settings.get_owned(car_id), false))
	add_child(menu_car_visual)

func start_free_roam() -> void:
	ui.start_fade()
	if menu_car_visual != null:
		menu_car_visual.visible = false
	if not free_roam_started:
		free_roam_started = true
		player = CarBody.new()
		add_child(player)
		player.crashed.connect(on_player_crashed)
		player.big_air.connect(on_big_air)
		_rebuild_player_car()
		for i in range(6):
			var cop := AICar.new()
			add_child(cop)
			police_pool.append(cop)
			cop.visible = false
			cop.set_physics_process(false)
	for i in range(traffic.size(), traffic_target()):
		var car := AICar.new()
		add_child(car)
		traffic.append(car)
	_spawn_traffic_near(Vector2(player.position.x, player.position.z), true)
	_spawn_mission_markers()
	if player.position.length() < 1.0:
		var spot := game_world.road_snap(Vector2(game_world.garage_pos.x, game_world.garage_pos.z + 30.0))
		player.position = Vector3(spot["pos"].x, game_world.ground_height(spot["pos"].x, spot["pos"].y), spot["pos"].y)
		player.yaw = 0.0
	player.repair()
	state = "driving"
	ui.open("game")
	ui.toast("WELCOME TO SUNSET CITY", COL_GOLD)
	if int(Settings.save_data["story_chapter"]) == 0 and not Settings.is_done("intro_seen"):
		Settings.save_data["intro_seen"] = true
		Settings.save_game()
		pending_mission = Vector2(-2, -2)
		ui.show_dialog([["Rex", "Welcome to Sunset City, kid. Grab your keys - the garage is yours after hours."], ["Rex", "Drive into the glowing markers to find work. The story marker is right here at my garage."]], "")

func _rebuild_player_car() -> void:
	if player == null:
		return
	var car_id := Settings.current_car_id()
	player.setup(game_world, car_id, Settings.get_owned(car_id))

func _spawn_traffic_near(near: Vector2, initial: bool = false) -> void:
	var rmin := 40.0 if initial else 130.0
	var rmax := 260.0 if initial else 380.0
	for car in traffic:
		if car.position.distance_to(Vector3(near.x, 0, near.y)) > 460.0 or car.position.length() < 1.0:
			var spot: Dictionary = game_world.spawn_on_road(near, rmin, rmax)
			car.setup(game_world, AICar.Kind.TRAFFIC, Data.TRAFFIC_POOL[randi() % Data.TRAFFIC_POOL.size()], {})
			car.start_on_edge(spot["edge"], spot["t"], 1 if randf() < 0.5 else -1)

func _spawn_mission_markers() -> void:
	for m in marker_nodes:
		m["node"].queue_free()
	marker_nodes.clear()
	var chapter := int(Settings.save_data["story_chapter"])
	var ch := Data.story_chapter(chapter)
	if not ch.is_empty():
		var node := game_world.make_marker(COL_GOLD, "STORY")
		node.position = Vector3(game_world.garage_pos.x, 0, game_world.garage_pos.z + 16.0)
		add_child(node)
		marker_nodes.append({"node": node, "pos": node.position, "kind": "story", "id": "story_%d" % chapter})
	for race in Data.RACES:
		if Settings.xp_level >= int(race["lvl"]):
			var route: Array = race["route"]
			var p: Vector2 = Vector2(route[0][0], route[0][1])
			var node2 := game_world.make_marker(COL_ACCENT2, String(race["name"]))
			node2.position = Vector3(p.x, game_world.ground_height(p.x, p.y), p.y)
			add_child(node2)
			marker_nodes.append({"node": node2, "pos": node2.position, "kind": "race", "id": String(race["id"])})
	for job in Data.JOBS:
		if Settings.xp_level >= int(job["lvl"]):
			var jp: Vector2 = Vector2(job["pickup"][0], job["pickup"][1])
			var node3 := game_world.make_marker(COL_GOLD, String(job["name"]))
			node3.position = Vector3(jp.x, game_world.ground_height(jp.x, jp.y), jp.y)
			add_child(node3)
			marker_nodes.append({"node": node3, "pos": node3.position, "kind": "job", "id": String(job["id"])})
	for gw in Data.GETAWAYS:
		if Settings.xp_level >= int(gw["lvl"]):
			var gp: Vector2 = Vector2(game_world.garage_pos.x + 40.0, game_world.garage_pos.z)
			var node4 := game_world.make_marker(Color(1.0, 0.4, 0.4), String(gw["name"]))
			node4.position = Vector3(gp.x, 0, gp.y)
			add_child(node4)
			marker_nodes.append({"node": node4, "pos": node4.position, "kind": "getaway", "id": String(gw["id"])})

func start_mission(id: String, kind: String) -> void:
	ui.open("game")
	if id.begins_with("story_"):
		var idx := int(id.substr(6))
		var ch := Data.story_chapter(idx)
		if ch.is_empty():
			return
		pending_mission = Vector2(idx, 0)
		ui.show_dialog(ch["intro"], "")
		state = "dialog"
		return
	if kind == "race":
		_start_race(id, false)
	elif kind == "job":
		_start_job(id)
	elif kind == "getaway":
		_start_getaway(id)

func on_dialog_done() -> void:
	if not queued_marker.is_empty():
		var q: Dictionary = queued_marker
		queued_marker = {}
		if q["kind"] == "race":
			_start_race(String(q["id"]), false)
		elif q["kind"] == "job":
			_start_job(String(q["id"]))
		else:
			_start_getaway(String(q["id"]))
		return
	if pending_mission.x == -2:
		pending_mission = Vector2(-1, -1)
		state = "driving"
		return
	if pending_mission.x >= 0:
		var idx := int(pending_mission.x)
		pending_mission = Vector2(-1, -1)
		var ch := Data.story_chapter(idx)
		if ch.is_empty():
			state = "driving"
			return
		var ref := String(ch["ref"])
		if ch["type"] == "race":
			_start_race(ref, true)
		elif ch["type"] == "job":
			_start_job(ref)
		else:
			_start_getaway(ref)
		return
	state = "driving"

func _rival_car_for(lvl: int) -> String:
	if lvl <= 3:
		return "tuner1"
	elif lvl <= 5:
		return "muscle1"
	elif lvl <= 7:
		return "muscle2"
	elif lvl <= 9:
		return "sports2"
	elif lvl <= 11:
		return "super1"
	return "super2"

func _start_race(race_id: String, story: bool) -> void:
	var race := Data.mission_by_id(race_id)
	if race.is_empty():
		return
	mission = {"def": race, "phase": "countdown", "cp": 0, "laps": int(race["laps"]), "story": story, "time": -1.0}
	mission_kind = "race"
	mission_id = race_id
	var route := game_world.route_positions(race["route"])
	var seq := PackedVector3Array()
	for lap in range(mission["laps"]):
		for p in route:
			seq.append(p)
	mission["seq"] = seq
	mission["countdown"] = 3.5
	var start := route[0]
	var dir := (route[1] - route[0]).normalized()
	player.position = Vector3(start.x, game_world.ground_height(start.x, start.z), start.z) - dir * 6.0
	player.yaw = atan2(dir.x, dir.z)
	player.vel = Vector3.ZERO
	player.repair()
	for r in rivals:
		r.queue_free()
	rivals.clear()
	var rival_specs := [_rival_car_for(int(race["lvl"])), _rival_car_for(int(race["lvl"])), _rival_car_for(int(race["lvl"]))]
	var rival_base := float(player.stats["top"]) * (0.86 + float(race["lvl"]) * 0.012)
	for i in range(3):
		var rival := AICar.new()
		add_child(rival)
		rival.setup(game_world, AICar.Kind.RIVAL, rival_specs[i], {})
		rival.base_speed = rival_base * (1.0 + 0.03 * float(i))
		rival.position = player.position + dir * (-4.0 - 4.0 * float(i)) + Vector3(3.5 * (1.0 if i % 2 == 0 else -1.0), 0, 0)
		rival.yaw = player.yaw
		rival.set_route(seq, rival.base_speed)
		rivals.append(rival)
	_place_checkpoints()
	for m in marker_nodes:
		m["node"].visible = false
	state = "driving"
	ui.open("game")
	ui.toast(String(race["name"]), COL_ACCENT2)

func _start_job(job_id: String) -> void:
	var job := Data.mission_by_id(job_id)
	if job.is_empty():
		return
	mission = {"def": job, "phase": "pickup", "time": float(job["time"]), "story": false}
	mission_kind = "job"
	mission_id = job_id
	var pp := Vector2(job["pickup"][0], job["pickup"][1])
	mission["pickup_pos"] = Vector3(pp.x, game_world.ground_height(pp.x, pp.y), pp.y)
	var dp := Vector2(job["drop"][0], job["drop"][1])
	mission["drop_pos"] = Vector3(dp.x, game_world.ground_height(dp.x, dp.y), dp.y)
	_place_checkpoints()
	for m in marker_nodes:
		m["node"].visible = false
	state = "driving"
	ui.open("game")
	ui.toast(String(job["name"]) + " - " + String(job["blurb"]), COL_GOLD)

func _start_getaway(get_id: String) -> void:
	var gw := Data.mission_by_id(get_id)
	if gw.is_empty():
		return
	mission = {"def": gw, "phase": "run", "time": float(gw["time"]), "story": false}
	mission_kind = "getaway"
	mission_id = get_id
	wanted = int(gw["heat"])
	wanted_cool = 0.0
	for m in marker_nodes:
		m["node"].visible = false
	state = "driving"
	ui.open("game")
	ui.toast(String(gw["name"]) + " - " + String(gw["blurb"]), Color(1.0, 0.4, 0.4))

func _place_checkpoints() -> void:
	if checkpoint_node:
		checkpoint_node.queue_free()
		checkpoint_node = null
	if next_checkpoint_node:
		next_checkpoint_node.queue_free()
		next_checkpoint_node = null
	if mission_kind == "race":
		var seq: PackedVector3Array = mission["seq"]
		var cp: int = mission["cp"]
		checkpoint_node = game_world.make_checkpoint(COL_ACCENT2)
		checkpoint_node.position = seq[cp % seq.size()]
		add_child(checkpoint_node)
		if cp + 1 < seq.size() + 1:
			next_checkpoint_node = game_world.make_checkpoint(Color(0.5, 0.5, 0.6))
			next_checkpoint_node.position = seq[(cp + 1) % seq.size()]
			add_child(next_checkpoint_node)
	elif mission_kind == "job":
		var target: Vector3 = mission["pickup_pos"] if mission["phase"] == "pickup" else mission["drop_pos"]
		checkpoint_node = game_world.make_checkpoint(COL_GOLD)
		checkpoint_node.position = target
		add_child(checkpoint_node)

func _clear_mission() -> void:
	if checkpoint_node:
		checkpoint_node.queue_free()
		checkpoint_node = null
	if next_checkpoint_node:
		next_checkpoint_node.queue_free()
		next_checkpoint_node = null
	for r in rivals:
		r.queue_free()
	rivals.clear()
	mission = {}
	mission_kind = ""
	mission_id = ""
	if state == "driving":
		_spawn_mission_markers()
		for m in marker_nodes:
			m["node"].visible = true

func _update_mission(delta: float) -> void:
	if mission.is_empty():
		return
	var def: Dictionary = mission["def"]
	if mission_kind == "race":
		if mission["phase"] == "countdown":
			mission["countdown"] = float(mission["countdown"]) - delta
			player.throttle_in = 0.0
			player.brake_in = 1.0
			if float(mission["countdown"]) <= 0.0:
				mission["phase"] = "run"
			return
		var seq: PackedVector3Array = mission["seq"]
		var cp: int = mission["cp"]
		var target := seq[cp % seq.size()]
		var d := Vector2(player.position.x, player.position.z).distance_to(Vector2(target.x, target.z))
		if d < 11.0:
			mission["cp"] = cp + 1
			Audio.play_checkpoint()
			if mission["cp"] >= seq.size():
				_finish_race()
				return
			_place_checkpoints()
		for r in rivals:
			if r.kind == AICar.Kind.RIVAL and not r.finished:
				var rp := r.progress()
				var pp := float(mission["cp"]) + clampf(1.0 - d / 80.0, 0.0, 0.9)
				r.rubber = clampf(1.0 + (pp - rp) * 0.05, 0.8, 1.25)
	elif mission_kind == "job":
		if mission["phase"] == "pickup":
			var d2 := Vector2(player.position.x, player.position.z).distance_to(Vector2(mission["pickup_pos"].x, mission["pickup_pos"].z))
			if d2 < 9.0 and player.speed() < 14.0:
				mission["phase"] = "deliver"
				Audio.play_checkpoint()
				ui.toast("PACKAGE SECURED - GO!", COL_GOLD)
				_place_checkpoints()
		else:
			mission["time"] = float(mission["time"]) - delta
			var d3 := Vector2(player.position.x, player.position.z).distance_to(Vector2(mission["drop_pos"].x, mission["drop_pos"].z))
			if d3 < 9.0 and player.speed() < 14.0:
				_mission_success()
				return
			if float(mission["time"]) <= 0.0:
				_mission_fail("OUT OF TIME")
				return
	elif mission_kind == "getaway":
		mission["time"] = float(mission["time"]) - delta
		if wanted == 0:
			_mission_success()
			return
		if float(mission["time"]) <= 0.0:
			_mission_fail("THE HEAT NEVER DROPPED")
			return

func _finish_race() -> void:
	var placement := 1
	for r in rivals:
		if r.finished:
			placement += 1
	var def: Dictionary = mission["def"]
	var won := placement == 1
	var reward := int(def["reward"]) if won else int(def["reward"]) / 2
	var xp := int(def["xp"]) if won else int(def["xp"]) / 2
	_finish_mission_common(won, [
		["PLACEMENT: %d%s" % [placement, "ST" if placement == 1 else ("ND" if placement == 2 else "RD")], COL_TEXT],
		["REWARD: $%d  +  %d XP" % [reward, xp], COL_GOOD],
	], reward, xp)

func _mission_success() -> void:
	var def: Dictionary = mission["def"]
	_finish_mission_common(true, [
		["REWARD: $%d  +  %d XP" % [int(def["reward"]), int(def["xp"])], COL_GOOD],
	], int(def["reward"]), int(def["xp"]))

func _mission_fail(reason: String) -> void:
	_finish_mission_common(false, [
		["REASON: " + reason, COL_BAD],
		["NO REWARD", COL_DIM],
	], 0, 0)

func _finish_mission_common(won: bool, lines: Array, money: int, xp: int) -> void:
	var was_story := bool(mission.get("story", false))
	var chapter := int(Settings.save_data["story_chapter"])
	if won:
		Settings.add_money(money)
		var leveled := Settings.add_xp(xp)
		Settings.mark_done(mission_id)
		Settings.save_game()
		if leveled:
			ui.toast("LEVEL UP! NOW LEVEL %d" % Settings.xp_level, COL_GOLD)
	else:
		Settings.add_xp(int(xp * 0.2))
	var extra := ""
	var ch := Data.story_chapter(chapter)
	if was_story and won and not ch.is_empty():
		Settings.save_data["story_chapter"] = chapter + 1
		for unlock in ch["unlock"]:
			if not Settings.is_district_unlocked(String(unlock)):
				Settings.unlock_district(String(unlock))
				extra += "DISTRICT UNLOCKED: " + String(Data.DISTRICTS[String(unlock)]["name"]) + "\n"
		Settings.save_game()
		var ch_def: Dictionary = ch
		Settings.add_money(int(ch_def["reward"]))
		Settings.add_xp(int(ch_def["xp"]))
		lines.append(["STORY REWARD: $%d  +  %d XP" % [int(ch_def["reward"]), int(ch_def["xp"])], COL_GOLD])
		_clear_mission()
		ui.show_results({"won": true, "lines": lines, "extra": extra, "can_retry": false})
		pending_mission = Vector2(chapter, 1)
		Audio.play_cash()
		return
	_clear_mission()
	Audio.play_cash() if won else Audio.play_fail()
	ui.show_results({"won": won, "lines": lines, "extra": extra, "can_retry": not was_story})
	state = "results"

func on_results_closed() -> void:
	if pending_mission.x >= 0 and pending_mission.y == 1:
		var idx := int(pending_mission.x)
		pending_mission = Vector2(-1, -1)
		var ch := Data.story_chapter(idx)
		if not ch.is_empty():
			ui.show_dialog(ch["outro"], "")
			return
	if player.wrecked:
		player.repair()
	state = "driving"
	ui.open("game")
	_spawn_mission_markers()

func restart_mission() -> void:
	var id := mission_id
	var kind := mission_kind
	_clear_mission()
	mission = {}
	if kind == "race":
		_start_race(id, false)
	elif kind == "job":
		_start_job(id)
	elif kind == "getaway":
		_start_getaway(id)
	else:
		state = "driving"
		ui.open("game")

func do_fast_travel(pos: Vector3) -> void:
	if mission_kind != "" or wanted > 0:
		ui.toast("CAN'T FAST TRAVEL NOW", COL_BAD)
		return
	ui.start_fade()
	var spot := game_world.road_snap(Vector2(pos.x, pos.z))
	player.position = Vector3(spot["pos"].x, game_world.ground_height(spot["pos"].x, spot["pos"].y), spot["pos"].y)
	player.vel = Vector3.ZERO
	player.yaw += PI
	_spawn_traffic_near(Vector2(player.position.x, player.position.z))
	ui.toast("TRAVELED TO " + String(Data.DISTRICTS[Data.district_at(player.position.x, player.position.z)]["name"]), COL_ACCENT2)
	ui.open("game")
	state = "driving"

func toggle_pause() -> void:
	if state == "driving":
		state = "paused"
		ui.open("paused")
	elif state == "paused":
		state = "driving"
		ui.open("game")
	elif state in ["garage", "settings", "missions", "map"]:
		state = "driving" if free_roam_started else "menu"
		ui.open("game" if free_roam_started else "main")

func quit_to_menu() -> void:
	_clear_mission()
	wanted = 0
	for cop in police_pool:
		cop.visible = false
		cop.set_physics_process(false)
	for car in traffic:
		car.visible = false
		cop_set(car, false)
	Settings.save_game()
	state = "menu"
	ui.start_fade()
	if menu_car_visual != null:
		menu_car_visual.visible = true
	ui.open("main")

func cop_set(car: AICar, active: bool) -> void:
	car.visible = active
	car.set_physics_process(active)

func repair_player() -> void:
	var cost := repair_cost()
	if Settings.money() >= cost:
		Settings.add_money(-cost)
		player.repair()
		ui.toast("CAR REPAIRED FOR $%d" % cost, COL_GOOD)
	else:
		ui.toast("NOT ENOUGH MONEY", COL_BAD)
	ui.root.queue_redraw()

func repair_cost() -> int:
	return 200 + int(player.damage * 800.0) if player != null else 200

func buy_car(idx: int) -> void:
	var cars := Data.buyable_cars()
	if idx < 0 or idx >= cars.size():
		return
	var car: Dictionary = cars[idx]
	if Settings.buy_car(String(car["id"]), int(car["price"])):
		Audio.play_cash()
		ui.toast("BOUGHT " + String(car["name"]), COL_GOOD)
		_select_car_idx(idx)
	else:
		ui.toast("CAN'T BUY THAT", COL_BAD)

func select_car(idx: int) -> void:
	_select_car_idx(idx)

func _select_car_idx(idx: int) -> void:
	var cars := Data.buyable_cars()
	if idx < 0 or idx >= cars.size():
		return
	var car: Dictionary = cars[idx]
	Settings.save_data["current_car"] = String(car["id"])
	Settings.save_game()
	_rebuild_player_car()
	Audio.ui_toggle()
	refresh_preview()

func buy_upgrade(cat: String) -> void:
	var car_id := Settings.current_car_id()
	var owned := Settings.get_owned(car_id)
	var up: Dictionary = owned.get("upgrades", {})
	var lvl := int(up.get(cat, 0))
	if lvl >= int(Data.UPGRADES[cat]["levels"]):
		return
	var cost := Data.upgrade_cost(cat, lvl)
	if Settings.money() < cost:
		ui.toast("NOT ENOUGH MONEY", COL_BAD)
		return
	Settings.add_money(-cost)
	up[cat] = lvl + 1
	owned["upgrades"] = up
	Settings.save_game()
	_rebuild_player_car()
	Audio.play_cash()
	ui.toast(String(Data.UPGRADES[cat]["name"]) + " UPGRADED", COL_GOOD)
	refresh_preview()

func buy_appearance(what: String, value: int) -> void:
	var car_id := Settings.current_car_id()
	var owned := Settings.get_owned(car_id)
	var catalog := {"paint": Data.PAINTS, "rims": Data.RIMS, "spoiler": Data.SPOILERS, "underglow": Data.UNDERGLOW, "tint": null}
	var price := 0
	if what in ["paint", "rims", "spoiler", "underglow"]:
		price = int(catalog[what][value]["price"])
	if Settings.money() < price:
		ui.toast("NOT ENOUGH MONEY", COL_BAD)
		return
	if price > 0:
		Settings.add_money(-price)
	owned[what] = value
	Settings.save_game()
	_rebuild_player_car()
	Audio.ui_toggle()
	refresh_preview()

func refresh_preview() -> void:
	var car_id := Settings.current_car_id()
	if ui.mode != "garage":
		return
	if preview_car_visual != null and preview_car_id == car_id:
		return
	if preview_car_visual:
		preview_car_visual.queue_free()
	preview_car_id = car_id
	preview_car_visual = CarFactory.build_car(Data.get_car(car_id), Settings.get_owned(car_id), false)
	preview_car_visual.position = showroom_pos + Vector3(0, 0.15, 0)
	add_child(preview_car_visual)

func on_player_crashed(impact: float) -> void:
	cam_shake = minf(cam_shake + impact * 0.03, 1.2)
	Audio.play_crash(impact * 0.1)

func on_big_air(air_time: float) -> void:
	ui.toast("BIG AIR  %.1fs" % air_time, COL_ACCENT2)
	Settings.set_record("longest_air", air_time)
	if air_time > 2.0:
		Settings.add_money(Data.STUNT_REWARD)
		Settings.add_xp(20)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			toggle_pause()
		elif event.keycode == KEY_M and state == "driving":
			state = "map"
			ui.open("map")
		elif event.keycode == KEY_R and player != null and player.wrecked:
			recover_player()

func recover_player() -> void:
	var spot := game_world.road_snap(Vector2(player.position.x, player.position.z))
	player.position = Vector3(spot["pos"].x, game_world.ground_height(spot["pos"].x, spot["pos"].y) + 0.5, spot["pos"].y)
	player.vel = Vector3.ZERO
	player.repair()
	player.yaw += PI

func _collect_input() -> void:
	if player == null:
		return
	if mission_kind == "race" and mission.get("phase") == "countdown":
		return
	var cm := int(Settings.opts.get("control_mode", 0))
	var steer := 0.0
	var throttle := 0.0
	var brake := 0.0
	var hand := false
	var nitro := false
	if cm == 2 or cm == 0:
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			steer -= 1.0
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			steer += 1.0
		if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
			throttle = 1.0
		if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
			brake = 1.0
		hand = Input.is_key_pressed(KEY_SPACE)
		nitro = Input.is_key_pressed(KEY_SHIFT)
	if cm == 0 or cm == 1:
		if cm == 0:
			steer = clampf(steer + float(ui.touch_state["steer"]), -1.0, 1.0)
			throttle = maxf(throttle, float(ui.touch_state["throttle"]))
			brake = maxf(brake, float(ui.touch_state["brake"]))
			hand = hand or bool(ui.touch_state["handbrake"])
			nitro = nitro or bool(ui.touch_state["nitro"])
		else:
			var raw := Input.get_accelerometer()
			if raw.length() > 0.1:
				var ax := raw.x
				var orient := DisplayServer.screen_get_orientation()
				if orient == DisplayServer.SCREEN_REVERSE_LANDSCAPE:
					ax = -raw.x
				elif orient == DisplayServer.SCREEN_PORTRAIT or orient == DisplayServer.SCREEN_REVERSE_PORTRAIT:
					ax = raw.y
				var sens := float(Settings.opts.get("tilt_sensitivity", 1.0))
				steer = clampf(ax * sens * 2.2, -1.0, 1.0)
			throttle = maxf(throttle, float(ui.touch_state["throttle"]))
			brake = maxf(brake, float(ui.touch_state["brake"]))
			hand = hand or bool(ui.touch_state["handbrake"])
			nitro = nitro or bool(ui.touch_state["nitro"])
	player.steer_in = steer
	player.throttle_in = throttle
	player.brake_in = brake
	player.handbrake_in = hand
	player.nitro_in = nitro

func _physics_process(delta: float) -> void:
	if state == "menu":
		if ui.mode == "garage":
			preview_orbit_t += delta * 0.4
			refresh_preview()
			var pc := showroom_pos + Vector3(cos(preview_orbit_t) * 7.5, 2.4, sin(preview_orbit_t) * 7.5)
			camera.position = camera.position.lerp(pc, clampf(delta * 5.0, 0.0, 1.0))
			camera.look_at(showroom_pos + Vector3(0, 0.9, 0))
			time_24 = fmod(time_24 + delta * 0.05, 24.0)
			_update_night(delta)
			return
		menu_orbit_t += delta * 0.05
		time_24 = 17.55
		_update_night(delta)
		var radius := 9.5 + sin(menu_orbit_t * 0.7) * 2.0
		var eye := menu_car_pos + Vector3(cos(menu_orbit_t) * radius, 2.1 + sin(menu_orbit_t * 0.45) * 0.5, sin(menu_orbit_t) * radius)
		camera.position = camera.position.lerp(eye, clampf(delta * 2.5, 0.0, 1.0))
		camera.look_at(menu_car_pos + Vector3(0, 0.8, 0))
		return
	if state == "garage":
		preview_orbit_t += delta * 0.4
		refresh_preview()
		var pc := showroom_pos + Vector3(cos(preview_orbit_t) * 7.5, 2.4, sin(preview_orbit_t) * 7.5)
		camera.position = camera.position.lerp(pc, clampf(delta * 5.0, 0.0, 1.0))
		camera.look_at(showroom_pos + Vector3(0, 0.9, 0))
		return
	if player == null:
		return
	if state == "driving":
		_collect_input()
		_update_day_night(delta)
		_update_weather(delta)
		_update_traffic(delta)
		_update_police(delta)
		_resolve_car_collisions()
		_update_mission(delta)
		_update_stunts(delta)
		_update_markers(delta)
		_update_wrecked(delta)
	elif state == "paused" or state == "results":
		player.throttle_in = 0.0
		player.brake_in = 0.0
		player.steer_in = 0.0
	_update_camera(delta)
	_update_audio()
	_update_hud()

func _update_night(delta: float) -> void:
	var day_angle := (time_24 - 6.0) / 12.0 * PI
	var target_night := clampf(1.0 - sin(day_angle) * 2.2, 0.0, 1.0)
	night = lerpf(night, target_night, delta)
	game_world.update_sun(time_24, night)
	game_world.update_night(night, wet)
	if player != null and player.visual.get_child_count() > 0:
		CarFactory.set_night_lights(player.visual.get_child(0), night)
	if menu_car_visual != null and menu_car_visual.visible and menu_car_visual.get_child_count() > 0:
		CarFactory.set_night_lights(menu_car_visual.get_child(0), night)

func _update_day_night(delta: float) -> void:
	var speed_mult := float(Settings.opts.get("time_speed", 1.0))
	time_24 = fmod(time_24 + delta * speed_mult * 24.0 / 720.0, 24.0)
	_update_night(delta)
	light_refresh += delta
	if light_refresh > 0.5:
		light_refresh = 0.0
		for car in traffic:
			if car.visual.get_child_count() > 0:
				CarFactory.set_night_lights(car.visual.get_child(0), night)
		for cop in police_pool:
			if cop.visible and cop.visual.get_child_count() > 0:
				CarFactory.set_night_lights(cop.visual.get_child(0), night)

func _update_weather(delta: float) -> void:
	weather_timer -= delta
	if weather_timer <= 0.0:
		weather_timer = randf_range(70.0, 150.0)
		var roll := randf()
		var district := Data.district_at(player.position.x, player.position.z)
		if roll < 0.5:
			weather = "clear"
		elif roll < 0.72:
			weather = "rain"
		elif roll < 0.87:
			weather = "fog"
		else:
			weather = "sandstorm" if district == "desert" else "rain"
		if weather != "clear":
			ui.toast({"rain": "RAIN ROLLING IN", "fog": "FOG CLOSING IN", "sandstorm": "SANDSTORM!"}[weather], COL_ACCENT2)
	var wet_target := 1.0 if weather == "rain" else 0.0
	wet = lerpf(wet, wet_target, delta * 0.3)
	player.set_meta("wet", wet)
	var fog_target := 0.0012
	if weather == "fog":
		fog_target = 0.02
	elif weather == "rain":
		fog_target = 0.004
	elif weather == "sandstorm":
		fog_target = 0.03
	fog_now = lerpf(fog_now, fog_target, delta * 0.4)
	game_world.set_fog(fog_now)
	rain_particles.emitting = weather == "rain" and bool(Settings.opts.get("graphics_effects", true))
	rain_particles.position = player.position + Vector3(0, 10, 0)
	Audio.set_rain(0.8 if weather == "rain" else 0.0)
	if player.visual.get_child_count() > 0:
		CarFactory.set_night_lights(player.visual.get_child(0), maxf(night, 0.7 if weather != "clear" else 0.0))

func _update_traffic(delta: float) -> void:
	var target := traffic_target()
	while traffic.size() > target:
		var extra: AICar = traffic.pop_back()
		extra.queue_free()
	if player.position.length() < 1.0:
		return
	for car in traffic:
		if not car.visible:
			car.visible = true
			car.set_physics_process(true)
		var flat_dist := Vector2(car.position.x, car.position.z).distance_to(Vector2(player.position.x, player.position.z))
		if flat_dist > 480.0 or (car.wrecked and car.wreck_timer > 10.0):
			_despawn_traffic_car(car)
			continue
	car_ahead_checks()
	if traffic.size() < target and randf() < 0.02:
		_spawn_traffic_near(Vector2(player.position.x, player.position.z))

func _despawn_traffic_car(car: AICar) -> void:
	var spot := game_world.spawn_on_road(Vector2(player.position.x, player.position.z), 150.0, 350.0)
	if car.wrecked:
		car.repair_ai()
	car.setup(game_world, AICar.Kind.TRAFFIC, Data.TRAFFIC_POOL[randi() % Data.TRAFFIC_POOL.size()], {})
	car.start_on_edge(spot["edge"], spot["t"], 1 if randf() < 0.5 else -1)

func car_ahead_checks() -> void:
	for car in traffic:
		car.blocked = 999.0
		var fwd := Vector3(sin(car.yaw), 0.0, cos(car.yaw))
		var to_player := player.position - car.position
		var dp := to_player.length()
		if dp < 24.0 and to_player.normalized().dot(fwd) > 0.75:
			car.blocked = minf(car.blocked, dp)
		for other in traffic:
			if other == car:
				continue
			var to_o := other.position - car.position
			var d := to_o.length()
			if d < 20.0 and to_o.normalized().dot(fwd) > 0.8:
				car.blocked = minf(car.blocked, d)
		for cop in police_pool:
			if not cop.visible:
				continue
			var to_c := cop.position - car.position
			var dc := to_c.length()
			if dc < 18.0 and to_c.normalized().dot(fwd) > 0.8:
				car.blocked = minf(car.blocked, dc)

func _update_police(delta: float) -> void:
	var heat_active := wanted > 0
	var active_cops := 0
	for cop in police_pool:
		if not cop.visible:
			continue
		if cop.wrecked and cop.wreck_timer > 6.0:
			cop_set(cop, false)
			continue
		if not heat_active and cop.position.distance_to(player.position) > 60.0:
			cop_set(cop, false)
			continue
		active_cops += 1
		cop.set_meta("player", player)
		cop.rubber = 1.0 + float(wanted) * 0.04
		var d := Vector2(cop.position.x, cop.position.z).distance_to(Vector2(player.position.x, player.position.z))
		if d > 380.0:
			var spot := game_world.spawn_on_road(Vector2(player.position.x, player.position.z), 90.0, 200.0)
			var e: Dictionary = game_world.edges[spot["edge"]]
			var dir := game_world.edge_dir(spot["edge"])
			cop.position = Vector3(spot["pos"].x, game_world.ground_height(spot["pos"].x, spot["pos"].y), spot["pos"].y)
			cop.yaw = atan2(dir.x, dir.y)
			cop.speed = 15.0
	if heat_active:
		var want := mini(1 + wanted, 6)
		cop_spawn_timer -= delta
		if active_cops < want and cop_spawn_timer <= 0.0:
			cop_spawn_timer = 2.5
			for cop in police_pool:
				if not cop.visible:
					var spot := game_world.spawn_on_road(Vector2(player.position.x, player.position.z), 90.0, 220.0)
					var spec := "police1" if wanted < 3 else "police2"
					cop.setup(game_world, AICar.Kind.POLICE, spec, {})
					cop.visible = true
					cop.set_physics_process(true)
					cop.position = Vector3(spot["pos"].x, game_world.ground_height(spot["pos"].x, spot["pos"].y), spot["pos"].y)
					var dir := game_world.edge_dir(spot["edge"])
					cop.yaw = atan2(dir.x, dir.y)
					cop.speed = 12.0
					break
		var nearest := 1e9
		for cop in police_pool:
			if cop.visible and not cop.wrecked:
				nearest = minf(nearest, cop.position.distance_to(player.position))
		if nearest > 140.0:
			wanted_cool += delta
			if wanted_cool > 6.0:
				wanted -= 1
				wanted_cool = 0.0
				if wanted <= 0:
					wanted = 0
					ui.toast("YOU LOST THE HEAT", COL_GOOD)
		else:
			wanted_cool = maxf(wanted_cool - delta * 2.0, 0.0)
	Audio.set_siren(0.0)
	if active_cops > 0:
		var siren_vol := 0.0
		for cop in police_pool:
			if cop.visible:
				siren_vol = maxf(siren_vol, clampf(1.0 - cop.position.distance_to(player.position) / 120.0, 0.0, 1.0))
		Audio.set_siren(siren_vol)

func add_heat(amount: float) -> void:
	var old := wanted
	wanted = clampi(wanted + int(ceilf(amount)), 0, 5)
	if wanted > old:
		ui.toast("WANTED LEVEL %d" % wanted, COL_BAD)

func _resolve_car_collisions() -> void:
	if player == null:
		return
	var all_cars: Array[AICar] = []
	for car in traffic:
		all_cars.append(car)
	for cop in police_pool:
		if cop.visible:
			all_cars.append(cop)
	for r in rivals:
		all_cars.append(r)
	for car in all_cars:
		var to_car := car.position - player.position
		to_car.y = 0.0
		var d := to_car.length()
		if d > 2.7 or d < 0.001:
			continue
		var n := to_car / d
		var overlap := 2.7 - d
		var rel_v := 0.0
		if car.is_traffic():
			var car_fwd := Vector3(sin(car.yaw), 0.0, cos(car.yaw))
			rel_v = (player.vel - car_fwd * car.speed).dot(n)
		else:
			var car_fwd2 := Vector3(sin(car.yaw), 0.0, cos(car.yaw))
			rel_v = (player.vel - car_fwd2 * car.speed).dot(n)
		player.position -= n * overlap * 0.45
		car.position += n * overlap * 0.55
		car.shove += n * maxf(rel_v, 2.0) * 0.6
		var impact := absf(rel_v)
		if impact > 3.0:
			player.vel -= n * rel_v * 0.65
			player._add_damage(impact * 0.006 / maxf(float(player.stats["tough"]), 0.5))
			car.take_hit(impact)
			Audio.play_crash(impact * 0.08)
			cam_shake = minf(cam_shake + impact * 0.02, 1.0)
			if car.is_traffic() and impact > 4.0:
				add_heat(0.5)
			if car.kind == AICar.Kind.POLICE and impact > 4.0:
				add_heat(0.2)

func _update_stunts(delta: float) -> void:
	if player == null:
		return
	var kmh := player.speed_kmh()
	if kmh > Settings.get_record("top_speed") + 1.0:
		Settings.set_record("top_speed", kmh)
		ui.toast("NEW TOP SPEED: %d KM/H  +$100" % int(kmh), COL_ACCENT2)
		Settings.add_money(100)
		Settings.add_xp(10)
	if player.airborne:
		ui.hud["air_time"] = player.air_time
	else:
		ui.hud["air_time"] = 0.0
	ui.hud["drift_active"] = player.drifting
	ui.hud["drift_score"] = int(player.drift_score)
	if player.drift_score > 3000.0:
		player.drift_score = 0.0
		Settings.add_money(150)
		Settings.add_xp(15)
		ui.toast("DRIFT MASTER +$150", COL_ACCENT)
	for zone in game_world.drift_zones:
		var d := Vector2(player.position.x, player.position.z).distance_to(zone["pos"])
		if d < float(zone["r"]) and player.drifting:
			zone["score"] = float(zone.get("score", 0.0)) + player.drift_score * 0.0 + 60.0 * delta
			ui.hud["stunt_text"] = "DRIFT ZONE  %d" % int(float(zone.get("score", 0.0)))
			ui.hud["stunt_time"] = 1.0
		elif d > float(zone["r"]) + 10.0:
			if float(zone.get("score", 0.0)) > 2000.0:
				Settings.add_money(Data.STUNT_REWARD)
				Settings.add_xp(25)
				ui.toast("DRIFT ZONE CLEARED  +$%d" % Data.STUNT_REWARD, COL_GOLD)
				Audio.play_cash()
			zone["score"] = 0.0
	if float(ui.hud["stunt_time"]) > 0.0:
		ui.hud["stunt_time"] = float(ui.hud["stunt_time"]) - delta

func _update_markers(delta: float) -> void:
	if mission_kind != "":
		return
	for m in marker_nodes:
		m["node"].rotate_y(delta * 1.5)
		var d := Vector2(player.position.x, player.position.z).distance_to(Vector2(m["pos"].x, m["pos"].z))
		if d < 7.0 and player.speed() < 8.0:
			var kind := String(m["kind"])
			if kind == "story":
				pending_mission = Vector2(-3, -3)
				ui.show_dialog([["Rex", "Got work for you. Check the MISSIONS menu, or start the next chapter right here."], ["Rex", "The city's full of markers now. Races pay blue, jobs pay gold, getaways pay red."]], "")
				state = "dialog"
			elif kind == "race":
				var race := Data.mission_by_id(String(m["id"]))
				queued_marker = {"kind": "race", "id": String(m["id"])}
				ui.show_dialog([[String(race["name"]), "%s  |  $%d  +  %d XP. First checkpoint is right ahead - go!" % [String(Data.DISTRICTS[race["district"]]["name"]), int(race["reward"]), int(race["xp"])]]], "")
				state = "dialog"
			elif kind == "job":
				var job := Data.mission_by_id(String(m["id"]))
				queued_marker = {"kind": "job", "id": String(m["id"])}
				ui.show_dialog([[String(job["name"]), String(job["blurb"])]], "")
				state = "dialog"
			elif kind == "getaway":
				var gw := Data.mission_by_id(String(m["id"]))
				queued_marker = {"kind": "getaway", "id": String(m["id"])}
				ui.show_dialog([[String(gw["name"]), String(gw["blurb"])]], "")
				state = "dialog"
			return

func _update_wrecked(delta: float) -> void:
	if player.wrecked:
		player.throttle_in = 0.0
		recover_timer += delta
		if recover_timer > 3.0:
			recover_timer = 0.0
			if mission_kind != "":
				_mission_fail("YOUR CAR WAS WRECKED")
			else:
				var cost := 300
				if Settings.money() >= cost:
					Settings.add_money(-cost)
					ui.toast("TOW TRUCK: -$%d" % cost, COL_BAD)
				recover_player()
	else:
		recover_timer = 0.0

var recover_timer := 0.0

func _update_camera(delta: float) -> void:
	var fwd := Vector3(sin(player.yaw), 0.0, cos(player.yaw))
	var speed_norm := clampf(player.speed() / 60.0, 0.0, 1.0)
	var dist_mult := float(Settings.opts.get("camera_distance", 1.0))
	var dist := (6.0 + speed_norm * 3.5) * dist_mult
	var height := 2.6 + speed_norm * 0.8
	var target_pos := player.position - fwd * dist + Vector3(0, height, 0)
	var gh := game_world.ground_height(target_pos.x, target_pos.z) + 1.0
	target_pos.y = maxf(target_pos.y, gh)
	cam_shake = maxf(cam_shake - delta * 2.0, 0.0)
	var shake_off := Vector3.ZERO
	if cam_shake > 0.01:
		shake_off = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * cam_shake * float(Settings.opts.get("camera_shake", 1.0)) * 0.35
	var lerp_f := clampf(delta * (6.0 + speed_norm * 6.0), 0.0, 1.0)
	camera.position = camera.position.lerp(target_pos, lerp_f) + shake_off
	camera.look_at(player.position + fwd * 5.0 + Vector3(0, 1.4, 0))
	camera.fov = lerpf(camera.fov, 72.0 + speed_norm * 18.0 + (8.0 if player.nitro_active else 0.0), clampf(delta * 4.0, 0.0, 1.0))

func _update_audio() -> void:
	if player == null:
		return
	var gr := player.gear_and_rpm()
	var rpm := float(gr["rpm"])
	Audio.set_engine(rpm, clampf(player.throttle_in * 0.7 + 0.3, 0.0, 1.0), true)
	Audio.set_skid(1.0 if player.drifting else (0.6 if player.handbrake_in and player.speed() > 6.0 else 0.0))
	Audio.set_wind(clampf(player.speed() / 70.0, 0.0, 1.0))

func _update_hud() -> void:
	var h: Dictionary = ui.hud
	var gr := player.gear_and_rpm()
	h["speed"] = player.speed()
	h["top"] = float(player.stats["top"])
	h["gear"] = gr["gear"]
	h["rpm"] = gr["rpm"]
	h["nitro"] = player.nitro_amount
	h["nitro_max"] = 1.0 if int(player.stats.get("nitrous", 0)) > 0 else 0.0
	h["damage"] = player.damage
	h["wanted"] = wanted
	h["money"] = Settings.money()
	h["level"] = Settings.xp_level
	h["xp_into"] = Settings.xp_into_level
	h["xp_need"] = Settings.xp_needed
	h["clock"] = time_24
	h["player_pos"] = Vector2(player.position.x, player.position.z)
	h["player_yaw"] = player.yaw
	h["car_name"] = String(Data.get_car(Settings.current_car_id())["name"])
	h["touch"] = int(Settings.opts.get("control_mode", 0)) == 0
	h["night"] = night
	h["radio"] = Audio.radio_title()
	h["stunt_time"] = float(h["stunt_time"])
	var blips: Array = []
	if mission_kind == "race" and not mission.is_empty():
		var seq: PackedVector3Array = mission["seq"]
		var cp: int = mission["cp"]
		var target := seq[cp % seq.size()]
		h["mission_title"] = String(mission["def"]["name"])
		h["mission_obj"] = "CHECKPOINT %d / %d" % [cp + 1, seq.size()]
		h["mission_time"] = -1.0
		blips.append({"pos": Vector2(target.x, target.z), "color": COL_ACCENT2})
		for r in rivals:
			blips.append({"pos": Vector2(r.position.x, r.position.z), "color": COL_BAD})
	elif mission_kind == "job" and not mission.is_empty():
		var target2: Vector3 = mission["pickup_pos"] if mission["phase"] == "pickup" else mission["drop_pos"]
		h["mission_title"] = String(mission["def"]["name"])
		h["mission_obj"] = "GRAB THE PACKAGE" if mission["phase"] == "pickup" else "DELIVER IT"
		h["mission_time"] = float(mission["time"]) if mission["phase"] == "deliver" else -1.0
		blips.append({"pos": Vector2(target2.x, target2.z), "color": COL_GOLD})
	elif mission_kind == "getaway" and not mission.is_empty():
		h["mission_title"] = String(mission["def"]["name"])
		h["mission_obj"] = "LOSE THE COPS"
		h["mission_time"] = float(mission["time"])
	else:
		h["mission_title"] = ""
		h["mission_obj"] = ""
		h["mission_time"] = -1.0
	for cop in police_pool:
		if cop.visible and not cop.wrecked:
			blips.append({"pos": Vector2(cop.position.x, cop.position.z), "color": Color(1.0, 0.2, 0.2)})
	h["blips"] = blips
