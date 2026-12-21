extends RefCounted
## Free navigation shares the original captain's money, promises and cargo.
## Each order, sale, stop or move is a separate, deterministic receipt.
const Water = preload("res://game/waterways.gd")
const Market = preload("res://game/canal_market.gd")
const Fair = preload("res://game/canal_fair.gd")
const Letters = preload("res://game/canal_letters.gd")
const Charters = preload("res://game/charters.gd")
const Routes = preload("res://game/river_routes.gd")
const BELLS := Water.BELLS
const NIGHT := 4


static func _reach(s: Dictionary, leaf: int) -> void:
	var r: Dictionary = s.river
	r.leaf = leaf
	r.clock = 0
	r.chartered = false
	r.origin = s.coins
	r.fair = {}
	r.market = {}
	r.visited = [s.step]
	s.bought = 0
	s.piloted = ""
	Market.init(s)


static func _open(s: Dictionary) -> String:
	var prior: Array[int] = []
	for i in s.step:
		prior.append(i)
	var pilot: String = s.piloted
	s.river = {
		"served": prior,
		"worked": [],
		"story": {},
		"extra": 0,
		"orders": 0,
		"stops": 0,
		"fees": 0,
		"last_reach": "",
		"leaf": 7,
		"clock": 0
	}
	if s.step < 80:
		_reach(s, s.step / 10)
		if pilot != "":
			s.river.worked.append(s.step)
			s.piloted = pilot
		for i in range(s.river.leaf * 10, s.step):
			s.river.worked.append(i)
	return "点左下装两包盐。花 4 文，走 2 刻到鱼鲞街，收 18 文。" if s.step == 0 else "船已系好。点河图选去处。"


# The next shipper posts the manifest upriver. Use a scratch market so
# reading the board cannot replenish stocks or advance the player's clock.
static func forecast(s: Dictionary) -> String:
	if not s.has("river") or s.step >= 70 or s.river.extra:
		return ""
	var future := {
		"seed": s.seed,
		"paid": false,
		"step": (s.river.leaf + 1) * 10,
		"cargo": s.cargo,
		"river": {"leaf": s.river.leaf + 1, "clock": 0}
	}
	Market.init(future)
	var order := Market.orders(future)[0]
	var cargo := PackedStringArray()
	for good in order.need:
		cargo.append("%s%d" % [good, order.need[good]])
	return "下折先收%s，给 %d 文。可提前备货。" % ["、".join(cargo), order.pay]


static func trip(s: Dictionary, target: int) -> Dictionary:
	if (
		not s.has("river")
		or s.paid
		or s.step >= 80
		or target < 0
		or target > 10
		or target == s.step % 10
	):
		return {}
	var r: Dictionary = s.river
	var rev: bool = r.get("net", {}).get("reverse", false)
	var cost := Water.cost(r.leaf, s.step % 10, target, rev)
	var arrival: int = r.clock + cost
	var exit_time := 0 if target == 10 else Water.cost(r.leaf, target, 10, rev)
	var due := maxi(0, arrival + exit_time - BELLS) * NIGHT
	return {
		"cost": cost,
		"arrival": arrival,
		"late": due,
		"fee": mini(s.coins, due) if target == 10 else 0,
		"allowed": target == 10 or arrival <= BELLS,
		"exit": exit_time
	}


static func _sail(m, s: Dictionary, target: int) -> String:
	var plan := trip(s, target)
	if plan.is_empty() or not plan.allowed:
		return ""
	var r: Dictionary = s.river
	if r.has("net"):
		if target == 10 and r.leaf != Routes.endpoint(s) and r.net.plan not in Routes.choices(s):
			return ""
		r.net.at_start = false
	r.clock = plan.arrival
	s.piloted = ""
	if target < 10:
		return _land(m, s, target, plan.cost)
	s.coins -= plan.fee
	r.fees += plan.fee
	var money: int = s.coins - r.origin
	var line := "过闸 · 本折现钱 %+d 文" % money
	if plan.fee:
		line += "（含夜航费 %d 文）" % plan.fee
	if r.has("net"):
		line = Routes.cross_gate(s, line.replace("本折", "本段"))
		if s.step < 80:
			_reach(s, s.step / 10)
		return line
	r.last_reach = line
	s.step = 80 if r.extra else (r.leaf + 1) * 10
	if s.step < 80:
		_reach(s, s.step / 10)
	return line


static func _land(m, s: Dictionary, target: int, cost: int) -> String:
	var r: Dictionary = s.river
	s.step = r.leaf * 10 + target
	r.stops += 1
	if not r.visited.has(s.step):
		r.visited.append(s.step)
	if r.worked.has(s.step):
		s.piloted = "used"
	var place: String = m.STOPS[s.step][1]
	for order in Market.orders(s):
		if order.to == target and not order.done:
			if order.late:
				return "%s已收摊。这批货还能卖给集市。" % order.title
			if order.available:
				return "到了%s。货齐了，点货单领 %d 文。" % [place, order.pay]
			return "到了%s。%s" % [place, order.reason]
	return "%s靠岸，走了 %d 刻。" % [place, cost]


static func _shipyard(m, s: Dictionary, id: String) -> String:
	var r: Dictionary = s.river
	if id == "pay" and m.ready(s):
		s.coins = m.capital(s) - m.PRICE
		for key in s.cargo:
			s.cargo[key] = 0
		s.paid = true
		return "阿澜把归燕号的缆绳递给你。"
	if r.has("net"):
		if id == "turn":
			var greeting := Routes.turn(s)
			_reach(s, s.step / 10)
			return greeting
		return Routes.rig(s) if id == "rig" else ""
	if m.ready(s) or not id.begins_with("extra") or not _index(id, 5, 8):
		return ""
	r.extra += 1
	s.step = int(id[-1]) * 10
	# A penniless crew gets working stock, never gains by sailing straight
	# back to the yard. They still have to find a buyer for the consignment.
	if m.capital(s) < 8 and m.used(s) < m.CAPACITY:
		s.cargo[m.GOODS[int(id[-1]) % 5]] += 1
	_reach(s, int(id[-1]))
	return "船行包了回程。每张货单多付二十文，出闸就回船坞。"


static func _index(id: String, start: int, upper: int) -> bool:
	return id.length() == start + 1 and id[-1] in "0123456789" and int(id[-1]) < upper


static func _job(m, s: Dictionary, id: String) -> String:
	var action: String = m.pilot_action(s)
	if action.is_empty() or id != "work_" + action or s.river.worked.has(s.step):
		return ""
	var line: String = m.pilot_reward(s, action)
	if line != "":
		s.river.worked.append(s.step)
	return line


static func _local(m, s: Dictionary, id: String) -> String:
	if id.begins_with("go") and (id == "go10" or _index(id, 2, 10)):
		return _sail(m, s, int(id.substr(2)))
	if id.begins_with("deal") and _index(id, 4, 3) and not s.river.served.has(s.step):
		var result: String = m.errand(s, int(id[-1]))
		if result != "":
			s.river.served.append(s.step)
		return result
	if id.begins_with("work_"):
		return _job(m, s, id)
	if id.begins_with("letter") and _index(id, 6, 3) and s.river.extra == 0:
		return Letters.act(s, int(id[-1]))
	if id.begins_with("fair_"):
		return Fair.act(s, id)
	return _trade(m, s, id)


static func _trade(m, s: Dictionary, id: String) -> String:
	if id == "charter":
		var line := Charters.claim(s)
		if line and s.river.has("net"):
			s.river.net.taken.append(s.river.leaf)
		return line
	if id in ["batch0", "batch1"]:
		var lot := bundle(s, Market.orders(s)[int(id[-1])])
		if (
			lot.is_empty()
			or lot.cost > s.coins
			or m.used(s) + lot.items.size() > Market.capacity(s)
		):
			return ""
		for i in lot.items:
			Market.act(s, "buy%d" % i)
		return "%s装船，花了 %d 文。" % [lot.label, lot.cost]
	if (
		(id.begins_with("buy") and _index(id, 3, 5))
		or (id.begins_with("sell") and _index(id, 4, 5))
	):
		return Market.act(s, id)
	if id in ["fulfil0", "fulfil1"]:
		var result := Market.act(s, id)
		if result != "":
			s.river.orders += 1
		return result
	return ""


static func _network(m, s: Dictionary, id: String) -> String:
	if id.begins_with("plan") and _index(id, 4, 8):
		var result := Routes.plan(s, int(id[-1]))
		return "" if result == "" else "下一段 · %s。按 G 看过闸水路。" % m.CHAPTERS[s.river.net.plan]
	if id in ["board0", "board1"]:
		return Routes.board(s, int(id[-1]))
	if id == "visit":
		return Routes.Guests.visit(s)
	return _local(m, s, id)


static func act(m, s: Dictionary, id: String) -> String:
	if s.paid or id.length() > 128:
		return ""
	var line := ""
	if id == "network" and not s.get("river", {}).has("net"):
		if not s.has("river"):
			_open(s)
		line = Routes.enroll(s)
	elif not s.has("river"):
		if id == "open":
			line = _open(s)
	elif s.step == 80:
		line = _shipyard(m, s, id)
	elif s.river.has("net"):
		line = _network(m, s, id)
	else:
		line = _local(m, s, id)
	if line != "":
		s.receipts.append("~" + id)
		s.last = line
	return line


static func ledger_name(id: String) -> String:
	if id in ["visit", "board0", "board1"]:
		return "捎客"
	if id.begins_with("plan"):
		return "选商路"
	if id in ["turn", "rig", "charter", "network"]:
		return {"turn": "返程", "rig": "扩船舱", "charter": "包船", "network": "商路簿"}[id]
	for key in [
		"go", "batch", "buy", "sell", "fulfil", "fair_", "letter", "work_", "deal", "extra", "pay"
	]:
		if id.begins_with(key):
			return {
				"go": "行船",
				"batch": "备货",
				"buy": "买货",
				"sell": "出货",
				"fulfil": "交单",
				"fair_": "行市",
				"letter": "捎信",
				"work_": "船工",
				"deal": "码头",
				"extra": "回运",
				"pay": "船契"
			}[key]
	return "开账"


# The manifest is a convenience for the exact same posted prices and stock.
# Distant suppliers can recommend a quay, but cannot debit the player.
static func bundle(s: Dictionary, order: Dictionary, at := -1) -> Dictionary:
	if order.done or order.late or order.missing.is_empty():
		return {}
	var items: Array[int] = []
	var captions := PackedStringArray()
	var price := 0
	var quotes := Market.market(s, at)
	for i in quotes.size():
		var row: Dictionary = quotes[i]
		var n := mini(order.missing.get(row.good, 0), row.stock)
		if n > 0:
			for unit in n:
				items.append(i)
			captions.append("%s%d" % [row.good, n])
			price += row.buy * n
	if not items:
		return {}
	return {"cost": price, "items": items, "label": " ".join(captions)}
