extends Node
## The watch advances with the four-hour sailing turn, never with real time.
## Reloading a saved turn reconstructs the same light without replaying the strike.
signal light_changed(night: float, flash: float)

const Leviathan = preload("res://game/leviathan.gd")
const START := 8.
const HOURS := 4.
var hour := START
var night := 0.
var shadow := 0.
var flash := 0.
var soft := false
var _mask: SubViewport
var _paper: ShaderMaterial
var _sky
var _bounce: DirectionalLight3D
var _lamp


func setup(paper: ShaderMaterial, scenery, bounce: DirectionalLight3D, instruments) -> void:
	_paper = paper
	_sky = scenery
	_bounce = bounce
	_lamp = instruments


func label() -> String:
	var minutes := roundi(hour * 60.) % 1440
	return "%02d:%02d" % [minutes / 60, minutes % 60]


func show_hour(when: float, surge := 0., rain := 0.) -> void:
	hour = fposmod(when, 24.)
	var solar := sin((hour - 6.) * PI / 12.)
	night = 1. - smoothstep(-.42, .26, solar)
	var twilight := 1. - smoothstep(.01, .55, absf(solar))
	# A single sheet of lightning with a long afterglow, never a strobe.
	var cloud := smoothstep(.03, .41, surge) * (1. - smoothstep(.73, 1., surge))
	shadow = smoothstep(.26, .45, surge) * (1. - smoothstep(.67, .95, surge))
	flash = 0. if soft else smoothstep(.32, .47, surge) * (1. - smoothstep(.49, .78, surge))
	if shadow > 0.:
		if not _mask:
			_mask = Leviathan.new()
			add_child(_mask)
			_paper.set_shader_parameter("silhouette", _mask.get_texture())
		_mask.project(surge)
	var mood := maxf(night, cloud * .94)
	var gloom := maxf(maxf(mood, _sky.storm * .68), rain * .84)
	var strength := 1. - gloom
	var sun: DirectionalLight3D = _sky.sun
	var lateral := cos((hour - 6.) * PI / 12.)
	# On the open skiff the low morning sun reaches under the awning.
	# Its shadow crosses the foot of the sheet while the river is in use.
	var dawn := smoothstep(.5, .85, lateral) * strength if _sky.cabin._stage == 0 else 0.
	var height := lerpf(1.43 + .85 * absf(solar), 1.11 + .54 * absf(solar), dawn)
	var beam := Vector3(-1.12 * lateral, height, -1.65)
	sun.shadow_opacity = .73 - .3 * dawn
	sun.look_at(sun.global_position - beam)
	twilight *= 1. - .24 * dawn
	var warm := Color("fff0d5").lerp(Color("ffad6d"), twilight)
	warm = warm.lerp(Color("e8f7ff"), _sky.blue * (1. - twilight))
	sun.light_color = warm.lerp(Color("91c6ff"), gloom).lerp(Color("cbedff"), flash)
	sun.light_energy = lerpf(.235, .39, strength * _sky.insolation) + .43 * flash
	_sky.ambient.ambient_light_color = Color("fff3e2").lerp(Color("8cacf2"), gloom)
	_sky.ambient.ambient_light_energy = lerpf(.30, .38, strength)
	_bounce.light_energy = .19 + strength * .10 + .105 * dawn
	_bounce.light_color = Color("9dc4ff").lerp(Color("e1efff"), strength)
	_sky.cabin.watch_light(maxf(mood, rain * .77), flash)
	_sky.sea.mat.set_shader_parameter("night", mood)
	_sky.sea.mat.set_shader_parameter("flash", flash)
	_paper.set_shader_parameter("watch", Vector4(gloom, twilight, lateral, flash))
	_paper.set_shader_parameter("shadow", shadow)
	_paper.set_shader_parameter("lamplight", _lamp.lit)
	_paper.set_shader_parameter("glazing", _sky.cabin._stage != 0)
	_paper.set_shader_parameter("soft_light", soft)
	light_changed.emit(gloom, flash)
