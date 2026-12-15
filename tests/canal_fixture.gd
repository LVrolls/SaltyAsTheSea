extends RefCounted


## Complete legal jobs on a fresh save to reach the ocean for unrelated tests.
## The UI/checkpoint campaign is exercised separately by waterway_test.gd.
static func finish(g) -> void:
	if g.modal != "canal":
		push_error("Expected canal journey after meeting the pilot.")
		return
	var s: Dictionary = g.story.canal
	for i in range(96):
		if g.canal.done(s):
			break
		var offers: Array = g.canal.current(s).choices
		var choice := 0
		for j in offers.size():
			if offers[j].available:
				choice = j
				break
		if g.canal.choose(s, choice) == "":
			push_error("Unplayable canal stop %s" % s.step)
			return
	if not g.canal.done(s):
		push_error("Ship was not paid for.")
		return
	g.river_run.close(true)
