class_name GameSettings
extends RefCounted
## All user options, saved to user://panzerwagen.cfg.

const PATH := "user://panzerwagen.cfg"

var shadows := false
var glow := false
var effects_level := 1
var music_volume := 0.6
var sfx_volume := 0.9
var haptics := true
var aim_sensitivity := 1.0
var invert_y := false
var show_fps := false
var xray_replays := true
var player_tank := ""
var wins := 0

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	shadows = cfg.get_value("video", "shadows", shadows)
	glow = cfg.get_value("video", "glow", glow)
	effects_level = cfg.get_value("video", "effects_level", effects_level)
	music_volume = cfg.get_value("audio", "music_volume", music_volume)
	sfx_volume = cfg.get_value("audio", "sfx_volume", sfx_volume)
	haptics = cfg.get_value("input", "haptics", haptics)
	aim_sensitivity = cfg.get_value("input", "aim_sensitivity", aim_sensitivity)
	invert_y = cfg.get_value("input", "invert_y", invert_y)
	show_fps = cfg.get_value("debug", "show_fps", show_fps)
	xray_replays = cfg.get_value("gameplay", "xray_replays", xray_replays)
	player_tank = cfg.get_value("gameplay", "player_tank", player_tank)
	if not GameData.TANKS.has(player_tank):
		var order: Array = GameData.TANK_ORDER
		player_tank = "" if order.is_empty() else String(order[0])
	wins = cfg.get_value("gameplay", "wins", wins)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "shadows", shadows)
	cfg.set_value("video", "glow", glow)
	cfg.set_value("video", "effects_level", effects_level)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("input", "haptics", haptics)
	cfg.set_value("input", "aim_sensitivity", aim_sensitivity)
	cfg.set_value("input", "invert_y", invert_y)
	cfg.set_value("debug", "show_fps", show_fps)
	cfg.set_value("gameplay", "xray_replays", xray_replays)
	cfg.set_value("gameplay", "player_tank", player_tank)
	cfg.set_value("gameplay", "wins", wins)
	cfg.save(PATH)
