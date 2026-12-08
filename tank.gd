class_name Tank
extends Node3D
## A tank with War Thunder style armor / module / crew simulation. No health bar:
## the tank dies when its crew is wiped out or the ammo rack detonates.

signal damaged(info: Dictionary)
signal knocked_out(info: Dictionary)
signal module_changed(mod_id: String, state: String)

const DEG := PI / 180.0
const STATE_OK := "ok"
const STATE_DMG := "damaged"
const STATE_DEAD := "destroyed"

var tank_id: String
var data: Dictionary
var gun: Dictionary
var model: TankModel
var rng := RandomNumberGenerator.new()
var is_player := false
var alive := true
var display_name: String

# --- driving state ---
var vel_l := 0.0
var vel_r := 0.0
var throttle_in := 0.0
var steer_in := 0.0
var forward_speed := 0.0
var yaw_rate := 0.0
var ground_h := 0.0
var _vis_pitch := 0.0
var _vis_roll := 0.0
var _last_accel := 0.0

# --- gun state ---
var turret_yaw := 0.0
var gun_pitch := 4.0
var _turret_vel := 0.0
var aim_yaw_target := 0.0
var aim_pitch_target := 4.0
var reload_left := 0.0
var shell_index := 0
var dispersion := 0.35
var shell_spawner: Callable
var can_fire := true

# --- damage state ---
var modules := {}
var crew := {}
var burning := 0.0
var _burn_tick := 0.0
var death_cause := ""
var smoke_emitter: CPUParticles3D
var fire_emitter: CPUParticles3D
var _blob: MeshInstance3D

func setup(id: String, player: bool) -> void:
	tank_id = id
	is_player = player
	data = GameData.TANKS[id]
	gun = GameData.GUNS[data["gun"]]
	display_name = data["name"]
	rng.randomize()
	aim_yaw_target = 0.0
	aim_pitch_target = 4.0
	for m in data["modules"]:
		modules[m["id"]] = {
			"id": m["id"], "name": m["name"], "short": m["short"],
			"hp": float(m["hp"]), "max": float(m["hp"]),
			"repair": float(m["repair"]), "turret": m["turret"],
			"pos": m["pos"], "size": m["size"], "def": m,
			"state": STATE_OK,
		}
	for tz in data["track_zones"]:
		var side_name := "Left track" if tz["id"] == "track_l" else "Right track"
		var side_short := "TRK L" if tz["id"] == "track_l" else "TRK R"
		modules[tz["id"]] = {
			"id": tz["id"], "name": side_name, "short": side_short,
			"hp": 34.0, "max": 34.0, "repair": 8.0, "turret": false,
			"pos": tz["pos"], "size": tz["size"], "def": {},
			"state": STATE_OK,
		}
	for c in data["crew"]:
		crew[c["id"]] = {"id": c["id"], "name": c["name"], "short": c["short"],
			"alive": true, "injured": false, "def": c}

	model = TankModel.new()
	model.name = "Model"
	add_child(model)
	model.build(data)

	smoke_emitter = Effects.make_smoke(1.6)
	smoke_emitter.emitting = false
	add_child(smoke_emitter)
	fire_emitter = Effects.make_fire(1.1)
	fire_emitter.position = Vector3(0, 1.9, -1.4)
	fire_emitter.emitting = false
	add_child(fire_emitter)

	_blob = Effects.make_blob_shadow(data["hull"]["width"] + 0.5, data["hull"]["length"] + 0.8)
	add_child(_blob)

func crew_alive_count() -> int:
	var n := 0
	for k in crew:
		if crew[k]["alive"]:
			n += 1
	return n

func module_state(rec: Dictionary) -> String:
	if rec["hp"] <= 0.0:
		return STATE_DEAD
	if rec["hp"] < rec["max"] * 0.5:
		return STATE_DMG
	return STATE_OK

# ------------------------------------------------------------------ armor ---

func _plate_basis(p: Dictionary) -> Basis:
	if p.has("rot"):
		return Basis.from_euler(Vector3(p["rot"][0], p["rot"][1], p["rot"][2]) * DEG)
	return Basis.IDENTITY

## All collidable armor boxes of this tank in world space.
func armor_boxes() -> Array:
	var out: Array = []
	var rot_q := global_transform.basis.get_rotation_quaternion()
	for p in data["plates"]:
		out.append({
			"id": p["id"], "plate": p, "is_track": false, "tank": self,
			"center": global_transform * p["pos"],
			"basis": Basis(rot_q) * _plate_basis(p), "size": p["size"],
		})
	var tur := model.turret()
	var trot_q := tur.global_transform.basis.get_rotation_quaternion()
	for p in data["turret_plates"]:
		out.append({
			"id": p["id"], "plate": p, "is_track": false, "tank": self,
			"center": tur.global_transform * p["pos"],
			"basis": Basis(trot_q) * _plate_basis(p), "size": p["size"],
		})
	for tz in data["track_zones"]:
		out.append({
			"id": tz["id"], "plate": {"id": tz["id"], "label": "Tracks", "thick": 12.0},
			"is_track": true, "tank": self,
			"center": global_transform * tz["pos"],
			"basis": Basis(rot_q), "size": tz["size"],
		})
	return out

## Test a world-space segment against all armor of this tank; nearest hit or {}.
func segment_hit(from: Vector3, to: Vector3) -> Dictionary:
	var seg := to - from
	var seg_len := seg.length()
	if seg_len < 0.0001:
		return {}
	var dir := seg / seg_len
	var closest := Geometry3D.get_closest_point_to_segment(global_position, from, to)
	var hull: Dictionary = data["hull"]
	var bound_r: float = maxf(hull["length"], hull["width"]) * 0.62 + 1.2
	if closest.distance_to(global_position) > bound_r:
		return {}
	var best_t := INF
	var best := {}
	for box in armor_boxes():
		var inv: Basis = (box["basis"] as Basis).inverse()
		var bc: Vector3 = box["center"]
		var bsz: Vector3 = box["size"]
		var o: Vector3 = inv * (from - bc)
		var d: Vector3 = inv * dir
		var t := GameData.ray_box_t(o, d, Vector3.ZERO, bsz)
		if t >= 0.0 and t <= seg_len and t < best_t:
			best_t = t
			best = box.duplicate()
			best["t"] = t
			best["local_normal"] = Tank._entry_normal(o, d, bsz)
	if best.is_empty():
		return {}
	best["point"] = from + dir * best["t"]
	best["normal"] = (best["basis"] * best["local_normal"]).normalized()
	best["dist"] = best["t"]
	return best

static func _entry_normal(o: Vector3, d: Vector3, size: Vector3) -> Vector3:
	var half := size * 0.5
	var best_axis := 0
	var best_t := -INF
	for i in 3:
		if absf(d[i]) < 0.00001:
			continue
		var t1 := (-half[i] - o[i]) / d[i]
		var t2 := (half[i] - o[i]) / d[i]
		var entry := minf(t1, t2)
		if entry > best_t:
			best_t = entry
			best_axis = i
	var n := Vector3.ZERO
	n[best_axis] = -signf(d[best_axis])
	return n

func _interior_test(from_world: Vector3, dir_world: Vector3, center_world: Vector3, size: Vector3, max_t: float) -> Vector2:
	var span := GameData.ray_box_span(from_world, dir_world, center_world, size)
	if span.x >= 0.0 and span.x <= max_t:
		return span
	return Vector2(-1.0, -1.0)

func _box_world_center(turret_local: bool, pos: Vector3) -> Vector3:
	if turret_local:
		var tur := model.turret()
		var pivot: Vector3 = data["turret"]["pivot"]
		return tur.global_transform * (pos - pivot)
	return global_transform * pos

# ------------------------------------------------------- impact resolution ---

## Resolve a shell impact. `hit` comes from segment_hit; `shell_dir` is the
## incoming flight direction (normalized). Returns a report dictionary.
func resolve_impact(shell: Dictionary, hit: Dictionary, shell_dir: Vector3) -> Dictionary:
	var info := {
		"tank": self, "shell": shell, "plate_id": hit["id"],
		"plate_label": hit["plate"].get("label", hit["id"]),
		"point": hit["point"], "normal": hit["normal"], "dist": hit.get("flight", hit["dist"]),
		"modules": [], "crew": [], "trace": [], "detonation": false,
		"fire": false, "result": "nonpen", "angle": 0.0, "los": 0.0, "pen_roll": 0.0,
	}
	var local_hit: Vector3 = global_transform.affine_inverse() * hit["point"]
	var trace_xz := Vector2(local_hit.z, local_hit.y)

	if hit["is_track"]:
		var side := "track_l" if hit["id"] == "track_l" else "track_r"
		_damage_module(side, shell["damage"] * 0.85, info)
		info["result"] = "pen"
		info["los"] = 12.0
		info["trace"] = [trace_xz]
		_finish_impact(info)
		return info

	var cosang := clampf((-shell_dir).dot(hit["normal"]), -1.0, 1.0)
	var angle := rad_to_deg(acos(cosang))
	if shell["type"] == "he":
		_resolve_he(shell, hit, info, shell_dir, local_hit, trace_xz)
	else:
		_resolve_ap(shell, hit, info, angle, shell_dir, local_hit, trace_xz)
	_finish_impact(info)
	return info

func _finish_impact(info: Dictionary) -> void:
	damaged.emit(info)

func _resolve_ap(shell: Dictionary, hit: Dictionary, info: Dictionary, angle: float, shell_dir: Vector3, local_hit: Vector3, trace_xz: Vector2) -> void:
	var res := GameData.resolve_ap(shell, hit["plate"], angle, hit.get("flight", hit["dist"]), rng)
	info["result"] = res["result"]
	info["angle"] = res["angle"]
	info["los"] = res["los"]
	info["pen_roll"] = res["pen_roll"]
	if res["result"] != "pen":
		if res["result"] == "ric":
			return
		var hit_local := local_hit
		for sid in ["periscope", "radio", "ring"]:
			var mp_local: Vector3 = global_transform.affine_inverse() * _box_world_center(modules[sid]["turret"], modules[sid]["pos"])
			if (mp_local - hit_local).length() < 1.3:
				_damage_module(sid, shell["damage"] * 0.18, info)
		if rng.randf() < 0.18:
			_injure_crew_near(hit_local, 0.10, info)
		return

	info["trace"] = [trace_xz]
	info["trace3d"] = [hit["point"]]
	var from: Vector3 = hit["point"] + shell_dir * 0.06
	var energy := 1.0
	var guard := 0
	var hit_ids := {}
	while energy > 0.14 and guard < 6:
		guard += 1
		var found := _first_interior_hit(from, shell_dir)
		if found.is_empty():
			break
		hit_ids[found["id"]] = true
		if found["kind"] == "module":
			_damage_module(found["id"], shell["damage"] * energy, info)
		else:
			_roll_crew_hit(found["id"], 0.42 + 0.33 * energy, 0.40, info)
		var exit_local: Vector3 = global_transform.affine_inverse() * found["exit"]
		info["trace"].append(Vector2(exit_local.z, exit_local.y))
		info["trace3d"].append(found["exit"])
		energy *= shell["spall_factor"]
		from = found["exit"] + shell_dir * 0.06
	if energy > 0.10:
		_shatter_splash(hit["point"], shell_dir, shell["damage"], hit_ids, info)
	if modules["ammo"]["hp"] <= 0.0 and rng.randf() < 0.75:
		info["detonation"] = true
		_detonate(info)
	elif rng.randf() < 0.14 and burning <= 0.0:
		_start_fire(info, 0.5)

## Post-pen fragmentation: the projectile breaks up inside and sprays the
## fighting compartment. Damages modules near the penetration channel that
## the main spall ray missed, plus nearby crew.
func _shatter_splash(entry: Vector3, shell_dir: Vector3, dmg: float, hit_ids: Dictionary, info: Dictionary) -> void:
	var entry_local: Vector3 = global_transform.affine_inverse() * entry
	var dir_local: Vector3 = (global_transform.basis.inverse() * shell_dir).normalized()
	var mid_local: Vector3 = entry_local + dir_local * 2.2
	for id in modules:
		if hit_ids.has(id) or modules[id]["hp"] <= 0.0:
			continue
		var mp_local: Vector3 = global_transform.affine_inverse() * _box_world_center(modules[id]["turret"], modules[id]["pos"])
		var d := mp_local.distance_to(mid_local)
		if d < 2.6:
			_damage_module(id, dmg * 0.34 * (1.0 - d / 2.6), info)
			info["trace3d"].append(_box_world_center(modules[id]["turret"], modules[id]["pos"]))
	for id in crew:
		if not crew[id]["alive"]:
			continue
		var cp_local: Vector3 = global_transform.affine_inverse() * _box_world_center(crew[id]["def"]["turret"], crew[id]["def"]["pos"])
		if cp_local.distance_to(mid_local) < 2.2 and rng.randf() < 0.30:
			_injure_crew(id, rng.randf() < 0.30, info)

func _resolve_he(shell: Dictionary, hit: Dictionary, info: Dictionary, shell_dir: Vector3, local_hit: Vector3, trace_xz: Vector2) -> void:
	var cosang := clampf((-shell_dir).dot(hit["normal"]), -1.0, 1.0)
	var angle := rad_to_deg(acos(cosang))
	info["angle"] = angle
	var res := GameData.resolve_he(shell, hit["plate"]["thick"], angle)
	info["los"] = res["los"]
	info["pen_roll"] = res["pen"]
	info["trace"] = [trace_xz]
	if res["result"] == "pen":
		info["result"] = "pen"
		info["trace3d"] = [hit["point"]]
		_interior_blast(local_hit, shell["blast_radius"] * 0.9, shell["damage"] * 1.1, info)
		if modules["ammo"]["hp"] <= 0.0 and rng.randf() < 0.75:
			info["detonation"] = true
			_detonate(info)
	else:
		info["result"] = "nonpen" if res["result"] == "nonpen" else "ric"
		_he_surface_spall(local_hit, shell, info)

## Non-penetrating HE still bashes the plate: fragments and shock punch
## through thin armor, shaking nearby modules and crew (War Thunder HE bang).
func _he_surface_spall(local_hit: Vector3, shell: Dictionary, info: Dictionary) -> void:
	var reach := clampf(shell["blast_radius"] * 0.45, 0.8, 2.2)
	for id in modules:
		var m: Dictionary = modules[id]
		if id == "track_l" or id == "track_r" or m["hp"] <= 0.0:
			continue
		var mp_local: Vector3 = global_transform.affine_inverse() * _box_world_center(m["turret"], m["pos"])
		var d := mp_local.distance_to(local_hit)
		if d < reach:
			_damage_module(id, shell["damage"] * 0.30 * (1.0 - d / reach), info)
	_injure_crew_near(local_hit, 0.22, info)

## HE blast against the outside of this tank (near miss on the ground).
func surface_blast(world_point: Vector3, shell: Dictionary, info: Dictionary) -> void:
	var local_center: Vector3 = global_transform.affine_inverse() * world_point
	var radius: float = shell["blast_radius"]
	if modules["track_l"]["hp"] > 0.0 and absf(local_center.x + data["track_width"] * 0.5) < 1.0:
		_damage_module("track_l", shell["damage"] * 0.4, info)
	if modules["track_r"]["hp"] > 0.0 and absf(local_center.x - data["track_width"] * 0.5) < 1.0:
		_damage_module("track_r", shell["damage"] * 0.4, info)
	for sid in ["periscope", "radio", "ring", "transmission"]:
		var mp_local: Vector3 = global_transform.affine_inverse() * _box_world_center(modules[sid]["turret"], modules[sid]["pos"])
		if (mp_local - local_center).length() < radius * 0.5:
			_damage_module(sid, shell["damage"] * 0.2, info)
	if rng.randf() < 0.14:
		_injure_crew_near(local_center, 0.15, info)

func _first_interior_hit(from_world: Vector3, dir_world: Vector3) -> Dictionary:
	var seg_len := 9.0
	var best_t := seg_len
	var best := {}
	for id in modules:
		var m: Dictionary = modules[id]
		var c := _box_world_center(m["turret"], m["pos"])
		var span := _interior_test(from_world, dir_world, c, m["size"], best_t)
		if span.x >= 0.0 and span.x < best_t:
			best_t = span.x
			best = {"kind": "module", "id": id, "t": span.x, "exit_t": span.y}
	for id in crew:
		var cdef: Dictionary = crew[id]["def"]
		if not crew[id]["alive"]:
			continue
		var c2 := _box_world_center(cdef["turret"], cdef["pos"])
		var span2 := _interior_test(from_world, dir_world, c2, cdef["size"], best_t)
		if span2.x >= 0.0 and span2.x < best_t:
			best_t = span2.x
			best = {"kind": "crew", "id": id, "t": span2.x, "exit_t": span2.y}
	if best.is_empty():
		return {}
	best["exit"] = from_world + dir_world * (best["exit_t"] + 0.06)
	return best

func _injure_crew_near(local_point: Vector3, chance: float, info: Dictionary = {}) -> void:
	for id in crew:
		var c: Dictionary = crew[id]
		if not c["alive"]:
			continue
		var cp_local: Vector3 = global_transform.affine_inverse() * _box_world_center(c["def"]["turret"], c["def"]["pos"])
		if (cp_local - local_point).length() < 0.9 and rng.randf() < chance:
			_injure_crew(id, rng.randf() < 0.4, info)

func _roll_crew_hit(id: String, wound_chance: float, kill_chance: float, info: Dictionary) -> void:
	if not crew[id]["alive"]:
		return
	if rng.randf() < wound_chance:
		_injure_crew(id, rng.randf() < kill_chance, info)

func _interior_blast(center_local: Vector3, radius: float, dmg: float, info: Dictionary) -> void:
	for id in modules:
		var m: Dictionary = modules[id]
		var mp_local: Vector3 = global_transform.affine_inverse() * _box_world_center(m["turret"], m["pos"])
		var dd := (mp_local - center_local).length()
		if dd < radius:
			_damage_module(id, dmg * (1.0 - dd / radius) * 0.8, info)
	for id in crew:
		var c: Dictionary = crew[id]
		if not c["alive"]:
			continue
		var cp_local: Vector3 = global_transform.affine_inverse() * _box_world_center(c["def"]["turret"], c["def"]["pos"])
		var dd2 := (cp_local - center_local).length()
		if dd2 < radius * 0.8:
			_injure_crew(id, rng.randf() < (1.0 - dd2 / (radius * 0.8)) * 0.7, info)

func _injure_crew(id: String, killed: bool, info: Dictionary) -> void:
	var c: Dictionary = crew[id]
	if not c["alive"]:
		return
	if killed:
		c["alive"] = false
		c["injured"] = false
		if info.has("crew"):
			info["crew"].append({"id": id, "killed": true})
		module_changed.emit(id, "crew_dead")
	else:
		c["injured"] = true
		if info.has("crew"):
			info["crew"].append({"id": id, "killed": false})
		module_changed.emit(id, "crew_hurt")
	_check_death(info)

func _damage_module(id: String, amount: float, info: Dictionary) -> void:
	var m: Dictionary = modules[id]
	if m["hp"] <= 0.0:
		return
	var before := module_state(m)
	m["hp"] = maxf(0.0, m["hp"] - amount)
	var after := module_state(m)
	if after != before:
		module_changed.emit(id, after)
	if info.has("modules"):
		info["modules"].append({"id": id, "hp": m["hp"], "max": m["max"]})
	if id == "engine" and after == STATE_DEAD and rng.randf() < 0.45:
		_start_fire(info, 1.0)
	if (id == "fuel_l" or id == "fuel_r") and after == STATE_DEAD and rng.randf() < 0.5:
		_start_fire(info, 1.0)
	_check_death(info)

func _start_fire(info: Dictionary, chance: float) -> void:
	if burning > 0.0 or rng.randf() > chance:
		return
	burning = rng.randf_range(4.0, 7.0)
	_burn_tick = 0.0
	if info.has("fire"):
		info["fire"] = true

func _check_death(info: Dictionary) -> void:
	if not alive:
		return
	if crew_alive_count() == 0:
		_die(info, "crew")

func _detonate(info: Dictionary) -> void:
	info["detonation"] = true
	for id in crew:
		if crew[id]["alive"]:
			crew[id]["alive"] = false
			if info.has("crew"):
				info["crew"].append({"id": id, "killed": true})
	if alive:
		_die(info, "ammo")

func _die(info: Dictionary, cause: String) -> void:
	alive = false
	death_cause = cause
	burning = 0.0
	darken_wreck()
	smoke_emitter.emitting = true
	if cause == "ammo":
		fire_emitter.position = Vector3(0, 2.0, 0)
		fire_emitter.emitting = true
		var tw := create_tween()
		tw.tween_property(model.turret(), "position:y", 3.6, 0.4).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(model.turret(), "rotation:z", rng.randf_range(-1.2, 1.2), 0.4)
		tw.tween_property(model.turret(), "position:y", data["turret"]["pivot"].y + 0.2, 0.6).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(model.turret(), "rotation:z", rng.randf_range(-2.6, 2.6), 0.6)
	knocked_out.emit({"cause": cause, "info": info})

func darken_wreck() -> void:
	model.hull_mat.albedo_color = model.hull_mat.albedo_color.darkened(0.62)
	model.turret_mat.albedo_color = model.turret_mat.albedo_color.darkened(0.62)
	model.dark_mat.albedo_color = model.dark_mat.albedo_color.darkened(0.5)

func repair_all() -> void:
	alive = true
	death_cause = ""
	burning = 0.0
	smoke_emitter.emitting = false
	fire_emitter.emitting = false
	for id in modules:
		modules[id]["hp"] = modules[id]["max"]
		modules[id]["state"] = STATE_OK
		module_changed.emit(id, STATE_OK)
	for id in crew:
		crew[id]["alive"] = true
		crew[id]["injured"] = false
		module_changed.emit(id, "crew_ok")
	model.turret().position = data["turret"]["pivot"]
	model.turret().rotation = Vector3.ZERO
	model.hull_mat.albedo_color = data["colors"]["hull"]
	model.turret_mat.albedo_color = data["colors"]["turret"]
	model.dark_mat.albedo_color = data["colors"]["hull_dark"]
	reload_left = 0.0
	vel_l = 0.0
	vel_r = 0.0
	forward_speed = 0.0

# ---------------------------------------------------------------- shooting ---

func current_shell() -> Dictionary:
	return GameData.SHELLS[gun["shells"][shell_index]]

func cycle_shell() -> void:
	shell_index = (shell_index + 1) % gun["shells"].size()

func reload_time() -> float:
	var t: float = gun["reload"]
	if not crew["loader"]["alive"]:
		t *= 2.6
	elif crew["loader"]["injured"]:
		t *= 1.6
	if modules["breech"]["hp"] <= 0.0:
		t *= 3.0
	elif modules["breech"]["hp"] < modules["breech"]["max"] * 0.5:
		t *= 1.5
	if modules["ammo"]["hp"] <= 0.0:
		t *= 2.2
	elif modules["ammo"]["hp"] < modules["ammo"]["max"] * 0.5:
		t *= 1.3
	if not crew["commander"]["alive"]:
		t *= 1.1
	return t

func reload_fraction() -> float:
	return 1.0 - clampf(reload_left / maxf(0.01, reload_time()), 0.0, 1.0)

func movement_dispersion() -> float:
	return absf(forward_speed) * 0.10 + absf(yaw_rate) * 0.6

func try_fire() -> Dictionary:
	if not alive or reload_left > 0.0 or not can_fire:
		return {}
	var spread_deg := dispersion + movement_dispersion()
	var muzzle := model.muzzle()
	var mpos := muzzle.global_position
	var basis := muzzle.global_transform.basis
	var dir := (basis * Vector3(0, 0, 1)).normalized()
	var yaw_off := deg_to_rad(rng.randf_range(-spread_deg, spread_deg))
	var pitch_off := deg_to_rad(rng.randf_range(-spread_deg, spread_deg))
	var right := (basis * Vector3(1, 0, 0)).normalized()
	dir = (Basis(Vector3.UP, yaw_off) * (Basis(right, pitch_off) * dir)).normalized()
	var sh := current_shell()
	var speed: float = sh["vel"] * rng.randf_range(0.98, 1.02)
	reload_left = reload_time()
	dispersion = minf(dispersion + 0.8, 2.2)
	model.fire_feedback(0.6 + 0.4 * (sh["caliber"] / 120.0))
	var shot := {
		"pos": mpos, "dir": dir, "vel": dir * speed, "shell": sh, "owner": self,
	}
	if OS.get_environment("PW_DEBUG") != "":
		print("PWDBG: fire from ", mpos, " dir=", dir, " speed=", speed, " gun_pitch=", gun_pitch, " turret_yaw=", turret_yaw)
	if shell_spawner.is_valid():
		shell_spawner.call(shot)
	return shot

func gun_dir() -> Vector3:
	return (model.muzzle().global_transform.basis * Vector3(0, 0, 1)).normalized()

func gun_tip() -> Vector3:
	return model.muzzle().global_position

## Deterministic "what will this shot do" probe along the gun bore, used by
## the HUD penetration indicator. No dice rolled: median pen vs LOS thickness.
func aim_probe(victim: Tank) -> Dictionary:
	var from := gun_tip()
	var dir := gun_dir()
	var hit := victim.segment_hit(from, from + dir * 500.0)
	if hit.is_empty():
		return {"show": false}
	var shell := current_shell()
	var flight: float = hit["dist"]
	var out := {"show": true, "plate": String(hit["plate"].get("label", hit["id"])), "dist": flight}
	if hit["is_track"]:
		out["result"] = "pen"
		out["los"] = 12.0
		out["pen"] = shell["pen"] if shell["type"] == "he" else GameData.pen_at(shell, flight)
		out["angle"] = 0.0
		return out
	var cosang := clampf((-dir).dot(hit["normal"]), -1.0, 1.0)
	var angle := rad_to_deg(acos(cosang))
	out["angle"] = angle
	if shell["type"] == "he":
		var res := GameData.resolve_he(shell, hit["plate"]["thick"], angle)
		out["result"] = res["result"]
		out["los"] = res["los"]
		out["pen"] = res["pen"]
	else:
		var res := GameData.probe_ap(shell, hit["plate"], angle, flight)
		out["result"] = res["result"]
		out["los"] = res["los"]
		out["pen"] = res["pen"]
	return out

# ---------------------------------------------------------- damage effects ---

func speed_mult() -> float:
	if not alive:
		return 0.0
	var m := 1.0
	var eng: Dictionary = modules["engine"]
	if eng["hp"] <= 0.0:
		m *= 0.15
	elif eng["hp"] < eng["max"] * 0.5:
		m *= 0.6
	if not crew["driver"]["alive"]:
		m *= 0.45
	elif crew["driver"]["injured"]:
		m *= 0.75
	if modules["transmission"]["hp"] <= 0.0:
		m *= 0.4
	return m

func steer_mult() -> float:
	if not alive:
		return 0.0
	var m := 1.0
	if modules["transmission"]["hp"] <= 0.0:
		m *= 0.3
	if not crew["driver"]["alive"]:
		m *= 0.5
	if modules["track_l"]["hp"] <= 0.0 and modules["track_r"]["hp"] <= 0.0:
		m = 0.0
	return m

func traverse_mult() -> float:
	if not alive:
		return 0.0
	var m := 1.0
	var ring: Dictionary = modules["ring"]
	if ring["hp"] <= 0.0:
		m *= 0.15
	elif ring["hp"] < ring["max"] * 0.5:
		m *= 0.45
	if not crew["gunner"]["alive"]:
		m *= 0.1
	elif crew["gunner"]["injured"]:
		m *= 0.6
	return m

func throttle_ratio() -> float:
	return clampf((vel_l + vel_r) * 0.5 / maxf(0.1, data["max_speed"]), -1.0, 1.0)

# ----------------------------------------------------------------- physics ---

func physics_update(dt: float, world: Node3D) -> void:
	_update_damage(dt)
	_update_driving(dt, world)
	_update_gun(dt)
	_update_visuals(dt)

func _update_damage(dt: float) -> void:
	if reload_left > 0.0:
		reload_left = maxf(0.0, reload_left - dt)
	dispersion = maxf(0.35, dispersion - dt * 1.4)
	if not alive:
		return
	var repair_speed := 0.5 + 0.5 * (float(crew_alive_count()) / 4.0)
	if not crew["commander"]["alive"]:
		repair_speed *= 0.6
	for id in modules:
		var m: Dictionary = modules[id]
		if m["repair"] > 0.0 and m["hp"] < m["max"] and m["hp"] > 0.0:
			var before := module_state(m)
			m["hp"] = minf(m["max"], m["hp"] + (m["max"] / m["repair"]) * repair_speed * dt)
			var after := module_state(m)
			if after != before:
				module_changed.emit(id, after)
	if burning > 0.0:
		burning -= dt
		_burn_tick += dt
		fire_emitter.emitting = true
		if _burn_tick >= 1.0:
			_burn_tick = 0.0
			var ids := crew.keys()
			ids.shuffle()
			for id in ids:
				if crew[id]["alive"] and rng.randf() < 0.18:
					_injure_crew(id, rng.randf() < 0.35, {})
					break
			var mids := modules.keys()
			mids.shuffle()
			for mid in mids:
				if modules[mid]["hp"] > 0.0:
					_damage_module(mid, 6.0, {})
					break
		if burning <= 0.0:
			fire_emitter.emitting = false

func _steer_curve(raw: float) -> float:
	var az := absf(raw)
	const DZ := 0.12
	if az <= DZ:
		return 0.0
	var n := (az - DZ) / (1.0 - DZ)
	return signf(raw) * (0.15 + 0.85 * pow(n, 1.7))

func _update_driving(dt: float, world: Node3D) -> void:
	var max_speed: float = data["max_speed"] * speed_mult()
	var s := _steer_curve(steer_in)
	var t := clampf(throttle_in, -1.0, 1.0)
	var pivot_authority := (1.0 - absf(t) * 0.75) * 0.62
	var steer_term := s * (absf(t) * 0.55 + pivot_authority)
	var target_l := clampf(t + steer_term, -1.0, 1.0) * max_speed
	var target_r := clampf(t - steer_term, -1.0, 1.0) * max_speed
	if modules["track_l"]["hp"] <= 0.0:
		target_l = 0.0
	if modules["track_r"]["hp"] <= 0.0:
		target_r = 0.0
	if not alive:
		target_l = 0.0
		target_r = 0.0
	var accel: float = data["accel"]
	var brake: float = data["brake"]
	var rate_l := (brake if signf(target_l) != signf(vel_l) and absf(vel_l) > 0.01 else accel) * maxf(speed_mult(), 0.3)
	var rate_r := (brake if signf(target_r) != signf(vel_r) and absf(vel_r) > 0.01 else accel) * maxf(speed_mult(), 0.3)
	vel_l = move_toward(vel_l, target_l, rate_l * dt)
	vel_r = move_toward(vel_r, target_r, rate_r * dt)
	var new_fwd := (vel_l + vel_r) * 0.5
	var accel_now := (new_fwd - forward_speed) / maxf(dt, 0.001)
	_last_accel = lerpf(_last_accel, accel_now, 0.2)
	forward_speed = new_fwd
	var tw: float = data["track_width"]
	var speed_ratio := clampf(absf(forward_speed) / maxf(0.1, data["max_speed"]), 0.0, 1.0)
	var yaw_cap: float = steer_mult() * (0.62 - 0.34 * speed_ratio)
	var yaw_target := clampf((vel_r - vel_l) / maxf(1.0, tw) * 0.35, -yaw_cap, yaw_cap)
	yaw_rate = lerpf(yaw_rate, yaw_target, 1.0 - exp(-3.2 * dt))
	rotate_y(yaw_rate * dt)
	var fwd := global_transform.basis * Vector3(0, 0, 1)
	fwd.y = 0.0
	fwd = fwd.normalized()
	var new_pos := global_position + fwd * forward_speed * dt
	new_pos = world.push_out_obstacles(self, new_pos)
	new_pos.x = clampf(new_pos.x, -380.0, 380.0)
	new_pos.z = clampf(new_pos.z, -380.0, 380.0)
	ground_h = world.ground_height(new_pos.x, new_pos.z)
	new_pos.y = ground_h
	global_position = new_pos
	model.spin_wheels(forward_speed, dt)

func _update_gun(dt: float) -> void:
	var tm := traverse_mult()
	var max_trav: float = gun["traverse_speed"] * tm
	var accel_t: float = gun["traverse_accel"] * tm
	var diff := wrapf(aim_yaw_target - turret_yaw, -PI, PI)
	var des := clampf(diff * 5.0, -1.0, 1.0) * max_trav
	_turret_vel = move_toward(_turret_vel, des, accel_t * dt)
	turret_yaw = wrapf(turret_yaw + deg_to_rad(_turret_vel * dt), -PI, PI)
	model.turret().rotation.y = turret_yaw
	var pitch_target := clampf(aim_pitch_target, gun["elev_min"], gun["elev_max"])
	gun_pitch = move_toward(gun_pitch, pitch_target, gun["elev_speed"] * tm * dt)
	model.gun_pivot().rotation.x = -gun_pitch * DEG

func _update_visuals(dt: float) -> void:
	var pitch_target := clampf(-_last_accel * 0.006, -0.05, 0.05)
	var roll_target := clampf(yaw_rate * forward_speed * 0.012, -0.05, 0.05)
	_vis_pitch = lerpf(_vis_pitch, pitch_target, 1.0 - exp(-6.0 * dt))
	_vis_roll = lerpf(_vis_roll, roll_target, 1.0 - exp(-6.0 * dt))
	model.rotation.x = _vis_pitch
	model.rotation.z = _vis_roll
	_blob.global_position = Vector3(global_position.x, ground_h + 0.03, global_position.z)
