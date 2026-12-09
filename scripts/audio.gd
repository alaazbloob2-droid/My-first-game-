extends Node
# audio.gd - sound bank, pooled 3D/2D players, music crossfade.
# Real CC0 recordings in assets/audio + generated tracks (see tools/gen_audio.py).

var bank := {}
var music_a: AudioStreamPlayer
var music_b: AudioStreamPlayer
var music_use_a := true
var current_track := ""
var sfx_pool: Array[AudioStreamPlayer] = []
var pool_i := 0
var volumes := {"master": 0.9, "music": 0.55, "sfx": 1.0}
var game: Node = null

func _ready() -> void:
	_load_bank()
	for i in 24:
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx_pool.append(p)
	music_a = AudioStreamPlayer.new()
	music_b = AudioStreamPlayer.new()
	add_child(music_a); add_child(music_b)
	if not AudioServer.get_bus_index("Music"):
		AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	if not AudioServer.get_bus_index("SFX"):
		AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")
	apply_volumes()

func _load_bank() -> void:
	var names := [
		"shot-1", "shot-2", "shot-3", "shot-4", "pistol-1", "pistol-2", "pistol-3",
		"smg-1", "smg-2", "smg-3", "marksman-1", "marksman-2", "marksman-3",
		"rotisserie-1", "rotisserie-2", "rotisserie-3", "reload", "swap", "pump", "shell-1",
		"boom-1", "boom-2", "launch",
		"step-1", "step-2", "step-3", "step-4",
		"tank_cannon", "artillery_fire", "artillery_incoming", "helicopter_loop", "jet_flyby",
		"ricochet", "impact_concrete", "impact_metal", "impact_flesh", "casing", "dry_fire", "hit_armor",
		"radio_chatter", "radio_beep", "radio_ring", "ui_click", "ui_open", "ui_close",
		"checkpoint", "coin", "deny", "build_place", "build_demolish",
		"heartbeat", "hurt", "heal", "downed", "wind_loop", "battle_ambience",
		"scream_1", "scream_2", "scream_3",
		"music_action", "music_calm", "music_tense",
	]
	for n in names:
		var path := "res://assets/audio/%s.wav" % n
		if ResourceLoader.exists(path):
			bank[n] = load(path)

func sfx(name: String, vol_db := 0.0, pitch := 1.0) -> void:
	if not bank.has(name):
		return
	var p := sfx_pool[pool_i]
	pool_i = (pool_i + 1) % sfx_pool.size()
	p.stream = bank[name]
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()

func sfx_3d(name: String, pos: Vector3, max_dist := 90.0, vol_db := 0.0, pitch := 1.0) -> void:
	if not bank.has(name):
		sfx(name, vol_db, pitch)
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		sfx(name, vol_db, pitch)
		return
	var dist := cam.global_position.distance_to(pos)
	if dist > max_dist * 1.2:
		return
	var atten: float = clamp(1.0 - dist / (max_dist * 1.2), 0.05, 1.0)
	sfx(name, linear_to_db(atten) + vol_db - 6.0, pitch)

func play_music(track: String, fade := 2.0) -> void:
	if current_track == track or not bank.has(track):
		return
	current_track = track
	var nxt := music_b if music_use_a else music_a
	var prv := music_a if music_use_a else music_b
	music_use_a = not music_use_a
	nxt.stream = bank[track]
	nxt.volume_db = -40.0
	nxt.play()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(nxt, "volume_db", 0.0, fade)
	if prv.playing:
		tw.tween_property(prv, "volume_db", -40.0, fade)
		tw.chain().tween_callback(prv.stop)

func stop_music(fade := 1.5) -> void:
	current_track = ""
	for m in [music_a, music_b]:
		if m.playing:
			var tw := create_tween()
			tw.tween_property(m, "volume_db", -40.0, fade)
			tw.tween_callback(m.stop)

func apply_volumes() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(volumes.master))
	var mi := AudioServer.get_bus_index("Music")
	var si := AudioServer.get_bus_index("SFX")
	if mi >= 0: AudioServer.set_bus_volume_db(mi, linear_to_db(volumes.music))
	if si >= 0: AudioServer.set_bus_volume_db(si, linear_to_db(volumes.sfx))
