extends RefCounted
## A single, static impression of the assembled trading desk. The viewport
## belongs to the drawing control, so it cannot outlive the table or intercept
## gestures. Cards, movable chips and their shadows are drawn separately.

const SURFACE = preload("res://game/market_felt.gdshader")
const WOOD = preload("res://art/walnut.png")
const MARGIN := 46.


static func draw(h: Control, panel: Rect2, mat: Rect2, rail: Rect2) -> void:
	var plate := h.get_node_or_null("MarketSurface") as SubViewport
	if not plate:
		plate = SubViewport.new()
		plate.name = "MarketSurface"
		plate.transparent_bg = true
		plate.disable_3d = true
		plate.gui_disable_input = true
		var shader := ShaderMaterial.new()
		shader.shader = SURFACE
		shader.set_shader_parameter("walnut", WOOD)
		var paper := ColorRect.new()
		paper.material = shader
		plate.add_child(paper)
		h.add_child(plate)
	var bounds := panel.grow(MARGIN)
	var layout := [bounds, mat, rail]
	if plate.get_meta(&"layout", []) != layout:
		plate.set_meta(&"layout", layout)
		plate.size = Vector2i(bounds.size.ceil())
		var sheet := plate.get_child(0) as ColorRect
		sheet.size = plate.size
		var material := sheet.material as ShaderMaterial
		material.set_shader_parameter("extent", sheet.size)
		material.set_shader_parameter("frame", _box(panel.grow(8.), bounds.position))
		material.set_shader_parameter("cloth", _box(mat, bounds.position))
		material.set_shader_parameter("tray", _box(rail.grow(4.), bounds.position))
		plate.render_target_update_mode = SubViewport.UPDATE_ONCE
	h.draw_texture(plate.get_texture(), bounds.position)


static func _box(area: Rect2, origin: Vector2) -> Vector4:
	var center := area.get_center() - origin
	return Vector4(center.x, center.y, area.size.x * .5, area.size.y * .5)
