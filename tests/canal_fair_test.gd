extends SceneTree
## godot --headless --path . --script res://tests/canal_fair_test.gd
const Quotes = preload("res://game/river_quotes.gd")
const Fair = preload("res://game/canal_fair.gd")
const Market = preload("res://game/canal_market.gd")
const Face = preload("res://ui/canal_fair.gd")
const Canal = preload("res://game/canal.gd")
const Story = preload("res://game/story.gd")
const Save = preload("res://game/save.gd")
const Voyage = preload("res://game/voyage.gd")
const Chart = preload("res://game/chart.gd")
const Navigation = preload("res://game/navigation.gd")


class Bench:
	extends "res://ui/hud.gd"
	var run

	func _draw() -> void:
		hits.clear()
		if run:
			Face.draw(self, run)


var checks := 0
var failures := 0


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(msg)


func _sample(step: int, seed_id := 42) -> Dictionary:
	var s := {
		"seed": seed_id,
		"step": step,
		"coins": 12,
		"paid": false,
		"reputation": 0,
		"cargo": {"米": 0, "布": 0, "茶": 0, "盐": 0, "木": 0},
		"river": {"leaf": floori(step / 10.), "clock": 0, "fair": {}}
	}
	Market.init(s)
	return s


func _reject(s: Dictionary, id: String) -> void:
	var old := s.duplicate(true)
	_check(Fair.act(s, id) == "" and s == old, "reject " + id)


func _apply(s: Dictionary, id: String) -> void:
	var replay: Dictionary = bytes_to_var(var_to_bytes(s))
	var line := Fair.act(s, id)
	_check(line != "" and Fair.act(replay, id) == line and replay == s, "replay " + id)


func _open(step: int, seed_id := 42) -> Dictionary:
	var s := _sample(step, seed_id)
	_check(not Fair.started(s), "fresh")
	_reject(s, "fair_claim")
	_apply(s, "fair_open")
	_check(Fair.started(s) and not Fair.done(s), "opened")
	_reject(s, "fair_open")
	return s


func _solve(b: Dictionary, plan: Array, used: Array) -> bool:
	var i := plan.size()
	if i == b.pieces.size():
		return true
	for code in 80:
		var cells := Fair.footprint(b, i, code)
		if cells.is_empty() or cells.any(func(j): return j in used):
			continue
		if b.pieces[i].stamp != -1 and b.pieces[i].stamp not in cells:
			continue
		plan.append(code)
		if _solve(b, plan, used + cells):
			return true
		plan.pop_back()
	return false


func _packing(s: Dictionary) -> void:
	var b := Fair.board(s)
	var plan := []
	_check(_solve(b, plan, b.masts), "solvable layout")
	if plan.size() != b.pieces.size():
		return
	var full := Fair.manifest(b, plan)
	_check(full.stamps == 2 and full.rep == 1 and -1 not in full.cells, "stamps and all slots")
	var broken := plan.duplicate()
	broken[0] = 80
	_reject(s, Fair.claim("配载", broken))
	broken.fill(0)
	_reject(s, Fair.claim("配载", broken))
	broken.fill(-1)
	_reject(s, Fair.claim("配载", broken))
	var id := Fair.claim("配载", plan)
	_apply(s, id)
	_check(s.coins == plan.size() + 16 and s.reputation == 1, "full reward")
	_reject(s, id)


func _bidding(s: Dictionary) -> void:
	var lots := Fair.lots(s)
	for lot in lots:
		_check(not Market.market(s)[Market.GOODS.find(lot.good)].high, "no shortage")
	var bids := [0, 0, 0, 0]
	_reject(s, Fair.claim("竞拍", bids))
	var i := 0
	var lot: Dictionary = lots[i]
	# A tie goes to the returning captain. The same bid from the first
	# crossing loses, even if the captain gains trust before reviewing it.
	var newcomer := s.duplicate(true)
	var trusted := s.duplicate(true)
	trusted.reputation = s.river.leaf + 1
	bids[i] = Fair.rival(s, lot, i)
	var equal := Fair.claim("竞拍", bids)
	if bids[i] > lot.lo:
		_apply(newcomer, equal)
		newcomer.reputation = trusted.reputation
		_check(newcomer.coins == 12 and not Fair.priority(newcomer), "old tie still lost")
	_apply(trusted, equal)
	_check(trusted.coins == 12 - bids[i] and Fair.priority(trusted), "trusted tie won")
	bids[i] = lot.hi + 1
	var id := Fair.claim("竞拍", bids)
	s.cargo["米"] = 5
	_reject(s, id)
	s.cargo["米"] = 0
	s.coins = 0
	_reject(s, id)
	s.coins = 12
	_apply(s, id)
	_check(s.coins == 12 - bids[i] and s.cargo[lot.good] == lot.count, "winning lot")
	_reject(s, id)


func _kitchen(s: Dictionary) -> void:
	var shop := Fair.shop(s)
	_reject(s, "fair_make_1_1")
	_reject(s, "fair_make_0_1_2_3")
	var made := []
	var best := 0
	for a in 5:
		for b in 5:
			var result := Fair.cook(s, shop, [a, b])
			if not result.is_empty() and result.coins > best:
				best = result.coins
				made = [a, b]
	_check(best >= 7, "two orders without crew cargo")
	var third := s.duplicate(true)
	var extended := false
	for good in Market.GOODS:
		third.cargo[good] = 1
		for i in 5:
			var chain := made + [i]
			var result := Fair.cook(third, shop, chain)
			if result.is_empty():
				continue
			_check(result.used == [good], "third order takes a real good")
			var third_id := Fair.claim("开坊", chain)
			_reject(s, third_id)
			_apply(third, third_id)
			_check(third.cargo[good] == 0 and third.reputation == 1, "workshop settled once")
			extended = true
			break
		if extended:
			break
		third.cargo[good] = 0
	_check(extended, "a paid third order is possible")
	var id := Fair.claim("开坊", made)
	_apply(s, id)
	_check(s.coins == 12 + best and s.reputation == 0, "made and paid")
	_reject(s, id)


func _rapids(s: Dictionary) -> void:
	var deck := Fair.shoals(s)
	_check(deck.slice(0, 4).count(0) == 1 and deck.slice(4).count(0) == 2, "published odds")
	var strikes := []
	var wins := []
	for i in deck.size():
		if deck[i] == 0:
			strikes.append("fair_flip%d" % i)
		else:
			wins.append("fair_flip%d" % i)
	_reject(s, "fair_bank")
	_reject(s, "fair_rope")
	_apply(s, wins[0])
	_reject(s, wins[0])
	var cash := s.duplicate(true)
	_apply(cash, "fair_bank")
	_check(Fair.done(cash) and cash.coins == 12 + deck[int(wins[0][-1])], "cash out")
	_apply(s, strikes[0])
	_reject(s, "fair_timber")
	var wood := s.duplicate(true)
	wood.cargo["木"] = 1
	_apply(wood, "fair_timber")
	_check(wood.cargo["木"] == 0 and Fair.progress(wood).guard, "timber repair")
	var bust := s.duplicate(true)
	_apply(bust, strikes[1])
	_check(Fair.done(bust) and bust.coins == 12, "bust only loses stake")
	_apply(s, "fair_rope")
	_apply(s, strikes[1])
	_reject(s, "fair_rope")
	for id in wins.slice(1):
		_apply(s, id)
	_check(Fair.done(s) and s.coins == 21 and s.reputation == 1, "clear both creeks")
	_reject(s, "fair_bank")


func _initialize() -> void:
	call_deferred("_run")


func _checkpoint() -> void:
	var rules := Canal.new()
	var s := Canal.fresh(1166)
	var story := Story.new()
	story.river = 3
	story.trading = true
	story.canal = s
	var path := "user://fair-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	var save := Save.new(path)
	var v := Voyage.new()
	var chart := Chart.new()
	var nav := Navigation.new()
	_check(rules.dispatch(s, "open") != "", "free river start")
	for leaf in 4:
		_check(rules.dispatch(s, "fair_open") != "", "open at landing")
		var actions := []
		match Fair.title(s):
			"配载":
				var b := Fair.board(s)
				var plan := []
				_solve(b, plan, b.masts)
				actions.append(Fair.claim("配载", plan))
			"竞拍":
				var amount: int = Fair.lots(s)[0].hi + 1 - int(Fair.priority(s))
				actions.append(Fair.claim("竞拍", [amount, 0, 0, 0]))
			"开坊":
				for i in 5:
					if not Fair.cook(s, Fair.shop(s), [i]).is_empty():
						actions.append(Fair.claim("开坊", [i]))
						break
			"闯滩":
				for i in 4:
					actions.append("fair_flip%d" % i)
				actions.append("fair_bank")
		for action in actions:
			_check(rules.dispatch(s, action) != "", "record " + action)
			_check(Canal.valid(s), "deterministic ledger " + action)
			var prefs := {"story": story.pack()}
			_check(save.write(v, nav, chart, prefs), "save " + action)
			var restored := save.read(v, nav, chart)
			_check(restored == prefs, "read back " + action)
			story.restore(restored.get("story", {}))
			s = story.canal
		_check(Fair.done(s), "one paid table on leaf %d" % leaf)
		var forged := s.duplicate(true)
		Fair.progress(forged).result = "edited"
		_check(not Canal.valid(forged), "receipt detects edited table")
		_check(
			rules.dispatch(s, "go10") != "" and s.river.fair.is_empty(), "next reach clears tables"
		)
	_check(
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK, "remove test save"
	)
	chart.free()


func _run() -> void:
	for step in 80:
		var sample := _sample(step)
		var kind := Fair.title(sample)
		_check(kind == Fair.title(sample, step % 10), "map preview")
		if step % 10 == 0:
			_check(kind == ["配载", "竞拍", "开坊", "闯滩"][floori(step / 10.) % 4], "opening tables")
		if kind == "":
			_reject(sample, "fair_open")
			continue
		for seed_id in 4:
			var s := _open(step, seed_id)
			for bad in [
				"fair_flip8",
				"fair_flip-",
				"fair_load_0_0",
				"fair_bid_19",
				"fair_make_01",
				"fair_make_-1",
				"fair_make_9",
				"fair_bid",
				"fair_flip3x"
			]:
				_reject(s, bad)
			match kind:
				"配载":
					_packing(s)
				"竞拍":
					_bidding(s)
				"开坊":
					_kitchen(s)
				"闯滩":
					_rapids(s)
			_check(Fair.done(s) and s.river.clock == 0, "closed, consumes no time")
			_reject(s, "fair_open")
	_checkpoint()
	await _boards()
	print("canal fair: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _view(h, label: String) -> void:
	h.queue_redraw()
	await process_frame
	await process_frame
	for id: String in h.hits:
		var rect: Rect2 = h.hits[id]
		_check(Rect2(0, 130, 1600, 870).encloses(rect), "control in frame " + id)
		for other in h.hits:
			if id != other:
				_check(not rect.intersects(h.hits[other]), "hit overlap " + id + " and " + other)
	if OS.get_environment("FAIR_SHOTS") != "" and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("FAIR_SHOTS") + label + ".png")


func _boards() -> void:
	var h := Bench.new()
	h.size = Vector2(1600, 1000)
	root.add_child(h)
	for step in [0, 10, 20, 30, 40]:
		var s := _open(step)
		var r := preload("res://game/canal_run.gd").new()
		r.state = s
		r.bills = Market.orders(s)
		r.bid_quotes = Quotes.auction(s)
		h.run = r
		h.hover = ""
		var name := Fair.title(s)
		var old := s.duplicate(true)
		await _view(h, "start" + str(step))
		_check(not h.hits.is_empty(), "board has input " + name)
		var d: Dictionary = r.fair_draft
		match name:
			"配载":
				var plan := []
				_solve(d.board, plan, d.board.masts)
				for i in plan.size():
					var code: int = plan[i]
					for j in floori(code / 20.):
						_check(Face.stage(r, "fair_ui_turn"), "quarter turn")
					var id := "fair_ui_cell_%d" % (code % 20)
					_check(h.hits.has(id), "hit on planned cell")
					if i == 2:
						h.hover = id
						await _view(h, "ghost" + str(step))
						h.hover = ""
					_check(Face.stage(r, id) and d.values[i] == code, "place piece")
				_check(Fair.manifest(d.board, d.values).rep == 1, "full load by clicks")
				_check(
					Face.stage(r, "fair_ui_cell_%d" % (plan[0] % 20)) and d.values[0] == -1, "lift"
				)
				Face.stage(r, "fair_ui_cell_%d" % (plan[0] % 20))
			"竞拍":
				h.hover = "fair_ui_price_0_%d" % d.sale[0].hi
				await _view(h, "odds")
				h.hover = ""
				for i in 2:
					var id := "fair_ui_price_%d_%d" % [i, d.sale[i].hi]
					_check(h.hits.has(id) and Face.stage(r, id), "seal a bid")
			"开坊":
				s.cargo["米"] = 1
				s.cargo["布"] = 1
				old = s.duplicate(true)
				for i in 2:
					for j in 5:
						var id := "fair_ui_serve_%d" % j
						if h.hits.has(id):
							_check(Face.stage(r, id), "add lunch")
							break
					await _view(h, "cook" + str(i))
			"闯滩":
				for i in 4:
					var id := "fair_flip%d" % i
					_check(h.hits.has(id) and not Face.stage(r, id), "draw a card")
					_apply(s, id)
					if i == 0:
						await _view(h, "flip")
						_check(not h.hits.has(id), "cannot click the turning card twice")
						d.at = Time.get_ticks_msec() - 180
						await _view(h, "face")
		await _view(h, "set" + str(step))
		if name != "闯滩":
			_check(old == s, "draft never spends, " + name)
		var settle := "fair_bank" if name == "闯滩" else Fair.claim(name, d.values)
		_check(h.hits.has(settle), "active settlement " + settle)
		_apply(s, settle)
		r.bills = Market.orders(s)
		r.bid_quotes = Quotes.auction(s)
		await _view(h, "finish" + str(step))
		var expected := ["back"]
		for i in r.bid_quotes.size():
			if r.bid_quotes[i].aboard:
				expected.append("bid_route%d" % i)
		_check(
			Fair.done(s) and h.hits.size() == expected.size() and h.hits.has_all(expected),
			"closed board " + name
		)
	h.free()
