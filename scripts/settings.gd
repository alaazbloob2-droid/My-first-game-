extends RefCounted
# settings.gd - persistent settings (control scheme toggle, volumes, quality).

const PATH := "user://frontlines_settings.cfg"

var control_scheme := "phone"   # "phone" | "pc"
var volumes := {"master": 0.9, "music": 0.55, "sfx": 1.0}
var quality := 1
var show_fps := false

func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		control_scheme = cf.get_value("input", "scheme", "phone")
		volumes.master = cf.get_value("audio", "master", 0.9)
		volumes.music = cf.get_value("audio", "music", 0.55)
		volumes.sfx = cf.get_value("audio", "sfx", 1.0)
		quality = cf.get_value("video", "quality", 1)
		show_fps = cf.get_value("video", "fps", false)

func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("input", "scheme", control_scheme)
	cf.set_value("audio", "master", volumes.master)
	cf.set_value("audio", "music", volumes.music)
	cf.set_value("audio", "sfx", volumes.sfx)
	cf.set_value("video", "quality", quality)
	cf.set_value("video", "fps", show_fps)
	cf.save(PATH)
