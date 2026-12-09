class_name CameraRig
extends Node3D
## Chase camera: orbits the tank with the aim direction, pinch/wheel zoom.
## Scoped mode puts the camera at the gunner's sight, looking along the aim
## axis; the own tank model is hidden so it never blocks the view.

var cam_yaw := 0.0
var cam_pitch := 3.0
var dist := 11.5
var target_dist := 11.5
var target: Tank
var cam: Camera3D
var _cur_pos := Vector3.ZERO
var _initialized := false

const PITCH_MIN := -12.0
const PITCH_MAX := 26.0
const DIST_MIN := 5.0
const DIST_MAX := 24.0
const FOV_NORMAL := 58.0
const FOV_SCOPE := 11.0
const PIVOT_Y := 4.2
const POS_FLOOR := 1.8

var scoped := false
var _fov_cur := FOV_NORMAL
## msec timestamp of the last manual aim drag: while the player is actively
## dragging or has just released, the camera keeps their aim direction;
## when driving hands-free it drifts back behind the hull like a chase cam.
var _last_drag_ms := -1000000

func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = FOV_NORMAL
	cam.near = 0.2
	cam.far = 900.0
	add_child(cam)
	cam.current = true
	cam.cull_mask = 0xFFFFF & ~2

func aim_dir() -> Vector3:
	var p := deg_to_rad(cam_pitch)
	return Vector3(sin(cam_yaw) * cos(p), sin(p), cos(cam_yaw) * cos(p))

func add_aim(dx: float, dy: float, invert_y: bool) -> void:
	_last_drag_ms = Time.get_ticks_msec()
	cam_yaw = wrapf(cam_yaw - dx, -PI, PI)
	var dyv := -dy if not invert_y else dy
	cam_pitch = clampf(cam_pitch + dyv, PITCH_MIN, PITCH_MAX)

func zoom_by(delta: float) -> void:
	target_dist = clampf(target_dist + delta, DIST_MIN, DIST_MAX)

func set_scoped(on: bool) -> void:
	if scoped == on:
		return
	scoped = on
	if target and target.model:
		target.model.visible = not scoped
	_initialized = false

func fov_zoom_factor() -> float:
	return _fov_cur / FOV_NORMAL

func snap_behind(t: Tank) -> void:
	target = t
	cam_yaw = t.rotation.y
	cam_pitch = 3.0

func sight_pos() -> Vector3:
	if target == null or target.model == null or not is_instance_valid(target.model):
		return global_position + Vector3(0, 2.6, 0)
	var gun := target.model.gun_pivot()
	if gun != null and is_instance_valid(gun):
		var p := gun.global_position + Vector3(0, 0.42, 0)
		return Vector3(p.x, maxf(p.y, POS_FLOOR), p.z)
	var pivot: Vector3 = target.data["turret"]["pivot"]
	return target.global_position + Vector3(0, pivot.y + 0.62, 0)

func update_camera(dt: float) -> void:
	if target == null:
		return
	var fov_target := FOV_SCOPE if scoped else FOV_NORMAL
	_fov_cur = lerpf(_fov_cur, fov_target, 1.0 - exp(-11.0 * dt))
	cam.fov = _fov_cur
	var dir := aim_dir()
	if scoped:
		var pos := sight_pos()
		pos.y = maxf(pos.y, POS_FLOOR)
		_cur_pos = pos
		global_position = _cur_pos
		cam.look_at_from_position(_cur_pos, _cur_pos + dir, Vector3.UP)
		return
	dist = lerpf(dist, target_dist, 1.0 - exp(-10.0 * dt))
	if absf(target.forward_speed) > 0.8 and Time.get_ticks_msec() - _last_drag_ms > 1500:
		cam_yaw = lerp_angle(cam_yaw, target.rotation.y, 1.0 - exp(-2.4 * dt))
	var t_pos := target.global_position
	var pivot := t_pos + Vector3(0, PIVOT_Y, 0)
	var pos := pivot - dir * dist
	pos.y = maxf(pos.y, POS_FLOOR)
	if not _initialized:
		_cur_pos = pos
		_initialized = true
	_cur_pos = _cur_pos.lerp(pos, 1.0 - exp(-14.0 * dt))
	global_position = _cur_pos
	cam.look_at_from_position(_cur_pos, pivot + dir * 30.0 + Vector3(0, 0.55, 0), Vector3.UP)
