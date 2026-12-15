extends RefCounted
## The same sea state drives the light, the spray, the rocking pieces and
## the sound. All motion is relative to the desk, never to a simulated fix.
var rain := 0.
var impact := 0.
var roll := 0.
var surge := 0.
var motion := preload("res://game/rolling.gd").new()
var spray := preload("res://game/spray.gd").new()
var creature := preload("res://game/kraken.gd").new()
var _g


func setup(game) -> void:
	_g = game
	for fx in [motion, spray, creature]:
		game.desk.add_child(fx)
		fx.setup(game.desk)


func settle() -> void:
	rain = 0.
	roll = 0.
	impact = 0.
	surge = 0.
	motion.apply_motion(0., 0., 0., 0., false)
	spray.apply_weather(0., 0., 0., false)
	creature.apply_surge(0., false)
	_g.sound.weather(0., 0., 0., 0., false)


func expose(
	hour: float,
	elapsed: float,
	speed: float,
	bank: float,
	water: float,
	phase: float,
	inland := false
) -> void:
	var desk = _g.desk
	var soft: bool = desk.watch.soft
	rain = clampf(water, 0., 1.)
	surge = clampf(phase, 0., 1.)
	impact = smoothstep(.435, .54, surge) * (1. - smoothstep(.56, .82, surge))
	var heel := .73 * sin(elapsed * 2.98) + .27 * sin(elapsed * 5.65 + .35)
	var strength := speed * (.055 if inland else .23)
	var recoil := impact * cos((surge - .54) * 21.)
	roll = clampf(heel * (strength + rain * .78) + recoil * .72, -1., 1.)
	_g._expose(hour, surge, rain)
	desk.sailing_pose(speed, elapsed, bank, roll, impact)
	motion.apply_motion(speed, roll, impact, elapsed, soft)
	spray.apply_weather(rain, impact, elapsed, soft)
	creature.apply_surge(surge, soft)
	_g.sound.weather(rain, surge, roll, elapsed, soft)


# The open sea retains its regional weather between encounters. During the
# crossing itself a breaker may run ahead of the approaching weather front.
func passage(
	t: float, elapsed: float, hour: float, speed: float, bank: float, event: String, inland: bool
) -> void:
	var sea: float = _g.desk.scenery.storm
	var beast := event == "beast" and not inland
	var phase := clampf((t - .27) / .71, 0., 1.) if beast else 0.
	var squall := smoothstep(.065, .39, t) * (1. - smoothstep(.73, .97, t))
	var water := sea * speed
	if not inland and (event == "storm" or beast):
		water = maxf(water, squall * (.88 if beast else 1.))
	expose(hour, elapsed, speed, bank, water, phase, inland)
