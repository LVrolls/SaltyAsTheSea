extends RefCounted
## Two paid slips leave space for a piece of news and a market price.
## Both are optional calls on the way to the lock. No new rewards or RNG.
const Freight = preload("res://game/freight.gd")
const Market = preload("res://game/canal_market.gd")
const Letters = preload("res://game/canal_letters.gd")
const Fair = preload("res://game/canal_fair.gd")


static func _visit(s: Dictionary, at: int, arrival: int) -> Dictionary:
	var dock := s.duplicate()
	dock.step = s.river.leaf * 10 + at
	dock.river = s.river.duplicate()
	dock.river.clock = arrival
	var note := Letters.note(dock)
	for choice in note.actions:
		if choice.available:
			return {"label": choice.label, "effect": choice.effect, "kind": "read_note", "rank": 0}
	if Fair.title(s, at) and not Fair.done(s, at):
		return {"label": Fair.title(s, at), "kind": "fair", "rank": 1}
	return {}


static func _trade(r, local: Array, at: int, extra: int) -> Dictionary:
	var s: Dictionary = r.state
	for row in Market.market(s, at):
		if not row.high:
			continue
		var i := Market.GOODS.find(row.good)
		var offer: Dictionary = local[i]
		# Sell the cargo already aboard before proposing a purchase.
		var held := mini(row.demand, offer.count)
		if held > 0:
			if offer.high and offer.sell >= row.sell:
				continue
			return {
				"at": at,
				"index": i,
				"good": row.good,
				"extra": extra,
				"n": held,
				"cost": 0,
				"total": held * row.sell
			}
		if not offer.can_buy or offer.buy >= row.sell:
			continue
		var n := mini(offer.stock, row.demand)
		n = mini(n, Market.capacity(s) - r.rules.used(s))
		n = mini(n, int(s.coins / offer.buy))
		if n > 0:
			return {
				"at": at,
				"index": i,
				"good": row.good,
				"extra": extra,
				"n": n,
				"cost": n * offer.buy,
				"total": n * row.sell
			}
	return {}


static func sheet(r) -> Dictionary:
	var s: Dictionary = r.state
	if s.step >= 80 or s.paid or not r.bills.all(func(o): return o.done):
		return {}
	var direct := Freight.trip(s, 10)
	if not direct or direct.late:
		return {}
	var local := Market.market(s)
	var news := {}
	var sale := {}
	var gain := 0
	var here: int = s.step % 10
	for at in 10:
		var extra: int = r.distance(here, at) + r.distance(at, 10) - int(direct.cost)
		if direct.arrival + extra > Freight.BELLS:
			continue
		var tip := _visit(s, at, s.river.clock + r.distance(here, at))
		if (
			tip
			and (not news or tip.rank < news.rank or (tip.rank == news.rank and extra < news.extra))
		):
			news = tip
			news.at = at
			news.extra = extra
		if at == here:
			continue
		var lot := _trade(r, local, at, extra)
		if lot:
			var margin: int = lot.total - lot.cost
			if not sale or margin > gain or (margin == gain and extra < sale.extra):
				sale = lot
				gain = margin
	return {"sale": sale, "news": news, "free": Freight.BELLS - direct.arrival}
