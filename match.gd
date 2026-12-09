class_name MatchDirector
extends Node
## Battle orchestrator: two teams of tanks on the Battlefield, WT-style team
## spotting, tickets + respawns, kill feed, scoring, staggered AI think and
## per-tank visual LOD so 32v32 stays playable on a phone.
##
## Team 0 = player's team (blue), team 1 = enemy (red). The player respawns
## from their garage-owned tanks with 6 lives per battle; AI tanks respawn
## from a shared team ticket pool.

signal kill_added(text: String, color: Color)
signal match_ended(result: Dictionary)

const SPOT_INTERVAL := 0.25
const RESPAWN_DELAY := 9.0
const AI_BASE_TICKETS := 40
## AI tanks are instantiated in small per-frame bursts: 64 synchronous GLB
## instantiations froze phones for seconds on match entry.
const SPAWN_BURST := 6

var world: Battlefield
var main: Node
var progress: PlayerProgress

var tanks: Array = []
var ai_tanks: Array = []
var player: Tank = null

var team_size := 16
var player_lives := 6
var tickets := {"blue": AI_BASE_TICKETS, "red": AI_BASE_TICKETS}
var battle_mode := "Domination"
const TDM_KILL_TARGET := 24
var scores := {"blue": 0, "red": 0}
var match_time := 1800.0
var match_active := false
var started_at := 0

var spotted := {"blue": {}, "red": {}}
var _last_seen := {}
var _spot_timer := 0.0
var _respawn_queue: Array = []
var _shot_log: Array = []
var _player_perf := {"kills": 0, "assists": 0, "damage": 0.0, "spots": 0, "deaths": 0, "points": 0}
var _player_spotted_ids := {}
var _zone_visuals: Array = []
var _rng := RandomNumberGenerator.new()
var _live_lods := 0
var _spawn_queue: Array = []

func setup(p_world: Battlefield, p_main: Node, p_progress: PlayerProgress) -> void:
	world = p_world
	main = p_main
	progress = p_progress
	_rng.randomize()

func view_range() -> float:
	match world.weather:
		"fog":
			return 260.0
		"rain":
			return 400.0
		"overcast":
			return 480.0
		_:
			return 760.0

func begin(player_tank_id: String, p_team_size := 16) -> void:
	clear_all()
	team_size = p_team_size
	player_lives = 6
	tickets = {"blue": AI_BASE_TICKETS, "red": AI_BASE_TICKETS}
	scores = {"blue": 0, "red": 0}
	match_time = 1800.0
	match_active = true
	_respawn_queue.clear()
	_shot_log.clear()
	_player_perf = {"kills": 0, "assists": 0, "damage": 0.0, "spots": 0, "deaths": 0, "points": 0}
	_player_spotted_ids.clear()
	started_at = Time.get_ticks_msec()
	_setup_zones()
	spawn_player(player_tank_id)
	for i in team_size - 1:
		_spawn_queue.append({"team": 0, "index": i + 1})
	for i in team_size:
		_spawn_queue.append({"team": 1, "index": i})
	_spot_timer = SPOT_INTERVAL

# ------------------------------------------------------------ cap zones -----

const ZONE_RADIUS := 75.0

var zones: Array = []
var _zone_timer := 0.0
var _bleed := {"blue": 0.0, "red": 0.0}

func _setup_zones() -> void:
	zones.clear()
	_bleed = {"blue": 0.0, "red": 0.0}
	_zone_timer = 0.0
	var defs := [
		{"letter": "A", "x": -260.0, "z": -160.0},
		{"letter": "B", "x": 0.0, "z": 0.0},
		{"letter": "C", "x": 260.0, "z": 160.0},
	]
	_clear_zone_markers()
	for d in defs:
		var h: float = world.terrain_height(d["x"], d["z"])
		zones.append({
			"letter": d["letter"],
			"pos": Vector3(d["x"], h + 0.5, d["z"]),
			"owner": "",
			"cap": 0.0,
		})
		_build_zone_marker(zones[zones.size() - 1])
	_update_zone_visuals()

func _zone_color(owner: String) -> Color:
	if owner == "blue":
		return Color(0.35, 0.65, 1.0)
	if owner == "red":
		return Color(1.0, 0.4, 0.32)
	return Color(0.92, 0.87, 0.6)

func _clear_zone_markers() -> void:
	for n in _zone_visuals:
		for m in n.values():
			if m is Node and is_instance_valid(m):
				m.queue_free()
	_zone_visuals.clear()

func _build_zone_marker(z: Dictionary) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.9, 0.85, 0.6, 0.3)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.2
	cyl.bottom_radius = 1.2
	cyl.height = 70.0
	cyl.radial_segments = 10
	cyl.material = mat
	beam.mesh = cyl
	beam.position = z["pos"] + Vector3(0, 35.0, 0)
	main.add_child(beam)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = ZONE_RADIUS - 1.4
	tor.outer_radius = ZONE_RADIUS + 1.4
	tor.rings = 48
	tor.ring_segments = 6
	tor.material = mat
	ring.mesh = tor
	ring.position = z["pos"] + Vector3(0, 0.4, 0)
	main.add_child(ring)
	var disc := MeshInstance3D.new()
	var dc := CylinderMesh.new()
	dc.top_radius = ZONE_RADIUS
	dc.bottom_radius = ZONE_RADIUS
	dc.height = 0.08
	dc.radial_segments = 40
	dc.material = mat
	disc.mesh = dc
	disc.position = z["pos"] + Vector3(0, 0.15, 0)
	main.add_child(disc)
	var lbl := Label3D.new()
	lbl.text = String(z["letter"])
	lbl.font_size = 340
	lbl.pixel_size = 0.05
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.outline_size = 52
	lbl.position = z["pos"] + Vector3(0, 74.0, 0)
	main.add_child(lbl)
	_zone_visuals.append({"mat": mat, "label": lbl, "nodes": [beam, ring, disc, lbl]})

func _update_zone_visuals() -> void:
	for i in mini(zones.size(), _zone_visuals.size()):
		var c := _zone_color(String(zones[i]["owner"]))
		var mat: StandardMaterial3D = _zone_visuals[i]["mat"]
		var cap: float = float(zones[i]["cap"])
		mat.albedo_color = Color(c.r, c.g, c.b, 0.12 + 0.2 * cap)
		(_zone_visuals[i]["label"] as Label3D).modulate = Color(c.r, c.g, c.b, 0.95)

func zone_at(pos: Vector3) -> Dictionary:
	for z in zones:
		var dxz := Vector2(pos.x - z["pos"].x, pos.z - z["pos"].z)
		if dxz.length() <= ZONE_RADIUS:
			return z
	return {}

func _update_zones(dt: float) -> void:
	if battle_mode != "Domination" or zones.is_empty():
		return
	_zone_timer -= dt
	if _zone_timer > 0.0:
		return
	_zone_timer = 0.5
	for z in zones:
		var blue_n := 0
		var red_n := 0
		for t in tanks:
			if is_instance_valid(t) and t.alive:
				var dxz := Vector2(t.global_position.x - z["pos"].x, t.global_position.z - z["pos"].z)
				if dxz.length() <= ZONE_RADIUS:
					if t.team == 0:
						blue_n += 1
					else:
						red_n += 1
		var dir := 0
		if blue_n > 0 and red_n == 0:
			dir = 1
		elif red_n > 0 and blue_n == 0:
			dir = -1
		if dir != 0:
			var rate: float = minf(0.10 + 0.04 * float(blue_n + red_n), 0.28)
			var mine := "blue" if dir > 0 else "red"
			var foe := "red" if dir > 0 else "blue"
			if z["owner"] == foe:
				z["cap"] = maxf(0.0, float(z["cap"]) - rate)
				if z["cap"] <= 0.0:
					z["owner"] = ""
			elif z["owner"] == "":
				z["cap"] = minf(1.0, float(z["cap"]) + rate)
				if z["cap"] >= 1.0:
					z["owner"] = mine
					scores[mine] += 2
					var pmsg := "ZONE %s CAPTURED" % String(z["letter"])
					if player != null and is_instance_valid(player) and player.alive and zone_at(player.global_position).get("letter", "") == z["letter"]:
						_player_perf["points"] += 200
						pmsg += "   +200 PTS"
					kill_added.emit(pmsg, Color(0.85, 0.72, 0.38))
			else:
				z["cap"] = 1.0
	var blue_zones := 0
	var red_zones := 0
	for z in zones:
		if z["owner"] == "blue":
			blue_zones += 1
		elif z["owner"] == "red":
			red_zones += 1
	_bleed["red"] = 0.0 if blue_zones < 2 else _bleed["red"] + 0.05 * float(blue_zones)
	_bleed["blue"] = 0.0 if red_zones < 2 else _bleed["blue"] + 0.05 * float(red_zones)
	if _bleed["red"] >= 1.0:
		_bleed["red"] = 0.0
		tickets["red"] = maxi(0, tickets["red"] - 1)
	if _bleed["blue"] >= 1.0:
		_bleed["blue"] = 0.0
		tickets["blue"] = maxi(0, tickets["blue"] - 1)
	_update_zone_visuals()
	if tickets["red"] <= 0 or tickets["blue"] <= 0:
		_finish()

func clear_all() -> void:
	for t in tanks:
		if is_instance_valid(t):
			t.queue_free()
	tanks.clear()
	ai_tanks.clear()
	player = null
	_spawn_queue.clear()
	spotted = {"blue": {}, "red": {}}

func spawn_player(tank_id: String) -> void:
	var t := PlayerController.new()
	t.name = "PlayerTank"
	main.add_child(t)
	main.player = t
	var base: Dictionary = GameData.TANKS.get(tank_id, {})
	var data: Dictionary = progress.apply_to_data(tank_id, base) if progress != null and not base.is_empty() else base
	t.setup_with_data(tank_id, true, data)
	t.team = 0
	t.player_controlled = true
	var p := world.spawn_point(0, 0, team_size)
	t.global_position = p
	t.rotation.y = PI
	t.shell_spawner = Callable(main, "spawn_shell")
	t.knocked_out.connect(_on_tank_killed.bind(t))
	tanks.append(t)
	player = t

func _process_spawn_queue() -> void:
	if _spawn_queue.is_empty():
		return
	var burst := 0
	while not _spawn_queue.is_empty() and burst < SPAWN_BURST:
		var req: Dictionary = _spawn_queue.pop_front()
		spawn_ai(req["team"], req["index"])
		burst += 1

func spawn_ai(team: int, index: int) -> void:
	var id := _pick_ai_tank(team)
	if id == "":
		return
	var t := TargetTank.new()
	t.name = "AI_%d_%d" % [team, index]
	main.add_child(t)
	var base: Dictionary = GameData.TANKS.get(id, {})
	var data: Dictionary = progress.apply_to_data(id, base) if progress != null and not base.is_empty() else base
	data = _ai_upgrades(data, id)
	t.setup_with_data(id, false, data)
	t.team = team
	t.player_controlled = false
	t.global_position = world.spawn_point(team, index, team_size)
	t.rotation.y = 0.0 if team == 1 else PI
	t.shell_spawner = Callable(main, "spawn_shell")
	t.knocked_out.connect(_on_tank_killed.bind(t))
	tanks.append(t)
	ai_tanks.append(t)
	t.configure_ai(world, self)
	if world.weather != "":
		t.brain.hold_pos = Vector3.ZERO

func _pick_ai_tank(team: int) -> String:
	if GameData.TANK_ORDER.is_empty():
		return ""
	var ref := player.tank_id if player != null else GameData.TANK_ORDER[0]
	var ref_level := int(GameData.TANKS[ref].get("level", 1)) if GameData.TANKS.has(ref) else 1
	var pool: Array = []
	for id in GameData.TANK_ORDER:
		var lvl := int(GameData.TANKS[id].get("level", 1))
		var w := 1.0
		if lvl == ref_level:
			w = 3.0
		elif lvl == ref_level - 1 or lvl == ref_level + 1:
			w = 2.0
		elif absi(lvl - ref_level) <= 2:
			w = 0.6
		else:
			w = 0.08
		var nat: String = GameData.TANKS[id].get("nation", "")
		var ally: bool = (nat == String(GameData.TANKS[ref].get("nation", ""))) == (team == 0)
		if not ally:
			w *= 0.35
		pool.append({"id": id, "w": w})
	var total := 0.0
	for e in pool:
		total += e["w"]
	var roll := _rng.randf() * total
	for e in pool:
		roll -= e["w"]
		if roll <= 0.0:
			return e["id"]
	return pool[0]["id"]

## AI tanks roll synthetic module upgrades weighted by tier so late tanks
## feel fully crewed and tuned, like real top-tier opponents.
func _ai_upgrades(data: Dictionary, id: String) -> Dictionary:
	var lvl := int(GameData.TANKS.get(id, {}).get("level", 1))
	var ups: Dictionary = {}
	for k in ["speed_mult", "traverse_mult", "reload_mult", "pen_mult", "dispersion_mult", "spot_mult", "blast_mult"]:
		ups[k] = 1.0
	var budget := clampi(lvl - 1, 0, 3)
	var keys := GameData.MODULE_UPGRADES.keys()
	keys.shuffle()
	for i in mini(budget, keys.size()):
		var tiers: Array = GameData.MODULE_UPGRADES[keys[i]]["tiers"]
		var tier := _rng.randi_range(1, tiers.size())
		for j in tier:
			for k in tiers[j]:
				if k in ["name", "cost"]:
					continue
				ups[k] = ups.get(k, 1.0) * tiers[j][k]
	data["upgrades"] = ups
	return data

# -------------------------------------------------------------- per-frame ----

func update(dt: float) -> void:
	if not match_active:
		return
	_process_spawn_queue()
	match_time -= dt
	_spot_timer -= dt
	if _spot_timer <= 0.0:
		_spot_timer = SPOT_INTERVAL
		_update_spotting()
		_update_player_focus()
	_process_respawns(dt)
	_update_lod()
	_update_zones(dt)
	if match_time <= 0.0:
		_finish()

func think_and_physics(dt: float) -> void:
	for t in ai_tanks:
		if is_instance_valid(t):
			t.think(dt)
	for t in tanks:
		if is_instance_valid(t):
			t.physics_update(dt, world)
	world.try_break_props(player)

func shell_candidates(pos: Vector3, reach: float) -> Array:
	var out: Array = []
	for t in tanks:
		if is_instance_valid(t) and t.alive and t.global_position.distance_to(pos) < reach + 40.0:
			out.append(t)
	return out

# --------------------------------------------------------------- spotting ----

func _team_of(t: Tank) -> String:
	return "blue" if t.team == 0 else "red"

func _enemy_team(t: Tank) -> String:
	return "red" if t.team == 0 else "blue"

func spotted_enemies_of(t: Tank) -> Array:
	var out: Array = []
	var set: Dictionary = spotted.get(_team_of(t), {})
	for id in set:
		var e = set[id]
		if is_instance_valid(e) and e.alive:
			out.append(e)
	return out

func is_spotted_for_player(t: Tank) -> bool:
	var set: Dictionary = spotted.get("blue", {})
	return set.has(t.get_instance_id())

func _update_spotting() -> void:
	var view := view_range()
	var blue_viewers: Array = []
	var red_viewers: Array = []
	for t in tanks:
		if is_instance_valid(t) and t.alive:
			if t.team == 0:
				blue_viewers.append(t)
			else:
				red_viewers.append(t)
	for team_key in ["blue", "red"]:
		var viewers: Array = blue_viewers if team_key == "blue" else red_viewers
		var enemies: Array = red_viewers if team_key == "blue" else blue_viewers
		var new_set := {}
		for e in enemies:
			var best_d := 1e18
			var best_viewer: Tank = null
			for v in viewers:
				var d: float = v.global_position.distance_to(e.global_position)
				if d < best_d:
					best_d = d
					best_viewer = v
			if best_viewer == null:
				continue
			var range_mult: float = float(best_viewer.data.get("upgrades", {}).get("spot_mult", 1.0))
			var detect := view * range_mult
			if e.player_controlled:
				detect *= 1.1
			if best_d > detect:
				continue
			var from: Vector3 = best_viewer.global_position + Vector3(0, 2.2, 0)
			var to: Vector3 = e.global_position + Vector3(0, 1.4, 0)
			if best_d < 130.0 or not world.los_blocked(from, to):
				new_set[e.get_instance_id()] = e
				_last_seen[e.get_instance_id()] = Time.get_ticks_msec()
				if e.player_controlled == false and team_key == "blue" and not _player_spotted_ids.has(e.get_instance_id()):
					_player_spotted_ids[e.get_instance_id()] = true
					_player_perf["spots"] += 1
					_player_perf["points"] += 15
		for id in spotted[team_key]:
			if not new_set.has(id) and is_instance_valid(spotted[team_key][id]) and spotted[team_key][id].alive:
				var seen_ms := int(_last_seen.get(id, 0))
				if seen_ms > 0 and Time.get_ticks_msec() - seen_ms < 20000:
					new_set[id] = spotted[team_key][id]
		spotted[team_key] = new_set

func _update_player_focus() -> void:
	if main == null or player == null or not is_instance_valid(player):
		return
	var best: Tank = null
	var best_d := 1e18
	var set: Dictionary = spotted.get("blue", {})
	for id in set:
		var e = set[id]
		if is_instance_valid(e) and e.alive:
			var d: float = player.global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
	main.call("set_focus_target", best)

# ------------------------------------------------------------------ events ---

func register_shot(shooter: Tank, victim: Tank) -> void:
	_shot_log.append({
		"shooter": shooter.get_instance_id(), "victim": victim.get_instance_id(),
		"time": Time.get_ticks_msec(), "shooter_ref": shooter, "victim_ref": victim,
	})
	if _shot_log.size() > 400:
		_shot_log.pop_front()

func track_hit(shooter: Tank, victim: Tank, report: Dictionary) -> void:
	if shooter == player and victim != player:
		var dmg := 0.0
		if report.has("shell"):
			dmg = float(report["shell"].get("damage", 0.0))
		match String(report.get("result", "")):
			"pen":
				_player_perf["damage"] += dmg
			"blast":
				_player_perf["damage"] += dmg * 0.5

func _on_tank_killed(kill_info: Dictionary, victim: Tank) -> void:
	if not match_active:
		return
	if main != null and is_instance_valid(main) and "audio" in main:
		main.audio.play("destroy", victim.global_position, 3.0, randf_range(0.85, 1.05))
	var killer: Tank = null
	var ki: Dictionary = kill_info.get("info", {})
	if ki.has("tank") and is_instance_valid(ki["tank"]):
		killer = ki["tank"]
	var killer_team := "red" if victim.team == 0 else "blue"
	if battle_mode == "TDM":
		if scores["blue"] >= TDM_KILL_TARGET or scores["red"] >= TDM_KILL_TARGET:
			_finish()
			return
		tickets["blue"] = maxi(1, tickets["blue"])
		tickets["red"] = maxi(1, tickets["red"])
	elif victim.team == 0:
		tickets["blue"] = maxi(0, tickets["blue"] - 1)
	else:
		tickets["red"] = maxi(0, tickets["red"] - 1)
	if killer != null and killer.team != victim.team:
		scores[_team_of(killer)] += 1
	if victim == player:
		_player_perf["deaths"] += 1
		player_lives -= 1
	elif killer == player:
		_player_perf["kills"] += 1
		_player_perf["points"] += 100
		kill_added.emit("YOU DESTROYED %s   +100 PTS" % victim.display_name.to_upper(), Color(0.95, 0.85, 0.4))
		_credit_assists(victim)
	elif killer != null and killer.team == 0:
		kill_added.emit("%s destroyed %s" % [killer.display_name, victim.display_name], Color(0.7, 0.85, 1.0))
	else:
		kill_added.emit("%s destroyed %s" % [killer.display_name if killer != null else "Enemy", victim.display_name], Color(1.0, 0.6, 0.5))
	spotted["blue"].erase(victim.get_instance_id())
	spotted["red"].erase(victim.get_instance_id())
	if victim.team != 0 or tickets["blue"] > 0:
		if victim != player or player_lives > 0:
			if victim != player and tickets[_team_of(victim)] > 0:
				_respawn_queue.append({"t": RESPAWN_DELAY, "team": victim.team, "id": victim.tank_id})
	if tickets["red"] <= 0 and scores["blue"] > scores["red"]:
		_finish()
	elif tickets["blue"] <= 0 and player_lives <= 0:
		_finish()

func _credit_assists(victim: Tank) -> void:
	var vid := victim.get_instance_id()
	var now := Time.get_ticks_msec()
	var helpers := {}
	for s in _shot_log:
		if s["victim"] == vid and now - int(s["time"]) < 25000:
			if s["shooter"] != player.get_instance_id():
				helpers[s["shooter"]] = true
			elif s["shooter"] == player.get_instance_id():
				pass
	if not helpers.is_empty():
		_player_perf["assists"] += 1
		_player_perf["points"] += 50
		kill_added.emit("ASSIST   +50 PTS", Color(0.75, 0.9, 0.7))

func _process_respawns(dt: float) -> void:
	for i in range(_respawn_queue.size() - 1, -1, -1):
		_respawn_queue[i]["t"] -= dt
		if _respawn_queue[i]["t"] <= 0.0:
			var req: Dictionary = _respawn_queue.pop_at(i)
			if match_active and tickets[_team_key(req["team"])] > 0:
				var t := TargetTank.new()
				t.name = "AI_re_%d" % i
				main.add_child(t)
				var base: Dictionary = GameData.TANKS.get(req["id"], {})
				var data: Dictionary = progress.apply_to_data(req["id"], base) if progress != null and not base.is_empty() else base
				data = _ai_upgrades(data, req["id"])
				t.setup_with_data(req["id"], false, data)
				t.team = req["team"]
				t.global_position = world.spawn_point(req["team"], _rng.randi_range(0, team_size), team_size)
				t.rotation.y = 0.0 if req["team"] == 1 else PI
				t.shell_spawner = Callable(main, "spawn_shell")
				t.knocked_out.connect(_on_tank_killed.bind(t))
				tanks.append(t)
				ai_tanks.append(t)
				t.configure_ai(world, self)

func _team_key(team: int) -> String:
	return "blue" if team == 0 else "red"

## Player requests respawn in tank_id (from HUD respawn screen).
func respawn_player(tank_id: String) -> bool:
	if not match_active or player_lives <= 0 or player == null:
		return false
	if not progress.is_owned(tank_id):
		return false
	player.queue_free()
	tanks.erase(player)
	player = null
	spawn_player(tank_id)
	main.call("on_player_respawned")
	return true

# --------------------------------------------------------------------- LOD ---

const LOD_NEAR := 150.0
const LOD_MID := 400.0

func _update_lod() -> void:
	if player == null or not is_instance_valid(player):
		return
	var cam_pos: Vector3 = main.call("camera_position")
	_live_lods = 0
	for t in tanks:
		if not is_instance_valid(t):
			continue
		var d: float = cam_pos.distance_to(t.global_position)
		if t == player:
			t.set_visual_lod(0)
			continue
		if d < LOD_NEAR:
			t.set_visual_lod(0)
			_live_lods += 1
		elif d < LOD_MID:
			t.set_visual_lod(1)
		else:
			t.set_visual_lod(2)

# ------------------------------------------------------------------ results --

func arty_high_arc(tank: Tank) -> bool:
	return tank.tank_id in ["m109a3", "rusart"]

func objective_for(tank: Tank) -> Vector3:
	if battle_mode == "Domination" and not zones.is_empty():
		var mine := "blue" if tank.team == 0 else "red"
		var center: Dictionary = zones[1]
		if String(center["owner"]) != mine:
			return center["pos"]
		var foe := "red" if tank.team == 0 else "blue"
		var best: Vector3 = center["pos"]
		var best_d := INF
		for z in zones:
			if z == center:
				continue
			if String(z["owner"]) != mine:
				var d := tank.global_position.distance_to(z["pos"])
				if d < best_d:
					best_d = d
					best = z["pos"]
		return best
	return world.settlements[0]["pos"]

func player_repair_bill() -> int:
	if player == null or not is_instance_valid(player):
		return 0
	var bill := 0.0
	for m in player.modules.values():
		var dmg_frac := 1.0 - clampf(float(m["hp"]) / maxf(0.01, float(m["max"])), 0.0, 1.0)
		bill += float(m["repair"]) * dmg_frac
	var base := float(GameData.economy(player.tank_id)["repair"])
	var overall := 1.0 - player.hp_fraction()
	return int(round(base + bill * 2.0 + base * overall * 0.8))

func player_perf() -> Dictionary:
	var perf := _player_perf.duplicate()
	perf["tank_id"] = player.tank_id if player != null else progress.selected
	perf["win"] = scores["blue"] >= scores["red"] and tickets["blue"] > 0
	perf["repair_bill"] = player_repair_bill()
	perf["crew_alive"] = player.crew_alive_count() if player != null and is_instance_valid(player) else 0
	return perf

func team_status() -> Dictionary:
	var blue_alive := 0
	var red_alive := 0
	for t in tanks:
		if is_instance_valid(t) and t.alive:
			if t.team == 0:
				blue_alive += 1
			else:
				red_alive += 1
	return {
		"blue_alive": blue_alive, "red_alive": red_alive,
		"blue_tickets": tickets["blue"], "red_tickets": tickets["red"],
		"score_blue": scores["blue"], "score_red": scores["red"],
		"player_points": int(_player_perf.get("points", 0)),
		"time": maxf(0.0, match_time),
		"zones": zones,
	}

func _finish() -> void:
	if not match_active:
		return
	match_active = false
	var win: bool = int(scores["blue"]) >= int(scores["red"]) and int(tickets["blue"]) > 0
	match_ended.emit({"win": win, "scores": scores.duplicate(), "tickets": tickets.duplicate()})
