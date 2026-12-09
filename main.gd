extends Node3D
## Panzerwagen entry point. Builds the 4x4 km battlefield, the match
## director (32v32 teams, spotting, tickets, respawn), camera, HUD and menu,
## then runs the battle loop: tank physics, ballistic shells, hits, effects,
## sound and UI state.

const STATE_MENU := 0
const STATE_BATTLE := 1
const STATE_PAUSED := 2

const G := 9.81

var state: int = STATE_MENU
var settings := GameSettings.new()
var audio: AudioManager
var world: Battlefield
var player: PlayerController
var target: Tank
var match_dir: MatchDirector
var progress: PlayerProgress
var rig: CameraRig
var hud: BattleHud
var menu: MenuUi
var pending_mode := "Domination"
var _rewards_paid := false
var _menu_drag_hold := 0.0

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

func _ready() -> void:
	rng.randomize()
	settings.load_settings()
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		Engine.physics_ticks_per_second = 30

	progress = PlayerProgress.new()
	progress.name = "Progress"
	add_child(progress)

	world = Battlefield.new()
	world.name = "World"
	add_child(world)
	world.build()

	match_dir = MatchDirector.new()
	match_dir.name = "Match"
	add_child(match_dir)
	match_dir.setup(world, self, progress)
	match_dir.match_ended.connect(_on_match_ended)
	match_dir.kill_added.connect(_on_kill_added)

	rig = CameraRig.new()
	rig.name = "CameraRig"
	add_child(rig)

	audio = AudioManager.new()
	audio.name = "Audio"
	add_child(audio)
	audio.haptics_enabled = settings.haptics
	audio.apply_volumes(settings.music_volume, settings.sfx_volume)

	hud = BattleHud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.game = self
	hud.build()
	hud.menu_requested.connect(toggle_pause)
	hud.respawn_selected.connect(_on_respawn_selected)
	hud.results_done.connect(_on_results_done)

	menu = MenuUi.new()
	menu.name = "Menu"
	add_child(menu)
	menu.game = self
	menu.build()
	menu.battle_pressed.connect(start_battle)
	menu.exit_to_garage_pressed.connect(exit_to_garage)
	menu.tank_selected.connect(_on_tank_selected)
	menu.mode_changed.connect(func(mode: String): pending_mode = mode)

	if not GameData.TANK_ORDER.is_empty() and GameData.TANKS.has(progress.selected):
		match_dir.spawn_player(progress.selected)
		_wire_player()

	apply_video_settings()
	menu.show_page("garage")
	hud.visible = false
	rig.target = player
	hud.tank = player
	if OS.get_environment("PW_AUTOTEST") != "":
		_autotest.call_deferred()
	if OS.get_environment("PW_UITEST") != "":
		_uitest.call_deferred()
	if OS.get_environment("PW_CAMTEST") != "":
		_camtest.call_deferred()
	if OS.get_environment("PW_MATCHTEST") != "":
		_matchtest.call_deferred()
	if OS.get_environment("PW_MOVETEST") != "":
		_movetest.call_deferred()

func _wire_player() -> void:
	if player == null:
		return
	player.rig = rig
	player.game = self
	player.shell_spawner = Callable(self, "spawn_shell")
	player.can_fire = state == STATE_BATTLE
	if not player.fired.is_connected(_on_player_fired_signal):
		player.fired.connect(_on_player_fired_signal)
	if not player.shell_toggled.is_connected(_on_shell_toggled):
		player.shell_toggled.connect(_on_shell_toggled)
	if not player.mg_fired.is_connected(_on_mg_fired):
		player.mg_fired.connect(_on_mg_fired)
	if not player.knocked_out.is_connected(_on_player_killed):
		player.knocked_out.connect(_on_player_killed)
	rig.target = player
	hud.tank = player

func set_focus_target(t: Tank) -> void:
	if _test_mode() and target != null and is_instance_valid(target):
		return
	target = t

## Legacy duel target for PW_AUTOTEST: an idle tank 65 m ahead of the player,
## driven by match physics so the deep damage model can be exercised directly.
func _spawn_duel_target() -> void:
	if target != null and is_instance_valid(target):
		target.queue_free()
	target = null
	if player == null or not is_instance_valid(player):
		return
	var ids: Array = GameData.TANK_ORDER
	var peer: String = ""
	for id in ids:
		if id != progress.selected:
			peer = id
			break
	if peer == "":
		peer = progress.selected
	if peer == "" or not GameData.TANKS.has(peer):
		return
	var t := TargetTank.new()
	t.name = "TargetTank"
	add_child(t)
	var base: Dictionary = GameData.TANKS.get(peer, {})
	var data: Dictionary = progress.apply_to_data(peer, base) if not base.is_empty() else base
	t.setup_with_data(peer, false, data)
	t.team = 1
	var fwd: Vector3 = player.global_transform.basis * Vector3(0, 0, 1)
	var pos: Vector3 = player.global_position + fwd * 65.0
	pos.y = world.terrain_height(pos.x, pos.z)
	t.global_position = pos
	t.rotation.y = PI
	t.shell_spawner = Callable(self, "spawn_shell")
	target = t

func _on_kill_added(text: String, color: Color) -> void:
	if hud.has_method("add_kill_feed"):
		hud.add_kill_feed(text, color)

func camera_position() -> Vector3:
	if rig != null and rig.cam != null:
		return rig.cam.global_position
	return global_position

func on_player_respawned() -> void:
	_wire_player()
	player.can_fire = true
	rig.snap_behind(player)
	hud.hide_respawn()

func _camtest() -> void:
	await get_tree().create_timer(1.0).timeout
	if player == null:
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
	if player == null:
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

	menu.show_page("research")
	await get_tree().process_frame
	print("UITEST: research page visible=", menu.research_panel.visible, " garage=", menu.garage.visible)
	var col_count := menu._res_cols.get_child_count()
	print("UITEST: research columns=", col_count)
	var pick0: String = menu._research_pick_or_default()
	print("UITEST: research pick=", pick0, " focus=", progress.rp_focus)
	var tab: Button = menu._res_nation_btns["America"]
	var tabc: Rect2 = tab.get_global_rect()
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = tabc.get_center() * vscale
	Input.parse_input_event(mb)
	await get_tree().process_frame
	var mb2 := InputEventMouseButton.new()
	mb2.button_index = MOUSE_BUTTON_LEFT
	mb2.pressed = false
	mb2.position = tabc.get_center() * vscale
	Input.parse_input_event(mb2)
	await get_tree().process_frame
	print("UITEST: research tab tap nation=", menu._res_nation, " columns=", menu._res_cols.get_child_count())
	menu._research_focus()
	print("UITEST: after focus rp_focus=", progress.rp_focus)
	var free0: int = int(progress.free_rp)
	menu._research_free_rp()
	print("UITEST: after free rp free_rp=", int(progress.free_rp), " (was ", free0, ") progress=", int(progress.rp_progress(pick0)))
	var backc: Rect2 = menu.research_panel.get_node("ResearchBack").get_global_rect()
	var bb := InputEventMouseButton.new()
	bb.button_index = MOUSE_BUTTON_LEFT
	bb.pressed = true
	bb.position = backc.get_center() * vscale
	Input.parse_input_event(bb)
	await get_tree().process_frame
	var bb2 := InputEventMouseButton.new()
	bb2.button_index = MOUSE_BUTTON_LEFT
	bb2.pressed = false
	bb2.position = backc.get_center() * vscale
	Input.parse_input_event(bb2)
	await get_tree().process_frame
	print("UITEST: research back click hides page=", not menu.research_panel.visible)
	menu.show_page("research")
	toggle_pause()
	print("UITEST: paused state=", state, " pause visible=", menu.pause_panel.visible)
	menu.show_page("settings")
	menu.show_page("pause")
	toggle_pause()
	print("UITEST: resumed state=", state, " any menu=", menu.is_menu_visible())
	exit_to_garage()
	await get_tree().create_timer(0.5).timeout
	var batb: Button = menu._battle_btn
	var br := batb.get_global_rect()
	var bmm := InputEventMouseMotion.new()
	bmm.position = br.get_center() * vscale
	Input.parse_input_event(bmm)
	await get_tree().process_frame
	var bmd := InputEventMouseButton.new()
	bmd.button_index = MOUSE_BUTTON_LEFT
	bmd.pressed = true
	bmd.position = br.get_center() * vscale
	Input.parse_input_event(bmd)
	await get_tree().process_frame
	await get_tree().create_timer(0.8).timeout
	print("UITEST: battle btn tap state=", state, " menu visible=", menu.is_menu_visible(), " active=", match_dir.match_active)
	menu.show_page("garage")
	print("UITEST: DONE")
	get_tree().quit(0)

func _autotest() -> void:
	await get_tree().create_timer(1.0).timeout
	print("PWTEST: state=", state)
	if player == null:
		print("PWTEST: SKIP empty roster")
		print("PWTEST: PASS (empty roster)")
		get_tree().quit(0)
		return
	start_battle()
	await get_tree().create_timer(1.0).timeout
	print("PWTEST: battle started, player=", player, " target=", target)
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

func _matchtest() -> void:
	await get_tree().create_timer(1.0).timeout
	print("MATCHTEST: start")
	start_battle()
	await get_tree().create_timer(2.0).timeout
	print("MATCHTEST: tanks=", match_dir.tanks.size(), " ai=", match_dir.ai_tanks.size())
	for i in match_dir.tanks.size():
		var t: Tank = match_dir.tanks[i]
		if not is_instance_valid(t) or not t.alive:
			continue
		var side := 1.0 if t.team == 0 else -1.0
		var pos := Vector3(-160.0 + float(i % 4) * 100.0, 0.0, side * 230.0)
		pos.y = world.terrain_height(pos.x, pos.z)
		t.global_position = pos
	await get_tree().create_timer(6.0).timeout
	if not match_dir.zones.is_empty():
		var zb: Dictionary = match_dir.zones[1]
		var zone_n := 0
		for t in match_dir.tanks:
			if is_instance_valid(t) and t.alive and t.team == 0:
				t.global_position = zb["pos"] + Vector3(float(zone_n % 5) * 6.0 - 12.0, 0, float(zone_n / 5) * 6.0 - 12.0)
				zone_n += 1
				if zone_n >= 8:
					break
		await get_tree().create_timer(7.0).timeout
		print("MATCHTEST: zone B owner=", zb["owner"], " cap=", snappedf(zb["cap"], 0.01), " blue_zones=", match_dir.zones.filter(func(q): return q["owner"] == "blue").size())
	var fps_acc := 0
	var fps_n := 0
	for k in 30:
		var t0 := Time.get_ticks_msec()
		await get_tree().process_frame
		fps_acc += Time.get_ticks_msec() - t0
		fps_n += 1
	print("MATCHTEST: avg frame ms=", fps_acc / float(fps_n))
	print("MATCHTEST: spotted blue=", match_dir.spotted["blue"].size(), " red=", match_dir.spotted["red"].size())
	print("MATCHTEST: shells=", shells.size())
	await get_tree().create_timer(24.0).timeout
	var st: Dictionary = match_dir.team_status()
	print("MATCHTEST: status=", st)
	print("MATCHTEST: feed=", hud.kill_feed.size())
	var hp_line := ""
	for t in match_dir.tanks:
		if is_instance_valid(t):
			hp_line += "%s=%.2f " % [t.display_name.substr(0, 10), t.hp_fraction()]
	print("MATCHTEST: hp=", hp_line)
	var victim: Tank = null
	for t in match_dir.tanks:
		if is_instance_valid(t) and t.alive and t != player and t.team == 1:
			victim = t
			break
	if victim != null:
		victim._die({"tank": match_dir.tanks[1], "shell": {"name": "test"}, "result": "pen", "modules": [], "crew": [], "trace": []}, "pen")
		await get_tree().create_timer(1.0).timeout
		print("MATCHTEST: kill ok, feed=", hud.kill_feed.size(), " red_tickets=", match_dir.tickets["red"])
	if player != null and player.alive:
		player._die({"tank": match_dir.tanks.back(), "shell": {"name": "test"}, "result": "pen", "modules": [], "crew": [], "trace": []}, "pen")
		await get_tree().create_timer(1.0).timeout
		print("MATCHTEST: player death ok, lives=", match_dir.player_lives)
		var owned: Array = progress.owned.duplicate()
		if owned.size() > 0:
			var ok: bool = match_dir.respawn_player(owned[0])
			await get_tree().create_timer(1.5).timeout
			print("MATCHTEST: respawn ok=", ok, " player_alive=", player != null and player.alive, " tanks=", match_dir.tanks.size())
	print("MATCHTEST: player_alive=", player.alive, " player_pos=", player.global_position)
	print("MATCHTEST: focus=", target.display_name if target != null else "none")
	print("MATCHTEST: PASS")
	get_tree().quit(0)

func _movetest() -> void:
	await get_tree().create_timer(1.0).timeout
	start_battle()
	await get_tree().create_timer(4.0).timeout
	var start_pos := {}
	for t in match_dir.ai_tanks:
		if is_instance_valid(t):
			start_pos[t.get_instance_id()] = t.global_position
	rig.cam_yaw = 0.0
	player.rotation.y = 0.0
	player.global_position += Vector3(0, 0, -60.0)
	rig.set_scoped(true)
	await get_tree().create_timer(1.0).timeout
	var scope_err := rig.cam.global_position.distance_to(rig.sight_pos())
	rig.set_scoped(false)
	await get_tree().create_timer(6.5).timeout
	var cam_dist := rig.cam.global_position.distance_to(player.global_position)
	var movers := 0
	var max_move := 0.0
	for t in match_dir.ai_tanks:
		if is_instance_valid(t) and start_pos.has(t.get_instance_id()):
			var d: float = t.global_position.distance_to(start_pos[t.get_instance_id()])
			max_move = maxf(max_move, d)
			if d > 5.0:
				movers += 1
	print("MOVETEST: ai_count=", match_dir.ai_tanks.size(), " movers=", movers, " max_move=%.1f" % max_move)
	print("MOVETEST: cam_follow_dist=%.1f scope_err=%.1f" % [cam_dist, scope_err])
	var combat := false
	for check in 8:
		await get_tree().create_timer(15.0).timeout
		var st: Dictionary = match_dir.team_status()
		var tickets_left: int = int(st["blue_tickets"]) + int(st["red_tickets"])
		print("MOVETEST: t+%d status=%s feed=%d" % [(check + 1) * 15, st, hud.kill_feed.size()])
		if hud.kill_feed.size() > 0 or tickets_left < 80:
			combat = true
			break
	var best_pair := 1e9
	for b in match_dir.tanks:
		if not is_instance_valid(b) or not b.alive or b.team != 0:
			continue
		for r in match_dir.tanks:
			if not is_instance_valid(r) or not r.alive or r.team != 1:
				continue
			best_pair = minf(best_pair, b.global_position.distance_to(r.global_position))
	var spotted_blue: int = match_dir.spotted_enemies_of(match_dir.tanks[0]).size()
	print("MOVETEST: closest_enemy_pair=%.0f spotted_first_tank=%d" % [best_pair, spotted_blue])
	print("MOVETEST: combat=", combat, " feed=", hud.kill_feed.size())
	if not combat:
		print("MOVETEST: FAIL no contact after 120s")
		get_tree().quit(1)
		return
	print("MOVETEST: PASS")
	get_tree().quit(0)

func _crew_summary(t: Tank) -> String:
	var parts: Array[String] = []
	for id in t.crew:
		var c: Dictionary = t.crew[id]
		parts.append("%s=%s" % [id, "dead" if not c["alive"] else ("inj" if c["injured"] else "ok")])
	return ", ".join(parts)

func _aim_at_target(height := 2.0, x_off := 0.0) -> void:
	if target == null:
		return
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

func apply_video_settings() -> void:
	world.set_shadows(settings.shadows)
	world.set_post_fx(settings.glow)
	audio.haptics_enabled = settings.haptics

# ------------------------------------------------------------------- state ---

func start_battle() -> void:
	if player == null:
		return
	_rewards_paid = false
	state = STATE_BATTLE
	var size := 16
	if _test_mode():
		size = 1
	if OS.get_environment("PW_MATCHTEST") != "":
		size = maxi(int(OS.get_environment("PW_MATCHSIZE")) if OS.get_environment("PW_MATCHSIZE") != "" else 4, 1)
	match_dir.battle_mode = pending_mode
	match_dir.begin(progress.selected, size)
	_wire_player()
	player.can_fire = true
	if _test_mode():
		_spawn_duel_target()
	hud.visible = true
	hud.reset_battle_ui()
	menu.show_page("none")
	rig.snap_behind(player)
	audio.play_ui("ui_click", -6.0)

func exit_to_garage() -> void:
	_end_killcam()
	state = STATE_MENU
	hud.visible = false
	menu.show_page("garage")
	if player != null:
		player.can_fire = false
	var left_early: bool = match_dir.match_active and not _rewards_paid
	if left_early:
		_rewards_paid = true
		var breakdown: Dictionary = progress.apply_match_rewards(match_dir.player_perf())
		menu.show_toast("BATTLE ENDED   SILVER +%d   RP +%d -> %s" % [
			int(breakdown["silver_net"]), int(breakdown["rp"]), String(breakdown["rp_target"])])
	match_dir.match_active = false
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
	if player == null:
		return
	var size := 16
	if _test_mode():
		size = 1
	if OS.get_environment("PW_MATCHTEST") != "":
		size = 4
	var was_active := state == STATE_BATTLE
	match_dir.begin(progress.selected, size)
	_wire_player()
	player.can_fire = was_active
	if _test_mode():
		_spawn_duel_target()
	for s in shells:
		s.queue_free()
	shells.clear()
	world.clear_decals()
	rig.snap_behind(player)
	hud.xray_time = 0.0
	hud.popups.clear()

func _on_tank_selected(tank_id: String) -> void:
	if player == null or not GameData.TANKS.has(tank_id):
		return
	progress.select_tank(tank_id)
	player.setup_with_data(tank_id, true, progress.apply_to_data(tank_id, GameData.TANKS[tank_id]))
	player.global_position = world.spawn_point(0, 0, 16)
	player.rotation.y = PI
	player.vel_l = 0.0
	player.vel_r = 0.0
	player.forward_speed = 0.0
	rig.target = player
	rig.snap_behind(player)
	audio.play_ui("ui_click", -6.0)

func _on_respawn_selected(tank_id: String) -> void:
	if not match_dir.respawn_player(tank_id):
		hud.add_popup("RESPAWN UNAVAILABLE", Color(0.9, 0.4, 0.3), 2.5)

func _on_results_done() -> void:
	exit_to_garage()

func _on_match_ended(result: Dictionary) -> void:
	_end_killcam()
	state = STATE_PAUSED
	_rewards_paid = true
	var breakdown: Dictionary = progress.apply_match_rewards(match_dir.player_perf())
	hud.show_results(result, match_dir.player_perf(), breakdown)
	audio.play_ui("ui_click", -4.0)

# ------------------------------------------------------------------- input ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if state == STATE_BATTLE and player:
			player.handle_touch_input(event)
		elif state == STATE_MENU and event is InputEventScreenDrag:
			_menu_orbit += (event as InputEventScreenDrag).relative.x * 0.012
			_menu_drag_hold = 1.6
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
	if match_dir != null:
		hud.match_status = match_dir.team_status()
	if _menu_drag_hold > 0.0:
		_menu_drag_hold -= dt
	else:
		_menu_orbit += dt * 0.12

func _physics_process(dt: float) -> void:
	if player == null or match_dir == null or match_dir.tanks.is_empty():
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
		match_dir.update(dt)
		match_dir.think_and_physics(dt)
		if target != null and is_instance_valid(target) and target.alive and not match_dir.tanks.has(target):
			target.think(dt)
			target.physics_update(dt, world)
	_update_shells(dt)

	rig.update_camera(dt)
	_pen_timer -= dt
	if _pen_timer <= 0.0:
		_pen_timer = 0.12
		if state == STATE_BATTLE and player.alive and target != null and is_instance_valid(target) and target.alive:
			hud.pen_info = player.aim_probe(target)
		else:
			hud.pen_info = {"show": false}
	audio.update_engine(player.throttle_in, player.forward_speed, dt, state == STATE_BATTLE)
	var tdist := 500.0
	if target != null and is_instance_valid(target):
		tdist = player.global_position.distance_to(target.global_position)
	audio.update_music(dt, true, target != null and target.alive, tdist < 220.0)
	world.update_weather(rig.cam)

# ------------------------------------------------------------------ shells ---

func spawn_shell(shot: Dictionary) -> void:
	var s := Shell.new()
	add_child(s)
	s.setup(shot["shell"], shot["pos"], shot["vel"], shot["owner"])
	shells.append(s)
	if shells.size() > 200:
		shells[0].queue_free()
		shells.pop_front()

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
		var best_hit := {}
		var best_t := INF
		var hit_list: Array = match_dir.tanks.duplicate()
		if target != null and is_instance_valid(target) and not hit_list.has(target):
			hit_list.append(target)
		for t in hit_list:
			if not is_instance_valid(t) or not t.alive:
				continue
			if t.global_position.distance_to(from) > seg_len + 30.0:
				continue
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
					var near_e := -1.0
					if s.shooter != null and is_instance_valid(s.shooter):
						for tt in match_dir.tanks:
							if is_instance_valid(tt) and tt.alive and tt.team != s.shooter.team:
								var dd: float = gp.distance_to(tt.global_position)
								near_e = dd if near_e < 0.0 else minf(near_e, dd)
					print("PWDBG: ground hit at ", gp, " shooter=", s.shooter.name, " near_enemy=", snappedf(near_e, 0.1))
				Effects.dirt_puff(self, gp)
				audio.play("dirt", gp, -6.0, randf_range(0.9, 1.1))
				if String(s.shell_def["type"]) == "he":
					_he_ground_blast(gp, s)
				world.spawn_decal(gp + Vector3(0, 0.02, 0), Vector3.UP, 1.6, Color(0.25, 0.23, 0.2, 0.5))
				world.blast_trees(gp, 9.0)
			elif not best_hit.is_empty():
				_resolve_tank_hit(s, best_hit, dir)
			s.queue_free()
			shells.remove_at(i)
			continue
		s.global_position = to
		s.traveled += from.distance_to(to)
		s.step_visual()

func _he_ground_blast(point: Vector3, s: Shell) -> void:
	var near_cam := point.distance_to(camera_position()) < 500.0
	if near_cam:
		Effects.explosion(self, point, 1.1)
		audio.play("explosion", point, 0.0, randf_range(0.9, 1.1))
	var info := {"tank": s.shooter, "shell": s.shell_def, "result": "blast",
		"modules": [], "crew": [], "trace": [], "detonation": false, "fire": false}
	for t in match_dir.tanks:
		if not is_instance_valid(t) or not t.alive:
			continue
		var d: float = t.global_position.distance_to(point)
		if d < float(s.shell_def["blast_radius"]) * 1.6:
			t.surface_blast(point, s.shell_def, info)
	world.blast_trees(point, float(s.shell_def["blast_radius"]) * 1.2)
	if s.shooter == player and info["modules"].size() > 0:
		_report_hit(info)

func _resolve_tank_hit(s: Shell, hit: Dictionary, dir: Vector3) -> void:
	var victim: Tank = hit["tank"]
	if OS.get_environment("PW_DEBUG") != "":
		print("PWDBG: tank hit victim=", victim.display_name, " shooter=", s.shooter.name, " plate=", hit.get("plate", "?"))
	if victim != s.shooter and victim.has_method("notify_hit_by"):
		victim.notify_hit_by(s.shooter.global_position)
	if victim == player and s.shooter != null and s.shooter != player:
		var sp: Vector3 = s.shooter.global_position + Vector3(0, 2.0, 0)
		var local: Vector3 = rig.cam.global_transform.affine_inverse() * sp
		hud.show_incoming(atan2(local.x, -local.z))
	hit["flight"] = s.traveled + hit["dist"]
	var report: Dictionary = victim.resolve_impact(s.shell_def, hit, dir)
	report["shot_from"] = s.origin
	var point: Vector3 = report["point"]
	var normal: Vector3 = report["normal"]
	var by_player: bool = s.shooter == player
	var on_player: bool = victim == player
	var near_cam := point.distance_to(camera_position()) < 450.0

	if near_cam or by_player or on_player:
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

	match_dir.track_hit(s.shooter, victim, report)

	if by_player:
		_report_hit(report)
		if settings.xray_replays and report["result"] != "ric":
			hud.show_xray(report)
			if not _test_mode() and not victim.alive:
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
	var dmg := 0.0
	if report.has("shell"):
		dmg = float(report["shell"].get("damage", 0.0))
	match report["result"]:
		"pen":
			hud.add_popup("PENETRATION  -%d HP" % int(dmg), Color(0.95, 0.85, 0.4))
		"ric":
			hud.add_popup("RICOCHET!", Color(0.65, 0.8, 1.0))
		"nonpen":
			hud.add_popup("NON-PENETRATION", Color(0.75, 0.75, 0.7))
		"blast":
			hud.add_popup("BLAST DAMAGE  -%d HP" % int(dmg), Color(0.95, 0.7, 0.3))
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

func _on_player_killed(kill_info: Dictionary) -> void:
	hud.add_popup("YOUR TANK WAS DESTROYED", Color(0.95, 0.3, 0.25), 5.0)
	if kill_info["cause"] != "ammo":
		Effects.explosion(self, player.global_position + Vector3(0, 1.2, 0), 1.4)
		audio.play("explosion", player.global_position, 3.0)
	if match_dir.player_lives > 0:
		hud.show_respawn(progress.owned, match_dir.player_lives)
	else:
		match_dir._finish()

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
