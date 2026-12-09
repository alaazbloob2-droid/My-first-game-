class_name AiBrain
extends RefCounted
## Human-like tank AI: personality archetypes with jittered trait vectors.
##
## "Thinking ways": 20 archetypes x 8 tactical stances x 8 situational
## reactions (engaged / outgunned / losing crew / reloading / threat at aim /
## target lost / low HP / hit-snap) combine into 1280+ distinct behavior
## outcomes. Every AI tank rolls its own archetype + trait jitter + skill, so
## no two tanks behave identically.

enum Stance { ADVANCE, ENGAGE, HOLD, SNIPER, FLANK, RETREAT, COVER, ARTY }

const ARCHETYPES := [
	{"id": "brawler", "aggression": 0.9, "caution": 0.25, "patience": 0.2, "skill": 0.55, "camp": 0.1, "flank": 0.35, "range": 220.0},
	{"id": "veteran", "aggression": 0.55, "caution": 0.55, "patience": 0.55, "skill": 0.9, "camp": 0.35, "flank": 0.5, "range": 320.0},
	{"id": "reckless", "aggression": 1.0, "caution": 0.05, "patience": 0.1, "skill": 0.3, "camp": 0.0, "flank": 0.2, "range": 160.0},
	{"id": "rookie", "aggression": 0.6, "caution": 0.3, "patience": 0.2, "skill": 0.18, "camp": 0.2, "flank": 0.3, "range": 240.0},
	{"id": "sniper", "aggression": 0.25, "caution": 0.6, "patience": 0.9, "skill": 0.85, "camp": 0.8, "flank": 0.15, "range": 620.0},
	{"id": "camper", "aggression": 0.15, "caution": 0.7, "patience": 0.85, "skill": 0.45, "camp": 0.95, "flank": 0.05, "range": 420.0},
	{"id": "flanker", "aggression": 0.7, "caution": 0.4, "patience": 0.3, "skill": 0.65, "camp": 0.05, "flank": 0.95, "range": 200.0},
	{"id": "skirmisher", "aggression": 0.5, "caution": 0.65, "patience": 0.5, "skill": 0.6, "camp": 0.2, "flank": 0.7, "range": 300.0},
	{"id": "coward", "aggression": 0.2, "caution": 1.0, "patience": 0.6, "skill": 0.4, "camp": 0.5, "flank": 0.3, "range": 380.0},
	{"id": "ambusher", "aggression": 0.5, "caution": 0.8, "patience": 0.8, "skill": 0.7, "camp": 0.7, "flank": 0.4, "range": 300.0},
	{"id": "hunter", "aggression": 0.8, "caution": 0.35, "patience": 0.45, "skill": 0.75, "camp": 0.1, "flank": 0.6, "range": 260.0},
	{"id": "opportunist", "aggression": 0.6, "caution": 0.6, "patience": 0.6, "skill": 0.55, "camp": 0.3, "flank": 0.55, "range": 280.0},
	{"id": "support", "aggression": 0.4, "caution": 0.75, "patience": 0.6, "skill": 0.6, "camp": 0.4, "flank": 0.3, "range": 340.0},
	{"id": "iron", "aggression": 0.75, "caution": 0.45, "patience": 0.5, "skill": 0.68, "camp": 0.15, "flank": 0.25, "range": 240.0},
	{"id": "raider", "aggression": 0.95, "caution": 0.15, "patience": 0.15, "skill": 0.5, "camp": 0.0, "flank": 0.85, "range": 170.0},
	{"id": "duelist", "aggression": 0.85, "caution": 0.35, "patience": 0.25, "skill": 0.8, "camp": 0.1, "flank": 0.45, "range": 240.0},
	{"id": "ghost", "aggression": 0.35, "caution": 0.85, "patience": 0.75, "skill": 0.72, "camp": 0.6, "flank": 0.75, "range": 480.0},
	{"id": "lineholder", "aggression": 0.45, "caution": 0.6, "patience": 0.7, "skill": 0.52, "camp": 0.55, "flank": 0.1, "range": 360.0},
	{"id": "berserker", "aggression": 1.0, "caution": 0.0, "patience": 0.05, "skill": 0.42, "camp": 0.0, "flank": 0.5, "range": 140.0},
	{"id": "tactician", "aggression": 0.6, "caution": 0.7, "patience": 0.8, "skill": 0.95, "camp": 0.3, "flank": 0.65, "range": 340.0},
]

var tank: TargetTank
var world: Battlefield
var match_dir: MatchDirector

var archetype: Dictionary = {}
var aggression := 0.5
var caution := 0.5
var patience := 0.5
var skill := 0.5
var camp := 0.3
var flank := 0.4
var preferred_range := 280.0

var stance: int = Stance.ADVANCE
var target: Tank = null
var _hit_from := Vector3.ZERO
var _hit_alert := 0.0
var _hit_count := 0
var last_target_pos := Vector3.ZERO
var target_memory := 0.0
var next_think := 0.0
var aim_error := Vector2.ZERO
var error_timer := 0.0
var hold_pos := Vector3.ZERO
var goal := Vector3.ZERO
var goal_timer := 0.0
var reaction_delay := 0.0
var arty := false
var mg_flash := 0.0
var dead_checks := 0
var dbg_no_target := 0
var dbg_not_aimed := 0
var dbg_not_ready := 0
var dbg_los := 0
var dbg_gate := 0
var dbg_fired := 0
var dbg_acc := 0.0

func setup(p_tank: TargetTank, p_world: Battlefield, p_match: MatchDirector) -> void:
	tank = p_tank
	world = p_world
	match_dir = p_match
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(p_tank.get_instance_id()) + str(p_world.seed_value))
	archetype = ARCHETYPES[rng.randi_range(0, ARCHETYPES.size() - 1)]
	aggression = clampf(archetype["aggression"] + rng.randf_range(-0.15, 0.15), 0.0, 1.0)
	caution = clampf(archetype["caution"] + rng.randf_range(-0.15, 0.15), 0.0, 1.0)
	patience = clampf(archetype["patience"] + rng.randf_range(-0.15, 0.15), 0.0, 1.0)
	skill = clampf(archetype["skill"] + rng.randf_range(-0.12, 0.12), 0.05, 1.0)
	camp = clampf(archetype["camp"] + rng.randf_range(-0.15, 0.15), 0.0, 1.0)
	flank = clampf(archetype["flank"] + rng.randf_range(-0.15, 0.15), 0.0, 1.0)
	preferred_range = archetype["range"] * rng.randf_range(0.8, 1.2)
	reaction_delay = lerpf(0.9, 0.15, skill)
	arty = tank.tank_id in ["m109a3", "rusart"]
	next_think = rng.randf_range(0.0, 0.4)
	stance = Stance.ARTY if arty else Stance.ADVANCE

## One tactical tick. Called at a distance-scaled interval by TargetTank;
## steering + aim targets stay live between ticks.
func tick(dt: float) -> void:
	if _hit_alert > 0.0:
		_hit_alert -= dt
	if tank == null or world == null or not tank.alive:
		return
	var enemies: Array = match_dir.spotted_enemies_of(tank) if match_dir != null else []
	_pick_target(enemies, dt)
	_update_aim(dt)
	_update_movement(dt)
	_unstick(dt)
	_weapons(dt)

## WT-style reaction to being hit: snap turret toward the shooter and fall
## back when badly hurt (cautious crews only).
func on_hit(shooter_pos: Vector3) -> void:
	if shooter_pos == Vector3.ZERO:
		return
	_hit_from = shooter_pos
	_hit_alert = 6.0
	_hit_count += 1
	if tank == null or not is_instance_valid(tank) or not tank.alive:
		return
	var d := tank.global_position.distance_to(shooter_pos)
	if d < 900.0 and not (target != null and is_instance_valid(target) and target.alive):
		tank.aim_yaw_target = atan2(shooter_pos.x - tank.global_position.x, shooter_pos.z - tank.global_position.z)
		tank.aim_pitch_target = 0.0
		target_memory = maxf(target_memory, 3.0)
		last_target_pos = shooter_pos
	if (1.0 - tank.hp_fraction()) > 0.55 and caution > 0.4:
		stance = Stance.RETREAT
		goal_timer = 0.0

var _stuck_t := 0.0

## Reverse-and-turn escape when a tank shoves into terrain, wrecks or
## friendly armour while driving.
func _unstick(dt: float) -> void:
	if tank.throttle_in > 0.4 and absf(tank.forward_speed) < 0.3:
		_stuck_t += dt
	else:
		_stuck_t = 0.0
	if _stuck_t > 2.0:
		tank.steer_in = 0.8 if hash(tank.name) % 2 == 0 else -0.8
		tank.throttle_in = -0.5
		if _stuck_t > 3.5:
			_stuck_t = 0.0

func _pick_target(enemies: Array, dt: float) -> void:
	target_memory = maxf(0.0, target_memory - dt)
	if target != null and (not is_instance_valid(target) or not target.alive):
		target = null
		target_memory = 0.0
	var best_score := -1.0
	var best: Tank = null
	for e in enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var d := tank.global_position.distance_to(e.global_position)
		if d > 1400.0 and skill < 0.8:
			continue
		var score := 1000.0 - d
		if e == target:
			score += 250.0
		if e.player_controlled:
			score += 150.0 * (1.0 - caution)
		if d < preferred_range:
			score += 200.0
		if score > best_score:
			best_score = score
			best = e
	if best != null and best != target and reaction_delay > 0.0:
		next_think += reaction_delay * 0.5
	target = best
	if target != null:
		last_target_pos = target.global_position
		target_memory = 8.0

func _update_aim(dt: float) -> void:
	if tank == null:
		return
	var aim_pos := Vector3.ZERO
	var have_aim := false
	if target != null and is_instance_valid(target):
		aim_pos = target.global_position + Vector3(0, 1.1, 0)
		var flight := tank.global_position.distance_to(aim_pos) / maxf(200.0, float(tank.current_shell().get("vel", 800.0)))
		aim_pos += target.vel_vector() * flight
		have_aim = true
	elif target_memory > 0.0:
		aim_pos = last_target_pos + Vector3(0, 1.1, 0)
		have_aim = true
	if not have_aim:
		var fwd := tank.global_transform.basis * Vector3(0, 0, 1)
		aim_pos = tank.global_position + fwd * 300.0 + Vector3(0, -8.0 * (0.5 - patience), 0)

	var origin := tank.gun_pivot_global()
	var to := aim_pos - origin
	var local := tank.global_transform.basis.inverse() * to
	var flat := Vector2(local.x, local.z)
	var yaw := atan2(local.x, local.z)
	var pitch := rad_to_deg(atan2(local.y, flat.length()))
	var sh: Dictionary = tank.current_shell()
	var vel: float = sh.get("vel", 800.0)
	var dist := to.length()
	var drop_rad := 9.81 * dist / (2.0 * vel * vel)
	pitch += rad_to_deg(drop_rad)
	if arty and match_dir != null and match_dir.arty_high_arc(tank):
		pitch = maxf(pitch, 55.0)
	tank.aim_yaw_target = yaw + deg_to_rad(aim_error.x)
	tank.aim_pitch_target = pitch + aim_error.y

	error_timer -= dt
	if error_timer <= 0.0:
		error_timer = lerpf(1.4, 0.35, skill)
		var spread := lerpf(0.7, 0.1, skill)
		if target == null:
			spread *= 0.4
		if tank.forward_speed > 4.0:
			spread *= 1.4
		aim_error = Vector2(randf_range(-spread, spread), randf_range(-spread, spread) * 0.6)

func _update_movement(dt: float) -> void:
	goal_timer -= dt
	var my_pos := tank.global_position
	var threat := last_target_pos if target_memory > 0.0 else my_pos + Vector3(0, 0, -1000.0)

	if arty:
		_arty_move(my_pos)
		return

	stance = _choose_stance()

	if target != null and is_instance_valid(target) and target.alive \
			and stance != Stance.RETREAT and stance != Stance.COVER \
			and world.los_blocked(tank.gun_pivot_global(), target.global_position + Vector3(0, 1.0, 0)):
		_drive_to(target.global_position, 0.85, dt)
		return

	match stance:
		Stance.RETREAT:
			if goal_timer <= 0.0:
				goal_timer = 4.0
				goal = my_pos + (my_pos - threat).normalized() * 140.0
			_drive_to(goal, 1.0, dt)
		Stance.COVER:
			if goal_timer <= 0.0 or goal.distance_to(my_pos) < 12.0:
				goal_timer = 6.0
				goal = world.nearest_cover(my_pos, threat)
			_drive_to(goal, 0.85, dt)
		Stance.HOLD, Stance.SNIPER:
			var d := 1e9 if target == null else my_pos.distance_to(target.global_position)
			if target != null and d > preferred_range * 0.9:
				_drive_to(target.global_position, 0.55, dt)
			elif d < preferred_range * 0.6:
				_drive_to(my_pos + (my_pos - threat).normalized() * 40.0, 0.5, dt)
			elif target == null and goal_timer <= 0.0:
				goal_timer = 8.0
				goal = world.random_settlement_point()
				_drive_to(goal, 0.4, dt)
			else:
				tank.throttle_in = 0.0
				tank.steer_in = 0.0
		Stance.FLANK:
			if goal_timer <= 0.0 or goal.distance_to(my_pos) < 25.0:
				goal_timer = 7.0
				var side := Vector3(0, 0, 1).cross((threat - my_pos).normalized())
				if hash(tank.name) % 2 == 0:
					side = -side
				goal = threat + side * 180.0
			_drive_to(goal, 0.95, dt)
		Stance.ENGAGE:
			if target != null:
				var d: float = my_pos.distance_to(target.global_position)
				var closing := d > preferred_range * 1.15
				var opening := d < preferred_range * 0.55
				if closing:
					_drive_to(target.global_position, 1.0, dt)
				elif opening and caution > 0.45:
					_drive_to(my_pos + (my_pos - target.global_position).normalized() * 60.0, 0.7, dt)
				else:
					tank.throttle_in = 0.0
					tank.steer_in = _strafe(dt)
			else:
				_drive_to(last_target_pos, 0.8, dt)
		Stance.ADVANCE, _:
			if goal_timer <= 0.0 or goal.distance_to(my_pos) < 30.0:
				goal_timer = 9.0
				goal = _advance_goal(my_pos, threat)
			_drive_to(goal, 1.0, dt)

func _choose_stance() -> int:
	var my_pos := tank.global_position
	var hurt := tank.hp_fraction() < 0.4
	var crew_lost := 0
	for c in tank.crew.values():
		if not c["alive"]:
			crew_lost += 1
	var enemy_close := target != null and my_pos.distance_to(target.global_position) < 350.0

	if hurt and caution > 0.55 and randf() < caution:
		return Stance.RETREAT
	if crew_lost >= 2 and caution > 0.4:
		return Stance.COVER
	if target == null:
		var elapsed: float = 900.0 - match_dir.match_time if match_dir != null else 0.0
		if camp > 0.7 and elapsed > 45.0 and hold_pos != Vector3.ZERO and my_pos.distance_to(hold_pos) < 60.0:
			return Stance.HOLD
		return Stance.ADVANCE
	var d: float = my_pos.distance_to(target.global_position)
	if d > preferred_range * 1.4 and patience > 0.6:
		return Stance.SNIPER
	if flank > 0.7 and d > 200.0 and randf() < flank * 0.35:
		return Stance.FLANK
	if d <= preferred_range * 1.3:
		return Stance.ENGAGE
	if enemy_close and caution > 0.7 and randf() < caution * 0.4:
		return Stance.COVER
	return Stance.ADVANCE

func _advance_goal(my_pos: Vector3, threat: Vector3) -> Vector3:
	var dir := Vector3.ZERO
	if target_memory > 0.0:
		dir = threat - my_pos
		dir.y = 0.0
		if dir.length() > 60.0:
			dir = dir.normalized()
		else:
			dir = Vector3.ZERO
	if dir == Vector3.ZERO:
		dir = Vector3(0, 0, -1.0 if tank.team == 0 else 1.0)
	if match_dir != null and randf() < 0.5:
		var obj: Vector3 = match_dir.objective_for(tank)
		if obj.distance_to(my_pos) > 40.0:
			return obj
	var side := Vector3(0, 1, 0).cross(dir) * randf_range(-240.0, 240.0)
	return my_pos + dir * 420.0 + side

func _strafe(dt: float) -> float:
	return sin(Time.get_ticks_msec() / 900.0 + hash(tank.name) % 10) * 0.3

func _arty_move(my_pos: Vector3) -> void:
	if hold_pos == Vector3.ZERO:
		hold_pos = world.random_land_point(500.0)
		var best := 1e18
		for s in world.settlements:
			for team in 2:
				var edge: Vector3 = world.spawn_point(team, 2, 32)
				var d: float = s["pos"].distance_to(edge)
				if d < best:
					best = d
	if my_pos.distance_to(hold_pos) > 25.0:
		_drive_to(hold_pos, 0.9, 0.0)
	else:
		tank.throttle_in = 0.0
		tank.steer_in = 0.0

func _drive_to(dest: Vector3, urgency: float, dt: float) -> void:
	var my_pos := tank.global_position
	var to := dest - my_pos
	to.y = 0.0
	var dist := to.length()
	if dist < 6.0:
		tank.throttle_in = 0.0
		tank.steer_in = 0.0
		return
	var fwd: Vector3 = tank.global_transform.basis * Vector3(0, 0, 1)
	fwd.y = 0.0
	fwd = fwd.normalized()
	var dir := to.normalized()
	var cross := fwd.cross(dir).y
	var alignment := fwd.dot(dir)
	tank.steer_in = clampf(cross * 2.2, -1.0, 1.0)
	if alignment < -0.3 and dist > 40.0:
		tank.steer_in = signf(cross) if absf(cross) > 0.05 else 1.0
	tank.throttle_in = urgency * clampf(alignment * 1.6 + 0.35, 0.15, 1.0)
	if absf(cross) > 0.75:
		tank.throttle_in *= 0.55
	if dist < 45.0:
		tank.throttle_in *= clampf(dist / 45.0, 0.25, 1.0)

func _weapons(dt: float) -> void:
	if OS.get_environment("PW_DEBUG") != "":
		dbg_acc += dt
		if target == null or not is_instance_valid(target) or not target.alive:
			dbg_no_target += 1
		elif tank.reload_left > 0.0 or not tank.can_fire:
			dbg_not_ready += 1
		if dbg_acc > 5.0:
			print("PWDBG: weapons %s nt=%d nr=%d los=%d aim=%d gate=%d fire=%d rl=%.1f" % [tank.display_name.substr(0, 8), dbg_no_target, dbg_not_ready, dbg_los, dbg_not_aimed, dbg_gate, dbg_fired, tank.reload_left])
			dbg_acc = 0.0
			dbg_no_target = 0
			dbg_not_ready = 0
			dbg_los = 0
			dbg_not_aimed = 0
			dbg_gate = 0
	if target == null or not is_instance_valid(target) or not target.alive:
		if tank.reload_left <= 0.0 and randf() < 0.01:
			tank.cycle_shell()
		return
	var d := tank.global_position.distance_to(target.global_position)
	var sh: Dictionary = tank.current_shell()
	var mech := String(sh.get("mechanic", "ke"))

	if tank.gun["shells"].size() > 1 and tank.reload_left <= 0.0:
		var probe: Dictionary = tank.aim_probe(target)
		if probe.get("show", false) and probe.get("result", "") == "nonpen":
			_switch_shell(d)
		elif mech == "he" and probe.get("result", "") == "pen" and d > 150.0 and randf() < 0.02:
			pass

	var aimed := absf(wrapf(tank.aim_yaw_target - tank.turret_yaw, -PI, PI)) < deg_to_rad(3.0) \
		and absf(tank.aim_pitch_target - tank.gun_pitch) < deg_to_rad(2.5)
	var los_ok: bool = d < 250.0 or not world.los_blocked(tank.gun_pivot_global(), target.global_position + Vector3(0, 1.0, 0))
	var ready := tank.reload_left <= 0.0 and tank.can_fire
	if OS.get_environment("PW_DEBUG") != "":
		if not los_ok: dbg_los += 1
		elif not aimed: dbg_not_aimed += 1
		elif ready: dbg_gate += 1
	if ready and aimed and los_ok:
		if probe_gate(d):
			var shot: Dictionary = tank.try_fire()
			if not shot.is_empty():
				dbg_fired += 1
				match_dir.register_shot(tank, target)
	if tank.has_method("try_fire_mg") and d < 320.0 and los_ok:
		if tank.reload_left > 0.0 or String(tank.gun.get("kind", "cannon")) == "launcher":
			if randf() < 0.14 + skill * 0.2:
				tank.try_fire_mg()

func probe_gate(d: float) -> bool:
	if skill > 0.7:
		return true
	if patience < 0.3:
		return true
	var probe: Dictionary = tank.aim_probe(target)
	var res: String = probe.get("result", "")
	if res == "pen":
		return true
	if res == "nonpen" and patience > 0.75:
		return randf() < 0.25
	return randf() < 0.65

func _switch_shell(d: float) -> bool:
	var gun: Dictionary = tank.gun
	if gun["shells"].size() < 2:
		return false
	var best_i := -1
	var best_score := -1e9
	for i in gun["shells"].size():
		var s: Dictionary = GameData.shell_entry(gun["shells"][i])
		var mech := String(s.get("mechanic", "ke"))
		var score := 0.0
		match mech:
			"ke":
				score = 100.0 if d < 900.0 else 60.0
			"ce":
				score = 80.0
			"he":
				score = 40.0 if d < 400.0 else 20.0
		if s.get("vel", 800.0) < 350.0:
			score -= 30.0
		if i == tank.shell_index:
			score -= 200.0
		if score > best_score:
			best_score = score
			best_i = i
	if best_i >= 0 and best_i != tank.shell_index:
		tank.shell_index = best_i
		return true
	return false
