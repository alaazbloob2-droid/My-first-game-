extends CanvasLayer
# hud.gd - FRONTLINES UI. Diegetic-first: only pause/settings are floating 2D overlays.
# Everything else (hotbar, radio, prompts, shop/office/panels) is minimal modern flat UI. NO cyberpunk.

var game: Node = null
var joy_vec := Vector2.ZERO
var look_delta := Vector2.ZERO

var vignette: ColorRect
var flash: ColorRect
var crosshair: Control
var hotbar_box: HBoxContainer
var hot_slots: Array = []
var prompt: Label
var toast_box: VBoxContainer
var big_label: Label
var big_t := 0.0
var radio_box: VBoxContainer
var cut_box: Control
var cut_title: Label
var cut_text: Label
var cut_lines: Array = []
var cut_i := 0
var cut_choice_box: VBoxContainer
var pause_box: Control
var settings_box: Control
var inv_panel: Control
var inv_res: Label
var inv_grid: GridContainer
var shop_panel: Control
var shop_list: VBoxContainer
var office_panel: Control
var office_list: VBoxContainer
var touch_root: Control
var joy_zone: Control
var joy_knob: Control
var fps_label: Label
var hp_flash := 0.0
var heart_cd := 0.0
var _slot_styles: Array = []
var scheme_btn: Button
var fps_btn: Button

func build(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.color = Color(0, 0, 0, 0)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vignette)
	flash = ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1, 0.1, 0.05, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash)
	crosshair = Control.new()
	crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.draw.connect(_draw_cross)
	root.add_child(crosshair)
	prompt = _label(root, "", 20, Color(1, 1, 1, 0.95))
	prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.anchor_top = 0.72
	prompt.anchor_bottom = 0.72
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big_label = _label(root, "", 34, Color(1, 1, 1))
	big_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	big_label.anchor_top = 0.14
	big_label.anchor_bottom = 0.14
	big_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	big_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big_label.visible = false
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	toast_box.anchor_left = 0.72
	toast_box.anchor_right = 0.72
	toast_box.anchor_top = 0.2
	toast_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_box.alignment = BoxContainer.ALIGNMENT_END
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_box)
	radio_box = VBoxContainer.new()
	radio_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	radio_box.anchor_top = 0.55
	radio_box.anchor_bottom = 0.97
	radio_box.offset_left = 14
	radio_box.offset_right = 460
	radio_box.alignment = BoxContainer.ALIGNMENT_END
	radio_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(radio_box)
	_build_hotbar(root)
	_build_cutscene(root)
	_build_pause(root)
	_build_settings(root)
	_build_panels(root)
	_build_touch(root)
	fps_label = _label(root, "", 14, Color(0.8, 1, 0.8, 0.8))
	fps_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	fps_label.position = Vector2(10, 6)
	fps_label.visible = false

func _label(parent: Node, txt: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _style(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _btn(parent: Node, txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", _style(Color(0.08, 0.09, 0.1, 0.85)))
	b.add_theme_stylebox_override("hover", _style(Color(0.16, 0.2, 0.24, 0.9)))
	b.add_theme_stylebox_override("pressed", _style(Color(0.25, 0.35, 0.4, 0.95)))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

# ==================== HOTBAR ====================
func _build_hotbar(root: Control) -> void:
	hotbar_box = HBoxContainer.new()
	hotbar_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar_box.anchor_top = 1.0
	hotbar_box.offset_top = -86
	hotbar_box.offset_bottom = -36
	hotbar_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hotbar_box.add_theme_constant_override("separation", 6)
	hotbar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hotbar_box)
	for i in 9:
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(74, 48)
		var sb := _style(Color(0.05, 0.06, 0.07, 0.72))
		_slot_styles.append(sb)
		p.add_theme_stylebox_override("panel", sb)
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		var sel: int = i
		p.gui_input.connect(func(ev: InputEvent):
			if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed):
				game.hot_sel = sel
				refresh_hotbar()
				game.player.refresh_gun_model()
				game.player.aiming = false)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var name_l := _label(v, "-", 13, Color(1, 1, 1))
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var n_l := _label(v, "", 11, Color(0.8, 0.9, 1))
		n_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(v)
		hotbar_box.add_child(p)
		hot_slots.append({"panel": p, "name": name_l, "n": n_l})

func refresh_hotbar() -> void:
	if game == null:
		return
	for i in 9:
		var slot: Dictionary = hot_slots[i]
		var sb: StyleBoxFlat = _slot_styles[i]
		sb.bg_color = Color(0.25, 0.4, 0.3, 0.9) if i == game.hot_sel else Color(0.05, 0.06, 0.07, 0.72)
		slot["panel"].add_theme_stylebox_override("panel", sb)
		var idx: int = int(game.hotbar[i])
		if idx < 0 or idx >= game.inventory.size():
			slot["name"].text = "-"
			slot["n"].text = ""
			continue
		var it: Dictionary = game.inventory[idx]
		var label := _item_label(it)
		slot["name"].text = label[0]
		slot["n"].text = label[1]

func _item_label(it: Dictionary) -> Array:
	match it.get("kind", ""):
		"gun":
			var d: Dictionary = game.D.WEAPONS[it["id"]]
			return [d["name"].split(" ")[0].to_upper(), "%d/%d" % [it.get("mag", 0), int(game.ammo_pouch.get(d["ammo_type"], 0))]]
		"ammo_box":
			return ["AMMO", String(it.get("n", 0))]
		"medkit":
			return ["MEDKIT", String(it.get("n", 1))]
		"armor":
			return ["ARMOR PLATE", String(it.get("n", 1))]
		"vehicle":
			var v: Dictionary = game.D.VEHICLES[it["id"]]
			return [v["name"].split(" ")[0].to_upper(), "DEPLOY"]
	return ["?", ""]

# ==================== CUTSCENE ====================
func _build_cutscene(root: Control) -> void:
	cut_box = Control.new()
	cut_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	cut_box.visible = false
	root.add_child(cut_box)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.78)
	cut_box.add_child(dim)
	var bar_t := ColorRect.new()
	bar_t.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar_t.offset_bottom = 60
	bar_t.color = Color(0, 0, 0, 1)
	cut_box.add_child(bar_t)
	var bar_b := ColorRect.new()
	bar_b.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar_b.offset_top = -60
	bar_b.color = Color(0, 0, 0, 1)
	cut_box.add_child(bar_b)
	cut_title = _label(cut_box, "", 40, Color(1, 0.9, 0.6))
	cut_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	cut_title.anchor_top = 0.16
	cut_title.anchor_bottom = 0.16
	cut_title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cut_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cut_text = _label(cut_box, "", 26, Color(1, 1, 1))
	cut_text.set_anchors_preset(Control.PRESET_CENTER)
	cut_text.anchor_top = 0.42
	cut_text.anchor_bottom = 0.42
	cut_text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cut_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cut_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cut_text.custom_minimum_size = Vector2(860, 120)
	var hint := _label(cut_box, "TAP / CLICK TO CONTINUE", 16, Color(1, 1, 1, 0.55))
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.anchor_top = 0.9
	hint.anchor_bottom = 0.9
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cut_box.gui_input.connect(_cut_input)
	cut_choice_box = VBoxContainer.new()
	cut_choice_box.set_anchors_preset(Control.PRESET_CENTER)
	cut_choice_box.anchor_top = 0.62
	cut_choice_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cut_choice_box.add_theme_constant_override("separation", 10)
	cut_box.add_child(cut_choice_box)

func _cut_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		cut_advance()
	elif ev is InputEventScreenTouch and ev.pressed:
		cut_advance()

func cutscene_start(title: String, lines: Array) -> void:
	cut_lines = lines
	cut_i = 0
	cut_title.text = title
	cut_text.text = String(lines[0]) if lines.size() > 0 else ""
	cut_box.visible = true
	for c in cut_choice_box.get_children():
		c.queue_free()
	game.audio.sfx("ui_open", -6.0)

func cutscene_end() -> void:
	cut_box.visible = false
	for c in cut_choice_box.get_children():
		c.queue_free()

func cut_advance() -> void:
	if not cut_box.visible:
		return
	if choice_pending_active():
		return
	cut_i += 1
	if cut_i < cut_lines.size():
		cut_text.text = String(cut_lines[cut_i])
		game.audio.sfx("radio_beep", -10.0)
		return
	cutscene_end()
	game.story.cutscene = false
	game.story.story_idx += 1
	game.save_game.checkpoint()
	game.story.advance()

func choice_pending_active() -> bool:
	return game.story.choice_pending >= 0

func show_choice(options: Array) -> void:
	for c in cut_choice_box.get_children():
		c.queue_free()
	for i in options.size():
		var idx: int = i
		_btn(cut_choice_box, String(options[i]), func(): game.story.make_choice(idx))

# ==================== PAUSE / SETTINGS ====================
func _build_pause(root: Control) -> void:
	pause_box = Control.new()
	pause_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_box.visible = false
	root.add_child(pause_box)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.55)
	pause_box.add_child(dim)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 12)
	pause_box.add_child(v)
	var t := _label(v, "PAUSED", 40, Color(1, 1, 1))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn(v, "RESUME", func(): game.toggle_pause(false))
	_btn(v, "SAVE GAME", func():
		game.save_game.manual_save()
		game.hud.toast("GAME SAVED", Color(0.6, 1, 0.6)))
	_btn(v, "SETTINGS", func(): settings_box.visible = true)
	_btn(v, "QUIT TO DESKTOP", func(): game.quit_game())

func _build_settings(root: Control) -> void:
	settings_box = Control.new()
	settings_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_box.visible = false
	root.add_child(settings_box)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.7)
	settings_box.add_child(dim)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 10)
	settings_box.add_child(v)
	var t := _label(v, "SETTINGS", 34, Color(1, 1, 1))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var scheme_btn_l := _btn(v, "", func():
		game.set_scheme("pc" if game.settings.control_scheme == "phone" else "phone")
		if scheme_btn != null:
			scheme_btn.text = "CONTROLS: " + game.settings.control_scheme.to_upper())
	scheme_btn = scheme_btn_l
	scheme_btn.text = "CONTROLS: " + game.settings.control_scheme.to_upper()
	var master_l := _label(v, "MASTER VOLUME", 16, Color(0.85, 0.9, 1))
	var master_s := HSlider.new()
	master_s.min_value = 0.0
	master_s.max_value = 1.0
	master_s.step = 0.05
	master_s.value = float(game.settings.volumes.get("master", 0.9))
	master_s.custom_minimum_size = Vector2(320, 24)
	master_s.value_changed.connect(func(val): 
		game.settings.volumes["master"] = val
		game.audio.volumes["master"] = val
		game.audio.apply_volumes()
		game.settings.save_settings())
	v.add_child(master_s)
	var music_l := _label(v, "MUSIC VOLUME", 16, Color(0.85, 0.9, 1))
	var music_s := HSlider.new()
	music_s.min_value = 0.0
	music_s.max_value = 1.0
	music_s.step = 0.05
	music_s.value = float(game.settings.volumes.get("music", 0.55))
	music_s.custom_minimum_size = Vector2(320, 24)
	music_s.value_changed.connect(func(val):
		game.settings.volumes["music"] = val
		game.audio.volumes["music"] = val
		game.audio.apply_volumes()
		game.settings.save_settings())
	v.add_child(music_s)
	var fps_btn_l := _btn(v, "", func():
		game.settings.show_fps = not game.settings.show_fps
		fps_label.visible = game.settings.show_fps
		if fps_btn != null:
			fps_btn.text = "FPS COUNTER: " + ("ON" if game.settings.show_fps else "OFF"))
	fps_btn = fps_btn_l
	fps_btn.text = "FPS COUNTER: " + ("ON" if game.settings.show_fps else "OFF")
	_btn(v, "BACK", func(): settings_box.visible = false)

# ==================== PANELS (inventory / shop / office) ====================
func _build_panels(root: Control) -> void:
	inv_panel = _panel_shell(root, "INVENTORY")
	inv_res = _label(inv_panel.get_node("V"), "", 18, Color(1, 0.95, 0.7))
	inv_grid = GridContainer.new()
	inv_grid.columns = 4
	inv_grid.add_theme_constant_override("h_separation", 8)
	inv_grid.add_theme_constant_override("v_separation", 8)
	inv_panel.get_node("V").add_child(inv_grid)
	shop_panel = _panel_shell(root, "QUARTERMASTER SHOP")
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(560, 420)
	shop_list = VBoxContainer.new()
	shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_list.add_theme_constant_override("separation", 6)
	sc.add_child(shop_list)
	shop_panel.get_node("V").add_child(sc)
	office_panel = _panel_shell(root, "COMMAND OFFICE")
	var sc2 := ScrollContainer.new()
	sc2.custom_minimum_size = Vector2(560, 380)
	office_list = VBoxContainer.new()
	office_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	office_list.add_theme_constant_override("separation", 6)
	sc2.add_child(office_list)
	office_panel.get_node("V").add_child(sc2)

func _panel_shell(root: Control, title: String) -> Control:
	var p := Control.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.visible = false
	root.add_child(p)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.6)
	p.add_child(dim)
	var v := VBoxContainer.new()
	v.name = "V"
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var t := _label(v, title, 30, Color(1, 0.95, 0.8))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn(v, "CLOSE", func(): open_panel(""))
	return p

func open_panel(name: String) -> void:
	inv_panel.visible = name == "inv"
	shop_panel.visible = name == "shop"
	office_panel.visible = name == "office"
	if name != "" or game.settings.control_scheme == "phone":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if name == "inv":
		refresh_inventory()
	elif name == "shop":
		refresh_shop()
	elif name == "office":
		refresh_office()
	if name != "":
		game.audio.sfx("ui_open", -8.0)

func refresh_inventory() -> void:
	inv_res.text = "COINS %d    MATERIALS %d    FUEL %d    AMMO STORES %d" % [
		game.coins, game.resources["materials"], game.resources["fuel"], game.resources["ammo"]]
	for c in inv_grid.get_children():
		c.queue_free()
	if game.inventory.is_empty():
		_label(inv_grid, "(empty)", 16, Color(1, 1, 1, 0.6))
	for i in game.inventory.size():
		var it: Dictionary = game.inventory[i]
		var lab := _item_label(it)
		var idx: int = i
		_btn(inv_grid, "%s x%s" % [lab[0], lab[1]], func(): game.assign_to_hotbar(idx))
	_label(inv_grid, "Tap an item to put it in the hotbar.", 14, Color(1, 1, 1, 0.55))

func refresh_shop() -> void:
	for c in shop_list.get_children():
		c.queue_free()
	_label(shop_list, "COINS: %d" % game.coins, 20, Color(1, 0.95, 0.7))
	_label(shop_list, "--- GUNS (Sgt. Braun) ---", 16, Color(0.8, 0.9, 1))
	for gid in game.D.GUN_ORDER:
		var d: Dictionary = game.D.WEAPONS[gid]
		if gid in game.owned_guns:
			_label(shop_list, "%s - OWNED" % d["name"], 16, Color(0.6, 1, 0.6))
		elif d["cost"] > 0 and not (gid in game.story_unlocks):
			_label(shop_list, "%s - LOCKED (story)" % d["name"], 16, Color(1, 1, 1, 0.4))
		else:
			var g2: String = gid
			_btn(shop_list, "BUY %s - %d coins" % [d["name"], d["cost"]], func(): game.buy_gun(g2))
	_label(shop_list, "--- AMMO ---", 16, Color(0.8, 0.9, 1))
	for at in game.D.AMMO_BUY:
		var at2: String = at
		_btn(shop_list, "%s x30 - %d coins" % [game.D.AMMO_NAMES[at], game.D.AMMO_BUY[at]], func(): game.buy_ammo(at2))
	_label(shop_list, "--- GEAR ---", 16, Color(0.8, 0.9, 1))
	_btn(shop_list, "Armor Plate (+50 armor) - 500 coins", func(): game.buy_armor())
	_btn(shop_list, "Hire Rifleman - %d coins" % game.D.SOLDIER_COST, func(): game.units.hire_soldier(false))
	_btn(shop_list, "Hire Medic - %d coins" % game.D.MEDIC_COST, func(): game.units.hire_soldier(true))
	_label(shop_list, "--- VEHICLE BOARD ---", 16, Color(0.8, 0.9, 1))
	refresh_vehicle_board()

func refresh_vehicle_board() -> void:
	if shop_list == null:
		return
	for c in shop_list.get_children():
		if c is Button and c.text.begins_with("ORDER"):
			c.queue_free()
	for vid in game.D.VEHICLES:
		var v: Dictionary = game.D.VEHICLES[vid]
		if not (vid in game.story_unlocks):
			_label(shop_list, "%s - LOCKED (story)" % v["name"], 16, Color(1, 1, 1, 0.4))
			continue
		var v2: String = vid
		_btn(shop_list, "ORDER %s - %d coins" % [v["name"], v["cost"]], func(): game.buy_vehicle(v2))

func refresh_office() -> void:
	for c in office_list.get_children():
		c.queue_free()
	_label(office_list, "SQUAD: %d / 24    RESEARCH LEVEL: %d" % [game.units.soldiers.size(), game.research], 18, Color(1, 0.95, 0.7))
	for i in game.units.soldiers.size():
		var s: Dictionary = game.units.soldiers[i]
		var si: int = i
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		office_list.add_child(row)
		var status := "DOWN" if s.get("downed", false) else ("DEAD" if not s.get("alive", false) else "%d HP" % int(s["hp"]))
		var vet_s := "VETERAN x%d" % s.get("vet", 0) if s.get("vet", 0) > 0 else "GREEN"
		_label(row, "%s  |  %s  |  %s  |  %s" % [s["name"], vet_s, status, s["role"].to_upper()], 16, Color(1, 1, 1))
		_btn(row, "ROLE >", func(): game.cycle_soldier_role(si))
	_label(office_list, "Roles: GARRISON patrols the base, FOLLOW sticks with you, RUNNER hauls ammo to turrets.", 14, Color(1, 1, 1, 0.55))
	if game.research < 2:
		_btn(office_list, "FUND DEFENSE RESEARCH (%d) - 1200 coins" % (game.research + 1), func(): game.buy_research())
	else:
		_label(office_list, "Research complete: all tier-3 defenses unlocked.", 16, Color(0.6, 1, 0.6))

# ==================== TOUCH CONTROLS ====================
var combat_btns: Array = []
var build_btns: Array = []
var joy_finger := -1

func _build_touch(root: Control) -> void:
	touch_root = Control.new()
	touch_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(touch_root)
	joy_zone = Control.new()
	joy_zone.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_zone.offset_left = 20
	joy_zone.offset_top = -300
	joy_zone.offset_right = 300
	joy_zone.offset_bottom = -20
	joy_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_root.add_child(joy_zone)
	var joy_bg := PanelContainer.new()
	joy_bg.custom_minimum_size = Vector2(190, 190)
	joy_bg.modulate = Color(1, 1, 1, 0.35)
	joy_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_bg.set_anchors_preset(Control.PRESET_CENTER)
	joy_bg.grow_horizontal = Control.GROW_DIRECTION_BOTH
	joy_bg.grow_vertical = Control.GROW_DIRECTION_BOTH
	joy_zone.add_child(joy_bg)
	joy_knob = PanelContainer.new()
	joy_knob.custom_minimum_size = Vector2(76, 76)
	joy_knob.modulate = Color(1, 1, 1, 0.5)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_knob.set_anchors_preset(Control.PRESET_CENTER)
	joy_knob.grow_horizontal = Control.GROW_DIRECTION_BOTH
	joy_knob.grow_vertical = Control.GROW_DIRECTION_BOTH
	joy_zone.add_child(joy_knob)
	combat_btns = [
		_mk_touch_btn("FIRE", "fire", Vector2(-170, -190), Vector2(124, 124)),
		_mk_touch_btn("ADS", "aim", Vector2(-70, -300), Vector2(84, 84)),
		_mk_touch_btn("JUMP", "jump", Vector2(-290, -80), Vector2(84, 84)),
		_mk_touch_btn("RLD", "reload", Vector2(-300, -200), Vector2(84, 84)),
		_mk_touch_btn("USE", "interact", Vector2(-410, -120), Vector2(84, 84)),
		_mk_touch_btn("BLD", "build_mode", Vector2(-410, -250), Vector2(84, 84)),
		_mk_touch_btn("BAG", "inventory", Vector2(-70, -410), Vector2(70, 70)),
	]
	build_btns = [
		_mk_touch_btn("PLACE", "fire", Vector2(-170, -190), Vector2(124, 124)),
		_mk_touch_btn("TYPE", "aim", Vector2(-70, -300), Vector2(84, 84)),
		_mk_touch_btn("ROT", "reload", Vector2(-300, -200), Vector2(84, 84)),
		_mk_touch_btn("EXIT", "build_mode", Vector2(-410, -250), Vector2(84, 84)),
	]
	for b in build_btns:
		b["node"].visible = false
	var pause_btn := _btn(touch_root, "II", func(): game.toggle_pause())
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.offset_left = -70
	pause_btn.offset_right = -14
	pause_btn.offset_top = 10
	pause_btn.offset_bottom = 60

func set_build_ui(on: bool) -> void:
	for b in combat_btns:
		b["node"].visible = not on
	for b in build_btns:
		b["node"].visible = on

func _mk_touch_btn(txt: String, action: String, pos: Vector2, sz: Vector2) -> Dictionary:
	var p := PanelContainer.new()
	p.custom_minimum_size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var normal := _style(Color(0.08, 0.1, 0.12, 0.5))
	p.add_theme_stylebox_override("panel", normal)
	var l := _label(p, txt, 20 if sz.x > 100 else 16, Color(1, 1, 1, 0.9))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.position = pos
	touch_root.add_child(p)
	return {"node": p, "action": action, "style": normal, "hi": _style(Color(0.25, 0.5, 0.55, 0.85)), "finger": -1}

func _touch_hit(p: Vector2) -> Dictionary:
	for b in combat_btns:
		if b["node"].visible and _btn_rect(b["node"]).has_point(p):
			return b
	for b in build_btns:
		if b["node"].visible and _btn_rect(b["node"]).has_point(p):
			return b
	return {}

func _btn_rect(b: Control) -> Rect2:
	return Rect2(b.global_position, b.size)

func _input(ev: InputEvent) -> void:
	if game == null or not touch_root.visible:
		return
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			if _in_joy(t.position):
				joy_finger = t.index
				_joy_update(t.position)
				get_viewport().set_input_as_handled()
				return
			var b := _touch_hit(t.position)
			if not b.is_empty() and int(b["finger"]) == -1:
				b["finger"] = t.index
				b["node"].add_theme_stylebox_override("panel", b["hi"])
				game.player.touch_press(String(b["action"]), true)
				get_viewport().set_input_as_handled()
		else:
			if t.index == joy_finger:
				joy_finger = -1
				joy_vec = Vector2.ZERO
				joy_knob.position = Vector2.ZERO
			else:
				for b in combat_btns:
					if int(b["finger"]) == t.index:
						b["finger"] = -1
						b["node"].add_theme_stylebox_override("panel", b["style"])
						game.player.touch_press(String(b["action"]), false)
				for b in build_btns:
					if int(b["finger"]) == t.index:
						b["finger"] = -1
						b["node"].add_theme_stylebox_override("panel", b["style"])
						game.player.touch_press(String(b["action"]), false)
	elif ev is InputEventScreenDrag:
		var dr := ev as InputEventScreenDrag
		if dr.index == joy_finger:
			_joy_update(dr.position)

func _in_joy(p: Vector2) -> bool:
	var r := Rect2(joy_zone.global_position, joy_zone.size)
	return r.has_point(p)

func _joy_update(p: Vector2) -> void:
	var c := joy_zone.global_position + joy_zone.size * 0.5
	var v := (p - c)
	if v.length() > 80.0:
		v = v.normalized() * 80.0
	joy_vec = v / 80.0
	joy_knob.position = joy_zone.size * 0.5 + v - joy_knob.size * 0.5

# ==================== API ====================
func toast(msg: String, col: Color = Color(1, 1, 1)) -> void:
	var l := _label(toast_box, msg, 18, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)
	if toast_box.get_child_count() > 6:
		toast_box.get_child(0).queue_free()

func big_alert(text: String, col: Color = Color(1, 1, 1)) -> void:
	big_label.text = text
	big_label.add_theme_color_override("font_color", col)
	big_label.visible = true
	big_t = 3.2

func radio_line(line: String) -> void:
	game.audio.sfx("radio_beep", -10.0)
	var l := _label(radio_box, "📻 " + line, 15, Color(0.85, 1, 0.9))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(440, 0)
	var tw := create_tween()
	tw.tween_interval(9.0)
	tw.tween_property(l, "modulate:a", 0.0, 2.0)
	tw.tween_callback(l.queue_free)
	while radio_box.get_child_count() > 4:
		radio_box.get_child(0).queue_free()

func set_prompt(text: String) -> void:
	prompt.text = text

func damage_flash() -> void:
	hp_flash = minf(hp_flash + 0.45, 0.85)

func toggle_pause(on := true) -> void:
	var target := (not get_tree().paused) if on == true else false
	get_tree().paused = target
	pause_box.visible = target
	if not target:
		settings_box.visible = false
	game.audio.sfx("ui_click", -8.0)

func tick(delta: float) -> void:
	if big_t > 0.0:
		big_t -= delta
		if big_t <= 0.0:
			big_label.visible = false
	if game.player != null:
		hp_flash = maxf(0.0, hp_flash - delta * 1.2)
		var low_hp: float = clampf(1.0 - game.player.health / 100.0, 0.0, 1.0)
		var low_a: float = maxf(hp_flash, low_hp * 0.35)
		vignette.color = Color(0.25, 0, 0, low_a)
		flash.color = Color(1, 0.1, 0.05, hp_flash * 0.35)
		heart_cd -= delta
		if game.player.health < 35.0 and heart_cd <= 0.0:
			heart_cd = 0.9
			game.audio.sfx("heartbeat", -6.0)
	crosshair.queue_redraw()
	if fps_label.visible:
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()

func _draw_cross() -> void:
	if cut_box.visible or pause_box.visible or inv_panel.visible or shop_panel.visible or office_panel.visible:
		return
	var vp_size := crosshair.size
	var c := vp_size * 0.5
	if game.player != null and game.player.holding_gun():
		var gap := 8.0
		var arm := 9.0
		var col := Color(1, 1, 1, 0.9)
		for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			crosshair.draw_line(c + dir * gap, c + dir * (gap + arm), col, 2.0)
		crosshair.draw_circle(c, 1.6, col)
	else:
		crosshair.draw_circle(c, 3.0, Color(1, 1, 1, 0.85))
