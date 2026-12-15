extends Node

# Small, reusable PCM samples. A separate RNG keeps sound independent of voyage rolls.
const RATE := 16000
const EFFECTS := &"Salty Effects"
const AMBIENCE := &"Salty Ambience"
var _rng := RandomNumberGenerator.new()
var _enabled := true
var _loops: Array[AudioStreamPlayer] = []
var _cues: Dictionary = {}
var _speed := 0.0
var _storm := 0.0
var _rain := 0.
var _surge := 0.
var _side := 0
var _last_roll := -1.
var _elapsed := -1.


# Weather and sailing keep their own dynamic mix. The two bus gains apply
# after that mix, including changes made while a sound is already playing.
static func _bus(label: StringName) -> int:
	var index := AudioServer.get_bus_index(label)
	if index < 0:
		index = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index, label)
	return index


static func set_levels(effects: int, ambience: int, muted: bool) -> void:
	for channel in [EFFECTS, AMBIENCE]:
		var index := _bus(channel)
		var percent := clampi(effects if channel == EFFECTS else ambience, 0, 100)
		AudioServer.set_bus_mute(index, muted or percent == 0)
		AudioServer.set_bus_volume_db(index, linear_to_db(percent * .01) if percent else -80.)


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

	# Rain on canvas, with brighter individual drops striking the deck.
	# Bake a continuous bed once, rather than scheduling drops every frame.
	var rain := _blank(3.8)
	_rush(rain, 0, 3.8, 0.082, 740, 4600, true)
	for i in 150:
		_rush(
			rain,
			_rng.randf_range(0, 3.76),
			_rng.randf_range(0.009, 0.038),
			_rng.randf_range(0.036, 0.128),
			_rng.randf_range(400, 1450),
			3800
		)
	_loops.append(_player("Rain", rain, true))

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

	# A single brass strike, shorter and softer than the double docking bell.
	var arrive := _blank(0.72)
	_ring(arrive, 0, 0.72, 0.083, 659.25)
	_ring(arrive, 0, 0.49, 0.035, 994.1)
	_ring(arrive, 0, 0.26, 0.017, 1678.3)
	_cues["arrive"] = _player("arrive", arrive)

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

	# Give each ceramic disc a distinct contact on the oak. The later taps
	# land slightly closer together as the stack comes to rest.
	for count in range(1, 4):
		var chips := _blank(.28)
		_rush(chips, 0., .069, .053, 320., 1980.)
		for n in count:
			var at: float = [.01, .076, .13][n]
			_ring(chips, at, .102, .112, 233. + 29. * n)
			_ring(chips, at, .056, .134, 1145. - 47. * n)
			_ring(chips, at, .037, .092, 2272. + 111. * n)
			_rush(chips, at, .012, .179, 1060., 5210.)
		var label := "chips%d" % count
		_cues[label] = _player(label, chips)

	var measure := _blank(0.19)
	_ring(measure, 0, 0.113, 0.163, 608)
	_ring(measure, 0.078, 0.112, 0.159, 765)
	_cues["measure"] = _player("measure", measure)

	# The wooden base hits first. A softer second contact and a pair of
	# inharmonic brass partials give the token a little weight on the table.
	var piece := _blank(.29)
	_rush(piece, 0., .013, .20, 520., 4280.)
	_ring(piece, .001, .16, .187, 194.)
	_ring(piece, .001, .089, .116, 446.)
	_ring(piece, .003, .284, .060, 1357.)
	_ring(piece, .003, .132, .029, 2623.)
	_rush(piece, .042, .012, .066, 310., 2640.)
	_ring(piece, .043, .086, .053, 319.)
	_cues["place"] = _player("place", piece)

	var press := _blank(.34)
	_ring(press, 0., .157, .249, 124.)
	_ring(press, .002, .083, .159, 297.)
	_rush(press, 0., .092, .207, 250., 2410.)
	_rush(press, .134, .091, .112, 760., 4420.)
	_ring(press, .148, .09, .046, 529.)
	_cues["press"] = _player("press", press)

	# Bake the flash delay, rolling thunder and answering call into one cue.
	# Muting stops the entire sequence, including the delayed parts.
	var thunder := _blank(2.14)
	_rush(thunder, .085, .129, .157, 145., 1220.)
	_rush(thunder, .091, .50, .46, 39., 261.)
	_rush(thunder, .152, 1.25, .55, 28., 151.)
	_rush(thunder, .43, .36, .23, 61., 302.)
	_rush(thunder, .86, 1.18, .31, 31., 137.)
	_beast_call(thunder, .38)
	_cues["thunder"] = _player("thunder", thunder)
	_build_weather()
	set_enabled(_enabled)


func _build_weather() -> void:
	# Droplets have different arrival times on each side of the canvas.
	var left := _blank(2.87)
	var right := left.duplicate()
	for ear in [left, right]:
		_rush(ear, 0., 2.87, .095, 180., 1530.)
		for i in 94:
			var at := _rng.randf_range(.01, 2.81)
			_rush(ear, at, .024, _rng.randf_range(.035, .11), 590., 3130.)
			_ring(ear, at, .055, _rng.randf_range(.009, .042), _rng.randf_range(380., 1780.))
	_cues["squall"] = _player("squall", left, true, right)

	# A strained plank chatters as it bends. Wood and loose brass catch up
	# a beat later, sliding towards the lower side of the table.
	var oak := _blank(.79)
	_rush(oak, 0., .53, .107, 97., 690.)
	var phase := 0.
	for i in roundi(RATE * .56):
		var t := float(i) / RATE
		phase += TAU / RATE * (168. + 28. * sin(6. * t) + 4. * sin(74. * t))
		var pressure := sin(PI * t / .56) * (.6 + .4 * sin(149. * t + 3. * sin(39. * t)))
		oak[i] += pressure * (.047 * sin(phase) + .023 * sin(phase * 2.13))
	for at in [.083, .137, .182, .217, .246]:
		_ring(oak, at, .065, .038, _rng.randf_range(260., 370.))
	var loose := _blank(.79)
	_rush(loose, .16, .27, .085, 340., 1870.)
	for at in [.328, .406]:
		_ring(loose, at, .111, .091, 223.)
		_ring(loose, at, .060, .071, 548.)
		_rush(loose, at, .019, .096, 460., 2190.)
	for at in [.451, .493, .516]:
		_ring(loose, at, .233, .038, 1276.)
		_ring(loose, at, .119, .022, 2141.)
	for i in oak.size():
		var plank := oak[i]
		oak[i] += loose[i] * .48
		loose[i] += plank * .62
	_cues["port"] = _player("port", loose, false, oak)
	_cues["starboard"] = _player("starboard", oak, false, loose)

	# Rough intake before the answering call already in the thunder.
	var breath := _blank(1.53)
	_rush(breath, 0., 1.53, .27, 72., 453.)
	_rush(breath, .37, .93, .071, 470., 1390.)
	phase = 0.
	for i in breath.size():
		var t := float(i) / breath.size()
		phase += TAU / RATE * (48. + 15. * sin(PI * t) + 1.3 * sin(43. * t))
		var pulse := .078 * pow(sin(PI * t), 2.) * (.82 + .18 * sin(81. * t))
		breath[i] += pulse * (sin(phase) + .53 * sin(phase * 2.04) + .35 * sin(phase * 3.))
	_cues["inhale"] = _player("inhale", breath)

	# The impact is central, the two sheets of foam break independently.
	var hit := _blank(1.32)
	_ring(hit, 0., .39, .156, 64.)
	_rush(hit, 0., .163, .42, 64., 622.)
	_rush(hit, .018, .54, .31, 60., 309.)
	var spray := hit.duplicate()
	for ear in [hit, spray]:
		_rush(ear, .014, .32, .17, 355., 2610.)
		_rush(ear, .124, 1.19, .14, 171., 1700.)
		for i in 37:
			_rush(ear, _rng.randf_range(.13, .96), .035, .092, 620., 2800.)
	_cues["breaker"] = _player("breaker", hit, false, spray)


func _beast_call(samples: PackedFloat32Array, at: float) -> void:
	# A single breath rising out of the rumble. Integrating pitch keeps the
	# waveform continuous as the note falls beneath the surface.
	var start := roundi(RATE * at)
	var phase := 0.
	for i in range(start, samples.size()):
		var t := float(i - start) / (samples.size() - start - 1)
		var hz := 79. + 16. * sin(t * PI) - 27. * t + 1.55 * sin(t * TAU * 6.7)
		phase += TAU * hz / RATE
		var breath := smoothstep(0., .32, t) * (1. - smoothstep(.38, 1., t))
		var voice := sin(phase) + .55 * sin(phase * 2. + .7) + .24 * sin(phase * 3. + 1.3)
		samples[i] += .064 * breath * (.87 + .13 * sin(t * TAU * 8.)) * voice


func set_enabled(value: bool) -> void:
	_enabled = value
	if not _enabled:
		for p in _cues.values():
			p.stop()
		for p in _loops:
			p.stop()
	elif not _loops.is_empty():
		_mix_passage()
		for i in 2:
			if not _loops[i].playing:
				_loops[i].play()


func set_passage(speed: float, storm: float) -> void:
	speed = clampf(speed, 0.0, 1.0)
	storm = clampf(storm, 0.0, 1.0)
	if _speed == speed and _storm == storm:
		return
	_speed = speed
	_storm = storm
	if _enabled and not _loops.is_empty():
		_mix_passage()


func _mix_passage() -> void:
	var surf := _loops[0]
	var wind := _loops[1]
	surf.pitch_scale = 1.0 + _speed * 0.52
	surf.volume_db = -6.0 + _speed * 4.0 + _storm
	wind.pitch_scale = 1.0 + _speed * 0.33 + _storm * 0.12
	wind.volume_db = -6.0 + _speed * 3.0 + _storm * 2.0
	_mix_rain()


func _mix_rain() -> void:
	var rain := _loops[2]
	var intensity := maxf(_storm, _rain * .86)
	if intensity > 0.001:
		rain.volume_linear = intensity * 0.55
		if not rain.playing:
			rain.play()
	elif rain.playing:
		rain.stop()


func _still_weather() -> void:
	for cue in ["squall", "port", "starboard", "inhale", "breaker", "thunder"]:
		_cues[cue].stop()
	_surge = 0.
	_side = 0
	_last_roll = -1.
	_elapsed = -1.
	_rain = 0.
	if _enabled:
		_mix_rain()


# Called with the same clock as the deck animation. No timers survive
# a skipped encounter, and crossing a phase while muted consumes it.
func weather(rain: float, surge: float, roll: float, elapsed: float, soft: bool) -> void:
	if _loops.is_empty():
		return
	var quiet := rain <= .001 and absf(roll) < .001 and (surge <= 0. or surge >= 1.)
	if _elapsed >= 0. and (quiet or elapsed < _elapsed):
		_still_weather()
	if quiet:
		return
	_elapsed = elapsed
	var level := .55 if soft else 1.
	_rain = clampf(rain, 0., 1.) * level
	if _enabled:
		_mix_rain()
		var gust: AudioStreamPlayer = _cues["squall"]
		if _rain > .001:
			gust.volume_linear = _rain * (.83 + .13 * sin(3.7 * elapsed))
			if not gust.playing:
				gust.play()
		elif gust.playing:
			gust.stop()
	if _surge < .10 and surge >= .10 and surge < .47:
		_weather_cue("inhale", level)
	if _surge < .54 and surge >= .54 and surge < .94:
		_weather_cue("breaker", level)
	_surge = surge
	var side := 1 if roll > 0. else -1
	if absf(roll) > .32 and side != _side and elapsed - _last_roll >= .68:
		_side = side
		_last_roll = elapsed
		_weather_cue("port" if side < 0 else "starboard", level * (.53 + .47 * rain))


func _weather_cue(cue: String, level: float) -> void:
	if _enabled:
		_cues[cue].volume_linear = level
		play(cue)


func play(cue: String) -> void:
	if not _enabled or not _cues.has(cue):
		return
	var player: AudioStreamPlayer = _cues[cue]
	if cue in ["draw", "thunder"] and player.playing:
		return
	player.pitch_scale = _rng.randf_range(0.965, 1.035)
	player.play()


func _blank(seconds: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(roundi(RATE * seconds))
	return samples


func _player(
	label: String, samples: PackedFloat32Array, loop := false, right := PackedFloat32Array()
) -> AudioStreamPlayer:
	var pcm := PackedByteArray()
	var stride := 2 if right.is_empty() else 4
	pcm.resize(stride * samples.size())
	for i in samples.size():
		pcm.encode_s16(stride * i, roundi(clampf(samples[i], -1, 1) * 32767))
		if stride == 4:
			pcm.encode_s16(stride * i + 2, roundi(clampf(right[i], -1, 1) * 32767))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = RATE
	wav.stereo = stride == 4
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = pcm
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	var player := AudioStreamPlayer.new()
	player.name = label
	player.bus = AudioServer.get_bus_name(_bus(AMBIENCE if loop else EFFECTS))
	player.stream = wav
	player.max_polyphony = 1 if loop else 2
	player.volume_db = -6.0 if loop else 0.0
	add_child(player)
	return player


# Subtract two low-pass filters to shape a soft band of air or paper.
func _rush(
	samples: PackedFloat32Array,
	at: float,
	seconds: float,
	gain: float,
	low_hz: float,
	high_hz: float,
	steady := false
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
		var swell := 1.0 if steady else 4.0 * t * (1.0 - t)
		samples[first + i] += gain * swell * swell * (high - low)


func _ring(samples: PackedFloat32Array, at: float, seconds: float, gain: float, hz: float) -> void:
	var first := roundi(RATE * at)
	var count := mini(roundi(RATE * seconds), samples.size() - first)
	var step := TAU * hz / RATE
	for i in count:
		var t := float(i) / (count - 1)
		var envelope := minf(i / (RATE * 0.004), 1.0) * exp(-5.0 * t) * (1.0 - t)
		samples[first + i] += gain * envelope * sin(step * i)
