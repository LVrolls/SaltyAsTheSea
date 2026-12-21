extends RefCounted
## Wreck station. The gauge previews only the printed range, never the hidden roll.
const Brass = preload("res://ui/wreck_brass.gd")
const Station = preload("res://ui/dive_brass.gd")
const Wax = preload("res://ui/pilot_stamp.gd")
const Art = preload("res://ui/dive_art.gd")
const BRASS := Color("bd8545")
const HONEY := Color("f2c276")
const LIGHT := Color("ffedbf")
const INK := Color("122e30")
const RED := Color("9a3522")
const CELADON := Color("a9e6ce")
const CORAL := Color("ffa17f")
const CREAM := Color("fae9be")
const SLOTS := [Vector2(74, 158), Vector2(602, 158), Vector2(338, 563)]
const HUB := Vector2(1320, 274)
var art := Art.new()
var fittings := Brass.new()
var _swing: Tween
var _session := 0
var _steps := 0
var _target := -1
var _needle := 0.
var _pulse := 0.


func _advance(h, d) -> void:
	# Only the brass pointer swings. Printed values and hits are current even
	# if the player makes a second choice before the pointer has settled.
	var same: bool = _session == d.get_instance_id()
	var step: int = d.actions.size()
	if same and _steps == step and _target == d.oxygen:
		return
	if _swing and _swing.is_valid():
		_swing.kill()
	var previous := _needle
	_pulse = 0.
	_needle = float(d.oxygen)
	if same and step == _steps + 1 and not d.done and h.is_inside_tree():
		_needle = previous
		_swing = h.create_tween()
		_swing.tween_method(_tick.bind(h, previous, float(d.oxygen)), 0., 1., .32)
	_target = d.oxygen
	_steps = step
	_session = d.get_instance_id()


func _tick(t: float, h, old: float, now: float) -> void:
	_needle = lerpf(old, now, smoothstep(0., 1., t))
	_pulse = sin(PI * t)
	h.queue_redraw()


func _ring(h, p: Vector2, radius: float, c: Color, w: float = 1.) -> void:
	h.draw_arc(p, radius, 0, TAU, 128, c, w, true)


func _stud(h, p: Vector2, r: float = 5.) -> void:
	h.draw_circle(p + Vector2(0, 1.2), r + 1, Color("261609"), true, -1, true)
	h.draw_circle(p, r, BRASS, true, -1, true)
	h.draw_arc(p, r - .75, 3., 5.3, 16, LIGHT, 1.5, true)
	var delta := Vector2(.65, -.49) * r
	h.draw_line(p - delta, p + delta, Color("5d3b22"), 1.5, true)


func _coin(h, p: Vector2, t: String, colour: Color = INK) -> void:
	h.draw_circle(p + Vector2(1, 5), 31, Color("140e0abf"), true, -1, true)
	h.draw_circle(p, 31, Color("5a3316"), true, -1, true)
	h.draw_circle(p, 29, BRASS, true, -1, true)
	h.draw_circle(p, 24, colour, true, -1, true)
	_ring(h, p, 27, LIGHT, 2)
	_ring(h, p, 21, HONEY)
	h._type(p.x - 19, p.y + 10, t, 28, LIGHT, 38, 1, true)


func _dial(h, d, preview: Dictionary) -> void:
	var p := HUB
	Station.pipe(h, p)
	h.draw_circle(p + Vector2(4, 11), 174, Color("041013cb"), true, -1, true)
	for layer in [
		[173, "311c0d"],
		[170, "91603a"],
		[166, "c9955c"],
		[162, "9c643b"],
		[147, "462b15"],
		[144, "d6a660"],
		[139, "372419"],
		[133, "b69258"],
		[130, "f4dfae"]
	]:
		h.draw_circle(p, layer[0], Color(layer[1]), true, -1, true)
	for radius in [169, 165, 149, 142, 132]:
		h.draw_arc(p, radius, PI * .89, PI * 1.80, 85, LIGHT, 2, true)
		h.draw_arc(p, radius, -.44, 2., 85, Color("583117"), 2, true)
	for i in 10:
		_stud(h, p + Vector2.from_angle(TAU * i / 10) * 155, 5.7)
	for i in 84:
		var a := TAU * i / 84
		var pos := p + Vector2.from_angle(a) * (116 + fmod(i * 33.17, 13))
		h.draw_line(pos, pos + Vector2(1.3, 1.1), Color("67421933"), 1, true)
	var zero := PI * .75
	var step := PI / 8.
	_ring(h, p, 125, BRASS)
	_ring(h, p, 119, INK, 1.5)
	for i in 12:
		var angle := zero + step * i
		var tint := RED if i < 3 else Color("237563")
		h.draw_arc(
			p,
			113,
			angle + .013,
			angle + step - .013,
			16,
			tint if i < d.oxygen else Color("baa584"),
			8,
			true
		)
	for i in 49:
		var unit := Vector2.from_angle(zero + step * i * .25)
		h.draw_line(
			p + unit * 106,
			p + unit * (94 if i % 4 == 0 else 100),
			INK,
			2 if i % 4 == 0 else 1,
			true
		)
	if preview:
		var low := maxf(0., d.oxygen - preview.high)
		var high := maxf(0., d.oxygen - preview.low)
		h.draw_arc(p, 122, zero + low * step - .025, zero + high * step + .025, 36, RED, 5, true)
		for v in [low, high]:
			h._diamond(p + Vector2.from_angle(zero + v * step) * 122, 6, RED)
	var u := Vector2.from_angle(zero + clampf(_needle, 0., 12.) * step)
	var n := u.orthogonal()
	for offset in [Vector2(2, 4), Vector2.ZERO]:
		var base: Vector2 = p + offset
		var col := INK if offset == Vector2.ZERO else Color("36190852")
		h.draw_colored_polygon([base + u * 117, base - n * 4, base - u * 25, base + n * 4], col)
		h.draw_circle(base - u * 22, 8, col, true, -1, true)
	h.draw_line(p, p + u * 114, RED, 2, true)
	_stud(h, p, 10)
	for i in 13:
		var xy := p + Vector2.from_angle(zero + i * step) * 80
		if absf(i - _needle) < .43:
			h.draw_circle(xy, 15, Color("f4dfae"), true, -1, true)
		h._type(xy.x - 18, xy.y + 7, str(i), 19, RED if i <= 2 else INK, 36, 1, true)
	h._type(p.x - 57, p.y + 53, "余 气", 19, INK, 114, 1, true)
	h._type(
		p.x - 60, p.y + 101, str(maxi(d.oxygen, 0)), 44, RED if d.oxygen <= 3 else INK, 120, 1, true
	)


func _card(h, d, i: int) -> void:
	var card: Dictionary = d.cards[i]
	var id := "dive_%d" % i
	var p: Vector2 = SLOTS[i]
	var r := Rect2(p, Vector2(436, 208))
	var plate := Rect2(p - Vector2(13, 13), Vector2(462, 347))
	var allowed: bool = d.can_act(str(i))
	var over: bool = allowed and h.hover == id
	if allowed:
		h.hits[id] = plate.grow(10)
	if over:
		r.position.y -= 7
		plate.position.y -= 7
		p.y -= 7
	var colour: Color = {
		"light": Color("24615b"), "chest": Color("6e3e21"), "seal": RED, "relic": Color("583563")
	}[card.kind]
	h._box(
		Rect2(plate.position + Vector2(4, 14), plate.size), Color("040e13b8"), Color.TRANSPARENT, 12
	)
	h._box(
		Rect2(plate.position + Vector2(0, 6), plate.size), Color("56331b"), Color("251711"), 11, 2
	)
	h._box(plate, Color("a37143"), LIGHT if over else BRASS, 11, 3)
	h._box(plate.grow(-4), Color("fff0cb") if over else CREAM, Color("5f3820"), 8, 2)
	h._box(plate.grow(-9), Color.TRANSPARENT, BRASS, 5)
	h.draw_texture_rect(Station.GRAIN, plate.grow(-10), false, Color("f5d0920e"))
	h.draw_rect(r.grow(2), INK)
	art.draw(h, r, d.profile, i, over, card)
	if not allowed:
		h.draw_rect(r, Color("0c253db9"))
		h._center(r, "余气不足", 29, LIGHT, true)
		colour = INK
	elif _pulse > 0. and d.lit:
		h.draw_rect(r, Color(1., .9, .5, _pulse * .21))
	_coin(h, p + Vector2(13, 14), str(i + 1), colour)
	if card.mark or card.relic:
		var label := "信物" if card.relic else "封印"
		var x := p.x + 342
		h._box(Rect2(x, p.y - 4, 83, 43), colour, HONEY, 3, 2)
		h._type(x, p.y + 26, label, 21, LIGHT, 83, 1, true)
	h._type(p.x + 12, p.y + 249, card.title, 29, INK, 152, 0, true)
	h._type(p.x + 173, p.y + 247, card.hint, 19, Color("655437"), 249, 2)
	h._line(p.x + 13, p.y + 263, 410, Color("b99259"))
	var expense := str(card.low) if card.low == card.high else "%d–%d" % [card.low, card.high]
	var risk: Color = [Color("1a5c51"), RED, RED][card.risk]
	h._type(p.x + 12, p.y + 303, "耗气 " + expense, 23, risk, 131, 0, true)
	h._type(p.x + 143, p.y + 302, ["稳妥", "有险", "禁入"][card.risk], 20, risk, 52, 1, true)
	h._diamond(p + Vector2(215, 294), 4, BRASS)
	h._type(p.x + 233, p.y + 303, "宝 +%d" % card.value, 23, RED, 81, 1, true)
	h._type(p.x + 321, p.y + 302, "负重 +%d" % card.weight, 20, INK, 105, 2)


func _depth(h, d, wreck: Dictionary) -> void:
	fittings.helmet(h, Vector2(178, 660))
	h._type(66, 791, "已探 %d / 7 层" % d.depth, 24, LIGHT, 225, 1, true)
	for i in 7:
		var p := Vector2(79 + 33 * i, 826)
		h.draw_circle(p, 11, Color("091b1d"), true, -1, true)
		_ring(h, p, 10, BRASS, 2.)
		if i < d.depth:
			h.draw_circle(p, 8, HONEY, true, -1, true)
	h._type(53, 873, "探完七层自动上浮", 19, CELADON, 250, 1)
	fittings.relic(h, Vector2(940, 610), d.profile, true, .93)
	h._type(821, 708, wreck.relic, 24, LIGHT, 238, 1, true)
	for i in 2:
		var center := Vector2(904 + 72 * i, 758)
		h.draw_circle(center, 29, Color("091b1d"), true, -1, true)
		_ring(h, center, 28, BRASS, 2)
		if i < d.marks:
			Wax.draw(h, center, 0)
		else:
			h._type(center.x - 24, center.y + 7, "印", 22, Color("b7a880"), 48, 1, true)
	h._type(819, 826, "封印 %d / 2" % d.marks, 21, HONEY, 242, 1, true)
	var status := "集齐后信物只现一次"
	if d.depth >= 5 + d.marks:
		status = "来不及集齐封印了"
	if d.marks == 2:
		status = "信物已到手，记得上浮" if d.relic else "已错过信物"
		for c in d.cards:
			if c.relic:
				status = "就在船长室，仅此一次"
	h._type(819, 872, status, 19, CELADON, 242, 1)


func _equipment(h, d, peek: Dictionary, practice: bool) -> void:
	var warning := "余气归零自动上浮，透支则失去全部。"
	var closed: bool = not (d.can_act("0") or d.can_act("1") or d.can_act("2"))
	if closed:
		warning = "余气不足，先补气或上浮。" if d.can_act("tool") else "余气不足，请上浮。"
	h._type(1100, 491, warning, 21, CORAL if closed else CREAM, 440, 1, true)
	var hint := "本次下潜只能用一件工具"
	var lamp := "照清耗气   Q"
	var pump := "气泵 +3 气   E"
	var light_note := "本层选舱多得 2 宝"
	var pump_note := "最多补至 12 格"
	if not d.tools:
		var used_lamp: bool = "lamp" in d.actions
		hint = "本次已用提灯，不能再补气" if used_lamp else "本次已用气泵，不能再照明"
		lamp = "提灯已用" if used_lamp else "提灯停用"
		pump = "气泵停用" if used_lamp else "气泵已用"
		light_note = "+2 宝已计入牌面" if d.lit else ""
		pump_note = ""
	elif closed:
		light_note = "余气不足，无法选舱"
		if not d.can_act("tool"):
			pump_note = "补气仍不足"
	elif d.oxygen == 12:
		pump_note = "余气已满，暂不可用"
	else:
		pump = "气泵 +%d 气   E" % mini(3, 12 - d.oxygen)
	h._type(1112, 533, hint, 21, HONEY, 416, 1, true)
	h._button("dive_lamp", Rect2(1112, 553, 200, 58), lamp, d.can_act("lamp"), "chosen", 21)
	h._button("dive_tool", Rect2(1328, 553, 200, 58), pump, d.can_act("tool"), "chosen", 21)
	h._type(1112, 644, light_note, 19, CELADON, 200, 1)
	h._type(1328, 644, pump_note, 19, CELADON, 200, 1)
	h._line(1112, 668, 416)
	h._type(1113, 711, "已获 %d 宝" % d.haul, 28, LIGHT.lerp(HONEY, _pulse), 197, 0, true)
	h._type(1315, 711, "负重 %d" % d.weight, 26, LIGHT, 212, 2, true)
	var bonus: int = d.offer()
	var value_note := "每 5 宝换 1 银，最多 4 银"
	if bonus:
		value_note = "每 5 宝换 1 银   ·   现值 %d 银，交信 +%d 银" % [d.loot, bonus]
	h._type(
		1113, 753, value_note, 21 if bonus else 19, HONEY if bonus else CELADON, 416, 0, bonus > 0
	)
	var load_note := "负重每满 3 多耗 1 气，已计入牌面"
	var drag := 0
	if peek and d.depth + 1 < d.MAX_DEPTH and peek.low < d.oxygen:
		drag = floori((d.weight + peek.weight) / 3.) - floori(d.weight / 3.)
	if bonus:
		load_note = "仅限本层，进任一舱就放弃交信酬金。"
	elif drag:
		load_note = "选此舱后负重 %d，下层起再多耗 %d 气" % [d.weight + peek.weight, drag]
	h._type(1113, 791, load_note, 19, CORAL if drag or bonus else CELADON, 416)
	var verb := "上浮  ·  带回 %d 银%s    空格" % [d.loot, "和信物" if d.relic else ""]
	if practice:
		verb = "结束试潜    空格"
	if bonus:
		verb = (
			("上浮交信  ·  试算 %d 银    空格" if practice else "上浮交信  ·  共 %d 银    空格") % (d.loot + bonus)
		)
	h._button(
		"dive_surface",
		Rect2(1112, 839, 416, 85),
		verb,
		true,
		"chosen" if practice else "action",
		25
	)


func _receipt(h, d, wreck: Dictionary, practice: bool) -> void:
	Station.clipboard(h)
	var result := "气尽失手" if d.lost else ("已上浮交信" if d.posted else "平安上浮")
	var outcome := "未带回" if not d.relic else ("练习中寻回" if practice else "已寻回")
	var keep := "已入账" if d.loot else ("打捞物尽失" if d.lost else "不足 5 宝")
	if practice:
		keep = "练习不入账"
	var heading: String = "练 习 回 执" if practice else "打 捞 回 执"
	h._type(347, 213, heading, 43, INK, 455, 0, true)
	h._type(807, 208, "%s   ·   已探 %d 层" % [wreck.title, d.depth], 25, RED, 438, 2, true)
	h._line(347, 245, 900)
	h._line(347, 251, 900)
	var print_area := Rect2(352, 297, 341, 163)
	h.draw_rect(print_area.grow(6), INK, false, 2.)
	h.draw_rect(print_area.grow(2), BRASS, false, 2.)
	art.draw(h, print_area, d.profile, 0, false, {"kind": "relic"})
	h._type(347, 522, wreck.relic, 31, RED, 351, 1, true)
	var story: String = (
		wreck.get("ending", "") if d.relic and not practice else wreck.get("text", "")
	)
	h._wrap(352, 573, story, 21, INK, 340)
	h.draw_line(Vector2(728, 287), Vector2(728, 670), Color("ac8651"), 1.5, true)
	h._type(769, 329, result, 32, RED if d.lost else INK, 468, 0, true)
	h._type(769, 379, d.log, 21, INK, 479, 0)
	var labels := ["打捞", "信物", "银币"]
	var haul := "%d 宝折 %d 银" % [d.haul, d.loot - int(d.posted)]
	if d.posted:
		haul += "   ·   交信 +1 银"
	var amounts := [haul, outcome, "%d 银   ·   %s" % [d.loot, keep]]
	for i in 3:
		var y := 466 + 87 * i
		h._type(768, y, labels[i], 23, INK, 123, 0, true)
		h._type(893, y, amounts[i], 26, RED, 350, 2, true)
		h._line(767, y + 22, 480)
	h.draw_set_transform(Vector2(1203, 317), -.22, Vector2.ONE * 1.62)
	Wax.draw(h, Vector2.ZERO, 0 if d.lost else 1)
	h.draw_set_transform(Vector2.ZERO)
	h._line(347, 705, 900)
	if practice:
		h._button("dive_retry", Rect2(406, 747, 382, 78), "再潜一次    Enter", true, "action", 24)
		h._button("dive_back", Rect2(812, 747, 382, 78), "回手记    Esc", true, "chosen", 24)
	else:
		h._button("dive_back", Rect2(518, 747, 564, 78), "回手记    Enter", true, "action", 25)


func draw(h, d, wreck: Dictionary, practice: bool) -> void:
	_advance(h, d)
	art.draw_table(h, Rect2(0, 0, 1600, 1000), d.profile)
	if d.done:
		_receipt(h, d, wreck, practice)
		return
	h._type(62, 82, wreck.title, 43, LIGHT, 403, 0, true)
	h._type(481, 77, d.profile_hint, 22, CELADON, 261, 0, true)
	h._type(762, 77, "打捞练习   ·   不计收益" if practice else "沉船打捞", 23, HONEY, 280, 2, true)
	h._button("dive_back", Rect2(1337, 28, 198, 53), "回手记   Esc", true, "quiet", 19)
	var peek: Dictionary = {}
	for i in 3:
		_card(h, d, i)
		if h.hover == "dive_%d" % i and d.can_act(str(i)):
			peek = d.cards[i]
	_depth(h, d, wreck)
	_dial(h, d, peek)
	_equipment(h, d, peek, practice)
	var line: String = d.log
	if not d.actions:
		line = "点选一舱下潜。集齐两枚封印，可交信或进船长室找%s。" % wreck.relic
	if peek and d.offer():
		var silver := mini(d.MAX_LOOT, floori((d.haul + peek.value) / float(d.SILVER)))
		var relic: String = "和" + wreck.relic if peek.relic else ""
		line = "进%s后上浮，可带回 %d 银%s。" % [peek.title, silver, relic]
		if peek.risk:
			line += "若透支，打捞物尽失。"
	elif not peek.is_empty() and peek.risk == 1:
		line = "这一舱可能透支。失手会丢掉本次的全部打捞物。"
	elif h.hover == "dive_lamp" and d.can_act("lamp"):
		line = "看清本层三舱的耗气，选中一舱多得 2 宝。"
	elif h.hover == "dive_surface":
		line = "上浮就结束本次练习。" if practice else "上浮后本航不能再潜这艘船。"
		if d.offer():
			line = "上浮交信，这次就不能再找%s。" % wreck.relic
	elif h.hover == "dive_back":
		line = "离开练习，本次进度不保留。" if practice else "可续潜，靠港结算前记得上浮。"
	h._type(63, 958, line, 22, LIGHT, 985, 1, true)
