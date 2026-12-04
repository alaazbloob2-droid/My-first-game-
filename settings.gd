class_name Settings
extends RefCounted
## settings.gd - every user-facing option + career progress,
## saved to user://lpw_settings.cfg

const PATH := "user://lpw_settings.cfg"

const DEFAULTS := {
	# player
	"nick": "Soldier",
	"sens": 1.0,
	"ads_sens": 0.85,
	"fov": 80.0,
	# audio
	"vol_master": 0.8,
	"vol_sfx": 1.0,
	# graphics
	"quality": 2,          # 0 low, 1 medium, 2 high
	"shadows": true,
	"show_fps": false,
	"fullscreen": false,
	"fps_cap": 0,          # 0 = uncapped
	"vsync": true,
	"shake": 1.0,
	# hud
	"minimap": true,
	"dmgnums": true,
	"cross_size": 1.0,
	# match setup
	"bots": 7,
	"difficulty": 1,       # 0 easy, 1 normal, 2 hard
	"mode": "tdm",
	"map": "outpost",
	# loadout
	"pri": "ar",
	"sec": "pistol",
	# career
	"xp": 0,
	"kills": 0,
	"deaths": 0,
	"matches": 0,
	"wins": 0,
	"best": 0,
}

const DEFAULT_KEYS := {
	"forward": KEY_W,
	"back": KEY_S,
	"left": KEY_A,
	"right": KEY_D,
	"sprint": KEY_SHIFT,
	"jump": KEY_SPACE,
	"crouch": KEY_CTRL,
	"reload": KEY_R,
	"grenade": KEY_G,
	"melee": KEY_V,
	"streak1": KEY_3,
	"streak2": KEY_4,
	"streak3": KEY_5,
	"scoreboard": KEY_TAB,
}

const KEY_LABELS := {
	"forward": "Move forward",
	"back": "Move back",
	"left": "Strafe left",
	"right": "Strafe right",
	"sprint": "Sprint",
	"jump": "Jump",
	"crouch": "Crouch / slide",
	"reload": "Reload",
	"grenade": "Frag grenade",
	"melee": "Knife",
	"streak1": "Killstreak 1",
	"streak2": "Killstreak 2",
	"streak3": "Killstreak 3",
	"scoreboard": "Scoreboard",
}

static var D: Dictionary = {}
static var K: Dictionary = {}
static var rebind_wait: String = ""

static func load_all() -> void:
	D = DEFAULTS.duplicate(true)
	K = DEFAULT_KEYS.duplicate(true)
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for key in D.keys():
			D[key] = cfg.get_value("opts", key, D[key])
		for key in K.keys():
			K[key] = int(cfg.get_value("keys", key, K[key]))
	apply_window()

static func save_all() -> void:
	var cfg := ConfigFile.new()
	for key in D.keys():
		cfg.set_value("opts", key, D[key])
	for key in K.keys():
		cfg.set_value("keys", key, K[key])
	cfg.save(PATH)

static func getv(key: String):
	return D.get(key, DEFAULTS.get(key))

static func setk(key: String, val) -> void:
	D[key] = val
	save_all()

static func apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if bool(D.get("fullscreen", false)):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	if int(D.get("fps_cap", 0)) > 0:
		Engine.max_fps = int(D.get("fps_cap"))
	else:
		Engine.max_fps = 0
	if bool(D.get("vsync", true)):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

static func key_down(action: String) -> bool:
	return Input.is_key_pressed(int(K.get(action, 0)))

static func att(wid: String, slot: String) -> String:
	var slot_def: Dictionary = Data.ATTACHMENTS[slot]
	var dflt: String = str(slot_def["order"][0])
	if slot == "optic" and wid == "sniper":
		dflt = "sniper_scope"
	return str(D.get("att_%s_%s" % [wid, slot], dflt))

static func set_att(wid: String, slot: String, key: String) -> void:
	setk("att_%s_%s" % [wid, slot], key)

static func fits(wid: String, slot: String, key: String) -> bool:
	var a: Dictionary = Data.ATTACHMENTS[slot][key]
	var f = a["fits"]
	if f is String:
		return f == "all"
	return f is Array and wid in f

static func default_atts(wid: String) -> Dictionary:
	var out := {}
	for slot in Data.ATT_SLOTS:
		out[slot] = att(wid, slot)
	return out

# Effective weapon stats after attachment modifiers.
static func weapon_stats(wid: String) -> Dictionary:
	var d: Dictionary = Data.WEAPONS[wid].duplicate(true)
	for slot in Data.ATT_SLOTS:
		var a: Dictionary = Data.ATTACHMENTS[slot][att(wid, slot)]
		if a.has("recoil"):
			d["recoil"] = float(d["recoil"]) * float(a["recoil"])
		if a.has("mag"):
			d["mag"] = int(round(float(d["mag"]) * float(a["mag"])))
			d["reserve"] = int(round(float(d["reserve"]) * float(a["mag"])))
		if a.has("reload"):
			d["reload"] = float(d["reload"]) * float(a["reload"])
		if a.has("zoom"):
			d["zoom"] = float(a["zoom"])
		if a.has("scope"):
			d["scope"] = bool(a["scope"])
		if a.has("speed"):
			d["speed"] = float(d.get("speed", 1.0)) * float(a["speed"])
		if a.has("stealth"):
			d["stealth"] = true
	d["att"] = default_atts(wid)
	return d

static func level_of(xp: int) -> int:
	return Data.level_of(xp)

static func rank_of(xp: int) -> String:
	return Data.RANK_NAMES[clampi(Data.level_of(xp) - 1, 0, Data.RANK_NAMES.size() - 1)]

static func add_career(kills: int, deaths: int, xp: int, won: bool, best_streak: int) -> void:
	D["kills"] = int(D.get("kills", 0)) + kills
	D["deaths"] = int(D.get("deaths", 0)) + deaths
	D["xp"] = int(D.get("xp", 0)) + xp
	D["matches"] = int(D.get("matches", 0)) + 1
	if won:
		D["wins"] = int(D.get("wins", 0)) + 1
	D["best"] = maxi(int(D.get("best", 0)), best_streak)
	save_all()
