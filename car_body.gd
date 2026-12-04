extends Node3D
class_name CarBody

signal crashed(impact: float)
signal big_air(air_time: float)

var world: GameWorld
var visual: Node3D
var stats := {}
var car_id := "beater"

var yaw := 0.0
var vel := Vector3.ZERO
var vy := 0.0
var airborne := false
var air_time := 0.0
var last_ground_vy := 0.0

var steer_in := 0.0
var throttle_in := 0.0
var brake_in := 0.0
var handbrake_in := false
var nitro_in := false
var nitro_active := false

var steer_smooth := 0.0
var damage := 0.0
var nitro_amount := 0.0
var drifting := false
var drift_score := 0.0
var wheels_viz := []
var pitch_spring := 0.0
var roll_spring := 0.0
var pitch_vel := 0.0
var roll_vel := 0.0
var smoke: CPUParticles3D
var skid_pool: Array = []
var skid_idx := 0
var wrecked := false

const CAR_RADIUS := 1.35

func _init() -> void:
	visual = Node3D.new()
	add_child(visual)

func setup(p_world: GameWorld, p_car_id: String, tuning: Dictionary) -> void:
	world = p_world
	car_id = p_car_id
	var spec := Data.get_car(p_car_id)
	stats = Data.tuned_stats(p_car_id, tuning)
	for child in visual.get_children():
		visual.remove_child(child)
		child.free()
	for mi in skid_pool:
		mi.queue_free()
	skid_pool.clear()
	skid_idx = 0
	wheels_viz = []
	var v := CarFactory.build_car(spec, tuning, true)
	visual.add_child(v)
	wheels_viz = v.get_meta("wheels")
	nitro_amount = 1.0
	smoke = CarFactory.make_smoke(false)
	smoke.position = Vector3(0, 1.2, 1.8)
	visual.add_child(smoke)
	var skid_mesh := PlaneMesh.new()
	skid_mesh.size = Vector2(0.28, 0.9)
	var skid_mat := StandardMaterial3D.new()
	skid_mat.albedo_color = Color(0.05, 0.05, 0.05, 0.45)
	skid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skid_mesh.material = skid_mat
	for i in range(48):
		var mi := MeshInstance3D.new()
		mi.mesh = skid_mesh
		mi.rotation_degrees = Vector3(-90, 0, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		world.add_child(mi)
		skid_pool.append(mi)

func forward() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))

func speed() -> float:
	return vel.length()

func forward_speed() -> float:
	return vel.dot(forward())

func speed_kmh() -> float:
	return speed() * 3.6

func perf_mult() -> float:
	return 1.0 - damage * 0.35

func _physics_process(delta: float) -> void:
	if wrecked:
		vel = vel.lerp(Vector3.ZERO, delta * 2.0)
		var h0 := world.ground_height(position.x, position.z)
		position.y = h0
		_update_visual(delta)
		return
	var fwd := forward()
	var along := forward_speed()
	var lateral_vec := vel - fwd * along
	var surface_grip := world.grip_at(position.x, position.z)
	var wet: float = float(get_meta("wet", 0.0))
	surface_grip *= lerpf(1.0, 0.72, wet)
	var offroad_slow := 1.0 if surface_grip > 0.9 else 0.85
	var top: float = stats["top"] * perf_mult() * offroad_slow
	var power: float = stats["power"] * perf_mult()
	if surface_grip < 1.0:
		power *= lerpf(1.0, 0.75, 1.0 - surface_grip)
	var nitro_lvl := int(stats.get("nitrous", 0))
	nitro_active = nitro_in and nitro_amount > 0.01 and nitro_lvl > 0 and along > 1.0
	var nitro_boost := 0.0
	if nitro_active:
		nitro_boost = power * (0.5 + 0.28 * nitro_lvl)
		nitro_amount = maxf(nitro_amount - delta * 0.35, 0.0)
	else:
		nitro_amount = minf(nitro_amount + delta * 0.03 * (1.0 + nitro_lvl), 1.0)
	var accel := 0.0
	if not airborne:
		if throttle_in > 0.0:
			var curve := clampf(1.0 - along / maxf(top, 1.0), 0.0, 1.0)
			accel = (power + nitro_boost) * throttle_in * (0.35 + 0.65 * curve)
		if brake_in > 0.0:
			if along > 0.5:
				accel -= stats["brake"] * brake_in
			else:
				accel -= power * 0.5 * brake_in * clampf(1.0 - (-along) / (top * 0.3), 0.0, 1.0)
		accel -= along * 0.02 + signf(along) * 0.6
		if handbrake_in:
			accel -= signf(along) * stats["brake"] * 0.55
	along += accel * delta
	along = clampf(along, -top * 0.35, top)
	var max_steer := lerpf(0.62, 0.22, clampf(absf(along) / maxf(top, 1.0), 0.0, 1.0))
	var susp := 1.0 + int(stats.get("suspension", 0)) * 0.08
	var steer_target := steer_in * max_steer * susp
	steer_smooth = lerpf(steer_smooth, steer_target, delta * 9.0)
	var yaw_rate := 0.0
	if not airborne:
		yaw_rate = steer_smooth * along * 0.42 / (absf(along) * 0.28 + 2.2)
		if handbrake_in and absf(along) > 4.0:
			yaw_rate *= 1.5
	yaw -= yaw_rate * delta * 2.4
	var grip: float = stats["grip"] * surface_grip
	var lat_damp := 10.0 * grip
	if handbrake_in:
		lat_damp *= 0.28
	if drifting or airborne:
		lat_damp *= 0.6
	lateral_vec = lateral_vec.lerp(Vector3.ZERO, clampf(lat_damp * delta, 0.0, 1.0))
	if lateral_vec.length() > 3.5 and absf(along) > 6.0 and not airborne:
		drifting = true
		drift_score += lateral_vec.length() * delta * 10.0
	else:
		drifting = false
	var new_fwd := forward()
	vel = new_fwd * along + lateral_vec
	var new_pos := position + vel * delta
	var h := world.ground_height(new_pos.x, new_pos.z)
	if not airborne:
		if h < position.y - 0.35:
			airborne = true
			vy = maxf(last_ground_vy, 0.0)
			air_time = 0.0
		else:
			new_pos.y = lerpf(position.y, h, clampf(18.0 * delta, 0.0, 1.0))
			last_ground_vy = clampf((new_pos.y - position.y) / maxf(delta, 0.001), -30.0, 30.0)
			if absf(last_ground_vy) < 0.4:
				last_ground_vy = 0.0
	if airborne:
		air_time += delta
		vy -= 22.0 * delta
		new_pos.y = position.y + vy * delta
		if new_pos.y <= h:
			new_pos.y = h
			airborne = false
			var impact := -vy
			vy = 0.0
			last_ground_vy = 0.0
			if air_time > 1.2:
				emit_signal("big_air", air_time)
			if impact > 7.0:
				_add_damage(impact * 0.008)
				emit_signal("crashed", impact * 0.5)
			vel *= 0.85
	var col := world.collide_circle(Vector3(new_pos.x, new_pos.y, new_pos.z), CAR_RADIUS)
	if col["hit"]:
		var push: Vector3 = col["push"]
		new_pos += push
		var n := push.normalized()
		var into := vel.dot(n)
		if into < 0.0:
			var impact := -into
			vel -= n * into * 1.35
			if impact > 5.0:
				_add_damage(impact * 0.012 / maxf(float(stats["tough"]), 0.5))
				emit_signal("crashed", impact)
				vel *= 0.7
	new_pos.x = clampf(new_pos.x, -1210.0, 1210.0)
	new_pos.z = clampf(new_pos.z, -1210.0, 1210.0)
	position = new_pos
	if smoke:
		smoke.emitting = damage > 0.55
		smoke.amount = 36 if damage > 0.8 else 24
	_update_visual(delta)
	_update_skids()

func _add_damage(amount: float) -> void:
	damage = clampf(damage + amount, 0.0, 1.0)
	if visual.get_child_count() > 0:
		CarFactory.apply_damage_visual(visual.get_child(0), damage)

func repair() -> void:
	damage = 0.0
	nitro_amount = 1.0
	wrecked = false
	if visual.get_child_count() > 0:
		CarFactory.apply_damage_visual(visual.get_child(0), 0.0)

func _update_visual(delta: float) -> void:
	rotation = Vector3.ZERO
	visual.rotation.y = yaw + PI
	var fwd := forward()
	var roll := 0.0
	var pitch := 0.0
	if airborne:
		pitch = clampf(-vy * 0.03, -0.35, 0.35)
	else:
		var ahead := world.ground_height(position.x + fwd.x * 2.0, position.z + fwd.z * 2.0)
		var behind := world.ground_height(position.x - fwd.x * 2.0, position.z - fwd.z * 2.0)
		pitch = clampf((behind - ahead) * 0.12, -0.4, 0.4)
		var right := Vector3(fwd.z, 0.0, -fwd.x)
		var left_h := world.ground_height(position.x - right.x * 1.5, position.z - right.z * 1.5)
		var right_h := world.ground_height(position.x + right.x * 1.5, position.z + right.z * 1.5)
		roll = clampf((left_h - right_h) * 0.1, -0.3, 0.3)
		roll -= clampf(steer_smooth * forward_speed() * 0.009, -0.13, 0.13)
		if drifting:
			roll += clampf(steer_smooth * forward_speed() * 0.004, -0.08, 0.08)
	pitch_vel += (pitch - pitch_spring) * 46.0 * delta - pitch_vel * 8.5 * delta
	pitch_spring += pitch_vel * delta
	roll_vel += (roll - roll_spring) * 46.0 * delta - roll_vel * 8.5 * delta
	roll_spring += roll_vel * delta
	visual.rotation.x = clampf(pitch_spring, -0.5, 0.5)
	visual.rotation.z = clampf(roll_spring, -0.5, 0.5)
	var spin := forward_speed() * delta / 0.35
	for i in range(wheels_viz.size()):
		var w: Node3D = wheels_viz[i]
		w.rotation.x -= spin
		if i < 2:
			w.rotation.y = steer_smooth * 0.85

func _update_skids() -> void:
	var active := (drifting or (handbrake_in and speed() > 6.0)) and not airborne
	if not active:
		return
	var fwd := forward()
	var right := Vector3(fwd.z, 0.0, -fwd.x)
	var rear := position - fwd * 1.6
	for sgn: float in [-1.0, 1.0]:
		var p := rear + right * sgn * 0.8
		var mi: MeshInstance3D = skid_pool[skid_idx]
		skid_idx = (skid_idx + 1) % skid_pool.size()
		mi.visible = true
		mi.global_position = Vector3(p.x, world.ground_height(p.x, p.z) + 0.04, p.z)
		mi.rotation.y = yaw

func hide_skids() -> void:
	for mi in skid_pool:
		mi.visible = false

func gear_and_rpm() -> Dictionary:
	var top := maxf(float(stats["top"]), 1.0)
	var s := clampf(forward_speed() / top, 0.0, 1.0)
	var gear := clampi(int(s * 6.0), 0, 5)
	var gear_low := gear / 6.0
	var gear_high := (gear + 1) / 6.0
	var band := (s - gear_low) / maxf(gear_high - gear_low, 0.001)
	return {"gear": gear + 1, "rpm": clampf(band, 0.0, 1.0)}

func wreck() -> void:
	wrecked = true
	if smoke:
		smoke.amount = 40
		smoke.emitting = true
