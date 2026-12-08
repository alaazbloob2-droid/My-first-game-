class_name CameraRig
extends Node3D
## Chase camera: orbits the tank with the aim direction, pinch/wheel zoom.
## Supports a scoped mode (high zoom + narrower FOV) for long-range aiming.

var cam_yaw := 0.0
var cam_pitch := 9.0
var dist := 10.5
var target_dist := 10.5
var target: Tank
var cam: Camera3D
var _cur_pos := Vector3.ZERO
var _initialized := false

const PITCH_MIN := -9.0
const PITCH_MAX := 21.0
const DIST_MIN := 5.0
const DIST_MAX := 24.0
const FOV_NORMAL := 58.0
const FOV_SCOPE := 11.0
const PIVOT_Y := 2.45

var scoped := false
var _fov_cur := FOV_NORMAL

func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = FOV_NORMAL
	cam.near = 0.2
	cam.far = 900.0
	add_child(cam)
	cam.current = true

func aim_dir() -> Vector3:
	var p := deg_to_rad(cam_pitch)
	return Vector3(sin(cam_yaw) * cos(p), sin(p), cos(cam_yaw) * cos(p))

func add_aim(dx: float, dy: float, invert_y: bool) -> void:
	cam_yaw = wrapf(cam_yaw - dx, -PI, PI)
	var dyv := -dy if not invert_y else dy
	cam_pitch = clampf(cam_pitch + dyv, PITCH_MIN, PITCH_MAX)

func zoom_by(delta: float) -> void:
	target_dist = clampf(target_dist + delta, DIST_MIN, DIST_MAX)

func set_scoped(on: bool) -> void:
	scoped = on

func fov_zoom_factor() -> float:
	return _fov_cur / FOV_NORMAL

func snap_behind(t: Tank) -> void:
	target = t
	cam_yaw = t.rotation.y
	cam_pitch = 9.0

func update_camera(dt: float) -> void:
	if target == null:
		return
	var fov_target := FOV_SCOPE if scoped else FOV_NORMAL
	_fov_cur = lerpf(_fov_cur, fov_target, 1.0 - exp(-11.0 * dt))
	cam.fov = _fov_cur
	if scoped:
		dist = lerpf(dist, 7.2, 1.0 - exp(-8.0 * dt))
	else:
		dist = lerpf(dist, target_dist, 1.0 - exp(-10.0 * dt))
	var t_pos := target.global_position
	var dir := aim_dir()
	var pivot := t_pos + Vector3(0, PIVOT_Y, 0)
	var pos := pivot - dir * dist
	pos.y = maxf(pos.y, 1.15)
	if not _initialized:
		_cur_pos = pos
		_initialized = true
	_cur_pos = _cur_pos.lerp(pos, 1.0 - exp(-14.0 * dt))
	global_position = _cur_pos
	cam.look_at_from_position(_cur_pos, pivot + dir * 30.0 + Vector3(0, 0.55, 0), Vector3.UP)
