extends Node3D
## main.gd - Low-Poly Warfare orchestrator.
## Menu state (live 3D map orbit) -> match state. Offline vs bots or online
## ENet host/join. The host (or offline game) is authoritative over all
## damage, deaths, score, domination flags and killstreaks; every peer owns
## its own soldier's position.

enum { ST_MENU, ST_PLAY, ST_END }

const RESPAWN_T := 3.0
const FLAG_RADIUS := 6.5
const FLAG_CAP_T := 7.0
const FLAG_TICK := 5.0

var state := ST_MENU
var world: GameWorld
var soldiers_root: Node3D
var fx_node: Node3D
var ui: UI
var sfx: Sfx

var soldiers := {}
var me = null
var my_pid := 1
var my_nick := "Soldier"

var online := false
var is_host := true
var mode_id := "tdm"
var map_id := "outpost"
var mode_teams := true

var score_a := 0
var score_b := 0
var time_left := 600.0
var match_seed := 1
var flag_owners := [-1, -1, -1]
var flag_prog := [0.0, 0.0, 0.0]
var flag_tick_t := 0.0

var respawn_queue := []      # [pid, t, killer_name]
var shake_t := 0.0
var net_t := 0.0
var hp_t := 0.0
var uav_until := {}          # key (team or pid in ffa) -> msec deadline
var strike_marks := []       # scheduled bombs [t, pos]
var helis := []              # dicts {node, team, t, fire_t, ang, pid}
var grenades := []
var pause_layer: CanvasLayer
var menu_cam: Camera3D
var orbit_t := 0.0
var menu_actor: Soldier
var scope_vp: SubViewport
var scope_cam: Camera3D
var scope_active := false
var local_stats := {"kills": 0, "deaths": 0, "best": 0, "caps": 0, "xp": 0}
var used_streaks := {}       # pid -> Array of used streak indices this life
var host_public_ip := ""
var end_stats_saved := false
var paused := false

# ---------------------------------------------------------------- ready

func _ready() -> void:
	Settings.load_all()
	my_nick = str(Settings.getv("nick"))
	sfx = Sfx.new()
	add_child(sfx)
	sfx.init()
	ui = UI.new()
	ui.main = self
	add_child(ui)
	ui.build()
	soldiers_root = Node3D.new()
	soldiers_root.name = "Soldiers"
	add_child(soldiers_root)
	fx_node = Node3D.new()
	fx_node.name = "FX"
	add_child(fx_node)
	world = GameWorld.new()
	world.name = "World"
	add_child(world)
	match_seed = int(Time.get_unix_time_from_system()) % 1000000 + 7
	_make_scope_viewport()
	world.build(match_seed, str(Settings.getv("map")), str(Settings.getv("mode")))
	_enter_menu()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_ok)
	multiplayer.connection_failed.connect(_on_connected_fail)
	multiplayer.server_disconnected.connect(_on_server_gone)
	if OS.get_environment("LPW_SMOKE") != "":
		_smoke_test(OS.get_environment("LPW_SMOKE"))
	if OS.get_environment("LPW_HOST") != "":
		_auto_host()
	if OS.get_environment("LPW_JOIN") != "":
		_auto_join()

func _auto_host() -> void:
	await get_tree().create_timer(0.5).timeout
	Settings.setk("bots", 2)
	host_game()
	print("NETTEST host_up online=%s is_host=%s" % [online, is_host])

func _auto_join() -> void:
	await get_tree().create_timer(1.5).timeout
	join_game_str("127.0.0.1:" + Net.PORT_STR)
	await get_tree().create_timer(6.0).timeout
	var n := soldiers.size()
	var my_control: int = me.control if me != null else -1
	print("NETTEST client state=%d soldiers=%d my_pid=%d my_control=%d world_built=%s" % [state, n, my_pid, my_control, world.map_boxes.size() > 0])
	get_tree().quit()

func _smoke_test(mode: String) -> void:
	await get_tree().create_timer(0.5).timeout
	Settings.setk("mode", mode)
	Settings.setk("bots", 6)
	start_offline()
	await get_tree().create_timer(float(OS.get_environment("LPW_SMOKE_T") if OS.get_environment("LPW_SMOKE_T") != "" else "10.0")).timeout
	var alive_count := 0
	var kills_sum := 0
	for s in soldiers_list():
		if s.alive:
			alive_count += 1
		kills_sum += s.kills
	print("SMOKE_OK mode=%s state=%d soldiers=%d alive=%d score_a=%d score_b=%d kills_sum=%d flags=%s" % [mode, state, soldiers.size(), alive_count, score_a, score_b, kills_sum, str(flag_owners)])
	get_tree().quit()

func _enter_menu() -> void:
	state = ST_MENU
	online = false
	is_host = true
	me = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_cleanup_match()
	world.build(match_seed, str(Settings.getv("map")), str(Settings.getv("mode")))
	menu_cam = Camera3D.new()
	add_child(menu_cam)
	menu_cam.fov = 52.0
	menu_cam.current = true
	_spawn_menu_actor()
	ui.menu_show()
	sfx.music_menu(true)
	sfx.amb(false)

# PiP sniper scope: a low-res SubViewport renders the zoomed world that is
# drawn only inside the scope lens - outside stays unzoomed.
func _make_scope_viewport() -> void:
	scope_vp = SubViewport.new()
	scope_vp.size = Vector2i(640, 640)
	scope_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	scope_vp.own_world_3d = false
	scope_vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(scope_vp)
	scope_cam = Camera3D.new()
	scope_cam.near = 0.05
	scope_cam.far = 900.0
	scope_vp.add_child(scope_cam)

func refresh_menu_actor() -> void:
	if menu_actor != null and is_instance_valid(menu_actor):
		var pri := str(Settings.getv("pri"))
		if menu_actor.cur_wid != pri:
			menu_actor.switch_weapon(pri)
		else:
			menu_actor.rebuild_weapon()

func update_scope_cam(active: bool, s: Soldier, base: float, zoom: float) -> void:
	scope_active = active
	if scope_vp == null or scope_cam == null:
		return
	if active and s != null and is_instance_valid(s) and s.cam != null:
		scope_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		scope_cam.global_transform = s.cam.global_transform
		var sway := sin(Time.get_ticks_msec() / 900.0) * 0.0016
		scope_cam.rotate_x(sway)
		scope_cam.fov = base / maxf(zoom * 3.6, 1.0)
	else:
		scope_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

# Warzone-style menu: the player's operative stands centre screen holding
# the currently equipped primary weapon.
func _spawn_menu_actor() -> void:
	var cfg := {"pid": -99, "nick": "", "team": 0, "control": Soldier.CT_REMOTE, "wid": str(Settings.getv("pri")), "sec": str(Settings.getv("sec"))}
	menu_actor = Soldier.new()
	add_child(menu_actor)
	menu_actor.setup(self, cfg)
	menu_actor.showcase = true
	menu_actor.collision_layer = 0
	menu_actor.global_position = Vector3(0.15, 0.0, 1.35)
	menu_actor.net_pos = menu_actor.global_position
	menu_actor.net_yaw = PI
	menu_actor.yaw = PI
	menu_actor.rotation.y = PI
	if menu_actor.cam != null:
		menu_actor.cam.current = false
	menu_cam.position = Vector3(0.15, 1.62, 3.35)
	menu_cam.look_at(Vector3(0.15, 1.12, 0.4))

func _cleanup_match() -> void:
	for key in soldiers.keys():
		if is_instance_valid(soldiers[key]):
			soldiers[key].queue_free()
	soldiers.clear()
	me = null
	respawn_queue.clear()
	strike_marks.clear()
	used_streaks.clear()
	for h in helis:
		if is_instance_valid(h["node"]):
			h["node"].queue_free()
	helis.clear()
	for g in grenades:
		if is_instance_valid(g):
			g.queue_free()
	grenades.clear()
	if menu_cam != null and is_instance_valid(menu_cam):
		menu_cam.queue_free()
		menu_cam = null
	if menu_actor != null and is_instance_valid(menu_actor):
		menu_actor.queue_free()
	menu_actor = null
	if pause_layer != null and is_instance_valid(pause_layer):
		pause_layer.queue_free()
		pause_layer = null
	time_left = float(Data.MODES[str(Settings.getv("mode"))]["time"])
	score_a = 0
	score_b = 0
	flag_owners = [-1, -1, -1]
	flag_prog = [0.0, 0.0, 0.0]
	end_stats_saved = false

# ---------------------------------------------------------------- menu flow (UI calls)

func start_offline() -> void:
	online = false
	is_host = true
	_start_match(str(Settings.getv("map")), str(Settings.getv("mode")))

func host_game() -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(Net.PORT, Net.MAX_PLAYERS) != OK:
		ui.toast("Could not open port %d - is another host running?" % Net.PORT)
		return
	multiplayer.multiplayer_peer = peer
	online = true
	is_host = true
	_run_upnp_async()
	_start_match(str(Settings.getv("map")), str(Settings.getv("mode")))

func _run_upnp_async() -> void:
	var t := Thread.new()
	t.start(func():
		var res: Array = Net.upnp()
		call_deferred("_upnp_done", res))

func _upnp_done(res: Array) -> void:
	if not online or not is_host:
		return
	if res[0]:
		host_public_ip = str(res[1])
		ui.status_label.text = "LOBBY OPEN  -  your public IP: %s  (port %d)" % [host_public_ip, Net.PORT]
	else:
		host_public_ip = ""
		ui.status_label.text = "LOBBY OPEN on LAN (%s)  -  UPnP failed: %s. Join by LAN IP or forward port %d/UDP." % [Net.local_addresses(), res[2], Net.PORT]

func join_game_str(addr: String) -> void:
	if addr.is_empty():
		ui.toast("Type the host's address first")
		return
	var ip := addr
	var port := Net.PORT
	if addr.contains(":"):
		var parts := addr.split(":")
		ip = parts[0]
		port = int(parts[1])
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, port) != OK:
		ui.toast("Bad address")
		return
	multiplayer.multiplayer_peer = peer
	online = true
	is_host = false
	ui.toast("Connecting to %s ..." % ip)
	my_nick = str(Settings.getv("nick"))

func leave_match() -> void:
	if online and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	online = false
	ui.status_label.text = ""
	_enter_menu()

func quit_game() -> void:
	Settings.save_all()
	get_tree().quit()

func redeploy() -> void:
	if online and not is_host:
		leave_match()
		return
	match_seed = (int(Time.get_unix_time_from_system()) * 31 + 17) % 1000000 + 7
	_start_match(map_id, mode_id)

func ui_scoreboard_request() -> void:
	var rows := []
	for s in soldiers_list():
		rows.append([s.pid, s.nick, s.team, s.kills, s.deaths])
	rows.sort_custom(func(a, b): return int(a[3]) > int(b[3]))
	ui.scoreboard(rows, mode_teams, score_a, score_b, str(Data.MODES[mode_id]["name"]))

func on_setting(key: String) -> void:
	match key:
		"shadows", "quality":
			world.apply_quality()
		"vol_master", "vol_sfx":
			sfx.apply_volumes()
		"fov":
			if me != null and is_instance_valid(me) and me.cam != null:
				me.cam.fov = float(Settings.getv("fov"))
		"fullscreen", "fps_cap", "vsync":
			Settings.apply_window()

# ---------------------------------------------------------------- match start

func _start_match(m: String, md: String) -> void:
	map_id = m
	mode_id = md
	mode_teams = bool(Data.MODES[md]["teams"])
	_cleanup_match()
	world.build(match_seed, map_id, mode_id)
	state = ST_PLAY
	sfx.music_menu(false)
	sfx.amb(true, amb_track_for_map())
	ui.hud_show()
	ui.set_dead(false)
	local_stats = {"kills": 0, "deaths": 0, "best": 0, "caps": 0, "xp": 0}
	var rng := RandomNumberGenerator.new()
	rng.seed = match_seed
	# local player
	var my_team := 0
	var sp := world.spawn_for(my_team, mode_id, rng)
	me = _make_soldier({
		"pid": my_pid, "nick": my_nick, "team": my_team,
		"control": Soldier.CT_LOCAL, "wid": str(Settings.getv("pri")),
		"sec": str(Settings.getv("sec")), "pos": sp,
	})
	# bots
	var n_bots := int(Settings.getv("bots")) if is_host else 0
	var names_pool := Data.BOT_NAMES.duplicate()
	for i in n_bots:
		if names_pool.is_empty():
			break
		var bn: String = names_pool.pop_at(rng.randi() % names_pool.size())
		var bteam := i % 2 if mode_teams else 0
		_make_soldier({
			"pid": -(i + 1), "nick": bn, "team": bteam,
			"control": Soldier.CT_BOT, "wid": Data.PRIMARIES[rng.randi() % Data.PRIMARIES.size()],
			"sec": "pistol", "pos": world.spawn_for(bteam, mode_id, rng),
		})
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.toast("%s  -  %s" % [str(Data.MAPS[map_id]["name"]), str(Data.MODES[mode_id]["name"])])
	if online and is_host:
		_broadcast_roster()

func _make_soldier(cfg: Dictionary) -> Soldier:
	var s := Soldier.new()
	soldiers_root.add_child(s)
	cfg["pos"] = cfg.get("pos", Vector3(0, 0.2, 0))
	s.setup(self, cfg)
	s.global_position = cfg["pos"]
	s.on_spawned(cfg["pos"])
	if s.control == Soldier.CT_BOT:
		s.start_ai()
	soldiers[s.pid] = s
	return s

func soldiers_list() -> Array:
	var out := []
	for key in soldiers.keys():
		if is_instance_valid(soldiers[key]):
			out.append(soldiers[key])
	return out

func _broadcast_roster() -> void:
	if not online:
		return
	for pid in soldiers.keys():
		var s: Soldier = soldiers[pid]
		rpc("net_spawn", [pid, s.global_position.x, s.global_position.y, s.global_position.z, s.team, s.nick])

# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	if shake_t > 0.0:
		shake_t = maxf(shake_t - delta * 2.2, 0.0)
	if state == ST_MENU and menu_cam != null:
		orbit_t += delta
		menu_cam.position = Vector3(0.15 + sin(orbit_t * 0.22) * 0.16, 1.62 + sin(orbit_t * 0.31) * 0.05, 3.35)
		menu_cam.look_at(Vector3(0.15, 1.10 + sin(orbit_t * 0.19) * 0.03, 0.4))
		return
	if state != ST_PLAY:
		return
	# match timer
	time_left -= delta
	if time_left <= 0.0:
		_finish_time_up()
	# respawn queue
	var i := 0
	while i < respawn_queue.size():
		var q: Array = respawn_queue[i]
		q[1] -= delta
		if int(q[0]) == my_pid and me != null:
			ui.set_respawn(float(q[1]), str(q[2]))
		if float(q[1]) <= 0.0:
			_do_respawn(int(q[0]))
			respawn_queue.remove_at(i)
		else:
			i += 1
	# authority ticks
	if is_host or not online:
		_host_flags(delta)
	_tick_strike(delta)
	_tick_helis(delta)
	# network state sync
	net_t -= delta
	if online and net_t <= 0.0:
		net_t = 0.05
		_send_states()
	# ui extras
	ui.spread_px = 6.0
	if me != null and is_instance_valid(me) and me.alive:
		ui.spread_px = 6.0 + me.cur_spread() * 5.5
		if me.hp <= 0.0:
			pass
	# grenades bookkeeping
	var gi := grenades.size() - 1
	while gi >= 0:
		var g = grenades[gi]
		if not is_instance_valid(g):
			grenades.remove_at(gi)
		elif float(g.get_meta("fuse")) <= 0.0:
			if is_host or not online:
				_explode(g.global_position, 7.0, 120.0, int(g.get_meta("owner_pid")))
			else:
				_explode_visual_only(g.global_position)
			g.queue_free()
			grenades.remove_at(gi)
		gi -= 1

# ---------------------------------------------------------------- authority: flags

func flag_targets() -> Array:
	var out := []
	for p in world.flag_defs:
		out.append(p)
	return out

func _host_flags(delta: float) -> void:
	if mode_id != "dom":
		return
	for f in 3:
		var fp: Vector3 = world.flag_defs[f]
		var ca := 0
		var cb := 0
		for s in soldiers_list():
			if not s.alive:
				continue
			var d2 := Vector2(s.global_position.x - fp.x, s.global_position.z - fp.z).length()
			if d2 < FLAG_RADIUS:
				if s.team == 0:
					ca += 1
				else:
					cb += 1
		var dir := 0.0
		if ca > 0 and cb == 0:
			dir = 1.0
		elif cb > 0 and ca == 0:
			dir = -1.0
		if dir != 0.0:
			flag_prog[f] = clampf(flag_prog[f] + dir * delta / FLAG_CAP_T, -1.0, 1.0)
			var own: int = flag_owners[f]
			if flag_prog[f] >= 1.0 and own != 0:
				flag_owners[f] = 0
				flag_prog[f] = 1.0
				_on_flag_captured(f, 0)
			elif flag_prog[f] <= -1.0 and own != 1:
				flag_owners[f] = 1
				flag_prog[f] = 1.0
				_on_flag_captured(f, 1)
			elif own == 0 and flag_prog[f] < 0.0:
				flag_owners[f] = -1
			elif own == 1 and flag_prog[f] > 0.0:
				flag_owners[f] = -1
		else:
			# contested: nothing changes
			pass
	flag_tick_t -= delta
	if flag_tick_t <= 0.0:
		flag_tick_t = FLAG_TICK
		for f in 3:
			if flag_owners[f] == 0:
				score_a += 1
			elif flag_owners[f] == 1:
				score_b += 1
		_check_win()
		_sync_score()

func _on_flag_captured(f: int, team: int) -> void:
	world.set_flag_owner(f, team)
	sfx.flag()
	var who := "TASKFORCE" if team == 0 else "OPFOR"
	_feed(2, "%s captured %s" % [who, "ABC"[f]])
	if me != null and is_instance_valid(me) and me.team == team:
		local_stats["caps"] += 1
		ui.killpop(25, "FLAG CAPTURED")
	if online and is_host:
		rpc("net_event", [Net.EV_FLAG, f, team, 0, 0])

# ---------------------------------------------------------------- authority: streaks / strike / heli

func streaks_armed() -> Dictionary:
	var out := {}
	if me == null or not is_instance_valid(me):
		return out
	var used: Array = used_streaks.get(my_pid, [])
	for i in Data.STREAKS.size():
		out[i] = me.streak >= int(Data.STREAKS[i]["need"]) and not used.has(i)
	return out

func try_streak(pid: int, idx: int) -> void:
	if pid != my_pid or me == null or not is_instance_valid(me) or not me.alive:
		return
	if idx < 0 or idx >= Data.STREAKS.size():
		return
	var armed: Dictionary = streaks_armed()
	if not bool(armed.get(idx, false)):
		return
	_use_streak(pid, idx)
	if online and not is_host:
		rpc_id(1, "net_streak_req", idx)
	if online and is_host:
		rpc("net_event", [Net.EV_STREAK, pid, idx, 0, 0])

func _use_streak(pid: int, idx: int) -> void:
	var used: Array = used_streaks.get(pid, [])
	if used.has(idx):
		return
	used.append(idx)
	used_streaks[pid] = used
	var sid: String = str(Data.STREAKS[idx]["id"])
	_feed(2, "%s called in %s" % [_name_of(pid), str(Data.STREAKS[idx]["name"])])
	if pid == my_pid:
		ui.toast("%s READY" % str(Data.STREAKS[idx]["name"]))
	match sid:
		"ammo":
			if pid == my_pid and me != null and is_instance_valid(me):
				me.give_ammo()
				ui.toast("AMMUNITION RESUPPLIED")
			if online and is_host:
				rpc("net_event", [Net.EV_AMMO, pid, 0, 0, 0])
		"uav":
			var key := pid if not mode_teams else _team_of(pid)
			uav_until[key] = Time.get_ticks_msec() + 25000
			sfx.uav_ping()
			if online and is_host:
				rpc("net_event", [Net.EV_UAV, _team_of(pid), 25000, pid, 0])
		"strike":
			if pid == my_pid and me != null and is_instance_valid(me) and me.alive:
				var target := _aim_ground_point()
				_schedule_strike(target, 0)
				if online and is_host:
					rpc("net_event", [Net.EV_STRIKE, 0, target.x, target.y, target.z])
		"heli":
			_spawn_heli(_team_of(pid), pid)
			if online and is_host:
				rpc("net_event", [Net.EV_HELI, _team_of(pid), 40000, pid, 0])

func _team_of(pid: int) -> int:
	if soldiers.has(pid):
		return soldiers[pid].team
	return 0

func _name_of(pid: int) -> String:
	if soldiers.has(pid) and is_instance_valid(soldiers[pid]):
		return str(soldiers[pid].nick)
	return "???"

func _aim_ground_point() -> Vector3:
	if me == null or not is_instance_valid(me):
		return Vector3.ZERO
	var space := get_world_3d().direct_space_state
	var from: Vector3 = me.eye_pos()
	var dir: Vector3 = me.aim_dir()
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 400.0, 1)
	var hit := space.intersect_ray(q)
	if hit.has("position"):
		return hit["position"]
	return from + dir * 60.0

func _schedule_strike(target: Vector3, team: int) -> void:
	var dir := Vector3.RIGHT.rotated(Vector3.UP, randf_range(0, TAU))
	for i in 7:
		var t := 1.2 + i * 0.22
		var p := target - dir * 30.0 + dir * (i * 9.0) + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		p.y = 0.2
		strike_marks.append([t, p])
	shake(0.5)

func _tick_strike(delta: float) -> void:
	var i := strike_marks.size() - 1
	while i >= 0:
		var sm: Array = strike_marks[i]
		sm[0] -= delta
		if float(sm[0]) <= 0.0:
			_explode(sm[1], 10.0, 155.0, -999)
			strike_marks.remove_at(i)
		i -= 1

func _spawn_heli(team: int, pid: int) -> void:
	var node := Node3D.new()
	fx_node.add_child(node)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.2, 1.4, 5.0)
	body.mesh = bm
	body.material_override = StandardMaterial3D.new()
	body.material_override.albedo_color = Color(0.22, 0.24, 0.26)
	node.add_child(body)
	var tail := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.4, 0.5, 3.4)
	tail.mesh = tm
	tail.material_override = body.material_override
	tail.position = Vector3(0, 0.3, 3.6)
	node.add_child(tail)
	var rotor := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(11.0, 0.06, 0.5)
	rotor.mesh = rm
	rotor.material_override = body.material_override
	rotor.position = Vector3(0, 0.9, 0)
	node.add_child(rotor)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.5, 0.6, 1.0)
	lamp.omni_range = 30.0
	lamp.light_energy = 1.4
	node.add_child(lamp)
	helis.append({"node": node, "rotor": rotor, "team": team, "t": 40.0, "fire_t": 0.0, "ang": randf_range(0, TAU), "pid": pid})
	_feed(2, "Attack helicopter inbound")

func _tick_helis(delta: float) -> void:
	var i := helis.size() - 1
	while i >= 0:
		var h: Dictionary = helis[i]
		h["t"] -= delta
		if float(h["t"]) <= 0.0 or not is_instance_valid(h["node"]):
			if is_instance_valid(h["node"]):
				h["node"].queue_free()
			helis.remove_at(i)
			continue
		h["ang"] += delta * 0.35
		var r := world.size * 0.3
		var pos := Vector3(cos(float(h["ang"])) * r, 26.0, sin(float(h["ang"])) * r)
		var node: Node3D = h["node"]
		node.global_position = node.global_position.lerp(pos, clampf(delta * 1.5, 0.0, 1.0))
		var rotor: MeshInstance3D = h["rotor"]
		rotor.rotate_y(delta * 24.0)
		h["fire_t"] -= delta
		if float(h["fire_t"]) <= 0.0:
			h["fire_t"] = 0.14
			_heli_fire(h, is_host or not online)

func _heli_fire(h: Dictionary, auth: bool) -> void:
	var from: Vector3 = h["node"].global_position
	var best = null
	var bd := 1e9
	for s in soldiers_list():
		if not s.alive or s.team == int(h["team"]):
			continue
		var d: float = s.global_position.distance_to(from)
		if d < bd and d < 90.0:
			bd = d
			best = s
	if best == null:
		return
	var aim: Vector3 = best.global_position + Vector3(0, 0.2, 0) + Vector3(randf_range(-1.2, 1.2), randf_range(-0.5, 0.5), randf_range(-1.2, 1.2))
	fx_tracer(from, aim, Color(1.0, 0.7, 0.3))
	sfx.shot(0, from, fx_node, true)
	if auth:
		report_hit(best.pid, 9.0, int(h["pid"]), false, "heli")
	if randf() < 0.35:
		fx_impact(aim + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), Vector3.UP)

# ---------------------------------------------------------------- damage (authority)

func report_hit(victim_pid: int, dmg: float, attacker_pid: int, hs: bool, wname: String) -> void:
	if not soldiers.has(victim_pid):
		return
	if online and not is_host:
		if attacker_pid == my_pid and victim_pid != my_pid:
			sfx.hit(hs)
			ui.hitmarker(hs)
		rpc_id(1, "net_hit", [victim_pid, dmg, attacker_pid, hs, wname])
		return
	_apply_damage(victim_pid, clampf(dmg, 0.0, 400.0), attacker_pid, hs, wname)

@rpc("any_peer", "call_remote", "reliable")
func net_hit(a: Array) -> void:
	if not is_host:
		return
	var sender := multiplayer.get_remote_sender_id()
	var victim_pid := int(a[0])
	var attacker_pid := int(a[2])
	if attacker_pid != sender:
		return  # anti-spoof: you may only claim your own hits
	_apply_damage(victim_pid, clampf(float(a[1]), 0.0, 400.0), attacker_pid, bool(a[3]), str(a[4]))

func _apply_damage(victim_pid: int, dmg: float, attacker_pid: int, hs: bool, wname: String) -> void:
	if not soldiers.has(victim_pid):
		return
	var v: Soldier = soldiers[victim_pid]
	if not is_instance_valid(v) or not v.alive:
		return
	if v.spawn_shield > 0.0 and attacker_pid != victim_pid:
		return
	if soldiers.has(attacker_pid) and is_instance_valid(soldiers[attacker_pid]):
		soldiers[attacker_pid].spawn_shield = 0.0
	v.hp -= dmg
	var from_pos: Vector3 = v.global_position
	if soldiers.has(attacker_pid) and is_instance_valid(soldiers[attacker_pid]):
		from_pos = soldiers[attacker_pid].global_position
	v.on_damaged(dmg, from_pos)
	if attacker_pid == my_pid and me != null and is_instance_valid(me) and victim_pid != my_pid:
		sfx.hit(hs)
		ui.hitmarker(hs)
	if v.hp <= 0.0:
		_kill(victim_pid, attacker_pid, hs, wname)
	# sync victim hp if victim is remote
	if online and is_host and victim_pid != 1:
		rpc_id(victim_pid, "net_you_hp", [maxf(v.hp, 0.0)])

@rpc("authority", "call_remote", "unreliable_ordered")
func net_you_hp(a: Array) -> void:
	if me != null and is_instance_valid(me) and not is_host:
		me.hp = float(a[0])

func _kill(victim_pid: int, killer_pid: int, hs: bool, wname: String) -> void:
	var v: Soldier = soldiers.get(victim_pid)
	if v == null or not is_instance_valid(v):
		return
	v.die()
	var killer_name := _name_of(killer_pid)
	if killer_pid != victim_pid and soldiers.has(killer_pid) and is_instance_valid(soldiers[killer_pid]):
		var k: Soldier = soldiers[killer_pid]
		k.kills += 1
		k.streak += 1
		_check_streak_ready(k)
	if mode_id == "tdm":
		if mode_teams:
			if killer_pid != victim_pid:
				if _team_of(killer_pid) == 0:
					score_a += 1
				else:
					score_b += 1
		else:
			if killer_pid == victim_pid:
				if _team_of(victim_pid) == 0:
					score_a = maxi(score_a - 1, 0)
				else:
					score_b = maxi(score_b - 1, 0)
			else:
				if _team_of(killer_pid) == 0:
					score_a += 1
				else:
					score_b += 1
	_check_win()
	_sync_score()
	var wlabel: String = "KNIFE" if wname == "melee" else ("HELLFIRE" if wname == "heli" else "FRAG" if wname == "frag" else str(Data.WEAPONS[wname]["name"]) if Data.WEAPONS.has(wname) else wname.to_upper())
	var feed_text := "%s   %s   %s" % [killer_name, wlabel, _name_of(victim_pid)]
	var kind := 0 if _team_of(killer_pid) == 0 else 1
	_feed(kind, ("[HEADSHOT] " if hs else "") + feed_text)
	if killer_pid == my_pid and victim_pid != my_pid:
		sfx.kill_confirm()
		local_stats["kills"] += 1
		local_stats["best"] = maxi(local_stats["best"], me.streak if me != null else 0)
		ui.killpop(125 if hs else 100, "HEADSHOT - ELIMINATED" if hs else "ELIMINATED")
	if victim_pid == my_pid:
		local_stats["deaths"] += 1
	respawn_queue.append([victim_pid, RESPAWN_T, killer_name if killer_pid != victim_pid else "THE FALL"])
	if online and is_host:
		rpc("net_kill", [victim_pid, killer_pid, hs, wname])

func _check_streak_ready(s: Soldier) -> void:
	for i in Data.STREAKS.size():
		if s.streak == int(Data.STREAKS[i]["need"]):
			if s.pid == my_pid:
				sfx.streak_ready()
				ui.toast("%s AVAILABLE  -  PRESS %d" % [str(Data.STREAKS[i]["name"]), i + 3])

@rpc("authority", "call_remote", "reliable")
func net_kill(a: Array) -> void:
	if is_host:
		return
	var victim_pid := int(a[0])
	var killer_pid := int(a[1])
	if not soldiers.has(victim_pid):
		return
	var v: Soldier = soldiers[victim_pid]
	if is_instance_valid(v) and v.alive:
		v.die()
	var killer_name := _name_of(killer_pid)
	var killer_streak := 0
	if killer_pid != victim_pid and soldiers.has(killer_pid) and is_instance_valid(soldiers[killer_pid]):
		var k: Soldier = soldiers[killer_pid]
		k.kills += 1
		k.streak += 1
		killer_streak = k.streak
	if killer_pid == my_pid and victim_pid != my_pid:
		sfx.kill_confirm()
		local_stats["kills"] += 1
		local_stats["best"] = maxi(local_stats["best"], killer_streak)
		ui.killpop(125 if bool(a[2]) else 100, "HEADSHOT - ELIMINATED" if bool(a[2]) else "ELIMINATED")
	if victim_pid == my_pid:
		local_stats["deaths"] += 1
	respawn_queue.append([victim_pid, RESPAWN_T, killer_name])
	var wname := str(a[3])
	var wlabel: String = "KNIFE" if wname == "melee" else str(Data.WEAPONS[wname]["name"]) if Data.WEAPONS.has(wname) else wname.to_upper()
	_feed(0 if _team_of(killer_pid) == 0 else 1, ("%s   %s   %s" % [killer_name, wlabel, _name_of(victim_pid)]))

@rpc("any_peer", "call_remote", "unreliable_ordered")
func net_state(a: Array) -> void:
	var pid := int(a[0])
	if online and is_host:
		if soldiers.has(pid) and is_instance_valid(soldiers[pid]) and soldiers[pid].control != Soldier.CT_LOCAL:
			soldiers[pid].net_apply_state(a)
			rpc("net_state", a)
	elif not is_host:
		if soldiers.has(pid) and is_instance_valid(soldiers[pid]):
			soldiers[pid].net_apply_state(a)

func amb_track_for_map() -> String:
	if map_id == "yard":
		return "amb_industrial"
	if map_id == "rubble":
		return "amb_rubble"
	return "amb"

func _send_states() -> void:
	if not online:
		return
	if me != null and is_instance_valid(me):
		var arr: Array = me.net_send_state()
		if is_host:
			rpc("net_state", arr)
		else:
			rpc_id(1, "net_state", arr)
	if is_host:
		for s in soldiers_list():
			if s.control == Soldier.CT_BOT:
				rpc("net_state", s.net_send_state())

# ---------------------------------------------------------------- respawns

func _do_respawn(pid: int) -> void:
	if not soldiers.has(pid):
		return
	var s: Soldier = soldiers[pid]
	if not is_instance_valid(s):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Time.get_unix_time_from_system() * 1000.0) + pid
	var pos := world.spawn_for(s.team, mode_id, rng)
	s.on_spawned(pos)
	used_streaks[pid] = []
	if pid == my_pid:
		ui.set_dead(false)
	if online and is_host:
		rpc("net_spawn", [pid, pos.x, pos.y, pos.z, s.team, s.nick])

@rpc("authority", "call_remote", "reliable")
func net_spawn(a: Array) -> void:
	if is_host:
		return
	var pid := int(a[0])
	var pos := Vector3(float(a[1]), float(a[2]), float(a[3]))
	var team := int(a[4])
	var nick := str(a[5])
	if soldiers.has(pid) and is_instance_valid(soldiers[pid]):
		var s: Soldier = soldiers[pid]
		s.team = team
		s.nick = nick
		s.on_spawned(pos)
	else:
		_make_soldier({"pid": pid, "nick": nick, "team": team, "control": Soldier.CT_REMOTE if pid != my_pid else Soldier.CT_LOCAL, "wid": "ar", "sec": "pistol", "pos": pos})

# ---------------------------------------------------------------- win / end

func _check_win() -> void:
	var limit := int(Data.MODES[mode_id]["limit"])
	if mode_id == "ffa":
		for s in soldiers_list():
			if s.kills >= limit:
				_end_match(s.pid, "%s WINS" % s.nick.to_upper())
				return
	else:
		if score_a >= limit:
			_end_match(0, "TASKFORCE WINS")
		elif score_b >= limit:
			_end_match(1, "OPFOR WINS")

func _finish_time_up() -> void:
	time_left = 0.0
	if mode_id == "ffa":
		var best = null
		for s in soldiers_list():
			if best == null or s.kills > best.kills:
				best = s
		_end_match(best.pid if best != null else 0, "%s WINS" % (best.nick.to_upper() if best != null else "NOBODY"))
	else:
		if score_a == score_b:
			_end_match(-1, "DRAW")
		else:
			_end_match(0 if score_a > score_b else 1, "TASKFORCE WINS" if score_a > score_b else "OPFOR WINS")

func _end_match(win_team: int, title: String) -> void:
	if state == ST_END:
		return
	state = ST_END
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var won := false
	if mode_id == "ffa":
		won = win_team == my_pid
	else:
		won = win_team == me.team if me != null else false
	var body := "KILLS %d   -   DEATHS %d   -   BEST STREAK %d   -   CAPS %d\nXP EARNED %d" % [
		local_stats["kills"], local_stats["deaths"], local_stats["best"], local_stats["caps"], _xp_earned(won)]
	if online and is_host:
		rpc("net_event", [Net.EV_MATCHEND, win_team, 0, 0, 0])
	if not end_stats_saved:
		end_stats_saved = true
		Settings.add_career(local_stats["kills"], local_stats["deaths"], _xp_earned(won), won, local_stats["best"])
	ui.match_end(won, title, body)

func _xp_earned(won: bool) -> int:
	return local_stats["kills"] * 100 + local_stats["caps"] * 50 + (300 if won else 50)

@rpc("authority", "call_remote", "reliable")
func net_match_end(a: Array) -> void:
	if is_host:
		return
	var win_team := int(a[0])
	var won := false
	if mode_id == "ffa":
		won = win_team == my_pid
	else:
		won = win_team == me.team if me != null else false
	_end_match_remote(win_team, won)

func _end_match_remote(win_team: int, won: bool) -> void:
	if state == ST_END:
		return
	state = ST_END
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var body := "KILLS %d   -   DEATHS %d\nXP EARNED %d" % [local_stats["kills"], local_stats["deaths"], _xp_earned(won)]
	if not end_stats_saved:
		end_stats_saved = true
		Settings.add_career(local_stats["kills"], local_stats["deaths"], _xp_earned(won), won, local_stats["best"])
	ui.match_end(won, "VICTORY" if won else "DEFEAT", body)

# ---------------------------------------------------------------- FX / weapons entities

func shake(amount: float) -> void:
	shake_t = minf(shake_t + amount * float(Settings.getv("shake")), 1.4)

func fx_tracer(a: Vector3, b: Vector3, col: Color) -> void:
	var dist := a.distance_to(b)
	if dist < 0.5:
		return
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.035, 0.035, dist)
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	fx_node.add_child(mi)
	mi.global_position = (a + b) * 0.5
	if not mi.global_position.is_equal_approx(a):
		mi.look_at(a, Vector3.UP)
	get_tree().create_timer(0.07).timeout.connect(mi.queue_free)

func fx_muzzle(pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.14
	mesh.height = 0.28
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.85, 0.4, 0.9)
	mi.material_override = m
	fx_node.add_child(mi)
	mi.global_position = pos
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 1.8, 0.05)
	tw.tween_property(mi, "transparency", 1.0, 0.05)
	tw.chain().tween_callback(mi.queue_free)

func fx_impact(pos: Vector3, normal: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 8
	p.lifetime = 0.35
	p.explosiveness = 1.0
	p.direction = normal
	p.spread = 55.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 0.9
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color(0.9, 0.85, 0.7)
	p.mesh = BoxMesh.new()
	(p.mesh as BoxMesh).size = Vector3(0.05, 0.05, 0.05)
	p.material_override = pm
	fx_node.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(0.6).timeout.connect(p.queue_free)
	# bullet hole
	var hole := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.12, 0.12)
	hole.mesh = qm
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.albedo_color = Color(0.05, 0.05, 0.05, 0.85)
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hole.material_override = hm
	fx_node.add_child(hole)
	hole.global_position = pos + normal * 0.012
	if normal.length() > 0.1:
		var up := Vector3.UP if absf(normal.normalized().y) < 0.95 else Vector3.RIGHT
		hole.look_at(pos + normal, up)
	get_tree().create_timer(9.0).timeout.connect(hole.queue_free)
	if randf() < 0.22:
		sfx.ricochet(pos, fx_node)

func fx_blood(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 12
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -16, 0)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color(0.6, 0.06, 0.05)
	p.mesh = BoxMesh.new()
	(p.mesh as BoxMesh).size = Vector3(0.06, 0.06, 0.06)
	p.material_override = pm
	fx_node.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(0.8).timeout.connect(p.queue_free)

func _explode(pos: Vector3, radius: float, dmg: float, owner_pid: int, broadcast: bool = true) -> void:
	if online and is_host and broadcast:
		rpc("net_event", [Net.EV_EXPLODE, pos.x, pos.y, pos.z])
	sfx.explosion(pos, fx_node)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.25)
	l.omni_range = radius * 3.0
	l.light_energy = 3.0
	fx_node.add_child(l)
	l.global_position = pos + Vector3(0, 1.5, 0)
	get_tree().create_timer(0.35).timeout.connect(l.queue_free)
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 40
	p.lifetime = 0.9
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 14.0
	p.gravity = Vector3(0, -9, 0)
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.6
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color(1.0, 0.55, 0.2, 0.9)
	p.mesh = BoxMesh.new()
	(p.mesh as BoxMesh).size = Vector3(0.3, 0.3, 0.3)
	p.material_override = pm
	fx_node.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.4).timeout.connect(p.queue_free)
	var smoke := CPUParticles3D.new()
	smoke.one_shot = true
	smoke.amount = 20
	smoke.lifetime = 1.6
	smoke.explosiveness = 1.0
	smoke.direction = Vector3.UP
	smoke.spread = 30.0
	smoke.initial_velocity_min = 2.0
	smoke.initial_velocity_max = 5.0
	smoke.gravity = Vector3(0, 1.5, 0)
	smoke.scale_amount_min = 2.0
	smoke.scale_amount_max = 4.5
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0.2, 0.2, 0.2, 0.5)
	smoke.mesh = BoxMesh.new()
	(smoke.mesh as BoxMesh).size = Vector3(0.5, 0.5, 0.5)
	smoke.material_override = sm
	fx_node.add_child(smoke)
	smoke.global_position = pos
	smoke.emitting = true
	get_tree().create_timer(2.2).timeout.connect(smoke.queue_free)
	# shake by proximity
	if me != null and is_instance_valid(me):
		var d: float = me.global_position.distance_to(pos)
		shake(clampf(1.4 - d * 0.03, 0.0, 1.2))
	# authoritative damage
	if (is_host or not online) and dmg > 0.0:
		for s in soldiers_list():
			if not s.alive:
				continue
			var d2: float = s.global_position.distance_to(pos)
			if d2 < radius:
				report_hit(s.pid, dmg * (1.0 - d2 / radius) + 15.0, owner_pid, false, "frag")

func _explode_visual_only(pos: Vector3) -> void:
	_explode(pos, 7.0, 0.0, -999, false)

func spawn_grenade(pid: int, from: Vector3, dir: Vector3, power: float) -> void:
	var g := RigidBody3D.new()
	var mesh := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	mesh.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.3, 0.16)
	mesh.material_override = m
	g.add_child(mesh)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.09
	cs.shape = sh
	g.add_child(cs)
	g.mass = 0.4
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.35
	pm.friction = 0.8
	g.physics_material_override = pm
	g.collision_layer = 4
	g.collision_mask = 1
	fx_node.add_child(g)
	g.global_position = from + dir * 0.5
	g.linear_velocity = dir * power + Vector3(0, 2.5, 0)
	g.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	g.set_meta("fuse", 2.6)
	g.set_meta("owner_pid", pid)
	g.contact_monitor = true
	g.max_contacts_reported = 4
	g.body_entered.connect(func(_b: Node):
		if g.linear_velocity.length() > 2.5:
			sfx.bounce(g.global_position, fx_node))
	grenades.append(g)
	if online and not is_host:
		rpc_id(1, "net_grenade", [pid, from, dir, power])
	if online and is_host:
		rpc("net_grenade", [pid, from, dir, power])

@rpc("any_peer", "call_remote", "reliable")
func net_grenade(a: Array) -> void:
	if not is_host:
		return
	var pid := int(a[0])
	var from: Vector3 = a[1]
	var dir: Vector3 = a[2]
	var power := float(a[3])
	var g := RigidBody3D.new()
	var mesh := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	mesh.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.3, 0.16)
	mesh.material_override = m
	g.add_child(mesh)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.09
	cs.shape = sh
	g.add_child(cs)
	g.collision_layer = 4
	g.collision_mask = 1
	fx_node.add_child(g)
	g.global_position = from + dir * 0.5
	g.linear_velocity = dir * power + Vector3(0, 2.5, 0)
	g.set_meta("fuse", 2.6)
	g.set_meta("owner_pid", pid)
	g.contact_monitor = true
	g.max_contacts_reported = 4
	g.body_entered.connect(func(_b: Node):
		if g.linear_velocity.length() > 2.5:
			sfx.bounce(g.global_position, fx_node))
	grenades.append(g)

# ---------------------------------------------------------------- feed / events

func _feed(kind: int, text: String) -> void:
	ui.feed(kind, text)

@rpc("authority", "call_remote", "reliable")
func net_event(a: Array) -> void:
	if is_host:
		return
	var kind := int(a[0])
	match kind:
		Net.EV_UAV:
			uav_until[int(a[1]) if mode_teams else int(a[3])] = Time.get_ticks_msec() + int(a[2])
			sfx.uav_ping()
			_feed(3, "UAV online")
		Net.EV_STRIKE:
			_schedule_strike_visual(Vector3(float(a[2]), float(a[3]), float(a[4])))
		Net.EV_HELI:
			_spawn_heli_remote(int(a[1]), int(a[2]))
		Net.EV_STREAK:
			var pid := int(a[1])
			var idx := int(a[2])
			var used: Array = used_streaks.get(pid, [])
			if not used.has(idx):
				used.append(idx)
				used_streaks[pid] = used
			_feed(2, "%s called in %s" % [_name_of(pid), str(Data.STREAKS[idx]["name"])])
		Net.EV_FLAG:
			var f := int(a[1])
			var team := int(a[2])
			flag_owners[f] = team
			flag_prog[f] = 1.0
			world.set_flag_owner(f, team)
			sfx.flag()
			_feed(2, "%s captured %s" % ["TASKFORCE" if team == 0 else "OPFOR", "ABC"[f]])
		Net.EV_AMMO:
			if int(a[1]) == my_pid and me != null and is_instance_valid(me):
				me.give_ammo()
				ui.toast("AMMUNITION RESUPPLIED")
		Net.EV_EXPLODE:
			_explode(Vector3(float(a[1]), float(a[2]), float(a[3])), 9.0, 0.0, -999, false)
		Net.EV_MATCHEND:
			net_match_end(a)

func _schedule_strike_visual(target: Vector3) -> void:
	var dir := Vector3.RIGHT.rotated(Vector3.UP, randf_range(0, TAU))
	for i in 7:
		var p := target - dir * 30.0 + dir * (i * 9.0) + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		p.y = 0.2
		strike_marks.append([1.2 + i * 0.22, p])
	shake(0.5)

func _spawn_heli_remote(team: int, pid: int) -> void:
	var node := Node3D.new()
	fx_node.add_child(node)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.2, 1.4, 5.0)
	body.mesh = bm
	body.material_override = StandardMaterial3D.new()
	body.material_override.albedo_color = Color(0.22, 0.24, 0.26)
	node.add_child(body)
	var rotor := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(11.0, 0.06, 0.5)
	rotor.mesh = rm
	rotor.material_override = body.material_override
	rotor.position = Vector3(0, 0.9, 0)
	node.add_child(rotor)
	helis.append({"node": node, "rotor": rotor, "team": team, "t": 40.0, "fire_t": 0.0, "ang": randf_range(0, TAU), "pid": pid})
	_feed(2, "Attack helicopter inbound")

func uav_active_for(sold) -> bool:
	if sold == null or not is_instance_valid(sold):
		return false
	var key: int = sold.pid if not mode_teams else sold.team
	return int(uav_until.get(key, 0)) > Time.get_ticks_msec()

# ---------------------------------------------------------------- networking plumbing

func _on_peer_connected(pid: int) -> void:
	if is_host:
		_feed(3, "Player connecting...")

func _on_peer_disconnected(pid: int) -> void:
	if is_host:
		if soldiers.has(pid):
			_feed(3, "%s left the match" % _name_of(pid))
			soldiers[pid].queue_free()
			soldiers.erase(pid)
			if online:
				rpc("net_leave", pid)

@rpc("authority", "call_remote", "reliable")
func net_leave(pid: int) -> void:
	if soldiers.has(pid) and is_instance_valid(soldiers[pid]):
		soldiers[pid].queue_free()
		soldiers.erase(pid)

func _on_connected_ok() -> void:
	my_pid = multiplayer.get_unique_id()
	rpc_id(1, "net_register", my_nick, str(Settings.getv("pri")), str(Settings.getv("sec")))

func _on_connected_fail() -> void:
	ui.toast("Connection failed - check the address and that the host has port 7070 open")
	online = false
	multiplayer.multiplayer_peer = null

func _on_server_gone() -> void:
	ui.toast("Host closed the match")
	leave_match()

@rpc("any_peer", "call_remote", "reliable")
func net_register(nick: String, pri: String, sec: String) -> void:
	if not is_host:
		return
	var pid := multiplayer.get_remote_sender_id()
	if soldiers.size() >= 12:
		return
	_make_soldier({
		"pid": pid, "nick": nick, "team": 1 if soldiers.size() % 2 == 1 else 0,
		"control": Soldier.CT_REMOTE, "wid": pri, "sec": sec,
		"pos": world.spawn_for(0, mode_id, RandomNumberGenerator.new()),
	})
	var roster := []
	for s in soldiers_list():
		roster.append([s.pid, s.nick, s.team, s.kills, s.deaths])
	var flags := []
	for f in 3:
		flags.append([flag_owners[f], flag_prog[f]])
	rpc_id(pid, "net_init", [match_seed, map_id, mode_id, score_a, score_b, time_left, roster, flags])
	rpc("net_spawn", [pid, soldiers[pid].global_position.x, soldiers[pid].global_position.y, soldiers[pid].global_position.z, soldiers[pid].team, nick])
	_feed(3, "%s joined the fight" % nick)

@rpc("authority", "call_remote", "reliable")
func net_init(a: Array) -> void:
	if is_host:
		return
	match_seed = int(a[0])
	map_id = str(a[1])
	mode_id = str(a[2])
	mode_teams = bool(Data.MODES[mode_id]["teams"])
	score_a = int(a[3])
	score_b = int(a[4])
	time_left = float(a[5])
	_cleanup_match()
	world.build(match_seed, map_id, mode_id)
	state = ST_PLAY
	sfx.music_menu(false)
	sfx.amb(true, amb_track_for_map())
	ui.hud_show()
	ui.set_dead(false)
	var roster: Array = a[6]
	for r in roster:
		var pid := int(r[0])
		var ctrl := Soldier.CT_REMOTE
		if pid == my_pid:
			ctrl = Soldier.CT_LOCAL
		elif pid < 0:
			ctrl = Soldier.CT_BOT
		_make_soldier({"pid": pid, "nick": str(r[1]), "team": int(r[2]), "control": ctrl, "wid": "ar", "sec": "pistol", "pos": Vector3(0, 0.2, 0)})
		if ctrl == Soldier.CT_BOT:
			soldiers[pid].start_ai()
	if soldiers.has(my_pid) and is_instance_valid(soldiers[my_pid]):
		me = soldiers[my_pid]
	if me != null and is_instance_valid(me):
		me.wid = str(Settings.getv("pri"))
		me.wid_sec = str(Settings.getv("sec"))
		me.on_spawned(world.spawn_for(me.team, mode_id, RandomNumberGenerator.new()))
	var flags: Array = a[7]
	for f in 3:
		flag_owners[f] = int(flags[f][0])
		flag_prog[f] = float(flags[f][1])
		world.set_flag_owner(f, flag_owners[f])
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.toast("JOINED  -  %s  -  %s" % [str(Data.MAPS[map_id]["name"]), str(Data.MODES[mode_id]["name"])])

@rpc("authority", "call_remote", "reliable")
func net_score(a: Array) -> void:
	if is_host:
		return
	score_a = int(a[0])
	score_b = int(a[1])
	time_left = float(a[2])

func _sync_score() -> void:
	update_scores()
	if online and is_host:
		rpc("net_score", [score_a, score_b, time_left])

@rpc("any_peer", "call_remote", "reliable")
func net_streak_req(idx: int) -> void:
	if not is_host:
		return
	var pid := multiplayer.get_remote_sender_id()
	if not soldiers.has(pid):
		return
	var s: Soldier = soldiers[pid]
	if s.streak < int(Data.STREAKS[idx]["need"]):
		return
	var used: Array = used_streaks.get(pid, [])
	if used.has(idx):
		return
	_use_streak(pid, idx)
	rpc("net_event", [Net.EV_STREAK, pid, idx, 0, 0])

@rpc("any_peer", "call_remote", "unreliable_ordered")
func net_shot(a: Array) -> void:
	var pid := int(a[0])
	if online and is_host:
		rpc("net_shot", a)
	if soldiers.has(pid) and is_instance_valid(soldiers[pid]) and pid != my_pid:
		soldiers[pid].remote_shot(a[1], a[2])

# ---------------------------------------------------------------- score hud + input

func update_scores() -> void:
	if ui == null:
		return
	ui.score_a_label.text = str(score_a)
	ui.score_b_label.text = str(score_b)
	var t := maxi(int(time_left), 0)
	ui.timer_label.text = "%d:%02d" % [t / 60, t % 60]
	ui.score_a_label.visible = mode_teams
	ui.score_b_label.visible = mode_teams
	if not mode_teams and me != null and is_instance_valid(me):
		var best := 0
		for s in soldiers_list():
			if s.pid != my_pid:
				best = maxi(best, s.kills)
		ui.ffa_label.text = "YOU %d   -   BEST %d" % [me.kills, maxi(best, me.kills)]
	else:
		ui.ffa_label.text = ""

func _unhandled_input(event: InputEvent) -> void:
	# key rebinding
	if Settings.rebind_wait != "":
		if event is InputEventKey and event.pressed:
			Settings.K[Settings.rebind_wait] = event.keycode
			Settings.save_all()
			Settings.rebind_wait = ""
			ui.menu_settings()
			ui.toast("Key bound")
			get_viewport().set_input_as_handled()
		return
	# esc pause
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if state == ST_PLAY:
			_toggle_pause()
			get_viewport().set_input_as_handled()
		return
	# mouse capture toggle
	if event is InputEventMouseButton and event.pressed and state == ST_PLAY and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _toggle_pause() -> void:
	paused = false if pause_layer != null else true
	if pause_layer != null:
		pause_layer.queue_free()
		pause_layer = null
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause_layer = CanvasLayer.new()
	pause_layer.layer = 20
	add_child(pause_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = 48
	panel.offset_right = 348
	panel.offset_top = -170
	panel.offset_bottom = 170
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.04, 0.05, 0.06, 0.94)
	psb.border_color = Color(1, 1, 1, 0.10)
	psb.set_border_width_all(1)
	psb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", psb)
	pause_layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var t := Label.new()
	t.text = "PAUSED"
	t.add_theme_font_size_override("font_size", 30)
	t.add_theme_color_override("font_color", Color(1.0, 0.62, 0.18))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(t)
	var b1 := Button.new()
	b1.text = "RESUME"
	b1.custom_minimum_size = Vector2(0, 44)
	b1.pressed.connect(_toggle_pause)
	v.add_child(b1)
	var b2 := Button.new()
	b2.text = "LEAVE MATCH"
	b2.custom_minimum_size = Vector2(0, 44)
	b2.pressed.connect(func():
		paused = false
		if pause_layer != null:
			pause_layer.queue_free()
			pause_layer = null
		leave_match())
	v.add_child(b2)

# ---------------------------------------------------------------- physics helper

func _physics_process(delta: float) -> void:
	# grenade fuse decrement (visual bodies)
	for g in grenades:
		if is_instance_valid(g):
			g.set_meta("fuse", float(g.get_meta("fuse")) - delta)
	if state == ST_PLAY and me != null and is_instance_valid(me) and not me.alive:
		pass
