extends RefCounted
## One carved face per trading region. Tint the same impressions for the
## little row at the shipyard and the full ledger at the captain's desk.
const Routes = preload("res://game/river_routes.gd")
const INK := Color("173a39")
const RED := Color("a6341d")
const BRASS := Color("aa793c")
const PAPER := Color("f9e6bf")
const GHOST := Color("906e5075")
const ANGLES := [-.044, .058, -.038, .026, .041, -.052, .035, -.061]
const PRINT := """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128"
viewBox="0 0 128 128">
<g fill="none" stroke="#fff" stroke-linejoin="round" stroke-linecap="round" stroke-width="5">
%s%s</g></svg>"""
const ROUND := """
<circle cx="64" cy="64" r="59" stroke-width="6"/>
<circle cx="64" cy="64" r="52" stroke-width="2.2"/>
"""
const SQUARE := """
<path d="M13 6H114L122 14V114L114 122H14L6 114V14Z" stroke-width="6"/>
<rect x="13" y="13" width="102" height="102" rx="4" stroke-width="2.2"/>
"""
const CUTS := [
	# A hanging reed lantern above the ferry.
	"""
<path d="M64 20V31M48 29H80V37H48ZM48 38C25 42 25 76 48 80H80C103 76 103 42 80 38Z"/>
<path d="M55 39Q42 57 55 79M73 39Q86 57 73 79M64 39V78" stroke-width="3.2"/>
<path d="M51 82V87H77V82M64 88V100M57 93V104M71 93V104"/>
<path d="M31 89H43M85 89H97M39 97H47M81 97H89" stroke-width="3"/>
""",
	# Porcelain jar with a band of waves, fresh from the kiln.
	"""
<path d="M44 24H84V32H78V41C78 47 99 52 99 72Q98 88 83 96V103H45V96Q29 88 29 72
C29 52 50 47 50 41V32H44Z"/>
<path d="M51 33H76M47 46H81M33 61H95M32 83H96M45 96H83" stroke-width="3"/>
<path d="M33 74Q42 62 51 73T69 73T87 73Q92 78 98 72"/>
<path d="M22 36V46M18 41H26M102 27V39M96 33H108" stroke-width="3"/>
""",
	# Sun and three lengths of indigo cloth.
	"""
<circle cx="64" cy="32" r="10" fill="#fff" stroke="none"/>
<path d="M27 48H101M36 42V87M92 42V87M41 49L38 76 49 79 54 49M59 49L56 88 68 90 72 49
M77 49L74 81 85 83 89 49" stroke-width="4.5"/>
<path d="M41 32L46 35M82 35L87 32M33 39H43M85 39H95M41 95H51M77 95H88M50 102H78"
stroke-width="3.4"/>
""",
	# Two tea leaves above a bowl and its foot.
	"""
<path d="M63 62Q29 63 28 29Q61 29 63 62ZM64 57Q65 23 99 24Q98 57 64 57Z"/>
<path d="M41 41L62 61M65 55L85 36" stroke-width="3.4"/>
<path d="M24 67H104Q98 88 78 93H50Q30 88 24 67ZM51 94V100H77V94M34 103H94"/>
<path d="M35 78H93" stroke-width="3"/>
""",
	# Opera drum, brass tacks and crossed beaters.
	"""
<path d="M34 50Q24 68 34 87Q64 101 94 87Q104 68 94 50"/>
<ellipse cx="64" cy="50" rx="31" ry="9"/>
<path d="M33 81Q64 94 95 81M43 24L80 54M84 24L49 54" stroke-width="4"/>
<circle cx="43" cy="24" r="5" fill="#fff"/><circle cx="84" cy="24" r="5" fill="#fff"/>
<path d="M40 65V75M52 68V78M64 69V79M76 68V78M88 65V75"/>
<path d="M44 101H84" stroke-width="3"/>
""",
	# Waterwheel at the lock.
	"""
<circle cx="64" cy="59" r="32"/><circle cx="64" cy="59" r="7"/>
<path d="M64 21V52M64 66V97M26 59H57M71 59H102M37 32L59 54M69 64L91 86M37 86L59 64M69 54L91 32"/>
<path d="M56 21H72M56 97H72M26 51V67M102 51V67M31 38L43 26M85 92L97 80M31 80L43 92M85 26L97 38"/>
<path d="M23 99H43M85 99H105M35 106H93" stroke-width="3"/>
""",
	# Battened junk carrying the return cargo.
	"""
<path d="M26 76L41 80H86L103 74 91 90H40ZM56 25V78M56 26L38 30 56 34" fill="#fff"/>
<path d="M62 33Q84 44 91 70H62ZM49 43Q33 54 30 71H49Z"/>
<path d="M62 49H78M62 60H86M35 60H48M45 98H82M55 104H71" stroke-width="3.4"/>
""",
	# Beacon and its twin shafts of light.
	"""
<path d="M44 92L53 59H75L84 92M44 58H84M50 56V38H78V56M43 38H85L64 22Z"/>
<path d="M53 62L78 71 80 82 50 73Z" fill="#fff" stroke-width="2"/>
<path d="M64 46V50M23 92H105M31 101H56M67 101H96"/>
<path d="M41 45L23 40M41 50L23 55M87 45L105 40M87 50L105 55" stroke-width="3.6"/>
"""
]
static var _plates: Array[ImageTexture] = []


static func _stamp(h, at: Vector2, i: int, size: int, tint: Color) -> void:
	if _plates.is_empty():
		for j in CUTS.size():
			var plate := Image.new()
			plate.load_svg_from_string(PRINT % [ROUND if j % 2 == 0 else SQUARE, CUTS[j]], 2.)
			plate.generate_mipmaps()
			_plates.append(ImageTexture.create_from_image(plate))
	h.draw_set_transform(at, ANGLES[i])
	h.draw_texture_rect(_plates[i], Rect2(-size * .5, -size * .5, size, size), false, tint)
	h.draw_set_transform(Vector2.ZERO)


static func strip(h, r, at: Vector2) -> void:
	var area := Rect2(at, Vector2(456, 64))
	var hover: bool = h.hover == "seals"
	h.hits["seals"] = area.grow_individual(0, 0, 0, 52)
	h._box(area, Color("ffecca") if hover else Color("b8814022"), RED if hover else BRASS, 5)
	var seals: Array = r.state.river.net.seals
	for i in 8:
		_stamp(h, at + Vector2(32 + i * 56, 32), i, 49, RED if i in seals else GHOST)


static func draw(h, r) -> void:
	var s: Dictionary = r.state
	var seals: Array = s.river.net.seals
	var current: int = s.river.leaf if s.step < 80 else -1
	var pending := Routes.earns_seal(s)
	h.draw_rect(Rect2(0, 130, 1600, 870), Color("190f0ab3"))
	h._box(Rect2(111, 151, 1378, 802), INK, Color("321910"), 15, 3)
	h._box(Rect2(119, 159, 1362, 786), Color.TRANSPARENT, BRASS, 10, 2)
	h._slip(Rect2(158, 174, 1307, 751))
	_binding(h)
	h._type(223, 251, "逢五船  ·  领印簿", 39, INK, 491, 0, true)
	h._type(745, 248, "已领  %d / 8  枚" % seals.size(), 28, RED, 336, 2, true)
	h._type(1101, 248, "抵船资  %d 文" % (seals.size() * Routes.VALUE), 28, INK, 294, 2, true)
	h._line(222, 278, 1176, BRASS)
	h._line(222, 283, 1176, Color(BRASS, .55))
	for i in 8:
		var center := Vector2(367 + 295 * (i % 4), 377 + 227 * (i / 4))
		var here := i == current
		var owned := i in seals
		var ready := here and pending
		var ink := RED if owned else (BRASS if ready else GHOST)
		if here:
			h._box(Rect2(center - Vector2(132, 82), Vector2(264, 213)), Color("ffd17241"), BRASS, 5)
			h._box(Rect2(center - Vector2(121, 71), Vector2(35, 64)), INK, BRASS, 4)
			h._type(center.x - 120, center.y - 45, "本", 20, PAPER, 33, 1, true)
			h._type(center.x - 120, center.y - 19, "段", 20, PAPER, 33, 1, true)
		_stamp(h, center, i, 138, ink)
		h._type(center.x - 130, center.y + 93, r.rules.CHAPTERS[i], 24, INK, 260, 1, true)
		var label := "已领" if owned else ("出闸领印" if ready else "未领")
		var color := RED if owned or ready else Color("795f45")
		h._type(center.x - 100, center.y + 121, label, 19, color, 200, 1, owned or ready)
	h._line(222, 751, 1176, BRASS)
	var status := ""
	if pending:
		status = "这枚船印已备好，过闸时盖进簿里，抵船资 %d 文。" % Routes.VALUE
	elif seals.size() == 8:
		status = "八枚船印已集齐，签船契时另得一银。"
	elif current in seals:
		status = "本段船印已经到手，返程可去别处集印。"
	elif seals.size() >= 4:
		status = "签契时可多领一银。还差 %d 枚，就能盖满整本。" % (8 - seals.size())
	else:
		status = "还差 %d 枚船印，签船契时就能多领一银。" % (4 - seals.size())
	h._type(225, 799, status, 25, RED, 858, 0, true)
	h._type(225, 844, "同一河段交一单，或按高价卖给两处码头，或在一处按高价卖满三件。", 21, INK, 875)
	h._type(225, 880, "过闸时领印，每处限一枚。每枚抵 %d 文，集齐四枚买船时另得一银。" % Routes.VALUE, 21, INK, 875)
	h._button("back", Rect2(1128, 796, 265, 68), "合上印簿   Esc", true, "chosen", 22)


static func _binding(h) -> void:
	for y in range(218, 902, 73):
		h.draw_circle(Vector2(181, y), 6.5, Color("49270e"), true, -1., true)
		h.draw_line(Vector2(132, y + 5), Vector2(182, y + 2), Color("241309"), 6., true)
		h.draw_line(Vector2(132, y + 3), Vector2(182, y), Color("d7ae69"), 4., true)
		h.draw_line(Vector2(132, y + 2), Vector2(182, y - 1), PAPER, 1.4, true)
