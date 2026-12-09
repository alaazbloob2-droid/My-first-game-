class_name BattleHud
extends CanvasLayer
## Tactical minimal HUD: gun reticle + camera cross, reload ring, compass,
## speed/throttle, module + crew damage panel, hit popups, X-ray replay,
## target tag, joystick visual, FIRE / SHELL / RESET / MENU buttons.

signal menu_requested()
signal respawn_selected(tank_id: String)
signal results_done()

var tank: PlayerController
var target: TargetTank
var cam: Camera3D
var game: Node3D

var root: Control
var fire_btn: Button
var mg_btn: Button
var shell_btn: Button
var reset_btn: Button
var scope_btn: Button
var pause_btn: Button

var popups: Array = []
var xray_data := {}
var xray_time := 0.0
var hit_flash := 0.0
var fire_held := false
var mg_held := false
var fps := 0.0
var pen_info := {"show": false}
var pip_box: SubViewportContainer
var pip_view: SubViewport
var pip_active := false
var pip_fade := 0.0
var match_status := {}
var kill_feed: Array = []
var respawn_panel: Control
var results_panel: Control

const COL_OK := Color(0.55, 0.85, 0.5)
const COL_DMG := Color(0.95, 0.8, 0.25)
const COL_DEAD := Color(0.9, 0.25, 0.2)
const COL_HUD := Color(0.82, 0.86, 0.8)
const COL_HUD_DIM := Color(0.82, 0.86, 0.8, 0.4)
const COL_ENEMY := Color(0.95, 0.35, 0.28)
const COL_GOLD := Color(0.85, 0.72, 0.38)
const COL_TXT := Color(0.88, 0.9, 0.86)
const COL_ALLY := Color(0.45, 0.7, 1.0)

func build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.draw.connect(_on_draw)

	fire_btn = _make_button("FIRE", Vector2(0.82, 0.58), Vector2(0.16, 0.32), 34)
	fire_btn.button_down.connect(_fire_down)
	fire_btn.button_up.connect(_fire_up)
	fire_btn.gui_input.connect(_hold_gui_input)
	shell_btn = _make_button("AP", Vector2(0.66, 0.82), Vector2(0.13, 0.16), 24)
	shell_btn.pressed.connect(_shell_pressed)
	mg_btn = _make_button("MG", Vector2(0.665, 0.63), Vector2(0.115, 0.14), 22)
	mg_btn.button_down.connect(_mg_down)
	mg_btn.button_up.connect(_mg_up)
	mg_btn.gui_input.connect(_hold_gui_input)
	mg_btn.visible = false
	reset_btn = _make_button("RESET", Vector2(0.855, 0.03), Vector2(0.135, 0.075), 18)
	reset_btn.pressed.connect(_reset_pressed)
	scope_btn = _make_button("SCOPE", Vector2(0.845, 0.455), Vector2(0.14, 0.095), 22)
	scope_btn.pressed.connect(_scope_pressed)
	pause_btn = _make_button("| |", Vector2(0.02, 0.03), Vector2(0.10, 0.075), 20)
	pause_btn.pressed.connect(func(): menu_requested.emit())

	pip_box = SubViewportContainer.new()
	pip_box.stretch = true
	pip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pip_box.anchor_left = 0.70
	pip_box.anchor_top = 0.115
	pip_box.anchor_right = 0.99
	pip_box.anchor_bottom = 0.325
	pip_box.visible = false
	root.add_child(pip_box)
	pip_view = SubViewport.new()
	pip_view.handle_input_locally = false
	pip_box.add_child(pip_view)

func add_kill_feed(text: String, color: Color) -> void:
	kill_feed.append({"text": text, "color": color, "t": 6.0})
	if kill_feed.size() > 6:
		kill_feed.pop_front()

func reset_battle_ui() -> void:
	popups.clear()
	kill_feed.clear()
	xray_time = 0.0
	hide_respawn()
	hide_results()

# ------------------------------------------------------------- overlays ------

func _overlay_panel(title: String) -> Panel:
	var p := Panel.new()
	p.anchor_left = 0.5
	p.anchor_top = 0.5
	p.anchor_right = 0.5
	p.anchor_bottom = 0.5
	p.offset_left = -260.0
	p.offset_right = 260.0
	p.offset_top = -300.0
	p.offset_bottom = 300.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.06, 0.96)
	sb.border_color = COL_HUD
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	p.add_theme_stylebox_override("panel", sb)
	root.add_child(p)
	var lbl := Label.new()
	lbl.text = title
	lbl.position = Vector2(20, 12)
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", COL_GOLD)
	p.add_child(lbl)
	return p

func show_respawn(owned: Array, lives: int) -> void:
	hide_respawn()
	respawn_panel = _overlay_panel("TANK DESTROYED  -  %d LIVES LEFT" % lives)
	var y := 56.0
	if owned.is_empty():
		var l := Label.new()
		l.text = "NO TANKS IN GARAGE"
		l.position = Vector2(20, y)
		l.add_theme_font_size_override("font_size", 16)
		respawn_panel.add_child(l)
		y += 40.0
	for id in owned:
		if not GameData.TANKS.has(id):
			continue
		var data: Dictionary = GameData.tank_entry(id)
		var b := Button.new()
		b.text = "%s  -  %s" % [data["name"], data["role"]]
		b.position = Vector2(20, y)
		b.size = Vector2(480, 44)
		b.add_theme_font_size_override("font_size", 15)
		var captured: String = id
		b.pressed.connect(func():
			hide_respawn()
			respawn_selected.emit(captured))
		respawn_panel.add_child(b)
		y += 52.0

func hide_respawn() -> void:
	if respawn_panel != null and is_instance_valid(respawn_panel):
		respawn_panel.queue_free()
	respawn_panel = null

func show_results(result: Dictionary, perf: Dictionary, breakdown: Dictionary) -> void:
	hide_results()
	var win: bool = bool(result.get("win", false))
	results_panel = _overlay_panel("VICTORY" if win else "DEFEAT")
	var lines := [
		"SCORE  %d - %d" % [int(result.get("scores", {}).get("blue", 0)), int(result.get("scores", {}).get("red", 0))],
		"KILLS %d   ASSISTS %d   SPOTS %d" % [int(perf.get("kills", 0)), int(perf.get("assists", 0)), int(perf.get("spots", 0))],
		"DAMAGE DEALT  %.0f" % float(perf.get("damage", 0.0)),
		"BATTLE POINTS  %d" % int(perf.get("points", 0)),
		"",
		"SILVER EARNED  %d" % int(breakdown.get("silver_gross", 0)),
		"REPAIR BILL  -%d" % int(breakdown.get("repair_bill", 0)),
		"SILVER NET  +%d" % int(breakdown.get("silver_net", 0)),
		"RESEARCH  +%d RP -> %s" % [int(breakdown.get("rp", 0)), String(breakdown.get("rp_target", ""))],
		"CREW XP  +%d" % int(breakdown.get("crew_xp", 0)),
	]
	var y := 52.0
	for ln in lines:
		var l := Label.new()
		l.text = String(ln)
		l.position = Vector2(24, y)
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_color_override("font_color", COL_TXT if ln != "" else Color(0, 0, 0, 0))
		results_panel.add_child(l)
		y += 28.0
	var cont := Button.new()
	cont.text = "CONTINUE"
	cont.position = Vector2(190, y + 10)
	cont.size = Vector2(140, 48)
	cont.add_theme_font_size_override("font_size", 18)
	cont.pressed.connect(func():
		hide_results()
		results_done.emit())
	results_panel.add_child(cont)

func hide_results() -> void:
	if results_panel != null and is_instance_valid(results_panel):
		results_panel.queue_free()
	results_panel = null

func _fire_down() -> void:
	fire_held = true

func _fire_up() -> void:
	if fire_held and tank and tank.reload_time() > 0.5:
		tank.attempt_fire()
	fire_held = false

func _mg_down() -> void:
	mg_held = true

func _mg_up() -> void:
	mg_held = false

func _hold_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag and (fire_held or mg_held) and tank != null and tank.has_method("apply_aim_drag"):
		tank.apply_aim_drag((event as InputEventScreenDrag).relative)

func _shell_pressed() -> void:
	if tank:
		tank.on_hud_shell()

func _scope_pressed() -> void:
	if tank:
		tank.toggle_scope()

func _reset_pressed() -> void:
	if game:
		game.reset_field()

func _make_button(text: String, anchor: Vector2, size_frac: Vector2, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.anchor_left = anchor.x
	b.anchor_top = anchor.y
	b.anchor_right = anchor.x + size_frac.x
	b.anchor_bottom = anchor.y + size_frac.y
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.13, 0.10, 0.78)
	sb.border_color = Color(0.82, 0.86, 0.8, 0.7)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	b.add_theme_stylebox_override("normal", sb)
	var sbp := sb.duplicate()
	sbp.bg_color = Color(0.32, 0.42, 0.28, 0.92)
	b.add_theme_stylebox_override("pressed", sbp)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", COL_HUD)
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_font_size_override("font_size", font_size)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(b)
	return b

func _process(dt: float) -> void:
	if fire_held and tank and game and game.state == game.STATE_BATTLE and tank.alive and tank.reload_time() <= 0.5:
		tank.attempt_fire()
	if mg_held and tank and game and game.state == game.STATE_BATTLE and tank.alive:
		tank.try_fire_mg()
	if mg_btn:
		mg_btn.visible = tank != null and not tank.mg_gun().is_empty() and tank.alive
	if xray_time > 0.0:
		xray_time -= dt
	if not pip_active and pip_fade > 0.0:
		pip_fade -= dt
	if hit_flash > 0.0:
		hit_flash -= dt * 2.0
	if incoming_t > 0.0:
		incoming_t -= dt
	for i in range(popups.size() - 1, -1, -1):
		popups[i]["t"] -= dt
		if popups[i]["t"] <= 0.0:
			popups.remove_at(i)
	for i in range(kill_feed.size() - 1, -1, -1):
		kill_feed[i]["t"] -= dt
		if kill_feed[i]["t"] <= 0.0:
			kill_feed.remove_at(i)
	if root:
		root.queue_redraw()

func add_popup(text: String, color: Color, dur := 2.4) -> void:
	popups.append({"text": text, "color": color, "t": dur, "dur": dur})

func show_hit_flash() -> void:
	hit_flash = 1.0

var incoming_angle := 0.0
var incoming_t := 0.0

func show_incoming(screen_angle: float) -> void:
	incoming_angle = screen_angle
	incoming_t = 2.2

func show_xray(info: Dictionary) -> void:
	xray_data = info
	xray_time = 3.2

func show_pip(on: bool) -> void:
	pip_active = on
	pip_box.visible = on
	pip_fade = 0.35 if on else 0.0

func _font(_sz: int) -> Font:
	return ThemeDB.fallback_font

func _on_draw() -> void:
	var vp := root.size
	if game == null:
		return
	if game.state == game.STATE_BATTLE:
		_draw_crosshair(vp)
		_draw_compass(vp)
		_draw_readouts(vp)
		_draw_panels(vp)
		_draw_target_tag(vp)
		_draw_joystick(vp)
		_draw_popups(vp)
		_draw_kill_feed(vp)
		_draw_match_status(vp)
		_draw_minimap(vp)
		if game.settings.xray_replays:
			_draw_xray(vp)
		if pip_box and pip_box.visible:
			_draw_pip_frame(vp)
		var rig := rig_ref()
		if rig and rig.scoped:
			_draw_scope(vp)
		if hit_flash > 0.0:
			root.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.8, 0.1, 0.05, 0.28 * hit_flash), false, 14.0)
		if incoming_t > 0.0:
			_draw_incoming_arrow(vp)
	if game.settings.show_fps:
		root.draw_string(_font(14), Vector2(14, vp.y - 14), "FPS %d" % int(fps), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COL_HUD_DIM)

func _project(world: Vector3) -> Variant:
	if cam == null:
		return null
	if cam.is_position_behind(world):
		return null
	return cam.unproject_position(world)

func _draw_incoming_arrow(vp: Vector2) -> void:
	var center := vp * 0.5
	var r := 130.0
	var a := incoming_angle - PI * 0.5
	var tip := center + Vector2(cos(a), sin(a)) * (r + 22.0)
	var left := center + Vector2(cos(a - 0.42), sin(a - 0.42)) * r
	var right := center + Vector2(cos(a + 0.42), sin(a + 0.42)) * r
	var col := Color(0.95, 0.2, 0.12, clampf(incoming_t / 2.2, 0.15, 1.0))
	root.draw_polygon(PackedVector2Array([tip, left, right]), PackedColorArray([col, col, col]))

func _draw_crosshair(vp: Vector2) -> void:
	if tank == null:
		return
	var center := vp * 0.5
	root.draw_circle(center, 2.5, COL_HUD_DIM)
	root.draw_arc(center, 10.0, 0, TAU, 24, COL_HUD_DIM, 1.2)

	var gun_screen := center
	var p: Variant = _project(tank.gun_tip() + tank.gun_dir() * 900.0)
	if p != null:
		gun_screen = p
	var ready := tank.reload_fraction() >= 1.0 and tank.alive
	var col := COL_HUD if ready else Color(0.95, 0.75, 0.3)
	var r := 26.0
	root.draw_arc(gun_screen, r, -0.6, 0.6, 6, col, 2.0)
	root.draw_arc(gun_screen, r, PI - 0.6, PI + 0.6, 6, col, 2.0)
	root.draw_line(gun_screen + Vector2(-4, 0), gun_screen + Vector2(4, 0), col, 1.6)
	root.draw_line(gun_screen + Vector2(0, -4), gun_screen + Vector2(0, 4), col, 1.6)
	_draw_pen_indicator(vp, gun_screen)

	if tank.reload_fraction() < 1.0:
		var frac := tank.reload_fraction()
		root.draw_arc(gun_screen, r + 6.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 40, Color(0.95, 0.75, 0.3, 0.9), 3.0)
	var shell_short: String = tank.current_shell()["short"]
	root.draw_string(_font(15), gun_screen + Vector2(r + 12, -8), shell_short, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, COL_HUD_DIM)
	root.draw_string(_font(14), gun_screen + Vector2(r + 12, 10), "EL %+0.1f" % tank.gun_pitch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COL_HUD_DIM)

## War Thunder style live penetration readout at the aim point: green = pen,
## orange = marginal, red = bounce / no pen. Values are deterministic.
func _draw_pen_indicator(vp: Vector2, gun_screen: Vector2) -> void:
	if not pen_info.get("show", false) or tank == null or not tank.alive:
		return
	var res: String = pen_info.get("result", "none")
	var col := COL_OK
	var word := "PENETRATION"
	match res:
		"pen":
			col = COL_OK
			word = "PEN"
		"marg":
			col = Color(0.95, 0.75, 0.25)
			word = "MARGINAL"
		"nonpen":
			col = COL_DEAD
			word = "NO PEN"
		"ric":
			col = Color(0.55, 0.75, 1.0)
			word = "RICOCHET"
		_:
			return
	var a := 0.85
	col.a = a
	var base := gun_screen + Vector2(-38.0, -6)
	root.draw_string(_font(16), base - root.get_theme_default_font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
	var los_mm: float = pen_info.get("los", 0.0)
	var pen_mm: float = pen_info.get("pen", 0.0)
	var ang: float = pen_info.get("angle", 0.0)
	var detail := "%0.0fmm @ %0.0f deg | pen %0.0fmm" % [los_mm, ang, pen_mm]
	root.draw_string(_font(12), base - root.get_theme_default_font().get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 12) + Vector2(0, 14), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(col.r, col.g, col.b, 0.75))

func _draw_compass(vp: Vector2) -> void:
	var rig := rig_ref()
	if rig == null:
		return
	var yaw := rig.cam_yaw
	var center_x := vp.x * 0.5
	var y := 26.0
	var strip := 340.0
	var px_per_rad := strip / (PI * 0.7)
	var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	for i in range(-12, 13):
		var off := i * (PI / 12.0)
		var a := wrapf(yaw + off, -PI, PI)
		var x := center_x - off * px_per_rad
		var deg := int(round(wrapf(rad_to_deg(a) + 180.0, 0.0, 360.0)))
		var major := deg % 45 == 0
		root.draw_line(Vector2(x, y), Vector2(x, y + (12.0 if major else 6.0)), COL_HUD_DIM, 1.2)
		if major:
			var lbl: String = names.get(deg, str(deg))
			root.draw_string(_font(13), Vector2(x - 8, y + 28), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_HUD)
	root.draw_line(Vector2(center_x, y - 4), Vector2(center_x, y + 14), Color(0.95, 0.75, 0.3), 2.0)

func rig_ref() -> CameraRig:
	if tank and tank.rig:
		return tank.rig
	return null

func _draw_readouts(vp: Vector2) -> void:
	if tank == null:
		return
	var x := 16.0
	var y := vp.y - 96.0
	var kmh := absf(tank.forward_speed) * 3.6
	root.draw_string(_font(22), Vector2(x, y), "%d km/h" % int(kmh), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_HUD)
	var thr := tank.throttle_ratio()
	var bar_w := 120.0
	root.draw_rect(Rect2(Vector2(x, y + 10), Vector2(bar_w, 6)), Color(0.1, 0.12, 0.1, 0.6))
	var bc := Color(0.55, 0.85, 0.5) if thr >= 0.0 else Color(0.95, 0.75, 0.3)
	root.draw_rect(Rect2(Vector2(x, y + 10), Vector2(bar_w * absf(thr), 6)), bc)
	var rt := tank.reload_time() - tank.reload_left
	if tank.reload_fraction() < 1.0:
		root.draw_string(_font(15), Vector2(x + bar_w + 14, y + 2), "RLD %0.1fs" % maxf(0.0, rt), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.95, 0.75, 0.3))
	else:
		root.draw_string(_font(15), Vector2(x + bar_w + 14, y + 2), "READY", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, COL_OK)

func _draw_panels(vp: Vector2) -> void:
	if tank == null:
		return
	var x := 16.0
	var y := vp.y - 210.0
	root.draw_string(_font(13), Vector2(x, y - 6), "CREW", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_HUD_DIM)
	var cx := x
	for id in tank.crew:
		var c: Dictionary = tank.crew[id]
		var col := COL_OK
		if not c["alive"]:
			col = COL_DEAD
		elif c["injured"]:
			col = COL_DMG
		_draw_chip(Vector2(cx, y), c["short"], col)
		cx += 64.0
	y += 26.0
	root.draw_string(_font(13), Vector2(x, y - 6), "MODULES", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_HUD_DIM)
	cx = x
	var row := 0
	for id in tank.modules:
		var m: Dictionary = tank.modules[id]
		var col := COL_OK
		if m["hp"] <= 0.0:
			col = COL_DEAD
		elif m["hp"] < m["max"] * 0.5:
			col = COL_DMG
		_draw_chip(Vector2(cx, y), m["short"], col)
		cx += 64.0
		row += 1
		if row % 6 == 0:
			cx = x
			y += 26.0

func _draw_chip(pos: Vector2, text: String, col: Color) -> void:
	var rect := Rect2(pos, Vector2(58, 20))
	root.draw_rect(rect, Color(0.08, 0.1, 0.08, 0.65))
	root.draw_rect(rect, Color(col.r, col.g, col.b, 0.5), false, 1.5)
	root.draw_rect(Rect2(pos + Vector2(2, 2), Vector2(3, 16)), col)
	root.draw_string(_font(12), pos + Vector2(10, 15), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col.lightened(0.25))

func _draw_target_tag(vp: Vector2) -> void:
	if target == null or not is_instance_valid(target):
		return
	var p: Variant = _project(target.global_position + Vector3(0, 3.4, 0))
	if p == null:
		return
	var pos: Vector2 = p
	var col := COL_ENEMY if target.alive else Color(0.6, 0.6, 0.6)
	var s := 10.0
	root.draw_line(pos + Vector2(-s, -s), pos + Vector2(0, -s + 4), col, 2.0)
	root.draw_line(pos + Vector2(s, -s), pos + Vector2(0, -s + 4), col, 2.0)
	root.draw_line(pos + Vector2(-s, s), pos + Vector2(0, s - 4), col, 2.0)
	root.draw_line(pos + Vector2(s, s), pos + Vector2(0, s - 4), col, 2.0)
	var label := target.display_name + ("  -  IDLE TARGET" if target.alive else "  -  DESTROYED")
	root.draw_string(_font(14), pos + Vector2(-70, s + 20), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)

func _draw_joystick(vp: Vector2) -> void:
	if tank == null:
		return
	if tank.joy_touch == -1:
		var hint := Vector2(vp.x * 0.13, vp.y * 0.74)
		root.draw_arc(hint, 86.0, 0, TAU, 40, Color(COL_HUD.r, COL_HUD.g, COL_HUD.b, 0.16), 2.0)
		root.draw_circle(hint, 22.0, Color(COL_HUD.r, COL_HUD.g, COL_HUD.b, 0.10))
		root.draw_string(_font(13), hint + Vector2(-26, 118), "DRAG TO DRIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(COL_HUD.r, COL_HUD.g, COL_HUD.b, 0.22))
		return
	var origin := tank.joy_origin
	var vec := tank.joy_vec
	root.draw_circle(origin, 6.0, COL_HUD_DIM)
	root.draw_arc(origin, 96.0, 0, TAU, 40, Color(COL_HUD.r, COL_HUD.g, COL_HUD.b, 0.25), 2.0)
	root.draw_circle(origin + vec * 96.0, 26.0, Color(COL_HUD.r, COL_HUD.g, COL_HUD.b, 0.3))

func _draw_scope(vp: Vector2) -> void:
	var c := vp * 0.5
	var r := minf(vp.x, vp.y) * 0.44
	root.draw_rect(Rect2(Vector2(0, 0), Vector2(vp.x, c.y - r)), Color(0.02, 0.02, 0.02, 0.96))
	root.draw_rect(Rect2(Vector2(0, c.y + r), Vector2(vp.x, vp.y - c.y - r)), Color(0.02, 0.02, 0.02, 0.96))
	root.draw_rect(Rect2(Vector2(0, c.y - r), Vector2(c.x - r, 2.0 * r)), Color(0.02, 0.02, 0.02, 0.96))
	root.draw_rect(Rect2(Vector2(c.x + r, c.y - r), Vector2(vp.x - c.x - r, 2.0 * r)), Color(0.02, 0.02, 0.02, 0.96))
	root.draw_arc(c, r, 0, TAU, 64, Color(0.05, 0.05, 0.05), 8.0)
	root.draw_arc(c, r - 5.0, 0, TAU, 64, Color(0.55, 0.6, 0.5, 0.55), 1.5)
	var col := Color(0.15, 0.2, 0.14, 0.95)
	var len := r * 0.92
	root.draw_line(c + Vector2(-len, 0), c + Vector2(-12, 0), col, 1.6)
	root.draw_line(c + Vector2(12, 0), c + Vector2(len, 0), col, 1.6)
	root.draw_line(c + Vector2(0, -len), c + Vector2(0, -12), col, 1.6)
	root.draw_line(c + Vector2(0, 12), c + Vector2(0, len), col, 1.6)
	for i in 5:
		var d := r * 0.18 * float(i + 1)
		var w := 12.0 - float(i) * 1.6
		root.draw_line(c + Vector2(-w, d), c + Vector2(w, d), col, 1.3)
		root.draw_line(c + Vector2(d, -w), c + Vector2(d, w), col, 1.3)
	root.draw_line(c + Vector2(-r * 0.28, r * 0.62), c + Vector2(-r * 0.16, r * 0.62), Color(0.85, 0.4, 0.2, 0.9), 2.0)
	root.draw_line(c + Vector2(r * 0.16, r * 0.62), c + Vector2(r * 0.28, r * 0.62), Color(0.85, 0.4, 0.2, 0.9), 2.0)
	root.draw_line(c + Vector2(-r * 0.22, r * 0.66), c + Vector2(-r * 0.22, r * 0.58), Color(0.85, 0.4, 0.2, 0.9), 2.0)
	root.draw_line(c + Vector2(r * 0.22, r * 0.66), c + Vector2(r * 0.22, r * 0.58), Color(0.85, 0.4, 0.2, 0.9), 2.0)
	root.draw_circle(c, 1.6, Color(0.9, 0.3, 0.2, 0.95))
	root.draw_string(_font(13), c + Vector2(-len, -8), "4.0x", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.55, 0.6, 0.5, 0.7))

func _draw_pip_frame(vp: Vector2) -> void:
	var rect := Rect2(pip_box.get_global_rect())
	var a := 1.0 if pip_active else clampf(pip_fade / 0.35, 0.0, 1.0)
	root.draw_rect(rect.grow(4.0), Color(0.05, 0.07, 0.05, 0.75 * a))
	root.draw_rect(rect.grow(4.0), Color(COL_HUD.r, COL_HUD.g, COL_HUD.b, 0.5 * a), false, 2.0)
	root.draw_string(_font(13), rect.position + Vector2(4, -6), "HIT CAM", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(COL_HUD.r, COL_HUD.g, COL_HUD.b, 0.8 * a))

func _draw_popups(vp: Vector2) -> void:
	var y := vp.y * 0.34
	for i in popups.size():
		var p: Dictionary = popups[i]
		var alpha: float = clampf(p["t"] / 0.4, 0.0, 1.0)
		var col: Color = p["color"]
		col.a = alpha
		var sz := 22 if i == 0 else 17
		root.draw_string(_font(sz), Vector2(vp.x * 0.5, y), p["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, sz, col)
		y += sz + 8

func _draw_xray(vp: Vector2) -> void:
	if xray_time <= 0.0 or xray_data.is_empty():
		return
	var w := 240.0
	var h := 130.0
	var origin := Vector2(vp.x * 0.5 - w * 0.5, vp.y * 0.62)
	var a := clampf(xray_time / 0.5, 0.0, 1.0)
	root.draw_rect(Rect2(origin - Vector2(10, 10), Vector2(w + 20, h + 30)), Color(0.05, 0.07, 0.05, 0.8 * a))
	root.draw_rect(Rect2(origin - Vector2(10, 10), Vector2(w + 20, h + 30)), Color(COL_HUD.r, COL_HUD.g, COL_HUD.b, 0.4 * a), false, 1.5)
	var xt: Tank = xray_data["tank"]
	root.draw_string(_font(12), origin + Vector2(0, -14), "X-RAY  %s  -  %s" % [xt.display_name, xray_data.get("result", "").to_upper()], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(COL_HUD.r, COL_HUD.g, COL_HUD.b, a))

	var hull_rect := Rect2(origin + Vector2(20, 40), Vector2(w - 40, h - 60))
	root.draw_rect(hull_rect, Color(0.3, 0.34, 0.28, 0.85 * a))
	var tur_rect := Rect2(origin + Vector2(w * 0.32, 16), Vector2(w * 0.34, 34))
	root.draw_rect(tur_rect, Color(0.34, 0.38, 0.3, 0.85 * a))
	var barrel := Rect2(origin + Vector2(w * 0.62, 28), Vector2(w * 0.3, 7))
	root.draw_rect(barrel, Color(0.3, 0.32, 0.26, 0.85 * a))

	var z_span := 5.9
	var y_span := 1.3
	var y_base := 0.5
	var piv_y: float = xt.data["turret"]["pivot"].y
	for m in xt.modules.values():
		var pos: Vector3 = m["pos"]
		var size: Vector3 = m["size"]
		var px: float
		var py: float
		var pw: float
		var ph: float
		if m["turret"]:
			px = origin.x + w * 0.32 + (pos.z + 1.05) / 2.1 * w * 0.34 - size.z * 0.5 * (w * 0.34 / 2.1)
			py = origin.y + 16 + (1.0 - (pos.y - piv_y) / 0.9) * 34.0 - 8.0
			pw = size.z * (w * 0.34 / 2.1)
			ph = size.y * (34.0 / 0.9)
		else:
			px = origin.x + 20 + (pos.z + 2.95) / z_span * (w - 40) - size.z * 0.5 * ((w - 40) / z_span)
			py = origin.y + 40 + (1.0 - (pos.y - y_base) / y_span) * (h - 60) - size.y * 0.5 * ((h - 60) / y_span)
			pw = size.z * ((w - 40) / z_span)
			ph = size.y * ((h - 60) / y_span)
		var col := COL_OK
		if m["hp"] <= 0.0:
			col = COL_DEAD
		elif m["hp"] < m["max"] * 0.5:
			col = COL_DMG
		var rect := Rect2(Vector2(px, py), Vector2(maxf(pw, 6), maxf(ph, 5)))
		rect.position.y = clampf(rect.position.y, origin.y, origin.y + h - rect.size.y)
		root.draw_rect(rect, Color(col.r, col.g, col.b, 0.55 * a), false, 1.5)

	var trace: Array = xray_data.get("trace", [])
	if trace.size() >= 1:
		var line := PackedVector2Array()
		var t0: Vector2 = trace[0]
		line.append(Vector2(
			origin.x + 20 + (t0.x + 2.95) / z_span * (w - 40),
			origin.y + 40 + (1.0 - (t0.y - y_base) / y_span) * (h - 60)))
		for i in range(1, trace.size()):
			var t: Vector2 = trace[i]
			line.append(Vector2(
				origin.x + 20 + (t.x + 2.95) / z_span * (w - 40),
				origin.y + 40 + (1.0 - (t.y - y_base) / y_span) * (h - 60)))
		if line.size() >= 2:
			var res: String = xray_data.get("result", "")
			var tcol := Color(1, 0.9, 0.4, a)
			if res == "ric":
				tcol = Color(0.7, 0.8, 1.0, a)
			root.draw_polyline(line, tcol, 2.0)

func _draw_kill_feed(vp: Vector2) -> void:
	var y := 120.0
	for k in kill_feed:
		var alpha: float = clampf(float(k["t"]) / 1.5, 0.0, 1.0)
		var col: Color = k["color"]
		col.a = alpha
		root.draw_string(_font(14), Vector2(vp.x * 0.5 - 200, y), String(k["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
		y += 20.0

func _draw_match_status(vp: Vector2) -> void:
	if match_status.is_empty():
		return
	var top := "ALLY %d   ENEMY %d   TIME %d:%02d" % [
		int(match_status.get("score_blue", 0)), int(match_status.get("score_red", 0)),
		int(match_status.get("time", 0.0)) / 60, int(match_status.get("time", 0.0)) % 60,
	]
	root.draw_string(_font(17), Vector2(vp.x * 0.5 - 160, 26), top, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, COL_HUD)
	var tick := "SPAWNS %d   POINTS %d" % [int(match_status.get("blue_tickets", 0)), int(match_status.get("player_points", 0))]
	root.draw_string(_font(13), Vector2(vp.x * 0.5 - 130, 46), tick, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_HUD_DIM)
	var zones: Array = match_status.get("zones", [])
	if zones.is_empty():
		return
	var zw := 34.0
	var zx := vp.x * 0.5 - (zw * zones.size() + 8.0 * (zones.size() - 1)) * 0.5
	for z in zones:
		var owner: String = String(z.get("owner", ""))
		var cap: float = float(z.get("cap", 0.0))
		var col := Color(0.25, 0.28, 0.25, 0.85)
		if owner == "blue":
			col = Color(0.3, 0.6, 0.9, 0.9)
		elif owner == "red":
			col = Color(0.9, 0.35, 0.28, 0.9)
		var r := Rect2(Vector2(zx, 56), Vector2(zw, 26))
		root.draw_rect(r, col, true)
		root.draw_rect(r, COL_HUD_DIM, false, 1.5)
		root.draw_string(_font(15), r.position + Vector2(11, 19), String(z["letter"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.95))
		if owner == "" and cap > 0.0:
			root.draw_rect(Rect2(r.position + Vector2(0, 26), Vector2(zw * cap, 4)), Color(0.9, 0.85, 0.4, 0.9), true)
		elif owner != "" and cap < 1.0:
			root.draw_rect(Rect2(r.position + Vector2(0, 26), Vector2(zw * cap, 4)), Color(0.9, 0.85, 0.4, 0.6), true)
		zx += zw + 8.0

func _draw_minimap(vp: Vector2) -> void:
	if game == null or game.match_dir == null or game.player == null:
		return
	var size := 150.0
	var origin := Vector2(16, vp.y - size - 20.0)
	root.draw_rect(Rect2(origin, Vector2(size, size)), Color(0.05, 0.08, 0.05, 0.6), true)
	root.draw_rect(Rect2(origin, Vector2(size, size)), COL_HUD_DIM, false, 2.0)
	var half: float = game.world.HALF
	var md: MatchDirector = game.match_dir
	for z in md.zones:
		var zp := Vector2(origin.x + (z["pos"].x / half + 1.0) * 0.5 * size, origin.y + (z["pos"].z / half + 1.0) * 0.5 * size)
		var zr: float = md.ZONE_RADIUS / half * 0.5 * size
		var zc := Color(0.9, 0.85, 0.55, 0.8)
		if z["owner"] == "blue":
			zc = Color(0.35, 0.65, 1.0, 0.9)
		elif z["owner"] == "red":
			zc = Color(1.0, 0.4, 0.32, 0.9)
		root.draw_arc(zp, zr, 0.0, TAU, 40, zc, 1.5)
		root.draw_string(_font(11), zp + Vector2(-4, 4), String(z["letter"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, zc)
	for s in game.world.settlements:
		var sp: Vector2 = Vector2(origin.x + (s["pos"].x / half + 1.0) * 0.5 * size, origin.y + (s["pos"].z / half + 1.0) * 0.5 * size)
		root.draw_rect(Rect2(sp - Vector2(3, 3), Vector2(6, 6)), Color(0.6, 0.55, 0.45, 0.9), true)
	for t in md.tanks:
		if not is_instance_valid(t):
			continue
		var p: Vector2 = Vector2(origin.x + (t.global_position.x / half + 1.0) * 0.5 * size, origin.y + (t.global_position.z / half + 1.0) * 0.5 * size)
		if t == game.player:
			root.draw_circle(p, 4.0, Color(1, 1, 1))
		elif t.team == 0:
			root.draw_circle(p, 3.0, COL_ALLY)
		elif md.is_spotted_for_player(t):
			root.draw_circle(p, 3.0, COL_ENEMY)
