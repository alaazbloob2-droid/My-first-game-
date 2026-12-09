class_name AudioManager
extends Node
## Loads the generated WAV assets, plays positional combat sounds,
## simulates the player engine (RPM pitch), and crossfades dynamic music.

var sounds := {}
var _sfx_pool: Array[AudioStreamPlayer3D] = []
var _ui_pool: Array[AudioStreamPlayer] = []
var music_calm: AudioStreamPlayer
var music_tension: AudioStreamPlayer
var engine: AudioStreamPlayer
var _engine_rpm := 0.0
var _music_mood := "calm"
var haptics_enabled := true
var _calm_target := 0.0
var _tension_target := 0.0
var enabled := true

const POOL_SIZE := 10

func _ready() -> void:
	_ensure_buses()
	for key in ["shot", "explosion", "ammo_det", "ricochet", "pen", "clank", "track", "fire_loop", "ui_click", "dirt"]:
		var path := "res://audio/%s.wav" % key
		if ResourceLoader.exists(path):
			var s: AudioStream = load(path)
			if s is AudioStreamWAV:
				var w := s as AudioStreamWAV
				if key == "fire_loop":
					w.loop_mode = AudioStreamWAV.LOOP_FORWARD
					w.loop_end = w.data.size() / 2
			sounds[key] = s
	_load_ogg_variants("clank", "res://assets/sfx/hit/impact_%d.ogg", 5)
	_load_ogg_variants("ricochet", "res://assets/sfx/ricochet/ric_%d.ogg", 3)
	_load_ogg_variants("ui_click", "res://assets/sfx/ui/click.ogg", 1)
	_load_ogg_variants("destroy", "res://assets/sfx/boom/destroy.ogg", 1)
	_load_ogg_variants("ui_confirm", "res://assets/sfx/ui/confirm.ogg", 1)
	_load_ogg_variants("ui_error", "res://assets/sfx/ui/error.ogg", 1)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 320.0
		p.unit_size = 14.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.bus = "SFX"
		add_child(p)
		_sfx_pool.append(p)
	for i in 3:
		var u := AudioStreamPlayer.new()
		u.bus = "SFX"
		add_child(u)
		_ui_pool.append(u)
	music_calm = AudioStreamPlayer.new()
	music_calm.bus = "Music"
	add_child(music_calm)
	music_tension = AudioStreamPlayer.new()
	music_tension.bus = "Music"
	add_child(music_tension)
	if ResourceLoader.exists("res://audio/music_calm.wav"):
		music_calm.stream = _looped(load("res://audio/music_calm.wav"))
	if ResourceLoader.exists("res://audio/music_tension.wav"):
		music_tension.stream = _looped(load("res://audio/music_tension.wav"))
	engine = AudioStreamPlayer.new()
	engine.bus = "SFX"
	if ResourceLoader.exists("res://audio/engine_loop.wav"):
		engine.stream = _looped(load("res://audio/engine_loop.wav"))
	add_child(engine)

func _looped(s: AudioStream) -> AudioStream:
	if s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = w.data.size() / 2
	return s

func _ensure_buses() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	if AudioServer.get_bus_index("SFX") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")

func apply_volumes(music: float, sfx: float) -> void:
	var mb := AudioServer.get_bus_index("Music")
	var sb := AudioServer.get_bus_index("SFX")
	AudioServer.set_bus_volume_db(mb, linear_to_db(maxf(0.001, music)))
	AudioServer.set_bus_volume_db(sb, linear_to_db(maxf(0.001, sfx)))

func _load_ogg_variants(key: String, pattern: String, count: int) -> void:
	var streams: Array = []
	for i in count:
		var path: String = pattern % i if count > 1 else pattern
		if ResourceLoader.exists(path):
			streams.append(load(path))
	if not streams.is_empty():
		sounds[key] = streams if streams.size() > 1 else streams[0]

func _pick_stream(key: String) -> AudioStream:
	var v = sounds.get(key)
	if v is Array:
		return v[randi() % v.size()]
	return v as AudioStream

func play(key: String, pos: Vector3, vol_db := 0.0, pitch := 1.0) -> void:
	if not enabled or not sounds.has(key):
		return
	var jitter := 1.0
	if key in ["clank", "ricochet", "destroy"]:
		jitter = randf_range(0.9, 1.12)
	pitch *= jitter
	var stream := _pick_stream(key)
	if stream == null:
		return
	for p in _sfx_pool:
		if not p.playing:
			p.stream = stream
			p.volume_db = vol_db
			p.pitch_scale = pitch
			p.global_position = pos
			p.play()
			return
	var p0: AudioStreamPlayer3D = _sfx_pool[0]
	p0.stream = stream
	p0.volume_db = vol_db
	p0.pitch_scale = pitch
	p0.global_position = pos
	p0.play()

func play_ui(key: String, vol_db := 0.0) -> void:
	if not enabled or not sounds.has(key):
		return
	var stream := _pick_stream(key)
	if stream == null:
		return
	for u in _ui_pool:
		if not u.playing:
			u.stream = stream
			u.volume_db = vol_db
			u.play()
			return

func update_engine(throttle: float, speed: float, dt: float, active: bool) -> void:
	if engine.stream == null:
		return
	var target := 0.0
	if active:
		target = clampf(0.35 + absf(throttle) * 0.55 + absf(speed) * 0.02, 0.0, 1.3)
	_engine_rpm = lerpf(_engine_rpm, target, 1.0 - exp(-3.5 * dt))
	engine.pitch_scale = 0.75 + _engine_rpm * 0.85
	engine.volume_db = -26.0 + _engine_rpm * 14.0
	if active and not engine.playing:
		engine.play()
	elif not active and engine.playing:
		engine.stop()

func set_music_mood(mood: String) -> void:
	_music_mood = mood

func update_music(dt: float, in_battle: bool, enemy_alive: bool, enemy_close: bool) -> void:
	if music_calm.stream == null:
		return
	var calm := 0.0
	var tension := 0.0
	if in_battle:
		calm = 0.45
		tension = 0.85 if (enemy_alive and enemy_close) else 0.45
	else:
		calm = 0.8
		tension = 0.0
	_calm_target = calm
	_tension_target = tension
	_fade(music_calm, _calm_target, dt)
	_fade(music_tension, _tension_target, dt)
	if music_calm.volume_db > -38.0 and not music_calm.playing:
		music_calm.play()
	if music_tension.volume_db > -38.0 and not music_tension.playing:
		music_tension.play()

func _fade(p: AudioStreamPlayer, target: float, dt: float) -> void:
	var db_target := linear_to_db(maxf(0.005, target))
	p.volume_db = move_toward(p.volume_db, db_target, 22.0 * dt)
	if target <= 0.0 and p.volume_db <= -37.0 and p.playing:
		p.stop()

func buzz(ms: int) -> void:
	if enabled and haptics_enabled and OS.has_feature("android"):
		Input.vibrate_handheld(ms)
