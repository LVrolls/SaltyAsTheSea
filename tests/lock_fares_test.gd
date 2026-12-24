extends "res://tests/canal_flow_test.gd"
## Second boarding window, reached by playing both contracts from the first pier.
const Guests = preload("res://game/passengers.gd")
const Market = preload("res://game/canal_market.gd")
const Canal = preload("res://game/canal.gd")


func _resume(snapshot: Dictionary) -> void:
	var r = g.river_run
	r.state = snapshot.duplicate(true)
	g.story.canal = r.state
	r._arrive(false)


func _lock() -> void:
	var r = g.river_run
	_deliver(0)
	var before: Dictionary = r.state.duplicate(true)
	r.action("manifest")
	check(not r.can_board and r.page == "landing" and r.state == before, "not at every stop")
	_deliver(1)
	var crossing: Dictionary = r.state.duplicate(true)
	check(r.can_board and not r.state.river.net.at_start, "second chance at first lock")
	key(KEY_G)
	await _click("manifest")
	check(r.page == "manifest" and r.state == crossing, "look at the two unreserved places")
	key(KEY_ESCAPE)
	check(r.page == "network" and r.state == crossing, "cancel without reserving")
	key(KEY_P)
	await _click("board0")
	check(r.dest == 10 and r.next_region == 1 and not r.flying, "route to the guest's reach")
	check(
		r.state.coins == 43 and Market.capacity(r.state) == 4 and not r.can_board, "one seat only"
	)
	check(Canal.valid(r.state), "replay late boarding")
	await reload()
	r = g.river_run
	check(r.guest.name == "阿泥" and r.next_region == 1, "late boarding checkpoint")
	key(KEY_G)
	_sail(10)
	check(
		(
			r.guest.call.hint.contains("误")
			and r.guest.call.arrival + r.distance(r.guest.quay, r.bills[0].to) == r.bills[0].time
		),
		"early call misses first bill"
	)
	key(KEY_1)
	check(
		r.guest.call.hint.contains("赶得上") and r.express == 0,
		"buying the timber first prevents the return leg"
	)
	_sail(12)
	check(r.guest.call.hint.contains("顺路"), "passenger can get off at the next supplier")
	check(r.guest.call.leg == r.distance(2, 3), "next quay by river")
	var berth: Dictionary = r.state.duplicate(true)
	key(KEY_P)
	await _click("guest_route")
	check(
		r.page == "landing" and r.dest == 3 and not r.flying and r.state == berth,
		"free ticket preview"
	)
	key(KEY_ESCAPE)
	check(r.dest == -1 and r.state == berth, "cancel passenger line")
	key(KEY_P)
	key(KEY_1)
	_sail(13)
	check(r.guest.ready and r.guest.call.is_empty(), "visit on the right bank")
	var money: int = r.state.coins
	await _click("visit")
	check(r.state.coins == money + 9 and not r.guest and not r.can_board, "cash and seat returned")
	r.action("visit")
	check(r.state.coins == money + 9 and Market.capacity(r.state) == 5, "no double collection")
	_deliver(1)
	check(not r.can_board and Canal.valid(r.state), "no more passengers after the first lock")
	_resume(berth)
	if fails:
		return
	_deliver(1)
	check(r.guest.call.hint.contains("16文"), "warn of expensive backtrack")
	_resume(crossing)
	key(KEY_G)
	r.action("region7")
	key(KEY_SPACE)
	check(r.place(10) == "燕子沙", "name the berth rather than the shipyard")
	_sail(70)
	key(KEY_1)
	before = r.state.duplicate(true)
	check(r.hold_advice(1).contains("空出3格"), "the packed cargo will be delivered")
	key(KEY_2)
	check(
		r.dest == 4 and r.express == 0 and r.page == "landing" and r.state == before,
		"do not offer to sell this delivery"
	)
	_sail(74)
	check(r.hold_advice(1) == "", "berths freed")
	_deliver(1)
	key(KEY_G)
	_sail(80)
	key(KEY_N)
	key(KEY_ESCAPE)
	_deliver(0)
	_deliver(1)
	check(r.can_board and r.state.river.net.reverse, "same opportunity on the way home")
	var offers := Guests.offers(r.state)
	check(
		Guests.room_warning(r.state, offers[1]).contains("5格"),
		"warn before boarding a through guest"
	)
	key(KEY_G)
	key(KEY_P)
	key(KEY_2)
	check(r.guest.name == "乔伯" and r.guest.through and r.next_region == 5, "return passenger")
	key(KEY_N)
	check(r.network[5].forecast.blocked.contains("缺1格"), "whole order will not fit")
	key(KEY_ESCAPE)
	if r.dest != 10:
		key(KEY_G)
	_sail(59)
	check(r.hold_advice(1).contains("到终点"), "no impossible request to disembark")
	check(Canal.valid(r.state), "return passenger replay")
	await reload()


func run():
	g = Table.instantiate()
	g.save = Save.new(path)
	seed(7184)
	g.story.river = 3
	g.v._rng.seed = 7187
	root.add_child(g)
	await process_frame
	g.act("river")
	g.act("agree")
	await _lock()
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Lock fares: %d checks, %d failed" % [checks, fails])
	quit(int(fails > 0))
