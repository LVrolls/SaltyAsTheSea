extends Node3D
## Treat the existing illustrated card faces as an atlas. Each card occupies
## its own plane in front of the captain, with a separate lift and rotation.
var atlas := SubViewport.new()
var cards: Array[MeshInstance3D] = []
var faces
var _active := -1
var _camera: Camera3D
var _lift := PackedFloat32Array([0, 0, 0, 0, 0])


func setup(camera: Camera3D, artwork: Control) -> void:
	_camera = camera
	faces = artwork
	atlas.size = Vector2i(1130, 245)
	atlas.transparent_bg = true
	atlas.disable_3d = true
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(atlas)
	atlas.add_child(faces)
	for i in 5:
		var card := MeshInstance3D.new()
		var plane := QuadMesh.new()
		plane.size = Vector2(215, 231)
		var material := StandardMaterial3D.new()
		material.albedo_texture = atlas.get_texture()
		material.uv1_scale = Vector3(215.0 / 1130, 231.0 / 245, 1)
		material.uv1_offset = Vector3((i * 226) / 1130.0, 0, 0)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.alpha_scissor_threshold = .48
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		plane.material = material
		card.mesh = plane
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(card)
		cards.append(card)
	visible = false


func update_cards(enabled: bool) -> void:
	visible = enabled
	if enabled:
		faces.queue_redraw()
		atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		_active = -1


func set_hover(key: String) -> void:
	_active = int(key[-1]) if key.begins_with("card") else -1


func card_rect(i: int) -> Rect2:
	# Two basic actions, one temporary opportunity, two voyage-long assets.
	var center: int = [444, 606, 800, 994, 1156][i]
	return Rect2(center - 76, 824, 152, 169)


func raised_card_at(p: Vector2) -> String:
	if visible and _active >= 0 and _lift[_active] > .1:
		var t := _lift[_active]
		var center := card_rect(_active).get_center() - Vector2(0, 96 * t)
		var size := Vector2(215, 231) * lerpf(.706, 1.06, t)
		if Rect2(center - size * .5, size).has_point(p):
			return "card%d" % _active
	return ""


func _process(delta: float) -> void:
	if not visible:
		return
	var focal := 500. / tan(deg_to_rad(_camera.fov) * .5)
	for i in 5:
		var target: float = 1.0 if _active == i else 0.
		_lift[i] = lerpf(_lift[i], target, 1. - exp(-18. * delta))
		var t := _lift[i]
		var card := cards[i]
		var d := 340.0 - t * 67.0
		var r := card_rect(i)
		var pos := r.get_center() - Vector2(800, 500)
		pos.y -= t * 96.
		card.position = Vector3(pos.x * d / focal, -pos.y * d / focal, -d)
		card.rotation_degrees = Vector3(-6.0 * (1. - t), 0., -(i - 2) * .72 * (1. - t))
		card.scale = Vector3.ONE * lerpf(.706, 1.06, t) * d / focal
