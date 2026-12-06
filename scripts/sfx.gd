extends Node
## Procedural sound for Ship Happens. Every effect is synthesized at startup
## into an AudioStreamWAV, so the game ships with no audio files at all.

const RATE := 22050

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _sea: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _cooldown := {}


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1701
	_streams = {
		"boom": _make(1.1, func(t: float, i: int): return _boom(t, rng)),
		"crunch": _make(0.9, func(t: float, i: int): return _crunch(t, rng)),
		"splash": _make(0.8, func(t: float, i: int): return _splash(t, rng)),
		"pump": _make(0.35, func(t: float, i: int): return _pump(t, rng)),
		"patch": _make(0.45, func(t: float, i: int): return _patch(t, rng)),
		"squawk": _make(0.45, func(t: float, i: int): return _squawk(t)),
		"wave": _make(1.6, func(t: float, i: int): return _wave(t, rng)),
		"thunder": _make(2.6, func(t: float, i: int): return _thunder(t, rng)),
		"join": _make(0.5, func(t: float, i: int): return _join(t)),
		"creak": _make(0.8, func(t: float, i: int): return _creak(t)),
		"shove": _make(0.25, func(t: float, i: int): return _thud(t, rng)),
		"bell": _make(1.6, func(t: float, i: int): return _bell(t)),
		"jam": _make(0.5, func(t: float, i: int): return _jam(t, rng)),
	}
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_sea = _loop_player(_make(4.0, func(t: float, i: int): return _sea_noise(t, rng), true), -14.0)
	_wind = _loop_player(_make(4.0, func(t: float, i: int): return _wind_noise(t, rng), true), -80.0)


func _process(delta: float) -> void:
	for k in _cooldown.keys():
		_cooldown[k] -= delta


func play(name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not _streams.has(name):
		return
	if _cooldown.get(name, 0.0) > 0.0:
		return
	_cooldown[name] = 0.05
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[name]
	p.volume_db = volume_db
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.play()


## 0..1 storm intensity fades the howling wind in and out.
func set_storm(amount: float) -> void:
	if _wind:
		_wind.volume_db = lerpf(-60.0, -8.0, clamp(amount, 0.0, 1.0))


func set_ambience(on: bool) -> void:
	if _sea:
		_sea.volume_db = -14.0 if on else -24.0


# --- Synthesis ----------------------------------------------------------------

func _make(seconds: float, gen: Callable, loop := false) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var fade := int(0.05 * RATE)
	for i in n:
		var t := float(i) / RATE
		var v: float = gen.call(t, i)
		if loop:
			# Crossfade the loop seam.
			if i < fade:
				v *= float(i) / fade
			elif i > n - fade:
				v *= float(n - i) / fade
		v = clamp(v, -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = n
	return s


func _loop_player(stream: AudioStreamWAV, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.autoplay = true
	add_child(p)
	return p


var _lp := 0.0
var _lp2 := 0.0
var _brown := 0.0


func _boom(t: float, rng: RandomNumberGenerator) -> float:
	var env := exp(-t * 5.0)
	var thump := sin(TAU * (55.0 - 25.0 * t) * t) * exp(-t * 6.0)
	_lp = lerpf(_lp, rng.randf_range(-1, 1), 0.25)
	return (thump * 0.9 + _lp * 1.4 * env) * 0.9


func _crunch(t: float, rng: RandomNumberGenerator) -> float:
	var env := exp(-t * 4.0)
	var crack := rng.randf_range(-1, 1) * (1.0 if rng.randf() < 0.18 else 0.25)
	var thud := sin(TAU * 70.0 * t) * exp(-t * 9.0)
	return (crack * env * 0.8 + thud * 0.8)


func _splash(t: float, rng: RandomNumberGenerator) -> float:
	var env := minf(t / 0.03, 1.0) * exp(-t * 5.0)
	_lp = lerpf(_lp, rng.randf_range(-1, 1), 0.12 + 0.3 * exp(-t * 6.0))
	return _lp * env * 2.2


func _pump(t: float, rng: RandomNumberGenerator) -> float:
	var squeak := sin(TAU * (620.0 - 500.0 * t) * t) * exp(-t * 10.0) * 0.35
	_lp = lerpf(_lp, rng.randf_range(-1, 1), 0.08)
	var gurgle := _lp * sin(TAU * 18.0 * t) * exp(-t * 4.0) * 1.8
	return squeak + gurgle


func _patch(t: float, rng: RandomNumberGenerator) -> float:
	var v := 0.0
	for k in 3:
		var tk := t - k * 0.13
		if tk >= 0.0:
			v += (sin(TAU * 180.0 * tk) * 0.6 + rng.randf_range(-1, 1) * 0.4) * exp(-tk * 40.0)
	return v


func _squawk(t: float) -> float:
	var f := 950.0 + 500.0 * sin(TAU * 7.0 * t) + 400.0 * t
	var saw := fmod(f * t, 1.0) * 2.0 - 1.0
	var env := minf(t / 0.02, 1.0) * exp(-t * 4.5)
	return saw * env * 0.35 * (0.6 + 0.4 * sin(TAU * 31.0 * t))


func _wave(t: float, rng: RandomNumberGenerator) -> float:
	var env := sin(PI * clamp(t / 1.6, 0.0, 1.0))
	_lp = lerpf(_lp, rng.randf_range(-1, 1), 0.07)
	return _lp * env * 2.4


func _thunder(t: float, rng: RandomNumberGenerator) -> float:
	var env := minf(t / 0.05, 1.0) * exp(-t * 1.4)
	_brown = clamp(_brown + rng.randf_range(-1, 1) * 0.06, -1.0, 1.0)
	var crackle := rng.randf_range(-1, 1) * exp(-t * 12.0) * 0.5
	return (_brown * 1.6 + crackle) * env


func _join(t: float) -> float:
	var a := sin(TAU * 523.25 * t) * exp(-t * 8.0)
	var t2 := t - 0.09
	var b := sin(TAU * 783.99 * t2) * exp(-t2 * 7.0) if t2 > 0.0 else 0.0
	return (a + b) * 0.35


func _creak(t: float) -> float:
	var f := 90.0 + 30.0 * sin(TAU * 1.5 * t)
	var saw := fmod(f * t, 1.0) * 2.0 - 1.0
	var grain := 0.5 + 0.5 * sin(TAU * 23.0 * t)
	return saw * grain * sin(PI * t / 0.8) * 0.22


func _thud(t: float, rng: RandomNumberGenerator) -> float:
	return (sin(TAU * 110.0 * t) * 0.8 + rng.randf_range(-1, 1) * 0.3) * exp(-t * 18.0)


func _bell(t: float) -> float:
	var v := sin(TAU * 880.0 * t) + 0.5 * sin(TAU * 1320.0 * t) + 0.25 * sin(TAU * 2210.0 * t)
	return v * exp(-t * 2.5) * 0.25


func _jam(t: float, rng: RandomNumberGenerator) -> float:
	var grind := (fmod(140.0 * t, 1.0) * 2.0 - 1.0) * 0.4 + rng.randf_range(-1, 1) * 0.3
	return grind * exp(-t * 5.0)


func _sea_noise(t: float, rng: RandomNumberGenerator) -> float:
	_lp2 = lerpf(_lp2, rng.randf_range(-1, 1), 0.04)
	var swell := 0.55 + 0.45 * sin(TAU * t / 4.0)
	return _lp2 * swell * 2.5


func _wind_noise(t: float, rng: RandomNumberGenerator) -> float:
	_lp = lerpf(_lp, rng.randf_range(-1, 1), 0.02 + 0.015 * sin(TAU * t / 2.0))
	return _lp * 4.0 * (0.6 + 0.4 * sin(TAU * t / 4.0))
