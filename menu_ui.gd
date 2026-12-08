class_name MenuUi
extends CanvasLayer
## Garage screen with tank card and stat bars, settings page, controls page
## and the pause overlay. All built in code.

signal battle_pressed()
signal exit_to_garage_pressed()

var game: Node3D

var garage: Control
var settings_panel: Control
var controls_panel: Control
var pause_panel: Control
var current_page := ""

const COL_BG := Color(0.07, 0.08, 0.07, 0.86)
const COL_LINE := Color(0.82, 0.86, 0.8, 0.4)
const COL_TXT := Color(0.88, 0.9, 0.86)
const COL_DIM := Color(0.62, 0.65, 0.6)
const COL_GOLD := Color(0.85, 0.72, 0.38)

func build() -> void:
	garage = _full_rect_control()
	_build_garage(garage)
	settings_panel = _full_rect_control()
	_build_settings(settings_panel)
	controls_panel = _full_rect_control()
	_build_controls(controls_panel)
	pause_panel = _full_rect_control()
	_build_pause(pause_panel)
	show_page("garage")

func _full_rect_control() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	return c

func _font(_sz: int) -> Font:
	return ThemeDB.fallback_font

func _label(parent: Control, text: String, pos: Vector2, size: int, color: Color, center := false, width := 600.0) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if center:
		l.custom_minimum_size = Vector2(width, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

func _button(parent: Control, text: String, pos: Vector2, size: Vector2, font_size: int, accent := false) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.2, 0.15, 0.95) if not accent else Color(0.55, 0.42, 0.16, 0.95)
	sb.border_color = COL_LINE if not accent else COL_GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", sb)
	var sbp := sb.duplicate()
	sbp.bg_color = sb.bg_color.lightened(0.15)
	b.add_theme_stylebox_override("pressed", sbp)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", COL_TXT if not accent else Color(1, 0.97, 0.9))
	b.add_theme_font_size_override("font_size", font_size)
	parent.add_child(b)
	return b

func _panel(parent: Control, rect: Rect2) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_BG
	sb.border_color = COL_LINE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p

# ------------------------------------------------------------------ garage ---

func _build_garage(root: Control) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.03, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	_label(root, "P A N Z E R W A G E N", Vector2(0, 26), 46, Color(0.92, 0.93, 0.88), true)
	_label(root, "A R M O R   -   C R E W   -   S T E E L", Vector2(0, 84), 15, COL_GOLD, true)

	var card := _panel(root, Rect2(Vector2(24, 150), Vector2(360, 300)))
	card.name = "TankCard"
	var data: Dictionary = GameData.TANKS["panther"]
	_label(card, String(data["name"]), Vector2(20, 14), 24, COL_TXT)
	_label(card, "%s  -  TIER %d  -  %s" % [data["role"], data["tier"], data["nation"]], Vector2(20, 48), 14, COL_GOLD)
	var desc := _label(card, String(data["desc"]), Vector2(20, 78), 14, COL_DIM)
	desc.custom_minimum_size = Vector2(320, 60)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var guns: Dictionary = GameData.GUNS[data["gun"]]
	_label(card, "ARMAMENT: %s" % guns["name"], Vector2(20, 140), 14, COL_TXT)
	_label(card, "ARMOR: %d / %d mm  -  TOP SPEED: %d km/h" % [data["plates"][1]["thick"], data["turret_plates"][0]["thick"], int(data["max_speed"] * 3.6)], Vector2(20, 164), 13, COL_DIM)
	var stats: Dictionary = data["stats"]
	var sy := 200.0
	for key in ["firepower", "armor", "mobility"]:
		_label(card, String(key).to_upper(), Vector2(20, sy), 13, COL_DIM)
		var bar_bg := ColorRect.new()
		bar_bg.position = Vector2(120, sy - 4)
		bar_bg.size = Vector2(210, 12)
		bar_bg.color = Color(0.1, 0.12, 0.1)
		card.add_child(bar_bg)
		var bar := ColorRect.new()
		bar.position = Vector2(120, sy - 4)
		bar.size = Vector2(210 * float(stats[key]), 12)
		bar.color = COL_GOLD if key == "firepower" else (Color(0.5, 0.7, 0.85) if key == "armor" else Color(0.55, 0.85, 0.5))
		card.add_child(bar)
		sy += 26.0

	var battle := _button(root, "  B A T T L E  ", Vector2(0, 0), Vector2(320, 74), 30, true)
	battle.name = "BattleButton"
	battle.anchor_left = 1.0
	battle.anchor_right = 1.0
	battle.anchor_top = 1.0
	battle.anchor_bottom = 1.0
	battle.offset_left = -360.0
	battle.offset_top = -100.0
	battle.offset_right = -40.0
	battle.offset_bottom = -26.0
	battle.pressed.connect(func(): battle_pressed.emit())

	var settings_btn := _button(root, "SETTINGS", Vector2(-324, 24), Vector2(150, 46), 16)
	settings_btn.anchor_left = 1.0
	settings_btn.anchor_right = 1.0
	settings_btn.pressed.connect(func(): show_page("settings"))

	var controls_btn := _button(root, "CONTROLS", Vector2(-324, 80), Vector2(150, 46), 16)
	controls_btn.anchor_left = 1.0
	controls_btn.anchor_right = 1.0
	controls_btn.pressed.connect(func(): show_page("controls"))

	var ver := _label(root, "v0.1 proving ground  -  Godot %s" % String(Engine.get_version_info()["string"]), Vector2(24, -30), 12, Color(0.5, 0.52, 0.48))
	ver.anchor_top = 1.0
	ver.anchor_bottom = 1.0

# ---------------------------------------------------------------- settings ---

func _build_settings(root: Control) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.02, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel := _panel(root, Rect2(Vector2(340, 60), Vector2(600, 600)))
	_label(panel, "SETTINGS", Vector2(20, 12), 26, COL_TXT)

	var y := 70.0
	var s: GameSettings = game.settings

	_label(panel, "MUSIC", Vector2(24, y + 6), 15, COL_DIM)
	var music := HSlider.new()
	music.position = Vector2(140, y)
	music.size = Vector2(380, 24)
	music.min_value = 0.0
	music.max_value = 1.0
	music.step = 0.05
	music.value = s.music_volume
	music.value_changed.connect(func(v):
		s.music_volume = v
		s.save_settings()
		game.audio.apply_volumes(s.music_volume, s.sfx_volume))
	panel.add_child(music)
	y += 48.0

	_label(panel, "SOUND FX", Vector2(24, y + 6), 15, COL_DIM)
	var sfx := HSlider.new()
	sfx.position = Vector2(140, y)
	sfx.size = Vector2(380, 24)
	sfx.min_value = 0.0
	sfx.max_value = 1.0
	sfx.step = 0.05
	sfx.value = s.sfx_volume
	sfx.value_changed.connect(func(v):
		s.sfx_volume = v
		s.save_settings()
		game.audio.apply_volumes(s.music_volume, s.sfx_volume))
	panel.add_child(sfx)
	y += 48.0

	_label(panel, "AIM SENSITIVITY", Vector2(24, y + 6), 15, COL_DIM)
	var sens := HSlider.new()
	sens.position = Vector2(140, y)
	sens.size = Vector2(380, 24)
	sens.min_value = 0.4
	sens.max_value = 2.5
	sens.step = 0.05
	sens.value = s.aim_sensitivity
	sens.value_changed.connect(func(v):
		s.aim_sensitivity = v
		s.save_settings())
	panel.add_child(sens)
	y += 56.0

	y = _add_check(panel, "CAST SHADOWS", Vector2(24, y), s.shadows, func(v):
		s.shadows = v
		s.save_settings()
		game.apply_video_settings())
	y = _add_check(panel, "BLOOM FX (SLOW)", Vector2(24, y), s.glow, func(v):
		s.glow = v
		s.save_settings()
		game.apply_video_settings())
	y = _add_check(panel, "HAPTIC FEEDBACK", Vector2(24, y), s.haptics, func(v):
		s.haptics = v
		s.save_settings())
	y = _add_check(panel, "INVERT AIM Y", Vector2(24, y), s.invert_y, func(v):
		s.invert_y = v
		s.save_settings())
	y = _add_check(panel, "X-RAY SHOT REPLAYS", Vector2(24, y), s.xray_replays, func(v):
		s.xray_replays = v
		s.save_settings())
	y = _add_check(panel, "SHOW FPS", Vector2(24, y), s.show_fps, func(v):
		s.show_fps = v
		s.save_settings())

	var back := _button(panel, "BACK", Vector2(220, 520), Vector2(160, 50), 18)
	back.pressed.connect(func():
		if game.state == game.STATE_BATTLE:
			show_page("pause")
		else:
			show_page("garage"))

func _add_check(parent: Control, text: String, pos: Vector2, value: bool, on_change: Callable) -> float:
	var c := CheckButton.new()
	c.text = "  " + text
	c.position = pos
	c.button_pressed = value
	c.add_theme_font_size_override("font_size", 15)
	c.toggled.connect(on_change)
	parent.add_child(c)
	return pos.y + 40.0

# ---------------------------------------------------------------- controls ---

func _build_controls(root: Control) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.02, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel := _panel(root, Rect2(Vector2(240, 50), Vector2(800, 620)))
	_label(panel, "CONTROLS", Vector2(20, 12), 26, COL_TXT)
	var body := """TOUCH

  LEFT SIDE of the screen - drive joystick
      push up = forward, down = reverse, sideways = steer
      real track steering: the tank pivots in place

  RIGHT SIDE - drag to aim turret and gun

  Two fingers on the right side - pinch to zoom

  FIRE - hold to keep firing when reloaded
  AP / HE button - switch shell type

  RESET - respawn the target and repair your tank
  | | - pause menu

KEYBOARD / MOUSE (desktop testing)

  W / S - forward / reverse      A / D - steer
  Hold LMB and move - aim        Mouse wheel - zoom
  SPACE - fire                   T - switch shell
  R - reset field                ESC - pause

GUNNERY

  Shells drop over distance and take time to fly - lead moving targets.
  Aim at flat, perpendicular plate for the best penetration chance.
  Steep angles make shells ricochet. The mantlet and turret front are
  the hardest parts of the target. Side shots will reliably penetrate.
  Watch the X-RAY panel after each hit to see what you destroyed."""
	var l := _label(panel, body, Vector2(24, 60), 14, COL_DIM)
	l.custom_minimum_size = Vector2(750, 480)
	var back := _button(panel, "BACK", Vector2(320, 550), Vector2(160, 50), 18)
	back.pressed.connect(func():
		if game.state == game.STATE_BATTLE:
			show_page("pause")
		else:
			show_page("garage"))

# ------------------------------------------------------------------- pause ---

func _build_pause(root: Control) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.02, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel := _panel(root, Rect2(Vector2(490, 160), Vector2(300, 340)))
	_label(panel, "PAUSED", Vector2(90, 16), 24, COL_TXT)
	var resume := _button(panel, "RESUME", Vector2(50, 70), Vector2(200, 48), 17)
	resume.pressed.connect(func():
		show_page("garage")
		game.toggle_pause())
	var st := _button(panel, "SETTINGS", Vector2(50, 130), Vector2(200, 48), 17)
	st.pressed.connect(func(): show_page("settings"))
	var ct := _button(panel, "CONTROLS", Vector2(50, 190), Vector2(200, 48), 17)
	ct.pressed.connect(func(): show_page("controls"))
	var quit := _button(panel, "EXIT TO GARAGE", Vector2(50, 250), Vector2(200, 48), 17)
	quit.pressed.connect(func():
		show_page("garage")
		exit_to_garage_pressed.emit())

# ------------------------------------------------------------------- pages ---

func show_page(page: String) -> void:
	current_page = page
	garage.visible = page == "garage"
	settings_panel.visible = page == "settings"
	controls_panel.visible = page == "controls"
	pause_panel.visible = page == "pause"

func is_menu_visible() -> bool:
	return garage.visible or settings_panel.visible or controls_panel.visible or pause_panel.visible
