extends Node
## Sound effects, synthesised in code at startup (no audio files needed).
## To replace one with a real recording later, drop a WAV/OGG called
## res://sounds/<name>.wav (or .ogg) in the project: it is used instead.
##
## Names: click, release, perfect, jam, hum, drone, wind, step, land, jump,
##        tick, alarm, checkpoint, spotted, fizzle, whir

const RATE := 22050

var streams := {}
var muted := false
var _pool: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 11
	_make("click", _click())
	_make("release", _release())
	_make("perfect", _perfect())
	_make("jam", _jam())
	_make("hum", _hum(), true)
	_make("drone", _drone(), true)
	_make("wind", _wind(), true)
	_make("step", _step(0.07, 110.0, 0.5))
	_make("land", _step(0.16, 80.0, 0.9))
	_make("jump", _jump())
	_make("tick", _tick())
	_make("alarm", _alarm())
	_make("checkpoint", _checkpoint())
	_make("spotted", _spotted())
	_make("fizzle", _fizzle())
	_make("whir", _whir(), true)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	for i in 10:
		var p3 := AudioStreamPlayer3D.new()
		p3.unit_size = 6.0
		p3.max_distance = 40.0
		add_child(p3)
		_pool3d.append(p3)


## One-shot, non-positional.
func play(n: String, volume_db := 0.0, pitch := 1.0) -> void:
	if muted:
		return
	var p := _free_player()
	p.stream = streams[n]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


## One-shot at a point in the world.
func play_at(n: String, pos: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	if muted:
		return
	var p: AudioStreamPlayer3D = _pool3d[0]
	for q in _pool3d:
		if not q.playing:
			p = q
			break
	p.stream = streams[n]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.global_position = pos
	p.play()


## A looping 3D player attached to a node (hum of a machine, drone rotors).
func loop_3d(n: String, parent: Node3D, volume_db := 0.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = streams[n]
	p.volume_db = volume_db
	p.unit_size = 5.0
	p.max_distance = 45.0
	parent.add_child(p)
	return p


func loop_2d(n: String, volume_db := 0.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = streams[n]
	p.volume_db = volume_db
	add_child(p)
	return p


func _free_player() -> AudioStreamPlayer:
	for p in _pool:
		if not p.playing:
			return p
	return _pool[0]


func _make(n: String, data: PackedFloat32Array, loop := false) -> void:
	for ext in ["wav", "ogg"]:
		var path := "res://sounds/%s.%s" % [n, ext]
		if ResourceLoader.exists(path):
			streams[n] = load(path)
			return
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = data.size()
	streams[n] = w


# ---------------------------------------------------------------- synthesis

func _buf(seconds: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(seconds * RATE))
	return a


func _noise() -> float:
	return _rng.randf_range(-1.0, 1.0)


## Ratchet click: a sharp metallic tick with a short resonant tail.
func _click() -> PackedFloat32Array:
	var a := _buf(0.06)
	for i in a.size():
		var t := float(i) / RATE
		var e := exp(-t * 140.0)
		a[i] = (_noise() * exp(-t * 600.0) * 0.6
				+ sin(TAU * 2350.0 * t) * e * 0.35
				+ sin(TAU * 3900.0 * t) * exp(-t * 220.0) * 0.2
				+ sin(TAU * 620.0 * t) * exp(-t * 90.0) * 0.25)
	return a


## Spring release: a whoosh (noise through a sweeping low-pass) plus a boing.
func _release() -> PackedFloat32Array:
	var a := _buf(0.75)
	var lp := 0.0
	var ph := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var cut := lerpf(0.02, 0.35, minf(1.0, t / 0.25)) * exp(-t * 2.5)
		lp += (_noise() - lp) * cut
		var f := 180.0 + 520.0 * (1.0 - exp(-t * 9.0))
		ph += TAU * f / RATE
		var wob := 1.0 + 0.25 * sin(TAU * 16.0 * t)
		a[i] = lp * 1.6 * exp(-t * 3.0) + sin(ph) * exp(-t * 6.0) * 0.35 * wob
	return a


## Perfect wind: a bright little bell chord.
func _perfect() -> PackedFloat32Array:
	var a := _buf(1.2)
	for i in a.size():
		var t := float(i) / RATE
		var v := 0.0
		var notes := [[1046.5, 0.0], [1318.5, 0.07], [1568.0, 0.14], [2093.0, 0.21]]
		for nd in notes:
			var tt: float = t - nd[1]
			if tt > 0.0:
				v += (sin(TAU * nd[0] * tt) + 0.3 * sin(TAU * nd[0] * 2.01 * tt)) * exp(-tt * 4.0) * 0.18
		a[i] = v
	return a


## Overwind jam: a grinding buzz with crackles.
func _jam() -> PackedFloat32Array:
	var a := _buf(0.9)
	for i in a.size():
		var t := float(i) / RATE
		var sq := 1.0 if fmod(t * 92.0, 1.0) < 0.5 else -1.0
		var crack := _noise() if _rng.randf() < 0.04 else 0.0
		a[i] = sq * 0.22 * exp(-t * 2.5) + crack * 0.7 + _noise() * 0.12 * exp(-t * 4.0)
	return a


## Running machine: a warm low hum (whole-number frequencies so it loops cleanly).
func _hum() -> PackedFloat32Array:
	var a := _buf(1.0)
	for i in a.size():
		var t := float(i) / RATE
		var am := 0.8 + 0.2 * sin(TAU * 6.0 * t)
		a[i] = (sin(TAU * 55.0 * t) * 0.45 + sin(TAU * 110.0 * t) * 0.25
				+ sin(TAU * 165.0 * t) * 0.12 + sin(TAU * 330.0 * t) * 0.05) * am * 0.6
	return a


## Drone: a tense, beating electric hum with a rotor flutter.
func _drone() -> PackedFloat32Array:
	var a := _buf(1.0)
	for i in a.size():
		var t := float(i) / RATE
		var v := 0.0
		for h in range(1, 7):
			v += sin(TAU * 140.0 * h * t) / h
			v += sin(TAU * 147.0 * h * t) / h * 0.7
		var flutter := 0.7 + 0.3 * sin(TAU * 24.0 * t)
		a[i] = v * 0.09 * flutter
	return a


## Night wind: brown-ish noise with a slow swell, crossfaded so it loops.
func _wind() -> PackedFloat32Array:
	var n := int(5.0 * RATE)
	var fade := int(1.0 * RATE)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var lp := 0.0
	var lp2 := 0.0
	for i in raw.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.04
		lp2 += (lp - lp2) * 0.08
		var swell := 0.55 + 0.45 * sin(TAU * 0.2 * t) * sin(TAU * 0.6 * t + 1.0)
		raw[i] = lp2 * 3.2 * swell
	var a := PackedFloat32Array()
	a.resize(n)
	for i in n:
		a[i] = raw[i]
		if i < fade:
			var f := float(i) / fade
			a[i] = raw[i] * f + raw[n + i] * (1.0 - f)
	return a


func _step(length: float, freq: float, loud: float) -> PackedFloat32Array:
	var a := _buf(length)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.25
		a[i] = (sin(TAU * freq * t * (1.0 - t * 3.0)) * exp(-t * 40.0) * 0.6 + lp * exp(-t * 55.0) * 0.8) * loud
	return a


func _jump() -> PackedFloat32Array:
	var a := _buf(0.12)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.3
		a[i] = lp * exp(-t * 30.0) * 0.4 + sin(TAU * (220.0 + 900.0 * t) * t) * exp(-t * 25.0) * 0.15
	return a


func _tick() -> PackedFloat32Array:
	var a := _buf(0.04)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = sin(TAU * 3100.0 * t) * exp(-t * 180.0) * 0.4 + _noise() * exp(-t * 500.0) * 0.2
	return a


## Caught: a two-tone siren.
func _alarm() -> PackedFloat32Array:
	var a := _buf(0.9)
	var ph := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var f := 880.0 if fmod(t, 0.3) < 0.15 else 660.0
		ph += TAU * f / RATE
		var sq := 1.0 if sin(ph) > 0.0 else -1.0
		a[i] = (sq * 0.15 + sin(ph) * 0.2) * minf(1.0, (0.9 - t) * 6.0)
	return a


func _checkpoint() -> PackedFloat32Array:
	var a := _buf(0.8)
	for i in a.size():
		var t := float(i) / RATE
		var v := sin(TAU * 784.0 * t) * exp(-t * 6.0)
		if t > 0.12:
			v += sin(TAU * 1175.0 * (t - 0.12)) * exp(-(t - 0.12) * 5.0)
		a[i] = v * 0.22
	return a


## Rising beep while the searchlight is on Juno.
func _spotted() -> PackedFloat32Array:
	var a := _buf(0.18)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = sin(TAU * (1200.0 + 1400.0 * t) * t) * minf(1.0, (0.18 - t) * 30.0) * minf(1.0, t * 200.0) * 0.18
	return a


func _fizzle() -> PackedFloat32Array:
	var a := _buf(0.35)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = sin(TAU * (300.0 - 400.0 * t) * t) * exp(-t * 9.0) * 0.25
	return a


## Lift / crane mechanism whirr (loops).
func _whir() -> PackedFloat32Array:
	var a := _buf(0.5)
	for i in a.size():
		var t := float(i) / RATE
		var teeth := 1.0 if fmod(t * 40.0, 1.0) < 0.2 else 0.0
		a[i] = sin(TAU * 96.0 * t) * 0.25 + teeth * 0.12 * sin(TAU * 1800.0 * t)
	return a
