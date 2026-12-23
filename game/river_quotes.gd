extends RefCounted
## Quotes use the public prices on this river sheet. They never inspect a
## sealed rival bid, change the stock or create a receipt.
const Market = preload("res://game/canal_market.gd")
const Fair = preload("res://game/canal_fair.gd")
const Freight = preload("res://game/freight.gd")


static func proceeds(row: Dictionary, count: int) -> int:
	var high := mini(count, row.demand)
	return high * row.sell + (count - high) * row.base_sell


static func auction(s: Dictionary) -> Array[Dictionary]:
	var quotes: Array[Dictionary] = []
	if Fair.title(s) != "竞拍" or s.paid:
		return quotes
	var here: int = s.step % 10
	var closed := Fair.done(s)
	var rates := Market.market(s)
	var lots := Fair.lots(s)
	for i in lots.size():
		var lot: Dictionary = lots[i]
		var j := Market.GOODS.find(lot.good)
		var home := proceeds(rates[j], lot.count)
		var aboard := false
		if closed:
			var bid: int = Fair.progress(s).values[i]
			aboard = (
				bid > 0
				and s.cargo[lot.good] >= lot.count
				and bid + int(Fair.priority(s)) > Fair.rival(s, lot, i)
			)
		quotes.append(
			{
				"good": lot.good,
				"count": lot.count,
				"home": home,
				"aboard": aboard,
				"at": here,
				"place": Market.STOPS[s.step][1],
				"cost": 0,
				"total": home,
				"late": Freight.trip(s, 10).late,
				"index": j,
				"sure": lot.hi + 1 - int(Fair.priority(s))
			}
		)
	for at in 10:
		var leg := Freight.trip(s, at)
		if not leg or not leg.allowed:
			continue
		var rows := Market.market(s, at)
		for q in quotes:
			var total := proceeds(rows[q.index], q.count)
			# Prefer a shorter passage on a tie. Include the eventual lock
			# fee in the ranking but keep the buyer's offer a gross quote.
			var gain: int = (total - leg.late) - (q.total - q.late)
			if gain > 0 or (gain == 0 and leg.cost < q.cost):
				q.at = at
				q.place = Market.STOPS[s.river.leaf * 10 + at][1]
				q.cost = leg.cost
				q.late = leg.late
				q.total = total
	return quotes


# Show the actual hold, never a hoped-for win. Two bills fit on the bid desk.
static func outstanding(r) -> String:
	var reminders := PackedStringArray()
	for o in r.bills:
		if o.done or r.state.river.clock + r.distance(r.state.step % 10, o.to) > o.time:
			continue
		var gaps := PackedStringArray()
		for good in o.missing:
			gaps.append("%s%d" % [good, o.missing[good]])
		var need := "缺" + " ".join(gaps) if gaps else "货齐"
		reminders.append("%s%s，限第%d刻" % [r.place(o.to), need, o.time])
	return "    /    ".join(reminders)


# Keep cargo promised on any still reachable ticket out of a quick sale.
# A captain can still sell it deliberately, one price at a time at the market.
static func unpromised(r, good: String) -> int:
	var s: Dictionary = r.state
	var count: int = s.cargo[good]
	for o in r.bills:
		if not o.done and s.river.clock + r.distance(s.step % 10, o.to) <= o.time:
			count -= o.need.get(good, 0)
	return maxi(count, 0)


static func sale(r) -> Dictionary:
	var s: Dictionary = r.state
	for row in Market.market(s):
		if not row.high or not row.can_sell:
			continue
		var n := mini(row.demand, unpromised(r, row.good))
		if n:
			return {
				"index": Market.GOODS.find(row.good),
				"good": row.good,
				"count": n,
				"total": n * row.sell
			}
	return {}


# A ticket already covers the passage. Offer one spare at the destination's
# premium price, only if the same trip can still honour the ticket.
static func spare(r) -> Dictionary:
	var s: Dictionary = r.state
	if r.express < 0 or r.dest < 0 or r.dest >= 10 or not r.route or not r.route.allowed:
		return {}
	var o: Dictionary = r.bills[r.express]
	if o.done or o.missing or r.dest != o.to or r.route.arrival > o.time:
		return {}
	# The first salt detour owns this space only while running that bill.
	if r.express == 0 and r.salt_offer():
		return {}
	var local := Market.market(s)
	for row in Market.market(s, r.dest):
		if not row.high or unpromised(r, row.good) > 0:
			continue
		var i := Market.GOODS.find(row.good)
		# Even when this good is wanted, a spare promised to the other
		# consignee will not be available at the quick-sale counter.
		var other: Dictionary = r.bills[1 - r.express]
		if not other.done and r.route.arrival + r.distance(r.dest, other.to) <= other.time:
			var promised: int = o.need.get(row.good, 0) + other.need.get(row.good, 0)
			if s.cargo[row.good] < promised:
				continue
		if local[i].can_buy and row.sell > local[i].buy:
			return {"index": i, "good": row.good, "buy": local[i].buy, "sell": row.sell}
	return {}
