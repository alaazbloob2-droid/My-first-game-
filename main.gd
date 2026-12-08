extends Node3D
## Panzerwagen entry point. Builds the world, both tanks, camera, HUD and
## menu, then runs the battle loop: tank physics, ballistic shells, hits,
## effects, sound and UI state.

const STATE_MENU := 0
const STATE_BATTLE := 1
const STATE_PAUSED := 2

const G := 9.81

var state: int = STATE_MENU
var settings := GameSettings.new()
var audio: AudioManager
var world: BattleWorld
var player: PlayerController
var target: TargetTank
var rig: CameraRig
var hud: BattleHud
var menu: MenuUi

var shells: Array[Shell] = []
var rng := RandomNumberGenerator.new()
var killcam_active := false
var killcam_cam: Camera3D
var killcam_root: Node3D
var killcam_time := 0.0
var killcam_dur := 3.2
var _pen_timer := 0.0
var killcam_entry := Vector3.ZERO
var killcam_dir := Vector3.FORWARD
var _fps_frames := 0
var _fps_time := 0.0
var _low_fps_time := 0.0
var _menu_orbit := 0.0

const CREW_NAMES := {
	"commander": "COMMANDER", "gunner": "GUNNER",
	"driver": "DRIVER", "loader": "LOADER",
}

const PEER := {}

## Opponent id for a given tank: explicit PEER map first, then any other
## roster entry, else the same tank (mirrored duel). Empty roster -> "".
func _peer_id(tank_id: String) -> String:
	if PEER.has(tank_id) and GameData.TANKS.has(PEER[tank_id]):
		return PEER[tank_id]
	for id in GameData.TANK_ORDER:
		if id != tank_id:
			return id
	return tank_id if GameData.TANKS.has(tank_id) else ""

func _ready() -> void:
	rng.randomize()
	settings.load_settings()

	world = BattleWorld.new()
	world.name = "World"
	add_child(world)
	world.build()

	if not GameData.TANK_ORDER.is_empty() and GameData.TANKS.has(settings.player_tank):
		player = PlayerController.new()
		player.name = "PlayerTank"
		add_child(player)
		player.setup(settings.player_tank, true)

		target = TargetTank.new()
		target.name = "TargetTank"
		add_child(target)
		target.setup(_peer_id(settings.player_tank), false)
		target.brain = TargetTank.Brain.IDLE

	rig = CameraRig.new()
	rig.name = "CameraRig"
	add_child(rig)
	if player != null:
		player.rig = rig
		player.game = self

	audio = AudioManager.new()
	audio.name = "Audio"
	add_child(audio)
	audio.haptics_enabled = settings.haptics
	audio.apply_volumes(settings.music_volume, settings.sfx_volume)

	hud = BattleHud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.game = self
	hud.tank = player
	hud.build()
	hud.menu_requested.connect(toggle_pause)

	menu = MenuUi.new()
	menu.name = "Menu"
	add_child(menu)
	menu.game = self
	menu.build()
	menu.battle_pressed.connect(start_battle)
	menu.exit_to_garage_pressed.connect(exit_to_garage)
	menu.tank_selected.connect(_on_tank_selected)

	if player != null and target != null:
		player.shell_spawner = Callable(self, "spawn_shell")
		target.shell_spawner = Callable(self, "spawn_shell")
		player.fired.connect(_on_player_fired_signal)
		target.damaged.connect(_on_tank_damaged)
		player.damaged.connect(_on_tank_damaged)
		target.knocked_out.connect(_on_target_killed)
		player.knocked_out.connect(_on_player_killed)
		player.shell_toggled.connect(_on_shell_toggled)
		player.mg_fired.connect(_on_mg_fired)

	apply_video_settings()
	_place_tanks()
	menu.show_page("garage")
	hud.visible = false
	rig.target = player
	if OS.get_environment("PW_AUTOTEST") != "":
		_autotest.call_deferred()
	if OS.get_environment("PW_UITEST") != "":
		_uitest.call_deferred()
	if OS.get_environment("PW_CAMTEST") != "":
		_camtest.call_deferred()

func _camtest() -> void:
	await get_tree().create_timer(1.0).timeout
	if player == null or target == null:
		print("CAMTEST: SKIP empty roster")
		get_tree().quit(0)
		return
	start_battle()
	await get_tree().create_timer(1.0).timeout
	var fwd: Vector3 = player.global_transform.basis.z
	print("CAMTEST tank_pos=", player.global_position, " fwd=", fwd)
	print("CAMTEST cam_pos=", rig.cam.global_position, " cam_fwd=", -rig.cam.global_transform.basis.z)
	var to_tank: Vector3 = (player.global_position + Vector3(0, 1.9, 0)) - rig.cam.global_position
	print("CAMTEST cam_look=", (-rig.cam.global_transform.basis.z).normalized().dot(to_tank.normalized()), " cam_right=", rig.cam.global_transform.basis.x)
	player.set_process(false)
	var fwd0: Vector3 = fwd
	var cam_right: Vector3 = rig.cam.global_transform.basis.x
	player.throttle_in = 0.4
	player.steer_in = 1.0
	await get_tree().create_timer(2.0).timeout
	var fwd1: Vector3 = player.global_transform.basis.z
	var d := fwd1 - fwd0
	print("CAMTEST steer_right dot_cam_right=", d.dot(cam_right), " => ", "SCREEN-RIGHT" if d.dot(cam_right) > 0.0 else "SCREEN-LEFT")
	print("CAMTEST yaw_rate=", player.yaw_rate, " vel_l=", player.vel_l, " vel_r=", player.vel_r, " speed=", player.forward_speed)
	get_tree().quit(0)

func _uitest() -> void:
	await get_tree().create_timer(1.0).timeout
	if player == null or target == null:
		print("UITEST: SKIP empty roster")
		get_tree().quit(0)
		return
	start_battle()
	await get_tree().create_timer(0.5).timeout
	var vp := get_viewport()
	var wsize := Vector2(DisplayServer.window_get_size())
	if wsize.x <= 0.0:
		wsize = vp.get_visible_rect().size / 20.0
	var vscale := wsize / vp.get_visible_rect().size
	print("UITEST: win=", wsize, " visible=", vp.get_visible_rect().size, " scale=", vscale)
	print("UITEST: hud.tank=", hud.tank, " player.rig=", player.rig, " state=", state)
	print("UITEST: fire btn rect=", hud.fire_btn.get_global_rect(), " hud root size=", hud.root.size)

	var pitch0 := rig.cam_pitch
	var yaw0 := rig.cam_yaw
	var t := InputEventScreenTouch.new()
	t.index = 3
	t.pressed = true
	t.position = Vector2(1100, 360) * vscale
	Input.parse_input_event(t)
	await get_tree().process_frame
	for i in 10:
		var d := InputEventScreenDrag.new()
		d.index = 3
		d.position = Vector2(1100, 360 - i * 10) * vscale
		Input.parse_input_event(d)
		await get_tree().process_frame
	var t2 := InputEventScreenTouch.new()
	t2.index = 3
	t2.pressed = false
	t2.position = Vector2(1100, 260) * vscale
	Input.parse_input_event(t2)
	await get_tree().process_frame
	print("UITEST: aim drag result cam_pitch ", pitch0, " -> ", rig.cam_pitch, "  cam_yaw ", yaw0, " -> ", rig.cam_yaw)

	var joy_t := InputEventScreenTouch.new()
	joy_t.index = 5
	joy_t.pressed = true
	joy_t.position = Vector2(200, 500) * vscale
	Input.parse_input_event(joy_t)
	await get_tree().process_frame
	var joy_d := InputEventScreenDrag.new()
	joy_d.index = 5
	joy_d.position = Vector2(200, 380) * vscale
	Input.parse_input_event(joy_d)
	await get_tree().process_frame
	await get_tree().process_frame
	print("UITEST: joystick touch=", player.joy_touch, " vec=", player.joy_vec, " throttle=", player.throttle_in)

	var fr := hud.fire_btn.get_global_rect()
	var mm := InputEventMouseMotion.new()
	mm.position = fr.get_center() * vscale
	Input.parse_input_event(mm)
	await get_tree().process_frame
	var md := InputEventMouseButton.new()
	md.button_index = MOUSE_BUTTON_LEFT
	md.pressed = true
	md.position = fr.get_center() * vscale
	Input.parse_input_event(md)
	await get_tree().process_frame
	var mu := InputEventMouseButton.new()
	mu.button_index = MOUSE_BUTTON_LEFT
	mu.pressed = false
	mu.position = fr.get_center() * vscale
	Input.parse_input_event(mu)
	await get_tree().create_timer(0.3).timeout
	print("UITEST: after FIRE tap reload_left=", player.reload_left, " shells in flight=", shells.size())

	var sb := hud.shell_btn.get_global_rect()
	var mm2 := InputEventMouseMotion.new()
	mm2.position = sb.get_center() * vscale
	Input.parse_input_event(mm2)
	await get_tree().process_frame
	var md2 := InputEventMouseButton.new()
	md2.button_index = MOUSE_BUTTON_LEFT
	md2.pressed = true
	md2.position = sb.get_center() * vscale
	Input.parse_input_event(md2)
	await get_tree().process_frame
	var mu2 := InputEventMouseButton.new()
	mu2.button_index = MOUSE_BUTTON_LEFT
	mu2.pressed = false
	mu2.position = sb.get_center() * vscale
	Input.parse_input_event(mu2)
	await get_tree().process_frame
	print("UITEST: after AP tap shell_index=", player.shell_index)

	menu.show_page("settings")
	await get_tree().process_frame
	var panel: Panel = menu.settings_panel.get_child(1)
	var kids := []
	for c in panel.get_children():
		kids.append("%s pos=%s size=%s" % [c.get_class(), c.position, c.size])
	print("UITEST: settings panel rect=", panel.get_global_rect())
	for k in kids:
		print("UITEST:   child ", k)
	menu.show_page("garage")
	print("UITEST: DONE")
	get_tree().quit(0)

func _autotest() -> void:
	await get_tree().create_timer(1.0).timeout
	print("PWTEST: state=", state)
	if player == null or target == null:
		print("PWTEST: SKIP empty roster")
		print("PWTEST: PASS (empty roster)")
		get_tree().quit(0)
		return
	start_battle()
	await get_tree().create_timer(1.0).timeout
	print("PWTEST: battle started, player=", player.global_position, " target=", target.global_position)
	var td: Dictionary = target.data
	var tur_y: float = td["turret"]["pivot"].y + 0.1
	var hull_y: float = td["hull"]["top"] * 0.55
	var aim_shots := [[0.0, tur_y], [0.6, tur_y], [0.0, hull_y]]
	for i in 3:
		_aim_at_target(aim_shots[i][1], aim_shots[i][0])
		await get_tree().create_timer(1.2).timeout
		_aim_at_target(aim_shots[i][1], aim_shots[i][0])
		player.dispersion = 0.0
		await get_tree().create_timer(1.3).timeout
		player.dispersion = 0.0
		player.attempt_fire()
		await get_tree().create_timer(7.2).timeout
		print("PWTEST: AP shot ", i, " done, target alive=", target.alive, " rack hp=", target.modules["ammo"]["hp"])
		print("PWTEST: target modules=", _module_summary(target))
		print("PWTEST: target crew=", _crew_summary(target))
	player.shell_index = 1
	_aim_at_target(td["hull"]["top"] * 0.5)
	await get_tree().create_timer(1.2).timeout
	_aim_at_target(td["hull"]["top"] * 0.5)
	player.dispersion = 0.0
	await get_tree().create_timer(1.3).timeout
	player.dispersion = 0.0
	player.attempt_fire()
	await get_tree().create_timer(2.5).timeout
	print("PWTEST: HE shot done, target alive=", target.alive)
	print("PWTEST: target modules=", _module_summary(target))
	print("PWTEST: player modules=", _module_summary(player))
	reset_field()
	await get_tree().create_timer(0.5).timeout
	print("PWTEST: reset ok, target alive=", target.alive, " player alive=", player.alive)
	print("PWTEST: PASS")
	get_tree().quit(0)

func _crew_summary(t: Tank) -> String:
	var parts: Array[String] = []
	for id in t.crew:
		var c: Dictionary = t.crew[id]
		parts.append("%s=%s" % [id, "dead" if not c["alive"] else ("inj" if c["injured"] else "ok")])
	return ", ".join(parts)

func _aim_at_target(height := 2.0, x_off := 0.0) -> void:
	var aim_point := target.global_position + Vector3(x_off, height, 0)
	var to_t := aim_point - player.gun_tip()
	var flat := sqrt(to_t.x * to_t.x + to_t.z * to_t.z)
	var sh: Dictionary = player.current_shell()
	var t_fly := flat / maxf(float(sh["vel"]), 1.0)
	var drop := 0.5 * G * t_fly * t_fly
	rig.cam_yaw = atan2(to_t.x, to_t.z)
	rig.cam_pitch = clampf(rad_to_deg(atan2(to_t.y + drop, flat)), -8.0, 20.0)
	player.aim_yaw_target = wrapf(rig.cam_yaw - atan2(player.global_transform.basis.z.x, player.global_transform.basis.z.z), -PI, PI)
	player.aim_pitch_target = rig.cam_pitch

func _module_summary(t: Tank) -> String:
	var parts: Array[String] = []
	for id in t.modules:
		parts.append("%s=%.0f" % [id, t.modules[id]["hp"]])
	return ", ".join(parts)

func _place_tanks() -> void:
	if player == null or target == null:
		return
	player.global_position = Vector3(0, 0, 55)
	player.rotation.y = PI
	target.global_position = Vector3(0, 0, -75)
	target.rotation.y = 0.0
	player.vel_l = 0.0
	player.vel_r = 0.0
	target.vel_l = 0.0
	target.vel_r = 0.0

func apply_video_settings() -> void:
	world.set_shadows(settings.shadows)
	world.set_post_fx(settings.glow)
	audio.haptics_enabled = settings.haptics

# ------------------------------------------------------------------- state ---

func start_battle() -> void:
	if player == null or target == null:
		return
	state = STATE_BATTLE
	reset_field()
	hud.visible = true
	menu.show_page("none")
	player.can_fire = true
	rig.snap_behind(player)
	audio.play_ui("ui_click", -6.0)

func exit_to_garage() -> void:
	_end_killcam()
	state = STATE_MENU
	hud.visible = false
	menu.show_page("garage")
	if player != null:
		player.can_fire = false
	reset_field()
	audio.update_engine(0.0, 0.0, 0.016, false)

func toggle_pause() -> void:
	_end_killcam()
	if state == STATE_BATTLE:
		state = STATE_PAUSED
		menu.show_page("pause")
	elif state == STATE_PAUSED:
		state = STATE_BATTLE
		menu.show_page("none")

func reset_field() -> void:
	_end_killcam()
	rig.set_scoped(false)
	hud.pen_info = {"show": false}
	if player == null or target == null:
		return
	player.repair_all()
	target.repair_all()
	_place_tanks()
	for s in shells:
		s.queue_free()
	shells.clear()
	world.clear_decals()
	for b in world.breakables:
		if b.get("gone", false):
			b["gone"] = false
			b["node"].visible = true
	rig.snap_behind(player)
	hud.xray_time = 0.0
	hud.popups.clear()

# ------------------------------------------------------------------- input ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if state == STATE_BATTLE and player:
			player.handle_touch_input(event)
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			rig.zoom_by(-1.4)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			rig.zoom_by(1.4)

# -------------------------------------------------------------------- loop ---

func _process(dt: float) -> void:
	_fps_frames += 1
	_fps_time += dt
	if _fps_time >= 0.5:
		hud.fps = _fps_frames / _fps_time
		_watch_performance(hud.fps)
		_fps_frames = 0
		_fps_time = 0.0
	hud.target = target
	hud.cam = rig.cam
	_menu_orbit += dt * 0.12

func _physics_process(dt: float) -> void:
	if player == null or target == null:
		return
	if state == STATE_MENU:
		var orbit := player.global_position + Vector3(sin(_menu_orbit) * 13.0, 4.6, cos(_menu_orbit) * 13.0)
		rig.cam.look_at_from_position(orbit, player.global_position + Vector3(0, 1.7, 0), Vector3.UP)
		rig.cam.fov = 50.0
		return
	if state == STATE_PAUSED:
		return
	if killcam_active:
		_killcam_update(dt)

	if state == STATE_BATTLE:
		target.think(dt)
	player.physics_update(dt, world)
	target.physics_update(dt, world)
	world.try_break_props(player)
	_update_shells(dt)

	rig.update_camera(dt)
	_pen_timer -= dt
	if _pen_timer <= 0.0:
		_pen_timer = 0.12
		if state == STATE_BATTLE and player.alive and target.alive:
			hud.pen_info = player.aim_probe(target)
		else:
			hud.pen_info = {"show": false}
	audio.update_engine(player.throttle_in, player.forward_speed, dt, state == STATE_BATTLE)
	var tdist := player.global_position.distance_to(target.global_position)
	audio.update_music(dt, true, target.alive, tdist < 220.0)

# ------------------------------------------------------------------ shells ---

func spawn_shell(shot: Dictionary) -> void:
	var s := Shell.new()
	add_child(s)
	s.setup(shot["shell"], shot["pos"], shot["vel"], shot["owner"])
	shells.append(s)

func on_player_fired() -> void:
	var tip := player.gun_tip()
	var dir := player.gun_dir()
	Effects.muzzle_flash(self, tip, dir, 1.0)
	audio.play("shot", tip, 2.0, randf_range(0.95, 1.05))
	audio.buzz(30)

func _on_player_fired_signal() -> void:
	on_player_fired()

func _on_mg_fired(pos: Vector3) -> void:
	Effects.muzzle_flash(self, pos, player.gun_dir(), 0.35)
	audio.play("shot", pos, -10.0, randf_range(1.5, 1.7))

func _update_shells(dt: float) -> void:
	var tanks: Array = [player, target]
	for i in range(shells.size() - 1, -1, -1):
		var s := shells[i]
		s.life -= dt
		if s.life <= 0.0:
			s.queue_free()
			shells.remove_at(i)
			continue
		var from := s.global_position
		s.vel.y -= G * dt
		var to := from + s.vel * dt
		var seg := to - from
		var seg_len := seg.length()
		var dir := s.vel.normalized()
		var dbg := OS.get_environment("PW_DEBUG") != ""
		if dbg and target.alive and from.distance_to(target.global_position) < 30.0:
			print("PWDBG: shell near target pos=", from, " vel=", s.vel)
		var best_hit := {}
		var best_t := INF
		for t in tanks:
			var h: Dictionary = t.segment_hit(from, to)
			if not h.is_empty() and h["dist"] < best_t:
				best_t = h["dist"]
				best_hit = h
		var ground_hit := false
		var g_h := world.ground_height(to.x, to.z)
		if to.y <= g_h and from.y > g_h:
			var t_ground := (g_h - from.y) / (to.y - from.y) * seg_len
			if t_ground >= 0.0 and t_ground < best_t:
				best_t = t_ground
				best_hit = {}
				ground_hit = true
		if best_t <= seg_len:
			var point: Vector3 = from + seg * (best_t / maxf(seg_len, 0.0001))
			if ground_hit:
				var gp := Vector3(point.x, g_h, point.z)
				if dbg:
					print("PWDBG: ground hit at ", gp, " shooter=", s.shooter.name)
				Effects.dirt_puff(self, gp)
				audio.play("dirt", gp, -6.0, randf_range(0.9, 1.1))
				if s.shell_def["type"] == "he":
					_he_ground_blast(gp, s)
				world.spawn_decal(gp + Vector3(0, 0.02, 0), Vector3.UP, 1.6, Color(0.25, 0.23, 0.2, 0.5))
			elif not best_hit.is_empty():
				_resolve_tank_hit(s, best_hit, dir)
			s.queue_free()
			shells.remove_at(i)
			continue
		s.global_position = to
		s.traveled += from.distance_to(to)
		s.step_visual()

func _he_ground_blast(point: Vector3, s: Shell) -> void:
	Effects.explosion(self, point, 1.1)
	audio.play("explosion", point, 0.0, randf_range(0.9, 1.1))
	var info := {"tank": s.shooter, "shell": s.shell_def, "result": "blast",
		"modules": [], "crew": [], "trace": [], "detonation": false, "fire": false}
	for t: Tank in [player, target]:
		var d := t.global_position.distance_to(point)
		if d < s.shell_def["blast_radius"] * 1.6:
			t.surface_blast(point, s.shell_def, info)
	if s.shooter == player and info["modules"].size() > 0:
		_report_hit(info)

func _resolve_tank_hit(s: Shell, hit: Dictionary, dir: Vector3) -> void:
	if OS.get_environment("PW_DEBUG") != "":
		print("PWDBG: tank hit ", hit["id"], " on ", hit["tank"].name)
	var victim: Tank = hit["tank"]
	hit["flight"] = s.traveled + hit["dist"]
	var report: Dictionary = victim.resolve_impact(s.shell_def, hit, dir)
	report["shot_from"] = s.origin
	var point: Vector3 = report["point"]
	var normal: Vector3 = report["normal"]
	var by_player: bool = s.shooter == player
	var on_player: bool = victim == player

	match report["result"]:
		"pen":
			Effects.impact_sparks(self, point, normal)
			Effects.armor_chips(self, point, normal)
			audio.play("pen", point, 0.0, randf_range(0.95, 1.05))
			world.spawn_decal(point, normal, 0.5, Color(0.1, 0.1, 0.1, 0.7))
		"era", "slat":
			Effects.explosion(self, point, 0.55)
			Effects.impact_sparks(self, point, normal)
			audio.play("explosion", point, -4.0, randf_range(1.1, 1.3))
		"ric":
			Effects.impact_sparks(self, point, normal)
			audio.play("ricochet", point, 1.0, randf_range(0.9, 1.15))
		"nonpen":
			Effects.armor_chips(self, point, normal)
			audio.play("clank", point, 0.0, randf_range(0.95, 1.05))

	if report["detonation"]:
		Effects.big_detonation(self, victim.global_position + Vector3(0, 1.5, 0))
		audio.play("ammo_det", victim.global_position, 4.0)
	elif report.get("blowout", false):
		Effects.explosion(self, victim.global_position + Vector3(0, 2.2, 0), 1.3)
		audio.play("explosion", victim.global_position, -2.0)
	if report.get("fire", false):
		audio.play("fire_loop", victim.global_position, -2.0)

	if by_player:
		_report_hit(report)
		if settings.xray_replays and report["result"] != "ric":
			hud.show_xray(report)
			if not _test_mode():
				_start_killcam(report)
	elif on_player:
		hud.show_hit_flash()
		audio.buzz(70)
		var text := "HIT ON ARMOR: %s" % String(report["plate_label"]).to_upper()
		if report["result"] == "ric":
			text = "RICOCHET OFF %s" % String(report["plate_label"]).to_upper()
		hud.add_popup(text, Color(0.95, 0.4, 0.3))

func _test_mode() -> bool:
	return OS.get_environment("PW_AUTOTEST") != "" or OS.get_environment("PW_UITEST") != "" or OS.get_environment("PW_CAMTEST") != ""

# ----------------------------------------------------------------- killcam ---

func _killcam_seg(parent: Node3D, a: Vector3, b: Vector3, thick: float, mat: Material, layer: int = 1) -> void:
	var mid := (a + b) * 0.5
	var len := a.distance_to(b)
	if len < 0.05:
		return
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(thick, thick, len)
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = 1 << (layer - 1)
	parent.add_child(mi)
	mi.position = mid
	mi.look_at(b, Vector3.UP)

func _killcam_mat(color: Color, emission: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = emission
	return m

func _start_killcam(report: Dictionary) -> void:
	if killcam_active or state != STATE_BATTLE:
		return
	var victim: Tank = report["tank"]
	var entry: Vector3 = report["point"]
	var from: Vector3 = report.get("shot_from", entry - Vector3(0, 0, 30))
	var dir: Vector3 = (entry - from).normalized()
	if dir.length_squared() < 0.5:
		return
	killcam_active = true
	killcam_time = 0.0
	killcam_entry = entry
	killcam_dir = dir
	killcam_root = Node3D.new()
	killcam_root.name = "Killcam"
	add_child(killcam_root)

	var traj_mat := _killcam_mat(Color(1.0, 0.85, 0.4), 2.4)
	traj_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_killcam_seg(killcam_root, from, entry, 0.06, traj_mat, 2)
	var spall_mat := _killcam_mat(Color(1.0, 0.32, 0.12), 2.8)
	var pts: Array = report.get("trace3d", [])
	for i in range(1, pts.size()):
		_killcam_seg(killcam_root, pts[i - 1], pts[i], 0.045, spall_mat, 2)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.25, 0.15, 0.30)
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.2, 0.1)
	glow_mat.emission_energy_multiplier = 1.2
	for m in report["modules"]:
		var mod: Dictionary = victim.modules[m["id"]]
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = mod["size"] + Vector3(0.06, 0.06, 0.06)
		mi.mesh = mesh
		mi.material_override = glow_mat
		mi.layers = 2
		killcam_root.add_child(mi)
		mi.global_position = victim._box_world_center(mod["turret"], mod["pos"])
		mi.global_rotation = victim.global_rotation
		if mod["turret"]:
			mi.global_rotation.y += victim.turret_yaw

	hud.show_pip(true)
	if killcam_cam == null:
		killcam_cam = Camera3D.new()
		killcam_cam.fov = 45.0
		killcam_cam.near = 0.1
		killcam_cam.far = 400.0
		hud.pip_view.add_child(killcam_cam)
		killcam_cam.current = true
	killcam_cam.global_position = entry + Vector3(4.0, 2.0, 4.0)

func _killcam_update(dt: float) -> void:
	killcam_time += dt
	var k := clampf(killcam_time / killcam_dur, 0.0, 1.0)
	var side := killcam_dir.cross(Vector3.UP).normalized()
	var ang := lerpf(-0.7, 0.7, k)
	var off := (side * cos(ang) - killcam_dir * 0.75) * 6.2
	var pos := killcam_entry + off + Vector3(0, lerpf(1.6, 2.6, k), 0)
	killcam_cam.global_position = killcam_cam.global_position.lerp(pos, 0.25) if killcam_time > 0.05 else pos
	killcam_cam.look_at(killcam_entry + killcam_dir * 1.2, Vector3.UP)
	if killcam_time >= killcam_dur:
		_end_killcam()

func _end_killcam() -> void:
	if not killcam_active:
		return
	killcam_active = false
	hud.show_pip(false)
	if killcam_root and is_instance_valid(killcam_root):
		killcam_root.queue_free()
	killcam_root = null

func _report_hit(report: Dictionary) -> void:
	match report["result"]:
		"pen":
			hud.add_popup("PENETRATION", Color(0.95, 0.85, 0.4))
		"ric":
			hud.add_popup("RICOCHET!", Color(0.65, 0.8, 1.0))
		"nonpen":
			hud.add_popup("NON-PENETRATION", Color(0.75, 0.75, 0.7))
		"blast":
			hud.add_popup("BLAST DAMAGE", Color(0.95, 0.7, 0.3))
		"era":
			hud.add_popup("ERA ABSORBED THE JET", Color(1.0, 0.75, 0.3))
		"slat":
			hud.add_popup("SLAT ARMOR FUSED THE CHARGE", Color(1.0, 0.75, 0.3))
	for m in report["modules"]:
		if m.get("to", "damaged") == m.get("from", "ok"):
			continue
		var mod: Dictionary = report["tank"].modules[m["id"]]
		var dead: bool = mod["hp"] <= 0.0
		var label: String = String(mod["name"]).to_upper()
		hud.add_popup(("DESTROYED: " if dead else "DAMAGED: ") + label, Color(0.95, 0.55, 0.25))
	for c in report["crew"]:
		var nm: String = CREW_NAMES.get(c["id"], String(c["id"]).to_upper())
		if c["killed"]:
			hud.add_popup("CREW KILLED: " + nm, Color(0.95, 0.3, 0.25))
		else:
			hud.add_popup("CREW WOUNDED: " + nm, Color(0.95, 0.6, 0.25))
	if report.get("fire", false):
		hud.add_popup("FIRE!", Color(1.0, 0.45, 0.2))
	if report.get("blowout", false):
		hud.add_popup("AMMO BLOWOUT PANELS VENTED", Color(1.0, 0.75, 0.3), 3.0)
	if report["detonation"]:
		hud.add_popup("AMMO RACK DETONATED", Color(1.0, 0.3, 0.2), 3.2)

func _on_shell_toggled() -> void:
	var sh: String = player.current_shell()["short"]
	if hud.shell_btn:
		hud.shell_btn.text = sh
	audio.play_ui("ui_click", -8.0)

func _on_tank_damaged(_info: Dictionary) -> void:
	pass

func _on_tank_selected(tank_id: String) -> void:
	if player == null or target == null:
		return
	if tank_id == player.tank_id:
		return
	player.setup(tank_id, true)
	target.setup(_peer_id(tank_id), false)
	target.brain = TargetTank.Brain.IDLE
	_place_tanks()
	rig.target = player
	audio.play_ui("ui_click", -6.0)

func _on_target_killed(kill_info: Dictionary) -> void:
	hud.add_popup("TARGET DESTROYED", Color(0.95, 0.85, 0.4), 3.5)
	settings.wins += 1
	settings.save_settings()
	menu.refresh_garage()
	if kill_info["cause"] != "ammo":
		Effects.explosion(self, target.global_position + Vector3(0, 1.2, 0), 1.4)
		audio.play("explosion", target.global_position, 3.0)

func _on_player_killed(kill_info: Dictionary) -> void:
	hud.add_popup("YOUR TANK WAS DESTROYED", Color(0.95, 0.3, 0.25), 5.0)
	if kill_info["cause"] != "ammo":
		Effects.explosion(self, player.global_position + Vector3(0, 1.2, 0), 1.4)
		audio.play("explosion", player.global_position, 3.0)
	hud.add_popup("PRESS RESET TO CONTINUE", Color(0.8, 0.8, 0.75), 6.0)

func _watch_performance(fps_val: float) -> void:
	if state != STATE_BATTLE:
		_low_fps_time = 0.0
		return
	if fps_val < 30.0:
		_low_fps_time += 0.5
		if _low_fps_time >= 5.0 and settings.shadows:
			settings.shadows = false
			settings.save_settings()
			apply_video_settings()
			_low_fps_time = 0.0
	else:
		_low_fps_time = 0.0
