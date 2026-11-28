extends SceneTree
## Composes the placeholder music in code and writes it to assets/audio as .wav files.
## Run with tools\render_music.ps1 (takes a minute or two). The game only plays the files,
## so replacing them with your own music needs no code.

const RATE := 22050
const SINE := 0
const SAW := 1
const SQUARE := 2
const TRIANGLE := 3


func _init() -> void:
	var out_dir := DataStore.find_root().path_join("assets/audio")
	DirAccess.make_dir_recursive_absolute(out_dir)
	for name: String in ["music_menu", "music_stage", "music_bloom", "music_pyre", "music_boss"]:
		var t0 := Time.get_ticks_msec()
		var w := _compose(name)
		var path := out_dir.path_join(name + ".wav")
		w.save_to_wav(path)
		print("%s: %.1f s of audio, rendered in %.1f s -> %s" % [name, w.data.size() / 2.0 / RATE, (Time.get_ticks_msec() - t0) / 1000.0, path])
	quit()


static func _hz(semitones_from_a2: int) -> float:
	return 110.0 * pow(2.0, semitones_from_a2 / 12.0)


## Adds one note to buf, wrapping at the end so the loop is seamless.
static func _note(buf: PackedFloat32Array, start: float, length: float, freq: float, wave: int, volume: float,
		attack: float, decay: float) -> void:
	var n := buf.size()
	var count := int(length * RATE)
	var s0 := int(start * RATE)
	var inc := freq / RATE
	var phase := 0.0
	var inv_attack := 1.0 / maxf(attack * RATE, 1.0)
	var decay_per := exp(-decay / RATE)
	var env := 1.0
	var release_from := count - int(0.02 * RATE)
	for i in count:
		phase += inc
		if phase >= 1.0:
			phase -= 1.0
		var v := 0.0
		match wave:
			SINE:
				v = sin(phase * TAU)
			SAW:
				v = phase * 2.0 - 1.0
			SQUARE:
				v = 1.0 if phase < 0.5 else -1.0
			_:
				v = 4.0 * absf(phase - 0.5) - 1.0
		env *= decay_per
		var a := env * minf(i * inv_attack, 1.0)
		if i > release_from:
			a *= float(count - i) / float(count - release_from)
		var k := (s0 + i) % n
		buf[k] += v * a * volume


static func _kick(buf: PackedFloat32Array, start: float, volume: float) -> void:
	var n := buf.size()
	var count := int(0.22 * RATE)
	var s0 := int(start * RATE)
	var phase := 0.0
	for i in count:
		var t := float(i) / RATE
		phase += (45.0 + 110.0 * exp(-t * 30.0)) / RATE
		buf[(s0 + i) % n] += sin(phase * TAU) * exp(-t * 14.0) * volume


static func _noise(buf: PackedFloat32Array, start: float, length: float, volume: float, decay: float, rng: RandomNumberGenerator) -> void:
	var n := buf.size()
	var count := int(length * RATE)
	var s0 := int(start * RATE)
	var prev := 0.0
	for i in count:
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev    # crude high-pass so it hisses rather than rumbles
		prev = w
		buf[(s0 + i) % n] += hp * exp(-float(i) / RATE * decay) * volume


func _compose(name: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	var bpm := 84.0
	var bars := 8
	# Chords as semitone offsets from A2: [root, third, fifth].
	var chords := [[0, 3, 7], [-4, 0, 3], [-9, -5, -2], [-2, 2, 5]]   # Am, F, C, G
	if name == "music_stage":
		bpm = 126.0
	elif name == "music_bloom":
		# Slower and uneasy: diminished and minor chords a semitone apart.
		bpm = 108.0
		chords = [[0, 3, 6], [-1, 2, 6], [0, 3, 7], [-4, -1, 3]]
	elif name == "music_pyre":
		# Heavy and marching: a Phrygian step down and back.
		bpm = 138.0
		chords = [[0, 3, 7], [1, 4, 8], [-2, 1, 5], [0, 3, 7]]
	elif name == "music_boss":
		bpm = 150.0
		chords = [[0, 3, 7], [1, 5, 8], [0, 3, 7], [-2, 1, 5]]       # Am, Bb, Am, Gm: darker
	var beat := 60.0 / bpm
	var bar := beat * 4.0
	var buf := PackedFloat32Array()
	buf.resize(int(bar * bars * RATE))

	for b in bars:
		var chord: Array = chords[(b / 2) % chords.size()]
		var t0 := b * bar
		# Pad: the chord, held for the bar, two octaves up, soft.
		for tone: int in chord:
			_note(buf, t0, bar, _hz(tone + 12), TRIANGLE, 0.05, 0.25, 0.25)
			_note(buf, t0, bar, _hz(tone + 12) * 1.004, SINE, 0.05, 0.3, 0.2)
		if name == "music_menu":
			# Slow arpeggio, one note a beat.
			for k in 4:
				_note(buf, t0 + k * beat, beat * 1.5, _hz(int(chord[(k + b) % 3]) + 24), SINE, 0.09, 0.01, 2.5)
			_note(buf, t0, bar, _hz(int(chord[0]) - 12), SINE, 0.16, 0.05, 0.4)
			continue
		var fast := name == "music_boss"
		# Bass: eighth notes on the root (sixteenths for the boss).
		var steps := 16 if fast else 8
		var step := bar / steps
		for k in steps:
			var tone := int(chord[0]) - 12 + (12 if (k % 8 == 7 and not fast) else 0)
			_note(buf, t0 + k * step, step * 0.9, _hz(tone), SAW, 0.14, 0.004, 7.0)
		# Lead arpeggio in sixteenths, walking up and down the chord.
		var pattern := [0, 1, 2, 1, 0, 2, 1, 2] if not fast else [0, 2, 1, 2, 0, 1, 2, 0]
		for k in 16:
			var idx: int = pattern[(k + b) % pattern.size()]
			var octave := 24 if ((k / 4 + b) % 2 == 0) else 12
			_note(buf, t0 + k * bar / 16.0, bar / 16.0 * 0.85, _hz(int(chord[idx]) + octave), SQUARE, 0.045, 0.003, 12.0)
		# Drums.
		for k in 4:
			_kick(buf, t0 + k * beat, 0.5)
			_noise(buf, t0 + k * beat + beat * 0.5, 0.05, 0.1, 70.0, rng)
			if k % 2 == 1:
				_noise(buf, t0 + k * beat, 0.16, 0.2, 22.0, rng)
			if fast:
				_kick(buf, t0 + k * beat + beat * 0.75, 0.3)

	# Soft-clip and convert to 16-bit.
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		var v := buf[i]
		v = v / (1.0 + absf(v))
		bytes.encode_s16(i * 2, int(clampf(v * 1.4, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w
