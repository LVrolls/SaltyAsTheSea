extends RefCounted
## Follow the two ordinary delivery buttons on a disposable copy of the
## hold. An optional purchase, passenger visit or charter changes the bet.
const Market = preload("res://game/canal_market.gd")
const Supplies = preload("res://game/river_connection.gd")
const Water = preload("res://game/waterways.gd")


static func _sail(s: Dictionary, to: int) -> void:
	var r: Dictionary = s.river
	r.clock += Water.cost(r.leaf, s.step % 10, to, r.net.reverse)
	s.step = r.leaf * 10 + to


static func _deliver(s: Dictionary, i: int, tally: Dictionary) -> bool:
	var order := Market.orders(s)[i]
	var cargo := 0
	for count in s.cargo.values():
		cargo += count
	for count in order.missing.values():
		cargo += count
	if cargo > Market.capacity(s):
		var units := 0
		for count in order.need.values():
			units += count
		tally.blocked = ("首单" if i == 0 else "次单") + "缺%d格" % (cargo - Market.capacity(s))
		tally.reason = "先卖余货"
		if units > Market.capacity(s) and s.river.net.guest:
			tally.reason = "客人占一格"
		return false
	for piece in Market.capacity(s) + 1:
		if order.missing.is_empty():
			_sail(s, order.to)
			if not Market.act(s, "fulfil%d" % i).is_empty():
				return true
			break
		var lot := Supplies.supply(s, order)
		if not lot:
			break
		_sail(s, lot.at)
		# Before the two local bills have been paid the captain may not
		# have the stake yet. Quote it separately, never as earned money.
		var lack := maxi(0, lot.cost - s.coins)
		s.coins += lack
		tally.short += lack
		for index in lot.items:
			if Market.act(s, "buy%d" % index).is_empty():
				tally.blocked = "备货不足"
				return false
		if i == 0:
			tally.first += lot.cost
		order = Market.orders(s)[i]
	tally.blocked = "需另找货源"
	return false


# Compare a passenger call with the same buy/ship sequence. The dry
# run must include returning for cargo the skipper hasn't bought yet.
static func order_time(source: Dictionary, i: int, via: int = -1, alight := false) -> int:
	var s := source.duplicate()
	s.cargo = source.cargo.duplicate()
	s.river = source.river.duplicate()
	s.river.market = source.river.market.duplicate(true)
	if via >= 0:
		_sail(s, via)
	if alight:
		s.river.net = source.river.net.duplicate()
		s.river.net.guest = {}
	var tally := {"first": 0, "short": 0, "blocked": "", "reason": ""}
	if not _deliver(s, i, tally):
		return -1
	return s.river.clock


static func _reach(m, s: Dictionary, leaf: int) -> Dictionary:
	var r: Dictionary = s.river
	r.leaf = leaf
	r.clock = 0
	s.step = leaf * 10 + (9 if r.net.reverse else 0)
	Market.init(s)
	var purse: int = s.coins
	var trust: int = s.reputation
	var tally := {"first": 0, "short": 0, "blocked": "", "reason": "", "capital": -1}
	for i in 2:
		if not _deliver(s, i, tally):
			return tally
	var gate: Dictionary = m.Freight.trip(s, 10)
	s.coins -= gate.fee
	tally.free = Water.BELLS - gate.arrival
	tally.gain = s.coins - purse - tally.short
	tally.rep = s.reputation - trust
	if leaf not in r.net.seals:
		r.net.seals.append(leaf)
	return tally


static func quote(m, source: Dictionary, next: int, end: int, earned: bool) -> Dictionary:
	var n: Dictionary = source.river.net.duplicate()
	n.seals = n.seals.duplicate()
	if earned:
		n.seals.append(source.river.leaf)
	var s := {
		"seed": source.seed,
		"paid": false,
		"cargo": source.cargo.duplicate(),
		"coins": source.coins - m.Freight.trip(source, 10).fee,
		"reputation": source.reputation,
		"river": {"net": n, "extra": 0}
	}
	var result := _reach(m, s, next)
	if result.blocked or result.short:
		return result
	if next != end:
		var last := _reach(m, s, end)
		if last.blocked or last.short:
			result.reason = "末段" + (str(last.blocked) if last.blocked else "缺钱")
			return result
	result.capital = m.capital(s)
	return result
