extends RefCounted
## The captain may buy a few pieces for a later bill now instead of
## calling at a second supplier. Forecast only what the paper buttons do.
const Market = preload("res://game/canal_market.gd")
const Freight = preload("res://game/freight.gd")
const Water = preload("res://game/waterways.gd")


static func supply(state: Dictionary, o: Dictionary) -> Dictionary:
	if o.missing.is_empty() or o.late:
		return {}
	var here: int = state.step % 10
	var stops: Array = o.sources.duplicate()
	if here in stops:
		stops.erase(here)
		stops.push_front(here)
	else:
		stops.append(here)
	for at in 10:
		if at not in stops:
			stops.append(at)
	for at in stops:
		var lot := Freight.bundle(state, o, at)
		if lot:
			lot.at = at
			return lot
	return {}


static func _visit(s: Dictionary, at: int) -> void:
	var leaf: int = s.river.leaf
	s.river.clock += Water.cost(leaf, s.step % 10, at, s.river.net.reverse)
	s.step = leaf * 10 + at


# Work on a private hold and market, leaving the save, the receipt book and
# the RNG untouched. In particular, the first delivery consumes its own goods.
static func _itinerary(state: Dictionary, items: Array) -> Dictionary:
	var s := state.duplicate()
	s.cargo = state.cargo.duplicate()
	s.river = state.river.duplicate()
	s.river.market = state.river.market.duplicate(true)
	for i in items:
		if Market.act(s, "buy%d" % i).is_empty():
			return {}
	_visit(s, Market.orders(s)[0].to)
	if Market.act(s, "fulfil0").is_empty():
		return {}
	var stops: Array[int] = []
	for _piece in Market.capacity(s) + 1:
		var o := Market.orders(s)[1]
		if not o.missing:
			_visit(s, o.to)
			return {"arrival": s.river.clock, "coins": s.coins, "stops": stops}
		var lot := supply(s, o)
		if not lot:
			return {}
		if lot.at != s.step % 10:
			stops.append(lot.at)
			_visit(s, lot.at)
		for i in lot.items:
			if Market.act(s, "buy%d" % i).is_empty():
				return {}
	return {}


static func offer(r) -> Dictionary:
	if r.express != 0 or r.dest < 0 or r.dest >= 10 or not r.route or r.salt_offer():
		return {}
	var s: Dictionary = r.state
	var first: Dictionary = r.bills[0]
	var second: Dictionary = r.bills[1]
	if first.done or first.missing or first.to != r.dest or r.route.arrival > first.time:
		return {}
	if second.done or r.route.arrival >= second.time:
		return {}
	var room := Market.capacity(s) - int(r.rules.used(s))
	if room <= 0:
		return {}
	# Only bring the shortfall that the first drop-off cannot itself supply.
	var local := Market.market(s)
	var there := Market.market(s, first.to)
	var items: Array[int] = []
	var labels := PackedStringArray()
	var cost := 0
	for i in local.size():
		var row := local[i]
		var good: String = row.good
		var need := (
			int(second.need.get(good, 0)) + int(first.need.get(good, 0)) - int(s.cargo[good])
		)
		var n := maxi(0, need - there[i].stock)
		if not n:
			continue
		if n > row.stock or n + items.size() > room:
			return {}
		for piece in n:
			items.append(i)
		labels.append("%s%d" % [good, n])
		cost += row.buy * n
	if not items or cost > s.coins:
		return {}
	var base := _itinerary(s, [])
	var next := _itinerary(s, items)
	if not base or not next or next.arrival > second.time or next.arrival > Freight.BELLS:
		return {}
	var time: int = base.arrival - next.arrival
	var saving: int = next.coins - base.coins
	if next.stops or not base.stops or time < 0 or (time == 0 and saving < 0):
		return {}
	return {
		"id": "pack_next_%d_%d_%d" % [s.step, items.size(), cost],
		"items": items,
		"title": second.title,
		"label": " ".join(labels),
		"cost": cost,
		"skip": base.stops[0],
		"time": time,
		"saving": saving,
		"arrival": next.arrival
	}
