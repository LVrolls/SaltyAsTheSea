extends Control
## Letterpress, gilt and cloth used by the covers and the inner leaves.
const BOOK = preload("res://art/type/NotoSerifCJK-Bold.otf")
const BODY = preload("res://art/type/NotoSansCJK-Regular.otf")
const WOOD = preload("res://art/walnut.png")
const SEAL = preload("res://art/cuts/port.svg")
const SCORE = preload("res://art/cuts/beacon.svg")
const PEN = preload("res://art/cuts/island.svg")
const INK = Color("122f33")
const SEA = Color("16484a")
const GOLD = Color("e6bb74")
const BRONZE = Color("98703f")
const LIGHT = Color("ffeaca")
const CREAM = Color("f1d8a6")
const RED = Color("943d22")
const FAINT = Color("725437")
const SHADE = Color("1c110b")
const ALL = Rect2(0, 0, 1600, 1000)


func _text(
	p: Vector2,
	t: String,
	sz: int,
	c: Color,
	w: float,
	align := HORIZONTAL_ALIGNMENT_LEFT,
	serif := false
) -> void:
	var f: Font = BOOK if serif else BODY
	while sz > 13 and f.get_string_size(t, 0, -1, sz).x > w:
		sz -= 1
	draw_string(f, p, t, align, w, sz, c)


func _mid(r: Rect2, t: String, sz: int, c: Color, serif := true) -> void:
	_text(
		Vector2(r.position.x + 4, r.get_center().y + .35 * sz),
		t,
		sz,
		c,
		r.size.x - 8,
		HORIZONTAL_ALIGNMENT_CENTER,
		serif
	)


func _box(r: Rect2, bg: Color, line := Color.TRANSPARENT, radius := 5, border := 1) -> void:
	var sty := StyleBoxFlat.new()
	sty.bg_color = bg
	sty.border_color = line
	sty.set_border_width_all(0 if line.a == 0 else border)
	sty.set_corner_radius_all(radius)
	draw_style_box(sty, r)


func _shadow(r: Rect2, radius := 10) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("201108")
	style.shadow_color = Color("0a0805aa")
	style.shadow_size = 23
	style.shadow_offset = Vector2(8, 12)
	style.set_corner_radius_all(radius)
	draw_style_box(style, r)


func _diamond(p: Vector2, diam: float, color: Color) -> void:
	draw_colored_polygon(
		[
			p + Vector2.UP * diam,
			p + Vector2.RIGHT * diam,
			p + Vector2.DOWN * diam,
			p + Vector2.LEFT * diam
		],
		color
	)


func _fillet(p: Vector2, span: float, col: Color = BRONZE) -> void:
	_diamond(p, 5, col)
	for way in [-1, 1]:
		var u: Vector2 = Vector2.RIGHT * way
		draw_line(p + u * 13, p + u * span, col, 1.4, true)
		draw_line(
			p + u * 21 + Vector2.DOWN * 4,
			p + u * span * .70 + Vector2.DOWN * 4,
			Color(col, .62),
			1.,
			true
		)
		_diamond(p + u * (span + 6), 2.8, col)


func _corners(r: Rect2, tint: Color) -> void:
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var at := r.get_center() - r.size * Vector2(sx, sy) * .5
			var x := Vector2(sx, 0)
			var y := Vector2(0, sy)
			draw_arc(at, 21., 0., TAU, 64, Color(tint, .65), 1., true)
			draw_polyline([at + x * 52., at + x * 22., at + y * 22., at + y * 52.], tint, 1.7, true)
			_diamond(at, 4, tint)
			_diamond(at + (x + y) * 18, 3, tint)
			for v in [x, y]:
				_diamond(at + v * 39, 3, tint)
				_diamond(at + v * 46, 1.8, tint)


func _compass(p: Vector2, radius: float, tint: Color) -> void:
	for f in [.48, .64, .71]:
		draw_arc(p, radius * f, 0, TAU, 96, tint, 1.3, true)
	for j in 32:
		var u := Vector2.from_angle(j * TAU / 32)
		draw_line(
			p + u * radius * .66, p + u * radius * (.78 if j % 4 == 0 else .7), tint, 1.2, true
		)
	for j in 8:
		var u := Vector2.from_angle(j * TAU / 8)
		var end := p + u * radius * (1. if j % 2 == 0 else .61)
		var side := u.orthogonal() * .112 * radius
		draw_colored_polygon([p + side, end, p], tint)
		draw_polyline([p, end, p - side, p], tint, 1.2, true)
	draw_circle(p, .105 * radius, INK, true, -1, true)
	draw_circle(p, .064 * radius, tint, true, -1, true)


func _cloth(r: Rect2) -> void:
	_shadow(Rect2(r.position + Vector2(4, 9), r.size))
	_box(Rect2(r.position + Vector2(6, 7), r.size), SHADE, BRONZE, 13, 3)
	for j in 4:
		_box(Rect2(r.position + Vector2(6, 7) * (1. - j * .16), r.size), CREAM, FAINT, 12)
	_box(r, Color("0b2326"), Color("614528"), 11, 2)
	_box(r.grow(-5), Color("103435"), Color("1d5252"), 8, 2)
	draw_texture_rect(WOOD, r.grow(-8), false, Color(.22, .47, .45, .21))
	# Half-bound spine with raised sewing stations and gold tooling.
	_box(Rect2(r.position, Vector2(38, r.size.y)), Color("271c18"), Color("513328"), 9, 2)
	for k in 26:
		var x := r.position.x + 5 + k
		var col := Color("855039").lerp(Color("351d18"), absf(k - 8.) / 18.)
		draw_line(Vector2(x, r.position.y + 4), Vector2(x, r.end.y - 4), col, 1.)
	for t in [.06, .16, .84, .94]:
		var y: float = r.position.y + r.size.y * t
		_box(Rect2(r.position.x - 2, y - 8, 39, 16), Color("43261b"), SHADE, 4)
		for h in [-5, -2, 4]:
			draw_line(
				Vector2(r.position.x + 1, y + h), Vector2(r.position.x + 34, y + h), BRONZE, 1.5
			)
	var rim := r.grow_individual(-53, -21, -21, -21)
	draw_rect(rim, BRONZE, false, 2.)
	draw_rect(rim.grow(-6), Color("c99a53a0"), false, 1.)
	_corners(rim.grow(-3), GOLD)
	for y in [rim.position.y + 76, rim.end.y - 76]:
		draw_circle(Vector2(r.end.x - 12, y), 4., SHADE, true, -1, true)
		draw_circle(Vector2(r.end.x - 13, y - 1), 2.7, GOLD, true, -1, true)


func _paper(r: Rect2) -> void:
	_shadow(r.grow(13))
	_box(r.grow(13), SHADE, BRONZE, 11, 2)
	_box(r.grow(9), INK, GOLD, 9, 2)
	_box(r, Color("c5985e"), FAINT, 6, 3)
	_box(r.grow(-5), Color("f4dfb7"), LIGHT, 5, 2)
	draw_texture_rect(WOOD, r.grow(-7), false, Color(1., .82, .55, .055))
	for j in 9:
		draw_rect(r.grow(-7 - j), Color("7e441609"), false, 1)
	var inner := r.grow(-21)
	draw_rect(inner, Color("966734a9"), false, 1.)
	_corners(inner, BRONZE)


func _ribbon(r: Rect2, tint: Color) -> void:
	var base := r.end.y
	var a := r.position
	var b := Vector2(r.end.x, a.y)
	for shift in [Vector2(3, 4), Vector2.ZERO]:
		var color := Color("3217085f") if shift != Vector2.ZERO else tint
		draw_colored_polygon(
			[
				a + shift,
				b + shift,
				Vector2(b.x, base) + shift,
				Vector2(r.get_center().x, base - 14) + shift,
				Vector2(a.x, base) + shift
			],
			color
		)
	for x in [a.x + 4, b.x - 4]:
		draw_dashed_line(Vector2(x, a.y + 4), Vector2(x, base - 8), Color("edd19c93"), 1., 4.)


func _rule(y: float, left: float, right: float) -> void:
	draw_line(Vector2(left, y), Vector2(right, y), Color("93663994"), 1., true)
	draw_line(Vector2(left, y + 1), Vector2(right, y + 1), Color("fff2cdcc"), 1., true)
