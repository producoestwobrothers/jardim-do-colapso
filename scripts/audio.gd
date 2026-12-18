class_name Sfx
extends Node
## Efeitos sonoros e ambiência gerados por síntese (sem arquivos externos).

const RATE := 22050

var streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _idx := 0
var _pad: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 9871
	_build_all()
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_pad = AudioStreamPlayer.new()
	_pad.stream = streams["pad"]
	_pad.volume_db = -22.0
	add_child(_pad)
	_pad.play()


func play(nname: String, vol_db := 0.0, pitch := 1.0) -> void:
	if not streams.has(nname):
		return
	var p := _players[_idx]
	_idx = (_idx + 1) % _players.size()
	p.stream = streams[nname]
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()


func _mk(dur: float) -> int:
	return int(dur * RATE)


func _finish(buf: PackedFloat32Array, peak := 0.9) -> AudioStreamWAV:
	var m := 0.0
	for v in buf:
		m = maxf(m, absf(v))
	if m > 0.0001:
		var k := peak / m
		for i in buf.size():
			buf[i] *= k
	return _to_wav(buf)


func _to_wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := clampf(samples[i], -1.0, 1.0)
		bytes.encode_s16(i * 2, int(v * 32000.0))
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


func _build_all() -> void:
	streams["dash"] = _gen_dash()
	streams["charge"] = _gen_charge()
	streams["blast"] = _gen_blast()
	streams["explosion"] = _gen_explosion()
	streams["impact"] = _gen_impact()
	streams["shock"] = _gen_shock()
	streams["implode"] = _gen_implode()
	streams["domain"] = _gen_domain()
	streams["shatter"] = _gen_shatter()
	streams["meteor_fall"] = _gen_meteor_fall()
	streams["pad"] = _gen_pad()


func _gen_dash() -> AudioStreamWAV:
	var dur := 0.3
	var n := _mk(dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.35
		var env := exp(-t * 15.0) * (1.0 - exp(-t * 90.0))
		var f := 950.0 * exp(-t * 5.0) + 220.0
		phase += TAU * f / RATE
		buf[i] = ((w - lp) * 0.45 + sin(phase) * 0.3) * env
	return _finish(buf, 0.75)


func _gen_charge() -> AudioStreamWAV:
	var dur := 0.98
	var n := _mk(dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / dur
		var w := _rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.12
		var f := 85.0 + 480.0 * k * k
		phase += TAU * f / RATE
		var env := smoothstep(0.0, 0.22, k) * (0.35 + 0.65 * k)
		buf[i] = (sin(phase) * 0.45 + sin(phase * 2.01) * 0.18 + sin(phase * 3.02) * 0.1 + lp * 0.5 * k) * env
	return _finish(buf, 0.8)


func _gen_blast() -> AudioStreamWAV:
	var dur := 1.6
	var n := _mk(dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.07
		p1 += TAU * (38.0 + 85.0 * exp(-t * 5.0)) / RATE
		p2 += TAU * (140.0 + 600.0 * exp(-t * 9.0)) / RATE
		var env := exp(-t * 2.4) * (1.0 - exp(-t * 220.0))
		buf[i] = (sin(p1) * 0.75 + lp * 1.4 + sin(p2) * 0.3 * exp(-t * 7.0)) * env
	return _finish(buf, 0.92)


func _gen_explosion() -> AudioStreamWAV:
	var dur := 2.3
	var n := _mk(dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp1 := 0.0
	var lp2 := 0.0
	var p1 := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rng.randf_range(-1.0, 1.0)
		lp1 += (w - lp1) * 0.05
		lp2 += (w - lp2) * 0.3
		p1 += TAU * (30.0 + 70.0 * exp(-t * 3.5)) / RATE
		var env1 := exp(-t * 1.8) * (1.0 - exp(-t * 240.0))
		var env2 := exp(-t * 5.5)
		buf[i] = (sin(p1) * 0.8 + lp1 * 1.8 + lp2 * 0.5 * env2 + w * 0.5 * exp(-t * 20.0)) * env1
	return _finish(buf, 0.95)


func _gen_impact() -> AudioStreamWAV:
	var dur := 2.6
	var n := _mk(dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp1 := 0.0
	var lp2 := 0.0
	var p1 := 0.0
	var crack := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rng.randf_range(-1.0, 1.0)
		lp1 += (w - lp1) * 0.045
		lp2 += (w - lp2) * 0.32
		p1 += TAU * (26.0 + 64.0 * exp(-t * 3.2)) / RATE
		if _rng.randf() < 0.02:
			crack = _rng.randf_range(0.4, 1.0)
		crack *= 0.992
		var env1 := exp(-t * 1.55) * (1.0 - exp(-t * 260.0))
		buf[i] = (sin(p1) * 0.85 + lp1 * 2.0 + lp2 * 0.55 * exp(-t * 4.5) + w * crack * 0.5 * exp(-t * 3.0) + w * 0.6 * exp(-t * 28.0)) * env1
	return _finish(buf, 0.97)


func _gen_shock() -> AudioStreamWAV:
	var dur := 0.75
	var n := _mk(dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.4
		phase += TAU * (60.0 + 180.0 * exp(-t * 7.0)) / RATE
		var env := exp(-t * 7.5) * (1.0 - exp(-t * 320.0))
		buf[i] = ((w - lp) * 0.6 + sin(phase) * 0.55 + lp * 0.4) * env
	return _finish(buf, 0.85)


func _gen_implode() -> AudioStreamWAV:
	var dur := 0.85
	var n := _mk(dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / dur
		var w := _rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.2
		phase += TAU * (150.0 + 800.0 * k * k) / RATE
		var env := pow(k, 2.4) * (1.0 - smoothstep(0.965, 1.0, k))
		buf[i] = (sin(phase) * 0.5 + lp * 0.7 + sin(phase * 0.5) * 0.2) * env
	return _finish(buf, 0.85)


func _gen_domain() -> AudioStreamWAV:
	var dur := 4.8
	var n := _mk(dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var f1 := 55.0
	var f2 := 82.5
	var f3 := 110.4
	var f4 := 165.0
	var f5 := 220.6
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.02
		var lfo := 0.75 + 0.25 * sin(TAU * 0.5 * t)
		var lfo2 := 0.7 + 0.3 * sin(TAU * 0.31 * t + 1.3)
		var s := sin(TAU * f1 * t) * 0.34 + sin(TAU * f2 * t + 0.6) * 0.24 * lfo \
			+ sin(TAU * f3 * t + 1.9) * 0.18 * lfo2 + sin(TAU * f4 * t) * 0.09 * lfo \
			+ sin(TAU * f5 * t + 0.3) * 0.06 * lfo2 + lp * 1.4
		var env := smoothstep(0.0, 0.45, t) * smoothstep(dur, dur - 0.45, t)
		buf[i] = s * env
	return _finish(buf, 0.8)


func _gen_shatter() -> AudioStreamWAV:
	var dur := 0.6
	var n := _mk(dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var t := float(i) / RATE
		var w := _rng.randf_range(-1.0, 1.0)
		var g := 0.0
		if _rng.randf() < 0.02:
			g = _rng.randf_range(0.5, 1.0)
		var env := exp(-t * 7.0) * (1.0 - exp(-t * 400.0))
		buf[i] = (w * 0.6 + g * _rng.randf_range(-1.0, 1.0)) * env
	return _finish(buf, 0.8)


func _gen_meteor_fall() -> AudioStreamWAV:
	var dur := 1.45
	var n := _mk(dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / dur
		var w := _rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.1
		phase += TAU * (950.0 - 650.0 * k) / RATE
		var env := pow(k, 1.5) * (1.0 - smoothstep(0.975, 1.0, k))
		buf[i] = (sin(phase) * 0.35 + lp * 1.5 * k + sin(phase * 0.5) * 0.25) * env
	return _finish(buf, 0.85)


func _gen_pad() -> AudioStreamWAV:
	var dur := 8.0
	var n := _mk(dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var freqs := [130.75, 196.0, 261.5, 329.5, 392.25]
	var amps := [0.34, 0.27, 0.21, 0.15, 0.09]
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for j in 5:
			var lfo := 0.55 + 0.45 * sin(TAU * (0.25 + 0.125 * j) * t + float(j) * 1.1)
			s += sin(TAU * freqs[j] * t + float(j)) * amps[j] * lfo
		buf[i] = s * 0.3
	return _to_wav(buf, true)
