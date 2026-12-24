extends RefCounted
## The ocean atlas never supplies a ship position here. Region 0 and region 7
## are the two piers. Each departure renews a market, not a captain's chart.
const Water = preload("res://game/waterways.gd")
const Forecast = preload("res://game/river_forecast.gd")
const Market = preload("res://game/canal_market.gd")
const Guests = preload("res://game/passengers.gd")
const VALUE := 15
const RIG := 16
const CROSS = Guests.CROSS
const TALES := [
	"给葛嫂捎盐，带回碗样",
	"替窑主拍下两批货",
	"找小白小青认蓝布",
	"第五刻前上台奉茶",
	"三座埠头各解一次急",
	"闯过蟹爪沙，带回六文",
	"百船埠借料连做三单",
	"末班船上有一碗热粥"
]


# Before the network, whole-number choices advanced one quay. Opening the
# freight book kept that berth and only a lock could change the region.
# The current market forgets older charters, but their receipts survive.
static func _legacy_charters(receipts: Array) -> Array:
	var taken := []
	var quays := 0
	var locks := 0
	for entry in receipts:
		if entry is int:
			quays += 1
		elif entry is String:
			if entry == "~go10":
				locks += 1
			elif entry == "~charter":
				taken.append(quays / 10 + locks)
	return taken


static func enroll(s: Dictionary) -> String:
	var r: Dictionary = s.river
	var dock: bool = s.step == 80
	var here: int = 7 if dock else r.leaf
	# In-flight saves retain their exact stocks and clock until the next gate.
	var path := [0] if here == 0 else [0, here]
	r.net = {
		"reverse": false,
		"lap": 0,
		"path": path,
		"plan": -1,
		"seen": range(8 if r.extra else here + 1),
		"guest": {},
		"memory": {},
		"rig": 0,
		"seals": [],
		"taken": _legacy_charters(s.receipts),
		"start_cash": s.coins,
		"start_orders": r.orders,
		"start_fees": r.fees,
		"fare": "",
		"at_start": s.step == 0 and r.clock == 0
	}
	if dock:
		r.leaf = 7
		return "回到白帆港。可签船契，或带货回村。"
	return "按 1 装两包盐，空格送往鱼鲞街。按 N 选商路，P 捎客。" if s.step == 0 else "续上旧账。按 N 挑下一段水路。"


static func endpoint(s: Dictionary) -> int:
	return 0 if s.river.net.reverse else 7


static func choices(s: Dictionary) -> Array[int]:
	var result: Array[int] = []
	if s.step >= 80 or s.paid:
		return result
	var r: Dictionary = s.river
	var n: Dictionary = r.net
	if r.leaf == endpoint(s):
		return result
	result.append(endpoint(s))
	if n.path.size() == 1:
		for q in range(1, 7):
			result.append(q)
	elif not CROSS[r.leaf] in n.path:
		result.append(CROSS[r.leaf])
	return result


static func earns_seal(s: Dictionary) -> bool:
	var r: Dictionary = s.river
	if s.step >= 80 or r.leaf in r.net.seals:
		return false
	var sold: Dictionary = r.market.sold
	return not r.market.paid.is_empty() or sold.size() >= 2 or 3 in sold.values()


static func _arrive(s: Dictionary, at: int) -> void:
	var n: Dictionary = s.river.net
	s.step = at * 10 + int(n.reverse) * 9
	n.path.append(at)
	if at not in n.seen:
		n.seen.append(at)
	n.plan = -1
	s.river.extra = 0


# Called after validating the selected edge and charging the lock fee.
static func cross_gate(s: Dictionary, result: String) -> String:
	var r: Dictionary = s.river
	var n: Dictionary = r.net
	if earns_seal(s):
		n.seals.append(r.leaf)
		result += "  ·  新船印抵%d文" % VALUE
	n.at_start = false
	if r.leaf == endpoint(s):
		n.fare = Guests.settle(s)
		n.guest = {}
		s.step = 80
		result += "  ·  " + ("到芦灯村" if n.reverse else "到白帆港")
	else:
		_arrive(s, n.plan)
	r.last_reach = result
	return result


static func turn(s: Dictionary) -> String:
	var r: Dictionary = s.river
	var n: Dictionary = r.net
	n.lap += 1
	n.reverse = not n.reverse
	n.path = []
	n.start_cash = s.coins
	n.start_fees = r.fees
	n.start_orders = r.orders
	n.at_start = true
	n.fare = ""
	_arrive(s, r.leaf)
	return "白帆港开船，逆流回村。河图从右往左走。" if n.reverse else "芦灯开船。看看这回哪条商路有赚头。"


static func rig(s: Dictionary) -> String:
	if s.coins < RIG or s.river.net.rig:
		return ""
	s.coins -= RIG
	s.river.net.rig = 1
	return "船匠钉好边舱，收十六文。能多带一件货了。"


static func plan(s: Dictionary, leaf: int) -> String:
	var n: Dictionary = s.river.net
	if leaf == n.plan or leaf not in choices(s):
		return ""
	n.plan = leaf
	return "出闸后" + ("直达终点河段。" if leaf == endpoint(s) else "走支流。") + "按 G 看过闸水路。"


static func boarding(s: Dictionary) -> bool:
	return Guests.taking_fares(s)


static func board(s: Dictionary, i: int) -> String:
	if not boarding(s):
		return ""
	var line := Guests.board(s, i)
	if line:
		s.river.net.plan = s.river.net.guest.leaf
	return line


static func _future(s: Dictionary, at: int) -> Dictionary:
	var n: Dictionary = s.river.net
	var future := {
		"seed": s.seed,
		"step": at * 10 + int(n.reverse) * 9,
		"coins": s.coins,
		"paid": false,
		"cargo": s.cargo,
		"river": {"net": n, "leaf": at, "clock": 0, "extra": 0}
	}
	Market.init(future)
	return future


static func preview(s: Dictionary, at: int) -> Dictionary:
	return Market.orders(_future(s, at))[0]


# Quote one reproducible run, not the best possible margin. Buy the full
# load at the posted suppliers and exclude non-cash rewards and exit fees.
static func estimate(future: Dictionary, order: Dictionary) -> Dictionary:
	var cost := 0
	var time := 0
	var left: Dictionary = order.need.duplicate()
	var origin: int = future.step % 10
	var region: int = future.river.leaf
	for supplier in order.sources:
		time += Water.cost(region, origin, supplier)
		origin = supplier
		for quote in Market.market(future, supplier):
			var count := mini(left.get(quote.good, 0), quote.stock)
			if count:
				cost += count * quote.buy
				left[quote.good] -= count
	time += Water.cost(region, origin, order.to)
	return {"cost": cost, "profit": order.pay - cost, "time": time}


static func options(m, s: Dictionary) -> Array[Dictionary]:
	var n: Dictionary = s.river.net
	var allowed := choices(s)
	var tickets: Array = Guests.offers(s) if boarding(s) else [n.guest]
	var result: Array[Dictionary] = []
	for i in 8:
		var future := _future(s, i)
		var order := Market.orders(future)[0]
		var forecast := Forecast.quote(m, s, i, endpoint(s), earns_seal(s)) if i in allowed else {}
		var items := PackedStringArray()
		for good in order.need:
			items.append("%s%d" % [good, order.need[good]])
		var guest := ""
		var fare := 0
		var direct := 0
		for person in tickets:
			if person.get("leaf", -1) == i:
				guest = person.name
				fare = person.fee
				direct = person.get("direct", 0)
		result.append(
			{
				"name": m.CHAPTERS[i],
				"open": i in allowed,
				"guest": guest,
				"fare": fare,
				"direct": direct,
				"forecast": forecast,
				"place": m.STOPS[i * 10 + int(n.reverse) * 9][1],
				"detour": n.path.size() > 1 and i != endpoint(s),
				"order": "%s · 收%d文" % [" ".join(items), order.pay],
				"goods": " ".join(items),
				"pay": order.pay,
				"outlook": Market.outlook(s, i, n.reverse, n.lap),
				"tale": TALES[i],
				"gain": "船印已领" if i in n.seals else "新船印 · 可抵%d文" % VALUE
			}
		)
	return result
