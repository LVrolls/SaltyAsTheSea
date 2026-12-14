extends Node

# Small, reusable mono samples. A separate RNG keeps sound independent of voyage rolls.
const RATE := 16000
var _rng := RandomNumberGenerator.new()
var _enabled := true
var _loops: Array[AudioStreamPlayer] = []
var _cues: Dictionary = {}


func _ready() -> void:
	# Skip synthesis on machines with no active audio driver.
	if AudioServer.get_driver_name() != "Dummy":
		_build_samples()


func _build_samples() -> void:
	_rng.seed = 314159
	# The quieter swell runs at a different period so consecutive waves vary.
	var sea := _blank(4.73)
	_rush(sea, 0, 4.73, 0.125, 80, 520)
	_rush(sea, 0.75, 2.05, 0.038, 550, 2100)
	_loops.append(_player("Surf", sea, true))
	var wind := _blank(6.31)
	_rush(wind, 0, 6.31, 0.119, 150, 690)
	_loops.append(_player("Wind", wind, true))

	var click := _blank(0.105)
	_ring(click, 0, 0.105, 0.19, 408)
	_ring(click, 0, 0.055, 0.075, 945)
	_cues["click"] = _player("click", click)

	var card := _blank(0.265)
	_rush(card, 0, 0.18, 0.18, 540, 2600)
	_rush(card, 0.114, 0.082, 0.23, 210, 1240)
	_ring(card, 0.15, 0.115, 0.135, 225)
	_cues["card"] = _player("card", card)

	var draw := _blank(0.172)
	_rush(draw, 0, 0.106, 0.119, 1040, 3400)
	_rush(draw, 0.091, 0.081, 0.095, 810, 3200)
	_cues["draw"] = _player("draw", draw)

	var sail := _blank(0.91)
	_rush(sail, 0, 0.91, 0.188, 100, 1060)
	_rush(sail, 0.08, 0.29, 0.119, 540, 2400)
	_ring(sail, 0.16, 0.24, 0.104, 143)
	_rush(sail, 0.28, 0.15, 0.12, 190, 1070)
	_cues["sail"] = _player("sail", sail)

	var dock := _blank(1.54)
	for at in [0.0, 0.32]:
		_ring(dock, at, 1.22, 0.115, 523.25)
		_ring(dock, at, 0.89, 0.048, 781.4)
		_ring(dock, at, 0.42, 0.025, 1313.1)
	_cues["dock"] = _player("dock", dock)

	var lost := _blank(1.4)
	_rush(lost, 0, 1.4, 0.22, 80, 645)
	_ring(lost, 0, 1.15, 0.128, 146.8)
	_ring(lost, 0.18, 1.19, 0.105, 109.8)
	_cues["lost"] = _player("lost", lost)

	var coin := _blank(0.43)
	_ring(coin, 0, 0.31, 0.134, 882)
	_ring(coin, 0.091, 0.339, 0.122, 1174.7)
	_ring(coin, 0.093, 0.14, 0.048, 1837.4)
	_cues["coin"] = _player("coin", coin)

	var measure := _blank(0.19)
	_ring(measure, 0, 0.113, 0.163, 608)
	_ring(measure, 0.078, 0.112, 0.159, 765)
	_cues["measure"] = _player("measure", measure)
	set_enabled(_enabled)


func set_enabled(value: bool) -> void:
	_enabled = value
	if not _enabled:
		for p in _cues.values():
			p.stop()
	for p in _loops:
		if not _enabled:
			p.stop()
		elif not p.playing:
			p.play()


func play(cue: String) -> void:
	if not _enabled or not _cues.has(cue):
		return
	var player: AudioStreamPlayer = _cues[cue]
	if cue == "draw" and player.playing:
		return
	player.pitch_scale = _rng.randf_range(0.965, 1.035)
	player.play()


func _blank(seconds: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(roundi(RATE * seconds))
	return samples


func _player(label: String, samples: PackedFloat32Array, loop := false) -> AudioStreamPlayer:
	var pcm := PackedByteArray()
	pcm.resize(2 * samples.size())
	for i in samples.size():
		pcm.encode_s16(2 * i, roundi(clampf(samples[i], -1, 1) * 32767))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = RATE
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = pcm
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	var player := AudioStreamPlayer.new()
	player.name = label
	player.stream = wav
	player.max_polyphony = 1 if loop else 2
	player.volume_db = -6.0 if loop else 0.0
	add_child(player)
	return player


# Subtract two low-pass filters to shape a soft band of air or paper.
func _rush(
	samples: PackedFloat32Array, at: float, seconds: float, gain: float, low_hz: float, high_hz: float
) -> void:
	var first := roundi(RATE * at)
	var count := mini(roundi(RATE * seconds), samples.size() - first)
	var slow := 1.0 - exp(-TAU * low_hz / RATE)
	var fast := 1.0 - exp(-TAU * high_hz / RATE)
	var low := 0.0
	var high := 0.0
	for i in count:
		var noise := _rng.randf_range(-1, 1)
		low += slow * (noise - low)
		high += fast * (noise - high)
		var t := float(i) / (count - 1)
		var swell := 4.0 * t * (1.0 - t)
		samples[first + i] += gain * swell * swell * (high - low)


func _ring(samples: PackedFloat32Array, at: float, seconds: float, gain: float, hz: float) -> void:
	var first := roundi(RATE * at)
	var count := mini(roundi(RATE * seconds), samples.size() - first)
	var step := TAU * hz / RATE
	for i in count:
		var t := float(i) / (count - 1)
		var envelope := minf(i / (RATE * 0.004), 1.0) * exp(-5.0 * t) * (1.0 - t)
		samples[first + i] += gain * envelope * sin(step * i)
