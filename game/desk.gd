extends Node3D
## A seated viewpoint over a physical desk. World distances are in millimetres.
signal projection_changed

const Diorama = preload("res://game/diorama.gd")
const Ship = preload("res://game/ship.gd")
const Surface = preload("res://game/surface.gdshader")
const Cabin = preload("res://game/cabin.gd")
const Instruments = preload("res://game/instruments.gd")
const Stationery = preload("res://game/stationery.gd")
const Sea = preload("res://game/sea.gd")

const VIEW := Vector2(1600, 1000)
const SHEET := Vector2(1096, 605)
const ORIGIN := Vector3(-548, 6, -416)
const DEPTH := 662.0
const EYE := Vector3(0, 912, 605)
const LOOKOUT_EYE := Vector3(0, 535, -255)
const PITCH := 55.85
const FOV := 48.5
const TRAVEL_EYE := Vector3(0, 965, 423)
const LEAN := Vector3(238, 1066, 385)
const PLANE := Plane(Vector3.UP, ORIGIN.y)
var watch := preload("res://game/watch.gd").new()
var village := Diorama.new()
var harbor := Diorama.new()
var paper_material := ShaderMaterial.new()
var bounce := DirectionalLight3D.new()
var scenery := preload("res://game/scenery.gd").new()
var boat: Node3D
var counters := preload("res://game/pins.gd").new()
var viewport: SubViewport
var camera := Camera3D.new()
var focused := false
var inspecting := false
var _motion: Tween
var _guide := MeshInstance3D.new()
var _boat_contact: MeshInstance3D
var _pickup: Tween
var _held := -1
var _lowering := false
var _lift := 0.0
var _pin_count := 0
var _transition: Tween
var _look := Vector2.ZERO
var _lean := 0.0
var _materials := Instruments.new()
var _stationery := Stationery.new()


func build(ink: Node2D) -> void:
	camera.name = "Captain"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.near = 10.0
	camera.far = 250000.0
	add_child(camera)
	camera.current = true
	_pose(0)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("f9e9d9")
	env.environment.ambient_light_energy = .43
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("4e879c")
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.name = "Late afternoon"
	sun.position = Vector3(-1150, 1560, -2640)
	add_child(sun)
	sun.look_at(Vector3.ZERO)
	sun.light_color = Color("ffeed7")
	sun.light_energy = .48
	sun.shadow_opacity = .73
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 3600
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.48
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 0.5

	bounce.name = "Reflected skylight"
	bounce.position = Vector3(1150, 1540, 1550)
	add_child(bounce)
	bounce.look_at(Vector3.ZERO)
	bounce.light_color = Color("d2e9ff")
	bounce.light_energy = .29

	var cabin := Cabin.new()
	add_child(cabin)
	var ocean := Sea.new()
	add_child(ocean)
	add_child(scenery)
	scenery.setup(ocean, cabin, sun, env.environment)
	add_child(_materials)
	add_child(_stationery)
	viewport = SubViewport.new()
	viewport.disable_3d = true
	set_ink_resolution(ink, 2)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	viewport.add_child(ink)
	_chart_surface()
	boat = Ship.new()
	add_child(boat)
	add_child(counters)
	_build_guide()
	add_child(village)
	harbor.set_harbor()
	add_child(harbor)
	add_child(watch)
	watch.setup(paper_material, scenery, bounce, _materials)
	watch.light_changed.connect(village.set_light)
	watch.light_changed.connect(harbor.set_light)


func set_ink_resolution(ink: Node2D, factor: int) -> void:
	viewport.size = Vector2i(SHEET * factor)
	viewport.oversampling_override = float(factor)
	ink.scale = Vector2.ONE * factor
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _chart_surface() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 114
	noise.frequency = 0.044
	noise.fractal_octaves = 5
	var grain := NoiseTexture2D.new()
	grain.width = 1024
	grain.height = 1024
	grain.noise = noise
	grain.seamless = true
	var mat := paper_material
	mat.shader = Surface
	mat.set_shader_parameter("fiber", grain)
	mat.set_shader_parameter("chart", viewport.get_texture())
	var plane := PlaneMesh.new()
	plane.size = Vector2(SHEET.x, DEPTH)
	plane.subdivide_width = 120
	plane.subdivide_depth = 16
	plane.material = mat
	var page := MeshInstance3D.new()
	page.name = "Captain's chart"
	page.mesh = plane
	page.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	page.position = _on_table(SHEET * .5)
	add_child(page)


func _on_table(pixel: Vector2) -> Vector3:
	return ORIGIN + Vector3(pixel.x, 0, pixel.y * DEPTH / SHEET.y)


## Godot's canvas_items stretch transforms input into logical canvas pixels.
## Use the same projection as the camera, independent of physical window size.
func _focal_length() -> float:
	return VIEW.y * 0.5 / tan(deg_to_rad(camera.fov) * 0.5)


func screen_for(pixel: Vector2) -> Vector2:
	var view := camera.to_local(_on_table(pixel))
	return VIEW * .5 + Vector2(view.x, -view.y) * _focal_length() / -view.z


func _ray(screen: Vector2) -> Vector3:
	var v: Vector2 = (screen - VIEW * .5) / _focal_length()
	return (camera.global_basis * Vector3(v.x, -v.y, -1)).normalized()


func paper_at(screen: Vector2) -> Vector2:
	var intersection = PLANE.intersects_ray(camera.global_position, _ray(screen))
	if intersection == null:
		return Vector2(-9999, -9999)
	var p: Vector3 = intersection - ORIGIN
	return Vector2(p.x, p.z * SHEET.y / DEPTH)


func prop_at(screen: Vector2) -> String:
	if focused or inspecting:
		return ""
	var dir := _ray(screen)
	var eye := camera.global_position
	# Low-cost picking volumes around the instruments, all in table space.
	if AABB(Vector3(-816, 0, -526), Vector3(192, 395, 192)).intersects_ray(eye, dir) != null:
		return "lamp"
	if AABB(Vector3(-815, 0, -141), Vector3(232, 64, 232)).intersects_ray(eye, dir) != null:
		return "compass"
	if _stationery.on_glass(eye, dir):
		return "loupe"
	for item: MeshInstance3D in _stationery.get_children():
		if item == _stationery.reading_glass:
			continue
		var bounds: AABB = item.transform * item.get_aabb()
		if bounds.grow(6).intersects_ray(eye, dir) != null:
			return "journal" if item.name in ["Spyglass", "Books", "Coins"] else "ink"
	return ""


func _pose(t: float) -> void:
	_lean = t
	# Looking up from the table brings the eye level with the stern light.
	# Turning in place here would hide the horizon behind the rolled canvas.
	var lookout := smoothstep(14., 53., _look.y)
	var seat := EYE.lerp(LEAN, t) + Vector3(0, 60, 0) * sin(t * PI)
	camera.position = seat.lerp(LOOKOUT_EYE, lookout)
	camera.rotation_degrees = Vector3(-lerpf(PITCH, 70, t) + _look.y, _look.x, 0)
	camera.fov = lerpf(lerpf(FOV, 55, t) + maxf(_look.y, 0.) * .33, 53., lookout)
	projection_changed.emit()


func set_focus(value: bool, animated := true) -> void:
	focused = value
	inspecting = false
	_look = Vector2.ZERO
	if _transition:
		_transition.kill()
	var goal := 1.0 if focused else 0.0
	if not animated:
		_pose(goal)
	else:
		_transition = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_transition.tween_method(_pose, _lean, goal, 0.38)


func toggle_lamp() -> bool:
	var lit: bool = _materials.toggle_lamp()
	paper_material.set_shader_parameter("lamplight", lit)
	return lit


func look(delta: Vector2) -> void:
	if focused:
		return
	inspecting = true
	if _transition:
		_transition.kill()
	_look = (_look - delta * .14).clamp(Vector2(-42, -22), Vector2(42, 63))
	_pose(0.0)


func _turn(angle: Vector2) -> void:
	_look = angle
	_pose(0.0)


func recenter() -> void:
	inspecting = false
	if _transition:
		_transition.kill()
	_transition = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_transition.tween_method(_turn, _look, Vector2.ZERO, .4)


func redraw() -> void:
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func face(course: Vector2) -> void:
	if course.length() > .01:
		boat.rotation.y = -course.angle()


func place(at: Vector2, animated := true) -> void:
	var goal := _on_table(at) + Vector3.UP * .25
	if _motion:
		_motion.kill()
	if animated:
		_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_motion.tween_property(boat, "position", goal, 0.46)
	else:
		boat.position = goal


func leaning() -> bool:
	return _lean > .01


func sailing_pose(strength: float, elapsed: float, turn: float, roll := 0., impact := 0.) -> void:
	if _transition and _transition.is_running():
		_transition.kill()
	_look = Vector2.ZERO
	inspecting = false
	focused = false
	_lean = 0.
	# The captain follows the line on the paper. Looking at the horizon
	# is always a deliberate right-button gesture, even under full sail.
	var sway := 0. if watch.soft else strength
	var lean := 0. if watch.soft else roll
	var shock := 0. if watch.soft else impact
	camera.position = (
		EYE.lerp(TRAVEL_EYE, strength)
		+ Vector3(3.2 * sin(elapsed * 1.7), 3.6 * sin(elapsed * 2.1), 0.) * sway
		+ Vector3(11. * lean, -12. * shock, 7. * shock)
	)
	camera.rotation_degrees = Vector3(
		-lerpf(PITCH, 68.0, strength) + .52 * shock,
		turn * .66 * sway,
		(.28 * sin(elapsed * 1.9) + turn * .45) * sway + 2.8 * lean
	)
	camera.fov = lerpf(FOV, 50., strength)
	projection_changed.emit()


func piece_hit(pointer: Vector2, base: Vector2, height: float, radius: float) -> bool:
	var view := camera.to_local(_on_table(base) + Vector3.UP * height)
	var top := VIEW * .5 + Vector2(view.x, -view.y) * _focal_length() / -view.z
	var closest := Geometry2D.get_closest_point_to_segment(pointer, screen_for(base), top)
	return closest.distance_to(pointer) <= radius * _focal_length() / -view.z


# A fine two-tone keyline outside the coin stays readable over ink and folds.
func _build_guide() -> void:
	for part in boat.get_children():
		if part is MeshInstance3D and part.mesh is PlaneMesh:
			_boat_contact = part
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
uniform float amount;
void fragment() {
	float r = length(2. * UV - 1.);
	float aa = max(fwidth(r), .001);
	float d = abs(r - .80);
	float ink = 1. - smoothstep(.055, .055 + aa, d);
	float gold = 1. - smoothstep(.008, .008 + aa, d);
	float point = 1. - smoothstep(.065, .065 + aa, r);
	float haze = .13 * (1. - smoothstep(.06, 1., r));
	ALBEDO = mix(vec3(.055, .19, .18), vec3(1., .89, .5), max(gold, point));
	ALPHA = amount * max(haze, max(.79 * ink, point));
}
"""
	plane.material = mat
	_guide.mesh = plane
	_guide.name = "Landing"
	_guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_guide.hide()
	add_child(_guide)


func _raise(amount: float) -> void:
	_lift = amount
	# As the base lifts, its dark contact shadow contracts to the centre mark.
	var contact := lerpf(1., .19, smoothstep(0., .72, amount))
	if _held == -2:
		boat.get_node("Vessel").position.y = (56. + 12. * _lean) * amount / boat.scale.y
		_boat_contact.scale = Vector3.ONE * contact
	else:
		counters.lift((37. + 9. * _lean) * amount, contact)
	_guide.mesh.material.set_shader_parameter("amount", amount)


func _clear_lift() -> void:
	if _pickup:
		_pickup.kill()
	_raise(0.)
	_guide.hide()
	_held = -1
	_lowering = false


func _carry(id: int, foot: Vector3, radius: float) -> void:
	_guide.position = foot + Vector3.UP * .8
	_guide.scale = Vector3.ONE * ((radius + 4.) / .8)
	_guide.show()
	if id != _held:
		_held = id
		_pickup = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_pickup.tween_method(_raise, 0., 1., .14)
	_raise(_lift)


func arrange(sheet, drag_index := -1, drag_pos := Vector2.ZERO, from_box := -1) -> void:
	# Only two already printed features have miniatures. Neither follows
	# a sighting, the current sea area or the simulated position.
	var home: bool = not sheet.zoomed
	var v_at: Vector2 = sheet.pixel(Vector2(-114, -41) / 60.)
	var h_at: Vector2 = sheet.pixel(Vector2(-44, -55) / 60.)
	var scale_on_paper: float = clampf(sheet.magnification, .25, 2.)
	village.visible = home and sheet.AREA.has_point(v_at)
	harbor.visible = home and sheet.AREA.has_point(h_at)
	village.position = _on_table(v_at)
	village.scale = Vector3.ONE * scale_on_paper
	harbor.position = _on_table(h_at)
	harbor.scale = Vector3.ONE * scale_on_paper
	boat.set_stage(scenery.cabin._stage)
	# A rack preview occupies the next free slot only in the rendering batch.
	# On release that same slot can settle without duplicating the new counter.
	var count: int = sheet.pins.size() + int(from_box >= 0)
	if _held != -1:
		if _lowering or _pin_count != count or drag_index not in [-1, _held]:
			_clear_lift()
		elif drag_index == -1:
			_lowering = true
			_pickup.kill()
			_pickup = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_pickup.tween_method(_raise, _lift, 0., .13)
			_pickup.tween_callback(_clear_lift)
	_pin_count = count
	var active: int = _held if _lowering else drag_index
	var entries := []
	for i in _pin_count:
		var pos: Vector2 = drag_pos if drag_index == i else sheet.pins[i].pos
		if sheet.contains(pos):
			var kind: int = from_box if i == sheet.pins.size() else sheet.pins[i].kind
			entries.append({"at": _on_table(sheet.pixel(pos)), "kind": kind, "held": i == active})
	counters.sync(entries)
	var marker: Vector2 = drag_pos if drag_index == -2 else sheet.marker
	boat.visible = sheet.contains(marker)
	if boat.visible:
		# Let the village and lock remain readable on the overview during lessons.
		boat.scale = (
			Vector3.ONE
			* (0.97 if sheet.tutorial >= 0 and not sheet.zoomed else 1.48)
			* clampf(sheet.magnification, .48, 1.)
		)
		place(sheet.pixel(marker), false)
	if active >= 0:
		for item in entries:
			if item.held:
				_carry(active, item.at, 18.75 if item.kind == counters.KRAKEN else 15.)
				return
	elif active == -2 and boat.visible:
		_carry(active, boat.position, 24. * boat.scale.x)
		return
	if _held != -1:
		_clear_lift()
