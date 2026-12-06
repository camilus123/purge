extends SceneTree
## Makes every sound effect in code and writes it to assets/audio/sfx as .wav files (44.1 kHz,
## 16 bit, mono). Run with tools\render_sfx.ps1 (about half a minute). The game only plays the
## files named in data/assets.json, so replacing a sound with your own recording needs no code.
##
## Each sound is built from a few layers: a short hard start (the "click" that makes it
## punchy), a body (the pitch or the rumble that gives it its character) and a tail. Most
## sounds are written several times with slightly different numbers, and the game picks one
## at random, so a gun that fires twenty times a second does not sound like a loop.

const RATE := 44100
const SINE := 0
const SAW := 1
const SQUARE := 2
const TRIANGLE := 3
const LOW := 0
const BAND := 1
const HIGH := 2

var _rng := RandomNumberGenerator.new()
var _out_dir := ""
var _only := ""


func _init() -> void:
	_out_dir = DataStore.find_root().path_join("assets/audio/sfx")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	var t0 := Time.get_ticks_msec()
	_weapons()
	_specials()
	_explosions()
	_ship()
	_enemies()
	_events()
	_ui()
	print("Sound effects rendered in %.1f s -> %s" % [(Time.get_ticks_msec() - t0) / 1000.0, _out_dir])
	quit()


# ---------------------------------------------------------------------------- the toolkit

func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


## A value that differs a little between the variants of one sound.
func _v(value: float, spread: float = 0.06) -> float:
	return value * (1.0 + _rng.randf_range(-spread, spread))


## Adds a tone to buf. Its pitch glides from f0 to f1 over `glide` seconds (then stays); its
## loudness rises over `attack` seconds and then falls off at `decay` (per second, exp).
func _tone(buf: PackedFloat32Array, start: float, length: float, wave: int, f0: float, f1: float, glide: float,
		amp: float, attack: float, decay: float, wobble_hz: float = 0.0, wobble: float = 0.0) -> void:
	var s0 := int(start * RATE)
	var count := mini(int(length * RATE), buf.size() - s0)
	var phase := _rng.randf() if wave != SINE else 0.0
	var ratio := f1 / f0
	var inv_glide := 1.0 / maxf(glide * RATE, 1.0)
	var inv_attack := 1.0 / maxf(attack * RATE, 1.0)
	var per := exp(-decay / RATE)
	var env := 1.0
	var fade_from := count - int(0.004 * RATE)
	for i in count:
		var g := minf(i * inv_glide, 1.0)
		var f := f0 * pow(ratio, g)
		if wobble > 0.0:
			f *= 1.0 + wobble * sin(TAU * wobble_hz * i / RATE)
		phase += f / RATE
		phase -= floorf(phase)
		var s := 0.0
		match wave:
			SINE:
				s = sin(phase * TAU)
			SAW:
				s = phase * 2.0 - 1.0
			SQUARE:
				s = 1.0 if phase < 0.5 else -1.0
			TRIANGLE:
				s = absf(phase * 4.0 - 2.0) - 1.0
		var a := env * minf(i * inv_attack, 1.0)
		if i > fade_from:
			a *= float(count - i) / (count - fade_from)
		env *= per
		buf[s0 + i] += s * a * amp


## White noise with the same rise and fall as a tone.
func _noise(length: float, attack: float, decay: float) -> PackedFloat32Array:
	var b := _buf(length)
	var inv_attack := 1.0 / maxf(attack * RATE, 1.0)
	var per := exp(-decay / RATE)
	var env := 1.0
	for i in b.size():
		b[i] = _rng.randf_range(-1.0, 1.0) * env * minf(i * inv_attack, 1.0)
		env *= per
	return b


## Filters buf in place. The cutoff glides from f0 to f1 over the whole buffer. `q` above 1
## rings at the cutoff (a whistle in the noise).
func _filter(buf: PackedFloat32Array, mode: int, f0: float, f1: float, q: float = 0.7) -> void:
	var n := buf.size()
	if n == 0:
		return
	var ic1 := 0.0
	var ic2 := 0.0
	var k := 1.0 / q
	var a1 := 0.0
	var a2 := 0.0
	var a3 := 0.0
	var ratio := f1 / f0
	for i in n:
		if i % 32 == 0:
			var f := minf(f0 * pow(ratio, float(i) / n), RATE * 0.45)
			var g := tan(PI * f / RATE)
			a1 = 1.0 / (1.0 + g * (g + k))
			a2 = g * a1
			a3 = g * a2
		var x := buf[i]
		var v3 := x - ic2
		var v1 := a1 * ic1 + a2 * v3
		var v2 := ic2 + a2 * ic1 + a3 * v3
		ic1 = 2.0 * v1 - ic1
		ic2 = 2.0 * v2 - ic2
		match mode:
			LOW:
				buf[i] = v2
			BAND:
				buf[i] = v1
			HIGH:
				buf[i] = x - k * v1 - v2


func _mix(dst: PackedFloat32Array, src: PackedFloat32Array, gain: float, at: float = 0.0) -> void:
	var s0 := int(at * RATE)
	var count := mini(src.size(), dst.size() - s0)
	for i in count:
		dst[s0 + i] += src[i] * gain


## Soft clipping: makes a sound denser and rougher.
func _drive(buf: PackedFloat32Array, amount: float) -> void:
	var norm := 1.0 / tanh(amount)
	for i in buf.size():
		buf[i] = tanh(buf[i] * amount) * norm


## A few quiet, duller repeats: the sound rolling away into the distance.
func _echo(buf: PackedFloat32Array, delay: float, feedback: float, amount: float, dull: float = 0.4) -> void:
	var d := int(delay * RATE)
	var wet := PackedFloat32Array()
	wet.resize(buf.size())
	var low := 0.0
	for i in range(d, buf.size()):
		var s := buf[i - d] * amount + wet[i - d] * feedback
		low = lerpf(low, s, dull)
		wet[i] = low
	for i in buf.size():
		buf[i] += wet[i]


## Loudness over the whole sound: straight until `hold`, then down to nothing at the end.
func _fade_out(buf: PackedFloat32Array, hold: float) -> void:
	var s0 := int(hold * RATE)
	var n := buf.size()
	for i in range(s0, n):
		var k := float(n - i) / (n - s0)
		buf[i] *= k * k


## Makes a buffer loop without a click: its last `overlap` seconds are blended into its start
## and cut off.
func _loop(buf: PackedFloat32Array, overlap: float) -> PackedFloat32Array:
	var o := int(overlap * RATE)
	var n := buf.size() - o
	var out := buf.slice(0, n)
	for i in o:
		var k := float(i) / o
		out[i] = buf[i] * sqrt(k) + buf[n + i] * sqrt(1.0 - k)
	return out


## Removes any offset, brings the loudest point to `peak` and writes the file.
func _save(name: String, buf: PackedFloat32Array, peak: float = 0.9, looped: bool = false) -> void:
	var n := buf.size()
	var mean := 0.0
	for i in n:
		mean += buf[i]
	mean /= maxf(n, 1.0)
	var top := 0.0001
	for i in n:
		buf[i] -= mean
		top = maxf(top, absf(buf[i]))
	var gain := peak / top
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var edge := int(0.003 * RATE)
	for i in n:
		var s := buf[i] * gain
		if not looped:
			if i < 32:
				s *= i / 32.0
			if i > n - edge:
				s *= float(n - i) / edge
		bytes.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	w.save_to_wav(_out_dir.path_join(name + ".wav"))


## Runs `make` once per variant, each with its own random numbers, and saves the results as
## name_1.wav, name_2.wav...
func _variants(name: String, count: int, peak: float, make: Callable) -> void:
	if _only != "" and not name.begins_with(_only):
		return
	for k in count:
		_rng.seed = hash(name) + k * 7919
		_save("%s_%d" % [name, k + 1] if count > 1 else name, make.call(), peak)


func _one(name: String, peak: float, make: Callable) -> void:
	if _only != "" and not name.begins_with(_only):
		return
	_rng.seed = hash(name)
	_save(name, make.call(), peak, false)


func _one_loop(name: String, peak: float, make: Callable) -> void:
	if _only != "" and not name.begins_with(_only):
		return
	_rng.seed = hash(name)
	_save(name, make.call(), peak, true)


# ---------------------------------------------------------------------------- weapons

func _weapons() -> void:
	# Pulse laser: a quick falling "pew" with a hard start and a little low thump under it.
	_variants("laser", 4, 0.8, func() -> PackedFloat32Array:
		var b := _buf(0.17)
		var top := _v(2500.0)
		_tone(b, 0.0, 0.15, SAW, top, _v(430.0), 0.085, 0.45, 0.001, 26.0)
		_tone(b, 0.0, 0.15, SINE, top * 1.5, _v(640.0), 0.07, 0.4, 0.001, 34.0)
		_filter(b, LOW, 6500.0, 1800.0)
		_tone(b, 0.0, 0.07, SINE, 210.0, 95.0, 0.05, 0.5, 0.001, 45.0)
		var click := _noise(0.012, 0.0005, 300.0)
		_filter(click, HIGH, 3000.0, 3000.0)
		_mix(b, click, 0.5)
		return b)
	# Scatter emitter: a fizzing burst that opens upwards, many small charges at once.
	_variants("particle", 4, 0.8, func() -> PackedFloat32Array:
		var b := _buf(0.2)
		var fizz := _noise(0.18, 0.004, 24.0)
		_filter(fizz, BAND, _v(1100.0), _v(4200.0), 2.5)
		_mix(b, fizz, 1.6)
		_tone(b, 0.0, 0.16, SQUARE, _v(520.0), _v(1300.0), 0.1, 0.16, 0.002, 22.0, 60.0, 0.08)
		_tone(b, 0.0, 0.09, SINE, 170.0, 110.0, 0.06, 0.55, 0.001, 36.0)
		_filter(b, LOW, 9000.0, 3500.0)
		return b)
	# Chain gun: a dry, short mechanical knock. Heard twenty times a second, so it stays small.
	_variants("chaingun", 5, 0.8, func() -> PackedFloat32Array:
		var b := _buf(0.085)
		var bang := _noise(0.07, 0.0005, 85.0)
		_filter(bang, LOW, _v(4200.0, 0.12), 900.0)
		_mix(b, bang, 0.9)
		_tone(b, 0.0, 0.06, SINE, _v(190.0, 0.1), 85.0, 0.035, 0.8, 0.0005, 60.0)
		var tick := _noise(0.006, 0.0003, 500.0)
		_filter(tick, HIGH, 4500.0, 4500.0)
		_mix(b, tick, 0.45)
		_drive(b, 1.6)
		return b)
	# Flak cannon: a heavy thump with a short roll after it.
	_variants("flak", 4, 0.85, func() -> PackedFloat32Array:
		var b := _buf(0.5)
		_tone(b, 0.0, 0.3, SINE, _v(150.0), 48.0, 0.14, 0.6, 0.001, 13.0)
		_tone(b, 0.0, 0.2, TRIANGLE, _v(340.0), 110.0, 0.1, 0.4, 0.001, 20.0)
		var bang := _noise(0.3, 0.001, 20.0)
		_filter(bang, LOW, _v(2800.0), 380.0)
		_mix(b, bang, 1.4)
		var crack := _noise(0.02, 0.0005, 220.0)
		_filter(crack, BAND, 2400.0, 1600.0, 1.2)
		_mix(b, crack, 0.7)
		_drive(b, 2.2)
		_echo(b, _v(0.071), 0.3, 0.22, 0.25)
		_fade_out(b, 0.25)
		return b)
	# Coil rail: a hard crack, a very short falling zap and a heavy kick, then air rushing in
	# behind the shot. No ringing tones: at one or two shots a second they pile up.
	_variants("rail", 3, 0.9, func() -> PackedFloat32Array:
		var b := _buf(0.7)
		var crack := _noise(0.025, 0.0003, 170.0)
		_filter(crack, HIGH, 1800.0, 1800.0)
		_mix(b, crack, 1.0)
		_tone(b, 0.0, 0.1, TRIANGLE, _v(2400.0), 150.0, 0.055, 0.7, 0.0005, 30.0)
		_tone(b, 0.0, 0.3, SINE, _v(135.0), 50.0, 0.12, 0.45, 0.001, 12.0)
		_tone(b, 0.0, 0.2, TRIANGLE, _v(300.0), 100.0, 0.09, 0.4, 0.001, 20.0)
		_drive(b, 2.0)
		var rush := _noise(0.6, 0.004, 9.0)
		_filter(rush, BAND, _v(2000.0), 350.0, 1.1)
		_mix(b, rush, 1.5)
		_echo(b, _v(0.081), 0.3, 0.18, 0.25)
		_fade_out(b, 0.3)
		return b)
	# Coil rail charging: a soft, low hum of coils filling up. The game raises its pitch as the
	# charge fills and turns it right down once it is full, so holding a charged shot is quiet.
	_one_loop("rail_charge", 0.6, func() -> PackedFloat32Array:
		var b := _buf(1.2)
		_tone(b, 0.0, 1.2, TRIANGLE, 165.0, 165.0, 1.0, 0.45, 0.0, 0.0)
		_tone(b, 0.0, 1.2, SINE, 247.5, 247.5, 1.0, 0.35, 0.0, 0.0)
		_tone(b, 0.0, 1.2, SINE, 330.5, 330.5, 1.0, 0.3, 0.0, 0.0)
		_tone(b, 0.0, 1.2, TRIANGLE, 495.0, 495.0, 1.0, 0.15, 0.0, 0.0)
		_filter(b, LOW, 1200.0, 1200.0)
		for i in b.size():
			b[i] *= 0.85 + 0.15 * sin(TAU * 5.0 * i / RATE)
		return _loop(b, 0.2))
	# Coil rail fully charged: one small click, so the player knows without looking.
	_one("rail_ready", 0.6, func() -> PackedFloat32Array:
		var b := _buf(0.09)
		_tone(b, 0.0, 0.08, SINE, 880.0, 880.0, 1.0, 0.5, 0.001, 40.0)
		_tone(b, 0.0, 0.05, SINE, 1320.0, 1320.0, 1.0, 0.3, 0.001, 60.0)
		return b)
	# Lance and Sunlance beams: a smooth, steady hum, a fifth over a deep note, slowly
	# shimmering. No buzz and no fast flutter: it is held for most of a stage.
	_one_loop("beam", 0.6, func() -> PackedFloat32Array:
		var b := _buf(1.2)
		_tone(b, 0.0, 1.2, TRIANGLE, 147.0, 147.0, 1.0, 0.45, 0.0, 0.0)
		_tone(b, 0.0, 1.2, SINE, 220.0, 220.0, 1.0, 0.4, 0.0, 0.0)
		_tone(b, 0.0, 1.2, SINE, 294.5, 294.5, 1.0, 0.35, 0.0, 0.0)
		_tone(b, 0.0, 1.2, TRIANGLE, 441.0, 441.0, 1.0, 0.25, 0.0, 0.0)
		_tone(b, 0.0, 1.2, SINE, 882.0, 882.0, 1.0, 0.1, 0.0, 0.0, 5.0, 0.004)
		_filter(b, LOW, 1800.0, 1800.0)
		var air := _noise(1.2, 0.0, 0.0)
		_filter(air, BAND, 2400.0, 2400.0, 1.2)
		_mix(b, air, 0.05)
		for i in b.size():
			b[i] *= 0.9 + 0.1 * sin(TAU * 5.0 * i / RATE)
		return _loop(b, 0.2))
	# Arc phaser: the same idea, but electric: it buzzes and crackles as it sweeps.
	_one_loop("phaser", 0.6, func() -> PackedFloat32Array:
		var b := _buf(1.2)
		_tone(b, 0.0, 1.2, SQUARE, 147.0, 147.0, 1.0, 0.22, 0.0, 0.0, 6.0, 0.03)
		_tone(b, 0.0, 1.2, SAW, 220.7, 220.7, 1.0, 0.22, 0.0, 0.0, 6.0, 0.03)
		_tone(b, 0.0, 1.2, SINE, 441.0, 441.0, 1.0, 0.2, 0.0, 0.0, 9.0, 0.05)
		_filter(b, LOW, 2600.0, 2600.0, 2.0)
		var spark := _buf(1.2)
		for i in spark.size():
			if _rng.randf() < 0.004:
				spark[i] = _rng.randf_range(-1.0, 1.0)
		_filter(spark, BAND, 4200.0, 4200.0, 2.5)
		_mix(b, spark, 1.0)
		for i in b.size():
			b[i] *= 0.75 + 0.25 * sin(TAU * 52.0 * i / RATE)
		return _loop(b, 0.2))


# ---------------------------------------------------------------------------- specials

func _specials() -> void:
	# Missiles leaving the rails: a rush of air that opens and closes, with a low push.
	_variants("missile", 3, 0.8, func() -> PackedFloat32Array:
		var b := _buf(0.55)
		var rush := _noise(0.55, 0.03, 6.5)
		_filter(rush, BAND, _v(500.0), _v(3200.0), 1.4)
		_mix(b, rush, 1.5)
		_tone(b, 0.0, 0.2, SINE, 130.0, 70.0, 0.12, 0.3, 0.002, 16.0)
		var hiss := _noise(0.5, 0.05, 8.0)
		_filter(hiss, HIGH, 5000.0, 2500.0)
		_mix(b, hiss, 0.25)
		_fade_out(b, 0.3)
		return b)
	# Hornet swarm: many small rockets, a ripple of short puffs.
	_variants("swarm", 2, 0.8, func() -> PackedFloat32Array:
		var b := _buf(0.6)
		for k in 9:
			var puff := _noise(0.12, 0.004, 30.0)
			_filter(puff, BAND, _v(900.0, 0.3), _v(3800.0, 0.3), 1.8)
			_mix(b, puff, 0.8, k * 0.035 + _rng.randf() * 0.012)
		_tone(b, 0.0, 0.2, SINE, 140.0, 70.0, 0.12, 0.5, 0.002, 16.0)
		_fade_out(b, 0.4)
		return b)
	# Breaker torpedo: heavier and slower, a deep push and a long rush.
	_variants("torpedo", 2, 0.85, func() -> PackedFloat32Array:
		var b := _buf(0.9)
		_tone(b, 0.0, 0.45, SINE, 100.0, 44.0, 0.25, 0.5, 0.003, 7.0)
		var rush := _noise(0.9, 0.06, 4.0)
		_filter(rush, BAND, _v(260.0), _v(1500.0), 1.2)
		_mix(b, rush, 2.4)
		_drive(b, 1.5)
		_fade_out(b, 0.4)
		return b)
	# Cluster bomb: a hollow pop from the launcher.
	_variants("cluster", 2, 0.8, func() -> PackedFloat32Array:
		var b := _buf(0.4)
		_tone(b, 0.0, 0.25, SINE, _v(240.0), 80.0, 0.09, 0.9, 0.001, 15.0)
		var pop := _noise(0.2, 0.001, 30.0)
		_filter(pop, BAND, 900.0, 500.0, 2.2)
		_mix(b, pop, 1.3)
		_echo(b, 0.06, 0.25, 0.2)
		_fade_out(b, 0.2)
		return b)
	# Mine layer: a metal clunk and the mine's arming beep.
	_variants("mine", 2, 0.75, func() -> PackedFloat32Array:
		var b := _buf(0.32)
		var clunk := _noise(0.08, 0.0005, 60.0)
		_filter(clunk, BAND, _v(700.0), 400.0, 3.0)
		_mix(b, clunk, 1.4)
		_tone(b, 0.0, 0.08, SINE, 160.0, 90.0, 0.05, 0.6, 0.001, 40.0)
		_tone(b, 0.12, 0.05, SINE, 1760.0, 1760.0, 1.0, 0.25, 0.002, 20.0)
		_tone(b, 0.2, 0.08, SINE, 2349.0, 2349.0, 1.0, 0.25, 0.002, 18.0)
		return b)
	# Shockwave bomb: the biggest sound in the game. A falling roar and a slow, deep wave.
	_one("shockwave", 0.95, func() -> PackedFloat32Array:
		var b := _buf(1.8)
		_tone(b, 0.0, 1.6, SINE, 150.0, 30.0, 0.9, 0.8, 0.004, 2.6)
		var roar := _noise(1.6, 0.01, 3.2)
		_filter(roar, LOW, 7000.0, 160.0)
		_mix(b, roar, 1.3)
		var crack := _noise(0.05, 0.0005, 90.0)
		_filter(crack, HIGH, 1800.0, 1800.0)
		_mix(b, crack, 0.8)
		_drive(b, 2.6)
		_echo(b, 0.127, 0.45, 0.3, 0.2)
		_fade_out(b, 0.7)
		return b)
	# Nothing left to fire: two dry clicks.
	_one("empty", 0.6, func() -> PackedFloat32Array:
		var b := _buf(0.16)
		for at: float in [0.0, 0.075]:
			var click := _noise(0.02, 0.0003, 200.0)
			_filter(click, BAND, 1500.0, 900.0, 3.0)
			_mix(b, click, 1.0, at)
			_tone(b, at, 0.03, SQUARE, 150.0, 120.0, 0.03, 0.2, 0.0005, 80.0)
		return b)


# ---------------------------------------------------------------------------- explosions

func _blast(length: float, low_from: float, low_to: float, bright: float, body: float, rough: float, echo: float) -> PackedFloat32Array:
	var b := _buf(length)
	_tone(b, 0.0, length * 0.8, SINE, _v(low_from, 0.12), low_to, length * 0.4, body * 0.5, 0.001, 4.5 / length)
	_tone(b, 0.0, length * 0.5, TRIANGLE, _v(low_from * 2.7, 0.12), low_to * 2.3, length * 0.3, body * 0.35, 0.001, 7.0 / length)
	var roar := _noise(length * 0.9, 0.002, 5.0 / length)
	_filter(roar, LOW, _v(bright, 0.15), 320.0)
	_mix(b, roar, 1.6)
	var crack := _noise(0.03, 0.0004, 150.0)
	_filter(crack, HIGH, 2200.0, 2200.0)
	_mix(b, crack, 0.6)
	# Debris: a few late, small pops.
	for k in int(length * 8.0):
		var pop := _noise(0.03, 0.001, 120.0)
		_filter(pop, BAND, _v(1400.0, 0.5), 700.0, 2.0)
		_mix(b, pop, 0.25, 0.05 + _rng.randf() * length * 0.5)
	_drive(b, rough)
	if echo > 0.0:
		_echo(b, _v(0.083), 0.4, echo, 0.25)
	_fade_out(b, length * 0.35)
	return b


func _explosions() -> void:
	_variants("explosion_small", 5, 0.8, func() -> PackedFloat32Array:
		return _blast(0.38, 170.0, 60.0, 4200.0, 0.8, 1.8, 0.0))
	_variants("explosion_medium", 4, 0.88, func() -> PackedFloat32Array:
		return _blast(0.75, 125.0, 42.0, 3400.0, 1.0, 2.2, 0.2))
	_variants("explosion_large", 3, 0.95, func() -> PackedFloat32Array:
		return _blast(1.4, 95.0, 30.0, 2800.0, 1.2, 2.6, 0.3))
	# A boss going down: several blasts running into each other and a long rumble under them.
	_one("explosion_boss", 0.97, func() -> PackedFloat32Array:
		var b := _buf(3.2)
		for k in 6:
			_mix(b, _blast(1.2, 110.0, 34.0, 3000.0, 1.0, 2.2, 0.0), 0.7, k * 0.21 + _rng.randf() * 0.08)
		_mix(b, _blast(2.4, 80.0, 24.0, 2400.0, 1.4, 2.8, 0.3), 1.2, 0.7)
		_tone(b, 0.0, 3.0, SINE, 60.0, 34.0, 2.5, 0.4, 0.3, 1.2)
		_drive(b, 1.6)
		_fade_out(b, 1.6)
		return b)
	# The player's own ship: a blast and a falling tone as the power dies.
	_one("player_death", 0.97, func() -> PackedFloat32Array:
		var b := _buf(2.4)
		_mix(b, _blast(1.8, 100.0, 28.0, 3200.0, 1.3, 2.6, 0.3), 1.0)
		_tone(b, 0.05, 1.6, SAW, 520.0, 60.0, 1.4, 0.25, 0.01, 1.8)
		_filter(b, LOW, 8000.0, 500.0)
		_fade_out(b, 1.2)
		return b)


# ---------------------------------------------------------------------------- the player's ship

func _ship() -> void:
	# Shield taking a hit: a glassy ring, not a thud. The shield is holding.
	_variants("shield_hit", 4, 0.75, func() -> PackedFloat32Array:
		var b := _buf(0.3)
		var f := _v(1180.0, 0.1)
		_tone(b, 0.0, 0.28, SINE, f, f * 0.97, 0.2, 0.5, 0.001, 16.0)
		_tone(b, 0.0, 0.2, SINE, f * 1.51, f * 1.48, 0.2, 0.3, 0.001, 24.0)
		_tone(b, 0.0, 0.14, SINE, f * 2.27, f * 2.2, 0.2, 0.2, 0.001, 34.0)
		var fizz := _noise(0.08, 0.0005, 50.0)
		_filter(fizz, BAND, 3200.0, 1800.0, 2.0)
		_mix(b, fizz, 0.7)
		_tone(b, 0.0, 0.05, SINE, 240.0, 150.0, 0.04, 0.3, 0.001, 60.0)
		return b)
	# Hull taking a hit: metal being struck. This one should worry the player.
	_variants("hull_hit", 4, 0.9, func() -> PackedFloat32Array:
		var b := _buf(0.4)
		var bang := _noise(0.2, 0.0005, 28.0)
		_filter(bang, LOW, _v(2400.0), 450.0)
		_mix(b, bang, 1.4)
		_tone(b, 0.0, 0.2, SINE, 130.0, 60.0, 0.1, 0.5, 0.001, 18.0)
		for f: float in [283.0, 431.0, 677.0, 1093.0]:
			_tone(b, 0.0, 0.35, SINE, _v(f), _v(f) * 0.99, 0.3, 0.22, 0.001, _v(13.0, 0.3))
		_drive(b, 2.4)
		_fade_out(b, 0.2)
		return b)
	# Shield gone: the hum drops away and dies.
	_one("shield_down", 0.8, func() -> PackedFloat32Array:
		var b := _buf(0.7)
		_tone(b, 0.0, 0.65, SAW, 880.0, 110.0, 0.5, 0.4, 0.002, 3.5)
		_tone(b, 0.0, 0.65, SINE, 1320.0, 165.0, 0.5, 0.35, 0.002, 4.5)
		_filter(b, LOW, 5000.0, 600.0)
		var crackle := _noise(0.3, 0.001, 12.0)
		_filter(crackle, BAND, 2600.0, 900.0, 2.5)
		_mix(b, crackle, 0.8)
		_fade_out(b, 0.3)
		return b)
	# Shield back: a rising shimmer.
	_one("shield_up", 0.7, func() -> PackedFloat32Array:
		var b := _buf(0.55)
		_tone(b, 0.0, 0.5, SINE, 392.0, 1175.0, 0.3, 0.4, 0.02, 4.0)
		_tone(b, 0.0, 0.5, TRIANGLE, 588.0, 1762.0, 0.3, 0.25, 0.02, 5.0)
		_tone(b, 0.28, 0.25, SINE, 2349.0, 2349.0, 1.0, 0.2, 0.005, 12.0)
		_echo(b, 0.07, 0.3, 0.25)
		_fade_out(b, 0.3)
		return b)
	# Hull low: two soft, urgent notes. It repeats, so it must not grate.
	_one("alarm", 0.6, func() -> PackedFloat32Array:
		var b := _buf(0.36)
		_tone(b, 0.0, 0.14, SQUARE, 740.0, 740.0, 1.0, 0.4, 0.004, 6.0)
		_tone(b, 0.17, 0.16, SQUARE, 554.0, 554.0, 1.0, 0.4, 0.004, 6.0)
		_filter(b, LOW, 2200.0, 1600.0)
		return b)
	# A pickup collected: a small bright chime. The game raises its pitch for better ones.
	_one("pickup", 0.7, func() -> PackedFloat32Array:
		var b := _buf(0.28)
		_tone(b, 0.0, 0.12, SINE, 1319.0, 1319.0, 1.0, 0.5, 0.002, 18.0)
		_tone(b, 0.0, 0.12, TRIANGLE, 2637.0, 2637.0, 1.0, 0.15, 0.002, 26.0)
		_tone(b, 0.07, 0.2, SINE, 1976.0, 1976.0, 1.0, 0.5, 0.002, 14.0)
		_tone(b, 0.07, 0.2, TRIANGLE, 3951.0, 3951.0, 1.0, 0.12, 0.002, 22.0)
		return b)


# ---------------------------------------------------------------------------- enemies

func _enemies() -> void:
	# Enemy fire is heard all the time, so it is short, soft and low in the mix. One voice per
	# faction: Frontier guns snap, the Bloom spits, the Pyre throws fire.
	_variants("enemy_shot_frontier", 4, 0.6, func() -> PackedFloat32Array:
		var b := _buf(0.11)
		_tone(b, 0.0, 0.1, TRIANGLE, _v(980.0, 0.1), _v(330.0), 0.07, 0.6, 0.001, 34.0)
		var tick := _noise(0.01, 0.0005, 300.0)
		_filter(tick, BAND, 2400.0, 2400.0, 1.5)
		_mix(b, tick, 0.5)
		_filter(b, LOW, 3200.0, 1400.0)
		return b)
	_variants("enemy_shot_bloom", 4, 0.6, func() -> PackedFloat32Array:
		var b := _buf(0.16)
		var wet := _noise(0.14, 0.006, 26.0)
		_filter(wet, BAND, _v(420.0, 0.15), _v(1500.0, 0.15), 5.0)
		_mix(b, wet, 1.6)
		_tone(b, 0.0, 0.1, SINE, _v(260.0), 120.0, 0.07, 0.4, 0.004, 30.0)
		return b)
	_variants("enemy_shot_pyre", 4, 0.6, func() -> PackedFloat32Array:
		var b := _buf(0.2)
		var puff := _noise(0.18, 0.01, 20.0)
		_filter(puff, LOW, _v(2200.0, 0.15), 380.0)
		_mix(b, puff, 1.2)
		_tone(b, 0.0, 0.12, SINE, _v(150.0), 70.0, 0.08, 0.6, 0.004, 26.0)
		_drive(b, 1.6)
		return b)
	# A boss arriving: three low horn blasts.
	_one("boss_warning", 0.85, func() -> PackedFloat32Array:
		var b := _buf(2.2)
		for k in 3:
			var at := k * 0.62
			_tone(b, at, 0.5, SAW, 110.0, 110.0, 1.0, 0.4, 0.03, 1.5)
			_tone(b, at, 0.5, SAW, 116.5, 116.5, 1.0, 0.35, 0.03, 1.5)
			_tone(b, at, 0.5, SQUARE, 55.0, 55.0, 1.0, 0.12, 0.03, 1.5)
		_filter(b, LOW, 2400.0, 1700.0, 1.2)
		_drive(b, 1.8)
		_echo(b, 0.19, 0.4, 0.3, 0.2)
		_fade_out(b, 1.7)
		return b)
	# A boss changing phase: something large breaking, and a falling groan.
	_one("boss_phase", 0.9, func() -> PackedFloat32Array:
		var b := _buf(1.4)
		_mix(b, _blast(0.9, 120.0, 36.0, 3600.0, 1.0, 2.4, 0.25), 1.0)
		_tone(b, 0.03, 1.1, SAW, 330.0, 62.0, 0.9, 0.3, 0.01, 2.6)
		_tone(b, 0.03, 1.1, SAW, 247.0, 46.0, 0.9, 0.3, 0.01, 2.6)
		_filter(b, LOW, 6000.0, 700.0)
		_fade_out(b, 0.7)
		return b)


# ---------------------------------------------------------------------------- events and menus

func _chime(notes: Array, step: float, length: float, tail: float) -> PackedFloat32Array:
	var b := _buf(step * notes.size() + tail)
	for k in notes.size():
		var f: float = notes[k]
		_tone(b, k * step, length, TRIANGLE, f, f, 1.0, 0.4, 0.004, 5.0)
		_tone(b, k * step, length, SINE, f * 2.0, f * 2.0, 1.0, 0.15, 0.004, 8.0)
		_tone(b, k * step, length, SINE, f * 0.5, f * 0.5, 1.0, 0.25, 0.004, 5.0)
	_echo(b, 0.11, 0.35, 0.3, 0.35)
	_fade_out(b, step * notes.size())
	return b


func _events() -> void:
	# Stage cleared: a short rising figure that ends on a held chord.
	_one("stage_clear", 0.8, func() -> PackedFloat32Array:
		var b := _chime([392.0, 523.3, 659.3, 784.0], 0.13, 0.5, 1.0)
		for f: float in [523.3, 659.3, 784.0, 1046.5]:
			_tone(b, 0.52, 0.9, TRIANGLE, f, f, 1.0, 0.2, 0.01, 3.0)
		return b)


func _ui() -> void:
	# Menu sounds: small, soft and quick. They are heard hundreds of times.
	_one("ui_click", 0.6, func() -> PackedFloat32Array:
		var b := _buf(0.06)
		_tone(b, 0.0, 0.05, SINE, 1250.0, 900.0, 0.03, 0.6, 0.0008, 70.0)
		var tick := _noise(0.004, 0.0003, 600.0)
		_filter(tick, HIGH, 3500.0, 3500.0)
		_mix(b, tick, 0.3)
		return b)
	_one("ui_power", 0.6, func() -> PackedFloat32Array:
		var b := _buf(0.07)
		_tone(b, 0.0, 0.06, TRIANGLE, 700.0, 700.0, 1.0, 0.6, 0.001, 55.0)
		_tone(b, 0.0, 0.04, SINE, 1400.0, 1400.0, 1.0, 0.2, 0.001, 80.0)
		return b)
	_one("ui_buy", 0.7, func() -> PackedFloat32Array:
		return _chime([880.0, 1318.5], 0.07, 0.22, 0.25))
	_one("ui_deny", 0.6, func() -> PackedFloat32Array:
		var b := _buf(0.24)
		for at: float in [0.0, 0.11]:
			_tone(b, at, 0.09, SQUARE, 155.0, 140.0, 0.09, 0.4, 0.003, 10.0)
			_tone(b, at, 0.09, SAW, 233.0, 210.0, 0.09, 0.25, 0.003, 10.0)
		_filter(b, LOW, 1400.0, 1000.0)
		return b)
