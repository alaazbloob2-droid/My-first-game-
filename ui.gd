class_name UI
extends CanvasLayer
## ui.gd - main menu pages (MW-style: left-anchored panels over a live 3D
## map orbit) plus the combat HUD: minimap, killfeed, crosshair, hitmarkers,
## streak slots, scoreboard, death + match-end overlays.
##
## Polled values (hp, ammo, scores, minimap dots) are pulled from `main`
## every frame; events (kills, toasts, feeds) are pushed by main.

const ACCENT := Color(1.0, 0.62, 0.18)
const PANEL := Color(0.06, 0.07, 0.08, 0.88)
const PANEL_2 := Color(0.10, 0.11, 0.13, 0.92)
const TXT_DIM := Color(0.72, 0.74, 0.78)
const TEAM_UI := [Color(0.45, 0.65, 0.95), Color(0.95, 0.45, 0.35)]

var main = null
var root: Control
var menu: Control
var hud: Control
var draw_layer: Control
var menu_title: Label
var menu_body: Control
var btn_col: VBoxContainer
var career_card: PanelContainer
var status_label: Label

var hp_bar: ProgressBar
var nick_label: Label
var ammo_mag_label: Label
var ammo_res_label: Label
var weapon_label: Label
var gren_label: Label
var feed_box: VBoxContainer
var pop_box: VBoxContainer
var toast_label: Label
var score_a_label: Label
var score_b_label: Label
var timer_label: Label
var ffa_label: Label
var respawn_label: Label
var dead_panel: Control
var end_panel: Control
var end_title: Label
var end_body: Label
var board: Control
var board_text: Label
var uav_label: Label
var flag_labels: Array = []
var streak_slots: Array = []
var fps_label: Label

var hit_t := 0.0
var hit_hs := false
var hurt_t := 0.0
var hurt_dirs: Array = []
var pops: Array = []          # [text, color, t]
var cross_spread := 1.0
var scope_on := false
var board_visible := false
var spread_px := 6.0

# ---------------------------------------------------------------- build

func build() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_hud()
	_build_menu()
	menu.visible = true
	hud.visible = false

func _btn(text: String, cb: Callable, big: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(280, 54 if big else 44)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 24 if big else 19)
	b.add_theme_color_override("font_color", Color(0.92, 0.93, 0.95))
	b.add_theme_color_override("font_hover_color", ACCENT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_2
	sb.border_color = Color(1, 1, 1, 0.12)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(10)
	b.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate()
	sbh.bg_color = Color(0.16, 0.15, 0.12, 0.95)
	sbh.border_color = ACCENT
	b.add_theme_stylebox_override("hover", sbh)
	var sbp := sb.duplicate()
	sbp.bg_color = Color(0.22, 0.16, 0.08, 0.95)
	b.add_theme_stylebox_override("pressed", sbp)
	b.pressed.connect(func():
		main.sfx.click()
		cb.call())
	return b

func _panel_style(p: PanelContainer, bg: Color = PANEL) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(1, 1, 1, 0.10)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb)

func _lbl(text: String, size: int, col: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


# ------------------------------------------------- Warzone-style menu
# Anchored widgets over the live 3D scene: operative centre screen,
# map chooser middle-left, mode + deploy bottom-right, loadout
# bottom-left, settings top-right. Sub-pages open as side panels.

var cur_panel: PanelContainer = null
var preview_vp: SubViewport = null
var preview_root: Node3D = null
var preview_gun: Node3D = null
var preview_yaw := 0.7
var gs_wid := "ar"
var gs_slot := "optic"
var loadout_open := false
var preview_nodes: Array = []
var mode_row: HBoxContainer = null
var map_col: VBoxContainer = null
var bots_label: Label = null
var deploy_sub: Label = null
var loadout_chip: Label = null

func _build_menu() -> void:
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(menu)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.04, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(dim)
	var strip := ColorRect.new()
	strip.color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.85)
	strip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	strip.offset_top = 0
	strip.offset_bottom = 3
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(strip)
	var logo := VBoxContainer.new()
	logo.position = Vector2(48, 26)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(logo)
	var t1 := _lbl("LOW-POLY", 42, ACCENT)
	var t2 := _lbl("WARFARE", 42, Color.WHITE)
	logo.add_child(t1)
	logo.add_child(t2)
	status_label = _lbl("", 14, TXT_DIM)
	status_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	status_label.offset_left = 48
	status_label.offset_top = -66
	status_label.offset_right = -48
	status_label.offset_bottom = -40
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu.add_child(status_label)
	menu_title = _lbl("", 30, Color.WHITE)
	menu_title.visible = false
	menu.add_child(menu_title)
	menu_body = Control.new()
	menu_body.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(menu_body)
	_make_preview()
	menu_root()

# --- 3D gun preview viewport (shared by loadout + gunsmith) ------------

func _make_preview() -> void:
	preview_vp = SubViewport.new()
	preview_vp.size = Vector2i(760, 600)
	preview_vp.own_world_3d = true
	preview_vp.transparent_bg = true
	preview_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	preview_vp.msaa_3d = Viewport.MSAA_2X
	add_child(preview_vp)
	preview_root = Node3D.new()
	preview_vp.add_child(preview_root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.03, 0.04, 0.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 0.85)
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	preview_root.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, 35, 0)
	key.light_energy = 1.5
	preview_root.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, -140, 0)
	rim.light_energy = 0.7
	rim.light_color = Color(0.75, 0.85, 1.0)
	preview_root.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 30.0
	preview_vp.add_child(cam)
	cam.position = Vector3(0.0, 0.09, 0.62)
	cam.look_at(Vector3(0, 0.0, 0))

func _refresh_preview() -> void:
	if preview_gun != null:
		preview_gun.queue_free()
		preview_gun = null
	var s := Soldier.new()
	var spec: Dictionary = s._build_weapon(gs_wid)
	preview_gun = spec["root"]
	preview_gun.scale = Vector3(1.55, 1.55, 1.55)
	preview_root.add_child(preview_gun)
	s.free()

func _preview_rect() -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = preview_vp.get_texture()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.anchor_left = 0.44
	tr.anchor_right = 0.97
	tr.anchor_top = 0.10
	tr.anchor_bottom = 0.86
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

# --- anchored panel helper --------------------------------------------

func _close_panel() -> void:
	if cur_panel != null and is_instance_valid(cur_panel):
		cur_panel.queue_free()
	cur_panel = null
	loadout_open = false
	if preview_gun != null:
		preview_gun.queue_free()
		preview_gun = null
	if preview_vp != null:
		preview_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for n in preview_nodes:
		if is_instance_valid(n):
			n.queue_free()
	preview_nodes.clear()
	_clear(menu_body)

func _open_panel(a_left: float, title: String) -> VBoxContainer:
	_close_panel()
	cur_panel = PanelContainer.new()
	_panel_style(cur_panel, Color(0.04, 0.05, 0.06, 0.93))
	cur_panel.anchor_left = a_left
	cur_panel.anchor_right = 0.975
	cur_panel.anchor_top = 0.12
	cur_panel.anchor_bottom = 0.92
	menu.add_child(cur_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	cur_panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	head.add_child(_lbl(title, 26, ACCENT))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(_btn("BACK", menu_root, false))
	var sep := HSeparator.new()
	v.add_child(sep)
	menu_title.text = title
	return v

func _section(parent: Control, text: String) -> void:
	parent.add_child(_lbl(text, 16, ACCENT))

# --- main dashboard -----------------------------------------------------

func menu_root() -> void:
	_close_panel()
	menu_title.text = ""
	status_label.text = "FIND MATCH plays offline vs bots  -  ONLINE hosts or joins ENet P2P  -  loadout edits apply instantly"
	menu.visible = true
	# top-right corner buttons
	var tr := HBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.offset_left = -560
	tr.offset_right = -48
	tr.offset_top = 30
	tr.offset_bottom = 78
	tr.alignment = BoxContainer.ALIGNMENT_END
	tr.add_theme_constant_override("separation", 10)
	menu.add_child(tr)
	tr.add_child(_btn("ONLINE", menu_online_page, false))
	tr.add_child(_btn("SETTINGS", menu_settings, false))
	tr.add_child(_btn("QUIT", main.quit_game, false))
	# middle-left: map chooser
	var map_block := VBoxContainer.new()
	map_block.anchor_top = 0.30
	map_block.anchor_bottom = 0.68
	map_block.offset_left = 48
	map_block.offset_right = 330
	map_block.add_theme_constant_override("separation", 8)
	menu.add_child(map_block)
	map_block.add_child(_lbl("DEPLOYMENT ZONE", 18, ACCENT))
	map_col = VBoxContainer.new()
	map_col.add_theme_constant_override("separation", 6)
	map_block.add_child(map_col)
	_fill_maps()
	# bottom-left: career chip + loadout
	var bl := VBoxContainer.new()
	bl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl.offset_left = 48
	bl.offset_top = -238
	bl.offset_right = 340
	bl.offset_bottom = -84
	bl.add_theme_constant_override("separation", 8)
	menu.add_child(bl)
	var chip := PanelContainer.new()
	_panel_style(chip, Color(0.04, 0.05, 0.06, 0.80))
	bl.add_child(chip)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 2)
	chip.add_child(cv)
	var xp := int(Settings.getv("xp"))
	var lvl := Data.level_of(xp)
	cv.add_child(_lbl("%s  -  LEVEL %d %s" % [Settings.getv("nick"), lvl, Settings.rank_of(xp)], 16, Color.WHITE))
	cv.add_child(_lbl("K %d   D %d   WINS %d   BEST STREAK %d" % [int(Settings.getv("kills")), int(Settings.getv("deaths")), int(Settings.getv("wins")), int(Settings.getv("best"))], 12, TXT_DIM))
	var lo := _btn("LOADOUT  +  GUNSMITH", menu_loadout, false)
	lo.custom_minimum_size = Vector2(280, 48)
	bl.add_child(lo)
	loadout_chip = _lbl("", 12, TXT_DIM)
	bl.add_child(loadout_chip)
	_fill_loadout_chip()
	# bottom-right: mode chooser + deploy
	var br := VBoxContainer.new()
	br.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br.offset_left = -560
	br.offset_right = -48
	br.offset_top = -330
	br.offset_bottom = -48
	br.add_theme_constant_override("separation", 8)
	menu.add_child(br)
	br.add_child(_lbl("OPERATION", 18, ACCENT))
	mode_row = HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 8)
	br.add_child(mode_row)
	_fill_modes()
	var setup := HBoxContainer.new()
	setup.add_theme_constant_override("separation", 18)
	br.add_child(setup)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	setup.add_child(hb)
	hb.add_child(_lbl("BOTS", 14, TXT_DIM))
	var bs := HSlider.new()
	bs.min_value = 1
	bs.max_value = 11
	bs.step = 1
	bs.value = int(Settings.getv("bots"))
	bs.custom_minimum_size = Vector2(160, 22)
	bots_label = _lbl(str(bs.value), 14, Color.WHITE)
	bs.value_changed.connect(func(val: float):
		Settings.setk("bots", int(val))
		bots_label.text = str(val))
	hb.add_child(bs)
	hb.add_child(bots_label)
	var dc := _choices_row_rb(["RECRUIT", "REGULAR", "VETERAN"], int(Settings.getv("difficulty")), func(i: int):
		Settings.setk("difficulty", i))
	setup.add_child(dc)
	var go := _btn("DEPLOY", func(): main.start_offline(), true)
	go.custom_minimum_size = Vector2(0, 64)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br.add_child(go)
	deploy_sub = _lbl("", 13, TXT_DIM)
	deploy_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	br.add_child(deploy_sub)
	_update_deploy_sub()

func _choices_row_rb(opts: Array, idx: int, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.add_child(_lbl("DIFFICULTY", 14, TXT_DIM))
	for i in opts.size():
		var b := _btn(str(opts[i]), func(): cb.call(i), false)
		b.custom_minimum_size = Vector2(96, 30)
		b.add_theme_font_size_override("font_size", 13)
		if i == idx:
			b.modulate = ACCENT
		h.add_child(b)
	return h

func _fill_maps() -> void:
	_clear(map_col)
	var sel: String = str(Settings.getv("map"))
	for mpk in Data.MAP_ORDER:
		var mpd: Dictionary = Data.MAPS[mpk]
		var keep_w: String = str(mpk)
		map_col.add_child(_card(str(mpd["name"]), str(mpd["desc"]), keep_w == sel, func():
			Settings.setk("map", Data.MAP_ORDER[Data.MAP_ORDER.find(keep_w)])
			main.sfx.click()
			_fill_maps()
			_update_deploy_sub()))

func _fill_modes() -> void:
	_clear(mode_row)
	var sel: String = str(Settings.getv("mode"))
	for mk in Data.MODE_ORDER:
		var md: Dictionary = Data.MODES[mk]
		var keep_m: String = str(mk)
		var c := _card(str(md["name"]), str(md["desc"]), keep_m == sel, func():
			Settings.setk("mode", Data.MODE_ORDER[Data.MODE_ORDER.find(keep_m)])
			main.sfx.click()
			_fill_modes()
			_update_deploy_sub())
		c.custom_minimum_size = Vector2(160, 64)
		mode_row.add_child(c)

func _update_deploy_sub() -> void:
	if deploy_sub == null:
		return
	var md: Dictionary = Data.MODES[str(Settings.getv("mode"))]
	deploy_sub.text = "%s  -  %s  -  %d bots  -  first to %d" % [str(Data.MAPS[str(Settings.getv("map"))]["name"]), str(md["name"]), int(Settings.getv("bots")), int(md["limit"])]

func _fill_loadout_chip() -> void:
	if loadout_chip == null:
		return
	var pw: Dictionary = Data.WEAPONS[str(Settings.getv("pri"))]
	var sw: Dictionary = Data.WEAPONS[str(Settings.getv("sec"))]
	loadout_chip.text = "%s  +  %s" % [str(pw["name"]), str(sw["name"])]

# --- loadout / gunsmith --------------------------------------------------

func menu_loadout() -> void:
	main.sfx.open()
	gs_wid = str(Settings.getv("pri"))
	_fill_loadout_panel()

func _fill_loadout_panel() -> void:
	loadout_open = true
	var v := _open_panel_left(0.02, 0.40, "LOADOUT")
	var prev := _preview_rect()
	menu.add_child(prev)
	preview_nodes.append(prev)
	var cap := _lbl("", 16, Color.WHITE)
	cap.anchor_left = 0.44
	cap.anchor_right = 0.97
	cap.anchor_top = 0.87
	cap.anchor_bottom = 0.92
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.add_child(cap)
	preview_nodes.append(cap)
	var prim: String = str(Settings.getv("pri"))
	_section(v, "PRIMARY")
	for w in Data.PRIMARIES:
		var d: Dictionary = Data.WEAPONS[w]
		var keep_w: String = str(w)
		v.add_child(_card(str(d["name"]), str(d["cls"]), keep_w == prim, func():
			Settings.setk("pri", Data.PRIMARIES[Data.PRIMARIES.find(keep_w)])
			gs_wid = keep_w
			main.sfx.click()
			main.refresh_menu_actor()
			_fill_loadout_panel()
			_fill_loadout_chip()))
	var sec: String = str(Settings.getv("sec"))
	_section(v, "SECONDARY")
	for w in Data.SECONDARIES:
		var d2: Dictionary = Data.WEAPONS[w]
		var keep_s: String = str(w)
		v.add_child(_card(str(d2["name"]), str(d2["cls"]), keep_s == sec, func():
			Settings.setk("sec", Data.SECONDARIES[Data.SECONDARIES.find(keep_s)])
			main.sfx.click()
			_fill_loadout_panel()
			_fill_loadout_chip()))
	var gs := _btn("GUNSMITH  -  MODIFY  " + str(Data.WEAPONS[gs_wid]["name"]), menu_gunsmith, false)
	gs.custom_minimum_size = Vector2(0, 50)
	v.add_child(gs)
	_show_loadout_stats(v, gs_wid)
	_refresh_preview()
	preview_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_update_preview_caption(cap)

func _open_panel_left(a_left: float, a_right: float, title: String) -> VBoxContainer:
	_close_panel()
	cur_panel = PanelContainer.new()
	_panel_style(cur_panel, Color(0.04, 0.05, 0.06, 0.93))
	cur_panel.anchor_left = a_left
	cur_panel.anchor_right = a_right
	cur_panel.anchor_top = 0.12
	cur_panel.anchor_bottom = 0.92
	menu.add_child(cur_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	cur_panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	head.add_child(_lbl(title, 26, ACCENT))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(_btn("DONE", menu_root, false))
	v.add_child(HSeparator.new())
	menu_title.text = title
	return v

func _update_preview_caption(cap: Label) -> void:
	var d: Dictionary = Settings.weapon_stats(gs_wid)
	cap.text = "%s  -  %s" % [str(d["name"]), str(d["cls"])]

func _show_loadout_stats(v: VBoxContainer, wid: String) -> void:
	var d: Dictionary = Settings.weapon_stats(wid)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 40)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	for stat in [["DAMAGE", float(d["dmg"]) / 32.0], ["FIRE RATE", float(d["rpm"]) / 900.0], ["RANGE", float(d["range"]) / 400.0], ["MAG SIZE", float(d["mag"]) / 100.0]]:
		var hh := HBoxContainer.new()
		hh.add_theme_constant_override("separation", 10)
		g.add_child(hh)
		hh.add_child(_lbl(str(stat[0]), 12, TXT_DIM))
		var bar := ProgressBar.new()
		bar.min_value = 0
		bar.max_value = 1
		bar.value = clampf(float(stat[1]), 0.05, 1.0)
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(180, 12)
		hh.add_child(bar)

func menu_gunsmith() -> void:
	main.sfx.open()
	var v := _open_panel_left(0.02, 0.40, "GUNSMITH  -  " + str(Data.WEAPONS[gs_wid]["name"]))
	var prev := _preview_rect()
	menu.add_child(prev)
	preview_nodes.append(prev)
	var cap := _lbl("", 16, Color.WHITE)
	cap.anchor_left = 0.44
	cap.anchor_right = 0.97
	cap.anchor_top = 0.87
	cap.anchor_bottom = 0.92
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.add_child(cap)
	preview_nodes.append(cap)
	_update_preview_caption(cap)
	# weapon switch strip
	var wstrip := HBoxContainer.new()
	wstrip.add_theme_constant_override("separation", 6)
	v.add_child(wstrip)
	for w in [str(Settings.getv("pri")), str(Settings.getv("sec"))]:
		var keep_w: String = str(w)
		var b := _btn(str(Data.WEAPONS[w]["name"]), func():
			gs_wid = keep_w
			main.sfx.click()
			menu_gunsmith(), false)
		b.custom_minimum_size = Vector2(0, 34)
		b.add_theme_font_size_override("font_size", 12)
		if keep_w == gs_wid:
			b.modulate = ACCENT
		wstrip.add_child(b)
	v.add_child(HSeparator.new())
	# slot tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	v.add_child(tabs)
	for slot in Data.ATT_SLOTS:
		var keep_slot: String = str(slot)
		var tb := _btn(str(slot.to_upper()), func():
			gs_slot = keep_slot
			main.sfx.click()
			menu_gunsmith(), false)
		tb.custom_minimum_size = Vector2(0, 30)
		tb.add_theme_font_size_override("font_size", 12)
		if keep_slot == gs_slot:
			tb.modulate = ACCENT
		tabs.add_child(tb)
	v.add_child(HSeparator.new())
	# current attachment options
	var slot_def: Dictionary = Data.ATTACHMENTS[gs_slot]
	for key in slot_def["order"]:
		var a: Dictionary = slot_def[key]
		if not Settings.fits(gs_wid, gs_slot, str(key)):
			continue
		var cur: String = Settings.att(gs_wid, gs_slot)
		var keep_key: String = str(key)
		v.add_child(_card(str(a["name"]), str(a["desc"]) + ("   -  EQUIPPED" if keep_key == cur else ""), keep_key == cur, func():
			Settings.set_att(gs_wid, gs_slot, keep_key)
			main.sfx.click()
			main.refresh_menu_actor()
			menu_gunsmith()))
	v.add_child(_lbl("Modifications apply to both online and offline matches.", 12, TXT_DIM))
	_refresh_preview()
	preview_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS

# --- settings ------------------------------------------------------------

var settings_tab := 0

func menu_settings() -> void:
	main.sfx.open()
	var v := _open_panel(0.60, "SETTINGS")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	for i in ["GAMEPLAY", "GRAPHICS", "AUDIO", "CONTROLS"].size():
		var name_t: String = ["GAMEPLAY", "GRAPHICS", "AUDIO", "CONTROLS"][i]
		var tb := _btn(name_t, func():
			settings_tab = ["GAMEPLAY", "GRAPHICS", "AUDIO", "CONTROLS"].find(name_t)
			menu_settings(), false)
		tb.custom_minimum_size = Vector2(140, 36)
		if i == settings_tab:
			tb.modulate = ACCENT
		tabs.add_child(tb)
	v.add_child(HSeparator.new())
	match settings_tab:
		0:
			var hn := _row(v, "CALLSIGN")
			var ei := LineEdit.new()
			ei.text = str(Settings.getv("nick"))
			ei.max_length = 14
			ei.custom_minimum_size = Vector2(220, 34)
			ei.text_changed.connect(func(t: String):
				Settings.setk("nick", t))
			hn.add_child(ei)
			_slider(v, "MOUSE SENS", "sens", 0.2, 3.0, 0.05)
			_slider(v, "ADS SENS", "ads_sens", 0.3, 1.5, 0.05)
			_slider(v, "FIELD OF VIEW", "fov", 65.0, 110.0, 1.0)
			_slider(v, "SCREEN SHAKE", "shake", 0.0, 2.0, 0.1)
			_slider(v, "CROSSHAIR SIZE", "cross_size", 0.5, 2.0, 0.1)
			_toggle(v, "MINIMAP", "minimap")
			_toggle(v, "DAMAGE NUMBERS", "dmgnums")
		1:
			_choices(v, "QUALITY", ["LOW", "MEDIUM", "HIGH"], int(Settings.getv("quality")), func(i: int):
				Settings.setk("quality", i)
				main.on_setting("quality")
				menu_settings())
			_toggle(v, "SHADOWS", "shadows")
			_toggle(v, "FULLSCREEN", "fullscreen")
			_toggle(v, "V-SYNC", "vsync")
			_toggle(v, "SHOW FPS", "show_fps")
			var hf := _row(v, "FPS CAP")
			_choices_row(hf, ["OFF", "60", "120", "144"], [0, 60, 120, 144].find(int(Settings.getv("fps_cap"))), func(i: int):
				Settings.setk("fps_cap", [0, 60, 120, 144][i])
				main.on_setting("fps_cap")
				menu_settings())
		2:
			_slider(v, "MASTER VOLUME", "vol_master", 0.0, 1.0, 0.05, func(v2: float): return "%d%%" % int(v2 * 100))
			_slider(v, "SFX VOLUME", "vol_sfx", 0.0, 1.5, 0.05, func(v2: float): return "%d%%" % int(v2 * 100))
			v.add_child(_lbl("Volume changes apply instantly - test with any click or shot.", 13, TXT_DIM))
		3:
			v.add_child(_lbl("Click a binding, then press the new key.", 14, ACCENT))
			for action in Settings.DEFAULT_KEYS.keys():
				var hk := HBoxContainer.new()
				v.add_child(hk)
				var l := _lbl(str(Settings.KEY_LABELS[action]), 14, TXT_DIM)
				l.custom_minimum_size = Vector2(190, 0)
				hk.add_child(l)
				var act: String = action
				var kb := _btn(OS.get_keycode_string(int(Settings.K[action])), func():
					Settings.rebind_wait = act
					main.ui.toast("Press a key for '%s'" % Settings.KEY_LABELS[act]), false)
				kb.custom_minimum_size = Vector2(150, 32)
				hk.add_child(kb)

# --- online --------------------------------------------------------------

func menu_online_page() -> void:
	main.sfx.open()
	var v := _open_panel(0.58, "ONLINE  -  PRIVATE MATCH")
	status_label.text = "Host opens UDP 7070 (UPnP auto-forward). Friends join by IP - same wifi works with the LAN address."
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	var host_col := VBoxContainer.new()
	host_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(host_col)
	_section(host_col, "HOST A MATCH")
	host_col.add_child(_lbl("Start a match your friends can join. Your addresses:", 14, TXT_DIM))
	var ip_lbl := _lbl("LAN:  " + Net.local_addresses(), 15, Color.WHITE)
	ip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host_col.add_child(ip_lbl)
	var go := _btn("OPEN LOBBY", func(): main.host_game(), true)
	go.custom_minimum_size = Vector2(320, 56)
	host_col.add_child(go)
	host_col.add_child(_lbl("After the lobby opens your public IP is shown in the status line - send it to your friends.", 12, TXT_DIM))
	var join_col := VBoxContainer.new()
	join_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(join_col)
	_section(join_col, "JOIN A MATCH")
	join_col.add_child(_lbl("Enter the host's address (IP or host:port):", 14, TXT_DIM))
	var ei := LineEdit.new()
	ei.placeholder_text = "e.g.  87.12.34.56  or  192.168.1.20"
	ei.custom_minimum_size = Vector2(360, 40)
	join_col.add_child(ei)
	var go2 := _btn("CONNECT", func():
		main.join_game_str(ei.text.strip_edges()))
	go2.custom_minimum_size = Vector2(320, 56)
	join_col.add_child(go2)
	join_col.add_child(_lbl("Both players must run the SAME version of the game. The host picks the map and mode.", 12, TXT_DIM))

# --- shared widgets ------------------------------------------------------

func _card(txt: String, sub: String, sel: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 64)
	b.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.20, 0.14, 0.06, 0.95) if sel else PANEL_2
	sb.border_color = ACCENT if sel else Color(1, 1, 1, 0.12)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(10)
	b.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate()
	sbh.bg_color = Color(0.16, 0.12, 0.06, 0.95)
	sbh.border_color = ACCENT
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sb.duplicate())
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 12
	vb.offset_top = 6
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)
	vb.add_child(_lbl(txt, 16, Color.WHITE if sel else Color(0.85, 0.86, 0.88)))
	vb.add_child(_lbl(sub, 11, TXT_DIM))
	b.pressed.connect(func():
		cb.call())
	return b

func _row(parent: Control, label: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	parent.add_child(h)
	var l := _lbl(label, 16, TXT_DIM)
	l.custom_minimum_size = Vector2(190, 0)
	h.add_child(l)
	return h

func _slider(parent: Control, label: String, key: String, lo: float, hi: float, step: float, fmt: Callable = Callable()) -> void:
	var h := _row(parent, label)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Settings.getv(key))
	s.custom_minimum_size = Vector2(240, 24)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(s)
	var val := _lbl(str(s.value), 15, Color.WHITE)
	val.custom_minimum_size = Vector2(80, 0)
	h.add_child(val)
	s.value_changed.connect(func(v: float):
		Settings.setk(key, v)
		main.on_setting(key)
		val.text = fmt.call(v) if fmt.is_valid() else str(v))

func _toggle(parent: Control, label: String, key: String) -> void:
	var h := _row(parent, label)
	var c := CheckButton.new()
	c.button_pressed = bool(Settings.getv(key))
	c.toggled.connect(func(on: bool):
		Settings.setk(key, on)
		main.on_setting(key))
	h.add_child(c)

func _choices(parent: Control, label: String, opts: Array, idx: int, cb: Callable) -> void:
	var h := _row(parent, label)
	_choices_row(h, opts, idx, cb)

func _choices_row(h: HBoxContainer, opts: Array, idx: int, cb: Callable) -> void:
	for i in opts.size():
		var b := _btn(str(opts[i]), func(): cb.call(i), false)
		b.custom_minimum_size = Vector2(130, 36)
		if i == idx:
			b.modulate = ACCENT
		h.add_child(b)

func _clear(n: Node) -> void:
	for c in n.get_children():
		c.queue_free()

# ---------------------------------------------------------------- hud

func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	draw_layer = Control.new()
	draw_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	draw_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw_layer.draw.connect(_on_draw)
	hud.add_child(draw_layer)
	# top-center score chips
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.offset_top = 14
	top.offset_bottom = 62
	top.offset_left = -260
	top.offset_right = 260
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	hud.add_child(top)
	score_a_label = _lbl("0", 30, TEAM_UI[0])
	score_b_label = _lbl("0", 30, TEAM_UI[1])
	timer_label = _lbl("10:00", 22, Color.WHITE)
	ffa_label = _lbl("", 20, Color.WHITE)
	top.add_child(score_a_label)
	var sep := _lbl(":", 26, TXT_DIM)
	top.add_child(sep)
	top.add_child(score_b_label)
	top.add_child(Control.new())
	var tsep := Control.new()
	tsep.custom_minimum_size = Vector2(18, 0)
	top.add_child(tsep)
	top.add_child(timer_label)
	top.add_child(ffa_label)
	# killfeed top-right
	feed_box = VBoxContainer.new()
	feed_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	feed_box.offset_left = -440
	feed_box.offset_top = 14
	feed_box.offset_right = -16
	feed_box.offset_bottom = 220
	feed_box.alignment = BoxContainer.ALIGNMENT_END
	hud.add_child(feed_box)
	# score pops
	pop_box = VBoxContainer.new()
	pop_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	pop_box.offset_top = -260
	pop_box.offset_bottom = -120
	pop_box.offset_left = -260
	pop_box.offset_right = 260
	pop_box.alignment = BoxContainer.ALIGNMENT_END
	hud.add_child(pop_box)
	# toast
	toast_label = _lbl("", 18, ACCENT)
	toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_label.offset_top = 66
	toast_label.offset_bottom = 100
	toast_label.offset_left = -340
	toast_label.offset_right = 340
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(toast_label)
	# UAV indicator
	uav_label = _lbl("UAV ONLINE", 15, Color(0.4, 0.9, 0.5))
	uav_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	uav_label.offset_left = -440
	uav_label.offset_top = 200
	uav_label.offset_right = -16
	uav_label.offset_bottom = 224
	uav_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(uav_label)
	# domination flags
	for i in 3:
		var fl := _lbl("", 15, Color.WHITE)
		fl.set_anchors_preset(Control.PRESET_TOP_LEFT)
		fl.offset_top = 206 + i * 24
		fl.offset_bottom = 226 + i * 24
		fl.offset_left = 16
		fl.offset_right = 300
		hud.add_child(fl)
		flag_labels.append(fl)
	# streak slots bottom-center
	var srow := HBoxContainer.new()
	srow.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	srow.offset_top = -64
	srow.offset_bottom = -14
	srow.offset_left = -220
	srow.offset_right = 220
	srow.alignment = BoxContainer.ALIGNMENT_CENTER
	srow.add_theme_constant_override("separation", 10)
	hud.add_child(srow)
	for i in Data.STREAKS.size():
		var slot := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.45)
		sb.set_content_margin_all(6)
		slot.add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		slot.add_child(v)
		var name_l := _lbl(str(Data.STREAKS[i]["name"]), 12, TXT_DIM)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(name_l)
		var key_l := _lbl(str(Data.STREAKS[i]["need"]), 14, TXT_DIM)
		key_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(key_l)
		srow.add_child(slot)
		streak_slots.append({"panel": slot, "key": key_l, "name": name_l, "style": sb})
	# death overlay
	dead_panel = Control.new()
	dead_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	dead_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(dead_panel)
	var dv := VBoxContainer.new()
	dv.set_anchors_preset(Control.PRESET_CENTER)
	dv.offset_left = -260
	dv.offset_right = 260
	dv.offset_top = -80
	dv.alignment = BoxContainer.ALIGNMENT_CENTER
	dead_panel.add_child(dv)
	var dl := _lbl("K.I.A.", 52, Color(0.95, 0.3, 0.25))
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(dl)
	respawn_label = _lbl("", 20, Color.WHITE)
	respawn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(respawn_label)
	dead_panel.visible = false
	# scoreboard
	board = PanelContainer.new()
	_panel_style(board, Color(0.04, 0.05, 0.06, 0.94))
	board.set_anchors_preset(Control.PRESET_CENTER)
	board.offset_left = -330
	board.offset_right = 330
	board.offset_top = -240
	board.offset_bottom = 240
	hud.add_child(board)
	board_text = _lbl("", 16, Color.WHITE)
	board.add_child(board_text)
	board.visible = false
	# match end - wide bar in the bottom third, battlefield stays visible
	end_panel = PanelContainer.new()
	_panel_style(end_panel, Color(0.04, 0.05, 0.06, 0.96))
	end_panel.anchor_left = 0.0
	end_panel.anchor_right = 1.0
	end_panel.anchor_top = 1.0
	end_panel.anchor_bottom = 1.0
	end_panel.offset_left = 80
	end_panel.offset_right = -80
	end_panel.offset_top = -250
	end_panel.offset_bottom = -48
	hud.add_child(end_panel)
	var ev := HBoxContainer.new()
	ev.add_theme_constant_override("separation", 30)
	end_panel.add_child(ev)
	end_title = _lbl("VICTORY", 48, ACCENT)
	end_title.custom_minimum_size = Vector2(340, 0)
	ev.add_child(end_title)
	end_body = _lbl("", 17, Color.WHITE)
	end_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	end_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ev.add_child(end_body)
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 12)
	ev.add_child(brow)
	brow.add_child(_btn("REDEPLOY", func():
		end_panel.visible = false
		main.redeploy()))
	brow.add_child(_btn("MAIN MENU", func():
		end_panel.visible = false
		main.leave_match()))
	end_panel.visible = false
	# bottom-left health
	var hpanel := PanelContainer.new()
	_panel_style(hpanel, Color(0, 0, 0, 0.45))
	hpanel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hpanel.offset_left = 16
	hpanel.offset_top = -86
	hpanel.offset_bottom = -16
	hud.add_child(hpanel)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 4)
	hpanel.add_child(hv)
	nick_label = _lbl("", 14, TXT_DIM)
	hv.add_child(nick_label)
	hp_bar = ProgressBar.new()
	hp_bar.min_value = 0
	hp_bar.max_value = 100
	hp_bar.value = 100
	hp_bar.show_percentage = false
	hp_bar.custom_minimum_size = Vector2(230, 16)
	hv.add_child(hp_bar)
	# bottom-right ammo
	var apanel := PanelContainer.new()
	_panel_style(apanel, Color(0, 0, 0, 0.45))
	apanel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	apanel.offset_left = -250
	apanel.offset_right = -16
	apanel.offset_top = -104
	apanel.offset_bottom = -16
	hud.add_child(apanel)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 0)
	apanel.add_child(av)
	weapon_label = _lbl("", 13, TXT_DIM)
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	av.add_child(weapon_label)
	var arow := HBoxContainer.new()
	arow.alignment = BoxContainer.ALIGNMENT_END
	av.add_child(arow)
	ammo_mag_label = _lbl("30", 34, Color.WHITE)
	arow.add_child(ammo_mag_label)
	ammo_res_label = _lbl("  |  150", 20, TXT_DIM)
	arow.add_child(ammo_res_label)
	gren_label = _lbl("FRAG x2   -   Q SWAP", 12, TXT_DIM)
	gren_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	av.add_child(gren_label)
	# fps
	fps_label = _lbl("", 13, TXT_DIM)
	fps_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fps_label.offset_left = -110
	fps_label.offset_top = -30
	hud.add_child(fps_label)
	hud.visible = false

func hud_show() -> void:
	hud.visible = true
	menu.visible = false

func menu_show() -> void:
	hud.visible = false
	menu_root()
	menu.visible = true
	end_panel.visible = false
	board.visible = false
	dead_panel.visible = false

func set_dead(on: bool) -> void:
	dead_panel.visible = on

func set_ammo(mag: int, res: int, wname: String, gren: int) -> void:
	ammo_mag_label.text = str(mag)
	ammo_res_label.text = "  |  %d" % res
	weapon_label.text = wname
	gren_label.text = "FRAG x%d   -   Q SWAP" % gren

func set_scope(on: bool) -> void:
	scope_on = on

func toast(text: String) -> void:
	toast_label.text = text
	var tw := create_tween()
	tw.tween_property(toast_label, "modulate:a", 1.0, 0.1)
	tw.tween_interval(2.2)
	tw.tween_property(toast_label, "modulate:a", 0.0, 0.5)

func feed(kind: int, text: String) -> void:
	var l := _lbl(text, 14, Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	match kind:
		0:
			l.add_theme_color_override("font_color", TEAM_UI[0])
		1:
			l.add_theme_color_override("font_color", TEAM_UI[1])
		2:
			l.add_theme_color_override("font_color", Color(0.9, 0.75, 0.3))
		3:
			l.add_theme_color_override("font_color", Color(0.55, 0.9, 0.55))
	feed_box.add_child(l)
	if feed_box.get_child_count() > 6:
		feed_box.get_child(0).queue_free()
	var tw := create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)

func killpop(points: int, text: String) -> void:
	var l := _lbl("+%d  %s" % [points, text], 22, Color(1.0, 0.85, 0.4))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pop_box.add_child(l)
	if pop_box.get_child_count() > 4:
		pop_box.get_child(0).queue_free()
	var tw := create_tween()
	tw.tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.5)
	tw.tween_callback(l.queue_free)

func hitmarker(hs: bool) -> void:
	hit_t = 0.18
	hit_hs = hs

func hurt_from(from_pos: Vector3, my_pos: Vector3, my_yaw: float) -> void:
	hurt_t = 0.5
	var d := from_pos - my_pos
	hurt_dirs.append(atan2(d.x, d.z) - my_yaw)

func match_end(win: bool, title: String, body: String) -> void:
	end_title.text = title
	end_title.add_theme_color_override("font_color", ACCENT if win else Color(0.9, 0.35, 0.3))
	end_body.text = body
	end_panel.visible = true
	board.visible = false

func set_respawn(t: float, killer: String) -> void:
	respawn_label.text = "Eliminated by %s   -   redeploy in %0.1f s" % [killer, maxf(t, 0.0)]

func scoreboard(rows: Array, teams: bool, score_a: int, score_b: int, mode_name: String) -> void:
	board.visible = true
	var s := ""
	if teams:
		s += "%s   TASKFORCE %d  -  %d OPFOR\n\n" % [mode_name, score_a, score_b]
	else:
		s += "%s\n\n" % mode_name
	if teams:
		for t in 2:
			s += "%s\n" % ("TASKFORCE" if t == 0 else "OPFOR")
			s += "NAME                    K    D\n"
			for r in rows:
				if int(r[2]) == t:
					s += "%-22s %3d  %3d\n" % [str(r[1]), int(r[3]), int(r[4])]
			s += "\n"
	else:
		s += "NAME                    K    D\n"
		for r in rows:
			s += "%-22s %3d  %3d\n" % [str(r[1]), int(r[3]), int(r[4])]
	board_text.text = s

func scoreboard_hide() -> void:
	board.visible = false

# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	if hit_t > 0.0:
		hit_t -= delta
	if hurt_t > 0.0:
		hurt_t -= delta
	if loadout_open and preview_gun != null and is_instance_valid(preview_gun):
		preview_yaw += delta * 0.55
		preview_gun.rotation.y = preview_yaw
	if not hud.visible or main == null or main.state != main.ST_PLAY:
		return
	var me = main.me
	if me == null:
		return
	main.update_scores()
	hp_bar.value = maxf(me.hp, 0.0)
	hp_bar.modulate = Color(1, 1, 1) if me.hp > 35.0 else Color(1.6, 0.5, 0.4)
	nick_label.text = "%s  -  %d K / %d D" % [me.nick, me.kills, me.deaths]
	draw_layer.queue_redraw()
	if Settings.getv("show_fps"):
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	else:
		fps_label.text = ""
	# scoreboard key
	if Input.is_key_pressed(int(Settings.K.get("scoreboard", KEY_TAB))):
		if not board_visible:
			board_visible = true
			main.ui_scoreboard_request()
	elif board_visible:
		board_visible = false
		scoreboard_hide()
	# streak slots
	var armed: Dictionary = main.streaks_armed()
	for i in streak_slots.size():
		var slot: Dictionary = streak_slots[i]
		var ok: bool = armed.get(i, false)
		slot["style"].bg_color = Color(0.35, 0.22, 0.05, 0.75) if ok else Color(0, 0, 0, 0.45)
		var sl: PanelContainer = slot["panel"]
		sl.add_theme_stylebox_override("panel", slot["style"])
		var kl: Label = slot["key"]
		kl.text = "%s  (%d)" % ["KEY %d" % (i + 3), int(Data.STREAKS[i]["need"])] if ok else str(Data.STREAKS[i]["need"])
		kl.add_theme_color_override("font_color", ACCENT if ok else TXT_DIM)
	# uav
	var uav: bool = main.uav_active_for(me)
	uav_label.visible = uav
	# dom flags
	if main.mode_id == "dom":
		for i in 3:
			var fl: Label = flag_labels[i]
			var owner: int = int(main.flag_owners[i])
			fl.text = "%s  %s" % ["ABC"[i], "TASKFORCE" if owner == 0 else ("OPFOR" if owner == 1 else "NEUTRAL")]
			fl.add_theme_color_override("font_color", TEAM_UI[owner] if owner >= 0 else Color(0.7, 0.7, 0.7))
	else:
		for fl in flag_labels:
			fl.text = ""

func _on_draw() -> void:
	if not hud.visible or main == null:
		return
	var me = main.me
	if me == null:
		return
	var vp := draw_layer.size
	# damage vignette
	if hurt_t > 0.0:
		var a := clampf(hurt_t, 0.0, 0.5) * 0.9
		draw_layer.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.7, 0.05, 0.05, a * 0.25), false, 30.0)
	# low hp pulse
	if me.alive and me.hp < 35.0:
		var pulse := 0.10 + 0.06 * sin(Time.get_ticks_msec() / 120.0)
		draw_layer.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.8, 0.05, 0.05, pulse), false, 40.0)
	# crosshair
	if me.alive and not scope_on:
		var cx := vp.x * 0.5
		var cy := vp.y * 0.5
		var s := spread_px * float(Settings.getv("cross_size"))
		var col := Color(1, 1, 1, 0.85)
		var th := 2.0
		var ln := 8.0
		draw_layer.draw_line(Vector2(cx - s - ln, cy), Vector2(cx - s, cy), col, th)
		draw_layer.draw_line(Vector2(cx + s, cy), Vector2(cx + s + ln, cy), col, th)
		draw_layer.draw_line(Vector2(cx, cy - s - ln), Vector2(cx, cy - s), col, th)
		draw_layer.draw_line(Vector2(cx, cy + s), Vector2(cx, cy + s + ln), col, th)
		draw_layer.draw_circle(Vector2(cx, cy), 1.6, col)
	# hitmarker
	if hit_t > 0.0:
		var c := vp * 0.5
		var g := 7.0
		var w := 2.5
		var col2 := Color(1.0, 0.95, 0.4) if hit_hs else Color(1, 1, 1, 0.9)
		var al := hit_t / 0.18
		col2.a = al
		for off in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_layer.draw_line(c + off * g, c + off * (g + 7.0), col2, w)
	# scope overlay - picture-in-picture: the zoomed SubViewport is drawn
	# ONLY inside the lens circle; the world outside stays unzoomed.
	if scope_on:
		var c2 := vp * 0.5
		var r := minf(vp.x, vp.y) * 0.46
		var dmax := 0.0
		for corner in [Vector2.ZERO, Vector2(vp.x, 0), Vector2(0, vp.y), vp]:
			dmax = maxf(dmax, (corner - c2).length())
		var seg := 56
		# lens image
		var tex: Texture2D = null
		if main.scope_vp != null and is_instance_valid(main.scope_vp):
			tex = main.scope_vp.get_texture()
		if tex != null:
			var lens_pts := PackedVector2Array()
			var lens_uvs := PackedVector2Array()
			var lens_cols := PackedColorArray()
			for i in seg + 1:
				var a := TAU * float(i) / float(seg)
				var dir := Vector2(cos(a), sin(a))
				lens_pts.append(c2 + dir * r)
				lens_uvs.append(Vector2(0.5, 0.5) + dir * 0.5)
				lens_cols.append(Color(1, 1, 1, 1))
			draw_layer.draw_polygon(lens_pts, lens_cols, lens_uvs, tex)
		else:
			draw_layer.draw_circle(c2, r, Color(0.02, 0.03, 0.03))
		# black tube outside the lens
		var black := Color(0.012, 0.012, 0.014, 1.0)
		var ro := dmax * 1.05
		var pts_in: Array = []
		var pts_out: Array = []
		for i in seg + 1:
			var a := TAU * float(i) / float(seg)
			pts_in.append(c2 + Vector2(cos(a), sin(a)) * r)
			pts_out.append(c2 + Vector2(cos(a), sin(a)) * ro)
		for i in seg:
			var quad: PackedVector2Array = [pts_in[i], pts_out[i], pts_out[i + 1], pts_in[i + 1]]
			draw_layer.draw_polygon(quad, PackedColorArray([black, black, black, black]))
		# glass shading: vignette, glare, rim light
		draw_layer.draw_arc(c2, r - 1.0, 0.0, TAU, 72, Color(0.01, 0.01, 0.012, 0.85), 6.0)
		draw_layer.draw_arc(c2, r * 0.94, 0.0, TAU, 72, Color(0.0, 0.0, 0.0, 0.35), r * 0.055)
		draw_layer.draw_arc(c2, r * 0.985, 0.0, TAU, 72, Color(0.45, 0.55, 0.58, 0.28), 1.8)
		draw_layer.draw_arc(c2, r * 0.80, -2.4, -0.9, 24, Color(0.85, 0.95, 1.0, 0.07), r * 0.10)
		draw_layer.draw_arc(c2, r * 0.62, -2.1, -1.4, 16, Color(0.9, 0.97, 1.0, 0.05), r * 0.05)
		# mil-dot reticle
		var ret := Color(0.02, 0.02, 0.02, 0.95)
		draw_layer.draw_line(c2 + Vector2(-r, 0), c2 + Vector2(r, 0), ret, 1.6)
		draw_layer.draw_line(c2 + Vector2(0, -r), c2 + Vector2(0, r), ret, 1.6)
		draw_layer.draw_line(c2 + Vector2(-r, 0), c2 + Vector2(-r * 0.62, 0), ret, 4.0)
		draw_layer.draw_line(c2 + Vector2(r * 0.62, 0), c2 + Vector2(r, 0), ret, 4.0)
		draw_layer.draw_line(c2 + Vector2(0, r * 0.62), c2 + Vector2(0, r), ret, 4.0)
		for k in 4:
			var md := r * (0.16 + 0.13 * float(k))
			draw_layer.draw_circle(c2 + Vector2(-md, 0), 2.2, ret)
			draw_layer.draw_circle(c2 + Vector2(md, 0), 2.2, ret)
			draw_layer.draw_circle(c2 + Vector2(0, md), 2.2, ret)
			draw_layer.draw_line(c2 + Vector2(-7, md), c2 + Vector2(7, md), ret, 1.2)
		draw_layer.draw_circle(c2, 1.4, ret)
	# modern compass strip (top center)
	if me.alive and not scope_on:
		_draw_compass(me, vp)
	# minimap
	if bool(Settings.getv("minimap")):
		_draw_minimap(me)

func _draw_compass(me, vp: Vector2) -> void:
	var band_w := 460.0
	var cy := 26.0
	var cx := vp.x * 0.5
	var heading := wrapf(rad_to_deg(-me.yaw), 0.0, 360.0)
	draw_layer.draw_rect(Rect2(cx - band_w * 0.5 - 30.0, cy - 16.0, band_w + 60.0, 32.0), Color(0.03, 0.04, 0.05, 0.55))
	draw_layer.draw_rect(Rect2(cx - band_w * 0.5 - 30.0, cy - 16.0, band_w + 60.0, 32.0), Color(1, 1, 1, 0.12), false, 1.0)
	draw_layer.draw_rect(Rect2(cx - 1.0, cy - 18.0, 2.0, 6.0), Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.95))
	var names := {0.0: "N", 45.0: "NE", 90.0: "E", 135.0: "SE", 180.0: "S", 225.0: "SW", 270.0: "W", 315.0: "NW"}
	for d in range(-60, 75, 15):
		var deg := wrapf(heading + float(d), 0.0, 360.0)
		var snapped := roundf(deg / 15.0) * 15.0
		var diff := wrapf(snapped - heading, -180.0, 180.0)
		if absf(diff) > 65.0:
			continue
		var x := cx + diff / 65.0 * band_w * 0.5
		var big := is_equal_approx(fmod(snapped, 45.0), 0.0)
		var col := Color(1, 1, 1, 0.9) if big else Color(1, 1, 1, 0.4)
		draw_layer.draw_line(Vector2(x, cy + (2.0 if big else 7.0)), Vector2(x, cy + 12.0), col, 1.5 if big else 1.0)
		if big:
			draw_layer.draw_string(ThemeDB.fallback_font, Vector2(x - 8.0, cy - 3.0), str(names[snapped]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
	var hd := str(int(roundf(heading))) + "°"
	draw_layer.draw_string(ThemeDB.fallback_font, Vector2(cx + band_w * 0.5 + 38.0, cy + 5.0), hd, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.95))

func _draw_minimap(me) -> void:
	var origin := Vector2(16, 16)
	var msize := 178.0
	var half_world: float = main.world.size * 0.5
	var sc: float = msize / (half_world * 2.0)
	draw_layer.draw_rect(Rect2(origin, Vector2(msize, msize)), Color(0.03, 0.04, 0.05, 0.72))
	draw_layer.draw_rect(Rect2(origin, Vector2(msize, msize)), Color(1, 1, 1, 0.15), false, 1.0)
	# buildings
	for b in main.world.map_boxes:
		var r := Rect2(origin.x + (float(b[0]) - float(b[2]) * 0.5 + half_world) * sc, origin.y + (float(b[1]) - float(b[3]) * 0.5 + half_world) * sc, float(b[2]) * sc, float(b[3]) * sc)
		draw_layer.draw_rect(r, Color(0.5, 0.52, 0.55, 0.5))
	# flags
	if main.mode_id == "dom":
		for i in main.world.flag_defs.size():
			var fp: Vector3 = main.world.flag_defs[i]
			var pp := origin + Vector2((fp.x + half_world) * sc, (fp.z + half_world) * sc)
			var oc: int = int(main.flag_owners[i])
			var fc: Color = Color(0.75, 0.75, 0.75) if oc < 0 else TEAM_UI[oc]
			draw_layer.draw_circle(pp, 5.0, fc)
			draw_layer.draw_string(ThemeDB.fallback_font, pp + Vector2(-3, 4), "ABC"[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.BLACK)
	# soldiers
	var uav: bool = main.uav_active_for(me)
	for s in main.soldiers_list():
		if not s.alive or s.pid == me.pid:
			continue
		var friendly: bool = main.mode_teams and s.team == me.team
		if not friendly and not uav:
			var dist: float = s.global_position.distance_to(me.global_position)
			if dist > 26.0:
				continue
		var p := origin + Vector2((s.global_position.x + half_world) * sc, (s.global_position.z + half_world) * sc)
		p = p.clamp(origin + Vector2(3, 3), origin + Vector2(msize - 3, msize - 3))
		draw_layer.draw_circle(p, 3.4, TEAM_UI[s.team] if main.mode_teams else Color(0.9, 0.5, 0.2))
	# self arrow
	var mp := origin + Vector2((me.global_position.x + half_world) * sc, (me.global_position.z + half_world) * sc)
	mp = mp.clamp(origin + Vector2(4, 4), origin + Vector2(msize - 4, msize - 4))
	var dirv := Vector2(sin(me.yaw), -cos(me.yaw)) * 0.0
	var fwd := Vector2(-sin(me.yaw), -cos(me.yaw))
	draw_layer.draw_line(mp, mp + fwd * 8.0, Color(1, 1, 1), 2.0)
	draw_layer.draw_circle(mp, 3.0, Color(1, 1, 1))
	# hurt direction arrows
	if hurt_t <= 0.0:
		hurt_dirs.clear()
	for ang in hurt_dirs:
		var c := draw_layer.size * 0.5
		var a: float = float(ang) - PI * 0.5
		var p2 := c + Vector2(cos(a), sin(a)) * 130.0
		draw_layer.draw_circle(p2, 8.0, Color(0.9, 0.15, 0.1, clampf(hurt_t, 0.0, 0.5)))
