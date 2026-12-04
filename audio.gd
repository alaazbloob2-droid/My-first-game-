extends Node

var player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var mix_rate := 22050.0

var engine_rpm := 0.0
var engine_load := 0.0
var engine_on := false
var skid_level := 0.0
var wind_level := 0.0
var siren_level := 0.0
var siren_phase := 0.0
var rain_level := 0.0

var master_vol := 0.8
var engine_vol := 0.9
var engine_lp := 0.0
var music_vol := 0.7
var effects_vol := 0.9
var radio_player: AudioStreamPlayer = null
var radio_tracks: Array = []
var radio_idx := 0
var radio_on := false

var music_time := 0.0
var next_note_time := 0.0
var step_idx := 0
var chord_idx := 0
var active_notes: Array = []
var one_shots: Array = []

var osc1_phase := 0.0
var osc2_phase := 0.0
var noise_state := 0.0
var noise_lp := 0.0
var rain_lp := 0.0
var thump_time := 99.0
var thump_amp := 0.0

const CHORDS := [
	[110.0, 130.81, 164.81],
	[98.0, 116.54, 146.83],
	[87.31, 110.0, 130.81],
	[98.0, 123.47, 146.83],
]
const SCALE_STEPS := [0, 3, 5, 7, 10, 12, 15]
const BASS_PATTERN := [0, 0, 7, 0, 0, 5, 0, 3]

func _ready() -> void:
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = int(mix_rate)
	stream.buffer_length = 0.15
	player = AudioStreamPlayer.new()
	player.stream = stream
	player.bus = "Master"
	add_child(player)
	player.play()
	playback = player.get_stream_playback()
	_setup_radio()
	_apply_volumes()

func _apply_volumes() -> void:
	master_vol = float(Settings.opts.get("audio_master", 0.8))
	engine_vol = float(Settings.opts.get("audio_engine", 0.9))
	music_vol = float(Settings.opts.get("audio_music", 0.7))
	effects_vol = float(Settings.opts.get("audio_effects", 0.9))
	if radio_player != null:
		radio_player.volume_db = linear_to_db(clampf(music_vol * 0.9, 0.0001, 1.0))

func reload_volumes() -> void:
	_apply_volumes()

func set_engine(rpm: float, load: float, on: bool) -> void:
	engine_rpm = rpm
	engine_load = load
	engine_on = on

func set_skid(level: float) -> void:
	skid_level = clampf(level, 0.0, 1.0)

func set_wind(speed_norm: float) -> void:
	wind_level = clampf(speed_norm, 0.0, 1.0)

func set_siren(level: float) -> void:
	siren_level = clampf(level, 0.0, 1.0)

func set_rain(level: float) -> void:
	rain_level = clampf(level, 0.0, 1.0)

func play_crash(intensity: float) -> void:
	one_shots.append({"type": "crash", "t": 0.0, "amp": clampf(intensity, 0.1, 1.5)})
	thump_time = 0.0
	thump_amp = clampf(intensity * 0.5, 0.1, 0.8)

func play_checkpoint() -> void:
	one_shots.append({"type": "chime1", "t": 0.0, "amp": 0.5})
	one_shots.append({"type": "chime2", "t": 0.09, "amp": 0.5})

func play_cash() -> void:
	one_shots.append({"type": "cash1", "t": 0.0, "amp": 0.4})
	one_shots.append({"type": "cash2", "t": 0.08, "amp": 0.4})
	one_shots.append({"type": "cash3", "t": 0.16, "amp": 0.4})

func play_fail() -> void:
	one_shots.append({"type": "fail1", "t": 0.0, "amp": 0.5})
	one_shots.append({"type": "fail2", "t": 0.18, "amp": 0.5})

func _setup_radio() -> void:
	radio_player = AudioStreamPlayer.new()
	radio_player.bus = "Master"
	add_child(radio_player)
	radio_player.finished.connect(_radio_next)
	var dir := DirAccess.open("res://assets/audio")
	if dir == null:
		return
	var names := dir.get_files()
	names.sort()
	for fname in names:
		if not fname.ends_with(".wav"):
			continue
		var stream := _load_wav("res://assets/audio/" + fname)
		if stream != null:
			radio_tracks.append({"name": fname.get_basename().replace("_", " ").capitalize(), "stream": stream})
	if not radio_tracks.is_empty() and bool(int(Settings.opts.get("radio", 1))):
		radio_on = true
		radio_player.stream = radio_tracks[radio_idx]["stream"]
		radio_player.play()

func _load_wav(path: String) -> AudioStreamWAV:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var head := f.get_buffer(12)
	if head.size() < 12 or String(head.slice(0, 4).get_string_from_ascii()) != "RIFF" or String(head.slice(8, 12).get_string_from_ascii()) != "WAVE":
		return null
	var channels := 2
	var rate := 44100
	var bits := 16
	var data := PackedByteArray()
	while not f.eof_reached():
		var chunk_head := f.get_buffer(8)
		if chunk_head.size() < 8:
			break
		var cid := String(chunk_head.slice(0, 4).get_string_from_ascii())
		var csize := chunk_head.decode_u32(4)
		if cid == "fmt ":
			var fmt := f.get_buffer(mini(csize, 16))
			channels = fmt.decode_u16(2)
			rate = fmt.decode_u32(4)
			bits = fmt.decode_u16(14)
			if csize > 16:
				f.seek(f.get_position() + csize - 16)
		elif cid == "data":
			data = f.get_buffer(csize)
		else:
			f.seek(f.get_position() + csize + (csize % 2))
	if data.is_empty() or bits != 16 or channels < 1:
		return null
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = channels == 2
	stream.mix_rate = rate
	stream.data = data
	return stream

func set_radio(enabled: bool) -> void:
	var want := enabled and bool(int(Settings.opts.get("radio", 1))) and not radio_tracks.is_empty()
	if want == radio_on:
		return
	radio_on = want
	if radio_on:
		radio_player.stream = radio_tracks[radio_idx]["stream"]
		radio_player.play()
	else:
		radio_player.stop()

func radio_title() -> String:
	if not radio_on or radio_tracks.is_empty():
		return ""
	return String(radio_tracks[radio_idx]["name"])

func _radio_next() -> void:
	if radio_tracks.is_empty():
		return
	radio_idx = (radio_idx + 1) % radio_tracks.size()
	radio_player.stream = radio_tracks[radio_idx]["stream"]
	radio_player.play()

func ui_click() -> void:
	one_shots.append({"type": "click", "t": 0.0, "amp": 0.3})

func ui_toggle() -> void:
	one_shots.append({"type": "toggle", "t": 0.0, "amp": 0.35})

func _process(_delta: float) -> void:
	if playback == null:
		return
	var available := playback.get_frames_available()
	if available <= 0:
		return
	var samples := PackedVector2Array()
	samples.resize(available)
	var s := 0.0
	for i in range(available):
		s = _mix_one_sample(1.0 / mix_rate)
		samples[i] = Vector2(clampf(s, -1.0, 1.0), 0.0)
	playback.push_buffer(samples)

func _noise() -> float:
	noise_state = fmod(noise_state * 1103515245.0 + 12345.0, 2147483648.0)
	return noise_state / 1073741824.0 - 1.0

func _note_freq(chord: Array, step: int) -> float:
	var semis: int = SCALE_STEPS[step % SCALE_STEPS.size()]
	return float(chord[0]) * pow(2.0, float(semis) / 12.0) * 2.0

func _mix_one_sample(dt: float) -> float:
	var out := 0.0
	var music := 0.0
	music_time += dt
	while music_time >= next_note_time:
		_schedule_step()
	var kill := []
	for idx in range(active_notes.size()):
		var n: Dictionary = active_notes[idx]
		n["t"] += dt
		var prog: float = n["t"] / float(n["dur"])
		if prog >= 1.0:
			kill.append(idx)
			continue
		var env := 1.0 - prog
		env = env * env
		var ph: float = fmod(n["phase"] + n["freq"] * n["t"], 1.0)
		var wave := 0.0
		match int(n["type"]):
			0:
				wave = sin(ph * TAU)
			1:
				wave = (ph * 2.0 - 1.0) * 0.7
			2:
				wave = 1.0 if ph < 0.5 else -1.0
			3:
				wave = _noise()
		music += wave * env * float(n["vol"])
	for i in range(kill.size() - 1, -1, -1):
		active_notes.remove_at(kill[i])
	var kick_env := 0.0
	if music_time - _last_kick_time() < 0.18:
		kick_env = 1.0 - (music_time - _last_kick_time()) / 0.18
	for os in one_shots:
		os["t"] += dt
	var keep := []
	for os in one_shots:
		var res := _one_shot_sample(os, dt)
		if res[0]:
			keep.append(os)
		out += res[1]
	one_shots = keep
	var engine := 0.0
	if engine_on:
		var base_f := 42.0 + engine_rpm * 138.0
		osc1_phase = fmod(osc1_phase + base_f * dt, 1.0)
		osc2_phase = fmod(osc2_phase + base_f * 0.5 * dt, 1.0)
		var saw := (osc1_phase * 2.0 - 1.0) * 0.4
		var sub := (osc2_phase * 2.0 - 1.0) * 0.52
		var rumble := _noise() * 0.07
		var raw := (saw + sub + rumble) * (0.25 + engine_load * 0.6) * engine_vol * 0.42
		engine_lp = lerpf(engine_lp, raw, 0.38)
		engine = engine_lp
	var skid := 0.0
	if skid_level > 0.01:
		noise_lp = lerpf(noise_lp, _noise(), 0.25)
		skid = noise_lp * skid_level * 0.5 * effects_vol
	var wind := _noise() * wind_level * 0.1
	var rain := 0.0
	if rain_level > 0.01:
		rain_lp = lerpf(rain_lp, _noise(), 0.08)
		rain = rain_lp * rain_level * 0.35 * effects_vol
	var siren := 0.0
	if siren_level > 0.01:
		siren_phase += dt * 2.4
		var hi := 700.0 + 180.0 * signf(sin(siren_phase * PI))
		var sp := fmod(siren_phase * hi, 1.0)
		siren = (sp * 2.0 - 1.0) * 0.16 * siren_level * effects_vol
	var thump := 0.0
	if thump_time < 0.35:
		thump = sin(thump_time * 2.0 * PI * 55.0) * thump_amp * (1.0 - thump_time / 0.35)
		thump_time += dt
	out += engine + skid + wind + rain + siren + thump
	out += music * music_vol * 0.35
	return out * master_vol

var kick_times: Array = []

func _last_kick_time() -> float:
	if kick_times.is_empty():
		return -99.0
	return float(kick_times[kick_times.size() - 1])

func _schedule_step() -> void:
	if radio_on:
		next_note_time = music_time + 0.5
		return
	var spb := 60.0 / 104.0 / 2.0
	next_note_time += spb
	var beat := step_idx % 16
	var chord: Array = CHORDS[chord_idx % CHORDS.size()]
	if beat == 0 and step_idx % 64 == 0:
		chord_idx += 1
	if beat % 4 == 0:
		active_notes.append({"freq": 55.0, "t": 0.0, "dur": 0.12, "vol": 0.9, "type": 2, "phase": 0.0})
		kick_times.append(music_time)
		if kick_times.size() > 8:
			kick_times.pop_front()
	if beat % 8 == 4:
		active_notes.append({"freq": 220.0, "t": 0.0, "dur": 0.09, "vol": 0.35, "type": 1, "phase": 0.5})
		active_notes.append({"freq": 1.0, "t": 0.0, "dur": 0.11, "vol": 0.4, "type": 3, "phase": 0.0})
	if beat % 2 == 1:
		active_notes.append({"freq": 6000.0, "t": 0.0, "dur": 0.03, "vol": 0.12, "type": 1, "phase": 0.0})
	var bass_step: int = BASS_PATTERN[beat % BASS_PATTERN.size()]
	if beat % 2 == 0:
		active_notes.append({"freq": float(chord[0]) * pow(2.0, float(bass_step) / 12.0) * 0.5, "t": 0.0, "dur": spb * 1.8, "vol": 0.5, "type": 1, "phase": 0.0})
	if beat % 4 == 2 or beat % 8 == 7:
		var arp_step := (step_idx / 2) % 4
		var note_f := _note_freq(chord, arp_step) * 2.0
		active_notes.append({"freq": note_f, "t": 0.0, "dur": spb * 1.5, "vol": 0.22, "type": 0, "phase": 0.0})
	step_idx += 1

func _one_shot_sample(os: Dictionary, dt: float) -> Array:
	var t: float = os["t"]
	var amp: float = float(os["amp"])
	match String(os["type"]):
		"crash":
			if t > 0.5:
				return [false, 0.0]
			var env := pow(1.0 - t / 0.5, 2.0)
			return [true, _noise() * env * amp * 0.8 * effects_vol]
		"chime1":
			return _tone_shot(t, 880.0, 0.3, amp, dt)
		"chime2":
			return _tone_shot(t, 1318.5, 0.4, amp, dt)
		"cash1":
			return _tone_shot(t, 659.3, 0.15, amp, dt)
		"cash2":
			return _tone_shot(t, 830.6, 0.15, amp, dt)
		"cash3":
			return _tone_shot(t, 987.8, 0.25, amp, dt)
		"fail1":
			return _tone_shot(t, 220.0, 0.3, amp, dt)
		"fail2":
			return _tone_shot(t, 155.6, 0.5, amp, dt)
		"click":
			if t > 0.05:
				return [false, 0.0]
			return [true, _noise() * (1.0 - t / 0.05) * amp * effects_vol]
		"toggle":
			if t > 0.08:
				return [false, 0.0]
			var e := 1.0 - t / 0.08
			return [true, sin(t * TAU * 1200.0) * e * amp * effects_vol]
	return [false, 0.0]

func _tone_shot(t: float, freq: float, dur: float, amp: float, _dt: float) -> Array:
	if t > dur:
		return [false, 0.0]
	var env := pow(1.0 - t / dur, 1.5)
	return [true, sin(t * TAU * freq) * env * amp * effects_vol * 0.6]
