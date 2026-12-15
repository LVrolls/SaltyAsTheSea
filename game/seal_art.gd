extends RefCounted
## Woodcuts are ink. Their centres, like other notes, are in the captain's miles.
const FILES := [
	preload("res://art/cuts/island.svg"),
	preload("res://art/cuts/reef.svg"),
	preload("res://art/cuts/port.svg"),
	preload("res://art/cuts/beacon.svg"),
	preload("res://art/cuts/whale.svg"),
	preload("res://art/cuts/leviathan.svg"),
	preload("res://art/cuts/wreck.svg"),
	preload("res://art/cuts/storm.svg")
]
const NAMES := ["沙洲", "暗礁", "港镇", "灯塔", "鲸群", "海蛇", "沉船", "雷暴"]
const INKS := [Color("123f4b"), Color("982e1c"), Color("36231c")]
const COLORS := ["靛青", "朱砂", "松烟"]
const WIDTHS := [57., 89., 126.]


static func fits(mark: Dictionary) -> bool:
	return (
		mark.get("cut") is int
		and mark.cut >= 0
		and mark.cut < FILES.size()
		and mark.get("dye") is int
		and mark.dye >= 0
		and mark.dye < INKS.size()
		and mark.get("size_id") is int
		and mark.size_id >= 0
		and mark.size_id < WIDTHS.size()
		and mark.get("turn") is int
		and mark.turn >= 0
		and mark.turn < 24
		and mark.get("caption") is bool
	)


static func diameter(at: Vector2, area: Rect2, size_id: int, turn: int) -> float:
	# Leave the chart frame untouched, including when the ruler touches a seam.
	var room := (area.size * .5 - (at - area.get_center()).abs()).abs()
	var angle := turn * PI / 12.
	var limit := (minf(room.x, room.y) + 5.) * 2. / (absf(cos(angle)) + absf(sin(angle)))
	return clampf(limit, 12., WIDTHS[size_id])


static func print_on(
	canvas: CanvasItem, pixel: Vector2, area: Rect2, mark: Dictionary, alpha := 1.
) -> void:
	var width := diameter(pixel, area, mark.size_id, mark.turn)
	var rect := Rect2(-Vector2.ONE * width / 2., Vector2.ONE * width)
	var ink: Color = INKS[mark.dye]
	canvas.draw_set_transform(pixel, mark.turn * PI / 12.)
	var image: Texture2D = FILES[mark.cut]
	canvas.draw_texture_rect(image, rect.grow(.57), false, Color(ink, .28 * alpha))
	canvas.draw_texture_rect(image, rect, false, Color(ink, .97 * alpha))
	canvas.draw_set_transform(Vector2.ZERO)
