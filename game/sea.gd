extends Node3D
## The shader wraps a subdivided plane into concentric rings around the ship.
const Waves = preload("res://game/waves.gdshader")
const RADIUS := 116000.0
const METRES_PER_MILE := 21.0  # Compressed distance in the cabin view.
var mat := ShaderMaterial.new()
var _offset := Vector2.ZERO
var _distance := 0.0
var _wake_heading := 0.0
var _initialized := false


func set_view(
	travel: float, speed: float, heading: float, storm: float, water: Color, sunlight: float
) -> void:
	var distance := travel * METRES_PER_MILE
	if not _initialized or distance < _distance:
		_offset = Vector2.ZERO
		_distance = distance
		_wake_heading = heading
		_initialized = true
	# Integrate the course. Rotating the whole travelled distance on every
	# turn would send the sea skidding sideways after a long voyage.
	_offset += Vector2.DOWN.rotated(heading) * (distance - _distance)
	_distance = distance
	_wake_heading = lerp_angle(_wake_heading, heading, 1.0 - exp(-get_process_delta_time() * 1.6))
	var bend := clampf(angle_difference(_wake_heading, heading), -0.8, 0.8)
	mat.set_shader_parameter("course", Vector4(_offset.x, _offset.y, cos(heading), sin(heading)))
	mat.set_shader_parameter("wake", Vector3(distance, speed, bend))
	mat.set_shader_parameter("storm", storm)
	mat.set_shader_parameter("tint", Vector3(water.r, water.g, water.b))
	mat.set_shader_parameter("sunlight", sunlight)


func _ready() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 231
	noise.frequency = 0.052
	noise.fractal_octaves = 3
	var foam := noise.get_seamless_image(256, 256)
	var ripples := foam.duplicate() as Image
	ripples.bump_map_to_normal_map(3.0)
	foam.generate_mipmaps()
	ripples.generate_mipmaps()

	mat.shader = Waves
	mat.set_shader_parameter("ripple_tex", ImageTexture.create_from_image(ripples))
	mat.set_shader_parameter("foam_tex", ImageTexture.create_from_image(foam))
	mat.set_shader_parameter("radius", RADIUS)
	var grid := PlaneMesh.new()
	grid.size = Vector2.ONE * 2.0 * RADIUS
	grid.subdivide_width = 255
	grid.subdivide_depth = 111
	grid.material = mat
	var sea := MeshInstance3D.new()
	sea.name = "Water"
	sea.mesh = grid
	sea.position = Vector3(0.0, -2850.0, 815.0)
	sea.extra_cull_margin = 1200.0
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
