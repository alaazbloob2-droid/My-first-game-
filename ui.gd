extends CanvasLayer
class_name GameUI

var game: Node
var root: Control
var mode := "main"
var mode_stack: Array = []
var buttons: Array = []
var sliders: Array = []
var active_slider := ""
var mouse_pos := Vector2.ZERO
var pressed_id := ""
var held := {}
var held_btns := {}
var toasts: Array = []
var dialog_lines: Array = []
var dialog_idx := 0
var dialog_on_done := ""
var results_data := {}
var mission_tab := "STORY"
var garage_tab := "CARS"
var garage_car_idx := 0
var garage_tune_row := ""
var settings_draft := {}
var map_selected := ""
var preview_yaw := 0.0
var time_acc := 0.0
var fps_smooth := 60.0
var trans_t := 1.0
var scene_fade := 1.0
var VW := 1280.0
var VH := 720.0

var hud := {
	"speed": 0.0, "top": 120.0, "gear": 1, "rpm": 0.0, "nitro": 0.0, "nitro_max": 1.0,
	"damage": 0.0, "wanted": 0, "money": 0, "level": 1, "xp_into": 0, "xp_need": 500,
	"clock": 12.0, "mission_title": "", "mission_obj": "", "mission_time": -1.0,
	"blips": [], "player_pos": Vector2.ZERO, "player_yaw": 0.0, "drift_score": 0,
	"drift_active": false, "car_name": "", "touch": false, "tilt": false,
	"air_time": 0.0, "stunt_text": "", "stunt_time": 0.0, "night": 0.0, "radio": "",
}

var touch_state := {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": false, "nitro": false}

signal drive_pressed
signal mission_selected(id: String, kind: String)
signal fast_travel_requested(pos: Vector3)
signal resume_requested
signal quit_requested
signal car_changed
signal dialog_finished
signal results_closed
signal restart_mission

const COL_PANEL := Color(0.07, 0.075, 0.09, 0.93)
const COL_PANEL_LINE := Color(1.0, 1.0, 1.0, 0.08)
const COL_ACCENT := Color(0.93, 0.6, 0.22)
const COL_ACCENT2 := Color(0.58, 0.69, 0.8)
const COL_TEXT := Color(0.93, 0.92, 0.9)
const COL_DIM := Color(0.6, 0.62, 0.65)
const COL_BTN := Color(0.13, 0.135, 0.15, 0.88)
const COL_BTN_HOVER := Color(0.2, 0.21, 0.23, 0.95)
const COL_BTN_DISABLED := Color(0.1, 0.105, 0.12, 0.55)
const COL_GOOD := Color(0.52, 0.74, 0.44)
const COL_BAD := Color(0.85, 0.34, 0.28)
const COL_GOLD := Color(0.9, 0.72, 0.3)
const COL_SCIM := Color(0.018, 0.022, 0.03)

func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.draw.connect(_draw_ui)
	root.gui_input.connect(_on_gui_input)
	settings_draft = Settings.opts.duplicate()

func open(next: String) -> void:
	if next != mode:
		trans_t = 0.0
	mode = next
	held.clear()
	held_btns.clear()
	_sync_touch()
	root.queue_redraw()

func back() -> void:
	if mode_stack.is_empty():
		mode = "main"
	else:
		mode = mode_stack.pop_back()
	root.queue_redraw()

func start_fade() -> void:
	scene_fade = 1.0

func toast(text: String, color: Color = COL_TEXT) -> void:
	toasts.append({"text": text, "color": color, "t": 0.0})
	if toasts.size() > 4:
		toasts.pop_front()

func show_dialog(lines: Array, on_done: String = "") -> void:
	dialog_lines = lines
	dialog_idx = 0
	dialog_on_done = on_done
	open("dialog")

func show_results(data: Dictionary) -> void:
	results_data = data
	open("results")

func _process(delta: float) -> void:
	time_acc += delta
	fps_smooth = lerpf(fps_smooth, 1.0 / maxf(delta, 0.001), 0.05)
	for t in toasts:
		t["t"] += delta
	while not toasts.is_empty() and float(toasts[0]["t"]) > 3.5:
		toasts.pop_front()
	trans_t = minf(trans_t + delta * 3.2, 1.0)
	scene_fade = maxf(scene_fade - delta * 1.3, 0.0)
	if mode == "garage":
		preview_yaw += delta * 0.5
	root.queue_redraw()

func ui_font() -> Font:
	return ThemeDB.fallback_font

func _t() -> float:
	return 1.0 - pow(1.0 - trans_t, 3.0)

func _fit_screen() -> void:
	var vs := root.get_viewport_rect().size
	VW = maxf(vs.x, 1280.0)
	VH = maxf(vs.y, 720.0)

func RX(x: float) -> float:
	return x + (VW - 1280.0)

func BX(y: float) -> float:
	return y + (VH - 720.0)

func CX(x: float) -> float:
	return x + (VW - 1280.0) * 0.5

func CY(y: float) -> float:
	return y + (VH - 720.0) * 0.5

func _sync_touch() -> void:
	var steer := 0.0
	var throttle := 0.0
	var brake := 0.0
	var hand := false
	var nitro := false
	for id in held_btns.values():
		match String(id):
			"t_left":
				steer -= 1.0
			"t_right":
				steer += 1.0
			"t_gas":
				throttle = 1.0
			"t_brake":
				brake = 1.0
			"t_hand":
				hand = true
			"t_nitro":
				nitro = true
	touch_state["steer"] = clampf(steer, -1.0, 1.0)
	touch_state["throttle"] = throttle
	touch_state["brake"] = brake
	touch_state["handbrake"] = hand
	touch_state["nitro"] = nitro

func _btn(id: String, rect: Rect2, label: String, enabled: bool = true, accent: Color = COL_ACCENT, checked: bool = false) -> void:
	var hovered := rect.has_point(mouse_pos) and enabled
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_BTN_HOVER if hovered else COL_BTN
	if not enabled:
		sb.bg_color = COL_BTN_DISABLED
	sb.set_corner_radius_all(4)
	sb.border_width_bottom = 2
	sb.border_color = accent if (enabled and not checked) else (COL_GOOD if checked else Color(0.35, 0.37, 0.4))
	root.draw_style_box(sb, rect)
	var col := COL_TEXT if enabled else COL_DIM
	root.draw_string(ui_font(), Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5 + 7), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 19, col)
	buttons.append({"id": id, "rect": rect, "enabled": enabled})

func _menu_item(id: String, x: float, y: float, label: String, accent: Color, primary: bool = false, ox: float = 0.0) -> void:
	var w := 300.0 if primary else 272.0
	var h := 58.0 if primary else 46.0
	var rect := Rect2(x + ox, y, w, h)
	var hovered := rect.has_point(mouse_pos)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.07) if hovered else Color(0.04, 0.045, 0.055, 0.6)
	sb.set_corner_radius_all(3)
	root.draw_style_box(sb, rect)
	if hovered or primary:
		root.draw_rect(Rect2(rect.position.x, rect.position.y, 4, rect.size.y), accent)
	var size := 30 if primary else 21
	root.draw_string(ui_font(), rect.position + Vector2(18, rect.size.y * 0.5 + size * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, COL_TEXT if (hovered or primary) else COL_DIM)
	buttons.append({"id": id, "rect": rect, "enabled": true})

func _label(pos: Vector2, text: String, size: int, col: Color = COL_TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = 0.0) -> void:
	root.draw_string(ui_font(), pos, text, align, width, size, col)

func _label_sh(pos: Vector2, text: String, size: int, col: Color = COL_TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = 0.0) -> void:
	root.draw_string(ui_font(), pos + Vector2(2, 2), text, align, width, size, Color(0, 0, 0, 0.6))
	root.draw_string(ui_font(), pos, text, align, width, size, col)

func _panel(rect: Rect2, col: Color = COL_PANEL) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(5)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = COL_PANEL_LINE
	root.draw_style_box(sb, rect)

func _bar(rect: Rect2, frac: float, col: Color, bg: Color = Color(0.12, 0.125, 0.14, 0.9)) -> void:
	root.draw_rect(rect, bg)
	var inner := Rect2(rect.position + Vector2(2, 2), Vector2((rect.size.x - 4.0) * clampf(frac, 0.0, 1.0), rect.size.y - 4.0))
	root.draw_rect(inner, col)

func _scrim_left(width: float) -> void:
	var strips := 30
	var sw := width / float(strips)
	for i in range(strips):
		var a := 0.9 * pow(1.0 - float(i) / float(strips), 1.7)
		root.draw_rect(Rect2(float(i) * sw, 0, sw + 1, VH), Color(COL_SCIM.r, COL_SCIM.g, COL_SCIM.b, a))

func _scrim_bottom(height: float, alpha: float) -> void:
	var strips := 24
	var sh := height / float(strips)
	for i in range(strips):
		var a := alpha * pow(float(i) / float(strips), 1.4)
		root.draw_rect(Rect2(0, VH - height + float(i) * sh, VW, sh + 1), Color(COL_SCIM.r, COL_SCIM.g, COL_SCIM.b, a))

func _draw_ui() -> void:
	buttons.clear()
	sliders.clear()
	_fit_screen()
	var t := _t()
	root.modulate = Color(1, 1, 1, t)
	match mode:
		"main":
			_draw_main_menu()
		"missions":
			_draw_missions()
		"garage":
			_draw_garage()
		"settings":
			_draw_settings()
		"paused":
			_draw_paused()
		"map":
			_draw_map()
		"dialog":
			_draw_dialog()
		"results":
			_draw_results()
		"game":
			_draw_hud()
	for i in range(toasts.size()):
		var toast_d: Dictionary = toasts[i]
		var alpha: float = clampf(3.5 - float(toast_d["t"]), 0.0, 1.0)
		var col: Color = toast_d["color"]
		col.a = alpha
		_label_sh(Vector2(CX(340.0), 118 + i * 36), String(toast_d["text"]), 20, col, HORIZONTAL_ALIGNMENT_CENTER, 600)
	if Settings.opts.get("show_fps", false):
		_label(Vector2(10, BX(712.0)), "%d FPS" % int(fps_smooth), 16, COL_DIM)
	if scene_fade > 0.001:
		root.draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.022, 0.028, scene_fade))

func _draw_main_menu() -> void:
	_scrim_left(600)
	var ox := (_t() - 1.0) * 70.0
	_label_sh(Vector2(64 + ox, 148), "SUNSET CITY", 56, COL_TEXT)
	root.draw_rect(Rect2(66 + ox, 164, 210, 4), COL_ACCENT)
	_label(Vector2(66 + ox, 196), "OPEN WORLD DRIVING", 16, COL_DIM)
	_menu_item("drive", 64 + ox, 262, "DRIVE", COL_ACCENT, true, 0)
	_menu_item("missions", 64 + ox, 336, "MISSIONS", COL_ACCENT2, false, 0)
	_menu_item("garage", 64 + ox, 392, "GARAGE", COL_ACCENT2, false, 0)
	_menu_item("map", 64 + ox, 448, "MAP", COL_ACCENT2, false, 0)
	_menu_item("settings", 64 + ox, 504, "SETTINGS", COL_ACCENT2, false, 0)
	_menu_item("quit", 64 + ox, 578, "QUIT", COL_DIM, false, 0)
	var car_name := String(Data.get_car(Settings.current_car_id())["name"])
	_label(Vector2(66 + ox, 664), "CAR: " + car_name, 15, COL_TEXT)
	_label(Vector2(66 + ox, 686), "TOP SPEED RECORD: %d KM/H" % int(Settings.get_record("top_speed")), 14, COL_DIM)
	_panel(Rect2(RX(950.0), 24, 306, 158))
	_label(Vector2(RX(970.0), 60), "$%d" % Settings.money(), 28, COL_GOOD)
	_label(Vector2(RX(970.0), 92), "LEVEL %d" % Settings.xp_level, 19, COL_GOLD)
	_bar(Rect2(RX(970.0), 102, 266, 10), float(Settings.xp_into_level) / float(Settings.xp_needed), COL_GOLD)
	var chapter := int(Settings.save_data["story_chapter"])
	_label(Vector2(RX(970.0), 136), "STORY: CHAPTER %d / 12" % (chapter + (0 if chapter >= 12 else 1)), 14, COL_DIM)
	_label(Vector2(RX(970.0), 160), "SUNSET CITY  1.0", 12, Color(0.45, 0.47, 0.5))

func _mission_row(id: String, kind: String, name: String, info: String, locked: bool, done: bool, y: float, col: Color) -> void:
	var rect := Rect2(56, y, 668, 58)
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PANEL if not locked else Color(0.05, 0.055, 0.065, 0.7)
	sb.set_corner_radius_all(4)
	sb.border_width_left = 4
	sb.border_color = col if not locked else Color(0.3, 0.32, 0.35)
	root.draw_style_box(sb, rect)
	_label(Vector2(76, y + 25), name, 19, COL_DIM if locked else COL_TEXT)
	_label(Vector2(76, y + 46), info, 13, COL_DIM)
	if done:
		_label(Vector2(470, y + 36), "DONE", 17, COL_GOOD)
		_btn("mission_%s_%s" % [kind, id], Rect2(560, y + 11, 148, 36), "REPLAY", true, col)
	elif locked:
		_label(Vector2(560, y + 36), "LOCKED", 15, COL_BAD)
	else:
		_btn("mission_%s_%s" % [kind, id], Rect2(560, y + 11, 148, 36), "GO", true, col)

func _draw_missions() -> void:
	_scrim_left(780)
	var ox := (_t() - 1.0) * 60.0
	_label_sh(Vector2(56 + ox, 64), "MISSIONS", 34, COL_TEXT)
	root.draw_rect(Rect2(58 + ox, 78, 120, 3), COL_ACCENT)
	var tabs := ["STORY", "RACES", "JOBS", "GETAWAYS"]
	for i in range(tabs.size()):
		var tcol: Color = COL_ACCENT if mission_tab == tabs[i] else COL_DIM
		_btn("tab_%s" % tabs[i], Rect2(56 + ox + i * 128, 94, 118, 36), tabs[i], true, tcol, mission_tab == tabs[i])
	var y := 156.0
	var chapter := int(Settings.save_data["story_chapter"])
	if mission_tab == "STORY":
		var ch := Data.story_chapter(chapter)
		if ch.is_empty():
			_label(Vector2(76 + ox, 200), "STORY COMPLETE - YOU RUN THIS CITY", 22, COL_GOLD)
		else:
			_label(Vector2(76 + ox, 200), String(ch["title"]), 22, COL_GOLD)
			for i in range(int(min(ch["intro"].size(), 3))):
				var line: Array = ch["intro"][i]
				_label(Vector2(76 + ox, 232 + i * 24), "%s: %s" % [line[0], line[1]], 14, COL_DIM, HORIZONTAL_ALIGNMENT_LEFT, 620)
			_btn("mission_story_%s" % ch["id"], Rect2(76 + ox, 318, 220, 50), "START CHAPTER", true, COL_GOLD)
			_label(Vector2(76 + ox, 400), "REWARD: $%d  +  %d XP" % [int(ch["reward"]), int(ch["xp"])], 16, COL_GOOD)
		y = 448
		_label(Vector2(76 + ox, y), "COMPLETED CHAPTERS:", 14, COL_DIM)
		y += 28
		for i in range(chapter):
			var done_ch := Data.story_chapter(i)
			if done_ch.is_empty():
				continue
			_label(Vector2(76 + ox, y), String(done_ch["title"]), 14, COL_GOOD)
			y += 22
	else:
		var list := []
		if mission_tab == "RACES":
			list = Data.RACES
		elif mission_tab == "JOBS":
			list = Data.JOBS
		else:
			list = Data.GETAWAYS
		for m in list:
			if y > 650:
				break
			var lvl: int = int(m["lvl"])
			var locked := Settings.xp_level < lvl
			var info := "%s  |  $%d  +  %d XP" % [String(Data.DISTRICTS[m["district"]]["name"]), int(m["reward"]), int(m["xp"])]
			if locked:
				info += "  |  NEEDS LEVEL %d" % lvl
			var col: Color = COL_ACCENT2
			if mission_tab == "JOBS":
				col = COL_GOLD
			elif mission_tab == "GETAWAYS":
				col = COL_BAD
			_mission_row(String(m["id"]), mission_tab.to_lower(), String(m["name"]), info, locked, Settings.is_done(String(m["id"])), y, col)
			y += 66
	_btn("back", Rect2(RX(1130.0), 24, 126, 44), "BACK", true, COL_DIM)

func _draw_garage() -> void:
	_scrim_left(430)
	var ox := (_t() - 1.0) * 60.0
	_label_sh(Vector2(48 + ox, 64), "GARAGE", 34, COL_TEXT)
	root.draw_rect(Rect2(50 + ox, 78, 100, 3), COL_ACCENT)
	var cars := Data.buyable_cars()
	garage_car_idx = clampi(garage_car_idx, 0, cars.size() - 1)
	var car: Dictionary = cars[garage_car_idx]
	var car_id := String(car["id"])
	var owned := Settings.owns_car(car_id)
	var locked := Settings.xp_level < int(car["lvl"])
	var tabs := ["CARS", "TUNE", "PAINT"]
	if not owned:
		tabs = ["CARS"]
	for i in range(tabs.size()):
		_btn("gtab_%s" % tabs[i], Rect2(48 + ox + i * 122, 94, 112, 36), tabs[i], true, COL_ACCENT2 if garage_tab == tabs[i] else COL_DIM, garage_tab == tabs[i])
	var y := 152.0
	for i in range(cars.size()):
		if y > 660:
			break
		var c: Dictionary = cars[i]
		var c_locked: bool = Settings.xp_level < int(c["lvl"])
		var is_cur := Settings.current_car_id() == String(c["id"]) and Settings.owns_car(String(c["id"]))
		var sb := StyleBoxFlat.new()
		sb.bg_color = COL_BTN if garage_car_idx != i else COL_BTN_HOVER
		sb.set_corner_radius_all(4)
		sb.border_width_left = 4
		sb.border_color = COL_GOLD if is_cur else (COL_BAD if c_locked else Color(0.35, 0.37, 0.4, 0.6))
		root.draw_style_box(sb, Rect2(48 + ox, y, 340, 46))
		_label(Vector2(64 + ox, y + 20), String(c["name"]), 17, COL_DIM if c_locked else COL_TEXT)
		_label(Vector2(64 + ox, y + 38), "$%d" % int(c["price"]) if int(c["price"]) > 0 else "STARTER", 12, COL_DIM)
		var right := ""
		if is_cur:
			right = "IN USE"
		elif Settings.owns_car(String(c["id"])):
			right = "OWNED"
		elif c_locked:
			right = "LVL %d" % int(c["lvl"])
		_label(Vector2(300 + ox, y + 30), right, 13, COL_GOLD if is_cur else COL_DIM)
		buttons.append({"id": "car_sel_%d" % i, "rect": Rect2(48 + ox, y, 340, 46), "enabled": true})
		y += 52
	var cx := RX(900.0)
	_panel(Rect2(cx, 100, 356, 580))
	var stats := Data.tuned_stats(car_id, Settings.get_owned(car_id) if owned else {"upgrades": {}})
	_label(Vector2(cx + 20, 140), String(car["name"]), 24, COL_TEXT)
	_label(Vector2(cx + 20, 166), String(car["cls"]), 15, COL_DIM)
	if locked:
		_label(Vector2(cx + 20, 192), "UNLOCKS AT LEVEL %d" % int(car["lvl"]), 15, COL_BAD)
	var bars := [
		["TOP SPEED", float(stats["top"]) / 90.0],
		["ACCELERATION", float(stats["power"]) / 16.0],
		["GRIP", float(stats["grip"]) / 1.1],
		["BRAKES", float(stats["brake"]) / 26.0],
		["TOUGHNESS", float(stats["tough"]) / 1.7],
	]
	for i in range(bars.size()):
		var by := 220.0 + i * 42
		_label(Vector2(cx + 20, by + 14), String(bars[i][0]), 14, COL_TEXT)
		_bar(Rect2(cx + 20, by + 20, 240, 12), float(bars[i][1]), COL_ACCENT2)
		_label(Vector2(cx + 270, by + 32), "%d%%" % int(clampf(float(bars[i][1]), 0.0, 1.0) * 100), 12, COL_DIM)
	_label(Vector2(cx + 20, 452), "NITROUS: %s" % ("LEVEL %d" % (int(stats.get("nitrous", 0))) if int(stats.get("nitrous", 0)) > 0 else "NONE"), 14, COL_ACCENT2)
	var price := int(car["price"])
	if owned:
		if Settings.current_car_id() != car_id:
			_btn("car_drive", Rect2(cx + 20, 480, 316, 50), "DRIVE THIS", true, COL_GOOD)
		else:
			_label(Vector2(cx + 20, 510), "CURRENT RIDE", 17, COL_GOOD)
	else:
		_btn("car_buy", Rect2(cx + 20, 480, 316, 50), "BUY  $%d" % price, Settings.money() >= price and not locked, COL_GOOD)
	_label(Vector2(cx + 20, 560), "OWNED CARS: %d / %d" % [Settings.save_data["owned"].size(), cars.size()], 13, COL_DIM)
	_label(Vector2(cx + 20, 586), "YOUR MONEY: $%d" % Settings.money(), 17, COL_GOOD)
	if garage_tab == "TUNE":
		_panel(Rect2(440, 100, 420, 580))
		_label(Vector2(460, 136), "PERFORMANCE", 22, COL_ACCENT)
		var od := Settings.get_owned(car_id)
		var cats := ["engine", "turbo", "tires", "suspension", "brakes", "nitrous"]
		for i in range(cats.size()):
			var cat: String = cats[i]
			var lvl := int(od.get("upgrades", {}).get(cat, 0))
			var max_lvl := int(Data.UPGRADES[cat]["levels"])
			var cost := Data.upgrade_cost(cat, lvl)
			var can := lvl < max_lvl and Settings.money() >= cost
			var uy := 160.0 + i * 56
			_label(Vector2(460, uy + 12), String(Data.UPGRADES[cat]["name"]), 16, COL_TEXT)
			for p in range(max_lvl):
				var pip := Rect2(460 + p * 30, uy + 22, 24, 12)
				root.draw_rect(pip, COL_ACCENT2 if p < lvl else Color(0.16, 0.17, 0.19))
			if lvl < max_lvl:
				_btn("tune_%s" % cat, Rect2(680, uy - 4, 160, 38), "UPGRADE $%d" % cost, can, COL_GOOD)
			else:
				_label(Vector2(690, uy + 20), "MAXED", 14, COL_GOOD)
		_btn("gtab_SPOILER", Rect2(460, 510, 190, 42), "SPOILERS & LIGHTS", true, COL_ACCENT2)
		_btn("gtab_PAINT", Rect2(660, 510, 190, 42), "PAINT SHOP", true, COL_ACCENT)
	elif garage_tab == "SPOILER":
		_panel(Rect2(440, 100, 420, 580))
		_label(Vector2(460, 136), "SPOILERS", 20, COL_ACCENT)
		var od2 := Settings.get_owned(car_id)
		for i in range(Data.SPOILERS.size()):
			var sp: Dictionary = Data.SPOILERS[i]
			var cur := int(od2.get("spoiler", -1)) == i
			_btn("spoiler_%d" % i, Rect2(460, 152 + i * 50, 190, 40), String(sp["name"]) + ("  [$%d]" % int(sp["price"]) if int(sp["price"]) > 0 else ""), true, COL_GOOD if cur else COL_ACCENT2, cur)
		_label(Vector2(680, 136), "UNDERGLOW", 20, COL_ACCENT)
		for i in range(Data.UNDERGLOW.size()):
			var ug: Dictionary = Data.UNDERGLOW[i]
			var cur2 := int(od2.get("underglow", -1)) == i
			var rect := Rect2(680, 152 + i * 50, 160, 40)
			_btn("uglow_%d" % i, rect, String(ug["name"]).substr(0, 8), true, COL_GOOD if cur2 else COL_ACCENT2, cur2)
			if i > 0:
				root.draw_rect(Rect2(rect.position + Vector2(4, 28), Vector2(24, 8)), ug["color"])
		_label(Vector2(460, 470), "WINDOW TINT", 18, COL_ACCENT)
		for i in range(4):
			var cur3 := int(od2.get("tint", 0)) == i
			_btn("tint_%d" % i, Rect2(460 + i * 96, 486, 88, 38), ["NONE", "LIGHT", "DARK", "LIMO"][i], true, COL_GOOD if cur3 else COL_ACCENT2, cur3)
		_btn("gtab_TUNE", Rect2(460, 550, 380, 42), "BACK TO TUNE", true, COL_DIM)
	elif garage_tab == "PAINT":
		_panel(Rect2(440, 100, 420, 580))
		_label(Vector2(460, 136), "PAINT SHOP", 20, COL_ACCENT)
		var od3 := Settings.get_owned(car_id)
		for i in range(Data.PAINTS.size()):
			var p: Dictionary = Data.PAINTS[i]
			var cur4 := int(od3.get("paint", -1)) == i
			var col4: Color = Color(0.7, 0.75, 0.8) if i == 0 else p["color"]
			var rect2 := Rect2(460 + (i % 4) * 96, 152 + int(i / 4) * 86, 88, 72)
			_btn("paint_%d" % i, rect2, "$%d" % int(p["price"]), true, COL_GOOD if cur4 else COL_ACCENT2, cur4)
			root.draw_rect(Rect2(rect2.position + Vector2(4, 4), Vector2(80, 30)), col4)
			_label(Vector2(rect2.position.x + 4, rect2.position.y + 58), String(p["name"]).substr(0, 10), 10, COL_DIM)
		_label(Vector2(460, 480), "RIMS", 18, COL_ACCENT)
		for i in range(Data.RIMS.size()):
			var r: Dictionary = Data.RIMS[i]
			var cur5 := int(od3.get("rims", 0)) == i
			var rect3 := Rect2(460 + i * 74, 496, 66, 60)
			_btn("rims_%d" % i, rect3, "$%d" % int(r["price"]), true, COL_GOOD if cur5 else COL_ACCENT2, cur5)
			root.draw_circle(rect3.position + Vector2(33, 22), 13, r["color"])
	_btn("back", Rect2(RX(1130.0), 24, 126, 44), "BACK", true, COL_DIM)

func _draw_settings() -> void:
	_scrim_left(820)
	var ox := (_t() - 1.0) * 60.0
	_label_sh(Vector2(56 + ox, 64), "SETTINGS", 34, COL_TEXT)
	root.draw_rect(Rect2(58 + ox, 78, 130, 3), COL_ACCENT)
	var x := 56.0 + ox
	var y := 120.0
	_label(Vector2(x, y), "GRAPHICS", 20, COL_ACCENT2)
	y += 30
	_label(Vector2(x, y + 14), "DRAW DISTANCE", 16)
	for i in range(4):
		_btn("gfx_dd_%d" % i, Rect2(x + 240 + i * 84, y, 76, 34), ["NEAR", "MID", "FAR", "ULTRA"][i], true, COL_ACCENT2, int(Settings.opts["graphics_draw_distance"]) == i)
	y += 44
	_label(Vector2(x, y + 14), "TRAFFIC DENSITY", 16)
	for i in range(4):
		_btn("gfx_tr_%d" % i, Rect2(x + 240 + i * 84, y, 76, 34), ["0", "LOW", "MED", "HIGH"][i], true, COL_ACCENT2, int(Settings.opts["graphics_traffic"]) == i)
	y += 44
	_btn("gfx_effects", Rect2(x + 240, y, 150, 34), "EFFECTS: " + ("ON" if bool(Settings.opts["graphics_effects"]) else "OFF"), true, COL_ACCENT2, bool(Settings.opts["graphics_effects"]))
	_btn("gfx_shadows", Rect2(x + 400, y, 150, 34), "SHADOWS: " + ("ON" if bool(Settings.opts["graphics_shadows"]) else "OFF"), true, COL_ACCENT2, bool(Settings.opts["graphics_shadows"]))
	y += 44
	_label(Vector2(x, y + 14), "FPS CAP", 16)
	var caps := [30, 60, 90, 0]
	for i in range(4):
		_btn("gfx_fps_%d" % i, Rect2(x + 240 + i * 84, y, 76, 34), ["30", "60", "90", "MAX"][i], true, COL_ACCENT2, int(Settings.opts["graphics_fps_cap"]) == caps[i])
	y += 48
	_add_slider("ui_scale", "UI SCALE", x, y, 0.7, 1.6)
	y += 54
	_label(Vector2(x, y), "AUDIO", 20, COL_ACCENT2)
	y += 30
	_add_slider("audio_master", "MASTER VOLUME", x, y, 0.0, 1.0)
	y += 54
	_add_slider("audio_engine", "ENGINE VOLUME", x, y, 0.0, 1.0)
	y += 54
	_add_slider("audio_music", "MUSIC VOLUME", x, y, 0.0, 1.0)
	y += 54
	_btn("radio_toggle", Rect2(x + 240, y - 6, 240, 36), "RADIO: " + ("ON" if bool(int(Settings.opts.get("radio", 1))) else "OFF"), true, COL_ACCENT2, bool(int(Settings.opts.get("radio", 1))))
	y += 48
	_label(Vector2(x, y), "CONTROLS", 20, COL_ACCENT2)
	y += 30
	var cm := int(Settings.opts["control_mode"])
	_btn("ctrl_0", Rect2(x + 240, y, 160, 38), "TOUCH BUTTONS", true, COL_ACCENT2, cm == 0)
	_btn("ctrl_1", Rect2(x + 410, y, 160, 38), "TILT STEERING", true, COL_ACCENT2, cm == 1)
	_btn("ctrl_2", Rect2(x + 580, y, 90, 38), "KEYS", true, COL_ACCENT2, cm == 2)
	y += 50
	if cm == 1:
		_add_slider("tilt_sensitivity", "TILT SENSITIVITY", x, y, 0.4, 2.5)
		y += 54
	_btn("minimap_rotate", Rect2(x + 240, y - 4, 210, 36), "MINIMAP ROTATES: " + ("ON" if bool(Settings.opts["minimap_rotate"]) else "OFF"), true, COL_ACCENT2, bool(Settings.opts["minimap_rotate"]))
	_btn("show_fps", Rect2(x + 460, y - 4, 110, 36), "FPS: " + ("ON" if bool(Settings.opts["show_fps"]) else "OFF"), true, COL_ACCENT2, bool(Settings.opts["show_fps"]))
	y += 46
	_btn("settings_reset", Rect2(x + 240, y, 220, 38), "RESET SAVE DATA", true, COL_BAD)
	_btn("back", Rect2(RX(1130.0), 24, 126, 44), "BACK", true, COL_DIM)
	_label(Vector2(x, BX(660.0)), "KEYBOARD: WASD / ARROWS DRIVE, SPACE HANDBRAKE, SHIFT NITRO, ESC PAUSE, M MAP", 13, COL_DIM)

func _add_slider(key: String, label: String, x: float, y: float, mn: float, mx: float) -> void:
	_label(Vector2(x, y + 14), label, 16)
	var track := Rect2(x + 240, y, 300, 22)
	var frac: float = 0.0
	var val = Settings.opts[key]
	if val is float:
		frac = (float(val) - mn) / (mx - mn)
	elif val is int:
		frac = (float(val) - mn) / (mx - mn)
	root.draw_rect(track, Color(0.12, 0.125, 0.14, 0.95))
	root.draw_rect(Rect2(track.position, Vector2(track.size.x * clampf(frac, 0.0, 1.0), track.size.y)), COL_ACCENT)
	root.draw_circle(Vector2(track.position.x + track.size.x * clampf(frac, 0.0, 1.0), track.position.y + 11), 12, COL_TEXT)
	sliders.append({"id": key, "rect": track, "min": mn, "max": mx})

func _draw_paused() -> void:
	root.draw_rect(Rect2(0, 0, VW, VH), Color(0.01, 0.012, 0.018, 0.5))
	var ox := (_t() - 1.0) * 60.0
	_panel(Rect2(56 + ox, 110, 340, 500))
	_label(Vector2(76 + ox, 166), "PAUSED", 36, COL_TEXT)
	root.draw_rect(Rect2(78 + ox, 180, 90, 3), COL_ACCENT)
	_btn("resume", Rect2(76 + ox, 214, 300, 54), "RESUME", true, COL_GOOD)
	_btn("p_map", Rect2(76 + ox, 280, 300, 46), "MAP / FAST TRAVEL", true, COL_ACCENT2)
	_btn("p_settings", Rect2(76 + ox, 336, 300, 46), "SETTINGS", true, COL_ACCENT2)
	_btn("p_repair", Rect2(76 + ox, 392, 300, 46), "REPAIR CAR ($%d)" % int(200 + game.player.damage * 800 if game != null and game.player != null else 200), true, COL_GOLD)
	_btn("p_quit", Rect2(76 + ox, 448, 300, 46), "QUIT TO MENU", true, COL_BAD)
	_label(Vector2(76 + ox, 560), "ESC RESUMES  |  M MAP", 13, COL_DIM)

func _draw_map() -> void:
	root.draw_rect(Rect2(0, 0, VW, VH), Color(0.055, 0.065, 0.08, 0.97))
	_label_sh(Vector2(CX(640.0), 44), "SUNSET CITY", 28, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 400)
	var map_rect := Rect2(90, 70, VW - 180.0, VH - 120.0)
	var scale_f := minf(map_rect.size.x, map_rect.size.y) / 2500.0
	var to_map := func(wp: Vector2) -> Vector2:
		return map_rect.position + map_rect.size * 0.5 + wp * scale_f
	for seg in game.game_world.minimap_segments:
		var a: Vector2 = to_map.call(seg[0])
		var b: Vector2 = to_map.call(seg[1])
		var col := Color(0.45, 0.48, 0.54)
		if int(seg[2]) == 1:
			col = Color(0.55, 0.46, 0.32)
		elif int(seg[2]) == 2:
			col = COL_ACCENT
		root.draw_line(a, b, col, 3)
	for d_id in Data.DISTRICTS.keys():
		var d: Dictionary = Data.DISTRICTS[d_id]
		var pos: Vector2 = to_map.call(Vector2(d["pos"].x, d["pos"].z))
		var unlocked: bool = Settings.is_district_unlocked(String(d_id))
		_btn("ft_%s" % d_id, Rect2(pos.x - 70, pos.y - 16, 140, 32), String(d["name"]), unlocked, d["color"], false)
		if not unlocked:
			_label(pos + Vector2(-70, 30), "LOCKED - ADVANCE STORY", 11, COL_DIM, HORIZONTAL_ALIGNMENT_CENTER, 140)
	var pp: Vector2 = to_map.call(hud["player_pos"])
	root.draw_circle(pp, 7, COL_GOOD)
	var dirv := Vector2(sin(float(hud["player_yaw"])), -cos(float(hud["player_yaw"]))) * 14.0
	root.draw_line(pp, pp + dirv, COL_GOOD, 3)
	for b in hud["blips"]:
		var bp: Vector2 = to_map.call(Vector2(float(b["pos"].x), float(b["pos"].y)))
		root.draw_circle(bp, 6, b["color"])
	_btn("back", Rect2(RX(1130.0), 24, 126, 44), "BACK", true, COL_DIM)
	_label(Vector2(90, BX(700.0)), "TAP A DISTRICT TO FAST TRAVEL (BLOCKED DURING MISSIONS)", 14, COL_DIM)

func _draw_dialog() -> void:
	var oy := (1.0 - _t()) * 90.0
	var dy := BX(540.0) + oy
	root.draw_rect(Rect2(0, dy, VW, VH - dy + oy), Color(0.028, 0.032, 0.042, 0.93))
	root.draw_rect(Rect2(0, dy, VW, 2), COL_ACCENT)
	var line: Array = dialog_lines[dialog_idx] if dialog_idx < dialog_lines.size() else ["", ""]
	_label(Vector2(60, dy + 42), String(line[0]).to_upper(), 23, COL_ACCENT)
	_wrap_text(String(line[1]), Rect2(60, dy + 60, VW - 240.0, 100), 19, COL_TEXT)
	_label(Vector2(RX(880.0), dy + 166), "TAP TO CONTINUE  (%d / %d)" % [dialog_idx + 1, dialog_lines.size()], 14, COL_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 340)
	buttons.append({"id": "dialog_next", "rect": Rect2(0, 0, VW, VH), "enabled": true})

func _wrap_text(text: String, rect: Rect2, size: int, col: Color) -> void:
	var font := ui_font()
	var words := text.split(" ")
	var line := ""
	var y := rect.position.y + 20
	for w in words:
		var test := line + w + " "
		if font.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > rect.size.x:
			root.draw_string(font, Vector2(rect.position.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
			line = w + " "
			y += size + 6
		else:
			line = test
	root.draw_string(font, Vector2(rect.position.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw_results() -> void:
	var oy := (1.0 - _t()) * 110.0
	var ry := BX(430.0)
	var won := bool(results_data.get("won", true))
	root.draw_rect(Rect2(0, ry + oy, VW, VH - ry - oy + 110.0), Color(0.028, 0.032, 0.042, 0.95))
	root.draw_rect(Rect2(0, ry + oy, VW, 3), COL_GOOD if won else COL_BAD)
	_label_sh(Vector2(60, ry + 48 + oy), "MISSION COMPLETE" if won else "MISSION FAILED", 34, COL_GOOD if won else COL_BAD)
	var y := ry + 98.0
	var lines: Array = results_data.get("lines", [])
	for i in range(int(min(lines.size(), 6))):
		_label(Vector2(60, y + oy), String(lines[i][0]), 18, lines[i][1])
		y += 30
	var extra: String = String(results_data.get("extra", ""))
	if extra != "":
		_wrap_text(extra, Rect2(RX(620.0), ry + 98 + oy, 340, 150), 15, COL_DIM)
	_btn("results_close", Rect2(RX(990.0), ry + 190 + oy, 250, 52), "CONTINUE", true, COL_ACCENT)
	if results_data.get("can_retry", false):
		_btn("results_retry", Rect2(RX(990.0), ry + 132 + oy, 250, 46), "RETRY MISSION", true, COL_ACCENT2)

func _draw_hud() -> void:
	var font := ui_font()
	var speed: float = hud["speed"]
	var speed_frac: float = clampf(speed / maxf(float(hud["top"]), 1.0), 0.0, 1.0)
	var cx := RX(1160.0)
	var cy := 228.0
	root.draw_circle(Vector2(cx, cy), 78, Color(0.03, 0.032, 0.04, 0.75))
	root.draw_arc(Vector2(cx, cy), 70, PI * 0.75, PI * 2.25, 40, Color(0.28, 0.3, 0.33), 8)
	root.draw_arc(Vector2(cx, cy), 70, PI * 0.75, PI * 0.75 + PI * 1.5 * speed_frac, 40, COL_ACCENT if speed_frac < 0.85 else COL_BAD, 8)
	var needle_ang := PI * 0.75 + PI * 1.5 * speed_frac
	root.draw_line(Vector2(cx, cy), Vector2(cx + cos(needle_ang) * 58, cy + sin(needle_ang) * 58), COL_TEXT, 4)
	root.draw_circle(Vector2(cx, cy), 6, COL_ACCENT)
	_label(Vector2(cx - 50, cy + 44), "%d" % int(speed * 3.6), 26, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 100)
	_label(Vector2(cx - 50, cy + 62), "KM/H   GEAR %d" % int(hud["gear"]), 13, COL_DIM, HORIZONTAL_ALIGNMENT_CENTER, 100)
	if float(hud["nitro_max"]) > 0.0:
		_bar(Rect2(cx - 60, cy + 92, 120, 10), float(hud["nitro"]) / maxf(float(hud["nitro_max"]), 0.01), COL_ACCENT2)
	_bar(Rect2(cx - 60, cy + 106, 120, 8), 1.0 - float(hud["damage"]), COL_GOOD if float(hud["damage"]) < 0.5 else COL_BAD)
	for i in range(5):
		var star_col: Color = COL_BAD if i < int(hud["wanted"]) else Color(0.22, 0.24, 0.27)
		_draw_star(Vector2(RX(1150.0), 30 + i * 26), star_col, i < int(hud["wanted"]))
	_panel(Rect2(14, 14, 250, 92))
	_label(Vector2(28, 44), "$%d" % int(hud["money"]), 26, COL_GOOD)
	_label(Vector2(28, 70), "LVL %d  |  %02d:%02d" % [int(hud["level"]), int(hud["clock"]) % 24, int(fmod(hud["clock"], 1.0) * 60)], 17, COL_GOLD)
	_bar(Rect2(28, 78, 220, 8), float(hud["xp_into"]) / maxf(float(hud["xp_need"]), 1.0), COL_GOLD)
	_label(Vector2(28, 130), String(hud["car_name"]), 15, COL_ACCENT2)
	if String(hud["radio"]) != "":
		_label(Vector2(RX(960.0), 8), "FM 101.3  " + String(hud["radio"]), 13, COL_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	var mm_center := Vector2(120, 240.0)
	var mm_radius := 88.0
	root.draw_circle(mm_center, mm_radius + 4, Color(0.03, 0.032, 0.04, 0.8))
	var ppos: Vector2 = hud["player_pos"]
	var rot: float = -float(hud["player_yaw"]) if bool(Settings.opts.get("minimap_rotate", true)) else 0.0
	var cs := cos(rot)
	var sn := sin(rot)
	for seg in game.game_world.minimap_segments:
		var a2: Vector2 = (Vector2(seg[0].x, seg[0].y) - ppos) * 0.14
		var b2: Vector2 = (Vector2(seg[1].x, seg[1].y) - ppos) * 0.14
		if a2.length() > mm_radius * 1.5 and b2.length() > mm_radius * 1.5:
			continue
		var ar := Vector2(a2.x * cs - a2.y * sn, a2.x * sn + a2.y * cs)
		var br := Vector2(b2.x * cs - b2.y * sn, b2.x * sn + b2.y * cs)
		var col2 := Color(0.52, 0.56, 0.62)
		if int(seg[2]) == 1:
			col2 = Color(0.55, 0.46, 0.32)
		elif int(seg[2]) == 2:
			col2 = COL_ACCENT
		root.draw_line(mm_center + ar, mm_center + br, col2, 3)
	for b in hud["blips"]:
		var bp: Vector2 = (Vector2(b["pos"].x, b["pos"].y) - ppos) * 0.14
		if bp.length() > mm_radius:
			bp = bp.normalized() * mm_radius
		if bool(Settings.opts.get("minimap_rotate", true)):
			bp = Vector2(bp.x * cs - bp.y * sn, bp.x * sn + bp.y * cs)
		root.draw_circle(mm_center + bp, 5, b["color"])
	var pdir := Vector2(sin(float(hud["player_yaw"])), -cos(float(hud["player_yaw"])))
	if bool(Settings.opts.get("minimap_rotate", true)):
		pdir = Vector2(pdir.x * cs - pdir.y * sn, pdir.x * sn + pdir.y * cs)
	root.draw_line(mm_center, mm_center + pdir * 14, COL_GOOD, 4)
	if String(hud["mission_title"]) != "":
		_panel(Rect2(CX(390.0), 14, 500, 84))
		_label(Vector2(CX(640.0), 44), String(hud["mission_title"]), 20, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, 460)
		_label(Vector2(CX(640.0), 70), String(hud["mission_obj"]), 17, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 460)
		if float(hud["mission_time"]) >= 0.0:
			var tcol: Color = COL_TEXT if float(hud["mission_time"]) > 10.0 else COL_BAD
			_label(Vector2(CX(640.0), 92), "TIME: %d" % int(ceilf(float(hud["mission_time"]))), 17, tcol, HORIZONTAL_ALIGNMENT_CENTER, 460)
	if bool(hud["drift_active"]):
		_label_sh(Vector2(CX(640.0), 200), "DRIFT  %d" % int(float(hud["drift_score"])), 30, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, 400)
	if float(hud["air_time"]) > 0.5:
		_label_sh(Vector2(CX(640.0), 240), "AIR  %.1fs" % float(hud["air_time"]), 26, COL_ACCENT2, HORIZONTAL_ALIGNMENT_CENTER, 400)
	if String(hud["stunt_text"]) != "":
		var sa: float = clampf(float(hud["stunt_time"]), 0.0, 1.0)
		_label_sh(Vector2(CX(640.0), 300), String(hud["stunt_text"]), 26, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, sa), HORIZONTAL_ALIGNMENT_CENTER, 500)
	if int(hud["wanted"]) > 0:
		_label(Vector2(CX(640.0), BX(560.0)), "WANTED - LOSE THE COPS", 18 + int(hud["wanted"]) * 2, Color(0.85, 0.3, 0.25, 0.7 + 0.3 * sin(time_acc * 6.0)), HORIZONTAL_ALIGNMENT_CENTER, 500)
	_label(Vector2(RX(1140.0), 14), "ESC: PAUSE", 13, COL_DIM)
	if bool(hud["touch"]):
		_draw_touch_controls()

func _draw_star(center: Vector2, col: Color, filled: bool) -> void:
	var pts := PackedVector2Array()
	for i in range(10):
		var ang := -PI * 0.5 + float(i) * PI * 0.2
		var r := 11.0 if i % 2 == 0 else 5.0
		pts.append(center + Vector2(cos(ang) * r, sin(ang) * r))
	if filled:
		root.draw_colored_polygon(pts, col)
	else:
		root.draw_polyline(pts + PackedVector2Array([pts[0]]), col, 1.5)

func _draw_touch_controls() -> void:
	var layouts := [
		Rect2(40, BX(500.0), 110, 110),
		Rect2(170, BX(500.0), 110, 110),
		Rect2(RX(1050.0), BX(500.0), 110, 110),
		Rect2(RX(920.0), BX(560.0), 110, 110),
		Rect2(RX(1050.0), BX(620.0), 110, 80),
		Rect2(RX(920.0), BX(430.0), 110, 110),
	]
	_touch_btn("t_left", layouts[0], "<", touch_state["steer"] < -0.1)
	_touch_btn("t_right", layouts[1], ">", touch_state["steer"] > 0.1)
	_touch_btn("t_gas", layouts[2], "GAS", touch_state["throttle"] > 0.1)
	_touch_btn("t_brake", layouts[3], "BRAKE", touch_state["brake"] > 0.1)
	_touch_btn("t_nitro", layouts[4], "NITRO", touch_state["nitro"])
	_touch_btn("t_hand", layouts[5], "DRIFT", touch_state["handbrake"])
	_btn("pause_btn", Rect2(RX(1180.0), 14, 86, 36), "II", true, COL_DIM)

func _touch_btn(id: String, rect: Rect2, label: String, active: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.18) if active else Color(0.05, 0.055, 0.07, 0.5)
	sb.set_corner_radius_all(10)
	sb.border_width_bottom = 3
	sb.border_color = COL_ACCENT if active else Color(0.45, 0.47, 0.5, 0.5)
	root.draw_style_box(sb, rect)
	_label(rect.position + Vector2(0, rect.size.y * 0.5 + 7), label, 20, COL_TEXT if active else COL_DIM, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	buttons.append({"id": id, "rect": rect, "enabled": true})

func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_pos = event.position
		if active_slider != "":
			_drag_slider(mouse_pos)
		root.queue_redraw()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				mouse_pos = event.position
				pressed_id = _hit_test(mouse_pos)
				if pressed_id.begins_with("t_"):
					held_btns[-1] = pressed_id
					_sync_touch()
				elif pressed_id == "":
					var sid := _slider_hit(mouse_pos)
					if sid != "":
						active_slider = sid
						_drag_slider(mouse_pos)
				else:
					_on_button(pressed_id)
			else:
				if active_slider != "":
					active_slider = ""
					Settings.save_settings()
					if game != null:
						game.apply_settings()
				elif held_btns.has(-1):
					held_btns.erase(-1)
					_sync_touch()
				pressed_id = ""
			root.queue_redraw()
	elif event is InputEventScreenTouch:
		mouse_pos = event.position
		if event.pressed:
			var id := _hit_test(mouse_pos)
			if id.begins_with("t_"):
				held_btns[event.index] = id
				_sync_touch()
			else:
				_on_button(id)
		else:
			if held_btns.has(event.index):
				held_btns.erase(event.index)
				_sync_touch()
		root.queue_redraw()
	elif event is InputEventScreenDrag:
		mouse_pos = event.position
		if active_slider != "":
			_drag_slider(mouse_pos)

func _hit_test(p: Vector2) -> String:
	for i in range(buttons.size() - 1, -1, -1):
		var b: Dictionary = buttons[i]
		if b["enabled"] and (b["rect"] as Rect2).has_point(p):
			return String(b["id"])
	return ""

func _slider_hit(p: Vector2) -> String:
	for s in sliders:
		var r: Rect2 = (s["rect"] as Rect2).grow(16)
		if r.has_point(p):
			return String(s["id"])
	return ""

func _drag_slider(p: Vector2) -> void:
	for s in sliders:
		if String(s["id"]) != active_slider:
			continue
		var r: Rect2 = s["rect"]
		var frac := clampf((p.x - r.position.x) / r.size.x, 0.0, 1.0)
		var mn: float = s["min"]
		var mx: float = s["max"]
		if mx <= 1.0 and mn == 0.0:
			Settings.opts[active_slider] = frac
		else:
			Settings.opts[active_slider] = lerpf(mn, mx, frac)
		root.queue_redraw()

func _on_button(id: String) -> void:
	if id == "" or id.begins_with("t_"):
		return
	Audio.ui_click()
	if id.begins_with("mission_"):
		var parts := id.split("_", false, 2)
		var kind := parts[1]
		var mid := parts[2]
		if kind == "story":
			mission_selected.emit("story_%d" % int(Settings.save_data["story_chapter"]), "story")
		else:
			mission_selected.emit(mid, kind)
		return
	if id.begins_with("tab_"):
		mission_tab = id.substr(4)
		root.queue_redraw()
		return
	if id.begins_with("gtab_"):
		garage_tab = id.substr(5)
		root.queue_redraw()
		return
	if id.begins_with("car_sel_"):
		garage_car_idx = int(id.substr(8))
		garage_tab = "CARS"
		root.queue_redraw()
		return
	if id.begins_with("gfx_dd_"):
		Settings.opts["graphics_draw_distance"] = int(id.substr(7))
		Settings.save_settings()
		if game:
			game.apply_settings()
		root.queue_redraw()
		return
	if id.begins_with("gfx_tr_"):
		Settings.opts["graphics_traffic"] = int(id.substr(7))
		Settings.save_settings()
		if game:
			game.apply_settings()
		root.queue_redraw()
		return
	if id.begins_with("gfx_fps_"):
		var caps := [30, 60, 90, 0]
		Settings.opts["graphics_fps_cap"] = caps[int(id.substr(8))]
		Settings.save_settings()
		if game:
			game.apply_settings()
		root.queue_redraw()
		return
	if id.begins_with("ctrl_"):
		Settings.opts["control_mode"] = int(id.substr(5))
		Settings.save_settings()
		root.queue_redraw()
		return
	if id.begins_with("tune_"):
		if game:
			game.buy_upgrade(id.substr(5))
		root.queue_redraw()
		return
	if id.begins_with("spoiler_"):
		if game:
			game.buy_appearance("spoiler", int(id.substr(8)))
		root.queue_redraw()
		return
	if id.begins_with("uglow_"):
		if game:
			game.buy_appearance("underglow", int(id.substr(6)))
		root.queue_redraw()
		return
	if id.begins_with("tint_"):
		if game:
			game.buy_appearance("tint", int(id.substr(5)))
		root.queue_redraw()
		return
	if id.begins_with("paint_"):
		if game:
			game.buy_appearance("paint", int(id.substr(6)))
		root.queue_redraw()
		return
	if id.begins_with("rims_"):
		if game:
			game.buy_appearance("rims", int(id.substr(5)))
		root.queue_redraw()
		return
	if id.begins_with("ft_"):
		var d_id := id.substr(3)
		if Settings.is_district_unlocked(d_id):
			var d: Dictionary = Data.DISTRICTS[d_id]
			fast_travel_requested.emit(d["pos"])
		return
	match id:
		"drive":
			drive_pressed.emit()
		"missions":
			open("missions")
		"garage":
			garage_tab = "CARS"
			open("garage")
		"settings":
			open("settings")
		"map":
			open("map")
		"quit":
			quit_requested.emit()
		"back":
			back()
		"resume":
			resume_requested.emit()
		"p_map":
			open("map")
		"p_settings":
			open("settings")
		"p_repair":
			if game:
				game.repair_player()
			root.queue_redraw()
		"p_quit":
			quit_requested.emit()
		"car_buy":
			if game:
				game.buy_car(garage_car_idx)
			root.queue_redraw()
		"car_drive":
			if game:
				game.select_car(garage_car_idx)
			root.queue_redraw()
		"dialog_next":
			dialog_idx += 1
			if dialog_idx >= dialog_lines.size():
				var done := dialog_on_done
				dialog_lines = []
				if done != "":
					dialog_finished.emit()
				else:
					open("game")
			root.queue_redraw()
		"results_close":
			results_closed.emit()
		"results_retry":
			restart_mission.emit()
		"gfx_effects":
			Settings.opts["graphics_effects"] = not bool(Settings.opts["graphics_effects"])
			Settings.save_settings()
			if game:
				game.apply_settings()
			root.queue_redraw()
		"gfx_shadows":
			Settings.opts["graphics_shadows"] = not bool(Settings.opts["graphics_shadows"])
			Settings.save_settings()
			if game:
				game.apply_settings()
			root.queue_redraw()
		"radio_toggle":
			Settings.opts["radio"] = 0 if bool(int(Settings.opts.get("radio", 1))) else 1
			Settings.save_settings()
			Audio.set_radio(bool(int(Settings.opts["radio"])))
			Audio.reload_volumes()
			root.queue_redraw()
		"minimap_rotate":
			Settings.opts["minimap_rotate"] = not bool(Settings.opts["minimap_rotate"])
			Settings.save_settings()
			root.queue_redraw()
		"show_fps":
			Settings.opts["show_fps"] = not bool(Settings.opts["show_fps"])
			Settings.save_settings()
			root.queue_redraw()
		"settings_reset":
			Settings.reset_progress()
			toast("SAVE DATA RESET", COL_BAD)
			root.queue_redraw()
		"pause_btn":
			if game:
				game.toggle_pause()
