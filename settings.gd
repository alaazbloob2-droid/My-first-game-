extends Node

const SETTINGS_PATH := "user://sunset_city_settings.cfg"
const SAVE_PATH := "user://sunset_city_save.cfg"

const DEFAULTS := {
	"graphics_draw_distance": 2,
	"graphics_traffic": 2,
	"graphics_effects": true,
	"graphics_shadows": false,
	"graphics_fps_cap": 60,
	"graphics_ui_scale": 1.0,
	"graphics_resolution_scale": 1.0,
	"audio_master": 0.8,
	"audio_engine": 0.72,
	"audio_music": 0.7,
	"audio_effects": 0.9,
	"radio": 1,
	"control_mode": 0,
	"tilt_sensitivity": 1.0,
	"touch_layout": 0,
	"camera_shake": 1.0,
	"camera_distance": 1.0,
	"minimap_rotate": true,
	"time_speed": 1.0,
	"show_fps": false,
	"nickname": "Driver",
}

var opts := {}

var save_data := {
	"money": 3500,
	"xp": 0,
	"owned": {"beater": {"tune": {}, "paint": -1, "rims": 0, "spoiler": -1, "underglow": -1, "tint": 0, "upgrades": {}}},
	"current_car": "beater",
	"story_chapter": 0,
	"done_missions": {},
	"best_times": {},
	"fast_travel": ["downtown"],
	"records": {"top_speed": 0.0, "longest_air": 0.0, "best_drift": 0, "total_distance": 0.0},
}

var xp_level := 1
var xp_into_level := 0
var xp_needed := 500

func _ready() -> void:
	opts = DEFAULTS.duplicate()
	_load_settings()
	_load_save()

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for key in DEFAULTS.keys():
		if cfg.has_section_key("opts", key):
			opts[key] = cfg.get_value("opts", key, DEFAULTS[key])

func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in opts.keys():
		cfg.set_value("opts", key, opts[key])
	cfg.save(SETTINGS_PATH)

func set_opt(key: String, value) -> void:
	opts[key] = value
	save_settings()

func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	if cfg.has_section("save"):
		for key in save_data.keys():
			if cfg.has_section_key("save", key):
				save_data[key] = cfg.get_value("save", key, save_data[key])
	_recompute_xp()

func save_game() -> void:
	var cfg := ConfigFile.new()
	for key in save_data.keys():
		cfg.set_value("save", key, save_data[key])
	cfg.save(SAVE_PATH)

func reset_progress() -> void:
	save_data = {
		"money": 3500,
		"xp": 0,
		"owned": {"beater": {"tune": {}, "paint": -1, "rims": 0, "spoiler": -1, "underglow": -1, "tint": 0, "upgrades": {}}},
		"current_car": "beater",
		"story_chapter": 0,
		"done_missions": {},
		"best_times": {},
		"fast_travel": ["downtown"],
		"records": {"top_speed": 0.0, "longest_air": 0.0, "best_drift": 0, "total_distance": 0.0},
	}
	save_game()
	_recompute_xp()

func money() -> int:
	return int(save_data["money"])

func add_money(amount: int) -> void:
	save_data["money"] = int(save_data["money"]) + amount
	save_game()

func add_xp(amount: int) -> bool:
	var leveled := false
	save_data["xp"] = int(save_data["xp"]) + amount
	var old_level := xp_level
	_recompute_xp()
	if xp_level > old_level:
		leveled = true
	save_game()
	return leveled

func _recompute_xp() -> void:
	var total := int(save_data["xp"])
	var level := 1
	var need := 500
	var total_need := 0
	while total >= total_need + need and level < 50:
		total_need += need
		level += 1
		need = 500 + level * 250
	xp_level = level
	xp_needed = need
	xp_into_level = total - total_need

func owns_car(car_id: String) -> bool:
	return save_data["owned"].has(car_id)

func get_owned(car_id: String) -> Dictionary:
	if not save_data["owned"].has(car_id):
		save_data["owned"][car_id] = {"tune": {}, "paint": -1, "rims": 0, "spoiler": -1, "underglow": -1, "tint": 0, "upgrades": {}}
	return save_data["owned"][car_id]

func buy_car(car_id: String, price: int) -> bool:
	if owns_car(car_id) or money() < price:
		return false
	add_money(-price)
	get_owned(car_id)
	save_game()
	return true

func current_car_id() -> String:
	if not owns_car(String(save_data["current_car"])):
		save_data["current_car"] = "beater"
	return String(save_data["current_car"])

func is_district_unlocked(district_id: String) -> bool:
	return save_data["fast_travel"].has(district_id)

func unlock_district(district_id: String) -> void:
	if not save_data["fast_travel"].has(district_id):
		save_data["fast_travel"].append(district_id)
		save_game()

func set_record(key: String, value: float) -> bool:
	var rec: Dictionary = save_data["records"]
	if float(value) > float(rec.get(key, 0.0)):
		rec[key] = value
		save_game()
		return true
	return false

func get_record(key: String) -> float:
	return float(save_data["records"].get(key, 0.0))

func is_done(mission_id: String) -> bool:
	return save_data["done_missions"].has(mission_id)

func mark_done(mission_id: String) -> void:
	save_data["done_missions"][mission_id] = true
	save_game()
