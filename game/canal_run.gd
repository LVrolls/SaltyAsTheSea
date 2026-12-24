extends RefCounted
## The dispatch book, cargo and bargains are persistent. The paper and
## the little ship moving between wharves are a disposable view of that book.
const Sheet = preload("res://game/waterways.gd")
const Afternoon = preload("res://game/river_afternoon.gd")
const Connection = preload("res://game/river_connection.gd")
const Quotes = preload("res://game/river_quotes.gd")
const Face = preload("res://ui/canal_case.gd")
const Freight = preload("res://game/freight.gd")
const Market = preload("res://game/canal_market.gd")
const Fair = preload("res://game/canal_fair.gd")
const Letters = preload("res://game/canal_letters.gd")
const Shop = preload("res://ui/river_shop.gd")
const FairFace = preload("res://ui/canal_fair.gd")
const Canal = preload("res://game/canal.gd")
const Routes = preload("res://game/river_routes.gd")
var heirloom := preload("res://ui/heirloom.gd").new()
var network: Array[Dictionary] = []
var choice := -1
var next_region := -1
var route_pending := false
var can_board := false
var guest := {}
var sheet: Sheet
var stop: Dictionary
var state: Dictionary
var rules
var page := "landing"
var notice := ""
var puzzle := {}
var flying := false
var sailed := 0.
var before := 0
var accounts: Array[Dictionary] = []
var leaf := 0
var holding := ""
var grabbed := -1
var pointer := Vector2.ZERO
var dest := -1
var fair_draft := {}
var afternoon := {}
var together := {}
var bid_quotes: Array[Dictionary] = []
var bills: Array[Dictionary] = []
var charter := {}
var badges: Array[Dictionary] = []
var letter := {}
var route := {}
var next_bill := ""
var express := -1
var stocking := -1
var supplies: Array[Dictionary] = []
var local_lots: Array[Dictionary] = []
var duration := 1.
var heading := ""
var mouse_quay := -1
var _from_page := "landing"
var _before_ticket := "landing"
var _g
var _focused := false
var _basis: Basis


func open(g, restoring := false) -> void:
	if g.modal not in ["", "help", "talk"] or g.travelling or g.previewing or g.story.river < 3:
		return
	if (
		g.hand.held >= 0
		or g._drag != -1
		or g._right_down
		or not g.chart.draft.is_empty()
		or g.pieces._kind >= 0
	):
		return
	_g = g
	_focused = g.desk.focused
	_basis = g.desk.boat.basis
	rules = g.canal
	if g.story.canal.is_empty() or rules.done(g.story.canal):
		var market_seed := hash([g.v._rng.seed, g.story.canal.get("seed", 0), "market"])
		g.story.canal = Canal.fresh(market_seed)
	state = g.story.canal
	var fresh: bool = not state.has("river") and state.step == 0
	if not state.get("river", {}).has("net"):
		rules.dispatch(state, "network")
	fair_draft.clear()
	dest = -1
	holding = ""
	grabbed = -1
	g.story.trading = true
	g.modal = "canal"
	g.flight.stop()
	g.hand.update_cards(false)
	g.tray.hide()
	g.desk.set_focus(false, false)
	g.chart.hide()
	g.desk.counters.hide()
	g.desk.village.hide()
	g.desk.harbor.hide()
	g.desk.boat.set_stage(0)
	g.desk.boat.show()
	g.desk.boat.scale = Vector3.ONE * 1.15
	sheet = Sheet.new()
	sheet.scale = g.chart.scale
	g.desk.viewport.add_child(sheet)
	_arrive(not restoring)
	# The first two waybills are local. Choose a downstream reach when
	# ready to leave, or open the register early with N.
	if fresh and not restoring and not g.story.inland():
		_network()


func _refresh(save := false) -> void:
	_g.hud.hits.clear()
	_g.hud.clear_hover()
	_g.hud.queue_redraw()
	if save:
		_g._checkpoint()


func _arrive(persist := true) -> void:
	flying = false
	dest = -1
	route = {}
	express = -1
	stocking = -1
	mouse_quay = -1
	fair_draft.clear()
	page = "landing"
	notice = state.last
	_sync_desk()
	if state.step < Canal.LEGS:
		_g.desk.boat.show()
		_g.desk.place(sheet.nodes[sheet.stop], false)
		_g.desk.face(Vector2.LEFT if sheet.reverse else Vector2.RIGHT)
		_g.desk.watch.show_hour(7. + state.river.clock * .84)
	else:
		_g.desk.boat.hide()
	_refresh(persist)


func _sync_desk() -> void:
	stop = rules.current(state)
	bills = Market.orders(state)
	afternoon = Afternoon.sheet(self)
	bid_quotes = Quotes.auction(state)
	supplies.clear()
	local_lots.clear()
	for order in bills:
		var lot := Connection.supply(state, order)
		supplies.append(lot)
		local_lots.append(_alongside(order, lot))
	if stocking >= 0 and (stocking >= supplies.size() or supplies[stocking].get("at", -1) != dest):
		stocking = -1
	charter = Freight.Charters.offer(state)
	letter = Letters.note(state)
	var n: Dictionary = state.river.net
	next_region = n.plan
	can_board = Routes.boarding(state)
	guest = Routes.Guests.prompt(state)
	sheet.reverse = n.reverse
	sheet.itinerary = (
		"第 %d 趟 · %s · 第 %d 段" % [n.lap + 1, "回村" if n.reverse else "去港", n.path.size()]
	)
	sheet.outlet_label = "出闸"
	if state.river.leaf == Routes.endpoint(state):
		sheet.outlet_label = "回村" if n.reverse else "到港"
	next_bill = "靠岸可返程、扩舱或买船。"
	if next_region >= 0:
		var order := Routes.preview(state, next_region)
		var names := PackedStringArray()
		for good in order.need:
			names.append("%s%d" % [good, order.need[good]])
		next_bill = "下一段先收%s，给 %d 文。" % ["、".join(names), order.pay]
	if express >= 0 and (express >= bills.size() or bills[express].missing or bills[express].done):
		express = -1
	badges.clear()
	var index: int = state.river.leaf
	sheet.returning = false
	if state.step == 80:
		heading = stop.place
		sheet.chart(rules.places(state), index * 10, Canal.CHAPTERS[index], -1, badges)
		_g.desk.redraw()
		return
	for i in 10:
		var marked := false
		for o in bills:
			if o.to == i and not o.done and not o.late:
				marked = true
		var data := {
			"buy": "",
			"sell": "",
			"fair": "" if Fair.done(state, i) else Fair.title(state, i),
			"order": marked,
			"tale": (not state.river.extra and i in letter.targets) or passenger_at(i),
			"visited": index * 10 + i in state.river.visited,
			"done": index * 10 + i in state.river.served,
		}
		for row in Market.market(state, i):
			if row.low and row.stock:
				data.buy = row.good
			if row.high:
				data.sell = row.good
		badges.append(data)
	_chart()


func _chart() -> void:
	route = Freight.trip(state, dest)
	together = Connection.offer(self)
	sheet.chart(rules.places(state), state.step, stop.chapter, dest, badges)
	_g.desk.redraw()


func passenger_at(i: int) -> bool:
	return guest.get("leaf", -1) == state.river.leaf and guest.quay == i and guest.action != ""


func place(i: int) -> String:
	if i == 10:
		if state.river.leaf == Routes.endpoint(state):
			return "芦灯村船埠" if sheet.reverse else "白帆港船坞"
		if next_region < 0:
			return "选商路"
		return Canal.STOPS[next_region * 10 + (9 if sheet.reverse else 0)][1]
	return Canal.STOPS[state.river.leaf * 10 + i][1]


func _select(i: int, ticket := -1, source := -1) -> void:
	if state.step == 80 or i < 0 or i > 10:
		return
	if i == 10 and next_region < 0 and state.river.leaf != Routes.endpoint(state):
		_network(true)
		return
	page = "landing"
	dest = -1 if i == state.step % 10 else i
	express = ticket if dest >= 0 else -1
	stocking = source if dest >= 0 else -1
	_chart()
	_refresh()


func _commit(id: String, cue := "coin") -> bool:
	var result: String = rules.dispatch(state, id)
	if result == "":
		return false
	notice = result
	_g.sound.play(cue)
	_sync_desk()
	_refresh(true)
	return true


func _sail() -> void:
	if dest < 0 or route.is_empty() or not route.allowed:
		return
	before = sheet.stop
	heading = place(dest)
	var result: String = rules.dispatch(state, "go%d" % dest)
	if result.is_empty():
		return
	if express >= 0 and dest < 10:
		var paid: String = rules.dispatch(state, "fulfil%d" % express)
		if paid != "":
			result = paid
	notice = result
	if _g.fast_passages and route.cost == 1:
		sailed = 1.
		_dock(true)
		return
	flying = true
	sailed = 0.
	duration = clampf(.55 + route.cost * .32, .85, 2.4) * (.54 if _g.fast_passages else 1.)
	_g.sound.play("sail")
	_refresh(true)


func tick(dt: float) -> void:
	if not flying:
		return
	sailed = minf(sailed + dt / duration, 1.)
	var t := smoothstep(0., 1., sailed)
	_g.desk.place(sheet.cruise(before, dest, t), false)
	_g.desk.face(
		(
			sheet.cruise(before, dest, minf(1., t + .02))
			- sheet.cruise(before, dest, maxf(0., t - .02))
		)
	)
	if sailed >= 1.:
		_dock(false)


func _dock(persist: bool) -> void:
	_g.sound.play("dock" if dest == 10 else "arrive")
	_arrive(persist)


func distance(a: int, b: int) -> int:
	return Sheet.cost(state.river.leaf, a, b, state.river.get("net", {}).get("reverse", false))


# The named supplier remains the free route preview. A second, priced
# offer appears only when the present quay can fill the whole shortfall.
func _alongside(order: Dictionary, supplier: Dictionary) -> Dictionary:
	var here: int = state.step % 10
	if not supplier or supplier.at == here or space_needed(order) > Market.capacity(state):
		return {}
	var local := Freight.bundle(state, order)
	if not local or local.items.size() != space_needed(order) - rules.used(state):
		return {}
	if state.river.clock + distance(here, order.to) > order.time:
		return {}
	local.at = here
	return local


func salt_offer() -> bool:
	return (
		state.step in [0, 1]
		and state.river.net.lap == 0
		and 1 in letter.targets
		and not (state.flags.has("upper_fish") or state.flags.has("upper_scale"))
	)


func salt_buyers() -> String:
	var buyer: Dictionary = Market.market(state, 1)[3]
	var limit := "限%d包" % buyer.demand if buyer.high else ""
	return "葛嫂1包%d文，货栈每包%d文%s" % [Letters.GE_PRICE, buyer.sell, limit]


func spare_salt() -> Dictionary:
	if not salt_offer() or state.step != 0 or state.cargo["盐"] != 2:
		return {}
	if (dest != 1 and express != 0) or bills[0].done or bills[0].late:
		return {}
	if state.river.clock + distance(0, 1) + distance(1, bills[0].to) > bills[0].time:
		return {}
	var salt: Dictionary = Market.market(state)[3]
	return salt if salt.can_buy else {}


func _order(i: int, local := false) -> void:
	if i < 0 or i >= bills.size():
		return
	if local and not local_lots[i]:
		return
	var o: Dictionary = bills[i]
	if o.done or state.river.clock + distance(state.step % 10, o.to) > o.time:
		return
	var reason := hold_advice(i)
	if reason:
		notice = reason
		_refresh()
		return
	if o.available:
		var id := "fulfil%d" % i
		if _commit(id) and page == "market":
			Shop.deal(_g.hud, self, id)
		return
	if o.missing.is_empty():
		_select(o.to, i)
		return
	if space_needed(o) > Market.capacity(state):
		notice = "舱位不足。按 E 卖掉多余的货。"
		page = "market"
		_refresh()
		return
	var here: int = state.step % 10
	var lot: Dictionary = local_lots[i] if local else supplies[i]
	if lot.is_empty():
		notice = "这批货已断市。看看工坊和拍场。"
		_refresh()
		return
	if lot.at != here:
		_select(lot.at, -1, i)
		return
	if state.coins < lot.cost:
		notice = "备货还差 %d 文，先卖点货。" % (lot.cost - state.coins)
		page = "market"
		_refresh()
		return
	if not _commit("batch%d" % i):
		return
	# Buying authorises just this lot. Even a second supplier needs a
	# separate departure and purchase, with the chance to redraw the route.
	if bills[i].missing.is_empty():
		_select(o.to, i)
	elif supplies[i]:
		_select(supplies[i].at, -1, i)
	else:
		_select(here)


# The other manifest may free a place, but goods needed by both
# customers must be replaced. Never tell a through passenger to disembark.
func hold_advice(i: int) -> String:
	var bill: Dictionary = bills[i]
	var room := Market.capacity(state)
	if bill.done or space_needed(bill) <= room:
		return ""
	if guest and load_size(bill) > room:
		if guest.through:
			return "需%d格 · %s占舱到终点" % [load_size(bill), guest.name]
		return "先送%s下船  ·  客票 P" % guest.name
	var other: Dictionary = bills[1 - i]
	if (
		other.done
		or other.missing
		or state.river.clock + distance(state.step % 10, other.to) > other.time
	):
		return ""
	var needed := 0
	for good in Market.GOODS:
		needed += maxi(state.cargo[good] - other.need.get(good, 0), bill.need.get(good, 0))
	if needed > room:
		return ""
	return "先交第%d单  ·  空出%d格" % [2 - i, load_size(other)]


func load_size(o: Dictionary) -> int:
	var units := 0
	for n in o.need.values():
		units += n
	return units


func space_needed(o: Dictionary) -> int:
	var need: int = rules.used(state)
	for q in o.missing.values():
		need += q
	return need


# Never substitute a detour for the chosen destination. The cargo stays
# aboard until the player gives it away or explicitly confirms delivery.
func detour() -> Dictionary:
	if express < 0 or dest < 0 or route.is_empty():
		return {}
	var best := {}
	var here: int = state.step % 10
	for q in letter.targets:
		if q == here or q == dest:
			continue
		var leg := distance(here, q)
		if state.river.clock + leg > Freight.BELLS:
			continue
		var cost := leg + distance(q, dest)
		var delta: int = cost - route.cost
		if best and best.extra <= delta:
			continue
		var late: bool = state.river.clock + cost > bills[express].time
		best = {"quay": q, "extra": delta, "late": late}
	return best


func close(purchased := false) -> void:
	_g.rack.cancel()
	heirloom.close()
	flying = false
	sheet.hide()
	sheet.queue_free()
	sheet = null
	_g.chart.show()
	_g.desk.counters.show()
	_g.desk.boat.show()
	_g.modal = ""
	_g.story.trading = false
	_g.desk.set_focus(_focused, false)
	var deliver: bool = purchased and _g.story.inland()
	if deliver:
		_g.take_ship(rules.bonus(state))
	elif purchased:
		_g.message = "运河重游结束。"
	elif _g.story.inland():
		_g.message = "按 C 续跑 · " + rules.current(state).place
	_g._resting_view()
	_g._refresh()
	if not deliver:
		_g.desk.boat.basis = _basis
	_g.sound.play("dock" if purchased else "draw")


# One optional piece of work per eligible landing. Puzzles use the local
# manifest, lock boards and currents, and never read the seagoing vessel.
func _job() -> void:
	puzzle = preload("res://game/canal_jobs.gd").build(rules, state, sheet)
	if puzzle.is_empty():
		notice = "捞货得先腾一格舱。"
		return
	notice = "看河图和舱单，选好再动手。"
	page = "work"


func _answer(i: int) -> void:
	if i < 0 or i >= 3:
		return
	if puzzle.labels[i] != puzzle.answer:
		notice = puzzle.tip
		return
	page = "landing"
	_commit("work_" + puzzle.job)


# Rebuild the player's own receipts, never future opportunities. History
# stays available even when new business has replaced the last response.
func _ledger() -> void:
	accounts.clear()
	var sample := Canal.fresh(state.seed)
	for entry in state.receipts:
		var quay: String = (
			rules.current(sample).place if sample.step == 80 else rules.places(sample)[sample.step]
		)
		var name: String = "船工"
		var prev: int = sample.coins
		if entry is int:
			var day: Dictionary = rules.current(sample)
			name = day.speaker + " · " + day.choices[entry].label
		elif entry is Array:
			name = "集市"
		elif entry.begins_with("~"):
			name = Freight.ledger_name(entry.substr(1))
		var line: String = rules.replay(sample, entry)
		accounts.append(
			{
				"place": quay,
				"who": name,
				"text": line,
				"change": sample.coins - prev,
				"money": sample.coins
			}
		)
	accounts.reverse()
	leaf = 0
	page = "book"


func _quay(p: Vector2) -> int:
	return sheet.quay_at(_g.desk.paper_at(p))


func _release_chip(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		pointer = e.position
		if holding == "helm":
			var i := _quay(pointer)
			if i >= 0 and i != dest and not (i == 10 and next_region == -1):
				_select(i)
		_g.hud.queue_redraw()
	elif e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var id := ""
		if holding == "helm":
			if _quay(e.position) >= 0:
				_select(_quay(e.position))
		else:
			id = Shop.drop_action(self, e.position)
		holding = ""
		grabbed = -1
		if id != "" and _commit(id):
			Shop.deal(_g.hud, self, id, e.position)
		else:
			_refresh()
	elif (
		(e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE)
		or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT)
	):
		cancel_chip()


func cancel_chip() -> void:
	if holding == "helm":
		_select(state.step % 10)
	holding = ""
	grabbed = -1
	_refresh()


func _back() -> void:
	if page == "manifest":
		page = _before_ticket
		_refresh()
	elif page != "landing":
		page = "landing"
		_refresh()
	elif dest >= 0:
		_select(state.step % 10)
	else:
		close()


func _bid_route(i: int) -> void:
	if i >= bid_quotes.size() or not bid_quotes[i].aboard:
		return
	var q: Dictionary = bid_quotes[i]
	if q.cost == 0:
		_panel("market")
	else:
		_select(q.at)
		notice = "%s收%s%d件，共%d文。靠岸再卖。" % [q.place, q.good, q.count, q.total]


func _afternoon(id: String) -> void:
	if not afternoon or Afternoon.sheet(self) != afternoon:
		return
	var news: Dictionary = afternoon.news
	var lot: Dictionary = afternoon.sale
	if id == "last_call" and news and dest < 0:
		if news.at != state.step % 10:
			_select(news.at)
		else:
			action(news.kind)
	elif id == "last_trade" and lot and dest < 0:
		_select(lot.at)
	elif lot and lot.cost:
		if id == "last_join%d" % lot.index and news.get("at", -1) == lot.at and dest < 0:
			_select(lot.at)
		elif id != "last_buy%d" % lot.index or dest != lot.at:
			return
		for _i in lot.n:
			rules.dispatch(state, "buy%d" % lot.index)
		notice = "%s%d装船，花了%d文。" % [lot.good, lot.n, lot.cost]
		_sync_desk()
		_refresh(true)
		_g.sound.play("coin")


func _sell_spares(id: String) -> void:
	var q := Quotes.sale(self)
	if not q or id != "quay_sale%d" % q.index:
		return
	for _i in q.count:
		rules.dispatch(state, "sell%d" % q.index)
	notice = "卖出%s%d件，收了%d文。" % [q.good, q.count, q.total]
	_sync_desk()
	_refresh(true)
	_g.sound.play("coin")


func _fair() -> void:
	if Fair.title(state).is_empty():
		return
	if not Fair.started(state):
		_commit("fair_open", "draw")
	page = "fair"
	_refresh()


func _panel(id: String) -> void:
	if id == "ledger":
		if page == "book":
			page = "landing"
		else:
			_ledger()
	elif id == "seals":
		page = "seals"
	elif state.step == 80:
		if page == "landing" and id == "pay" and rules.dispatch(state, id) != "":
			close(true)
		elif page == "landing" and id in ["rig", "turn"] and rules.dispatch(state, id) != "":
			_g.sound.play("coin" if id == "rig" else "draw")
			_arrive()
			if id == "turn":
				_network()
		return
	elif id == "patron" and charter and not bills[1].done:
		page = "patron" if page != "patron" else "landing"
	elif id == "charter" and page == "patron":
		if _commit("charter"):
			_select(state.step % 10)
		return
	elif id == "fair":
		_fair()
		return
	elif id == "pilot" and rules.can_pilot(state):
		_job()
	elif id in ["deals", "market", "letter", "guide"]:
		page = "landing" if page == id else id
	else:
		return
	_g.sound.play("draw")
	_refresh()


func _pick(i: int) -> void:
	if i < 0 or i > 2:
		return
	match page:
		"manifest":
			if can_board and i < 2:
				_passenger("board%d" % i)
			elif i == 0:
				_passenger("guest_route" if guest.get("call", {}) else "visit")
		"work":
			_answer(i)
			_refresh()
		"deals", "letter":
			var id := ("deal" if page == "deals" else "letter") + str(i)
			if _commit(id):
				if page == "deals":
					page = "landing"
				_refresh()
		"landing", "market":
			if page == "landing" and afternoon and dest < 0 and i in [0, 1]:
				_afternoon("last_call" if i == 0 else "last_trade")
			else:
				_order(i)


func _network(pending := false) -> void:
	if state.step >= 80:
		return
	network = Routes.options(rules, state)
	route_pending = pending or dest == 10
	var exits := Routes.choices(state)
	choice = next_region if next_region >= 0 or exits.is_empty() else exits[0]
	# Start with a fresh three-region passage. A player who picked a route
	# already always sees that route again, even when the offer changes.
	if next_region < 0 and exits.size() > 2:
		var n: Dictionary = state.river.net
		var fresh := [4, 5, 6, 2, 1, 3] if n.reverse else [1, 3, 2, 6, 4, 5]
		if state.seed % 2 == 1:
			fresh[0] = 5 if n.reverse else 3
			fresh[1] = 4 if n.reverse else 1
		for at in fresh:
			if at in exits and not at in n.seen:
				choice = at
				break
	page = "network"
	_refresh()


func _confirm_region() -> void:
	if choice >= 0 and choice != next_region and not _commit("plan%d" % choice, "draw"):
		return
	if route_pending or choice < 0:
		_select(10)
	else:
		page = "landing"
		_refresh()


func _passenger(id: String) -> void:
	if id == "manifest":
		if page == "manifest":
			_back()
		elif can_board or guest:
			_before_ticket = page
			page = "manifest"
			_refresh()
	elif id == "guest_route" and page == "manifest" and guest.get("call", {}):
		if express >= 0 and dest == guest.quay:
			page = "landing"
			_refresh()
		else:
			_select(guest.quay)
	elif id == "visit" and guest.get("ready", false):
		if _commit("visit"):
			page = "landing"
	elif page == "manifest" and can_board and _commit(id, "draw"):
		if _before_ticket == "network" and route_pending:
			_select(10)
		else:
			page = "landing"


func _close_reader() -> void:
	heirloom.close()
	_g.rack.cancel()
	page = _from_page
	_refresh()


func _routing(id: String) -> void:
	if id == "heirloom" or id.match("scroll?"):
		var index := -1
		if id != "heirloom":
			if id[-1] not in "012345678" or int(id[-1]) not in _g.story.rolls:
				return
			index = int(id[-1])
		_from_page = page
		_g.rack.animate(index if index >= 0 else 4)
		heirloom.open(_g, index)
		page = "heirloom"
		_refresh()
	elif id == "network":
		if page == "network":
			_back()
		else:
			_network()
	elif id in ["manifest", "guest_route", "visit", "board0", "board1"]:
		_passenger(id)
	elif page == "network":
		if id == "set_region":
			_confirm_region()
		elif id.begins_with("region") and int(id[-1]) in Routes.choices(state):
			choice = int(id[-1])
			_g.sound.play("click")
			_refresh()


# A bulk click has one animation and checkpoint. The receipts remain
# ordinary trades. Stop at the first change in price, even mid-stack.
func _bulk(id: String) -> void:
	var i := int(id[-1])
	var key := "buy" if id.begins_with("buy") else "sell"
	var row: Dictionary = Market.market(state)[i]
	var count := 0
	for _slot in Market.capacity(state):
		if Market.market(state)[i][key] != row[key] or rules.dispatch(state, id) == "":
			break
		count += 1
	if count:
		notice = (
			"%s%s × %d  ·  %d 文"
			% ["买入" if key == "buy" else "卖出", row.good, count, count * row[key]]
		)
		_sync_desk()
		_refresh(true)
		_g.sound.play("coin")
		Shop.deal(_g.hud, self, id, Vector2.INF, count)


func action(id: String) -> void:
	if id == "menu":
		_g.act("menu")
		return
	if flying:
		if id in ["canal_skip", "back", "canal_close"]:
			tick(5.)
		elif id == "market" and dest >= 0 and dest < 10:
			tick(5.)
			_panel("market")
		return
	if page == "heirloom":
		if heirloom.action(_g, id):
			_close_reader()
	elif id in ["back", "canal_close"]:
		_back()
	elif (
		(
			id
			in [
				"network",
				"manifest",
				"guest_route",
				"visit",
				"board0",
				"board1",
				"heirloom",
				"set_region"
			]
		)
		or id.match("scroll?")
		or id.begins_with("region")
	):
		_routing(id)
	elif id == "detour" and page == "landing":
		var turn := detour()
		if turn:
			_select(turn.quay)
	elif (
		id in ["bid_route0", "bid_route1", "bid_route2", "bid_route3"]
		and page in ["fair", "landing"]
	):
		_bid_route(int(id[-1]))
	elif id == "bid_market" and page == "fair" and bid_quotes:
		_panel("market")
	elif id == "view_bids" and page == "landing" and bid_quotes:
		_fair()
	elif id.begins_with("quay_sale") and page == "landing" and dest == -1:
		_sell_spares(id)
	elif id.begins_with("last_") and page == "landing":
		_afternoon(id)
	elif id.begins_with("pack_next_") and page == "landing":
		var offer := Connection.offer(self)
		if offer and offer == together and id == offer.id:
			for i in offer.items:
				rules.dispatch(state, "buy%d" % i)
			notice = "%s留给「%s」，不用再去%s。" % [offer.label, offer.title, place(offer.skip)]
			_sync_desk()
			_refresh(true)
			_g.sound.play("coin")
	elif id.begins_with("ship_extra") and page == "landing" and together.is_empty():
		var offer := Quotes.spare(self)
		if offer and id == "ship_extra%d" % offer.index:
			_commit("buy%d" % offer.index)
	elif id == "spare_salt" and page == "landing":
		if spare_salt() and _commit("buy3"):
			_select(1)
	elif id in ["local0", "local1"] and page in ["landing", "market"]:
		_order(int(id[-1]), true)
	elif id in ["resume0", "resume1"] and page == "letter":
		var i := int(id[-1])
		if i < bills.size() and bills[i].missing.is_empty() and not bills[i].available:
			_order(i)
	elif id == "market_here" and page == "landing":
		_panel("market")
	elif id == "read_note":
		_panel("letter")
	elif id == "gate" and page == "landing":
		_select(10)
	elif id.begins_with("goto"):
		_select(int(id.substr(4)))
	elif id.begins_with("pick") or id.begins_with("bill"):
		_pick(int(id[-1]))
	elif id == "sail" and page == "landing":
		_sail()
	elif id.begins_with("fair_") and page == "fair":
		if FairFace.stage(self, id):
			_g.sound.play("click")
			_refresh()
		else:
			_commit(id, "card")
	elif page == "book" and id in ["older", "newer"]:
		leaf = clampi(
			leaf + (1 if id == "older" else -1), 0, maxi(0, ceili(accounts.size() / 6.) - 1)
		)
		_refresh()
	elif (
		page == "market"
		and (id.begins_with("buy") or id.begins_with("sell") or id.begins_with("fulfil"))
	):
		if _commit(id):
			Shop.deal(_g.hud, self, id)
	else:
		_panel(id)


func _key(code: Key) -> void:
	match code:
		KEY_ESCAPE, KEY_C:
			action("back")
		KEY_M:
			action("heirloom")
		KEY_N:
			action("turn" if state.step == 80 else "network")
		KEY_P:
			action("manifest")
		KEY_J:
			action("ledger")
		KEY_LEFT, KEY_RIGHT:
			if page == "network":
				var exits := Routes.choices(state)
				if exits:
					var index := exits.find(choice) + (1 if code == KEY_RIGHT else -1)
					action("region%d" % exits[posmod(index, exits.size())])
			elif page == "book":
				action("older" if code == KEY_LEFT else "newer")
			elif page == "landing" and state.step < 80 and not flying:
				var next := posmod(
					(dest if dest >= 0 else state.step % 10) + (1 if code == KEY_RIGHT else -1), 11
				)
				_select(next)
		KEY_E:
			action("market")
		KEY_R:
			action("rig" if state.step == 80 else "pilot")
		KEY_G:
			action("goto10")
		KEY_T:
			action("fair")
		KEY_B:
			action("patron")
		KEY_D:
			action("deals")
		KEY_L:
			action("letter")
		KEY_H:
			action("guide")
		KEY_ENTER, KEY_SPACE:
			if page == "network":
				action("set_region")
			elif flying:
				action("canal_skip")
			elif state.step < 80:
				action("sail")
			# A second Space meant to skip a fast docking must not buy the ship.
			elif code == KEY_ENTER or not _g.fast_passages:
				action("pay")
		KEY_1, KEY_2, KEY_3:
			action("pick%d" % (code - KEY_1))


func input(e: InputEvent) -> void:
	if page == "heirloom":
		if heirloom.input(_g, e):
			_close_reader()
		return
	if not holding.is_empty():
		_release_chip(e)
		return
	if not flying and page in ["network", "landing"] and _g.take_scroll(e):
		return
	if e is InputEventKey and e.pressed and not e.echo:
		_key(e.keycode)
	elif e is InputEventMouseMotion:
		_g.hud.point(e.position)
		var i := -1
		if page == "landing" and not flying and state.step < 80 and _g.hud.hover == "":
			i = _quay(e.position)
		if i != mouse_quay:
			mouse_quay = i
			_g.hud.queue_redraw()
		if mouse_quay >= 0:
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	elif e is InputEventMouseButton and e.pressed and not e.double_click:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			action("back")
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if page == "market" and Shop.pick(self, e.position):
				pointer = e.position
				_refresh()
				return
			var key: String = _g.hud.hit(e.position)
			if (
				e.shift_pressed
				and page == "market"
				and (key.begins_with("buy") or key.begins_with("sell"))
			):
				_bulk(key)
			elif key == "" and page == "landing" and state.step < 80 and not flying:
				var i := _quay(e.position)
				if i == state.step % 10:
					holding = "helm"
				elif i >= 0:
					_select(i)
			else:
				action(key)
