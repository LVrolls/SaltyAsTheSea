extends "res://ui/bookplate.gd"
## Common pointer and keyboard actions for the cover, chart volumes and options.
const HarborSky = preload("res://ui/harbor_sky.gd")
const NUMBERS := ["I", "II", "III"]
var host
var sky := HarborSky.new()
var entry := LineEdit.new()
var hits: Dictionary = {}
var focused := ""
var hover := ""


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = ALL.size
	sky.show_behind_parent = true
	add_child(sky)
	add_child(entry)
	entry.position = Vector2(536, 448)
	entry.size = Vector2(528, 82)
	entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
	entry.max_length = 24
	entry.placeholder_text = "写下船长的名字"
	entry.add_theme_font_override("font", BOOK)
	entry.add_theme_font_size_override("font_size", 32)
	entry.add_theme_color_override("font_color", INK)
	entry.add_theme_color_override("caret_color", RED)
	entry.add_theme_color_override("selection_color", Color("225d61"))
	entry.add_theme_color_override("font_placeholder_color", FAINT)
	entry.add_theme_color_override("font_selected_color", LIGHT)
	for key in ["normal", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("f7e8c9")
		style.border_color = RED if key == "focus" else BRONZE
		style.border_width_bottom = 3
		style.set_content_margin_all(9.)
		entry.add_theme_stylebox_override(key, style)
	entry.text_submitted.connect(
		func(_s):
			if host.screen == "create":
				host.act("start")
	)
	entry.hide()


func changed() -> void:
	hits.clear()
	hover = ""
	entry.visible = host.screen == "create"
	sky.visible = host.game == null and visible
	sky.calm = host.options.values.soft_light
	sky.queue_redraw()
	focused = (
		{
			"title": "continue" if host.latest >= 0 else "new",
			"pause": "resume",
			"library": "slot0",
			"volume": "auto",
			"create": "start",
			"settings": "volume",
			"confirm": "no"
		}
		. get(host.screen, "")
	)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	queue_redraw()


func hit(at: Vector2) -> String:
	for key in hits:
		if hits[key].has_point(at):
			return key
	return ""


func cycle(direction: int) -> void:
	var ids := hits.keys()
	if ids.is_empty():
		return
	focused = ids[posmod(ids.find(focused) + direction, ids.size())]
	hover = ""
	queue_redraw()


func point(at: Vector2) -> void:
	var id := hit(at)
	if hover != id:
		hover = id
		if id != "":
			focused = id
		Input.set_default_cursor_shape(
			Input.CURSOR_POINTING_HAND if id != "" else Input.CURSOR_ARROW
		)
		queue_redraw()


func _active(id: String) -> bool:
	return focused == id and id != ""


func _draw() -> void:
	hits.clear()
	if host.game != null:
		draw_rect(ALL, Color("071b1ec4"))
	elif host.screen != "title":
		draw_rect(ALL, Color("091d21a5"))
	match host.screen:
		"title":
			_title()
		"pause":
			_pause()
		"library", "volume":
			_library()
		"create":
			_create()
		"settings":
			_settings()
		"confirm":
			_confirm()
	if host.note != "":
		var box := Rect2(424, 918, 752, 58)
		_box(box, INK, GOLD, 7, 2)
		_mid(box, host.note, 22, LIGHT, false)
	if focused not in hits and not hits.is_empty():
		focused = hits.keys()[0]


func _menu_line(id: String, r: Rect2, label: String, sub := "") -> void:
	hits[id] = r
	var selected := _active(id)
	var y := r.get_center().y
	if selected:
		var a := r.position
		var b := r.end
		_box(Rect2(a + Vector2(2, 5), r.size), Color("071a1acc"))
		_box(r, CREAM, GOLD, 4, 2)
		draw_texture_rect(WOOD, r.grow(-2), false, Color(.94, .72, .39, .06))
		draw_rect(r.grow(-5), Color("8a5c32b2"), false, 1.)
		var p := Vector2(a.x + 32, y)
		_diamond(p, 10., RED)
		_diamond(p, 4., LIGHT)
		_diamond(Vector2(b.x - 32, y), 5., RED)
	else:
		draw_line(
			Vector2(r.position.x + 40, r.end.y),
			Vector2(r.end.x - 40, r.end.y),
			Color("b8935663"),
			1.,
			true
		)
	var main := r if sub == "" else r.grow_individual(0, 0, 0, -26)
	_mid(main, label, 29 if selected else 26, INK if selected else LIGHT)
	if sub != "":
		_mid(
			Rect2(r.position.x + 24, y + 8, r.size.x - 48, 26),
			sub,
			17,
			FAINT if selected else GOLD,
			false
		)


func _title() -> void:
	_cloth(Rect2(74, 57, 534, 879))
	var mid := 357.
	_compass(Vector2(mid, 177), 63, GOLD)
	_text(Vector2(157, 335), "咸得要死", 93, Color("030a0ac9"), 406, 1, true)
	_text(Vector2(154, 330), "咸得要死", 93, LIGHT, 406, 1, true)
	_text(Vector2(154, 382), "S A L T Y   A S   T H E   S E A", 21, GOLD, 406, 1, true)
	_fillet(Vector2(mid, 419), 180, GOLD)
	var ready: bool = host.latest >= 0
	var y := 460.
	if ready:
		var info: Dictionary = host.slots[host.latest]
		_menu_line(
			"continue",
			Rect2(168, y, 378, 85),
			"继续游戏",
			info.title.left(7) + "   /   " + info.stage + "   /   自动存档"
		)
		y += 89
	else:
		y += 24
	var load_label := "读取存档" if ready else "管理航海册"
	for row in [["new", "开始新游戏"], ["library", load_label], ["settings", "游戏设置"], ["quit", "退出游戏"]]:
		_menu_line(row[0], Rect2(168, y, 378, 71), row[1])
		y += 76. if ready else 83.
	if not ready:
		_fillet(Vector2(mid, 860), 84, GOLD)
	else:
		_diamond(Vector2(mid, 873), 5., GOLD)
	# A small imprint lies on the endpaper, away from the title and controls.
	var imprint: String = (
		"长河入海    /    v" + ProjectSettings.get_setting("application/config/version")
	)
	_box(Rect2(1285, 906, 253, 52), Color("0c2629ed"), BRONZE, 4)
	_mid(Rect2(1285, 906, 253, 52), imprint, 19, LIGHT)


func _pause() -> void:
	_cloth(Rect2(495, 71, 610, 821))
	var info: Dictionary = host.slots[host.active]
	_compass(Vector2(816, 163), 44, GOLD)
	_mid(Rect2(568, 213, 496, 70), "航行暂停", 43, LIGHT)
	_mid(Rect2(571, 287, 490, 39), info.title + "   /   " + info.stage, 21, GOLD)
	_fillet(Vector2(816, 343), 192)
	var y := 367.
	for row in [
		["resume", "继续游戏"],
		["bookmark", "手动存档 · 书签"],
		["library", "读取存档"],
		["settings", "游戏设置"],
		["title", "回到主菜单"],
		["quit", "退出游戏"]
	]:
		_menu_line(row[0], Rect2(611, y, 410, 62), row[1])
		y += 68
	_mid(Rect2(566, 790, 500, 39), "自动存档已开启   ·   F10 返回", 18, GOLD, false)


func _button(id: String, r: Rect2, t: String, accent := false, sz := 23) -> void:
	hits[id] = r
	var active := _active(id)
	var fill := RED if accent else SEA
	_box(Rect2(r.position + Vector2(1, 4), r.size), Color("583619"), Color("57351b"))
	_box(r, fill.lightened(.12) if active else fill, Color("482f1b"), 5, 2)
	_box(r.grow(-5), Color.TRANSPARENT, LIGHT if active else GOLD, 3, 2 if active else 1)
	if active:
		for x in [r.position.x + 17, r.end.x - 17]:
			_diamond(Vector2(x, r.get_center().y), 4, LIGHT)
	_mid(r.grow_individual(-20, 0, -20, 0), t, sz, LIGHT)


func _heading(title: String, desc: String) -> void:
	_paper(Rect2(164, 96, 1272, 794))
	_ribbon(Rect2(246, 83, 80, 157), RED)
	_compass(Vector2(286, 164), 29, LIGHT)
	_text(Vector2(365, 192), title, 48, INK, 739, 0, true)
	_text(Vector2(366, 240), desc, 21, FAINT, 969)
	_rule(274, 238, 1361)


func _date(unix: int) -> String:
	if unix <= 0:
		return ""
	var bias: int = Time.get_time_zone_from_system().bias
	var t := Time.get_datetime_dict_from_unix_time(unix + bias * 60)
	return "%d.%02d.%02d   %02d:%02d:%02d" % [t.year, t.month, t.day, t.hour, t.minute, t.second]


func _entry(i: int, item: Dictionary, volume: bool) -> void:
	var y := 301 + i * 149
	var r := Rect2(239, y, 1122, 129)
	var id: String = host.SOURCES[i] if volume else "slot%d" % i
	var live: bool = item.status == "ok"
	var selectable := live or not volume
	if selectable:
		hits[id] = r
	var on := _active(id)
	_box(Rect2(r.position + Vector2(1, 4), r.size), Color("8d653449"))
	_box(r, Color("faebc9") if on else Color("ecd2a3"), SEA if on else BRONZE, 6, 2)
	draw_rect(r.grow(-6), Color("95643866"), false)
	var badge := Rect2(253, y + 12, 99, 105)
	var shade := SEA if live else (RED if item.status == "bad" else FAINT)
	if live:
		_box(badge, shade, BRONZE, 4, 1)
		draw_texture_rect([SEAL, PEN, SCORE][i], badge.grow(-9), false, CREAM)
	else:
		_mid(badge, NUMBERS[i], 36, shade)
	var title: String = host.NAMES[i] if volume else "第 %d 册   ·   %s" % [i + 1, item.title]
	var line := ""
	var next := ""
	if live:
		line = (
			"%s   /   %s   /   %s   /   手稿 %d 处" % [item.stage, item.detail, item.ship, item.marks]
		)
		if item.pending:
			line += "    /    待摆船"
		next = "读取" if volume else "查看存档"
	elif item.status == "bad":
		line = "这份存档无法读取。" if volume else "自动存档损坏或缺失，请查看书签和备份。"
		next = "" if volume else "检查存档"
	elif volume:
		line = ["暂无存档", "游戏中打开菜单，选择「手动存档」。", "下一次进度变化时保留一份旧档。"][i]
	else:
		title = "第 %d 册   ·   空白航海册" % (i + 1)
		line = "新船长从芦灯渔村出发。"
		next = "开始新游戏"
		if host.retired[i] != "":
			line += "  可取回封存的旧册。"
	_text(Vector2(382, y + 53), title, 28, shade, 530, 0, true)
	_text(Vector2(382, y + 94), line, 20, FAINT, 622 if not volume and i == host.active else 769)
	_text(Vector2(923, y + 51), _date(item.time), 18, FAINT, 226, 2)
	if next != "":
		_mid(Rect2(1155, y + 34, 182, 59), next + "  ›", 22, RED if on else SEA)
	if not volume and live and i == host.active:
		_text(Vector2(919, y + 92), "当前航海册", 18, RED, 230, 2, true)


func _library() -> void:
	var volume: bool = host.screen == "volume"
	if volume:
		_heading(host.slots[host.selected].title, "自动存档随行动更新。书签保留到你亲手替换为止。")
	else:
		_heading("船长航海册", "每位船长各有一张手绘海图。换船、返港或遇险后，手稿都会留下。")
	for i in 3:
		_entry(i, host.versions[i] if volume else host.slots[i], volume)
	if volume and host.selected != host.active:
		_button("retire", Rect2(240, 778, 199, 64), "移入归档", true, 19)
		_text(Vector2(463, 819), "腾出一个空位，旧册可取回。", 20, FAINT, 524)
	elif volume:
		_text(Vector2(248, 819), "回到主菜单后可将本册移入归档。", 20, FAINT, 621)
	_button("back", Rect2(1125, 778, 234, 64), "返回   Esc")


func _create() -> void:
	_paper(Rect2(354, 145, 892, 694))
	draw_texture_rect(PEN, Rect2(728, 181, 144, 121), false, RED)
	_mid(Rect2(400, 302, 800, 76), "新船长签名", 45, INK)
	_mid(
		Rect2(423, 382, 754, 42), "第 %d 册    /    芦灯渔村    /    芦叶舟" % (host.selected + 1), 23, FAINT
	)
	_mid(Rect2(438, 549, 724, 54), "这本航海册单独保存进度和海图。", 21, FAINT, false)
	_button("start", Rect2(824, 634, 262, 72), "开始游戏", true)
	_button("back", Rect2(514, 634, 262, 72), "返回")
	var prev: String = host.retired[host.selected]
	if prev != "":
		_button("undo_retire", Rect2(507, 735, 586, 53), "取回封存的「%s」" % prev, false, 19)
	else:
		_fillet(Vector2(800, 755), 100)


func _confirm() -> void:
	_paper(Rect2(362, 224, 876, 531))
	var p: Dictionary = host.prompt
	_compass(Vector2(800, 311), 44, RED)
	_mid(Rect2(411, 360, 778, 67), p.heading, 39, INK)
	if p.has("target"):
		_compare(p)
	else:
		var lines: PackedStringArray = p.body.split("\n")
		var y := 513 - 19 * (lines.size() - 1)
		for line in lines:
			_text(Vector2(433, y), line, 22, FAINT, 734, 1)
			y += 38
	_button("no", Rect2(522, 611, 245, 70), "取消")
	_button("yes", Rect2(833, 611, 245, 70), p.verb, true)


func _compare(p: Dictionary) -> void:
	var y := 460.
	for row in [["当前", p.before], ["读取", p.target]]:
		var item: Dictionary = row[1]
		var tint := RED if row[0] == "读取" else FAINT
		_text(Vector2(424, y), row[0], 21, tint, 72, 0, true)
		if item.status == "ok":
			var details := "%s  /  %s  /  手稿 %d" % [item.stage, item.detail, item.marks]
			_text(Vector2(503, y), details, 20, INK, 445)
			_text(Vector2(954, y), _date(item.time), 18, tint, 214, 2)
		else:
			_text(Vector2(503, y), "无法读取", 20, RED, 420)
		y += 46
	_rule(530, 422, 1178)
	_text(Vector2(421, 573), p.body, 21, RED, 758, 1, true)


func _rail(id: String, label: String, y: int) -> void:
	var pct: int = host.draft[id]
	var rail := Rect2(425, y - 34, 228, 68)
	hits[id] = rail
	var tint := RED if _active(id) else SEA
	_text(Vector2(252, y + 8), label, 24, INK, 156, 0, true)
	_text(Vector2(672, y + 8), "%d%%" % pct, 21, tint, 77, 2)
	_box(Rect2(420, y - 5, 238, 11), FAINT, GOLD, 5)
	_box(Rect2(422, y - 3, 3 + 2.28 * pct, 7), tint, Color.TRANSPARENT, 3)
	for j in 11:
		var p := Vector2(425 + j * 22.8, y + 10)
		draw_line(p, p + Vector2.DOWN * (9 if j % 5 == 0 else 4), BRONZE, 1.5, true)
	var knob := Vector2(425 + 2.28 * pct, y)
	draw_circle(knob + Vector2(1, 2), 17, FAINT, true, -1, true)
	draw_circle(knob, 17, tint, true, -1, true)
	draw_circle(knob, 13, GOLD, true, -1, true)
	draw_circle(knob, 10, tint, true, -1, true)
	_diamond(knob, 6., CREAM)


func _switch(id: String, label: String, opts: Array, x: int, y: int, hint := "") -> void:
	var row := Rect2(x - 11, y - 40, 522, 80)
	hits[id] = row
	var is_fps := id == "fps"
	var on: bool = host.draft[id] != 0 if is_fps else host.draft[id]
	var value: String = opts[int(on)]
	if is_fps and on:
		value = "%d 帧" % host.draft.fps
	_text(Vector2(x, y + 8 if hint == "" else y - 2), label, 24, INK, 287, 0, true)
	if hint != "":
		_text(Vector2(x, y + 26), hint, 17, FAINT, 300)
	var r := Rect2(x + 331, y - 26, 166, 52)
	var col := RED if _active(id) else SEA
	_box(r, col if on else Color("e3c799"), col, 5, 3 if _active(id) else 2)
	_mid(r, value, 21, LIGHT if on else col)
	for d in [-1, 1]:
		var u := Vector2(65 * d, 0)
		var p := r.get_center() + u
		var c := GOLD if on else col
		if is_fps:
			draw_polyline(
				[p - u * .10 - Vector2(0, 6), p, p - u * .10 + Vector2(0, 6)], c, 2., true
			)
		else:
			_diamond(p, 4, c)


func _settings() -> void:
	_heading("游戏设置", "所有船长共用。音量可试听，按「应用」保存。")
	_text(Vector2(252, 332), "声音与显示", 28, RED, 276, 0, true)
	_text(Vector2(854, 332), "航行与操控", 28, RED, 276, 0, true)
	for x in [578, 1180]:
		_fillet(Vector2(x, 322), 158)
	for y in [451, 547, 643]:
		_rule(y, 243, 759)
		_rule(y, 845, 1355)
	draw_line(Vector2(800, 318), Vector2(800, 716), Color("93663975"), 1., true)
	_rail("volume", "动作音效", 403)
	_rail("ambience", "风浪声", 499)
	_switch("muted", "静音", ["关", "开"], 252, 595)
	_switch("fullscreen", "显示模式", ["窗口", "全屏"], 252, 691, "航行时可按 F11 切换")
	_switch("fps", "帧率上限", ["不限", ""], 854, 403)
	_switch("soft_light", "光影效果", ["标准", "柔和"], 854, 499, "柔和模式减弱闪电与摇晃")
	_switch("fast", "默认航速", ["常速", "快航"], 854, 595, "快航时，运河一刻路程直接靠岸")
	_switch("invert_zoom", "海图滚轮", ["标准", "反向"], 854, 691, "标准模式下，向上滚动放大")
	_rule(747, 238, 1361)
	_button("apply", Rect2(1091, 774, 270, 65), "应用", true)
	_button("cancel", Rect2(864, 774, 200, 65), "取消")
	_button("reset", Rect2(238, 774, 212, 65), "恢复默认")
