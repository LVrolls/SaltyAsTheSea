extends RefCounted
## Only the lookout's public names are supplied to the landing book.
const Tales = preload("res://game/archipelago.gd")
const Cut = preload("res://game/seal_art.gd")
var names: Array[String] = []
var active := 0
var response := ""
var question := ""
var leaf := 0
var directions: Array[String] = []
var tickets: Array[Dictionary] = []
var asking := false
var _g


func open(g) -> void:
	_g = g
	names.clear()
	active = 0
	response = ""
	leaf = 0
	asking = false
	var port: String = g.nav.port
	if port == "":
		port = g.story.supplied.back() if not g.story.supplied.is_empty() else "白帆港"
	tickets = _notices(port)
	directions = _lines(tickets)
	for sight in g.nav.sightings:
		if (
			(sight.name != "白帆港" or g.nav.port == sight.name)
			and not Tales.inspect(sight.name, g.story.islands, g.v).is_empty()
			and sight.name not in names
		):
			names.append(sight.name)
	g.modal = "shore"
	g.flight.stop()
	g.hud.clear_hover()
	g._refresh(false)


# Port-to-port directions from pilots, never offsets from the actual boat.
# A player can only ask at the most recent port of call, or their home port.
static func sailings(port: String) -> Array[String]:
	return _lines(_notices(port))


static func _lines(notices: Array[Dictionary]) -> Array[String]:
	var result: Array[String] = []
	for notice in notices:
		result.append(notice.line)
	return result


static func _notices(port: String) -> Array[Dictionary]:
	const Atlas = preload("res://game/atlas.gd")
	var at := Atlas.site(port)
	var results: Array[Dictionary] = []
	if at.is_empty() or at.type != "port":
		return results
	var options: Array[Dictionary] = []
	for site in Atlas.sites():
		if site.type != "port" or site.name == port:
			continue
		var delta: Vector2 = site.at - at.at
		if delta.length() <= 17.5:
			options.append({"name": site.name, "delta": delta})
	options.sort_custom(func(a, b): return a.delta.length_squared() < b.delta.length_squared())
	for site in options:
		var words := PackedStringArray()
		var lengths: Array[int] = []
		for axis in 2:
			var value: float = site.delta[axis]
			if absf(value) < .5:
				continue
			var compass: String = ["东", "南"][axis] if value > 0 else ["西", "北"][axis]
			var miles := maxi(1, roundi(absf(value)))
			words.append("往%s约%d里" % [compass, miles])
			if miles > 3 and not lengths.has(miles):
				lengths.append(miles)
		(
			results
			. append(
				{
					"from": port,
					"lengths": lengths,
					"to": site.name,
					"line": "%s出港，%s，到%s。" % [port, "，再".join(words), site.name],
				}
			)
		)
	return results


func action(id: String) -> void:
	if id == "back":
		_g.modal = ""
		_g.hud.clear_hover()
		_g._refresh(false)
		return
	var persist := false
	if id in ["shore_prev", "shore_next"] and names.size() > 1:
		active = posmod(active + (-1 if id == "shore_prev" else 1), names.size())
		response = ""
	elif id in ["take_course0", "take_course1", "take_course2"] and asking and tickets:
		var n := posmod(leaf, ceili(tickets.size() / 3.)) * 3 + int(id[-1])
		if n >= tickets.size():
			return
		# Only the signed directions cross to the ruler. No coordinates or fixes.
		_g.modal = ""
		_g.hud.hits.clear()
		_g.hud.clear_hover()
		_g.ruler.open(false, tickets[n])
		return
	elif id == "ask" and not directions.is_empty():
		asking = not asking
		leaf = 0
	elif id == "leads":
		leaf += 1
	elif id in ["shore0", "shore1"] and not names.is_empty() and response == "":
		var who := names[active]
		question = Tales.inspect(who, _g.story.islands, _g.v).body
		response = Tales.choose(who, int(id[-1]), _g.story.islands, _g.v)
		if response != "":
			asking = false
			leaf = 0
			persist = true
			_g.story.note(who + " · " + response)
			_g.message = response.get_slice("\n", 0).left(30)
			_g.sound.play("press")
	_g.hud.hits.clear()
	_g._refresh(persist)


func input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE, KEY_S:
				action("back")
			KEY_Q:
				action("ask")
			KEY_1, KEY_2:
				action("shore%d" % (e.keycode - KEY_1))
			KEY_LEFT:
				action("shore_prev")
			KEY_RIGHT:
				action("shore_next")
	elif e is InputEventMouseMotion:
		_g.hud.point(e.position)
	elif e is InputEventMouseButton and e.pressed and not e.double_click:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			action("back")
		elif e.button_index == MOUSE_BUTTON_LEFT:
			action(_g.hud.hit(e.position))


func draw(h) -> void:
	h.draw_rect(Rect2(0, 0, 1600, 1000), Color("100a0773"))
	h._slip(Rect2(172, 129, 1256, 735))
	h._button("back", Rect2(1167, 173, 197, 53), "回船   S", true, "quiet")
	var data: Dictionary = (
		{} if names.is_empty() else Tales.inspect(names[active], _g.story.islands, _g.v)
	)
	var title: String = "沿岸传闻" if data.is_empty() else data.title
	h._type(240, 218, title, 32, h.INK, 885, 0, true)
	h._line(238, 249, 1129)
	var tint := Color("87301d")
	var kind: String = "" if names.is_empty() else _g.Atlas.site(names[active]).type
	var cut: int = {"port": 2, "beast": 5, "ruin": 1, "fish": 4, "storm": 7, "pirate": 6}.get(
		kind, 3
	)
	h.draw_texture_rect(Cut.FILES[cut], Rect2(258, 302, 228, 228), false, tint)
	var body: String = "瞭望台没看见岸。找船工问问路。" if data.is_empty() else data.body
	h._wrap(536, 321, body if response.is_empty() else question, 24, h.INK, 799)
	if response != "":
		var clue := response.get_slice("\n", 1)
		h._wrap(536, 451, response.get_slice("\n", 0), 22, tint, 798)
		if (
			clue != ""
			and not Tales.leads(_g.story.islands).any(func(line): return line.ends_with(clue))
		):
			h._wrap(536, 538, clue, 22, h.INK, 798)
	elif not data.is_empty():
		for i in data.choices.size():
			h._button(
				"shore%d" % i,
				Rect2(536 + i * 418, 472, 402, 70),
				str(i + 1) + "  " + data.choices[i],
				data.enabled[i],
				"chosen",
				20
			)
		if data.done:
			h._type(536, 512, "已办妥", 22, tint, 750, 0, true)
	if names.size() > 1:
		h._button("shore_prev", Rect2(245, 544, 95, 40), "上处", true, "quiet", 17)
		h._button("shore_next", Rect2(381, 544, 95, 40), "下处", true, "quiet", 17)
	h._line(236, 604, 1127)
	h._type(246, 653, "船工指路" if asking else "岛上听来的消息", 22, tint, 500, 0, true)
	if not directions.is_empty():
		h._button(
			"ask",
			Rect2(890, 618, 228, 51),
			"看传闻   Q" if asking else "向船工问路   Q",
			true,
			"chosen",
			18
		)
	var leads := directions if asking else Tales.leads(_g.story.islands)
	if leads.is_empty():
		h._type(247, 710, "打听到的地名记在这里。方位要自己画。", 21, h.INK, 969)
	else:
		var count := ceili(leads.size() / 3.)
		var first := posmod(leaf, count) * 3
		for i in range(first, mini(first + 3, leads.size())):
			var y := 705 + 46 * (i - first)
			h._type(248, y, leads[i], 21, h.INK, 882 if asking else 1103)
			if asking:
				h._button(
					"take_course%d" % (i - first),
					Rect2(1158, y - 28, 195, 39),
					"带去量图",
					true,
					"chosen",
					17
				)
		if count > 1:
			h._button(
				"leads",
				Rect2(1140, 618, 213, 51),
				"翻页   %d / %d" % [first / 3 + 1, count],
				true,
				"quiet"
			)
