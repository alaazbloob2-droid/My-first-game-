class_name Tank
extends Node3D
## A tank with War Thunder style armor / module / crew simulation. No health bar:
## the tank dies when its crew is wiped out or the ammo rack detonates.

signal damaged(info: Dictionary)
signal knocked_out(info: Dictionary)
signal module_changed(mod_id: String, state: String)
signal mg_fired(pos: Vector3)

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
var team := 0
var player_controlled := false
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
var addon_state := {}
var _mg_cd := 0.0
var burning := 0.0
var _burn_tick := 0.0
var death_cause := ""
var smoke_emitter: CPUParticles3D
var fire_emitter: CPUParticles3D
var dust_emitter: CPUParticles3D
var _blob: MeshInstance3D
var _lod_mode := 0

func setup_with_data(id: String, player: bool, data_override: Dictionary = {}) -> void:
	setup(id, player)
	if not data_override.is_empty():
		data = data_override
	if not data.has("upgrades"):
		data["upgrades"] = {}

## Fielded upgrade / crew-skill multiplier from data["upgrades"] (progression).
func up(key: String) -> float:
	return float(data.get("upgrades", {}).get(key, 1.0))

func base_dispersion() -> float:
	return 0.12 * up("dispersion_mult")

## Visual LOD: 0 = full GLB, 1 = merged proxy, 2 = proxy + no particles.
func set_visual_lod(mode: int) -> void:
	_lod_mode = mode
	if model != null:
		model.set_lod(mode)
	var far := mode >= 2
	if smoke_emitter != null:
		smoke_emitter.emitting = smoke_emitter.emitting and not far
	if fire_emitter != null:
		fire_emitter.emitting = fire_emitter.emitting and not far

func setup(id: String, player: bool) -> void:
	tank_id = id
	is_player = player
	data = GameData.tank_entry(id)
	gun = GameData.gun_entry(data["gun"])
	addon_state.clear()
	for a in data.get("addon_armor", []):
		addon_state[a["id"]] = {"used": false}
	display_name = data["name"]
	rng.randomize()
	aim_yaw_target = 0.0
	aim_pitch_target = 4.0
	modules.clear()
	crew.clear()
	burning = 0.0
	_burn_tick = 0.0
	death_cause = ""
	for c in get_children():
		c.queue_free()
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
	dust_emitter = Effects.make_dust()
	dust_emitter.position = Vector3(0, 0.35, -0.45 * float(data["hull"]["length"]))
	dust_emitter.emitting = false
	add_child(dust_emitter)

	_blob = Effects.make_blob_shadow(data["hull"]["width"] + 0.5, data["hull"]["length"] + 0.8)
	add_child(_blob)

## Rough combat effectiveness: module health + surviving crew, for AI
## retreat decisions and UI readiness readouts.
func hp_fraction() -> float:
	var tot := 0.0
	var mx := 0.0
	for m in modules.values():
		tot += float(m["hp"])
		mx += float(m["max"])
	if mx <= 0.0:
		return 1.0
	var crew_frac := float(crew_alive_count()) / maxf(1.0, float(crew.size()))
	return clampf((tot / mx) * 0.7 + crew_frac * 0.3, 0.0, 1.0)

func vel_vector() -> Vector3:
	var fwd: Vector3 = global_transform.basis * Vector3(0, 0, 1)
	return fwd * forward_speed

func gun_pivot_global() -> Vector3:
	var gp := model.gun_pivot()
	if gp != null:
		return gp.global_position
	return global_position + Vector3(0, 1.8, 0)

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
	for a in data.get("addon_armor", []):
		var center: Vector3 = (tur.global_transform if a.get("turret", false) else global_transform) * a["pos"]
		out.append({
			"id": a["id"], "plate": {"id": a["id"], "label": a["label"], "thick": a.get("thick", 30.0)},
			"is_track": false, "is_addon": true, "addon": a, "tank": self,
			"center": center,
			"basis": (Basis(trot_q) if a.get("turret", false) else Basis(rot_q)) * _plate_basis(a),
			"size": a["size"],
		})
	return out

## Test a world-space segment against all armor of this tank; nearest hit or {}.
func segment_hit(from: Vector3, to: Vector3) -> Dictionary:
	return segment_hit_ex(from, to, false)

## Same, with `skip_addon` to ignore add-on armor boxes (used when the shell
## has already engaged the add-on layer and continues into the base armor).
func segment_hit_ex(from: Vector3, to: Vector3, skip_addon: bool) -> Dictionary:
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
		if skip_addon and box.get("is_addon", false):
			continue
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

## Distance along `dir` from `from` to the exit face of an armor box
## (world-space ray vs oriented box, using the box's own basis).
func _box_exit_t(box: Dictionary, from: Vector3, dir: Vector3) -> float:
	var inv: Basis = (box["basis"] as Basis).inverse()
	var o: Vector3 = inv * (from - box["center"])
	var d: Vector3 = inv * dir
	var span := GameData.ray_box_span(o, d, Vector3.ZERO, box["size"])
	if span.x < 0.0:
		return 0.05
	return maxf(span.y, 0.05)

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
		"modules": [], "crew": [], "trace": [], "trace3d": [], "detonation": false,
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

	var flight0: float = info["dist"]
	if hit.get("is_addon", false):
		var addon_mod := _addon_engage(hit, shell, info)
		if addon_mod["stop"]:
			info["result"] = addon_mod["stop_result"]
			info["trace"] = [trace_xz]
			_finish_impact(info)
			return info
		shell = addon_mod["shell"]
		var past: Vector3 = hit["point"] + shell_dir * (_box_exit_t(hit, hit["point"], shell_dir) + 0.08)
		var base := segment_hit_ex(past, past + shell_dir * 12.0, true)
		if base.is_empty():
			info["result"] = "nonpen"
			info["trace"] = [trace_xz]
			_finish_impact(info)
			return info
		hit = base
		hit["flight"] = flight0
		local_hit = global_transform.affine_inverse() * hit["point"]
		trace_xz = Vector2(local_hit.z, local_hit.y)
		info["plate_id"] = hit["id"]
		info["plate_label"] = hit["plate"].get("label", hit["id"])
		info["point"] = hit["point"]
		info["normal"] = hit["normal"]

	var cosang := clampf((-shell_dir).dot(hit["normal"]), -1.0, 1.0)
	var angle := rad_to_deg(acos(cosang))
	var mech := GameData.mechanic(shell)
	if mech == "he":
		_resolve_he(shell, hit, info, shell_dir, local_hit, trace_xz)
	elif mech == "ce":
		_resolve_ce(shell, hit, info, angle, shell_dir, local_hit, trace_xz)
	else:
		_resolve_ap(shell, hit, info, angle, shell_dir, local_hit, trace_xz)
	_finish_impact(info)
	return info

## Engage an add-on armor box with the incoming shell. Returns
## {stop: bool, stop_result: String, shell: Dictionary}; when not stopped the
## returned shell copy carries the reduced penetration for the base armor.
func _addon_engage(hit: Dictionary, shell: Dictionary, info: Dictionary) -> Dictionary:
	var a: Dictionary = hit["addon"]
	var kind: String = a.get("type", "skirt")
	var mech := GameData.mechanic(shell)
	info["addon"] = a["label"]
	info["addon_type"] = kind
	if kind == "era":
		var st: Dictionary = addon_state.get(a["id"], {"used": false})
		if st["used"]:
			return {"stop": false, "stop_result": "", "shell": shell}
		if mech == "ce":
			st["used"] = true
			if info.has("trace3d"):
				info["trace3d"].append(hit["point"])
			return {"stop": true, "stop_result": "era", "shell": shell}
		var ske := shell.duplicate()
		_scale_pen(ske, mech, a.get("ke_mult", 0.88))
		return {"stop": false, "stop_result": "", "shell": ske}
	if kind == "slat":
		if mech == "ce" and rng.randf() < a.get("fuse_chance", 0.6):
			if info.has("trace3d"):
				info["trace3d"].append(hit["point"])
			return {"stop": true, "stop_result": "slat", "shell": shell}
		return {"stop": false, "stop_result": "", "shell": shell}
	var sh2 := shell.duplicate()
	if mech == "ce":
		_scale_pen(sh2, mech, a.get("ce_mult", 0.7))
	elif mech == "ke":
		_scale_pen(sh2, mech, a.get("ke_mult", 0.97))
	return {"stop": false, "stop_result": "", "shell": sh2}

func _scale_pen(sh: Dictionary, mech: String, mult: float) -> void:
	if mech == "ce":
		var p := GameData.ce_pen(sh) * mult
		sh["pen"] = p
		sh["pen_10m"] = p
		sh["pen_500m"] = p
	else:
		sh["pen_10m"] = sh.get("pen_10m", 0.0) * mult
		sh["pen_500m"] = sh.get("pen_500m", 0.0) * mult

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
		for sid in ["periscope", "radio", "ring", "optics", "sensor"]:
			if not modules.has(sid):
				continue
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
		energy *= shell.get("spall_factor", 0.45)
		from = found["exit"] + shell_dir * 0.06
	if energy > 0.10:
		_shatter_splash(hit["point"], shell_dir, shell["damage"], hit_ids, info)
	if modules.has("ammo") and modules["ammo"]["hp"] <= 0.0 and rng.randf() < 0.75:
		_maybe_detonate(info)
	elif rng.randf() < 0.14 and burning <= 0.0:
		_start_fire(info, 0.5)

## Shaped-charge (HEAT / ATGM) penetration: the jet tunnelling through the
## fighting compartment. Same interior ray-march as AP, but the behind-armor
## effect comes from the jet and its residual blast.
func _resolve_ce(shell: Dictionary, hit: Dictionary, info: Dictionary, angle: float, shell_dir: Vector3, local_hit: Vector3, trace_xz: Vector2) -> void:
	var res := GameData.resolve_ce(shell, hit["plate"], angle, rng)
	info["result"] = res["result"]
	info["angle"] = res["angle"]
	info["los"] = res["los"]
	info["pen_roll"] = res["pen_roll"]
	info["trace"] = [trace_xz]
	if res["result"] != "pen":
		_he_surface_spall(local_hit, shell, info)
		return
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
		energy *= shell.get("spall_factor", 0.5)
		from = found["exit"] + shell_dir * 0.06
	if energy > 0.10:
		_shatter_splash(hit["point"], shell_dir, shell["damage"], hit_ids, info)
	if modules.has("ammo") and modules["ammo"]["hp"] <= 0.0 and rng.randf() < 0.75:
		_maybe_detonate(info)
	elif rng.randf() < 0.14 and burning <= 0.0:
		_start_fire(info, 0.5)

## Ammo rack went up. With blowout panels the charge vents out of the top and
## the tank survives (module black); without them it is a catastrophic kill.
func _maybe_detonate(info: Dictionary) -> void:
	var am: Dictionary = modules["ammo"]
	if am["def"].get("blowout", false):
		info["blowout"] = true
		return
	info["detonation"] = true
	_detonate(info)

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
		if modules.has("ammo") and modules["ammo"]["hp"] <= 0.0 and rng.randf() < 0.75:
			_maybe_detonate(info)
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
	for sid in ["periscope", "radio", "ring", "transmission", "optics", "sensor", "engine"]:
		if not modules.has(sid):
			continue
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
	if info.has("crew_transitions"):
		info["crew_transitions"].append(id)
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
		info["modules"].append({"id": id, "hp": m["hp"], "max": m["max"], "from": before, "to": after})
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
	model.apply_wreck(true)
	smoke_emitter.emitting = true
	if cause == "ammo":
		fire_emitter.position = Vector3(0, 2.0, 0)
		fire_emitter.emitting = true
		var rest_y: float = model.turret_rest.origin.y
		var tw := create_tween()
		tw.tween_property(model.turret(), "position:y", rest_y + 2.0, 0.4).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(model.turret(), "rotation:z", rng.randf_range(-1.2, 1.2), 0.4)
		tw.tween_property(model.turret(), "position:y", rest_y + 0.2, 0.6).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(model.turret(), "rotation:z", rng.randf_range(-2.6, 2.6), 0.6)
	knocked_out.emit({"cause": cause, "info": info})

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
	model.reset_turret()
	model.apply_wreck(false)
	reload_left = 0.0
	vel_l = 0.0
	vel_r = 0.0
	forward_speed = 0.0

# ---------------------------------------------------------------- shooting ---

func current_shell() -> Dictionary:
	return GameData.shell_entry(gun["shells"][shell_index])

func mg_gun() -> Dictionary:
	var mg: Dictionary = data.get("mg", {})
	if mg.is_empty():
		return {}
	return GameData.gun_entry(mg.get("gun", ""))

func cycle_shell() -> void:
	shell_index = (shell_index + 1) % gun["shells"].size()

func reload_time() -> float:
	var t: float = gun["reload"] * up("reload_mult")
	if crew.has("loader"):
		if not crew["loader"]["alive"]:
			t *= 2.6
		elif crew["loader"]["injured"]:
			t *= 1.6
	if modules.has("breech"):
		if modules["breech"]["hp"] <= 0.0:
			t *= 3.0
		elif modules["breech"]["hp"] < modules["breech"]["max"] * 0.5:
			t *= 1.5
	if modules.has("autoloader"):
		if modules["autoloader"]["hp"] <= 0.0:
			t *= 3.2
		elif modules["autoloader"]["hp"] < modules["autoloader"]["max"] * 0.5:
			t *= 1.6
	if modules.has("ammo"):
		if modules["ammo"]["hp"] <= 0.0:
			t *= 2.2
		elif modules["ammo"]["hp"] < modules["ammo"]["max"] * 0.5:
			t *= 1.3
	if crew.has("commander") and not crew["commander"]["alive"]:
		t *= 1.1
	return t

func reload_fraction() -> float:
	return 1.0 - clampf(reload_left / maxf(0.01, reload_time()), 0.0, 1.0)

func movement_dispersion() -> float:
	return absf(forward_speed) * 0.05 + absf(yaw_rate) * 0.3

func try_fire() -> Dictionary:
	if not alive or reload_left > 0.0 or not can_fire:
		return {}
	if modules.has("gun") and modules["gun"]["hp"] <= 0.0:
		return {}
	var spread_deg := dispersion + movement_dispersion()
	if modules.has("gun") and modules["gun"]["hp"] < modules["gun"]["max"] * 0.5:
		spread_deg += 0.7
	var muzzle := model.muzzle()
	var mpos := muzzle.global_position
	var basis := muzzle.global_transform.basis
	var dir := (basis * Vector3(0, 0, 1)).normalized()
	var yaw_off := deg_to_rad(rng.randf_range(-spread_deg, spread_deg))
	var pitch_off := deg_to_rad(rng.randf_range(-spread_deg, spread_deg))
	var right := (basis * Vector3(1, 0, 0)).normalized()
	dir = (Basis(Vector3.UP, yaw_off) * (Basis(right, pitch_off) * dir)).normalized()
	var sh: Dictionary = current_shell().duplicate(true)
	var mech := GameData.mechanic(sh)
	if up("pen_mult") != 1.0:
		_scale_pen(sh, mech, up("pen_mult"))
	if sh.has("blast_radius") and up("blast_mult") != 1.0:
		sh["blast_radius"] = float(sh["blast_radius"]) * up("blast_mult")
	var speed: float = sh["vel"] * rng.randf_range(0.98, 1.02)
	reload_left = reload_time()
	dispersion = minf(dispersion + 0.3, 0.85)
	model.fire_feedback(0.6 + 0.4 * (sh["caliber"] / 120.0))
	var shot := {
		"pos": mpos, "dir": dir, "vel": dir * speed, "shell": sh, "owner": self,
	}
	if OS.get_environment("PW_DEBUG") != "":
		print("PWDBG: fire from ", mpos, " dir=", dir, " speed=", speed, " gun_pitch=", gun_pitch, " turret_yaw=", turret_yaw)
	if shell_spawner.is_valid():
		shell_spawner.call(shot)
	return shot

## Coax machine gun burst. Rapid, low damage: chews exposed optics, sensors
## and tracks, and only pens very thin armor.
func try_fire_mg() -> Dictionary:
	if not alive or _mg_cd > 0.0 or not can_fire:
		return {}
	var mg := mg_gun()
	if mg.is_empty():
		return {}
	_mg_cd = mg.get("reload", 0.12)
	var muzzle := model.muzzle()
	var mpos: Vector3 = muzzle.global_position + muzzle.global_transform.basis * Vector3(0.28, -0.08, 0.0)
	var basis := muzzle.global_transform.basis
	var dir := (basis * Vector3(0, 0, 1)).normalized()
	var spread_deg := 0.3 + dispersion * 0.3 + movement_dispersion() * 0.2
	var yaw_off := deg_to_rad(rng.randf_range(-spread_deg, spread_deg))
	var pitch_off := deg_to_rad(rng.randf_range(-spread_deg, spread_deg))
	var right := (basis * Vector3(1, 0, 0)).normalized()
	dir = (Basis(Vector3.UP, yaw_off) * (Basis(right, pitch_off) * dir)).normalized()
	var sh: Dictionary = GameData.shell_entry(mg["shell"])
	var speed: float = sh["vel"] * rng.randf_range(0.97, 1.03)
	var shot := {"pos": mpos, "dir": dir, "vel": dir * speed, "shell": sh, "owner": self}
	mg_fired.emit(mpos)
	if shell_spawner.is_valid():
		shell_spawner.call(shot)
	return shot

func gun_dir() -> Vector3:
	return (model.muzzle().global_transform.basis * Vector3(0, 0, 1)).normalized()

func gun_tip() -> Vector3:
	return model.muzzle().global_position

## Deterministic "what will this shot do" probe along the gun bore, used by
## the HUD penetration indicator. No dice rolled: median pen vs LOS thickness.
## Mirrors the add-on armor engagement of a real shot.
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
		out["pen"] = shell["pen"] if GameData.mechanic(shell) == "he" else GameData.pen_at(shell, flight)
		out["angle"] = 0.0
		return out
	if hit.get("is_addon", false):
		var dummy := {}
		var addon_mod := victim._addon_engage(hit, shell, dummy)
		out["addon"] = String(hit["plate"].get("label", hit["id"]))
		if addon_mod["stop"]:
			out["result"] = addon_mod["stop_result"]
			out["los"] = hit["plate"].get("thick", 30.0)
			out["pen"] = GameData.ce_pen(shell) if GameData.mechanic(shell) == "ce" else GameData.pen_at(shell, flight)
			out["angle"] = 0.0
			return out
		shell = addon_mod["shell"]
		var past: Vector3 = hit["point"] + dir * (victim._box_exit_t(hit, hit["point"], dir) + 0.08)
		var base := victim.segment_hit_ex(past, past + dir * 12.0, true)
		if base.is_empty():
			out["result"] = "nonpen"
			out["los"] = hit["plate"].get("thick", 30.0)
			out["pen"] = GameData.ce_pen(shell) if GameData.mechanic(shell) == "ce" else GameData.pen_at(shell, flight)
			out["angle"] = 0.0
			return out
		hit = base
		out["plate"] = String(hit["plate"].get("label", hit["id"]))
	var cosang := clampf((-dir).dot(hit["normal"]), -1.0, 1.0)
	var angle := rad_to_deg(acos(cosang))
	out["angle"] = angle
	var mech := GameData.mechanic(shell)
	if mech == "he":
		var res := GameData.resolve_he(shell, hit["plate"]["thick"], angle)
		out["result"] = res["result"]
		out["los"] = res["los"]
		out["pen"] = res["pen"]
	elif mech == "ce":
		var res2 := GameData.probe_ce(shell, hit["plate"], angle)
		out["result"] = res2["result"]
		out["los"] = res2["los"]
		out["pen"] = res2["pen"]
	else:
		var res3 := GameData.probe_ap(shell, hit["plate"], angle, flight)
		out["result"] = res3["result"]
		out["los"] = res3["los"]
		out["pen"] = res3["pen"]
	return out

# ---------------------------------------------------------- damage effects ---

func speed_mult() -> float:
	if not alive:
		return 0.0
	var m := 1.0
	if modules.has("engine"):
		var eng: Dictionary = modules["engine"]
		if eng["hp"] <= 0.0:
			m *= 0.15
		elif eng["hp"] < eng["max"] * 0.5:
			m *= 0.6
	if crew.has("driver"):
		if not crew["driver"]["alive"]:
			m *= 0.45
		elif crew["driver"]["injured"]:
			m *= 0.75
	if modules.has("transmission") and modules["transmission"]["hp"] <= 0.0:
		m *= 0.4
	return m

func steer_mult() -> float:
	if not alive:
		return 0.0
	var m := 1.0
	if modules.has("transmission") and modules["transmission"]["hp"] <= 0.0:
		m *= 0.3
	if crew.has("driver") and not crew["driver"]["alive"]:
		m *= 0.5
	if modules["track_l"]["hp"] <= 0.0 and modules["track_r"]["hp"] <= 0.0:
		m = 0.0
	return m

func traverse_mult() -> float:
	if not alive:
		return 0.0
	var m := 1.0
	if modules.has("ring"):
		var ring: Dictionary = modules["ring"]
		if ring["hp"] <= 0.0:
			m *= 0.15
		elif ring["hp"] < ring["max"] * 0.5:
			m *= 0.45
	if crew.has("gunner"):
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
	if _mg_cd > 0.0:
		_mg_cd = maxf(0.0, _mg_cd - dt)
	dispersion = maxf(base_dispersion(), dispersion - dt * 2.4)
	if not alive:
		return
	var repair_speed := 0.5 + 0.5 * (float(crew_alive_count()) / maxf(1.0, crew.size()))
	if crew.has("commander") and not crew["commander"]["alive"]:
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
	var max_speed: float = data["max_speed"] * speed_mult() * up("speed_mult")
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
	var bnd_v = world.get("bounds")
	var bnd: float = (float(bnd_v) - 12.0) if bnd_v != null else 380.0
	new_pos.x = clampf(new_pos.x, -bnd, bnd)
	new_pos.z = clampf(new_pos.z, -bnd, bnd)
	ground_h = world.ground_height(new_pos.x, new_pos.z)
	new_pos.y = ground_h
	global_position = new_pos
	if _lod_mode >= 1:
		if dust_emitter != null and dust_emitter.emitting:
			dust_emitter.emitting = false
			return
		return
	var spin_l := vel_l if modules["track_l"]["hp"] > 0.0 else 0.0
	var spin_r := vel_r if modules["track_r"]["hp"] > 0.0 else 0.0
	model.spin_wheels(forward_speed, dt, spin_l, spin_r)
	if dust_emitter != null:
		dust_emitter.emitting = absf(forward_speed) > 2.2 and alive

func _update_gun(dt: float) -> void:
	var tm := traverse_mult() * up("traverse_mult")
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
	if _lod_mode >= 1:
		_blob.global_position = Vector3(global_position.x, ground_h + 0.03, global_position.z)
		return
	var pitch_target := clampf(-_last_accel * 0.006, -0.05, 0.05)
	var roll_target := clampf(yaw_rate * forward_speed * 0.012, -0.05, 0.05)
	_vis_pitch = lerpf(_vis_pitch, pitch_target, 1.0 - exp(-6.0 * dt))
	_vis_roll = lerpf(_vis_roll, roll_target, 1.0 - exp(-6.0 * dt))
	model.rotation.x = _vis_pitch
	model.rotation.z = _vis_roll
	_blob.global_position = Vector3(global_position.x, ground_h + 0.03, global_position.z)
