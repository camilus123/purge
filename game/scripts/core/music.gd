extends Node
## Plays looping music with a cross-fade between tracks. Autoloaded as `Music`.
## Tracks are asset ids (data/assets.json, "sounds") pointing at .ogg or .wav files in
## assets/audio/music (see assets/CREDITS.md for who made them). Each entry's "volume" evens the
## tracks out: they are set so that every track plays at the same loudness (-18 LUFS).

var _player_a: AudioStreamPlayer
var _player_b: AudioStreamPlayer
var _active: AudioStreamPlayer
var _wanted: String = ""
var _playing: String = ""
var _fade: float = 1.0
var _gain: Dictionary = {}      # player -> its track's own volume from the manifest
var _dip: float = 0.0           # seconds left of playing quietly under a jingle


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_player_a = AudioStreamPlayer.new()
	_player_b = AudioStreamPlayer.new()
	add_child(_player_a)
	add_child(_player_b)
	if AudioServer.get_bus_index(&"Music") >= 0:
		_player_a.bus = &"Music"
		_player_b.bus = &"Music"
	_active = _player_a


## Asks for a track; it fades in over the current one. "" fades the music out.
func play(asset_id: String) -> void:
	_wanted = asset_id


## Starts the wanted track again from its file: the settings switched between new and classic.
func reload() -> void:
	_playing = "(reload)"


## Turns the music down for a moment, so a short jingle (stage cleared) can be heard over it.
func dip(seconds: float) -> void:
	_dip = maxf(_dip, seconds)


func _process(delta: float) -> void:
	var volume: float = float(Settings.values["volume_master"]) * float(Settings.values["volume_music"])
	if _wanted != _playing:
		var stream := _resolve(_wanted)
		if _wanted == "" or stream != null:
			_playing = _wanted
			var other := _player_b if _active == _player_a else _player_a
			if stream != null:
				other.stream = stream
				_gain[other] = float(Assets.sound(_wanted)[1])
				other.volume_db = -60.0
				other.play()
			_active = other
			_fade = 0.0
	_fade = minf(1.0, _fade + delta / 1.2)
	_dip = maxf(0.0, _dip - delta)
	volume *= lerpf(1.0, 0.35, clampf(_dip / 0.4, 0.0, 1.0))
	for p: AudioStreamPlayer in [_player_a, _player_b]:
		var target := (_fade if p == _active else 1.0 - _fade) * volume * 0.8 * float(_gain.get(p, 1.0))
		if p == _active and _playing == "":
			target = 0.0
		if target <= 0.001:
			if p.playing and p != _active:
				p.stop()
			p.volume_db = -60.0
		else:
			p.volume_db = linear_to_db(target)


func _resolve(asset_id: String) -> AudioStream:
	if asset_id == "":
		return null
	var entry := Assets.sound(asset_id)
	if not (entry[0] is AudioStream):
		return null
	var s: AudioStream = entry[0]
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	elif s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = w.data.size() / (2 if w.format == AudioStreamWAV.FORMAT_16_BITS else 1) / (2 if w.stereo else 1)
	return s
