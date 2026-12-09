extends Node
## Plays sound effects. Autoloaded as `Sfx`.
## Sounds are asset ids (data/assets.json, "sounds") pointing at files; most have several
## takes and one is picked at random each time. The files in assets/audio/sfx are made in code
## by tools\render_sfx.ps1. If a file is missing, a tiny built-in placeholder plays instead.
##
## Short sounds share a pool of voices, the oldest being cut off when all are busy. Long
## sounds (a boss blowing up) have their own small pool, so a burst of gunfire cannot cut them
## short. Held sounds (a beam, a railgun charging) play for as long as hold() keeps being called.
## Everything goes through the "Sfx" bus, which evens out the loudness when many sounds play
## at once; the master bus has a limiter so the sum never distorts.

const RATE := 22050
const VOICES := 20
const LONG_VOICES := 6
const LONG_FROM := 0.6          # seconds: longer sounds use the long pool
const BUS_GAIN_DB := 12.0
const PAN_WIDTH := 0.8          # how far to the side a sound at the screen edge is heard

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer2D] = []
var _long: Array[AudioStreamPlayer2D] = []
var _next := 0
var _next_long := 0
var _last_play: Dictionary = {}
var _last_take: Dictionary = {}
var _held: Dictionary = {}      # key -> {"player", "id", "until", "target", "level"}
var _record: AudioEffectRecord = null   # --record-audio=<file.wav>: everything heard, for measuring
var _record_path := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		return
	_make_buses()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--record-audio="):
			_record_path = arg.get_slice("=", 1)
			_record = AudioEffectRecord.new()
			AudioServer.add_bus_effect(0, _record)
			_record.set_recording_active(true)
	for i in VOICES + LONG_VOICES:
		var p := AudioStreamPlayer2D.new()
		p.bus = &"Sfx"
		p.max_distance = 1000000.0
		p.attenuation = 1.0
		p.panning_strength = 2.0
		add_child(p)
		if i < VOICES:
			_players.append(p)
		else:
			_long.append(p)
	_streams["tick"] = _make(0.05, 1.0, func(t: float, _n: float) -> float:
		return sin(t * TAU * 900.0) * exp(-t * 70.0))
	_streams["laser"] = _make(0.11, 1.0, func(t: float, _n: float) -> float:
		return sin(t * TAU * lerpf(1500.0, 420.0, t / 0.11)) * exp(-t * 28.0) * 0.6)
	_streams["gun"] = _make(0.06, 1.0, func(t: float, n: float) -> float:
		return (n * 0.7 + sin(t * TAU * 160.0) * 0.5) * exp(-t * 60.0) * 0.6)
	_streams["explosion"] = _make(0.45, 0.25, func(t: float, n: float) -> float:
		return (n + sin(t * TAU * 55.0)) * exp(-t * 9.0) * 0.7)
	_streams["shield"] = _make(0.14, 1.0, func(t: float, n: float) -> float:
		return (sin(t * TAU * 330.0) + sin(t * TAU * 495.0) * 0.5 + n * 0.2) * exp(-t * 26.0) * 0.5)
	_streams["hull"] = _make(0.2, 0.4, func(t: float, n: float) -> float:
		return (n + sin(t * TAU * 90.0)) * exp(-t * 20.0) * 0.8)
	_streams["particle"] = _make(0.09, 1.0, func(t: float, n: float) -> float:
		return (sin(t * TAU * lerpf(900.0, 1800.0, t / 0.09)) * 0.5 + n * 0.25) * exp(-t * 35.0))
	_streams["beam"] = _make(0.14, 1.0, func(t: float, n: float) -> float:
		return (sin(t * TAU * 220.0) * 0.5 + sin(t * TAU * 331.0) * 0.3 + n * 0.1) * sin(t / 0.14 * PI))
	_streams["rail"] = _make(0.35, 1.0, func(t: float, n: float) -> float:
		return (n * exp(-t * 40.0) + sin(t * TAU * lerpf(2400.0, 300.0, minf(t / 0.08, 1.0))) * exp(-t * 12.0)) * 0.7)
	_streams["cannon"] = _make(0.22, 0.3, func(t: float, n: float) -> float:
		return (n * 0.8 + sin(t * TAU * 70.0)) * exp(-t * 22.0))
	_streams["missile"] = _make(0.3, 0.5, func(t: float, n: float) -> float:
		return n * (1.0 - exp(-t * 60.0)) * exp(-t * 9.0) * 0.8)
	_streams["empty"] = _make(0.08, 1.0, func(t: float, _n: float) -> float:
		return signf(sin(t * TAU * 180.0)) * 0.3 * exp(-t * 30.0))
	_streams["shockwave"] = _make(0.9, 0.2, func(t: float, n: float) -> float:
		return (n + sin(t * TAU * lerpf(90.0, 30.0, t))) * exp(-t * 4.0) * 0.9)
	_streams["alarm"] = _make(0.3, 1.0, func(t: float, _n: float) -> float:
		return signf(sin(t * TAU * (640.0 if t < 0.15 else 480.0))) * 0.22 * (1.0 - t / 0.3))
	_streams["buy"] = _make(0.18, 1.0, func(t: float, _n: float) -> float:
		var f := 880.0 if t < 0.07 else 1320.0
		return sin(t * TAU * f) * exp(-fmod(t, 0.07) * 25.0) * 0.5)


## Builds a 16-bit mono sample from f(time, white_noise). `lowpass` < 1 smooths the result.
func _make(length: float, lowpass: float, f: Callable) -> AudioStreamWAV:
	var n := int(length * RATE)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var prev := 0.0
	for i in n:
		var s: float = f.call(float(i) / RATE, rng.randf_range(-1.0, 1.0))
		prev = lerpf(prev, s, lowpass)
		bytes.encode_s16(i * 2, int(clampf(prev, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w


## Makes the "Sfx" and "Music" buses once. Sfx has a compressor: with thirty sounds at once
## the loudest are turned down instead of the sum clipping. The master has a limiter.
func _make_buses() -> void:
	if AudioServer.get_bus_index(&"Sfx") >= 0:
		return
	for bus_name: StringName in [&"Sfx", &"Music"]:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, &"Master")
	var comp := AudioEffectCompressor.new()
	comp.threshold = -22.0
	comp.ratio = 3.0
	comp.attack_us = 3000.0
	comp.release_ms = 150.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Sfx"), comp)
	# Measured on recordings of play: this puts gunfire near -26 dB and explosions near -18 dB at
	# the default volume settings, a few dB over the music.
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Sfx"), BUS_GAIN_DB)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, limiter)


func _level() -> float:
	return float(Settings.values["volume_master"]) * float(Settings.values["volume_sfx"])


func _start(stream: AudioStream, v: float, pitch: float, pan: float) -> void:
	var p: AudioStreamPlayer2D
	if stream.get_length() >= LONG_FROM:
		p = _long[_next_long]
		_next_long = (_next_long + 1) % LONG_VOICES
	else:
		p = _players[_next]
		_next = (_next + 1) % VOICES
	var size := get_viewport().get_visible_rect().size
	p.position = Vector2(size.x * (0.5 + 0.5 * clampf(pan, -1.0, 1.0) * PAN_WIDTH), size.y * 0.5)
	p.stream = stream
	p.volume_db = linear_to_db(v)
	p.pitch_scale = pitch
	p.play()


func _too_soon(id: String, min_gap: float) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if min_gap > 0.0 and now - float(_last_play.get(id, -10.0)) < min_gap:
		return true
	_last_play[id] = now
	return false


## Plays a built-in placeholder by name. `min_gap` (seconds) throttles rapid repeats.
func play(id: String, volume: float = 1.0, pitch: float = 1.0, min_gap: float = 0.0, pan: float = 0.0) -> void:
	if not _streams.has(id) or _too_soon(id, min_gap):
		return
	var v := volume * _level()
	if v > 0.001:
		_start(_streams[id], v, pitch, pan)


## Plays a sound by asset id (see data/assets.json). `min_gap` (seconds) throttles rapid
## repeats of the same sound; `pan` is where it is heard, -1 (left edge) to 1 (right edge).
func play_asset(id: String, volume: float = 1.0, pitch: float = 1.0, min_gap: float = 0.0, pan: float = 0.0) -> void:
	if _players.is_empty():
		return
	var entry := Assets.sound(id)
	if entry[0] == null:
		return
	if entry[0] is String:
		play(entry[0], volume * float(entry[1]), pitch, min_gap, pan)
		return
	if _too_soon(id, min_gap):
		return
	var v: float = volume * float(entry[1]) * _level()
	if v <= 0.001:
		return
	_start(_take(id, entry[0]), v, pitch, pan)


## One of a sound's takes, never the same one twice running.
func _take(id: String, sound: Variant) -> AudioStream:
	if sound is AudioStream:
		return sound
	var takes: Array = sound
	var k := randi() % takes.size()
	if k == int(_last_take.get(id, -1)):
		k = (k + 1) % takes.size()
	_last_take[id] = k
	return takes[k]


## Keeps a held sound going: call it every frame (or at least every `linger` seconds) while
## the thing is happening. It fades in, and fades out once the calls stop. `key` tells held
## sounds apart (one per weapon slot); calling with another id on the same key swaps the sound.
func hold(key: String, id: String, volume: float = 1.0, pitch: float = 1.0, linger: float = 0.15) -> void:
	if _players.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	var h: Dictionary = _held.get(key, {})
	if h.is_empty() or h["id"] != id:
		var entry := Assets.sound(id)
		if entry[0] is String:
			# Classic sounds have no held version: a beam is a string of short blips, as it was.
			play(entry[0], volume * float(entry[1]), randf_range(0.95, 1.05), 0.045)
			return
		if entry[0] == null:
			return
		if not h.is_empty():
			(h["player"] as AudioStreamPlayer).queue_free()
		var p := AudioStreamPlayer.new()
		p.bus = &"Sfx"
		p.stream = _take(id, entry[0])
		p.volume_db = -60.0
		add_child(p)
		p.play(randf() * p.stream.get_length())
		h = {"player": p, "id": id, "level": 0.0, "gain": float(entry[1])}
		_held[key] = h
	h["until"] = now + linger
	h["target"] = volume * float(h["gain"])
	(h["player"] as AudioStreamPlayer).pitch_scale = pitch


func _process(delta: float) -> void:
	if _held.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	var level := _level()
	for key: String in _held.keys():
		var h: Dictionary = _held[key]
		var p := h["player"] as AudioStreamPlayer
		if now > float(h["until"]):
			h["level"] = float(h["level"]) - delta / 0.09
			if float(h["level"]) <= 0.0:
				p.queue_free()
				_held.erase(key)
				continue
		else:
			h["level"] = minf(1.0, float(h["level"]) + delta / 0.04)
		p.volume_db = linear_to_db(maxf(float(h["level"]) * float(h["target"]) * level, 0.0001))


func _exit_tree() -> void:
	if _record != null and _record.is_recording_active():
		var take := _record.get_recording()
		_record.set_recording_active(false)
		if take != null:
			take.save_to_wav(_record_path)
