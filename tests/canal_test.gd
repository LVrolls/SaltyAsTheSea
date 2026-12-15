extends SceneTree
## godot --headless --path . --script res://tests/canal_test.gd
## Exercise the real contracts and prices. The guided skipper uses only
## today's and tomorrow's public prices, never future private orders.
const Canal = preload("res://game/canal.gd")

var rules := Canal.new()
var checks := 0
var failures := 0


func _initialize() -> void:
	_structure()
	if not failures:
		_opening()
		_checkpoint()
		_shipyard()
		var passenger := _run(0, false)
		var low := 10000
		var high := 0
		for i in 16:
			var capital := _run(i, true)
			low = mini(low, capital)
			high = maxi(high, capital)
		_check(passenger < Canal.PRICE, "first available choices need extra work")
		_check(low >= Canal.PRICE, "next-stop trading can pay without extra work")
		_check(high > low, "market seed matters")
		print(
			(
				"canal: first choices %d, guided trade %d–%d, ship %d"
				% [passenger, low, high, Canal.PRICE]
			)
		)
	print("canal: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _structure() -> void:
	_check(Canal.STOPS.size() == 80 and Canal.CHAPTERS.size() == 8, "eight chapters of ten")
	if Canal.STOPS.size() != Canal.LEGS:
		return
	var stops := rules.places(Canal.fresh(0))
	_check(stops.size() == 81 and stops.back() == Canal.DOCK, "include the purchase berth")
	var grants := {}
	var work := {}
	var puzzles := 0
	var callbacks := 0
	var kinds := {}
	for i in Canal.LEGS:
		var stop: Array = Canal.STOPS[i]
		var where: String = stop[1]
		_check(where == stops[i] and stop[0] in Canal.KINDS, "map and speaker location " + where)
		kinds[stop[0]] = true
		_check(stop[3].length() in range(1, 63), "dialogue fits " + where)
		_check(stop[4].size() in [2, 3], "choice count " + where)
		if stop.size() > 5 and not stop[5].is_empty():
			_check(grants.has(stop[5][0]), "callback from earlier landing " + where)
			_check(stop[5][1].length() in range(1, 63), "return dialogue fits " + where)
			callbacks += 1
		# A skipper with no money, no promises and either an empty hold or
		# an entirely wrong cargo must still have a route out.
		var stranded := Canal.fresh(7)
		stranded.step = i
		stranded.coins = 0
		for amount in [0, Canal.CAPACITY]:
			stranded.cargo["木"] = amount
			var view := rules.current(stranded)
			_check(view.choices.any(func(c): return c.available), "fallback at " + where)
			_check(view.chapter_number == 1 + i / 10, "map leaf " + where)
		if stop.size() > 6 and stop[6]:
			var choices: Array = rules.current(stranded).choices
			_check(choices.all(func(c): return c.effect == choices[0].effect), "no puzzle spoilers")
			puzzles += 1
		for a in stop[4]:
			_check(
				a[0].length() in range(1, 10) and a[1].length() in range(1, 27),
				"choice fits " + where
			)
			if a.size() > 4 and a[4]:
				_check(a[3] in Canal.GOODS and absi(a[4]) <= Canal.CAPACITY, "cargo " + where)
			if a.size() > 7 and a[7] != "":
				_check(grants.has(a[7]), "contract originates upstream " + a[7])
		var wage := -1
		for j in stop[4].size():
			var option: Array = stop[4][j]
			if option.size() > 6 and option[6] != "":
				grants[option[6]] = [i, j]
			if (option.size() < 5 or option[4] == 0) and (option.size() < 8 or option[7] == ""):
				if option[2] > wage:
					wage = option[2]
					work[i] = j
		_check(work.has(i), "available without funds, space or promises at " + where)
		if not failures:
			for j in stop[4].size():
				_check(_reach(i, j, grants, work), "reachable %s · %s" % [where, stop[4][j][0]])
	_check(kinds.size() == Canal.KINDS.size() and callbacks >= 20 and puzzles >= 3, "route variety")
	for row in Canal.WORK:
		_check(grants.has(row[2]), "dockside introductions come from the river")


# For each of the 240 choices, trace its promises upstream. Then actually
# earn them in order, buying the required cargo and working in between.
func _reach(stop: int, pick: int, grants: Dictionary, work: Dictionary) -> bool:
	var plan := {}
	var idx := stop
	while true:
		plan[idx] = pick
		var offer: Array = Canal.STOPS[idx][4][pick]
		if offer.size() < 8 or offer[7] == "":
			break
		var prev: Array = grants[offer[7]]
		if prev[0] >= idx:
			return false
		idx = prev[0]
		pick = prev[1]
	var s := Canal.fresh(52)
	for i in stop + 1:
		# Non-market stops only sell one package. Stock up a stop ahead.
		if plan.has(i + 1) and Canal.STOPS[i + 1][0] != "市集":
			var next: Array = Canal.STOPS[i + 1][4][plan[i + 1]]
			if next.size() > 4 and next[4] == -2 and not s.cargo[next[3]]:
				rules.trade(s, next[3], 1)
		var j: int = plan.get(i, work[i])
		var a: Array = Canal.STOPS[i][4][j]
		if a.size() > 4 and a[4] < 0 and -a[4] > s.cargo[a[3]]:
			rules.trade(s, a[3], -a[4] - s.cargo[a[3]])
		if rules.choose(s, j).is_empty():
			return false
	return Canal.valid(s)


func _opening() -> void:
	var s := Canal.fresh(19)
	var other := Canal.fresh(19)
	_check(rules.market(s) == rules.market(other), "stable posted prices")
	var original := s.duplicate(true)
	for q in [-1, 0, 2]:
		_check(rules.trade(s, "盐", q) == "" and s == original, "stock, amount and empty hold")
	_check(rules.trade(s, "金", 1) == "" and s == original, "no unlisted cargo")
	_check(rules.pilot(s, "tow") == "" and s == original, "job only at advertised stop")
	_check(rules.trade(s, "盐", 1) != "" and s.coins == 5, "buy a single package")
	_check(rules.trade(s, "盐", -1) != "" and s.coins == 6, "selling pays the bid")
	_check(rules.trade(s, "盐", 1) == "", "selling cannot replenish local stock")
	_check(rules.choose(s, 0) != "" and s.cargo["盐"] == 2, "fixed-price salt order")
	_check(rules.choose(other, 1) != "", "agree to take the scales")
	var salt := rules.current(s)
	var scales := rules.current(other)
	_check(salt.text != scales.text and scales.choices[2].available, "different dialogue and work")
	_check(not salt.choices[2].available and salt.choices[2].reason != "", "no scales")
	var before := s.duplicate(true)
	_check(rules.choose(s, 2).is_empty() and s == before, "unearned favour is atomic")
	_check(rules.pilot(s, "sound").is_empty() and s == before, "only the offered job")
	var wage := rules.pilot_amount(s, "tow")
	_check(rules.pilot(s, "tow") != "" and s.coins == before.coins + wage, "pilot reward")
	_check(rules.pilot(s, "tow").is_empty(), "job cannot be repeated")
	_check(
		rules.choose(s, 0) != "" and rules.choose(s, 2) != "", "keep both bags until fish street"
	)
	_check(s.cargo["盐"] == 0 and s.coins == before.coins + wage + 2 + 12, "contract paid")
	var full := Canal.fresh(1)
	full.step = 8
	full.cargo["木"] = Canal.CAPACITY
	_check(rules.pilot(full, "fish") == "" and rules.can_pilot(full), "salvage needs space")
	_check(rules.trade(full, "木", -1) != "" and rules.pilot(full, "fish") != "", "make room first")
	_check(rules.used(full) == Canal.CAPACITY, "salvage respects five slots")


func _checkpoint() -> void:
	var s := Canal.fresh(190)
	rules.trade(s, "盐", 1)
	rules.choose(s, 1)
	rules.pilot(s, "tow")
	var saved: Dictionary = bytes_to_var(var_to_bytes(s))
	_check(Canal.valid(saved) and saved == s, "checkpoint a promise, sale and pilot")
	_check(rules.pilot(saved, "tow") == "", "restore cannot duplicate payment")
	_check(rules.market(saved) == rules.market(s), "checkpoint keeps the price board")
	for invalid in [
		{"coins": 999},
		{"bought": 2},
		{"step": 80},
		{"paid": true},
		{"flags": {}},
		{"reputation": 999},
		{"seed": -1},
		{"jobs": -1},
		{"piloted": ""},
		{"cargo": []},
		{"receipts": [[1, 2]]},
		{"receipts": [["米", 0]]},
		{"receipts": [0, "tow", "tow"]},
	]:
		var bad := saved.duplicate(true)
		bad.merge(invalid, true)
		_check(not Canal.valid(bad), "reject altered ledger %s" % [invalid])
	_check(not Canal.valid({}), "missing ledger")


func _shipyard() -> void:
	# Lower bound, even if all capital has been lost before disembarking.
	var s := Canal.fresh(42)
	s.step = Canal.LEGS
	s.coins = 0
	for _contract in Canal.WORK.size():
		if rules.ready(s):
			break
		_check(rules.choose(s, 1).is_empty(), "a connection must have been earned")
		_check(not rules.choose(s, 0).is_empty(), "work always available for the penniless")
	_check(rules.ready(s) and s.coins == Canal.PRICE, "work stops at the exact shortfall")
	for n in range(5):
		var crew := s.duplicate(true)
		crew.coins += n * Canal.SILVER
		_check(rules.bonus(crew) == 0 and not rules.choose(crew, 0).is_empty(), "pay first")
		_check(rules.bonus(crew) == mini(n, 3), "silver threshold and cap")


func _shop(s: Dictionary) -> void:
	for row in rules.market(s):
		if row.can_sell and row.sell >= row.next:
			_check(rules.trade(s, row.good, -row.count) != "", "take the higher bid")
	for _unit in 2:
		var best := 0
		var good := ""
		for row in rules.market(s):
			if row.can_buy and row.next - row.buy > best:
				best = row.next - row.buy
				good = row.good
		if good == "":
			break
		_check(rules.trade(s, good, 1) != "", "arbitrage on the public quote")


func _pick(s: Dictionary, guided: bool) -> int:
	var choices: Array = rules.current(s).choices
	var best := -100
	var pick := -1
	for i in choices.size():
		if not choices[i].available:
			continue
		if not guided or choices[i].effect == "选后揭晓":
			return i
		# The public effects give the same two-wen value for a unit of
		# reputation or unsold cargo. Ignore unpriced favours and secrets.
		var a: Array = Canal.STOPS[s.step][4][i]
		var score: int = a[2]
		if a.size() > 4:
			score += a[4] * Canal.SALVAGE
		if a.size() > 5:
			score += a[5] * Canal.SURETY
		if score > best:
			best = score
			pick = i
	return pick


func _run(market_seed: int, guided: bool) -> int:
	var s := Canal.fresh(market_seed)
	var previous := []
	var jobs := 0
	for i in Canal.LEGS:
		var rows := rules.market(s)
		for j in rows.size():
			var row := rows[j]
			_check(row.buy > row.sell and row.sell > 0, "no local round-trip profit")
			if previous:
				_check(previous[j].next == row.sell, "quoted price honoured")
		previous = rows
		if rules.can_pilot(s):
			jobs += 1
			var action := rules.pilot_action(s)
			if guided and rules.pilot_amount(s, action) > 0:
				_check(rules.pilot(s, action) != "", "resolve local job")
		if guided:
			_shop(s)
		var pick := _pick(s, guided)
		if pick == -1 or rules.choose(s, pick).is_empty():
			_check(false, "stranded on leg %d" % i)
			return -1
		_check(s.step == i + 1 and not rules.done(s), "one passage, no free ship")
		_check(s.coins >= 0 and rules.used(s) <= Canal.CAPACITY, "solvent")
		if i % 10 == 9:
			s = bytes_to_var(var_to_bytes(s))
			_check(Canal.valid(s), "resume at chapter edge")
	_check(
		jobs == 24 and rules.market(s).is_empty(), "all pilot stops, market closed at settlement"
	)
	var assets := rules.capital(s)
	for _job in Canal.WORK.size():
		if rules.ready(s):
			break
		var prior := rules.capital(s)
		_check(rules.choose(s, 0) != "" and rules.capital(s) > prior, "bounded dockside work")
	_check(rules.ready(s) and Canal.valid(s) and not rules.done(s), "must purchase at the shipyard")
	var surplus := rules.capital(s) - Canal.PRICE
	_check(rules.choose(s, 0) != "" and rules.done(s), "take the deed")
	_check(s.coins == surplus and rules.used(s) == 0, "ship really paid, cargo settled")
	_check(rules.bonus(s) in range(4) and (guided or rules.bonus(s) == 0), "limited sea bonus")
	var final_state := s.duplicate(true)
	_check(rules.choose(s, 0) == "" and rules.trade(s, "米", 1) == "", "no second payout")
	_check(s == final_state and Canal.valid(s), "final checkpoint consistent")
	return assets
