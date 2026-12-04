extends Node3D
class_name AICar

enum Kind {TRAFFIC, POLICE, RIVAL}

var kind := Kind.TRAFFIC
var world: GameWorld
var visual: Node3D
var wheels_viz := []
var smoke: CPUParticles3D

var spec_id := "traffic_sedan"
var stats := {}

var edge := 0
var t_on_edge := 0.0
var dir_sign := 1
var speed := 0.0
var target_speed := 10.0
var blocked := 999.0

var yaw := 0.0
var hp := 1.0
var wrecked := false
var wreck_timer := 0.0
var stuck_timer := 0.0
var reversing := 0.0

var route: PackedVector3Array = []
var route_idx := 0
var finished := false
var rubber := 1.0
var base_speed := 26.0

var siren_t := 0.0
var shove := Vector3.ZERO

const AI_RADIUS := 1.35

func setup(p_world: GameWorld, p_kind: int, p_spec_id: String, tuning: Dictionary) -> void:
	world = p_world
	kind = p_kind
	spec_id = p_spec_id
	stats = Data.tuned_stats(p_spec_id, {"upgrades": {}})
	if visual != null:
		remove_child(visual)
		visual.free()
	visual = Node3D.new()
	add_child(visual)
	var spec := Data.get_car(p_spec_id)
	var tune := {"paint": randi() % 8 if kind == Kind.TRAFFIC else -1}
	var v := CarFactory.build_car(spec, tune, false)
	visual.add_child(v)
	wheels_viz = v.get_meta("wheels")
	smoke = CarFactory.make_smoke(true)
	smoke.position = Vector3(0, 1.2, 1.6)
	visual.add_child(smoke)
	smoke.emitting = false
	target_speed = rng_speed()

func rng_speed() -> float:
	match kind:
		Kind.TRAFFIC:
			return randf_range(7.0, 12.0)
		Kind.POLICE:
			return float(stats["top"]) * randf_range(0.85, 0.95)
		_:
			return base_speed

func _ready() -> void:
	if visual == null:
		visual = Node3D.new()
		add_child(visual)

func start_on_edge(e_idx: int, t: float, p_dir: int) -> void:
	edge = e_idx
	t_on_edge = t
	dir_sign = p_dir
	var p := world.lane_point(edge, t_on_edge, dir_sign < 0)
	position = p
	var d := world.edge_dir(edge)
	if dir_sign < 0:
		d = -d
	yaw = atan2(d.x, d.y)
	speed = target_speed * 0.5

func is_traffic() -> bool:
	return kind == Kind.TRAFFIC

func set_route(points: PackedVector3Array, p_base_speed: float) -> void:
	route = points
	route_idx = 0
	finished = false
	base_speed = p_base_speed
	target_speed = base_speed

func progress() -> float:
	if route.is_empty() or finished:
		return float(route.size()) * 1000.0
	var d := 999.0
	if route_idx < route.size():
		d = Vector2(position.x, position.z).distance_to(Vector2(route[route_idx].x, route[route_idx].z))
	return float(route_idx) + clampf(1.0 - d / 60.0, 0.0, 0.9)

func _physics_process(delta: float) -> void:
	if wrecked:
		wreck_timer += delta
		speed = lerpf(speed, 0.0, delta * 3.0)
		if smoke:
			smoke.emitting = true
	else:
		if smoke:
			smoke.emitting = hp < 0.4
	match kind:
		Kind.TRAFFIC:
			_update_traffic(delta)
		Kind.POLICE:
			_update_chase(delta)
		Kind.RIVAL:
			_update_rival(delta)
	_apply_shove(delta)
	_update_visual(delta)

func _update_traffic(delta: float) -> void:
	if wrecked:
		return
	var e: Dictionary = world.edges[edge]
	var len: float = maxf(float(e["len"]), 0.1)
	var desired := target_speed
	if blocked < 10.0:
		desired = 0.0
	elif blocked < 22.0:
		desired = target_speed * (blocked - 10.0) / 12.0
	speed = lerpf(speed, desired, clampf(delta * 1.5, 0.0, 1.0))
	t_on_edge += speed * delta / len * float(dir_sign)
	while t_on_edge >= 1.0:
		var leftover := (t_on_edge - 1.0) * len
		var node_idx: int = e["b"]
		var from_dir := world.edge_dir(edge)
		var next_e := world.next_edge_choice(node_idx, from_dir, edge)
		var ne: Dictionary = world.edges[next_e]
		dir_sign = 1 if int(ne["a"]) == node_idx else -1
		edge = next_e
		e = ne
		len = maxf(float(e["len"]), 0.1)
		t_on_edge = leftover / len
	while t_on_edge < 0.0:
		var leftover2 := -t_on_edge * len
		var node_idx2: int = e["a"]
		var from_dir2 := -world.edge_dir(edge)
		var next_e2 := world.next_edge_choice(node_idx2, from_dir2, edge)
		var ne2: Dictionary = world.edges[next_e2]
		dir_sign = 1 if int(ne2["a"]) == node_idx2 else -1
		edge = next_e2
		e = ne2
		len = maxf(float(e["len"]), 0.1)
		t_on_edge = 1.0 - leftover2 / len
	var p := world.lane_point(edge, t_on_edge, dir_sign < 0)
	position = p
	var d := world.edge_dir(edge)
	if dir_sign < 0:
		d = -d
	yaw = atan2(d.x, d.y)

func _steer_toward(target: Vector3, delta: float, turn_rate: float) -> void:
	var to_target := target - position
	var want := atan2(to_target.x, to_target.z)
	var diff := wrapf(want - yaw, -PI, PI)
	var rate := turn_rate * clampf(speed / 8.0, 0.4, 1.4)
	yaw += clampf(diff, -rate * delta, rate * delta)

func _move_free(delta: float, accel: float, max_spd: float) -> void:
	if reversing > 0.0:
		reversing -= delta
		speed = lerpf(speed, -6.0, delta * 2.0)
	else:
		speed = lerpf(speed, max_spd, clampf(delta * accel / 10.0, 0.0, 1.0))
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var new_pos := position + fwd * speed * delta + shove * delta
	shove = shove.lerp(Vector3.ZERO, delta * 4.0)
	var h := world.ground_height(new_pos.x, new_pos.z)
	if h < position.y - 0.5:
		speed *= 0.9
	new_pos.y = lerpf(position.y, h, clampf(14.0 * delta, 0.0, 1.0))
	var col := world.collide_circle(new_pos, AI_RADIUS)
	if col["hit"]:
		new_pos += col["push"]
		speed *= 0.75
		stuck_timer += delta * 4.0
	new_pos.x = clampf(new_pos.x, -1210.0, 1210.0)
	new_pos.z = clampf(new_pos.z, -1210.0, 1210.0)
	position = new_pos

func _update_chase(delta: float) -> void:
	if wrecked:
		return
	siren_t += delta
	var player = get_meta("player", null)
	if player == null:
		return
	var target: Vector3 = player.position + (player.vel if "vel" in player else Vector3.ZERO) * 0.4
	var dist := position.distance_to(player.position)
	var max_spd := target_speed * rubber
	if dist < 25.0:
		max_spd = maxf(float(player.speed()) + 3.0, 12.0)
	_steer_toward(target, delta, 2.2)
	if speed < 2.0 and dist > 6.0:
		pass
		stuck_timer += delta
		if stuck_timer > 1.6:
			reversing = 0.9
			stuck_timer = 0.0
	else:
		stuck_timer = maxf(stuck_timer - delta, 0.0)
	_move_free(delta, 14.0, max_spd)

func _update_rival(delta: float) -> void:
	if wrecked or finished:
		return
	if route_idx >= route.size():
		finished = true
		return
	var target := route[route_idx]
	var d2 := Vector2(position.x, position.z).distance_to(Vector2(target.x, target.z))
	if d2 < 9.0:
		route_idx += 1
		if route_idx >= route.size():
			finished = true
			return
		target = route[route_idx]
	var turn_amount := 0.0
	if route_idx + 1 < route.size():
		var next := route[route_idx + 1]
		var cur_dir := (target - position).normalized()
		var next_dir := (next - target).normalized()
		turn_amount = 1.0 - cur_dir.dot(next_dir)
	var corner_slow := lerpf(0.55, 1.0, clampf(1.0 - turn_amount * 1.6, 0.0, 1.0))
	var max_spd := base_speed * rubber * corner_slow
	_steer_toward(target, delta, 2.6)
	_move_free(delta, 16.0, max_spd)

func _apply_shove(delta: float) -> void:
	if shove.length() > 0.2 and is_traffic():
		var new_pos := position + shove * delta
		shove = shove.lerp(Vector3.ZERO, delta * 5.0)
		new_pos.y = world.ground_height(new_pos.x, new_pos.z)
		var col := world.collide_circle(new_pos, AI_RADIUS)
		if col["hit"]:
			new_pos += col["push"]
		position = new_pos

func _update_visual(delta: float) -> void:
	visual.rotation.y = yaw + PI
	visual.rotation.x = lerpf(visual.rotation.x, 0.0, delta * 5.0)
	var spin := speed * delta / 0.35
	for w in wheels_viz:
		w.rotation.x -= spin
	if kind == Kind.POLICE and is_instance_valid(visual) and visual.get_child_count() > 0 and not wrecked:
		CarFactory.set_siren(visual.get_child(0), siren_t, true)

func take_hit(impact: float) -> void:
	hp -= impact * 0.02
	if hp <= 0.0 and not wrecked:
		wrecked = true
		wreck_timer = 0.0
		if smoke:
			smoke.emitting = true

func repair_ai() -> void:
	hp = 1.0
	wrecked = false
	smoke.emitting = false
