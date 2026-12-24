extends RefCounted
## A pair of uncut boat tickets. The passenger keeps the matching picture
## with them after boarding, even if the captain changes the itinerary.
const Guests = preload("res://game/passengers.gd")
const Market = preload("res://game/canal_market.gd")
const INK := Color("203734")
const TEAL := Color("1d5b56")
const SEAL := Color("992e1b")
const BRASS := Color("a27441")
const CLOTH := Color("123639")
const PIER := ["芦灯渔村", "白帆港"]
## Each plate uses the same river and two brass rules. The visitor's own
## belonging extends over the rim, as on a two-colour woodblock print.
const PLATE := """<svg xmlns="http://www.w3.org/2000/svg" width="224" height="174"
viewBox="0 0 224 174"><g fill="none" stroke="#263830" stroke-width="2.4"
stroke-linecap="round" stroke-linejoin="round">
<circle cx="112" cy="87" r="81" stroke="#9d6931" stroke-width="1.5"/>
<circle cx="112" cy="87" r="76" stroke="#27463f" stroke-width="4" fill="#f8d38c"/>
<circle cx="112" cy="87" r="71" stroke="#b28a50" stroke-width="1"/>
<path d="M38 94L65 75 101 85 134 49 148 58 165 51 185 77 186 94Q175 155
112 161Q52 156 38 94Z" fill="#92a684" stroke="none"/>
<path d="M38 94L59 96 86 108 112 99 135 105 171 91 186 91Q174 158 112 161
Q51 157 38 94Z" fill="#315f55" stroke="none"/>
<path d="M52 116H74M75 140H123M62 134H94M101 150H137M145 127H172M143 135H166
M14 105H57M167 93H210M181 101H198" stroke="#f6da93" stroke-width="1.7"/>
%s
</g></svg>"""
const WHISTLE := """
<path d="M48 78L28 69 49 61" fill="#f9bc53"/>
<path d="M99 67Q117 61 143 73L190 45 201 54 166 92Q153 131 105 133
Q53 128 51 89C23 30 94 14 99 67Z" fill="#bc4023" stroke-width="3.4"/>
<path d="M50 81Q56 43 93 55Q74 20 48 51Q39 62 50 81Z" stroke="none" fill="#ee8847"/>
<path d="M51 88Q82 122 138 116Q95 145 63 111Z" stroke="none" fill="#793021"/>
<path d="M53 86Q70 91 88 74M57 94Q76 97 94 77M161 93L193 55M145 77L190 49"
stroke="#ffd483" stroke-width="3"/>
<circle cx="67" cy="62" r="10" fill="#fff1bb"/><circle cx="65" cy="62" r="5" fill="#29271d"/>
<circle cx="63" cy="60" r="2" fill="#fff4cf" stroke="none"/>
<path d="M85 100Q83 67 123 77L159 87Q132 130 92 110Z" fill="#24554f"/>
<path d="M101 91Q104 81 121 89L147 91Q116 112 98 102M125 92L117 99M112 107L136 104"
stroke="#f8d793" stroke-width="2.5"/>
<circle cx="105" cy="65" r="5" fill="#2b251d"/><circle cx="125" cy="66" r="5" fill="#2b251d"/>
<path d="M81 122L80 137H133L132 125Q117 136 81 122Z" fill="#b03a21"/>
<path d="M24 56L16 48M32 48L27 37M21 66H9" stroke="#9d371e" stroke-width="3.5"/>
"""
const FAN := """
<path d="M26 81L36 56 58 47 68 28 96 27 114 14 135 21 158 18 171 34
196 42 202 61 214 73 147 108Q120 88 91 113Z" fill="#ffebbd" stroke-width="3.3"/>
<circle cx="146" cy="46" r="14" fill="#c84421" stroke="none"/>
<path d="M37 77L65 60 84 66 116 35 121 40 133 66 149 74 173 55 194 63
147 99 83 103Z" fill="#9dae8b" stroke="none"/>
<path d="M46 79L80 73 97 60 112 75 127 65 152 79 184 64 151 102 83 109Z"
fill="#487264" stroke="none"/>
<path d="M60 78L71 50 76 66 80 64 86 79Z M158 74L166 56 178 71Z" fill="#18473d" stroke-width="1.2"/>
<path d="M77 84H123M112 90H153M135 85H152" stroke="#ffedb5" stroke-width="1.6"/>
<path d="M36 56L121 130 58 47M68 28L121 130 96 27M114 14L121 130 135 21M158 18L121 130 171 34
M196 42L121 130 202 61" stroke="#79421e" stroke-width="1.5"/>
<path d="M121 130L38 54M121 130L71 29M121 130L115 15M121 130L159 20M121 130L197 44"
stroke="#fff7de" stroke-width="1.6"/>
<path d="M24 77L132 135 127 142 19 84Z M209 68L108 136 114 142 214 76Z" fill="#c97932"/>
<circle cx="120" cy="132" r="6" fill="#ffd76f"/>
<path d="M121 140Q150 166 171 132Q194 96 201 131L206 145 188 138 181 142 184 126
Q177 164 143 157Q126 154 121 140Z" fill="#c64324"/>
<path d="M182 125L201 122M188 136L190 130M199 140L195 129" stroke="#f6c562"/>
"""
const GONG := """
<path d="M71 49Q85 24 115 12Q143 26 153 52M114 12V5" stroke="#773019" stroke-width="6"/>
<path d="M71 49Q85 24 115 12Q143 26 153 52" stroke="#ffc85d" stroke-width="1.5"/>
<ellipse cx="113" cy="89" rx="64" ry="64" fill="#965221" stroke-width="4"/>
<ellipse cx="109" cy="86" rx="63" ry="63" fill="#d39034" stroke-width="3"/>
<circle cx="109" cy="86" r="57" stroke="#ffeba7" stroke-width="3.7"/>
<circle cx="109" cy="86" r="51" stroke="#633316" stroke-width="1.4" fill="#f5c458"/>
<path d="M63 80A47 47 0 0 1 99 40L109 87Z M113 134L109 87 154 98
Q147 128 113 134Z" fill="#ffeaa0" stroke="none"/>
<path d="M69 119L109 87 93 131Z M118 39L109 87 142 51Z" fill="#dda142" stroke="none"/>
<circle cx="109" cy="86" r="27" stroke="#a75a23" stroke-width="2"/>
<circle cx="109" cy="86" r="21" fill="#d69139" stroke-width="2.5"/>
<path d="M93 86Q97 69 113 71" stroke="#fff0a9" stroke-width="5"/>
<path d="M109 102Q120 102 125 90" stroke="#9a511f" stroke-width="3"/>
<path d="M31 146L136 79 142 88 37 157Z" fill="#864222" stroke-width="3"/>
<path d="M42 142L123 90" stroke="#eabb63"/>
<g transform="rotate(-32 140 81)">
<rect x="126" y="59" width="29" height="42" rx="10" fill="#c53c1e" stroke-width="3.6"/>
<path d="M130 73H151M130 79H151M130 85H151" stroke="#ffc76a"/>
</g>
<path d="M29 150Q10 144 15 120C20 94 29 95 13 72L32 82 39 78Q45 94 29 111
Q12 128 29 150Z" fill="#c94321"/>
<path d="M24 87L30 99M178 53L195 43M184 66L206 64M171 42L179 29"
stroke="#9a3021" stroke-width="3.5"/>
"""
const HAT := """
<path d="M61 102Q73 153 134 145Q159 131 161 103" stroke="#4c2715" stroke-width="7"/>
<path d="M61 102Q73 153 134 145Q159 131 161 103" stroke="#d79546" stroke-width="2.5"/>
<path d="M25 109Q110 143 198 94Q202 83 177 79L39 96Q19 101 25 109Z" fill="#67371b"/>
<path d="M22 106Q56 91 100 28L111 27Q154 71 199 87Q206 91 191 97
Q130 119 25 111Z" fill="#e1a342" stroke-width="3.5"/>
<path d="M84 56L102 39 78 86 99 79 74 111 42 109Z" fill="#ffe29d" stroke="none"/>
<path d="M134 66L172 82 161 83 189 95 154 103Z" fill="#b26525" stroke="none"/>
<path d="M31 104Q97 111 194 87M37 99Q117 105 183 82M53 85Q124 91 172 77
M63 77Q116 80 159 68M71 70Q121 73 150 63M80 57Q112 62 139 54M86 51Q110 53 127 45"
stroke="#88541f" stroke-width="1.7"/>
<path d="M109 33L39 106M104 37L63 108M104 38L82 108M105 34L107 108M109 34L131 104
M108 34L150 100M109 34L174 95M108 35L191 91" stroke="#684122" stroke-width="2.1"/>
<path d="M89 45Q110 47 126 40L109 24Q104 22 99 28Z" fill="#a84928"/>
<path d="M65 129L184 28 194 39 73 138 28 161 20 152Z" fill="#924421" stroke-width="3.5"/>
<path d="M70 132L187 34M36 148L66 134" stroke="#e9af5c"/>
<path d="M73 118L84 133M80 112L90 126M87 107L97 121" stroke="#263830" stroke-width="3.5"/>
<path d="M78 125Q98 145 109 139Q120 130 132 140L112 151Q95 150 78 125Z" fill="#c2331a"/>
"""
static var _prints: Array[ImageTexture] = []


static func draw(h, r) -> void:
	var s: Dictionary = r.state
	var net: Dictionary = s.river.net
	var aboard: bool = not r.guest.is_empty()
	var free := Market.capacity(s)
	for n in s.cargo.values():
		free -= n
	_book(h, net, free, aboard)
	var hint := "每趟可捎一人，占一格货舱。上船后会选好水路，按 N 还能改道。"
	if aboard:
		hint = _aboard(h, s, r.guest)
	elif r.can_board:
		var tickets := Guests.offers(s)
		if not net.at_start:
			hint = "头两单已交清，闸口还有人等船。捎客占一格，选好再开船。"
		for i in tickets.size():
			var ticket: Dictionary = tickets[i]
			ticket.warning = Guests.room_warning(s, ticket)
			_offer(h, ticket, i, net.reverse, free > 0)
		if free < 1:
			hint = "货舱满了。到集市卖掉一件货，就能腾出座儿。"
	else:
		h._type(250, 560, "船上没有客人。", 35, h.WHITE, 1100, 1, true)
		hint = "下趟开船前，来码头看看谁在等船。"
	h._type(155, 887, hint, 22, h.WHITE, 970)
	h._button(
		"back",
		Rect2(1144, 845, 301, 67),
		"合上船票   Esc" if aboard else "先不捎客   Esc",
		true,
		"quiet",
		22
	)


static func _book(h, net: Dictionary, free: int, aboard: bool) -> void:
	h.draw_rect(Rect2(0, 130, 1600, 870), Color("17090477"))
	var cover := Rect2(91, 152, 1418, 792)
	h._box(
		Rect2(cover.position + Vector2(4, 9), cover.size), Color("1e0f0999"), Color.TRANSPARENT, 17
	)
	h._box(cover, Color("502715"), Color("260e08"), 14, 3)
	h._box(cover.grow(-6), CLOTH, Color("cf9654"), 11, 2)
	h._box(cover.grow(-15), Color.TRANSPARENT, Color("956f41"), 6)
	for x in [119, 1481]:
		for y in [181, 915]:
			h._diamond(Vector2(x, y), 9, BRASS)
			h._diamond(Vector2(x, y - 1), 5, h.GOLD)
	h._type(154, 236, "随船客票" if aboard else "捎客上船", 37, h.GOLD, 260, 0, true)
	var start := int(net.reverse)
	h._type(
		419,
		232,
		"第 %d 趟     ·     %s    至    %s" % [net.lap + 1, PIER[start], PIER[1 - start]],
		24,
		h.WHITE,
		760,
		1,
		true
	)
	h._type(1180, 232, "空舱    %d 格" % free, 24, h.FOAM if free > 0 else h.GOLD, 261, 2, true)


static func _stamp(h, id: int, area: Rect2) -> void:
	if _prints.is_empty():
		for mark in [WHISTLE, FAN, GONG, HAT]:
			var print_image := Image.new()
			print_image.load_svg_from_string(PLATE % mark, 2.)
			_prints.append(ImageTexture.create_from_image(print_image))
	h.draw_texture_rect(_prints[id], area, false)


static func _station(ticket: Dictionary) -> String:
	return Guests.STOPS[ticket.leaf * 10 + ticket.quay][1]


static func _tear(h, x: int, y: int, width: int) -> void:
	for i in range(x + 19, x + width - 26, 17):
		h._line(i, y, 9, BRASS)
	for at in [x, x + width]:
		h.draw_circle(Vector2(at, y), 13, BRASS, true, -1., true)
		h.draw_circle(Vector2(at, y), 11, CLOTH, true, -1., true)


static func _fare(h, x: int, y: int, ticket: Dictionary, reverse: bool) -> void:
	var when := "下船现付"
	if ticket.through:
		when = "回村结清" if reverse else "到港结清"
	h._type(x, y, "%d 文" % ticket.fee, 43, SEAL, 130, 1, true)
	h._type(x, y + 38, when, 20, SEAL, 130, 1)


static func _offer(h, ticket: Dictionary, i: int, reverse: bool, enabled: bool) -> void:
	var x := 143 + i * 677
	var rect := Rect2(x, 275, 637, 537)
	h._slip(rect)
	_stamp(h, i + (2 if reverse else 0), Rect2(x + 23, 292, 218, 169))
	h._type(x + 253, 365, ticket.name, 37, INK, 190, 0, true)
	_fare(h, x + 472, 350, ticket, reverse)
	h._type(x + 239, 435, "「%s」" % ticket.greeting, 22, TEAL, 360, 0, true)
	h._line(x + 42, 472, 553, BRASS)
	h._type(
		x + 42,
		531,
		Guests.CHAPTERS[ticket.leaf] + "   ·   " + _station(ticket),
		29,
		INK,
		550,
		0,
		true
	)
	h._wrap(x + 44, 578, ticket.terms.replace("文。", "文。\n"), 23, INK, 549)
	if ticket.warning:
		h._type(x + 42, 646, ticket.warning, 20, SEAL, 553, 0, true)
	_tear(h, x, 665, 637)
	var label := "%d    请%s上船" % [i + 1, ticket.name] if enabled else "舱满了"
	h._button("board%d" % i, Rect2(x + 42, 699, 553, 75), label, enabled, "action", 24)


static func _aboard(h, s: Dictionary, guest: Dictionary) -> String:
	var net: Dictionary = s.river.net
	var ticket: Dictionary = net.guest
	var done: bool = ticket.visited
	var finished: bool = guest.action.is_empty()
	var at := _station(guest)
	var heading := "约在%s" % at
	var hint := "在%s靠岸后，按 P 打开船票办事。" % at
	var state := "尚未到埠"
	if finished:
		heading = "随船到%s" % PIER[1 - int(net.reverse)]
		state = "已办妥" if done else "错过了约定"
		hint = "到终点过闸时收船钱。"
	elif guest.ready:
		heading = "船到%s" % at
		state = "已靠岸"
		hint = "现在就能办事，也可以先去集市。"
	h._slip(Rect2(186, 284, 1228, 519))
	_stamp(h, ticket.id, Rect2(233, 323, 329, 254))
	h._type(227, 626, guest.name, 37, INK, 339, 1, true)
	h.draw_line(Vector2(599, 332), Vector2(599, 630), BRASS, 1.2, true)
	h._type(648, 388, heading, 36, INK, 508, 0, true)
	h._type(649, 438, state + "   ·   占一格舱", 22, TEAL, 500, 0, true)
	_fare(h, 1232, 394, guest, net.reverse)
	h._line(647, 476, 710, BRASS)
	var terms: String = guest.text.trim_prefix(Guests.CHAPTERS[guest.leaf] + " · ")
	h._wrap(650, 531, terms.replace("文。", "文。\n"), 25, INK, 700)
	_tear(h, 186, 667, 1228)
	if guest.ready:
		h._button("visit", Rect2(647, 692, 710, 76), "1    " + guest.action, true, "action", 24)
	elif guest.get("call", {}):
		hint = guest.call.hint + "。看航线不走钟，空格才开船。"
		h._button(
			"guest_route",
			Rect2(647, 692, 710, 76),
			"1    看去%s的航线   ·   %d 刻" % [at, guest.call.leg],
			true,
			"chosen",
			24
		)
	else:
		var status: String = "靠岸后  ·  " + guest.action
		if finished:
			status = "按约停船，回程有人替你说好话。" if done else "错过%s，这趟按直达算。" % at
		h._type(648, 739, status, 25, INK, 707, 0, true)
	var where: String = PIER[1 - int(net.reverse)] if finished else Guests.CHAPTERS[guest.leaf]
	h._type(231, 739, where, 24, SEAL, 329, 1, true)
	return hint
