extends "res://game/canal_sheet.gd"
## The folding river atlas. Quays 0–9 belong to this leaf. 10 is its outlet.
## A reach is [first quay, second quay, sailing time, signed bend on the plate].
## Both the route planner and the engraver use the same reaches. Sailing in
## either direction takes the same time and doesn't stop at intervening towns.
const OUTLET := 10
const BELLS := 12
const NIGHT := 4
const REACHES := [
	# The fish market and the rice boats skirt opposite sides of an island.
	[
		[0, 1, 1, -29],
		[0, 3, 1, -44],
		[0, 4, 1, -34],
		[1, 2, 1, 30],
		[1, 3, 1, 6],
		[2, 3, 1, -8],
		[2, 7, 2, 17],
		[3, 5, 1, -15],
		[4, 5, 2, -17],
		[5, 6, 1, -13],
		[6, 7, 2, 19],
		[6, 9, 1, -8],
		[7, 8, 1, 17],
		[7, 9, 1, -9],
		[8, 9, 1, 18],
		[9, 10, 1, 20],
	],
	# A log drive around the kiln, with a broad southern curve.
	[
		[0, 1, 1, 19],
		[0, 2, 2, 8],
		[0, 3, 2, -33],
		[1, 2, 1, 25],
		[1, 6, 2, -23],
		[2, 3, 1, -5],
		[2, 4, 1, -4],
		[3, 4, 2, -35],
		[4, 5, 1, 16],
		[4, 8, 2, 30],
		[5, 6, 1, 19],
		[5, 9, 1, -26],
		[6, 7, 1, 8],
		[7, 9, 1, -6],
		[8, 9, 1, -9],
		[9, 10, 1, -29],
	],
	# Three bands of water criss-cross the dyers' fields.
	[
		[0, 1, 2, 30],
		[0, 2, 1, -26],
		[0, 4, 2, -32],
		[1, 2, 1, 31],
		[1, 3, 1, 35],
		[2, 3, 1, 8],
		[2, 5, 2, 11],
		[3, 7, 2, 19],
		[4, 5, 2, -4],
		[4, 6, 2, -21],
		[5, 7, 1, -10],
		[5, 9, 2, 25],
		[6, 9, 1, 7],
		[7, 8, 1, 18],
		[8, 9, 1, 31],
		[9, 10, 1, -18],
	],
	# The staging ponds among the tea hills.
	[
		[0, 1, 1, -31],
		[0, 2, 1, -35],
		[1, 4, 1, 13],
		[1, 3, 2, 26],
		[2, 3, 1, -11],
		[3, 5, 1, 5],
		[3, 6, 1, -14],
		[4, 5, 1, -18],
		[4, 8, 2, 15],
		[5, 6, 1, -16],
		[5, 9, 2, -7],
		[6, 7, 1, 20],
		[7, 9, 1, -16],
		[8, 9, 1, 11],
		[9, 10, 1, -7],
	],
	# The floating theatre plays in a lagoon.
	[
		[0, 1, 1, 18],
		[0, 2, 2, 23],
		[0, 3, 1, 16],
		[1, 2, 1, 20],
		[1, 4, 2, 45],
		[2, 3, 1, 27],
		[2, 4, 1, 11],
		[3, 5, 2, 17],
		[4, 8, 2, 43],
		[4, 6, 1, 14],
		[5, 6, 2, -3],
		[5, 7, 1, -18],
		[6, 8, 1, 19],
		[6, 9, 1, -20],
		[7, 9, 1, -19],
		[8, 9, 1, 21],
		[9, 10, 1, 6],
	],
	# A narrow lock between the two salt pans.
	[
		[0, 1, 1, -22],
		[0, 2, 1, -30],
		[0, 3, 2, 13],
		[1, 4, 1, 27],
		[2, 3, 1, -17],
		[3, 4, 2, 38],
		[3, 5, 1, 16],
		[4, 5, 1, 6],
		[5, 6, 1, 35],
		[5, 7, 1, 24],
		[6, 9, 1, 24],
		[7, 8, 1, -14],
		[7, 9, 1, -6],
		[8, 9, 1, 9],
		[9, 10, 1, -22],
	],
	# A countercurrent along the southern shore.
	[
		[0, 1, 1, 16],
		[0, 3, 2, 23],
		[1, 2, 1, 22],
		[1, 3, 1, 3],
		[1, 4, 2, -4],
		[2, 4, 2, -43],
		[3, 5, 1, 21],
		[3, 6, 2, -7],
		[4, 6, 1, 16],
		[4, 7, 2, -30],
		[5, 6, 1, 20],
		[5, 8, 2, -11],
		[6, 7, 1, -19],
		[7, 9, 1, -28],
		[8, 9, 1, 12],
		[9, 10, 1, -18],
	],
	# The last fork meets beneath the lighthouse.
	[
		[0, 1, 1, 20],
		[0, 2, 1, -19],
		[0, 3, 2, 14],
		[1, 3, 1, 19],
		[1, 4, 2, 37],
		[2, 3, 1, -11],
		[2, 5, 2, -23],
		[3, 4, 1, 2],
		[3, 5, 1, -7],
		[4, 6, 1, 21],
		[5, 7, 1, -21],
		[6, 8, 1, 9],
		[6, 7, 1, 11],
		[7, 9, 1, -6],
		[8, 9, 2, 19],
		[9, 10, 1, -25],
	],
]

# The second point on each line is the centre of the typeset name and seals.
# Leave room above the wharf for the physical ship's mast on the tilted table.
const PLATES := [
	[
		[111, 316, 115, 231],
		[263, 178, 263, 99],
		[459, 184, 459, 104],
		[325, 317, 444, 344],
		[203, 445, 203, 506],
		[443, 446, 443, 509],
		[660, 419, 660, 482],
		[664, 177, 664, 97],
		[852, 197, 852, 114],
		[831, 320, 949, 294],
		[983, 425, 981, 493],
	],
	[
		[114, 218, 114, 130],
		[297, 173, 297, 94],
		[312, 327, 427, 310],
		[176, 436, 172, 507],
		[512, 447, 512, 510],
		[578, 296, 686, 244],
		[540, 173, 540, 91],
		[778, 180, 778, 97],
		[837, 425, 837, 490],
		[816, 305, 942, 338],
		[974, 176, 979, 98],
	],
	[
		[116, 405, 116, 474],
		[170, 181, 170, 101],
		[331, 304, 220, 298],
		[377, 166, 377, 89],
		[369, 444, 369, 508],
		[525, 307, 498, 221],
		[612, 446, 612, 510],
		[662, 181, 662, 101],
		[831, 190, 831, 109],
		[839, 386, 839, 451],
		[995, 268, 988, 187],
	],
	[
		[105, 302, 115, 217],
		[262, 170, 262, 91],
		[196, 434, 196, 497],
		[395, 391, 397, 469],
		[469, 180, 469, 98],
		[575, 285, 699, 345],
		[619, 429, 619, 492],
		[834, 439, 834, 504],
		[758, 192, 758, 110],
		[841, 282, 960, 306],
		[981, 175, 978, 90],
	],
	[
		[108, 321, 113, 393],
		[191, 176, 191, 96],
		[316, 277, 430, 290],
		[295, 444, 295, 506],
		[506, 170, 506, 92],
		[525, 454, 525, 517],
		[723, 293, 597, 295],
		[753, 431, 753, 494],
		[793, 174, 793, 96],
		[851, 302, 981, 298],
		[988, 434, 983, 501],
	],
	[
		[112, 299, 115, 215],
		[263, 175, 263, 97],
		[202, 437, 202, 500],
		[403, 414, 405, 486],
		[448, 188, 448, 107],
		[546, 285, 559, 374],
		[689, 178, 689, 96],
		[697, 422, 697, 487],
		[903, 450, 903, 513],
		[866, 295, 741, 297],
		[963, 191, 964, 105],
	],
	[
		[119, 173, 119, 94],
		[190, 318, 332, 308],
		[116, 445, 114, 517],
		[350, 192, 350, 109],
		[417, 448, 417, 517],
		[564, 176, 564, 94],
		[553, 320, 676, 320],
		[647, 439, 647, 502],
		[793, 193, 793, 111],
		[838, 319, 951, 312],
		[978, 432, 978, 500],
	],
	[
		[226, 313, 114, 315],
		[225, 171, 225, 94],
		[219, 445, 217, 513],
		[410, 309, 524, 310],
		[422, 172, 422, 94],
		[441, 443, 441, 506],
		[619, 197, 619, 111],
		[644, 422, 644, 489],
		[788, 172, 788, 94],
		[819, 409, 819, 474],
		[966, 293, 979, 211],
	],
]

# The ten quays keep their original positions when sailing upstream.
# Each return landing has a seal and label on the west bank, one new
# bend to that landing and a revised bend at the adjacent fork.
const UPSTREAM := [
	[[72, 447, 77, 510], -17, 4, -19],
	[[78, 356, 82, 423], -17, 3, 10],
	[[60, 240, 76, 153], 21, 1, 20],
	[[72, 433, 77, 501], -21, 2, -3],
	[[68, 224, 77, 142], 14, 1, 6],
	[[72, 435, 77, 505], -19, 2, -6],
	[[74, 283, 78, 363], -13, 1, 19],
	[[88, 192, 78, 109], 4, 2, -9],
]

static var _networks := {}

var returning := false
var reverse := false
var itinerary := ""
var outlet_label := ""
var _upstream := false
var _reaches: Array
var _badges: Array
var _captions := PackedVector2Array()
var _rivers: Array[PackedVector2Array] = []
var _lengths := PackedFloat32Array()
var _directions := {}


# Cache both directions independently. Repainting the current sheet must
# not change a price or a path already quoted in another captain's book.
static func _network(book: int, upstream: bool) -> Dictionary:
	var key := Vector2i(book, int(upstream))
	if _networks.has(key):
		return _networks[key]
	var edges: Array = REACHES[book]
	if upstream:
		var mouth: Array = UPSTREAM[book]
		edges = edges.duplicate(true)
		for edge in edges:
			if edge[1] == OUTLET:
				edge[0] = 0
				edge[3] = mouth[1]
			elif edge[0] == 0 and edge[1] == mouth[2]:
				edge[3] = mouth[3]
	var dist := []
	var first := []
	for i in OUTLET + 1:
		var row := PackedInt32Array()
		var hop := PackedInt32Array()
		for j in OUTLET + 1:
			row.append(0 if i == j else 999)
			hop.append(j)
		dist.append(row)
		first.append(hop)
	for edge in edges:
		dist[edge[0]][edge[1]] = edge[2]
		dist[edge[1]][edge[0]] = edge[2]
	for k in OUTLET + 1:
		for i in OUTLET + 1:
			for j in OUTLET + 1:
				var via: int = dist[i][k] + dist[k][j]
				if via < dist[i][j]:
					dist[i][j] = via
					first[i][j] = first[i][k]
	_networks[key] = {"reaches": edges, "times": dist, "first": first}
	return _networks[key]


static func _valid_trip(book: int, source: int, target: int) -> bool:
	return (
		book >= 0
		and book < REACHES.size()
		and source >= 0
		and source <= OUTLET
		and target >= 0
		and target <= OUTLET
	)


static func cost(book: int, source: int, target: int, reverse := false) -> int:
	if not _valid_trip(book, source, target):
		return -1
	return _network(book, reverse).times[source][target]


static func path(book: int, source: int, target: int, reverse := false) -> Array[int]:
	if not _valid_trip(book, source, target):
		return []
	var first: Array = _network(book, reverse).first
	var turns: Array[int] = [source]
	while source != target:
		source = first[source][target]
		turns.append(source)
	return turns


func build(places: Array[String], step: int, heading: String) -> void:
	chart(places, step, heading, -1, [])


func chart(places: Array[String], step: int, heading: String, dest: int, badges: Array) -> void:
	var book := mini(step / 10, PLATES.size() - 1)
	if nodes.is_empty() or book != leaf or _upstream != reverse:
		leaf = book
		_engrave()
	stop = step - leaf * 10
	names = places
	chapter = heading
	next = dest if _valid_trip(leaf, stop, dest) else -1
	_badges = badges
	_trace(stop, next)
	queue_redraw()


func _engrave() -> void:
	nodes.clear()
	_captions.clear()
	_rivers.clear()
	_upstream = reverse
	_reaches = _network(leaf, reverse).reaches
	for i in PLATES[leaf].size():
		var mark: Array = UPSTREAM[leaf][0] if reverse and i == OUTLET else PLATES[leaf][i]
		nodes.append(Vector2(mark[0], mark[1]))
		_captions.append(Vector2(mark[2], mark[3]))
	if reverse and leaf == 7:
		_captions[0] = Vector2(112, 376)
	for edge in _reaches:
		var a := nodes[edge[0]]
		var b := nodes[edge[1]]
		var side := a.direction_to(b).orthogonal()
		var bend: float = edge[3]
		var line := PackedVector2Array([a])
		var cuts := ceili(a.distance_to(b) / 6.)
		for i in range(1, cuts):
			var t := float(i) / cuts
			var ripple := sin(TAU * t + edge[0]) * 10. + 3. * sin(TAU * t * 2. + edge[1])
			line.append(a.lerp(b, t) + side * sin(PI * t) * (bend + ripple))
		line.append(b)
		_rivers.append(line)


func quay_at(p: Vector2) -> int:
	for i in nodes.size():
		if _name_box(i).grow(6.).has_point(p):
			return i
		if p.distance_squared_to(nodes[i]) <= 44. * 44.:
			return i
		if i >= _badges.size():
			continue
		var badge: Dictionary = _badges[i]
		if badge.tale and Rect2(_post(i) - Vector2(3, 44), Vector2(36, 44)).has_point(p):
			return i
		if badge.order and Rect2(_envelope(i) - Vector2(18, 13), Vector2(36, 26)).has_point(p):
			return i
		if badge.fair != "" and Rect2(nodes[i] - Vector2(29, 0), Vector2(58, 51)).has_point(p):
			return i
	return -1


func _post(i: int) -> Vector2:
	return nodes[i] + Vector2(32 if i == stop else 18, -7)


func _envelope(i: int) -> Vector2:
	var x := -20
	if i == stop:
		x = 43 if nodes[i].direction_to(_captions[i]).x < -.8 else -43
	return nodes[i] + Vector2(x, -21)


func _name_box(i: int) -> Rect2:
	var width := 84. if reverse else 123.
	if i != OUTLET:
		width = names[leaf * 10 + i].length() * 25. + (5. if _badges.is_empty() else 71.)
	return Rect2(_captions[i] - Vector2(width * .5, 18.), Vector2(width, 36.))


func _trace(source: int, target: int) -> void:
	route.clear()
	_lengths.clear()
	_directions.clear()
	if target < 0 or source == target:
		return
	var turns := path(leaf, source, target, reverse)
	route.append(nodes[source])
	_lengths.append(0.)
	for i in range(1, turns.size()):
		var a := turns[i - 1]
		var b := turns[i]
		for j in _reaches.size():
			var edge: Array = _reaches[j]
			var forward: bool = edge[0] == a and edge[1] == b
			if not forward and (edge[0] != b or edge[1] != a):
				continue
			var line := _rivers[j]
			_directions[j] = 1 if forward else -1
			for k in range(1, line.size()):
				var p := line[k] if forward else line[-k - 1]
				_lengths.append(_lengths[-1] + route[-1].distance_to(p))
				route.append(p)
			break


# Follow the exact ink line at a constant speed, including in reverse. The
# animation supplies eased progress. Hovering an unrelated quay never sails.
func cruise(source: int, target: int, t: float) -> Vector2:
	if source == target or target < 0 or target > OUTLET:
		return nodes[source]
	if route.is_empty() or route[0] != nodes[source] or route[-1] != nodes[target]:
		_trace(source, target)
	var distance := _lengths[-1] * clampf(t, 0., 1.)
	var i := clampi(_lengths.bsearch(distance), 1, _lengths.size() - 1)
	return route[i - 1].lerp(route[i], inverse_lerp(_lengths[i - 1], _lengths[i], distance))


func along(leg: int, blend: float) -> Vector2:
	var target := next
	if target < 0:
		target = mini(leg + 1, OUTLET)
		if reverse:
			target = leg - 1 if leg > 0 and leg < OUTLET else OUTLET
	return cruise(leg, target, blend)


func _draw() -> void:
	if nodes.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 3081 + leaf
	_border()
	_shores(rng)
	_channels(rng)
	for i in nodes.size():
		_wharf(i)


func _border() -> void:
	for inset in [18., 25.]:
		draw_rect(
			Rect2(inset, inset, 1096 - 2 * inset, 605 - 2 * inset),
			INDIGO if inset == 18. else VERMILION,
			false,
			1.7
		)
	for side in [-1., 1.]:
		var start := Vector2(548 + (chapter.length() * 16 + 30) * side, 51)
		var end := Vector2(548 + side * 270, 51)
		draw_line(start, end, RUST, 1.7, true)
		draw_line(start + Vector2(0, 4), start.lerp(end, .8) + Vector2(0, 4), FADED, 1., true)
		draw_colored_polygon(
			[
				start + Vector2(-9, 0),
				start + Vector2(0, 4),
				start + Vector2(9, 0),
				start + Vector2(0, -4)
			],
			RUST
		)
		draw_circle(end, 3, INDIGO)
	_label(Vector2(548, 63), chapter, 32, INDIGO, 400)
	_label(Vector2(147, 60), "逢五船  ·  逆水" if reverse else "逢五船  ·  顺水", 24, VERMILION, 242)
	_seal(Vector2(863, 51), "买", true)
	_label(Vector2(910, 59), "特产", 21, TEAL, 58)
	_seal(Vector2(966, 51), "卖", false)
	_label(Vector2(1013, 59), "短缺", 21, VERMILION, 58)
	var y := 554.
	_letter(Vector2(80, y))
	_label(Vector2(127, y + 8), "订单", 21, INK, 60)
	draw_set_transform(Vector2(184, y + 17), 0., Vector2.ONE * .8)
	_pennant(Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)
	_label(Vector2(244, y + 8), "故事", 21, INK, 60)
	draw_circle(Vector2(905, y), 6., INDIGO, true, -1, true)
	draw_circle(Vector2(905, y), 4., PAPER, true, -1, true)
	_label(Vector2(973, y + 8), "一点一刻", 21, INDIGO, 130)
	if next != -1 and next != stop:
		var place := names[leaf * 10 + next] if next < OUTLET else _outlet_name()
		if next < OUTLET or place in ["上游", "下游"]:
			place = "往 " + place
		_label(
			Vector2(548, y + 8),
			"%s    ·    水程 %d 刻" % [place, cost(leaf, stop, next, reverse)],
			23,
			RUST,
			462
		)
	else:
		var summary := itinerary
		if summary.is_empty():
			summary = (
				"%s   ·   %s"
				% [
					names[leaf * 10 + (9 if reverse else 0)],
					names[leaf * 10 + (0 if reverse else 9)]
				]
			)
		var font_size := 23
		while (
			font_size > 16
			and SERIF.get_string_size(summary, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > 502.
		):
			font_size -= 1
		_label(Vector2(548, y + 8), summary, font_size, INDIGO, 502)


func _shores(rng: RandomNumberGenerator) -> void:
	for i in 126:
		var p := Vector2(rng.randf_range(47., 1031.), rng.randf_range(125., 487.))
		draw_line(p, p + Vector2(8, 1), Color(FADED, .25), 1., true)
		draw_line(p + Vector2(4, 3), p + Vector2(11, 3), Color(FADED, .25), 1., true)
	match leaf:
		0:
			_hills(rng, Vector2(527, 294), 1.)
			_boat(506, 306, .90, PAPER)
			_hills(rng, Vector2(831, 471), .91, false)
			_pavilion(Vector2(829, 480), RUST)
			_village(rng, Vector2(120, 175), 4)
			_boat(974, 220, .68, GILT)
		1:
			_hills(rng, Vector2(946, 456), .96)
			_pavilion(Vector2(957, 464), TEAL)
			for i in 3:
				var p := Vector2(660 + i * 22, 502)
				draw_rect(Rect2(p - Vector2(5, 53 + i * 4), Vector2(10, 53 + i * 4)), VERMILION)
				draw_line(p - Vector2(8, 53 + i * 4), p + Vector2(8, -53 - i * 4), INK, 4)
				for k in 3:
					draw_arc(p + Vector2(k * 8, -63 - i * 4), 7, -PI, .7, 14, FADED, 1.5, true)
			_village(rng, Vector2(680, 510), 6)
			_boat(312, 420, .61, PAPER)
			_village(rng, Vector2(431, 169), 5)
			if reverse:
				_boat(946, 199, .9, GILT)
		2:
			_hills(rng, Vector2(568, 402), .78)
			draw_set_transform(Vector2(571, 410), 0., Vector2.ONE * .75)
			_dye(Vector2.ZERO)
			draw_set_transform(Vector2.ZERO)
			_pavilion(Vector2(732, 280), INDIGO)
			_village(rng, Vector2(976, 435), 5)
			_boat(376, 379, .51, INDIGO)
			if reverse:
				_boat(966, 253, .85, Color("537f97"))
		3:
			_hills(rng, Vector2(249, 369), 1.05)
			_ridge(rng, Vector2(213, 391), 56, true)
			_pavilion(Vector2(269, 392), TEAL)
			_ridge(rng, Vector2(959, 480), 58, true)
			_ridge(rng, Vector2(986, 481), 42, true)
			_village(rng, Vector2(962, 489), 4)
			_boat(634, 244, .53, GILT)
			_village(rng, Vector2(112, 171), 4)
			if reverse:
				_ridge(rng, Vector2(944, 194), 58, true)
				_pavilion(Vector2(960, 207), RUST)
		4:
			_hills(rng, Vector2(492, 397), .91, false)
			_boat(483, 402, 1.06, GILT, true)
			_hills(rng, Vector2(942, 191), 1.)
			_pavilion(Vector2(955, 200), INDIGO)
			_boat(133, 502, .78, PAPER)
			_village(rng, Vector2(882, 465), 4)
		5:
			_hills(rng, Vector2(550, 472), .81)
			for base: Vector2 in [Vector2(546, 479), Vector2(969, 380)]:
				draw_set_transform(base, 0., Vector2.ONE * .92)
				_wheel(Vector2.ZERO)
			draw_set_transform(Vector2.ZERO)
			for i in 4:
				var p := Vector2(277 + i * 25, 264 - i % 2 * 8)
				_woodcut(
					[p - Vector2(23, 0), p - Vector2(0, 30), p + Vector2(23, 0)], PAPER, INDIGO
				)
			_village(rng, Vector2(312, 276), 4)
			_pavilion(Vector2(115, 170), VERMILION)
			if reverse:
				_village(rng, Vector2(943, 168), 6)
		6:
			_hills(rng, Vector2(940, 221), .93)
			_boat(953, 230, 1., Color("6296aa"))
			_boat(805, 508, .79, INDIGO)
			_boat(701, 282, .65, PAPER)
			_village(rng, Vector2(364, 379), 4)
		7:
			_hills(rng, Vector2(943, 162), .88)
			draw_set_transform(Vector2(951, 182), 0., Vector2.ONE * 2.1)
			_tower(Vector2.ZERO)
			draw_set_transform(Vector2.ZERO)
			_boat(967 if reverse else 114, 360 if reverse else 186, .68, GILT)
			_boat(516, 265, .8, PAPER)
			_boat(977, 468, .78, PAPER)
			_village(rng, Vector2(532, 407), 6)
			_village(rng, Vector2(118, 476), 5)


func _hills(rng: RandomNumberGenerator, base: Vector2, factor: float, sun := true) -> void:
	draw_set_transform(base, 0., Vector2.ONE * factor)
	if sun:
		draw_circle(
			Vector2(37, -63),
			19,
			Color(RUST.lerp(Color(PALETTES[leaf][1]), .19), .85),
			true,
			-1,
			true
		)
	for i in 3:
		_ridge(rng, Vector2((i - 1) * 51, i * 3), rng.randf_range(29., 51.), leaf == 3)
	for i in 3:
		var p := Vector2(-86 + i * 19, -60 + 9 * sin(i * 5.))
		draw_polyline(
			[p - Vector2(7, 5), p, p + Vector2(4, -4), p + Vector2(9, -5)], INK, 1.6, true
		)
	for i in 16:
		var x := (i - 7.5) * 13
		_pine(Vector2(x, rng.randf_range(2., 12.)), rng.randf_range(11., 26.))
	draw_set_transform(Vector2.ZERO)


func _village(rng: RandomNumberGenerator, base: Vector2, count: int) -> void:
	var span := count * 8
	for side in [-1, 1]:
		for j in 4:
			_pine(
				base + Vector2(side * (span + 4 + j * 6), rng.randf_range(-3, 5)),
				rng.randf_range(15, 37)
			)
	for i in count:
		_house(base + Vector2(7 - span + i * 16, rng.randf_range(-3, 2)), rng.randf_range(13, 21))
	_water(base.x, base.y + 6, count * 26)


func _channels(rng: RandomNumberGenerator) -> void:
	var river := Color(PALETTES[leaf][0])
	# Print each contour over ALL the branches so the confluences are open.
	for line in [[36., INK], [32., PAPER], [28., river], [21., river.lightened(.23)], [15., river]]:
		for stream in _rivers:
			draw_polyline(stream, line[1], line[0], true)
	for i in _rivers.size():
		var stream := _rivers[i]
		for j in range(3, stream.size() - 3, 3):
			var v := stream[j].direction_to(stream[j + 1])
			var p := stream[j] + v.orthogonal() * rng.randf_range(-10., 10.)
			draw_line(p, p + v * rng.randf_range(4., 11.), Color(PAPER, .6), 1., true)
	if route.size() > 1 and next >= 0:
		draw_polyline(route, Color(INK, .85), 8., true)
		draw_polyline(route, Color("ffcb63"), 5., true)
		# Each arrow belongs halfway between a landing and its time marks.
		# A fixed distance along the whole route could obscure a white dot.
		for i in _directions:
			var stream := _rivers[i]
			var direction: int = _directions[i]
			for f in [.28, .72]:
				var j := roundi(f * (stream.size() - 1))
				var v := stream[j - direction].direction_to(stream[j + direction])
				var wing := v.orthogonal() * 8.
				var p := stream[j] - v * 6.
				draw_colored_polygon([p + wing, p + v * 14, p - wing, p + v * 4], Color("ffe799"))
	for i in _rivers.size():
		var stream := _rivers[i]
		var middle := stream.size() / 2
		var v := stream[middle - 1].direction_to(stream[middle + 1])
		var ticks: int = _reaches[i][2]
		for j in ticks:
			var p := stream[middle] + v * (j * 13 - (ticks - 1) * 6.5)
			draw_circle(p, 5.8, INK, true, -1., true)
			draw_circle(p, 4., PAPER, true, -1., true)


func _outlet_name() -> String:
	if not outlet_label.is_empty():
		return outlet_label
	if returning or (not reverse and leaf == PLATES.size() - 1 and itinerary.is_empty()):
		return "入船坞"
	return "上游" if reverse else "下游"


func _seal(p: Vector2, glyph: String, buy: bool) -> void:
	var ink := Color("185c58") if buy else RUST
	if glyph == "":
		ink = Color("86745e")
		glyph = "尽" if buy else "满"
	if buy:
		draw_circle(p, 15., ink, true, -1, true)
		draw_circle(p, 13.5, Color(PAPER, .72), false, 1., true)
	else:
		draw_rect(Rect2(p - Vector2(14, 14), Vector2(28, 28)), ink)
		draw_rect(Rect2(p - Vector2(12, 12), Vector2(24, 24)), Color(PAPER, .72), false, 1.)
	_label(p + Vector2(0, 8), glyph, 21, PAPER, 29)


func _letter(p: Vector2) -> void:
	var envelope := Rect2(p - Vector2(15, 10), Vector2(30, 20))
	draw_rect(envelope, Color("ffcd6c"))
	draw_rect(envelope, INK, false, 2.)
	draw_polyline([p - Vector2(15, 9), p + Vector2(0, 2), p + Vector2(15, -9)], INK, 2., true)
	draw_circle(p + Vector2(0, 1), 4., RUST, true, -1., true)


func _pennant(p: Vector2) -> void:
	draw_line(p, p - Vector2(0, 39), INK, 3., true)
	draw_circle(p - Vector2(0, 40), 3., GILT, true, -1., true)
	_woodcut(
		[
			p - Vector2(0, 35),
			p + Vector2(30, -33),
			p + Vector2(21, -23),
			p + Vector2(30, -15),
			p - Vector2(0, 16)
		],
		RUST
	)
	draw_circle(p + Vector2(10, -25), 4.5, PAPER, true, -1., true)


func _wharf(i: int) -> void:
	var p := nodes[i]
	var box := _name_box(i)
	var chosen := i == next
	var at_home := i == stop
	var outlet := i == OUTLET
	var badge: Dictionary = {} if outlet or _badges.is_empty() else _badges[i]
	var tint := VERMILION if chosen or at_home or outlet else INDIGO
	var toward := p.direction_to(_captions[i])
	var half := box.size * .5 / toward.abs().max(Vector2(.01, .01))
	var shore := _captions[i] - toward * minf(half.x, half.y)
	draw_line(p, shore, FADED, 1.6, true)
	if chosen or at_home:
		draw_circle(p, 33., Color(GILT, .37), true, -1., true)
		draw_circle(p, 31., RUST, false, 2.5, true)
		draw_circle(p, 28., PAPER, false, 2., true)
		draw_line(box.position + Vector2(4, 36), box.end - Vector2(4, 0), tint, 2., true)
	draw_circle(p + Vector2(1, 4), 23., Color(INK, .42), true, -1., true)
	draw_circle(p, 23., INK, true, -1., true)
	draw_circle(p, 21., Color("dbac62") if chosen else PAPER, true, -1., true)
	draw_circle(p, 18., tint, true, -1., true)
	if outlet:
		_label(p + Vector2(0, 9), "渡", 23, PAPER, 36)
		_label(_captions[i] + Vector2(0, 9), _outlet_name(), 26, RUST, box.size.x, true)
		return
	if badge.is_empty():
		_label(p + Vector2(0, 8), str(i + 1), 21, PAPER, 36)
		_label(_captions[i] + Vector2(0, 9), names[leaf * 10 + i], 25, tint, box.size.x, true)
		return
	if badge.visited:
		draw_circle(p, 15., PAPER, true, -1., true)
	_label(p + Vector2(0, 8), str(i + 1), 21, tint if badge.visited else PAPER, 36)
	if badge.done:
		draw_circle(p + Vector2(15, 15), 5., GILT, true, -1., true)
		draw_circle(p + Vector2(15, 15), 5., INK, false, 1.3, true)
	if badge.tale:
		_pennant(_post(i))
	if badge.order:
		_letter(_envelope(i))
	if badge.fair != "":
		var at := p + Vector2(0, 32 if toward.y > .1 else 35)
		_woodcut(
			[
				at - Vector2(26, 12),
				at + Vector2(26, -12),
				at + Vector2(26, 8),
				at + Vector2(22, 12),
				at + Vector2(-22, 12),
				at + Vector2(-26, 8),
			],
			VERMILION,
			INK
		)
		_label(at + Vector2(0, 7), badge.fair, 19, PAPER, 46)
	var title := names[leaf * 10 + i]
	_label(_captions[i] + Vector2(-34, 9), title, 25, tint, box.size.x - 66, true)
	_seal(_captions[i] + Vector2(box.size.x * .5 - 49, 0), badge.buy, true)
	_seal(_captions[i] + Vector2(box.size.x * .5 - 16, 0), badge.sell, false)
