class_name Sfx
extends Node
## audio.gd - procedural layered sound synthesis. No audio files needed.
## Gunshots are crack + body + tail; hits, explosions, footsteps, UI and
## ambience are all generated at startup into small WAV buffers.

const RATE := 22050

var streams: Dictionary = {}
var amb_player: AudioStreamPlayer
var music_player: AudioStreamPlayer
var _amb_on := false
var _music_on := false
var rng := RandomNumberGenerator.new()

func init() -> void:
	rng.seed = 1337
	_build_all()
	_load_baked()
	amb_player = AudioStreamPlayer.new()
	amb_player.bus = "Master"
	add_child(amb_player)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Master"
	add_child(music_player)
	apply_volumes()

func _load_baked() -> void:
	for name in ["hit", "headshot", "kill", "die", "hurt", "reload", "bounce", "pin", "knife", "streak", "uav", "flag", "click", "open", "back", "amb", "amb_industrial", "amb_rubble", "music_0", "music_1"]:
		var path: String = "res://assets/audio/%s.wav" % name
		if ResourceLoader.exists(path):
			var s: AudioStreamWAV = load(path)
			if name.begins_with("amb") or name.begins_with("music"):
				s.loop_mode = AudioStreamWAV.LOOP_FORWARD
				s.loop_begin = 0
				s.loop_end = s.data.size() / 4
			streams[name] = s
	for k in 6:
		for pre in ["shot", "shot_far"]:
			var p2: String = "res://assets/audio/%s_%d.wav" % [pre, k]
			if ResourceLoader.exists(p2):
				streams["%s_%d" % [pre, k]] = load(p2)
	for k in 3:
		for pre in ["ricochet", "step", "step_run"]:
			var p3: String = "res://assets/audio/%s_%d.wav" % [pre, k]
			if ResourceLoader.exists(p3):
				streams["%s_%d" % [pre, k]] = load(p3)
	for k in 2:
		var p4: String = "res://assets/audio/boom_%d.wav" % k
		if ResourceLoader.exists(p4):
			streams["boom_%d" % k] = load(p4)

func apply_volumes() -> void:
	var master := float(Settings.getv("vol_master"))
	var sfx := float(Settings.getv("vol_sfx"))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master * sfx, 0.0001)))
	AudioServer.set_bus_mute(0, master <= 0.001)

# ---------------------------------------------------------------- generation

func _buf(seconds: float) -> PackedFloat32Array:
	var n := int(seconds * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	return b

func _to_wav(b: PackedFloat32Array, gain: float = 1.0) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for i in b.size():
		var v := int(clampf(b[i] * gain, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w

func _noise_buf(seconds: float, cutoff: float, decay: float, seedv: int) -> PackedFloat32Array:
	var b := _buf(seconds)
	var n := b.size()
	var rngn := RandomNumberGenerator.new()
	rngn.seed = seedv
	var last := 0.0
	var lp := 0.0
	var a := clampf(cutoff / float(RATE), 0.0, 1.0)
	for i in n:
		var t := float(i) / float(n)
		var white := rngn.randf_range(-1.0, 1.0)
		last = lerpf(last, white, a)
		lp = lerpf(lp, last, 0.35)
		b[i] = (last * 0.7 + lp * 0.3) * pow(1.0 - t, decay)
	return b

func _tone_buf(seconds: float, f0: float, f1: float, decay: float, kind: int = 0) -> PackedFloat32Array:
	var b := _buf(seconds)
	var n := b.size()
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var f := lerpf(f0, f1, t)
		phase += TAU * f / float(RATE)
		var s := sin(phase)
		if kind == 1:
			s = clampf(s * 1.6, -1.0, 1.0) * 0.6 + sin(phase * 0.5) * 0.4
		elif kind == 2:
			s = signf(s) * 0.35 + s * 0.45
		b[i] = s * pow(1.0 - t, decay)
	return b

func _mix(dst: PackedFloat32Array, src: PackedFloat32Array, at: float, gain: float) -> void:
	var start := int(at * RATE)
	for i in src.size():
		var j := start + i
		if j >= 0 and j < dst.size():
			dst[j] += src[i] * gain

func _build_all() -> void:
	# ---- weapon shots: crack (noise) + body (tone drop) + tail (rumble)
	var specs := [
		[0.055, 7000.0, 1.9, 0.10, 340.0, 90.0, 1.4, 0.10, 900.0, 3.2],   # ar
		[0.040, 9000.0, 2.2, 0.07, 480.0, 130.0, 1.2, 0.07, 1100.0, 3.6], # smg
		[0.090, 5200.0, 1.4, 0.16, 220.0, 55.0, 1.1, 0.16, 600.0, 2.6],   # shot
		[0.075, 8500.0, 1.3, 0.14, 160.0, 42.0, 0.9, 0.30, 420.0, 1.6],   # sniper
		[0.062, 6000.0, 1.7, 0.12, 260.0, 70.0, 1.3, 0.13, 760.0, 2.9],   # lmg
		[0.045, 7800.0, 2.4, 0.08, 420.0, 110.0, 1.5, 0.07, 1000.0, 3.4], # pistol
	]
	for k in specs.size():
		var s: Array = specs[k]
		var b := _buf(0.55)
		_mix(b, _noise_buf(0.12, s[1], s[2], 100 + k), 0.0, s[3] * 2.2)
		_mix(b, _tone_buf(0.16, s[4], s[5], s[6], 2), 0.0, s[3] * 3.0)
		_mix(b, _noise_buf(0.5, s[8], s[9], 200 + k), 0.02, s[3] * 0.7)
		_mix(b, _tone_buf(0.3, 110.0, 45.0, 2.0, 1), 0.0, s[3] * 1.2)
		streams["shot_%d" % k] = _to_wav(b)
		# suppressed/distant flavor: mostly tail
		var d := _buf(0.45)
		_mix(d, _noise_buf(0.35, 1400.0, 2.6, 300 + k), 0.0, 0.9)
		_mix(d, _tone_buf(0.22, 90.0, 38.0, 1.8, 1), 0.0, 1.1)
		streams["shot_far_%d" % k] = _to_wav(d, 0.8)
	# ---- hits / kills / death
	var hm := _buf(0.09)
	_mix(hm, _tone_buf(0.05, 2400.0, 2400.0, 1.5), 0.0, 0.7)
	_mix(hm, _tone_buf(0.05, 1800.0, 1800.0, 1.5), 0.03, 0.6)
	streams["hit"] = _to_wav(hm)
	var hs := _buf(0.14)
	_mix(hs, _tone_buf(0.06, 3100.0, 3100.0, 1.2), 0.0, 0.75)
	_mix(hs, _tone_buf(0.08, 4400.0, 4400.0, 1.4), 0.045, 0.7)
	streams["headshot"] = _to_wav(hs)
	var kc := _buf(0.30)
	_mix(kc, _tone_buf(0.10, 520.0, 660.0, 1.2, 1), 0.0, 0.8)
	_mix(kc, _tone_buf(0.16, 780.0, 980.0, 1.4, 1), 0.10, 0.8)
	streams["kill"] = _to_wav(kc)
	var dd := _buf(0.7)
	_mix(dd, _tone_buf(0.5, 160.0, 42.0, 2.2, 1), 0.0, 1.0)
	_mix(dd, _noise_buf(0.4, 800.0, 2.4, 41), 0.0, 0.5)
	streams["die"] = _to_wav(dd)
	var hu := _buf(0.22)
	_mix(hu, _noise_buf(0.14, 2400.0, 2.8, 42), 0.0, 0.7)
	_mix(hu, _tone_buf(0.16, 190.0, 90.0, 2.0, 1), 0.0, 0.9)
	streams["hurt"] = _to_wav(hu)
	# ---- reload: three clicks
	var rl := _buf(1.0)
	_mix(rl, _noise_buf(0.05, 4000.0, 4.0, 51), 0.05, 1.4)
	_mix(rl, _noise_buf(0.06, 3200.0, 3.6, 52), 0.42, 1.3)
	_mix(rl, _noise_buf(0.05, 5200.0, 4.2, 53), 0.78, 1.5)
	streams["reload"] = _to_wav(rl)
	# ---- footsteps: 3 surfaces x walk/run, picked randomly with pitch
	for i in 3:
		streams["step_%d" % i] = _to_wav(_noise_buf(0.09, 900.0 + 260.0 * i, 3.4, 61 + i), 0.85)
		streams["step_run_%d" % i] = _to_wav(_noise_buf(0.11, 650.0 + 200.0 * i, 2.9, 64 + i), 1.25)
	# ---- grenade bounce: short metallic tick
	var bn := _buf(0.09)
	_mix(bn, _tone_buf(0.05, 1600.0, 900.0, 3.0, 2), 0.0, 0.8)
	_mix(bn, _noise_buf(0.04, 5000.0, 4.0, 67), 0.0, 0.6)
	streams["bounce"] = _to_wav(bn)
	# ---- ricochet whine: fast descending sweep with vibrato
	var rc := _buf(0.4)
	var rc_phase := 0.0
	for i in rc.size():
		var t := float(i) / rc.size()
		var f := lerpf(3200.0, 320.0, pow(t, 0.55))
		f *= 1.0 + 0.05 * sin(t * 70.0)
		rc_phase += TAU * f / RATE
		rc[i] = (sin(rc_phase) * 0.6 + sin(rc_phase * 0.5) * 0.15) * pow(1.0 - t, 1.6) * 0.8
	streams["ricochet"] = _to_wav(rc)
	# ---- grenade pin + knife
	var pn := _buf(0.25)
	_mix(pn, _tone_buf(0.06, 3400.0, 3400.0, 2.0), 0.0, 0.6)
	_mix(pn, _noise_buf(0.07, 5000.0, 4.0, 63), 0.09, 0.8)
	streams["pin"] = _to_wav(pn)
	var kn := _buf(0.22)
	_mix(kn, _noise_buf(0.10, 6800.0, 3.2, 64), 0.0, 1.1)
	_mix(kn, _tone_buf(0.12, 900.0, 300.0, 2.4), 0.02, 0.7)
	streams["knife"] = _to_wav(kn)
	# ---- explosion: big layered boom with long debris tail
	var ex := _buf(2.6)
	_mix(ex, _noise_buf(0.7, 2400.0, 2.6, 71), 0.0, 1.5)
	_mix(ex, _noise_buf(1.4, 400.0, 1.7, 72), 0.0, 1.6)
	_mix(ex, _tone_buf(0.8, 120.0, 26.0, 1.6, 1), 0.0, 1.7)
	_mix(ex, _noise_buf(0.4, 8000.0, 5.0, 73), 0.0, 0.7)
	_mix(ex, _noise_buf(1.8, 500.0, 2.8, 74), 0.5, 0.55)
	_mix(ex, _tone_buf(1.6, 70.0, 22.0, 1.2, 1), 0.35, 1.1)
	var rngx := RandomNumberGenerator.new()
	rngx.seed = 75
	for i in 7:
		var at := rngx.randf_range(0.5, 2.2)
		_mix(ex, _noise_buf(0.12, rngx.randf_range(1200.0, 3600.0), 3.5, 76 + i), at, 0.5)
	# ---- UI
	streams["click"] = _to_wav(_tone_buf(0.045, 1900.0, 1500.0, 2.5), 0.6)
	streams["open"] = _to_wav(_tone_buf(0.08, 900.0, 1400.0, 2.0), 0.55)
	streams["back"] = _to_wav(_tone_buf(0.08, 1400.0, 800.0, 2.0), 0.55)
	var sr := _buf(0.5)
	_mix(sr, _tone_buf(0.10, 700.0, 700.0, 1.4, 1), 0.0, 0.7)
	_mix(sr, _tone_buf(0.14, 1050.0, 1050.0, 1.5, 1), 0.11, 0.7)
	streams["streak"] = _to_wav(sr)
	var uv := _buf(0.6)
	for r in 3:
		_mix(uv, _tone_buf(0.08, 2200.0, 2200.0, 1.8), float(r) * 0.18, 0.55)
	streams["uav"] = _to_wav(uv)
	var fg := _buf(0.5)
	_mix(fg, _tone_buf(0.22, 520.0, 640.0, 1.4, 1), 0.0, 0.65)
	_mix(fg, _tone_buf(0.22, 780.0, 960.0, 1.4, 1), 0.05, 0.65)
	streams["flag"] = _to_wav(fg)
	# ---- ambience: looping wind + distant rumbles
	var amb := _buf(8.0)
	var rnga := RandomNumberGenerator.new()
	rnga.seed = 90
	var lp := 0.0
	for i in amb.size():
		var t := float(i) / amb.size()
		var white := rnga.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.02 + 0.012 * sin(t * TAU * 2.0))
		amb[i] = lp * 0.5
	for r in 3:
		var at := 1.2 + r * 2.5 + rnga.randf_range(-0.4, 0.4)
		_mix(amb, _tone_buf(1.1, 46.0, 20.0, 2.0, 1), at, 0.5)
		_mix(amb, _noise_buf(0.9, 260.0, 2.4, 93 + r), at, 0.16)
	for i in mini(1200, amb.size()):  # fold the loop seam
		var f := float(i) / 1200.0
		amb[i] = lerpf(amb[i], amb[amb.size() - 1200 + i], f)
	var amb_w: AudioStreamWAV = _to_wav(amb)
	amb_w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	amb_w.loop_begin = 0
	amb_w.loop_end = amb_w.data.size() / 2
	streams["amb"] = amb_w
	# ---- menu music: slow dark drone + heartbeat pulse
	var mus := _buf(8.0)
	var chord := [55.0, 82.4, 110.0, 164.8]
	var rngm := RandomNumberGenerator.new()
	rngm.seed = 91
	var phases := [0.0, 0.0, 0.0, 0.0]
	for i in mus.size():
		var t := float(i) / RATE
		var v := 0.0
		for c in chord.size():
			phases[c] += TAU * chord[c] * (1.0 + 0.003 * sin(t * 0.7 + c)) / RATE
			v += sin(phases[c]) * (0.16 if c < 2 else 0.09)
		var beat := fmod(t, 2.0)
		var kick := exp(-beat * 9.0) * sin(TAU * 52.0 * beat) * 0.5
		v += kick
		v += rngm.randf_range(-1.0, 1.0) * 0.012
		mus[i] = clampf(v, -0.9, 0.9)
	for i in mini(2400, mus.size()):
		var f := float(i) / 2400.0
		mus[i] = lerpf(mus[i], mus[mus.size() - 2400 + i], f)
	var mus_w: AudioStreamWAV = _to_wav(mus)
	mus_w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	mus_w.loop_begin = 0
	mus_w.loop_end = mus_w.data.size() / 2
	streams["music"] = mus_w

# ---------------------------------------------------------------- playback

func _p2(stream: AudioStream, vol: float, pitch: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = linear_to_db(maxf(vol, 0.001))
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func _p3(key: String, pos: Vector3, vol: float, pitch: float, parent: Node) -> void:
	if not streams.has(key):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = streams[key]
	p.volume_db = linear_to_db(maxf(vol, 0.001))
	p.pitch_scale = pitch
	p.max_distance = 260.0
	p.unit_size = 14.0
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

func _v() -> float:
	return clampf(float(Settings.getv("vol_sfx")), 0.0, 1.5)

func click() -> void:
	_p2(streams.get("click"), 0.5 * _v(), 1.0)

func open() -> void:
	_p2(streams.get("open"), 0.5 * _v(), 1.0)

func back() -> void:
	_p2(streams.get("back"), 0.5 * _v(), 1.0)

func shot(kind: int, pos: Vector3, parent: Node, distant: bool = false, suppressed: bool = false) -> void:
	var vol := 1.1 * _v() if distant else 1.2 * _v()
	var pitch := rng.randf_range(0.9, 1.1) if distant else rng.randf_range(0.94, 1.06)
	if suppressed:
		vol *= 0.45
		pitch *= 0.92
	_p3("shot_%d" % kind, pos, vol, pitch, parent)

func explosion(pos: Vector3, parent: Node) -> void:
	if streams.has("boom_0"):
		_p3("boom_%d" % (rng.randi() % 2), pos, 1.6 * _v(), rng.randf_range(0.9, 1.05), parent)
	else:
		_p3("boom", pos, 1.6 * _v(), rng.randf_range(0.9, 1.05), parent)

func hit(hs: bool) -> void:
	_p2(streams.get("headshot") if hs else streams.get("hit"), 0.8 * _v(), 1.0)

func kill_confirm() -> void:
	_p2(streams.get("kill"), 0.8 * _v(), 1.0)

func die() -> void:
	_p2(streams.get("die"), 1.0 * _v(), 1.0)

func hurt() -> void:
	_p2(streams.get("hurt"), 0.9 * _v(), rng.randf_range(0.9, 1.1))

func reload() -> void:
	_p2(streams.get("reload"), 0.7 * _v(), 1.0)

func step(run: bool) -> void:
	var key := ("step_run_%d" if run else "step_%d") % (rng.randi() % 3)
	_p2(streams.get(key), 0.45 * _v(), rng.randf_range(0.85, 1.15))

func ricochet(pos: Vector3, parent: Node) -> void:
	_p3("ricochet_%d" % (rng.randi() % 3), pos, 0.75 * _v(), rng.randf_range(0.85, 1.2), parent)

func bounce(pos: Vector3, parent: Node) -> void:
	_p3("bounce", pos, 0.7 * _v(), rng.randf_range(0.9, 1.1), parent)

func pin() -> void:
	_p2(streams.get("pin"), 0.7 * _v(), 1.0)

func knife() -> void:
	_p2(streams.get("knife"), 0.8 * _v(), 1.0)

func streak_ready() -> void:
	_p2(streams.get("streak"), 0.8 * _v(), 1.0)

func uav_ping() -> void:
	_p2(streams.get("uav"), 0.7 * _v(), 1.0)

func flag() -> void:
	_p2(streams.get("flag"), 0.8 * _v(), 1.0)

func amb(on: bool, track: String = "amb") -> void:
	if on and not _amb_on:
		var s: AudioStream = streams.get(track, streams.get("amb"))
		if s == null:
			return
		amb_player.stream = s
		amb_player.volume_db = linear_to_db(0.35 * _v())
		amb_player.play()
		_amb_on = true
	elif not on and _amb_on:
		amb_player.stop()
		_amb_on = false

func music_menu(on: bool) -> void:
	if on and not _music_on:
		var s: AudioStream = streams.get("music_0", streams.get("music"))
		if s == null:
			return
		music_player.stream = s
		music_player.volume_db = linear_to_db(0.4 * _v())
		music_player.play()
		_music_on = true
	elif not on and _music_on:
		music_player.stop()
		_music_on = false
