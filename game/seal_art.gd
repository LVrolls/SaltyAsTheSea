extends RefCounted
## Woodcuts are ink. Their centres, like other notes, are in the captain's miles.
const _BLOCKS := [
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

# The case, handle and chart all draw from the same impressions.
# gdlint:ignore = class-variable-name
static var FILES: Array[Texture2D] = []:
	get:
		if FILES.is_empty():
			for i in _BLOCKS.size():
				FILES.append(_ink(_BLOCKS[i], i))
			FILES.make_read_only()
		return FILES


static func _ink(block: Texture2D, index: int) -> Texture2D:
	var image := block.get_image()
	if image == null or image.is_empty():
		return block
	image.convert(Image.FORMAT_RGBA8)
	var size := image.get_size()
	var source := image.get_data()
	var pixels := source.duplicate()
	var row := size.x * 4
	var noise := FastNoiseLite.new()
	noise.seed = 5641 + index
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 1.
	# All blocks have a transparent margin. Skip the rim for neighbour tests.
	for y in range(1, size.y - 1):
		for x in range(1, size.x - 1):
			var a := (y * size.x + x) * 4 + 3
			if source[a] < 128:
				continue
			# Broad variations in pressure and finer ridges along the wood grain.
			var pressure := noise.get_noise_2d(x * .033, y * .033)
			var grain := noise.get_noise_2d(x * .15, (y + .19 * x) * .38)
			var coverage := clampf(.965 + .17 * pressure + .075 * grain, .8, 1.)
			# Keep the edges and narrow engraved lines intact.
			if (
				grain < -.52
				and source[a - 4] > 210
				and source[a + 4] > 210
				and source[a - row] > 210
				and source[a + row] > 210
			):
				coverage -= .57 * smoothstep(.52, .82, -grain)
			pixels[a] = roundi(source[a] * coverage)
	var result := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, pixels)
	return ImageTexture.create_from_image(result)


static func fits(mark: Dictionary) -> bool:
	return (
		mark.get("cut") is int
		and mark.cut >= 0
		and mark.cut < _BLOCKS.size()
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
