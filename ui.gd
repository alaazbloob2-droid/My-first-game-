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

var hud := {
	"speed": 0.0, "top": 120.0, "gear": 1, "rpm": 0.0, "nitro": 0.0, "nitro_max": 1.0,
	"damage": 0.0, "wanted": 0, "money": 0, "level": 1, "xp_into": 0, "xp_need": 500,
	"clock": 12.0, "mission_title": "", "mission_obj": "", "mission_time": -1.0,
	"blips": [], "player_pos": Vector2.ZERO, "player_yaw": 0.0, "drift_score": 0,
	"drift_active": false, "car_name": "", "touch": false, "tilt": false,
	"air_time": 0.0, "stunt_text": "", "stunt_time": 0.0, "night": 0.0,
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

const COL_BG_DEEP := Color(0.05, 0.02, 0.12)
const COL_BG_MID := Color(0.25, 0.05, 0.3)
const COL_SUN := Color(1.0, 0.4, 0.25)
const COL_ACCENT := Color(1.0, 0.45, 0.6)
const COL_ACCENT2 := Color(0.3, 0.9, 1.0)
const COL_TEXT := Color(0.95, 0.95, 1.0)
const COL_DIM := Color(0.65, 0.65, 0.75)
const COL_BTN := Color(0.12, 0.1, 0.25, 0.85)
const COL_BTN_HOVER := Color(0.25, 0.18, 0.45, 0.95)
const COL_BTN_DISABLED := Color(0.1, 0.1, 0.14, 0.6)
const COL_PANEL := Color(0.06, 0.05, 0.14, 0.92)
const COL_GOOD := Color(0.4, 1.0, 0.5)
const COL_BAD := Color(1.0, 0.35, 0.35)
const COL_GOLD := Color(1.0, 0.8, 0.25)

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
	if mode == "garage":
		preview_yaw += delta * 0.5
	root.queue_redraw()

func ui_font() -> Font:
	return ThemeDB.fallback_font

func _s(v: float) -> float:
	return v

func _btn(id: String, rect: Rect2, label: String, enabled: bool = true, accent: Color = COL_ACCENT, checked: bool = false) -> void:
	var hovered := rect.has_point(mouse_pos) and enabled
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_BTN_HOVER if hovered else COL_BTN
	if not enabled:
		sb.bg_color = COL_BTN_DISABLED
	sb.set_corner_radius_all(10)
	sb.border_width_bottom = 3
	sb.border_color = accent if (enabled and not checked) else (COL_GOOD if checked else Color(0.3, 0.3, 0.4))
	root.draw_style_box(sb, rect)
	var col := COL_TEXT if enabled else COL_DIM
	root.draw_string(ui_font(), Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5 + 7), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 20, col)
	buttons.append({"id": id, "rect": rect, "enabled": enabled})

func _label(pos: Vector2, text: String, size: int, col: Color = COL_TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = 0.0) -> void:
	root.draw_string(ui_font(), pos, text, align, width, size, col)

func _panel(rect: Rect2, col: Color = COL_PANEL) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(12)
	root.draw_style_box(sb, rect)

func _bar(rect: Rect2, frac: float, col: Color, bg: Color = Color(0.1, 0.1, 0.2, 0.8)) -> void:
	root.draw_rect(rect, bg)
	var inner := Rect2(rect.position + Vector2(2, 2), Vector2((rect.size.x - 4.0) * clampf(frac, 0.0, 1.0), rect.size.y - 4.0))
	root.draw_rect(inner, col)

func _menu_background() -> void:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([COL_BG_DEEP, Color(0.3, 0.05, 0.25), Color(0.55, 0.12, 0.3), Color(0.9, 0.3, 0.2)])
	grad.offsets = PackedFloat32Array([0.0, 0.55, 0.8, 1.0])
	var strip := 720.0 / 64.0
	for i in range(64):
		var y := strip * i
		root.draw_rect(Rect2(0, y, 1280, strip + 1), grad.sample(float(i) / 63.0))
	var sun_y := 430.0
	root.draw_circle(Vector2(640, sun_y), 150, COL_SUN)
	root.draw_rect(Rect2(640 - 160, sun_y, 320, 720 - sun_y), COL_BG_MID.darkened(0.1), false)
	for i in range(7):
		var sw := 14.0 + i * 4
		var sy := sun_y + 30 + i * 26
		root.draw_rect(Rect2(640 - 150 + i * 10, sy, 300 - i * 20, 8), COL_BG_DEEP)
	for i in range(22):
		var bw := rng_ui(40, 90, i)
		var bh := rng_ui(60, 200, i + 50)
		var bx := i * 60 + rng_ui(0, 20, i + 99)
		var by := 720.0 - 120.0 - bh
		root.draw_rect(Rect2(bx, by, bw, bh), Color(0.08, 0.04, 0.16))
	for w in range(4):
		var wy := 600.0 + w * 30.0
		root.draw_line(Vector2(0, wy), Vector2(1280, wy), Color(0.9, 0.3, 0.5, 0.25 - w * 0.04), 2)
	var sun_col := Color(1.0, 0.35, 0.5, 0.35)
	root.draw_line(Vector2(640, sun_y + 150), Vector2(640 - 500, 720), sun_col, 2)
	root.draw_line(Vector2(640, sun_y + 150), Vector2(640 + 500, 720), sun_col, 2)
	for i in range(2):
		_draw_palm(Vector2(180 + i * 950, 600), 1.0 - i * 0.3)

func rng_ui(a: int, b: int, seed_v: int) -> int:
	var x := sin(seed_v * 127.1) * 43758.5453
	return a + int(fmod(absf(x), 1.0) * float(b - a))

func _draw_palm(base: Vector2, scale_f: float) -> void:
	var col := Color(0.05, 0.02, 0.1)
	var trunk := PackedVector2Array()
	var top := base + Vector2(20 * scale_f, -160 * scale_f)
	for i in range(6):
		var t := float(i) / 5.0
		trunk.append(base + Vector2(20 * scale_f * t * t, -160 * scale_f * t))
	root.draw_polyline(trunk, col, 8 * scale_f)
	for a in range(7):
		var ang := -PI * 0.9 + a * PI * 0.3
		var leaf := PackedVector2Array()
		var tip := top + Vector2(cos(ang) * 70 * scale_f, sin(ang) * 40 * scale_f + 20 * scale_f)
		var mid := top + Vector2(cos(ang) * 38 * scale_f, sin(ang) * 26 * scale_f - 14 * scale_f)
		leaf.append(top)
		leaf.append(mid)
		leaf.append(tip)
		root.draw_polyline(leaf, col, 5 * scale_f)

func _draw_ui() -> void:
	buttons.clear()
	sliders.clear()
	var font := ui_font()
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
	for t in toasts:
		var alpha: float = clampf(3.5 - float(t["t"]), 0.0, 1.0)
		var col: Color = t["color"]
		col.a = alpha
		_label(Vector2(640 - 300, 560 + 40.0 * toasts.find(t)), String(t["text"]), 22, col, HORIZONTAL_ALIGNMENT_CENTER, 600)
	if Settings.opts.get("show_fps", false):
		_label(Vector2(10, 712), "%d FPS" % int(fps_smooth), 16, COL_DIM)

func _draw_main_menu() -> void:
	_menu_background()
	_panel(Rect2(880, 90, 340, 540))
	_label(Vector2(900, 140), "SUNSET CITY", 40, COL_ACCENT)
	_label(Vector2(900, 175), "OPEN WORLD RACING", 16, COL_DIM)
	var sd: Dictionary = Settings.save_data
	_label(Vector2(900, 230), "$%d" % Settings.money(), 30, COL_GOOD)
	_label(Vector2(900, 262), "LEVEL %d" % Settings.xp_level, 22, COL_GOLD)
	_bar(Rect2(900, 275, 300, 12), float(Settings.xp_into_level) / float(Settings.xp_needed), COL_GOLD)
	_label(Vector2(900, 312), "STORY: CHAPTER %d / 12" % (int(sd["story_chapter"]) + (0 if int(sd["story_chapter"]) >= 12 else 1)), 16, COL_DIM)
	var car_name := Data.get_car(Settings.current_car_id())["name"]
	_label(Vector2(900, 340), "CAR: " + String(car_name), 16, COL_ACCENT2)
	_label(Vector2(900, 364), "TOP SPEED RECORD: %d KM/H" % int(Settings.get_record("top_speed") * 3.6), 16, COL_DIM)
	_btn("drive", Rect2(900, 400, 300, 64), "DRIVE", true, COL_ACCENT)
	_btn("missions", Rect2(900, 474, 145, 54), "MISSIONS", true, COL_ACCENT2)
	_btn("garage", Rect2(1055, 474, 145, 54), "GARAGE", true, COL_ACCENT2)
	_btn("map", Rect2(900, 538, 145, 54), "MAP", true, COL_ACCENT2)
	_btn("settings", Rect2(1055, 538, 145, 54), "SETTINGS", true, COL_ACCENT2)
	_btn("quit", Rect2(900, 602, 300, 40), "QUIT GAME", true, COL_DIM)
	_label(Vector2(60, 690), "TAP DRIVE TO HIT THE ROAD", 18, Color(1, 1, 1, 0.8))

func _mission_row(id: String, kind: String, name: String, info: String, locked: bool, done: bool, y: float, col: Color) -> void:
	var rect := Rect2(60, y, 700, 64)
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PANEL if not locked else Color(0.05, 0.05, 0.08, 0.7)
	sb.set_corner_radius_all(10)
	sb.border_width_left = 6
	sb.border_color = col
	root.draw_style_box(sb, rect)
	_label(Vector2(84, y + 28), name, 22, COL_DIM if locked else COL_TEXT)
	_label(Vector2(84, y + 52), info, 15, COL_DIM)
	var status := ""
	if done:
		status = "DONE"
		_label(Vector2(640, y + 38), status, 20, COL_GOOD)
	elif locked:
		status = "LOCKED"
		_label(Vector2(640, y + 38), status, 20, COL_BAD)
	if not locked:
		_btn("mission_%s_%s" % [kind, id], Rect2(560, y + 12, 90, 40), "GO" if not done else "REPLAY", true, col)

func _draw_missions() -> void:
	_menu_background()
	_panel(Rect2(40, 40, 740, 640))
	var tabs := ["STORY", "RACES", "JOBS", "GETAWAYS"]
	for i in range(tabs.size()):
		var tcol: Color = COL_ACCENT if mission_tab == tabs[i] else COL_DIM
		_btn("tab_%s" % tabs[i], Rect2(60 + i * 180, 55, 170, 44), tabs[i], true, tcol, mission_tab == tabs[i])
	var y := 120.0
	var chapter := int(Settings.save_data["story_chapter"])
	if mission_tab == "STORY":
		var ch := Data.story_chapter(chapter)
		if ch.is_empty():
			_label(Vector2(80, 180), "STORY COMPLETE - YOU RUN THIS CITY", 24, COL_GOLD)
		else:
			_label(Vector2(80, 155), String(ch["title"]), 24, COL_GOLD)
			for i in range(int(min(ch["intro"].size(), 3))):
				var line: Array = ch["intro"][i]
				_label(Vector2(80, 190 + i * 24), "%s: %s" % [line[0], line[1]], 16, COL_DIM, HORIZONTAL_ALIGNMENT_LEFT, 660)
			_btn("mission_story_%s" % ch["id"], Rect2(80, 280, 200, 56), "START CHAPTER", true, COL_GOLD)
			_label(Vector2(80, 370), "REWARD: $%d  +  %d XP" % [int(ch["reward"]), int(ch["xp"])], 18, COL_GOOD)
		y = 410
		_label(Vector2(80, y), "COMPLETED CHAPTERS:", 16, COL_DIM)
		y += 30
		for i in range(chapter):
			var done_ch := Data.story_chapter(i)
			if done_ch.is_empty():
				continue
			_label(Vector2(80, y), String(done_ch["title"]), 15, COL_GOOD)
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
			if y > 620:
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
			y += 74
	_btn("back", Rect2(800, 40, 120, 44), "BACK", true, COL_DIM)

func _draw_garage() -> void:
	_menu_background()
	var cars := Data.buyable_cars()
	garage_car_idx = clampi(garage_car_idx, 0, cars.size() - 1)
	var car: Dictionary = cars[garage_car_idx]
	var car_id := String(car["id"])
	var owned := Settings.owns_car(car_id)
	var locked := Settings.xp_level < int(car["lvl"])
	_panel(Rect2(40, 40, 620, 640))
	_panel(Rect2(680, 40, 560, 640))
	var tabs := ["CARS", "TUNE", "PAINT"]
	if not owned:
		tabs = ["CARS"]
	for i in range(tabs.size()):
		_btn("gtab_%s" % tabs[i], Rect2(60 + i * 160, 55, 150, 44), tabs[i], true, COL_ACCENT2 if garage_tab == tabs[i] else COL_DIM, garage_tab == tabs[i])
	if garage_tab == "CARS":
		var y := 120.0
		for i in range(cars.size()):
			if y > 610:
				break
			var c: Dictionary = cars[i]
			var c_locked: bool = Settings.xp_level < int(c["lvl"])
			var is_cur := Settings.current_car_id() == String(c["id"]) and Settings.owns_car(String(c["id"]))
			var sb := StyleBoxFlat.new()
			sb.bg_color = COL_BTN if garage_car_idx != i else COL_BTN_HOVER
			sb.set_corner_radius_all(8)
			sb.border_width_left = 4
			sb.border_color = COL_GOLD if is_cur else (COL_BAD if c_locked else Color(0.3, 0.3, 0.5))
			root.draw_style_box(sb, Rect2(60, y, 580, 52))
			_label(Vector2(76, y + 24), String(c["name"]), 19, COL_DIM if c_locked else COL_TEXT)
			_label(Vector2(76, y + 44), "%s  |  %s" % [String(c["cls"]), "$%d" % int(c["price"]) if int(c["price"]) > 0 else "STARTER"], 14, COL_DIM)
			var right := ""
			if is_cur:
				right = "IN USE"
			elif Settings.owns_car(String(c["id"])):
				right = "OWNED"
			elif c_locked:
				right = "LVL %d" % int(c["lvl"])
			_label(Vector2(480, y + 32), right, 16, COL_GOLD if is_cur else COL_DIM)
			_btn("car_sel_%d" % i, Rect2(560, y + 8, 66, 36), "VIEW", true, COL_ACCENT2)
			y += 58
		var price := int(car["price"])
		if owned:
			if Settings.current_car_id() != car_id:
				_btn("car_drive", Rect2(700, 640, 240, 44), "DRIVE THIS", true, COL_GOOD)
			else:
				_label(Vector2(700, 670), "CURRENT RIDE", 18, COL_GOOD)
		else:
			_btn("car_buy", Rect2(700, 640, 240, 44), "BUY  $%d" % price, Settings.money() >= price and not locked, COL_GOOD)
		var stats := Data.tuned_stats(car_id, Settings.get_owned(car_id) if owned else {"upgrades": {}})
		_label(Vector2(700, 120), String(car["name"]), 30, COL_ACCENT)
		_label(Vector2(700, 150), String(car["cls"]), 18, COL_DIM)
		if locked:
			_label(Vector2(700, 180), "UNLOCKS AT LEVEL %d" % int(car["lvl"]), 18, COL_BAD)
		var bars := [
			["TOP SPEED", float(stats["top"]) / 90.0],
			["ACCELERATION", float(stats["power"]) / 16.0],
			["GRIP", float(stats["grip"]) / 1.1],
			["BRAKES", float(stats["brake"]) / 26.0],
			["TOUGHNESS", float(stats["tough"]) / 1.7],
		]
		for i in range(bars.size()):
			var by := 230.0 + i * 44
			_label(Vector2(700, by + 16), String(bars[i][0]), 16, COL_TEXT)
			_bar(Rect2(700, by + 22, 300, 14), float(bars[i][1]), COL_ACCENT2)
			_label(Vector2(1010, by + 34), "%d%%" % int(clampf(float(bars[i][1]), 0.0, 1.0) * 100), 14, COL_DIM)
		_label(Vector2(700, 480), "NITROUS: %s" % ("LEVEL %d" % (int(stats.get("nitrous", 0))) if int(stats.get("nitrous", 0)) > 0 else "NONE"), 16, COL_ACCENT2)
		_label(Vector2(700, 510), "OWNED CARS: %d / %d" % [Settings.save_data["owned"].size(), cars.size()], 16, COL_DIM)
		_label(Vector2(700, 540), "YOUR MONEY: $%d" % Settings.money(), 20, COL_GOOD)
	elif garage_tab == "TUNE":
		_label(Vector2(700, 120), "PERFORMANCE", 24, COL_ACCENT)
		var od := Settings.get_owned(car_id)
		var cats := ["engine", "turbo", "tires", "suspension", "brakes", "nitrous"]
		for i in range(cats.size()):
			var cat: String = cats[i]
			var lvl := int(od.get("upgrades", {}).get(cat, 0))
			var max_lvl := int(Data.UPGRADES[cat]["levels"])
			var cost := Data.upgrade_cost(cat, lvl)
			var can := lvl < max_lvl and Settings.money() >= cost
			var uy := 150.0 + i * 62
			_label(Vector2(700, uy + 14), String(Data.UPGRADES[cat]["name"]), 18, COL_TEXT)
			_label(Vector2(700, uy + 34), String(Data.UPGRADES[cat]["desc"]), 13, COL_DIM)
			for p in range(max_lvl):
				var pip := Rect2(960 + p * 26, uy + 2, 20, 14)
				root.draw_rect(pip, COL_ACCENT2 if p < lvl else Color(0.15, 0.15, 0.25))
			if lvl < max_lvl:
				_btn("tune_%s" % cat, Rect2(1060, uy - 4, 150, 40), "UPGRADE $%d" % cost, can, COL_GOOD)
			else:
				_label(Vector2(1060, uy + 22), "MAXED", 16, COL_GOOD)
		_label(Vector2(700, 560), "APPEARANCE", 24, COL_ACCENT)
		_btn("gtab_spoiler", Rect2(700, 580, 250, 44), "SPOILERS & LIGHTS", true, COL_ACCENT2)
		_btn("gtab_paint", Rect2(970, 580, 250, 44), "PAINT SHOP", true, COL_ACCENT)
	elif garage_tab == "SPOILER":
		_label(Vector2(700, 120), "SPOILERS", 24, COL_ACCENT)
		var od2 := Settings.get_owned(car_id)
		for i in range(Data.SPOILERS.size()):
			var sp: Dictionary = Data.SPOILERS[i]
			var cur := int(od2.get("spoiler", -1)) == i
			_btn("spoiler_%d" % i, Rect2(700, 150 + i * 54, 250, 44), String(sp["name"]) + ("  [$%d]" % int(sp["price"]) if int(sp["price"]) > 0 else ""), true, COL_GOOD if cur else COL_ACCENT2, cur)
		_label(Vector2(990, 140), "UNDERGLOW", 24, COL_ACCENT)
		for i in range(Data.UNDERGLOW.size()):
			var ug: Dictionary = Data.UNDERGLOW[i]
			var cur2 := int(od2.get("underglow", -1)) == i
			var rect := Rect2(990, 150 + i * 54, 250, 44)
			_btn("uglow_%d" % i, rect, String(ug["name"]) + ("  [$%d]" % int(ug["price"]) if int(ug["price"]) > 0 else ""), true, COL_GOOD if cur2 else COL_ACCENT2, cur2)
			if i > 0:
				root.draw_rect(Rect2(rect.position + Vector2(4, 4), Vector2(30, 36)), ug["color"])
		_label(Vector2(700, 500), "WINDOW TINT", 24, COL_ACCENT)
		for i in range(4):
			var cur3 := int(od2.get("tint", 0)) == i
			_btn("tint_%d" % i, Rect2(700 + i * 130, 520, 120, 44), ["NONE", "LIGHT", "DARK", "LIMO"][i], true, COL_GOOD if cur3 else COL_ACCENT2, cur3)
		_btn("gtab_TUNE", Rect2(700, 600, 520, 44), "BACK TO TUNE", true, COL_DIM)
	elif garage_tab == "PAINT":
		_label(Vector2(700, 120), "PAINT SHOP", 24, COL_ACCENT)
		var od3 := Settings.get_owned(car_id)
		for i in range(Data.PAINTS.size()):
			var p: Dictionary = Data.PAINTS[i]
			var cur4 := int(od3.get("paint", -1)) == i
			var col4: Color = Color(0.7, 0.75, 0.8) if i == 0 else p["color"]
			var rect2 := Rect2(700 + (i % 4) * 130, 150 + int(i / 4) * 90, 120, 76)
			_btn("paint_%d" % i, rect2, "$%d" % int(p["price"]), true, COL_GOOD if cur4 else COL_ACCENT2, cur4)
			root.draw_rect(Rect2(rect2.position + Vector2(4, 4), Vector2(112, 36)), col4)
			_label(Vector2(rect2.position.x + 8, rect2.position.y + 62), String(p["name"]), 11, COL_DIM)
		_label(Vector2(700, 480), "RIMS", 24, COL_ACCENT)
		for i in range(Data.RIMS.size()):
			var r: Dictionary = Data.RIMS[i]
			var cur5 := int(od3.get("rims", 0)) == i
			var rect3 := Rect2(700 + i * 105, 500, 96, 64)
			_btn("rims_%d" % i, rect3, "$%d" % int(r["price"]), true, COL_GOOD if cur5 else COL_ACCENT2, cur5)
			root.draw_circle(rect3.position + Vector2(48, 24), 16, r["color"])
	_btn("back", Rect2(40, 690, 120, 26), "BACK", true, COL_DIM)
	if game != null and game.game_world != null and game.preview_car_visual != null:
		_draw_car_preview(Rect2(700, 180, 500, 300))

func _draw_car_preview(rect: Rect2) -> void:
	var center := rect.position + rect.size * 0.5
	var frame := Color(1.0, 0.3, 0.5, 0.5)
	root.draw_rect(rect, frame, false, 2)
	root.draw_rect(Rect2(center.x - 180, center.y + 90, 360, 4), frame)
	_label(center + Vector2(-40, -rect.size.y * 0.5 + 24), "GARAGE VIEW", 14, COL_DIM)

func _draw_settings() -> void:
	_menu_background()
	_panel(Rect2(240, 40, 800, 640))
	_label(Vector2(280, 90), "SETTINGS", 34, COL_ACCENT)
	var y := 130.0
	_label(Vector2(280, y), "GRAPHICS", 22, COL_ACCENT2)
	y += 30
	_label(Vector2(280, y + 14), "DRAW DISTANCE", 17)
	_btn("gfx_dd_0", Rect2(560, y, 80, 36), "NEAR", Settings.opts["graphics_draw_distance"] == 0, COL_ACCENT2, Settings.opts["graphics_draw_distance"] == 0)
	_btn("gfx_dd_1", Rect2(650, y, 80, 36), "MID", true, COL_ACCENT2, Settings.opts["graphics_draw_distance"] == 1)
	_btn("gfx_dd_2", Rect2(740, y, 80, 36), "FAR", true, COL_ACCENT2, Settings.opts["graphics_draw_distance"] == 2)
	_btn("gfx_dd_3", Rect2(830, y, 80, 36), "ULTRA", true, COL_ACCENT2, Settings.opts["graphics_draw_distance"] == 3)
	y += 46
	_label(Vector2(280, y + 14), "TRAFFIC DENSITY", 17)
	for i in range(4):
		_btn("gfx_tr_%d" % i, Rect2(560 + i * 90, y, 80, 36), ["0", "LOW", "MED", "HIGH"][i], true, COL_ACCENT2, int(Settings.opts["graphics_traffic"]) == i)
	y += 46
	_btn("gfx_effects", Rect2(560, y, 160, 36), "EFFECTS: " + ("ON" if bool(Settings.opts["graphics_effects"]) else "OFF"), true, COL_ACCENT2, bool(Settings.opts["graphics_effects"]))
	_btn("gfx_shadows", Rect2(740, y, 160, 36), "SHADOWS: " + ("ON" if bool(Settings.opts["graphics_shadows"]) else "OFF"), true, COL_ACCENT2, bool(Settings.opts["graphics_shadows"]))
	y += 46
	_label(Vector2(280, y + 14), "FPS CAP", 17)
	for i in range(4):
		var caps := [30, 60, 90, 0]
		_btn("gfx_fps_%d" % i, Rect2(560 + i * 90, y, 80, 36), ["30", "60", "90", "MAX"][i], true, COL_ACCENT2, int(Settings.opts["graphics_fps_cap"]) == caps[i])
	y += 46
	_add_slider("ui_scale", "UI SCALE", 280, y, 0.7, 1.6)
	y += 56
	_label(Vector2(280, y), "AUDIO", 22, COL_ACCENT2)
	y += 30
	_add_slider("audio_master", "MASTER VOLUME", 280, y, 0.0, 1.0)
	y += 56
	_add_slider("audio_engine", "ENGINE VOLUME", 280, y, 0.0, 1.0)
	y += 56
	_add_slider("audio_music", "MUSIC VOLUME", 280, y, 0.0, 1.0)
	y += 56
	_label(Vector2(280, y), "CONTROLS", 22, COL_ACCENT2)
	y += 30
	var cm := int(Settings.opts["control_mode"])
	_btn("ctrl_0", Rect2(560, y, 170, 40), "TOUCH BUTTONS", true, COL_ACCENT2, cm == 0)
	_btn("ctrl_1", Rect2(745, y, 170, 40), "TILT STEERING", true, COL_ACCENT2, cm == 1)
	_btn("ctrl_2", Rect2(930, y, 90, 40), "KEYS", true, COL_ACCENT2, cm == 2)
	y += 52
	if cm == 1:
		_add_slider("tilt_sensitivity", "TILT SENSITIVITY", 280, y, 0.4, 2.5)
		y += 56
	_btn("minimap_rotate", Rect2(560, y, 220, 36), "MINIMAP ROTATES: " + ("ON" if bool(Settings.opts["minimap_rotate"]) else "OFF"), true, COL_ACCENT2, bool(Settings.opts["minimap_rotate"]))
	_btn("show_fps", Rect2(800, y, 120, 36), "FPS: " + ("ON" if bool(Settings.opts["show_fps"]) else "OFF"), true, COL_ACCENT2, bool(Settings.opts["show_fps"]))
	y += 46
	_btn("settings_reset", Rect2(560, y, 220, 40), "RESET SAVE DATA", true, COL_BAD)
	_btn("back", Rect2(280, 620, 140, 40), "BACK", true, COL_DIM)
	_label(Vector2(280, 660), "KEYBOARD: WASD / ARROWS DRIVE, SPACE HANDBRAKE, SHIFT NITRO, ESC PAUSE, M MAP", 14, COL_DIM)

func _add_slider(key: String, label: String, x: float, y: float, mn: float, mx: float) -> void:
	_label(Vector2(x, y + 14), label, 17)
	var track := Rect2(x + 280, y, 340, 24)
	var frac: float = 0.0
	var val = Settings.opts[key]
	if val is int and mx <= 1.0:
		frac = float(val)
	elif val is float:
		frac = (float(val) - mn) / (mx - mn)
	elif val is int:
		frac = (float(val) - mn) / (mx - mn)
	root.draw_rect(track, Color(0.1, 0.1, 0.2))
	root.draw_rect(Rect2(track.position, Vector2(track.size.x * clampf(frac, 0.0, 1.0), track.size.y)), COL_ACCENT)
	root.draw_circle(Vector2(track.position.x + track.size.x * clampf(frac, 0.0, 1.0), track.position.y + 12), 14, COL_TEXT)
	sliders.append({"id": key, "rect": track, "min": mn, "max": mx})

func _draw_paused() -> void:
	root.draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
	_panel(Rect2(440, 120, 400, 480))
	_label(Vector2(440, 180), "PAUSED", 40, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, 400)
	_btn("resume", Rect2(470, 230, 340, 56), "RESUME", true, COL_GOOD)
	_btn("p_map", Rect2(470, 296, 340, 56), "MAP / FAST TRAVEL", true, COL_ACCENT2)
	_btn("p_settings", Rect2(470, 362, 340, 56), "SETTINGS", true, COL_ACCENT2)
	_btn("p_repair", Rect2(470, 428, 340, 56), "REPAIR CAR ($%d)" % int(200 + game.player.damage * 800 if game != null and game.player != null else 200), true, COL_GOLD)
	_btn("p_quit", Rect2(470, 494, 340, 56), "QUIT TO MENU", true, COL_BAD)

func _draw_map() -> void:
	root.draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.03, 0.08, 0.97))
	_label(Vector2(640, 40), "SUNSET CITY", 28, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, 400)
	var map_rect := Rect2(90, 70, 1100, 600)
	var scale_f := minf(map_rect.size.x, map_rect.size.y) / 2500.0
	var to_map := func(wp: Vector2) -> Vector2:
		return map_rect.position + map_rect.size * 0.5 + wp * scale_f
	for seg in game.game_world.minimap_segments:
		var a: Vector2 = to_map.call(seg[0])
		var b: Vector2 = to_map.call(seg[1])
		var col := Color(0.5, 0.55, 0.65)
		if int(seg[2]) == 1:
			col = Color(0.55, 0.45, 0.3)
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
	_btn("back", Rect2(90, 690, 120, 26), "BACK", true, COL_DIM)
	_label(Vector2(230, 700), "TAP A DISTRICT TO FAST TRAVEL (COSTS NOTHING, BLOCKED DURING MISSIONS)", 14, COL_DIM)

func _draw_dialog() -> void:
	_menu_background()
	var line: Array = dialog_lines[dialog_idx] if dialog_idx < dialog_lines.size() else ["", ""]
	_panel(Rect2(140, 480, 1000, 180))
	_label(Vector2(180, 530), String(line[0]), 26, COL_GOLD)
	_wrap_text(String(line[1]), Rect2(180, 550, 920, 90), 20, COL_TEXT)
	_label(Vector2(640, 700), "TAP TO CONTINUE  (%d / %d)" % [dialog_idx + 1, dialog_lines.size()], 16, COL_DIM, HORIZONTAL_ALIGNMENT_CENTER, 400)
	buttons.append({"id": "dialog_next", "rect": Rect2(0, 0, 1280, 720), "enabled": true})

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
	_menu_background()
	var won := bool(results_data.get("won", true))
	_panel(Rect2(290, 100, 700, 480))
	_label(Vector2(290, 170), "MISSION COMPLETE" if won else "MISSION FAILED", 40, COL_GOOD if won else COL_BAD, HORIZONTAL_ALIGNMENT_CENTER, 700)
	var y := 230.0
	for line in results_data.get("lines", []):
		_label(Vector2(340, y), String(line[0]), 22, line[1])
		y += 40
	var extra: String = String(results_data.get("extra", ""))
	if extra != "":
		_wrap_text(extra, Rect2(340, y, 620, 120), 18, COL_DIM)
	_btn("results_close", Rect2(490, 500, 300, 60), "CONTINUE", true, COL_ACCENT)
	if results_data.get("can_retry", false):
		_btn("results_retry", Rect2(490, 570, 300, 50), "RETRY MISSION", true, COL_ACCENT2)

func _draw_hud() -> void:
	var font := ui_font()
	var speed: float = hud["speed"]
	var speed_frac: float = clampf(speed / maxf(float(hud["top"]), 1.0), 0.0, 1.0)
	var cx := 1090.0
	var cy := 590.0
	root.draw_circle(Vector2(cx, cy), 78, Color(0.03, 0.03, 0.08, 0.75))
	root.draw_arc(Vector2(cx, cy), 70, PI * 0.75, PI * 2.25, 40, Color(0.25, 0.25, 0.4), 8)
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
		var star_col: Color = COL_BAD if i < int(hud["wanted"]) else Color(0.2, 0.2, 0.3)
		_draw_star(Vector2(1150 + 0, 30 + i * 26) + Vector2(-i * 0, 0), star_col, i < int(hud["wanted"]))
	_panel(Rect2(14, 14, 250, 92))
	_label(Vector2(28, 44), "$%d" % int(hud["money"]), 26, COL_GOOD)
	_label(Vector2(28, 70), "LVL %d  |  %02d:%02d" % [int(hud["level"]), int(hud["clock"]) % 24, int(fmod(hud["clock"], 1.0) * 60)], 17, COL_GOLD)
	_bar(Rect2(28, 78, 220, 8), float(hud["xp_into"]) / maxf(float(hud["xp_need"]), 1.0), COL_GOLD)
	_label(Vector2(28, 130), String(hud["car_name"]), 15, COL_ACCENT2)
	var mm_center := Vector2(120, 620)
	var mm_radius := 88.0
	root.draw_circle(mm_center, mm_radius + 4, Color(0.03, 0.03, 0.08, 0.8))
	var ppos: Vector2 = hud["player_pos"]
	var rot: float = -float(hud["player_yaw"]) if bool(Settings.opts.get("minimap_rotate", true)) else 0.0
	var cs := cos(rot)
	var sn := sin(rot)
	for seg in game.game_world.minimap_segments:
		var a: Vector2 = (Vector2(seg[0].x, seg[0].y) - ppos) * 0.14
		if a.length() > mm_radius * 1.4:
			continue
		if bool(Settings.opts.get("minimap_rotate", true)):
			a = Vector2(a.x * cs - a.y * sn, a.x * sn + a.y * cs)
		var col := Color(0.55, 0.6, 0.7)
		if int(seg[2]) == 1:
			col = Color(0.55, 0.45, 0.3)
		elif int(seg[2]) == 2:
			col = COL_ACCENT
		root.draw_line(mm_center + a, mm_center + a * 0.999 + (Vector2(seg[1].x, seg[1].y) - Vector2(seg[0].x, seg[0].y)) * 0.14 * Vector2(cs, sn).length() * Vector2(1, 1).normalized() if false else mm_center + a, col, 3)
	if bool(Settings.opts.get("minimap_rotate", true)):
		for seg in game.game_world.minimap_segments:
			var a2: Vector2 = (Vector2(seg[0].x, seg[0].y) - ppos) * 0.14
			var b2: Vector2 = (Vector2(seg[1].x, seg[1].y) - ppos) * 0.14
			if a2.length() > mm_radius * 1.5 and b2.length() > mm_radius * 1.5:
				continue
			var ar := Vector2(a2.x * cs - a2.y * sn, a2.x * sn + a2.y * cs)
			var br := Vector2(b2.x * cs - b2.y * sn, b2.x * sn + b2.y * cs)
			var col2 := Color(0.55, 0.6, 0.7)
			if int(seg[2]) == 1:
				col2 = Color(0.55, 0.45, 0.3)
			elif int(seg[2]) == 2:
				col2 = COL_ACCENT
			root.draw_line(mm_center + ar, mm_center + br, col2, 3)
	else:
		for seg in game.game_world.minimap_segments:
			var a3: Vector2 = (Vector2(seg[0].x, seg[0].y) - ppos) * 0.14
			var b3: Vector2 = (Vector2(seg[1].x, seg[1].y) - ppos) * 0.14
			if a3.length() > mm_radius * 1.5 and b3.length() > mm_radius * 1.5:
				continue
			var col3 := Color(0.55, 0.6, 0.7)
			if int(seg[2]) == 1:
				col3 = Color(0.55, 0.45, 0.3)
			elif int(seg[2]) == 2:
				col3 = COL_ACCENT
			root.draw_line(mm_center + a3, mm_center + b3, col3, 3)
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
		_panel(Rect2(390, 14, 500, 84))
		_label(Vector2(640, 44), String(hud["mission_title"]), 20, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, 460)
		_label(Vector2(640, 70), String(hud["mission_obj"]), 17, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 460)
		if float(hud["mission_time"]) >= 0.0:
			var tcol: Color = COL_TEXT if float(hud["mission_time"]) > 10.0 else COL_BAD
			_label(Vector2(640, 92), "TIME: %d" % int(ceilf(float(hud["mission_time"]))), 17, tcol, HORIZONTAL_ALIGNMENT_CENTER, 460)
	if bool(hud["drift_active"]):
		_label(Vector2(640, 200), "DRIFT  %d" % int(float(hud["drift_score"])), 30, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, 400)
	if float(hud["air_time"]) > 0.5:
		_label(Vector2(640, 240), "AIR  %.1fs" % float(hud["air_time"]), 26, COL_ACCENT2, HORIZONTAL_ALIGNMENT_CENTER, 400)
	if String(hud["stunt_text"]) != "":
		var sa: float = clampf(float(hud["stunt_time"]), 0.0, 1.0)
		_label(Vector2(640, 300), String(hud["stunt_text"]), 26, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, sa), HORIZONTAL_ALIGNMENT_CENTER, 500)
	if int(hud["wanted"]) > 0:
		_label(Vector2(640, 560), "WANTED - LOSE THE COPS", 18 + int(hud["wanted"]) * 2, Color(1, 0.3, 0.3, 0.7 + 0.3 * sin(time_acc * 6.0)), HORIZONTAL_ALIGNMENT_CENTER, 500)
	var buttons_hint := "ESC: PAUSE"
	_label(Vector2(1140, 14), buttons_hint, 13, COL_DIM)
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
		Rect2(40, 500, 110, 110),
		Rect2(170, 500, 110, 110),
		Rect2(1050, 500, 110, 110),
		Rect2(920, 560, 110, 110),
		Rect2(1050, 620, 110, 80),
		Rect2(920, 430, 110, 110),
	]
	_touch_btn("t_left", layouts[0], "<", touch_state["steer"] < -0.1)
	_touch_btn("t_right", layouts[1], ">", touch_state["steer"] > 0.1)
	_touch_btn("t_gas", layouts[2], "GAS", touch_state["throttle"] > 0.1)
	_touch_btn("t_brake", layouts[3], "BRAKE", touch_state["brake"] > 0.1)
	_touch_btn("t_nitro", layouts[4], "NITRO", touch_state["nitro"])
	_touch_btn("t_hand", layouts[5], "DRIFT", touch_state["handbrake"])
	_btn("pause_btn", Rect2(1180, 14, 86, 36), "II", true, COL_DIM)

func _touch_btn(id: String, rect: Rect2, label: String, active: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.9, 0.9, 1.0, 0.22) if active else Color(0.1, 0.1, 0.2, 0.4)
	sb.set_corner_radius_all(16)
	sb.border_width_bottom = 3
	sb.border_color = COL_ACCENT if active else Color(0.4, 0.4, 0.6, 0.6)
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
				if pressed_id == "":
					var sid := _slider_hit(mouse_pos)
					if sid != "":
						active_slider = sid
						_drag_slider(mouse_pos)
			else:
				if active_slider != "":
					active_slider = ""
					Settings.save_settings()
					if game != null:
						game.apply_settings()
				elif pressed_id != "" and pressed_id == _hit_test(mouse_pos):
					_on_button(pressed_id)
				pressed_id = ""
			root.queue_redraw()
	elif event is InputEventScreenTouch:
		if event.pressed:
			mouse_pos = event.position
			pressed_id = _hit_test(mouse_pos)
			if pressed_id != "":
				_on_button(pressed_id)
				pressed_id = ""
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
		"t_left":
			pass
		"t_right":
			pass
		"t_gas":
			pass
		"t_brake":
			pass
		"t_nitro":
			pass
		"t_hand":
			pass
