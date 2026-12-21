extends RefCounted
## Ocean tests start with no bonus silver. Use the express route in both
## directions, buying the ship on the first possible return to either end.


static func finish(g) -> void:
	if g.modal != "canal":
		push_error("Expected canal journey after meeting the pilot.")
		return
	var s: Dictionary = g.story.canal
	for reach in 14:
		if s.step == 80:
			if g.canal.ready(s):
				break
			g.canal.dispatch(s, "turn")
		if s.river.net.path.size() == 1:
			g.canal.dispatch(s, "plan0" if s.river.net.reverse else "plan7")
		for i in 2:
			if g.canal.capital(s) >= g.canal.PRICE:
				break
			var order := preload("res://game/canal_market.gd").orders(s)[i]
			if order.missing:
				for source in order.sources:
					if s.step % 10 != source:
						g.canal.dispatch(s, "go%d" % source)
					g.canal.dispatch(s, "batch%d" % i)
			if s.step % 10 != order.to:
				g.canal.dispatch(s, "go%d" % order.to)
			if g.canal.dispatch(s, "fulfil%d" % i) == "":
				push_error("Unpaid waybill in region %d" % reach)
				return
		if g.canal.dispatch(s, "go10") == "":
			push_error("Missing outlet")
			return
	if g.canal.dispatch(s, "pay") == "":
		push_error("Ship was not paid for.")
		return
	g.river_run.close(true)
