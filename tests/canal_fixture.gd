extends RefCounted


## Pay the boatbuilder through valid freight actions. Ocean tests want to
## start with no bonus silver, so collect the shortfall on return charters.
static func finish(g) -> void:
	if g.modal != "canal":
		push_error("Expected canal journey after meeting the pilot.")
		return
	var s: Dictionary = g.story.canal
	while s.step < 80:
		if g.canal.dispatch(s, "go10") == "":
			push_error("Missing outlet")
			return
	for attempt in 6:
		if g.canal.ready(s):
			break
		g.canal.dispatch(s, "extra0")
		for i in 5:
			for n in s.cargo[g.canal.GOODS[i]]:
				g.canal.dispatch(s, "sell%d" % i)
		for id in ["batch0", "go2", "fulfil0", "go3", "batch1", "go5", "fulfil1", "go10"]:
			if g.canal.dispatch(s, id) == "":
				push_error("Could not sign freight receipt: " + id)
				return
	if g.canal.dispatch(s, "pay") == "":
		push_error("Ship was not paid for.")
		return
	g.river_run.close(true)
