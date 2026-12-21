extends SceneTree
## godot --headless --path . --script res://tests/passengers_test.gd
## Isolate fares and cargo rules first. Then use the captain's real controls.
const Guests = preload("res://game/passengers.gd")
const Market = preload("res://game/canal_market.gd")
const Water = preload("res://game/waterways.gd")
const Tickets = preload("res://ui/river_guest.gd")
const QUAYS := ["龙窑埠", "得闲楼", "娘娘台", "闸边鱼市"]


class Printer:
	extends "res://ui/hud.gd"
	var run := {}

	func _draw() -> void:
		hits.clear()
		if run:
			Tickets.draw(self, run)


var failures := 0
var checks := 0
var longest := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(label)


func _pier(lap: int, memory: Dictionary) -> Dictionary:
	var upstream := lap % 2 == 1
	var leaf := 7 if upstream else 0
	var s := {
		"coins": 15,
		"reputation": 2,
		"seed": 45,
		"step": 79 if upstream else 0,
		"cargo": {"米": 0, "布": 0, "茶": 0, "盐": 0, "木": 0},
		"paid": false,
		"river":
		{
			"clock": 0,
			"leaf": leaf,
			"story": {"guest": "dou"},
			"net":
			{
				"lap": lap,
				"reverse": upstream,
				"path": [leaf],
				"guest": {},
				"memory": memory,
				"rig": 0,
				"at_start": true,
			}
		}
	}
	Market.init(s)
	return s


func _land(s: Dictionary, leaf: int, quay: int, clock := 4) -> void:
	if s.river.leaf != leaf:
		s.river.net.path.append(leaf)
		s.river.leaf = leaf
		Market.init(s)
	s.river.net.at_start = false
	s.river.clock = clock
	s.step = leaf * 10 + quay


func _prompt(s: Dictionary) -> Dictionary:
	var before := s.duplicate(true)
	var page := Guests.prompt(s)
	_check(s == before, "reading a ticket has no side effects")
	if page:
		_check(page.text.length() in range(1, 61) and page.action.length() <= 12, page.text)
		_check(not page.ready or not page.action.is_empty(), "ready with a named action")
	return page


func _closed(s: Dictionary) -> void:
	var before := s.duplicate(true)
	_check(Guests.board(s, 0) == "" and Guests.board(s, 1) == "" and s == before, "no boarding")


func _offers(s: Dictionary) -> Array[Dictionary]:
	var before := s.duplicate(true)
	var offers := Guests.offers(s)
	_check(s == before and offers.size() == 2, "two previews without reservations")
	_check(offers[0].leaf != offers[1].leaf, "different routes")
	for i in 2:
		var id := i + (2 if s.river.net.reverse else 0)
		var ticket: Dictionary = offers[i]
		var text: String = ticket.text
		longest = maxi(longest, text.length())
		_check(QUAYS[id] in text and ("%d文" % ticket.fee) in text, "terms " + text)
		_check(text.length() <= 54 and ticket.name.length() in range(1, 5), "ticket fits " + text)
		_check(ticket.leaf in range(1, 7) and ticket.quay in range(10), "valid intermediate berth")
	return offers


func _capacity() -> void:
	for lap in [0, 1]:
		for rig in [0, 1]:
			var s := _pier(lap, {})
			s.river.net.rig = rig
			var before := s.duplicate(true)
			_check(
				Guests.board(s, -1) == "" and Guests.board(s, 2) == "" and s == before, "bad index"
			)
			_check(
				Guests.visit(s) == "" and Guests.settle(s) == "" and s == before, "optional ride"
			)
			for key in ["clock", "at_start", "path", "step", "paid"]:
				var away := s.duplicate(true)
				match key:
					"clock":
						away.river.clock = 1
					"at_start":
						away.river.net.at_start = false
					"path":
						away.river.net.path.append(1)
					"step":
						away.step = 79 - s.step
					"paid":
						away.paid = true
				_closed(away)
			s.cargo["米"] = 5 + rig
			_closed(s)
			s.cargo["米"] -= 1
			_check(Guests.board(s, 0) != "" and Market.capacity(s) == 4 + rig, "last berth")
			_check(Market.market(s).all(func(q): return not q.can_buy), "no overloading")
			_closed(s)
			_land(s, 0 if lap else 7, 0)
			_check(Guests.settle(s) != "" and Market.capacity(s) == 5 + rig, "restore berth")


func _ride(lap: int, i: int, memory: Dictionary, assist: bool, extra: bool) -> void:
	var s := _pier(lap, memory)
	var ticket := _offers(s)[i]
	var id := i + (2 if s.river.net.reverse else 0)
	var through := i == 1
	var reply := Guests.board(s, i)
	_check(ticket.name in reply and Market.capacity(s) == 4, "reserve one berth")
	_closed(s)
	var before := s.duplicate(true)
	_check(Guests.settle(s) == "" and s == before, "no advance payment at the departure pier")
	_check(Guests.visit(s) == "" and not _prompt(s).ready and s == before, "wrong leaf")
	_land(s, ticket.leaf, ticket.quay - 1)
	before = s.duplicate(true)
	_check(Guests.visit(s) == "" and not _prompt(s).ready and s == before, "wrong quay")
	_land(s, ticket.leaf, ticket.quay, 4 if extra else 5)
	var good: String = Market.quay(s, ticket.quay)[1]
	var quote := Market.market(s)[Market.GOODS.find(good)]
	_check(quote.high and good in ticket.text, "trade tip matches the buyer at " + QUAYS[id])
	match id:
		0:
			s.cargo["木"] = 1
			if extra:
				_check(Market.act(s, "sell4") != "", "sell to the kiln first")
		2:
			s.cargo["布"] = int(extra)
		3:
			s.cargo[good] = int(not extra)
	var cash: int = s.coins
	var hold: Dictionary = s.cargo.duplicate()
	_check(_prompt(s).ready and cash == s.coins and s.reputation == 2, "arrival alone pays nothing")
	if assist:
		reply = Guests.visit(s)
		_check(reply != "" and s.reputation == 2 + int(extra), "optional trust for " + ticket.name)
		_check(s.coins == cash + (0 if through else ticket.fee), "payment at the agreed time")
		_check(Market.capacity(s) == (4 if through else 5), "seat on the remaining leg")
		_check(_prompt(s).is_empty() != through, "only a through passenger stays")
		before = s.duplicate(true)
		_check(Guests.visit(s) == "" and s == before, "no second tip")
	# The same ticket and one-time action survive a checkpoint.
	s = bytes_to_var(var_to_bytes(s))
	_land(s, 0 if s.river.net.reverse else 7, 0)
	var page := _prompt(s)
	_check(not page.get("ready", false) and Guests.visit(s) == "", "past the stop")
	reply = Guests.settle(s)
	_check(reply.is_empty() == (assist and not through), "no terminal payment after getting off")
	var due: int = ticket.fee if assist else (4 if through else 3)
	_check(s.coins == cash + due and s.cargo == hold, "exact fare, no goods consumed")
	_check(s.reputation == 2 + int(assist and extra), "no credit without the stop")
	_check(s.river.story == {"guest": "dou"} and _prompt(s).is_empty(), "independent story")
	before = s.duplicate(true)
	_check(Guests.settle(s) == "" and s == before, "no second fare")
	memory.merge(s.river.net.memory, true)


func _referrals() -> void:
	for i in 2:
		var memory := {"other": "keep"}
		var original := _offers(_pier(1, memory))
		_ride(0, i, memory, false, false)
		_check(_offers(_pier(1, memory)) == original, "a direct trip earns no referral")
		var known := _offers(_pier(2, memory))[i]
		_check(known.text != _offers(_pier(2, {}))[i].text, "repeat passenger remembers the boat")
		_ride(2, i, memory, true, true)
		var opposite := _offers(_pier(3, memory))
		_check(opposite[i] == original[i], "only the intended friend receives a message")
		_check(opposite[1 - i].fee == original[1 - i].fee + 2, "two wen referral")
		_ride(3, 1 - i, memory, true, false)
		_check(_offers(_pier(4, memory))[i].fee == known.fee + 2, "reciprocal referral")
		_ride(4, i, memory, false, true)
		var reunion := _offers(_pier(5, memory))[1 - i]
		_check(reunion.text != opposite[1 - i].text, "both friends remember the previous trip")
		_check(reunion.fee == opposite[1 - i].fee, "referrals persist without stacking")
		_check(memory.other == "keep", "keep unrelated memories")


func _forks() -> void:
	for lap in 2:
		var end := 0 if lap else 7
		for i in 2:
			for fork in range(1, 7):
				var s := _pier(lap, {})
				Guests.board(s, i)
				var goal: int = s.river.net.guest.leaf
				_check(Guests.can_reach(s, goal) and Guests.can_reach(s, end), "options at home")
				_land(s, fork, 0)
				var other: int = Guests.CROSS[fork]
				_check(Guests.can_reach(s, other) and Guests.can_reach(s, fork), "own fork")
				var missed := goal not in [fork, other]
				var ticket := _prompt(s)
				_check(ticket.action.is_empty() == missed and not ticket.ready, "crossing")
				_check(ticket.fee == ((3 + i) if missed else (14 if i else 9)), "actual quote")
				_land(s, other, 0)
				_check(not Guests.can_reach(s, fork) and Guests.can_reach(s, end), "cannot go back")
				_check(_prompt(s).action.is_empty() == (goal != other), "last possible call")
				_land(s, end, 0)
				_check(not Guests.can_reach(s, goal), "at destination")
				s.step = 80
				_check(not Guests.can_reach(s, end), "finished")


func _last_bell() -> void:
	for lap in 2:
		for i in 2:
			var s := _pier(lap, {})
			Guests.board(s, i)
			var seat: Dictionary = s.river.net.guest
			for quay in 10:
				if quay == seat.quay:
					continue
				var cost := Water.cost(seat.leaf, quay, seat.quay, s.river.net.reverse)
				_land(s, seat.leaf, quay, Water.BELLS - cost)
				_check(not _prompt(s).action.is_empty(), "last reachable departure")
				s.river.clock += 1
				var missed := _prompt(s)
				_check(
					missed.through and missed.fee == 3 + i and missed.action == "",
					"too late to land"
				)
			_land(s, seat.leaf, seat.quay, Water.BELLS)
			_check(_prompt(s).ready and Guests.visit(s) != "", "landing at the bell is on time")


func _view(h, s: Dictionary, label: String, expected: Array) -> void:
	var before := s.duplicate(true)
	h.run = {
		"state": s,
		"guest": Guests.prompt(s),
		"can_board": s.river.net.at_start and s.river.net.guest.is_empty(),
		"page": "manifest"
	}
	h.queue_redraw()
	await process_frame
	await process_frame
	_check(before == s, "drawing is read-only")
	expected.append("back")
	_check(h.hits.size() == expected.size() and h.hits.has_all(expected), "actions at " + label)
	for id in h.hits:
		var area: Rect2 = h.hits[id]
		_check(Rect2(0, 130, 1600, 840).encloses(area), "fully visible " + id)
		for other in h.hits:
			if id != other:
				_check(not area.intersects(h.hits[other]), "overlap " + id)
	await _shot(label)


func _shot(label: String) -> void:
	if OS.get_environment("GUEST_SHOTS") != "" and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("GUEST_SHOTS") + label + ".png")


func _screens() -> void:
	var h := Printer.new()
	h.size = Vector2(1600, 1000)
	root.add_child(h)
	for lap in 2:
		var s := _pier(lap, {})
		await _view(h, s, "up" if lap else "down", ["board0", "board1"])
		s.cargo["米"] = 5
		await _view(h, s, "full", [])
		s.cargo["米"] = 0
		for i in 2:
			var ride := s.duplicate(true)
			Guests.board(ride, i)
			var ticket: Dictionary = ride.river.net.guest
			var id := str(ticket.id)
			await _view(h, ride, "wait" + id, [])
			var past := ride.duplicate(true)
			_land(past, 0 if lap else 7, 0)
			await _view(h, past, "miss" + id, [])
			_land(ride, ticket.leaf, ticket.quay)
			await _view(h, ride, "ready" + id, ["visit"])
			Guests.visit(ride)
			await _view(h, ride, "done" + id, [])
	h.queue_free()
	await process_frame


func _key(code: Key) -> void:
	var press := InputEventKey.new()
	press.keycode = code
	press.pressed = true
	root.push_input(press, true)
	press.pressed = false
	root.push_input(press, true)


func _table() -> void:
	var path := "user://passengers-%s-%s.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	var g = preload("res://table.tscn").instantiate()
	g.save = preload("res://game/save.gd").new(path)
	g.story.river = 3
	g.v._rng.seed = 7187
	root.add_child(g)
	await process_frame
	g.act("river")
	g.act("agree")
	var r = g.river_run
	_key(KEY_P)
	await process_frame
	await process_frame
	_check(
		r.page == "manifest" and g.hud.hits.has_all(["board0", "board1", "back"]),
		"open the ticket book"
	)
	await _shot("table")
	_key(KEY_2)
	_check(
		r.page == "landing" and r.next_region == 3 and Market.capacity(r.state) == 4,
		"ticket sets route"
	)
	for dest in [10, 4]:
		g.act("goto%d" % dest)
		_key(KEY_SPACE)
		_key(KEY_SPACE)
	_check(r.state.step == 34 and r.guest.get("ready", false), "passenger at the teahouse")
	_key(KEY_P)
	await process_frame
	await process_frame
	_check(g.hud.hits.has("visit"), "see visit on the captain's desk")
	await _shot("table_ready")
	var before: int = r.state.coins
	_key(KEY_1)
	_check(
		(
			r.page == "landing"
			and r.state.coins == before
			and r.state.river.net.guest.get("visited", false)
		),
		"one talk, payment still due"
	)
	_check(g.save_warning == "", "ticket writes a clean checkpoint")
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_capacity()
	for lap in 2:
		for i in 2:
			for assist in [false, true]:
				for tip in [false, true]:
					_ride(lap, i, {}, assist, tip)
	_referrals()
	_forks()
	_last_bell()
	await _screens()
	await _table()
	print("passengers: %d checks, %d failures, longest ticket %d" % [checks, failures, longest])
	quit(int(failures > 0))
