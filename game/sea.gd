extends Node3D
## The shader wraps a subdivided plane into concentric rings around the ship.
const Waves = preload("res://game/waves.gdshader")
const RADIUS := 116000.0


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

	var mat := ShaderMaterial.new()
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
	sea.extra_cull_margin = 750.0
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
