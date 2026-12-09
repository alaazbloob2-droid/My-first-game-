class_name PlayerController
extends Tank
## Player tank: left-half touch joystick drives, right-half drag aims,
## FIRE button and shell toggle come from the HUD. Keyboard/mouse also works.

const JOY_RADIUS := 130.0
const AIM_SENS := 0.011
const AIM_VERT_MULT := 2.4

var joy_touch := -1
var joy_origin := Vector2.ZERO
var joy_vec := Vector2.ZERO

var aim_touches := {}
var pinch_dist := -1.0

var rig: CameraRig
var game: Node3D

signal fired()
signal shell_toggled()

func handle_touch_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_touch_down(t.index, t.position)
		else:
			_touch_up(t.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == joy_touch:
			joy_vec = (d.position - joy_origin) / JOY_RADIUS
			if joy_vec.length() > 1.0:
				joy_vec = joy_vec.normalized()
		elif aim_touches.has(d.index):
			var prev: Vector2 = aim_touches[d.index]
			aim_touches[d.index] = d.position
			if aim_touches.size() == 2:
				_update_pinch(d.position)
			else:
				var sens: float = AIM_SENS * (0.55 + 0.45 * rig.target_dist / CameraRig.DIST_MAX) * game.settings.aim_sensitivity * rig.fov_zoom_factor()
				rig.add_aim((d.position.x - prev.x) * sens, (d.position.y - prev.y) * sens * AIM_VERT_MULT, game.settings.invert_y)

func _touch_down(index: int, pos: Vector2) -> void:
	var vp := get_viewport().get_visible_rect().size
	if pos.x < vp.x * 0.42 and joy_touch == -1:
		joy_touch = index
		joy_origin = pos
		joy_vec = Vector2.ZERO
	else:
		aim_touches[index] = pos
		if aim_touches.size() == 2:
			var vals := aim_touches.values()
			pinch_dist = vals[0].distance_to(vals[1])

func _touch_up(index: int) -> void:
	if index == joy_touch:
		joy_touch = -1
		joy_vec = Vector2.ZERO
	aim_touches.erase(index)
	if aim_touches.size() < 2:
		pinch_dist = -1.0

func _update_pinch(pos: Vector2) -> void:
	var vals := aim_touches.values()
	var other: Vector2 = vals[0] if vals[1] == pos else vals[1]
	var d := pos.distance_to(other)
	if pinch_dist > 0.0:
		rig.zoom_by((pinch_dist - d) * 0.03)
	pinch_dist = d

func _process(dt: float) -> void:
	if game == null:
		return
	if game.state != game.STATE_BATTLE:
		throttle_in = 0.0
		steer_in = 0.0
		return
	var kb_throttle := 0.0
	var kb_steer := 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		kb_throttle += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		kb_throttle -= 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb_steer -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb_steer += 1.0
	if joy_touch != -1:
		throttle_in = clampf(-joy_vec.y + kb_throttle, -1.0, 1.0)
		steer_in = clampf(joy_vec.x + kb_steer, -1.0, 1.0)
	else:
		throttle_in = kb_throttle
		steer_in = kb_steer

	var tank_yaw := atan2(global_transform.basis.z.x, global_transform.basis.z.z)
	aim_yaw_target = wrapf(rig.cam_yaw - tank_yaw, -PI, PI)
	aim_pitch_target = rig.cam_pitch

	if Input.is_key_pressed(KEY_SPACE):
		attempt_fire()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				game.reset_field()
			KEY_ESCAPE:
				game.toggle_pause()
			KEY_T:
				toggle_shell()
			KEY_C:
				toggle_scope()
			KEY_Z:
				toggle_scope()

func attempt_fire() -> void:
	if try_fire().is_empty():
		return
	game.on_player_fired()
	fired.emit()

func toggle_shell() -> void:
	cycle_shell()

func toggle_scope() -> void:
	if rig == null:
		return
	rig.set_scoped(not rig.scoped)
	shell_toggled.emit()

func on_hud_fire() -> void:
	attempt_fire()

## Drag-to-aim while holding FIRE or MG: same sensitivity curve as the
## open-screen aim drag so holding fire and sliding tracks the target.
func apply_aim_drag(rel: Vector2) -> void:
	if rig == null or game == null:
		return
	var sens: float = AIM_SENS * (0.55 + 0.45 * rig.target_dist / CameraRig.DIST_MAX) \
		* game.settings.aim_sensitivity * rig.fov_zoom_factor()
	rig.add_aim(rel.x * sens, rel.y * sens * AIM_VERT_MULT, game.settings.invert_y)

func on_hud_shell() -> void:
	toggle_shell()
