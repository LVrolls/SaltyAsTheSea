extends "res://tests/waterway_test.gd"
## godot --headless --path . --script res://tests/river_bulk_test.gd
## Exercise the price tags through viewport input and reload the resulting receipts.
const Shop = preload("res://ui/river_shop.gd")


func _shift_click(id: String) -> void:
	check(g.hud.hits.has(id), "active price tag " + id)
	if not g.hud.hits.has(id):
		return
	var pos: Vector2 = g.hud.hits[id].get_center()
	mouse(pos, MOUSE_BUTTON_LEFT, true, true)
	mouse(pos, MOUSE_BUTTON_LEFT, false, true)


func _purchase() -> void:
	var r = g.river_run
	var s: Dictionary = r.state
	var q: Dictionary = r.Market.market(s)[3]
	var before: int = s.receipts.size()
	check(q.stock == 3 and q.buy == 2, "three affordable bags of salt")
	_shift_click("buy3")
	check(s.cargo["盐"] == 3 and s.coins == 2, "one click buys the entire lot")
	check(Shop._needed_for(r, "盐") == -1, "one spare bag can be sold without a warning")
	check(s.receipts.size() == before + 3, "one receipt for each bag")
	check(r.Market.market(s)[3].stock == 0, "lot sold out")
	var chips: Array = g.hud.get_meta(Shop.FLIGHT, {}).get("chips", [])
	check(chips.size() == 3, "animate every purchased counter")
	for i in chips.size():
		check(chips[i][2] == Vector2(780 + 51 * i, 61), "move each bag to its own berth")


func _sell() -> void:
	var r = g.river_run
	var s: Dictionary = r.state
	var q: Dictionary = r.Market.market(s)[3]
	var cash: int = s.coins
	var before: int = s.receipts.size()
	check(q.high and q.demand in [1, 2], "high bid covers only part of the load")
	_shift_click("sell3")
	check(s.coins == cash + q.sell * q.demand, "all sales at the displayed price")
	check(s.cargo["盐"] == 3 - q.demand, "leave unsold bags aboard when price falls")
	check(s.receipts.size() == before + q.demand, "no unsolicited sale at the lower price")
	var now: Dictionary = r.Market.market(s)[3]
	check(not now.high and now.sell == q.base_sell and now.sell < q.sell, "bid filled")
	var chips: Array = g.hud.get_meta(Shop.FLIGHT, {}).get("chips", [])
	check(chips.size() == q.demand, "only sold counters fly back to the stall")
	# This point is just inside the left rim of the first 24-pixel counter.
	drag(Vector2(757, 61), Vector2(1008, 316), MOUSE_BUTTON_LEFT)
	check(s.cargo["盐"] == now.count - 1, "drag the first berth by its left edge")
	check(s.coins == cash + q.sell * q.demand + now.sell, "drag sells one at the new price")


func run():
	seed(7184)
	g = Table.instantiate()
	g.save = Save.new(path)
	g.story.river = 3
	g.v._rng.seed = 7187
	root.add_child(g)
	await process_frame
	g.act("river")
	g.act("agree")
	key(KEY_E)
	await process_frame
	_purchase()
	key(KEY_E)
	# Two villages buy salt. At most one of them is today's wholesale buyer.
	var r = g.river_run
	var quay := 2 if r.Market.market(r.state, 1)[3].demand == 3 else 1
	g.act("goto%d" % quay)
	_sail(quay)
	key(KEY_E)
	await process_frame
	_sell()
	await reload()
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("River bulk trading: %d checks, %d failed" % [checks, fails])
	quit(int(fails > 0))
