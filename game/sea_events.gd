extends Node3D
## The encounter is staged behind the starboard panes. Local units are metres.
const Brig = preload("res://game/brig.gd")
const INK := Color("#112637")
const SILVER := Color("#dcffff")
const GOLD := Color("#ffcd72")
const TIMBER := Color("#61342a")
const FLOTILLA := 11
const SPRAY := 40

var _whale := MeshInstance3D.new()
var _raider := Brig.new()
var _wreck := MeshInstance3D.new()
var _shoal := MultiMeshInstance3D.new()
var _spray := MultiMeshInstance3D.new()
var _surface := SurfaceTool.new()
var _material := StandardMaterial3D.new()


func _ready() -> void:
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_whale.mesh = _flukes()
	_wreck.mesh = _broken_mast()
	_shoal.multimesh = _batch(_fish(), FLOTILLA)
	_spray.multimesh = _batch(_droplet(), SPRAY)
	for obj: GeometryInstance3D in [_whale, _wreck, _shoal, _spray]:
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(obj)
	_raider.pirate = true
	_raider.scale = Vector3(0.00068, 0.00055, 0.00068)  # Brig is already in mm.
	add_child(_raider)
	visible = false


func show_event(key: String, weight: float, elapsed: float) -> void:
	visible = weight > 0.001 and key in ["beast", "fish", "ruin", "pirate"]
	if not visible:
		return
	_whale.visible = key == "beast"
	_spray.visible = _whale.visible
	_shoal.visible = key == "fish"
	_wreck.visible = key == "ruin"
	_raider.visible = key == "pirate"
	var depth := 34500.0 if _raider.visible else 24800.0
	var approach := smoothstep(0.0, 1.0, weight)
	scale = Vector3.ONE * maxf(1.0, 1000.0 * approach)
	position = Vector3(depth * (0.307 + 0.18 * (1.0 - approach)), -2850, -depth)
	var t := elapsed
	match key:
		"beast":
			_breach(t)
		"fish":
			_leap(t)
		"ruin":
			_wreck.position = Vector3(sin(t * .52) * .58, -.25 + sin(t * 1.32) * .31, 0)
			_wreck.rotation = Vector3(.09 * cos(t), -.16, -.42 + .09 * sin(t * 1.05))
		"pirate":
			_raider.position = Vector3(-2.6 * sin(t * .34), .16 * cos(t * 1.5), 0)
			_raider.rotation = Vector3(.08 * sin(t), -.38, .043 * sin(t * 1.4))


func _breach(t: float) -> void:
	# Arch up, expose the underside for a moment, then slap the flukes down.
	var beat := fposmod(t + .55, 4.3)
	var rise := smoothstep(.0, 1.56, beat)
	var fall := smoothstep(1.95, 2.66, beat)
	var lift := rise - fall
	_whale.position = Vector3(0, -1.66 + 4.04 * lift, -.85 + 1.85 * fall)
	_whale.rotation = Vector3(.77 - rise * .92 + fall * 1.66, -.29, .17 * sin(beat * 2))
	for i in SPRAY:
		var a := 2.4 * i
		var u := clampf((beat - 2.38 - .022 * (i % 8)) / (1.24 + (i % 5) * .072), 0, 1)
		var arc := 4.0 * u * (1.0 - u)
		var radius := .38 + u * (2.7 + .32 * (i % 5))
		var point := Vector3(cos(a) * radius, arc * (1.14 + .29 * (i % 7)), sin(a) * radius * .54 + .76)
		var length := (.064 + .019 * (i % 5)) * arc
		var axes := Basis(Vector3.BACK, -cos(a) * (1.0 - u * 2.0))
		_spray.multimesh.set_instance_transform(i, Transform3D(axes * length, point))


func _leap(t: float) -> void:
	# Each fish follows a parabola. Pitch follows its velocity on re-entry.
	for i in FLOTILLA:
		var u := clampf(fposmod(t * .77 + i * .183, 1.47), 0, 1)
		var h := 1.48 + .34 * (i % 5)
		var at := Vector3(
			(i % 4 - 1.5) * 1.2 + 3.6 * (u - .5), h * 4 * u * (1 - u) - .67, sin(2.4 * i) * 1.43
		)
		var pitch := atan2(4 * h * (1 - 2 * u), 3.6)
		var axes := Basis(Vector3.BACK, pitch).rotated(Vector3.UP, .18 * sin(t * 14 + i))
		_shoal.multimesh.set_instance_transform(i, Transform3D(axes * (.81 + .12 * (i % 4)), at))


func _batch(model: Mesh, count: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = model
	batch.instance_count = count
	batch.custom_aabb = AABB(Vector3(-6, -2, -4), Vector3(12, 7, 8))
	return batch


func _finish() -> Mesh:
	_surface.set_material(_material)
	return _surface.commit()


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	_surface.set_color(color)
	_surface.add_vertex(a)
	_surface.add_vertex(b)
	_surface.add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(a, b, c, color)
	_tri(a, c, d, color)


func _beam(a: Vector3, b: Vector3, r: float, tint: Color) -> void:
	var u := (b - a).normalized().cross(Vector3.BACK).normalized() * r
	var v := Vector3.BACK * r
	_quad(a - u, a + v, b + v, b - u, tint)
	_quad(a + v, a + u, b + u, b + v, tint.lightened(.16))
	_quad(a + u, a - v, b - v, b + u, tint.darkened(.22))
	_quad(a - v, a - u, b - u, b - v, tint)


func _flukes() -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Swept leading edge and a deeply notched, scalloped trailing edge.
	for s in [-1, 1]:
		var center := Vector3(.56 * s, -.45, .44)
		var border := [
			Vector3(0, .16, 0),
			Vector3(.52 * s, .61, .09),
			Vector3(1.23 * s, .95, .12),
			Vector3(2.29 * s, 1.27, .0),
			Vector3(3.38 * s, 1.71, -.24),
			Vector3(3.10 * s, 1.01, -.06),
			Vector3(2.47 * s, .33, .04),
			Vector3(1.76 * s, -.07, .07),
			Vector3(1.46 * s, -.10, .09),
			Vector3(.99 * s, -.46, .14),
			Vector3(.63 * s, -1.09, .16),
			Vector3(.86 * s, -3.17, -.48),
			Vector3(0, -3.59, -.45)
		]
		for j in border.size():
			var p: Vector3 = border[j]
			var q: Vector3 = border[(j + 1) % border.size()]
			var shade := INK.lightened(.026 * (j % 4))
			_tri(p, q, center - Vector3.BACK * .78, INK.darkened(.34))
			if j < 4:
				_quad(p, q, q.lerp(center, .068), p.lerp(center, .068), Color("#88bfbe"))
				_tri(p.lerp(center, .068), q.lerp(center, .068), center, shade)
			elif j < 10:
				_tri(q, p, p.lerp(center, .12), shade)
				_tri(q, p.lerp(center, .12), p.lerp(center, .42), Color("#72a6a8"))
				_tri(q, p.lerp(center, .42), center, shade)
			else:
				_tri(p, q, center, shade)
	return _finish()


func _droplet() -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [Vector3.RIGHT, Vector3.BACK]:
		_quad(Vector3.UP * 1.9, side, Vector3.DOWN * 1.9, -side, SILVER)
	return _finish()


func _fish() -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nose := Vector3(.56, 0, 0)
	var tail := Vector3(-.37, 0, 0)
	for side in [-1, 1]:
		var flank := Vector3(.08, .03, side * .13)
		var ridge := Vector3(.05, .17, 0)
		var belly := Vector3(.12, -.16, 0)
		_quad(nose, ridge, tail, flank, Color("#1b5365"))
		_tri(nose, belly, flank, GOLD)
		_tri(flank, belly, tail, SILVER)
		_tri(tail, Vector3(-.62, .2 * side, 0), Vector3(-.55, 0, 0), SILVER)
	return _finish()


func _broken_mast() -> Mesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yard := Vector3(0, 3.94, 0)
	_beam(Vector3.DOWN * 1.53, Vector3.UP * 5.42, .24, TIMBER)
	_beam(yard + Vector3.LEFT * 2.61, yard + Vector3.RIGHT * 2.6, .14, TIMBER)
	_beam(Vector3(-3.61, -.44, 0), Vector3(2.48, .28, 0), .48, TIMBER)
	_beam(Vector3(-2.5, 3.94, 0), Vector3(-2.7, -.43, 0), .039, INK)
	for i in 4:
		var x := -2.41 + .55 * i
		_beam(Vector3(x, -.3, .24), Vector3(x - .31, .63 + .24 * (i % 2), .33), .12, TIMBER)
	# Rags of striped sail caught on a snapped yard.
	for i in 11:
		var tip := Vector3((i - 5) * .445, 3.92, .03)
		var drop := .56 + fposmod(1.37 * i, 2.94)
		_tri(
			tip,
			tip + Vector3.RIGHT * .4,
			tip + Vector3(.45, -drop, .41),
			Color("#f3ddaa") if i % 3 else Color("#b74126")
		)
	for i in 3:
		var splinter := Vector3(.15 * (i - 1), 5.31, .08)
		_tri(
			splinter,
			splinter + Vector3(.03, .32 + .21 * (i % 2), 0),
			splinter + Vector3.RIGHT * .13,
			GOLD
		)
	return _finish()
