extends Node
## Autoload: procedurally synthesised sound effects (no audio files) and haptics.

const RATE := 22050
var streams := {}
var loops := {}
var pool: Array[AudioStreamPlayer] = []
var haptics := true

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	streams.pop = _wav(_pop(rng))
	streams.squelch = _wav(_squelch(rng))
	streams.suck = _wav(_noise_loop(rng, 1.0, 0.18, 0.55), true)
	streams.water = _wav(_noise_loop(rng, 1.0, 0.65, 0.35), true)
	streams.bank = _wav(_chime([880.0, 1318.0], 0.09, 0.35))
	streams.ouch = _wav(_thud())
	streams.scrape = _wav(_scrape(rng))
	streams.combo = _wav(_chime([660.0, 880.0, 1046.0, 1318.0], 0.06, 0.3))
	streams.grab = _wav(_click(rng, 0.03))
	streams.slurp = _wav(_slurp(rng))
	streams.click = _wav(_click(rng, 0.015))
	streams.win = _wav(_chime([523.0, 659.0, 784.0, 1046.0, 1318.0], 0.1, 0.5))
	streams.bell = _wav(_chime([1568.0, 2093.0], 0.0, 0.9))
	streams.chatter = _wav(_noise_loop(rng, 2.0, 0.08, 0.12), true)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)

func play(name: String, vol := 1.0, pitch := 1.0) -> void:
	if not streams.has(name):
		return
	for p in pool:
		if not p.playing:
			p.stream = streams[name]
			p.volume_db = linear_to_db(maxf(vol, 0.001))
			p.pitch_scale = clampf(pitch, 0.5, 2.0)
			p.play()
			return

func loop(name: String, on: bool, vol := 0.6) -> void:
	if on and not loops.has(name):
		var p := AudioStreamPlayer.new()
		p.stream = streams[name]
		p.volume_db = linear_to_db(vol)
		add_child(p)
		p.play()
		loops[name] = p
	elif not on and loops.has(name):
		loops[name].queue_free()
		loops.erase(name)

func stop_loops() -> void:
	for k in loops.keys():
		loop(k, false)

func buzz(ms: int) -> void:
	if haptics:
		Input.vibrate_handheld(ms)

# ---- synthesis ----
func _wav(data: PackedFloat32Array, looped := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if looped:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = data.size()
	return w

func _pop(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * 0.18)
	var f := PackedFloat32Array(); f.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * (420.0 * exp(-t * 28.0) + 70.0) / RATE
		var click := (rng.randf() * 2.0 - 1.0) * (1.0 - i / 120.0) if i < 120 else 0.0
		f[i] = sin(ph) * exp(-t * 24.0) * 0.9 + click * 0.5
	return f

func _squelch(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * 0.35)
	var f := PackedFloat32Array(); f.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * (90.0 + 60.0 * sin(t * 40.0)) / RATE
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * 0.15
		var env := sin(minf(1.0, t / 0.35) * PI)
		f[i] = (sin(ph) * 0.5 + lp * 0.8) * env * 0.8
	return f

func _noise_loop(rng: RandomNumberGenerator, sec: float, bright: float, amp: float) -> PackedFloat32Array:
	var n := int(RATE * sec)
	var f := PackedFloat32Array(); f.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * bright
		lp2 += (lp - lp2) * bright
		var t := float(i) / n
		var flutter := 0.85 + 0.15 * sin(t * TAU * 6.0)
		var edge := minf(1.0, minf(i, n - i) / 400.0)
		f[i] = lp2 * amp * flutter * edge * 1.6
	return f

func _chime(notes: Array, step: float, tail: float) -> PackedFloat32Array:
	var n := int(RATE * (step * notes.size() + tail))
	var f := PackedFloat32Array(); f.resize(n)
	for k in notes.size():
		var start := int(k * step * RATE)
		for i in range(start, n):
			var t := float(i - start) / RATE
			var env := exp(-t * 7.0) * minf(1.0, t * 400.0)
			f[i] += (sin(TAU * notes[k] * t) + 0.3 * sin(2.0 * TAU * notes[k] * t)) * env * 0.28
	return f

func _thud() -> PackedFloat32Array:
	var n := int(RATE * 0.25)
	var f := PackedFloat32Array(); f.resize(n)
	for i in n:
		var t := float(i) / RATE
		f[i] = sin(TAU * (90.0 - 40.0 * t) * t) * exp(-t * 14.0) * 0.9
	return f

func _scrape(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * 0.07)
	var f := PackedFloat32Array(); f.resize(n)
	var lp := 0.0
	for i in n:
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * 0.5
		f[i] = lp * sin(float(i) / n * PI) * 0.6
	return f

func _click(rng: RandomNumberGenerator, sec: float) -> PackedFloat32Array:
	var n := int(RATE * sec)
	var f := PackedFloat32Array(); f.resize(n)
	for i in n:
		var t := float(i) / n
		f[i] = sin(i * 0.9) * (1.0 - t) * 0.6 + (rng.randf() - 0.5) * (1.0 - t) * 0.3
	return f

func _slurp(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * 0.3)
	var f := PackedFloat32Array(); f.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * (180.0 + 900.0 * t) / RATE
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * 0.3
		f[i] = (sin(ph) * 0.4 + lp * 0.5) * sin(minf(1.0, t / 0.3) * PI) * 0.8
	return f
