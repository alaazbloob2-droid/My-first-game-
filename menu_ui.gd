class_name MenuUi
extends CanvasLayer
## Garage screen with tank card and stat bars, settings page, controls page
## and the pause overlay. All built in code.

signal battle_pressed()
signal exit_to_garage_pressed()
signal tank_selected(tank_id: String)
signal mode_changed(mode: String)

var game: Node3D
var _tank_index := 0
var _battle_mode := "Domination"

var _card_title: Label
var _card_sub: Label
var _card_desc: Label
var _card_gun: Label
var _card_armor: Label
var _card_tier: Label
var _card_lock: Label
var _nation := ""
var _nation_btns := {}
var _stat_bars := {}
var _battle_btn: Button
var _econ_silver: Label
var _econ_eagles: Label
var _econ_freerp: Label
var _econ_level: Label
var _econ_slots: Label
var _mode_btn: Button
var _rp_bg: ColorRect
var _rp_bar: ColorRect
var _prev_btn: Button
var _next_btn: Button
var _action_btn: Button
var _modules_panel: Panel
var _modules_title: Label
var research_panel: Control
var _res_nation := ""
var _res_pick := ""
var _res_nation_btns := {}
var _res_silver: Label
var _res_freerp: Label
var _res_name: Label
var _res_status: Label
var _res_req: Label
var _res_rp_bg: ColorRect
var _res_rp_bar: ColorRect
var _res_focus_btn: Button
var _res_buy_btn: Button
var _res_free_btn: Button
var _res_cols: Control
var _strip_btns := {}

var garage: Control
var settings_panel: Control
var controls_panel: Control
var pause_panel: Control
var profile_panel: Control
var store_panel: Control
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
	profile_panel = _full_rect_control()
	_build_profile(profile_panel)
	store_panel = _full_rect_control()
	_build_store(store_panel)
	research_panel = _full_rect_control()
	_build_research(research_panel)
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

static var _ui_btn_tex: Texture2D
static var _ui_btn_down_tex: Texture2D
static var _ui_btn_accent_tex: Texture2D
static var _ui_btn_accent_down_tex: Texture2D
static var _ui_panel_tex: Texture2D

func _tex_button_style(tex: Texture2D) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 8.0
	sb.texture_margin_right = 8.0
	sb.texture_margin_top = 8.0
	sb.texture_margin_bottom = 8.0
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb

func _button(parent: Control, text: String, pos: Vector2, size: Vector2, font_size: int, accent := false) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	if _ui_btn_tex == null:
		_ui_btn_tex = load("res://assets/ui/grey_button00.png")
		_ui_btn_down_tex = load("res://assets/ui/grey_button01.png")
		_ui_btn_accent_tex = load("res://assets/ui/blue_button00.png")
		_ui_btn_accent_down_tex = load("res://assets/ui/blue_button01.png")
		_ui_panel_tex = load("res://assets/ui/grey_panel.png")
	if _ui_btn_tex != null:
		var tex: Texture2D = _ui_btn_accent_tex if accent else _ui_btn_tex
		var tex_down: Texture2D = _ui_btn_accent_down_tex if accent else _ui_btn_down_tex
		b.add_theme_stylebox_override("normal", _tex_button_style(tex))
		b.add_theme_stylebox_override("hover", _tex_button_style(tex))
		b.add_theme_stylebox_override("pressed", _tex_button_style(tex_down))
		b.add_theme_stylebox_override("disabled", _tex_button_style(tex))
	else:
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
	b.add_theme_color_override("font_color", Color(1, 0.97, 0.9) if accent else COL_TXT)
	b.add_theme_font_size_override("font_size", font_size)
	b.pressed.connect(func(): game.audio.play_ui("ui_click", -6.0))
	parent.add_child(b)
	return b

func _panel(parent: Control, rect: Rect2) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	if _ui_panel_tex == null:
		_ui_panel_tex = load("res://assets/ui/grey_panel.png")
	if _ui_panel_tex != null:
		var sb := StyleBoxTexture.new()
		sb.texture = _ui_panel_tex
		sb.texture_margin_left = 12.0
		sb.texture_margin_right = 12.0
		sb.texture_margin_top = 12.0
		sb.texture_margin_bottom = 12.0
		sb.modulate_color = Color(0.62, 0.68, 0.62)
		p.add_theme_stylebox_override("panel", sb)
	else:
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

	var topbar := _panel(root, Rect2(Vector2(0, 0), Vector2(1400, 56)))
	topbar.name = "TopBar"
	topbar.anchor_left = 0.0
	topbar.anchor_right = 1.0
	topbar.offset_right = 0.0
	_label(topbar, "PANZERWAGEN", Vector2(16, 16), 20, Color(0.92, 0.93, 0.88))
	_econ_level = _label(topbar, "", Vector2(230, 16), 15, COL_GOLD)
	_econ_silver = _label(topbar, "", Vector2(420, 16), 15, COL_GOLD)
	_econ_eagles = _label(topbar, "", Vector2(650, 16), 15, Color(0.75, 0.85, 0.95))
	_econ_freerp = _label(topbar, "", Vector2(880, 16), 15, Color(0.4, 0.75, 0.95))
	_econ_slots = _label(topbar, "", Vector2(1110, 16), 14, COL_TXT)

	_label(root, "T E C H   T R E E S", Vector2(0, 66), 14, COL_GOLD, true)

	var tx := 24.0
	for nation in GameData.TREES:
		var w: float = maxf(110.0, 44.0 + 11.0 * String(nation).length())
		var tb := _button(root, String(nation).to_upper(), Vector2(tx, 96), Vector2(w, 36), 14)
		var captured: String = nation
		tb.pressed.connect(func(): _select_nation(captured))
		_nation_btns[nation] = tb
		tx += w + 10.0

	var econ := _panel(root, Rect2(Vector2(700, 20), Vector2(300, 70)))
	econ.name = "EconBar"
	econ.visible = false
	var slot_btn := _button(econ, "BUY SLOT", Vector2(196, 30), Vector2(96, 30), 12, true)
	slot_btn.pressed.connect(_buy_slot_pressed)

	var card := _panel(root, Rect2(Vector2(24, 140), Vector2(360, 310)))
	card.name = "TankCard"
	_card_tier = _label(card, "", Vector2(20, 12), 15, COL_GOLD)
	_card_title = _label(card, "", Vector2(20, 36), 24, COL_TXT)
	_card_sub = _label(card, "", Vector2(20, 68), 14, COL_GOLD)
	_card_desc = _label(card, "", Vector2(20, 92), 13, COL_DIM)
	_card_desc.custom_minimum_size = Vector2(320, 56)
	_card_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_gun = _label(card, "", Vector2(20, 152), 14, COL_TXT)
	_card_armor = _label(card, "", Vector2(20, 176), 13, COL_DIM)
	var sy := 204.0
	for key in ["firepower", "armor", "mobility"]:
		_label(card, String(key).to_upper(), Vector2(20, sy), 13, COL_DIM)
		var bar_bg := ColorRect.new()
		bar_bg.position = Vector2(120, sy - 4)
		bar_bg.size = Vector2(210, 12)
		bar_bg.color = Color(0.1, 0.12, 0.1)
		card.add_child(bar_bg)
		var bar := ColorRect.new()
		bar.position = Vector2(120, sy - 4)
		bar.size = Vector2(0, 12)
		bar.color = COL_GOLD if key == "firepower" else (Color(0.5, 0.7, 0.85) if key == "armor" else Color(0.55, 0.85, 0.5))
		card.add_child(bar)
		_stat_bars[key] = bar
		sy += 26.0
	_card_lock = _label(card, "", Vector2(20, 262), 13, Color(0.95, 0.55, 0.3))

	_rp_bg = ColorRect.new()
	_rp_bg.position = Vector2(20, 284)
	_rp_bg.size = Vector2(320, 12)
	_rp_bg.color = Color(0.1, 0.12, 0.1)
	card.add_child(_rp_bg)
	_rp_bar = ColorRect.new()
	_rp_bar.position = Vector2(20, 284)
	_rp_bar.size = Vector2(0, 12)
	_rp_bar.color = Color(0.4, 0.75, 0.95)
	card.add_child(_rp_bar)

	_prev_btn = _button(root, "<  PREV", Vector2(24, 462), Vector2(110, 48), 15)
	_prev_btn.pressed.connect(func(): _cycle_tank(-1))
	_next_btn = _button(root, "NEXT  >", Vector2(140, 462), Vector2(110, 48), 15)
	_next_btn.pressed.connect(func(): _cycle_tank(1))
	_action_btn = _button(root, "BATTLE", Vector2(256, 462), Vector2(128, 48), 15, true)
	_action_btn.pressed.connect(_action_pressed)

	var frp_btn := _button(root, "+100 FREE RP", Vector2(24, 518), Vector2(150, 38), 12)
	frp_btn.pressed.connect(_convert_free_rp)

	var battle := _button(root, "  T O   B A T T L E  ", Vector2(0, 0), Vector2(320, 74), 30, true)
	battle.name = "BattleButton"
	_battle_btn = battle
	battle.anchor_left = 1.0
	battle.anchor_right = 1.0
	battle.anchor_top = 1.0
	battle.anchor_bottom = 1.0
	battle.offset_left = -360.0
	battle.offset_top = -100.0
	battle.offset_right = -40.0
	battle.offset_bottom = -26.0
	battle.pressed.connect(_select_current)
	battle.pressed.connect(func(): battle_pressed.emit())

	_mode_btn = _button(root, "MODE: DOMINATION", Vector2(0, 0), Vector2(320, 40), 15)
	_mode_btn.anchor_left = 1.0
	_mode_btn.anchor_right = 1.0
	_mode_btn.anchor_top = 1.0
	_mode_btn.anchor_bottom = 1.0
	_mode_btn.offset_left = -360.0
	_mode_btn.offset_top = -152.0
	_mode_btn.offset_right = -40.0
	_mode_btn.offset_bottom = -112.0
	_mode_btn.pressed.connect(_cycle_mode)

	var strip := ["HANGAR", "RESEARCH", "PROFILE", "STORE", "SETTINGS", "CONTROLS"]
	var sy2 := 24.0
	for item in strip:
		var ib := _button(root, item, Vector2(-190, sy2), Vector2(166, 42), 14)
		ib.anchor_left = 1.0
		ib.anchor_right = 1.0
		ib.pressed.connect(func(): show_page(String(item).to_lower()))
		_strip_btns[String(item).to_lower()] = ib
		sy2 += 52.0

	_modules_panel = _panel(root, Rect2(Vector2(120, 90), Vector2(560, 400)))
	_modules_panel.name = "ModulesPanel"
	_modules_panel.visible = false
	_modules_title = _label(_modules_panel, "", Vector2(16, 12), 16, COL_TXT)
	var mclose := _button(_modules_panel, "X", Vector2(516, 8), Vector2(36, 34), 15)
	mclose.pressed.connect(func(): _modules_panel.visible = false)

	var ver := _label(root, "modern warfare  -  Godot %s" % String(Engine.get_version_info()["string"]), Vector2(24, -28), 12, Color(0.5, 0.52, 0.48))
	ver.anchor_top = 1.0
	ver.anchor_bottom = 1.0

func _action_pressed() -> void:
	var id := _current_id()
	if id == "":
		return
	var p: PlayerProgress = game.progress
	if p.is_owned(id):
		if id != p.selected:
			p.select_tank(id)
			tank_selected.emit(id)
			game.audio.play_ui("ui_confirm", -4.0)
		else:
			_modules_panel.visible = true
			_fill_modules(id)
	elif p.is_researched(id):
		if p.buy_tank(id):
			game.audio.play_ui("ui_confirm", -4.0)
		else:
			game.audio.play_ui("ui_error", -4.0)
		refresh_garage()
	else:
		p.set_rp_focus(id)
		refresh_garage()

func _buy_slot_pressed() -> void:
	var p: PlayerProgress = game.progress
	if p.buy_slot():
		refresh_garage()

func _cycle_mode() -> void:
	_battle_mode = "TDM" if _battle_mode == "Domination" else "Domination"
	_mode_btn.text = "MODE: %s  16v16" % _battle_mode.to_upper()
	mode_changed.emit(_battle_mode)

func _convert_free_rp() -> void:
	var p: PlayerProgress = game.progress
	var id := _current_id()
	if id != "" and p.convert_free_rp(id, 100.0):
		refresh_garage()
		if current_page == "research":
			refresh_research()

func _current_id() -> String:
	var ids := _tree_ids()
	if ids.is_empty():
		return ""
	if _tank_index >= ids.size():
		_tank_index = 0
	return String(ids[_tank_index])

func _cycle_tank(dir: int) -> void:
	var ids := _tree_ids()
	if ids.is_empty():
		return
	_tank_index = wrapi(_tank_index + dir, 0, ids.size())
	refresh_garage()

## Tank ids of the selected nation's tech tree, weakest (level 1) first.
func _tree_ids() -> Array:
	if GameData.TREES.is_empty():
		return GameData.TANK_ORDER.duplicate()
	if _nation == "" or not GameData.TREES.has(_nation):
		_nation = GameData.TREES.keys()[0]
	var ids: Array = (GameData.TREES[_nation] as Array).duplicate()
	ids.sort_custom(func(a, b):
		var da: Dictionary = GameData.tank_entry(a)
		var db: Dictionary = GameData.tank_entry(b)
		var la: int = int(da.get("level", da.get("tier", 0)))
		var lb: int = int(db.get("level", db.get("tier", 0)))
		return la < lb)
	return ids

func _select_nation(nation: String) -> void:
	_nation = nation
	_tank_index = 0
	refresh_garage()

func _style_tab(b: Button, active: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.55, 0.42, 0.16, 0.95) if active else Color(0.16, 0.2, 0.15, 0.95)
	sb.border_color = COL_GOLD if active else COL_LINE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)

func _refresh_tabs() -> void:
	for nation in _nation_btns:
		_style_tab(_nation_btns[nation], nation == _nation)

func refresh_garage() -> void:
	if game == null:
		return
	var p: PlayerProgress = game.progress
	var ids := _tree_ids()
	_refresh_tabs()
	_econ_level.text = "LVL %d" % p.account_level()
	_econ_silver.text = "SILVER  %d" % p.silver
	_econ_eagles.text = "EAGLES  %d" % p.eagles
	_econ_freerp.text = "FREE RP  %d" % int(p.free_rp)
	_econ_slots.text = "GARAGE %d / %d" % [p.owned.size(), p.slots]
	if ids.is_empty():
		_card_tier.text = "GARAGE"
		_card_title.text = "NO TANKS YET"
		_card_sub.text = "ROSTER CLEARED  -  MODERN TANKS INCOMING"
		_card_desc.text = "The garage fills up as soon as new models are added to the tech tree."
		_card_gun.text = "ARMAMENT: -"
		_card_armor.text = "ARMOR: - / - mm  -  TOP SPEED: - km/h"
		for key in _stat_bars:
			(_stat_bars[key] as ColorRect).size = Vector2.ZERO
		_card_lock.visible = false
		_rp_bg.visible = false
		_rp_bar.visible = false
		_battle_btn.disabled = true
		_action_btn.disabled = true
		return
	_rp_bg.visible = true
	_rp_bar.visible = true
	var id := _current_id()
	var data: Dictionary = GameData.tank_entry(id)
	var selected: String = p.selected
	var idx: int = ids.find(selected)
	if idx >= 0 and id == selected:
		_tank_index = idx
	_card_tier.text = "LEVEL %d  -  %s" % [int(data.get("level", data.get("tier", 1))), String(data["nation"])]
	_card_title.text = String(data["name"])
	_card_sub.text = String(data["role"])
	_card_desc.text = String(data.get("desc", ""))
	var guns: Dictionary = GameData.gun_entry(data["gun"])
	var arm: String = String(guns["name"])
	var mgd: Dictionary = data.get("mg", {})
	if not mgd.is_empty() and GameData.GUNS.has(mgd.get("gun", "")):
		arm += "  +  " + String(GameData.gun_entry(mgd["gun"])["name"])
	_card_gun.text = "ARMAMENT: %s" % arm
	_card_armor.text = "ARMOR: %d / %d mm  -  TOP SPEED: %d km/h" % [data["plates"][1]["thick"], data["turret_plates"][0]["thick"], int(data["max_speed"] * 3.6)]
	var stats: Dictionary = data["stats"]
	for key in _stat_bars:
		(_stat_bars[key] as ColorRect).size = Vector2(210 * float(stats[key]), 12)

	var needed := p.rp_needed(id)
	var have := int(p.rp_progress(id))
	_rp_bar.size = Vector2(320.0 * clampf(float(have) / maxf(1.0, float(needed)), 0.0, 1.0), 12)
	if p.is_owned(id):
		_rp_bar.color = Color(0.85, 0.72, 0.38)
		if id == selected:
			_card_lock.text = "IN THE GARAGE  -  CREW XP %d" % int(p.crew_xp.get(id, 0.0))
			_action_btn.text = "UPGRADES"
		else:
			_card_lock.text = "OWNED"
			_action_btn.text = "SELECT"
		_card_lock.visible = true
		_battle_btn.disabled = id != selected
		_action_btn.disabled = false
	elif p.is_researched(id):
		_rp_bar.color = Color(0.4, 0.75, 0.95)
		_card_lock.text = "RESEARCHED  -  BUY FOR %d SILVER" % p.tank_cost(id)
		_card_lock.visible = true
		_action_btn.text = "BUY TANK"
		_battle_btn.disabled = true
		_action_btn.disabled = p.silver < p.tank_cost(id) or p.owned.size() >= p.slots
	else:
		_rp_bar.color = Color(0.4, 0.75, 0.95)
		_card_lock.text = "RESEARCH  %d / %d RP" % [have, needed]
		_card_lock.visible = true
		_action_btn.text = "SET RP TARGET" if p.rp_focus != id else "RP TARGET SET"
		_battle_btn.disabled = true
		_action_btn.disabled = false

# ---------------------------------------------------------------- research ---

func _build_research(root: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.05, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	_label(root, "R E S E A R C H", Vector2(24, 14), 22, COL_GOLD)
	_res_silver = _label(root, "", Vector2(820, 22), 15, COL_GOLD)
	_res_freerp = _label(root, "", Vector2(980, 22), 15, Color(0.4, 0.75, 0.95))
	var back := _button(root, "BACK", Vector2(1136, 12), Vector2(120, 40), 15)
	back.name = "ResearchBack"
	back.pressed.connect(func(): show_page("garage"))
	var nx := 24.0
	for nation in GameData.TREES:
		var w: float = maxf(110.0, 44.0 + 11.0 * String(nation).length())
		var tb := _button(root, String(nation).to_upper(), Vector2(nx, 62), Vector2(w, 36), 14)
		var captured: String = nation
		tb.pressed.connect(func(): _select_research_nation(captured))
		_res_nation_btns[nation] = tb
		nx += w + 10.0
	_res_cols = Control.new()
	_res_cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	_res_cols.position = Vector2.ZERO
	_res_cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_res_cols)
	var bar := _panel(root, Rect2(Vector2(16, 606), Vector2(1248, 100)))
	_res_name = _label(bar, "", Vector2(20, 10), 19, COL_TXT)
	_res_status = _label(bar, "", Vector2(20, 40), 14, COL_DIM)
	_res_req = _label(bar, "", Vector2(20, 62), 13, Color(0.95, 0.55, 0.3))
	_res_rp_bg = ColorRect.new()
	_res_rp_bg.position = Vector2(470, 46)
	_res_rp_bg.size = Vector2(300, 12)
	_res_rp_bg.color = Color(0.1, 0.12, 0.1)
	bar.add_child(_res_rp_bg)
	_res_rp_bar = ColorRect.new()
	_res_rp_bar.position = Vector2(470, 46)
	_res_rp_bar.size = Vector2(0, 12)
	_res_rp_bar.color = Color(0.4, 0.75, 0.95)
	bar.add_child(_res_rp_bar)
	_res_focus_btn = _button(bar, "SET RP TARGET", Vector2(640, 28), Vector2(190, 44), 14)
	_res_focus_btn.pressed.connect(_research_focus)
	_res_buy_btn = _button(bar, "BUY", Vector2(842, 28), Vector2(180, 44), 14, true)
	_res_buy_btn.pressed.connect(_research_buy)
	_res_free_btn = _button(bar, "+100 FREE RP", Vector2(1034, 28), Vector2(180, 44), 14)
	_res_free_btn.pressed.connect(_research_free_rp)

func _select_research_nation(nation: String) -> void:
	_res_nation = nation
	_res_pick = ""
	refresh_research()

func _research_prereq(tank_id: String) -> String:
	var line_info: Dictionary = GameData.tank_line(tank_id)
	if line_info.is_empty():
		return ""
	var tanks: Array = line_info["line"]["tanks"]
	var k := tanks.find(tank_id)
	if k <= 0:
		return ""
	return String(tanks[k - 1])

func _research_ready(tank_id: String) -> bool:
	var prev := _research_prereq(tank_id)
	return prev == "" or game.progress.is_researched(prev)

func _research_pick_or_default() -> String:
	if _res_pick != "" and GameData.TANKS.has(_res_pick):
		return _res_pick
	var p: PlayerProgress = game.progress
	if p.rp_focus != "" and String(GameData.tank_entry(p.rp_focus).get("nation", "")) == _res_nation:
		return p.rp_focus
	for line in GameData.LINES.get(_res_nation, []):
		for tid in line["tanks"]:
			if not p.is_researched(tid):
				return String(tid)
	var ids: Array = GameData.TREES.get(_res_nation, [])
	return String(ids[0]) if not ids.is_empty() else ""

func _research_chip_line(parent: Control, tid: String, pos: Vector2, width: float, picked: bool) -> void:
	var p: PlayerProgress = game.progress
	var data: Dictionary = GameData.tank_entry(tid)
	var owned: bool = p.is_owned(tid)
	var researched: bool = p.is_researched(tid)
	var focus: bool = p.rp_focus == tid and not researched
	var ready := _research_ready(tid)
	var chip := _button(parent, "", pos, Vector2(width, 50), 13)
	var sb := StyleBoxFlat.new()
	if picked:
		sb.bg_color = Color(0.24, 0.26, 0.14, 0.98)
		sb.border_color = Color(1.0, 0.85, 0.45)
	elif owned:
		sb.bg_color = Color(0.35, 0.3, 0.12, 0.95)
		sb.border_color = COL_GOLD
	elif researched:
		sb.bg_color = Color(0.12, 0.2, 0.28, 0.95)
		sb.border_color = Color(0.4, 0.75, 0.95)
	elif focus:
		sb.bg_color = Color(0.1, 0.22, 0.14, 0.95)
		sb.border_color = Color(0.45, 0.8, 0.5)
	else:
		sb.bg_color = Color(0.1, 0.12, 0.1, 0.95)
		sb.border_color = COL_LINE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	chip.add_theme_stylebox_override("normal", sb)
	chip.add_theme_stylebox_override("hover", sb)
	chip.add_theme_stylebox_override("pressed", sb)
	var lvl := int(data.get("level", data.get("tier", 1)))
	var mark := ""
	if owned:
		mark = "  [OWNED]"
	elif researched:
		mark = "  [BUY]"
	elif focus:
		mark = "  [RP]"
	elif not ready:
		mark = "  [LOCKED]"
	chip.text = "L%d  %s%s" % [lvl, data["name"], mark]
	if not owned and not researched:
		var need := p.rp_needed(tid)
		var have := int(p.rp_progress(tid))
		var pb := ColorRect.new()
		pb.position = Vector2(8, 42)
		pb.size = Vector2((width - 16.0) * clampf(float(have) / maxf(1.0, float(need)), 0.0, 1.0), 4)
		pb.color = Color(0.4, 0.75, 0.95) if ready else Color(0.45, 0.47, 0.44)
		chip.add_child(pb)
	var captured: String = tid
	chip.pressed.connect(func(): _pick_research(captured))

func _pick_research(tid: String) -> void:
	_res_pick = tid
	_nation = String(GameData.tank_entry(tid).get("nation", _nation))
	var ids := _tree_ids()
	var k := ids.find(tid)
	if k >= 0:
		_tank_index = k
	refresh_research()
	refresh_garage()

func _research_focus() -> void:
	var p: PlayerProgress = game.progress
	var tid := _research_pick_or_default()
	if tid == "" or not _research_ready(tid) or p.is_researched(tid):
		return
	p.set_rp_focus(tid)
	game.audio.play_ui("ui_confirm", -6.0)
	refresh_research()
	refresh_garage()

func _research_buy() -> void:
	var p: PlayerProgress = game.progress
	var tid := _research_pick_or_default()
	if tid == "":
		return
	if p.is_owned(tid):
		p.select_tank(tid)
		tank_selected.emit(tid)
		game.audio.play_ui("ui_confirm", -4.0)
	elif p.is_researched(tid):
		if p.buy_tank(tid):
			game.audio.play_ui("ui_confirm", -4.0)
		else:
			game.audio.play_ui("ui_error", -4.0)
	refresh_research()
	refresh_garage()

func _research_free_rp() -> void:
	var p: PlayerProgress = game.progress
	var tid := _research_pick_or_default()
	if tid != "" and not p.is_researched(tid) and _research_ready(tid):
		p.convert_free_rp(tid, 100.0)
	refresh_research()
	refresh_garage()

func refresh_research() -> void:
	if game == null:
		return
	if _res_nation == "" or not GameData.TREES.has(_res_nation):
		_res_nation = GameData.TREES.keys()[0]
	var p: PlayerProgress = game.progress
	for nation in _res_nation_btns:
		_style_tab(_res_nation_btns[nation], nation == _res_nation)
	_res_silver.text = "SILVER  %d" % p.silver
	_res_freerp.text = "FREE RP  %d" % int(p.free_rp)
	for c in _res_cols.get_children():
		c.queue_free()
	var lines: Array = GameData.LINES.get(_res_nation, [])
	if lines.is_empty():
		lines = [{"id": "all", "name": String(_res_nation), "tanks": GameData.TREES.get(_res_nation, [])}]
	var ncols: int = lines.size()
	var gap := 10.0
	var colw := (1280.0 - 32.0 - gap * float(ncols - 1)) / float(ncols)
	var pick := _research_pick_or_default()
	for i in range(ncols):
		var line: Dictionary = lines[i]
		var cx := 16.0 + float(i) * (colw + gap)
		var col := _panel(_res_cols, Rect2(Vector2(cx, 110), Vector2(colw, 484)))
		var hdr := _label(col, String(line["name"]).to_upper(), Vector2(12, 8), 12, COL_GOLD)
		hdr.custom_minimum_size = Vector2(colw - 24.0, 0)
		var cy := 34.0
		for tid in line["tanks"]:
			_research_chip_line(col, String(tid), Vector2(10, cy), colw - 20.0, String(tid) == pick)
			cy += 58.0
	var data: Dictionary = GameData.tank_entry(pick) if pick != "" else {}
	if data.is_empty():
		_res_name.text = "NOTHING TO RESEARCH"
		_res_status.text = ""
		_res_req.text = ""
		_res_rp_bg.visible = false
		_res_rp_bar.visible = false
		_res_focus_btn.disabled = true
		_res_buy_btn.disabled = true
		_res_free_btn.disabled = true
		return
	_res_rp_bg.visible = true
	_res_rp_bar.visible = true
	_res_name.text = "L%d  %s  -  %s" % [int(data.get("level", data.get("tier", 1))), String(data["name"]), String(data["role"])]
	_res_focus_btn.disabled = false
	_res_buy_btn.disabled = false
	_res_free_btn.disabled = false
	if p.is_owned(pick):
		_res_status.text = "IN THE GARAGE" if p.selected == pick else "OWNED"
		_res_req.text = ""
		_res_rp_bg.visible = false
		_res_rp_bar.visible = false
		_res_focus_btn.disabled = true
		_res_free_btn.disabled = true
		_res_buy_btn.text = "SELECT"
		_res_buy_btn.disabled = p.selected == pick
	elif p.is_researched(pick):
		var cost := p.tank_cost(pick)
		_res_status.text = "RESEARCHED"
		_res_req.text = ""
		_res_rp_bg.visible = false
		_res_rp_bar.visible = false
		_res_focus_btn.disabled = true
		_res_free_btn.disabled = true
		_res_buy_btn.text = "BUY  %d SILVER" % cost
		_res_buy_btn.disabled = p.silver < cost or p.owned.size() >= p.slots
	else:
		var need := p.rp_needed(pick)
		var have := int(p.rp_progress(pick))
		var ready := _research_ready(pick)
		_res_status.text = "RESEARCH  %d / %d RP" % [have, need]
		_res_rp_bar.size = Vector2(300.0 * clampf(float(have) / maxf(1.0, float(need)), 0.0, 1.0), 12)
		_res_focus_btn.text = "RP TARGET SET" if p.rp_focus == pick else "SET RP TARGET"
		_res_focus_btn.disabled = not ready or p.rp_focus == pick
		_res_buy_btn.text = "BUY"
		_res_buy_btn.disabled = true
		_res_free_btn.disabled = not ready
		if ready:
			_res_req.text = ""
		else:
			var prev := _research_prereq(pick)
			_res_req.text = "LOCKED  -  RESEARCH %s FIRST" % String(GameData.tank_entry(prev).get("name", prev)) if prev != "" else "LOCKED"

func _fill_modules(tank_id: String) -> void:
	for c in _modules_panel.get_children():
		if c == _modules_title:
			continue
		c.queue_free()
	var p: PlayerProgress = game.progress
	_modules_title.text = "%s  -  UPGRADES & CREW" % String(GameData.tank_entry(tank_id)["name"])
	var y := 44.0
	for up_id in GameData.MODULE_UPGRADES:
		var def: Dictionary = GameData.MODULE_UPGRADES[up_id]
		var tier := p.upgrade_tier(tank_id, up_id)
		var tiers: Array = def.get("tiers", [])
		var txt := "%s  -  TIER %d/%d" % [def["name"], tier, tiers.size()]
		if tier < tiers.size():
			txt += "   NEXT: %s (%d silver)" % [tiers[tier]["name"], p.upgrade_cost(tank_id, up_id)]
		else:
			txt += "   MAXED"
		var lbl := Label.new()
		lbl.text = txt
		lbl.position = Vector2(16, y)
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", COL_TXT)
		_modules_panel.add_child(lbl)
		if tier < tiers.size():
			var buy := _button(_modules_panel, "BUY", Vector2(500, y - 4), Vector2(52, 26), 11, true)
			var uid := String(up_id)
			buy.pressed.connect(func():
				if game.progress.buy_upgrade(tank_id, uid):
					refresh_garage()
					_fill_modules(tank_id))
		y += 30.0
	y += 6.0
	var lbl2 := Label.new()
	lbl2.text = "CREW SKILLS  -  XP %d" % int(p.crew_xp.get(tank_id, 0.0))
	lbl2.position = Vector2(16, y)
	lbl2.add_theme_font_size_override("font_size", 14)
	lbl2.add_theme_color_override("font_color", COL_GOLD)
	_modules_panel.add_child(lbl2)
	y += 26.0
	for crew_id in GameData.CREW_SKILLS:
		for skill in GameData.CREW_SKILLS[crew_id]["skills"]:
			var sid := String(skill["id"])
			var rank := p.skill_rank(tank_id, sid)
			var mx := p.skill_max(sid)
			if mx <= 0:
				continue
			var cost := PlayerProgress.skill_cost(rank)
			var stxt := "%s  -  %s  %d/%d" % [skill["name"], crew_id, rank, mx]
			if rank < mx:
				stxt += "   (%d xp)" % cost
			var slbl := Label.new()
			slbl.text = stxt
			slbl.position = Vector2(24, y)
			slbl.add_theme_font_size_override("font_size", 12)
			slbl.add_theme_color_override("font_color", COL_DIM)
			_modules_panel.add_child(slbl)
			if rank < mx:
				var sbuy := _button(_modules_panel, "+", Vector2(500, y - 4), Vector2(52, 24), 12)
				var skid := sid
				sbuy.pressed.connect(func():
					if game.progress.buy_skill(tank_id, skid):
						refresh_garage()
						_fill_modules(tank_id))
			y += 24.0

func _select_current() -> void:
	var id := _current_id()
	if id == "":
		return
	var p: PlayerProgress = game.progress
	if not p.is_owned(id):
		return
	if id == p.selected:
		return
	p.select_tank(id)
	tank_selected.emit(id)
	refresh_garage()

# ---------------------------------------------------------------- settings ---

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
		if game.state == game.STATE_MENU:
			show_page("garage")
		else:
			show_page("pause"))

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
		if game.state == game.STATE_MENU:
			show_page("garage")
		else:
			show_page("pause"))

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
	garage.visible = page == "garage" or page == "hangar"
	research_panel.visible = page == "research"
	settings_panel.visible = page == "settings"
	controls_panel.visible = page == "controls"
	pause_panel.visible = page == "pause"
	profile_panel.visible = page == "profile"
	store_panel.visible = page == "store"
	for key in _strip_btns:
		_style_tab(_strip_btns[key], key == page)
	if page == "garage" or page == "hangar":
		refresh_garage()
	elif page == "research":
		refresh_research()
	elif page == "profile":
		refresh_profile()
	elif page == "store":
		refresh_store()

func is_menu_visible() -> bool:
	return garage.visible or settings_panel.visible or controls_panel.visible \
		or pause_panel.visible or profile_panel.visible or store_panel.visible \
		or research_panel.visible

func _build_profile(root: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.05, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var panel := _panel(root, Rect2(Vector2(80, 70), Vector2(640, 560)))
	panel.name = "ProfilePanel"
	_label(panel, "SERVICE  RECORD", Vector2(20, 14), 22, COL_GOLD)
	var back := _button(panel, "BACK", Vector2(540, 12), Vector2(84, 36), 14)
	back.pressed.connect(func(): show_page("garage"))
	var stats_box := _label(panel, "", Vector2(20, 60), 15, COL_TXT)
	stats_box.name = "Stats"
	stats_box.custom_minimum_size = Vector2(600, 190)
	var daily_title := _label(panel, "DAILY  MISSIONS", Vector2(20, 258), 17, COL_GOLD)
	daily_title.name = "DailyTitle"
	var daily_box := _label(panel, "", Vector2(20, 290), 13, COL_TXT)
	daily_box.name = "DailyBox"
	daily_box.custom_minimum_size = Vector2(600, 180)

func refresh_profile() -> void:
	if game == null:
		return
	var p: PlayerProgress = game.progress
	var c: Dictionary = p.career
	var stats: Label = profile_panel.get_node("ProfilePanel/Stats")
	stats.text = "LEVEL %d      ACCOUNT XP %d\nBATTLES %d      WINS %d      LOSSES %d\nKILLS %d      DEATHS %d      DAMAGE %.0f\nSILVER EARNED %d      RP EARNED %d\nEAGLES %d      FREE RP %d" % [
		p.account_level(), int(p.account_xp), int(c["battles"]), int(c["wins"]), int(c["losses"]),
		int(c["kills"]), int(c["deaths"]), float(c["damage"]),
		int(c["silver_earned"]), int(c["rp_earned"]), p.eagles, int(p.free_rp)]
	var box: Label = profile_panel.get_node("ProfilePanel/DailyBox")
	var txt := ""
	for def in p.daily_list():
		var prog := p.daily_progress(def["id"])
		var done := prog >= float(def["goal"])
		var claimed := p.daily_claimed(def["id"])
		var state := "CLAIMED" if claimed else ("CLAIM +%d EAGLES" % int(def["eagles"]) if done else "%d / %d" % [int(prog), int(def["goal"])])
		txt += "%s   %s\n" % [String(def["text"]), state]
	box.text = txt
	for i in 3:
		var btn_name := "ClaimBtn%d" % i
		var btn: Button = profile_panel.get_node_or_null("ProfilePanel/" + btn_name)
		if btn != null:
			btn.queue_free()
	var defs := p.daily_list()
	for i in defs.size():
		var def: Dictionary = defs[i]
		if p.daily_progress(def["id"]) >= float(def["goal"]) and not p.daily_claimed(def["id"]):
			var cb := _button(profile_panel.get_node("ProfilePanel"), "CLAIM", Vector2(540, 288 + i * 42), Vector2(84, 32), 12, true)
			cb.name = "ClaimBtn%d" % i
			var captured: String = def["id"]
			cb.pressed.connect(func():
				game.progress.claim_daily(captured)
				refresh_profile())

func _build_store(root: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.05, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var panel := _panel(root, Rect2(Vector2(80, 70), Vector2(640, 560)))
	panel.name = "StorePanel"
	_label(panel, "STORE", Vector2(20, 14), 22, COL_GOLD)
	var back := _button(panel, "BACK", Vector2(540, 12), Vector2(84, 36), 14)
	back.pressed.connect(func(): show_page("garage"))
	var bal := _label(panel, "", Vector2(20, 56), 15, Color(0.75, 0.85, 0.95))
	bal.name = "Balance"
	_label(panel, "BOOSTERS  (consumed in your next battle)", Vector2(20, 92), 14, COL_DIM)
	var b1 := _button(panel, "BUY  +50% SILVER   25 EAGLES", Vector2(20, 124), Vector2(300, 44), 13)
	b1.name = "BuySilver"
	b1.pressed.connect(func():
		game.progress.buy_booster("silver")
		refresh_store())
	var a1 := _button(panel, "ARM", Vector2(340, 124), Vector2(80, 44), 13)
	a1.name = "ArmSilver"
	a1.pressed.connect(func():
		var p: PlayerProgress = game.progress
		p.arm_booster("silver", not bool(p.booster_arm.get("silver", false)))
		refresh_store())
	var b2 := _button(panel, "BUY  +50% RESEARCH   25 EAGLES", Vector2(20, 180), Vector2(300, 44), 13)
	b2.name = "BuyRp"
	b2.pressed.connect(func():
		game.progress.buy_booster("rp")
		refresh_store())
	var a2 := _button(panel, "ARM", Vector2(340, 180), Vector2(80, 44), 13)
	a2.name = "ArmRp"
	a2.pressed.connect(func():
		var p: PlayerProgress = game.progress
		p.arm_booster("rp", not bool(p.booster_arm.get("rp", false)))
		refresh_store())
	_label(panel, "GARAGE  SLOTS", Vector2(20, 250), 14, COL_DIM)
	var slot_lbl := _label(panel, "", Vector2(20, 278), 14, COL_TXT)
	slot_lbl.name = "SlotInfo"
	var slot_btn := _button(panel, "BUY SLOT", Vector2(340, 272), Vector2(140, 44), 13, true)
	slot_btn.pressed.connect(func():
		game.progress.buy_slot()
		refresh_store())

func refresh_store() -> void:
	if game == null:
		return
	var p: PlayerProgress = game.progress
	(store_panel.get_node("StorePanel/Balance") as Label).text = "EAGLES  %d      SILVER  %d" % [p.eagles, p.silver]
	(store_panel.get_node("StorePanel/BuySilver") as Button).text = "SILVER BOOSTER  x%d   BUY 25" % int(p.boosters.get("silver", 0))
	(store_panel.get_node("StorePanel/BuyRp") as Button).text = "RESEARCH BOOSTER  x%d   BUY 25" % int(p.boosters.get("rp", 0))
	var asb: Button = store_panel.get_node("StorePanel/ArmSilver")
	asb.text = "ARMED" if bool(p.booster_arm.get("silver", false)) else "ARM"
	var arb: Button = store_panel.get_node("StorePanel/ArmRp")
	arb.text = "ARMED" if bool(p.booster_arm.get("rp", false)) else "ARM"
	(store_panel.get_node("StorePanel/SlotInfo") as Label).text = "GARAGE %d / %d      NEXT SLOT  %d SILVER" % [p.owned.size(), p.slots, p.slot_cost()]
