extends SceneTree
const Model=preload("res://scripts/voyage.gd")
const Store=preload("res://scripts/save_store.gd")
var passed:=0
var failed:=0
func check(condition: bool,message: String) -> void:
	if condition: passed+=1
	else:
		failed+=1
		printerr("FAIL: "+message)
func fresh(seed_value: int=1731,crew: String="navigator") -> VoyageModel:
	var m:=Model.new(seed_value)
	m.set_route([Vector2(390,290),Vector2(640,220)])
	m.start(crew,"chart")
	return m
func run_count(m: VoyageModel) -> int:
	return m.hand.size()+m.draw_pile.size()+m.discard_pile.size()+m.exhausted.size()
func _initialize() -> void:
	var e:=Model.new()
	check(not e.start("navigator","chart"),"Need a route to launch")
	var m:=fresh()
	check(m.hand.size()==5 and m.ap==3,"Opening hand and actions")
	check(run_count(m)==m.deck.size(),"Opening deck conservation")
	m.advance()
	check(m.actual.distance_to(m.estimate)>3,"Hidden drift changes actual only")
	check(not m.chart_data().has("actual") and not m.chart_data().has("visited"),"Map API does not reveal actual world")
	check(m.chart_data().marks.is_empty(),"Unseen landmarks are absent")
	check(m.hex_at(Vector2.ZERO)==Vector2i.ZERO,"Hex origin")
	check(m.hex_at(Vector2(-sqrt(3)*60,0))==Vector2i(-1,0),"Negative hex center")
	m.actual=Vector2(400,300)
	m.estimate=Vector2(300,240)
	m.observe()
	check(m.marks[0].pos.is_equal_approx(Vector2(290,230)),"Observed landmark inherits perceived location error")
	var old:Vector2=m.marks[0].pos
	var old_x:=m.estimate.x
	m.measure(false,"test")
	check(m.estimate.x==old_x and absf(m.estimate.y-m.actual.y)<=8,"Stars correct only latitude")
	check(m.marks[0].pos==old,"Historic marks remain unchanged")
	m.measure(true,"test")
	check(absf(m.estimate.x-m.actual.x)<=8,"Full measurement within precision")
	m.weather="阴雨"
	check(m.card_reason("stars")!="","Clouds prevent star measurement")
	m.actual=Vector2(950,50)
	check(m.card_reason("survey")!="","Coastal survey unavailable offshore")
	var n:=fresh()
	n.begin_battle("pirates")
	var pos:=n.actual
	n.play_card("look")
	n.play_card("fight")
	check(n.enemy.hp==9 and n.aim==0,"Look then cannon consumes aim for extra damage")
	check(n.card_reason("fight")!="","Cooldown prevents repeat skill")
	check(n.ap==1,"Actions consumed")
	n.play_card("brace")
	var hp:=n.hull
	n.advance()
	check(n.actual==pos and n.turn==0,"Battle rounds do not secretly move world position")
	check(n.hull==hp,"Defense blocks planned attack")
	check(run_count(n)==n.deck.size(),"Drawing and discard preserve deck")
	var storm:=fresh()
	storm.begin_battle("storm")
	check(storm.card_reason("fight")!="","Cannot shoot a storm")
	storm.play_card("brace")
	check(storm.enemy.hp==9 and storm.block==5,"Reefing both defends and progresses storm")
	var combo:=fresh(73,"guard")
	combo.begin_battle("kraken")
	combo.hand.assign(["chain","grapple"])
	combo.play_card("chain")
	combo.play_card("grapple")
	check(combo.enemy.hp==14 and combo.ap==0,"Chain into boarding combo deals 12")
	check(not combo.play_card("fight"),"Cannot exceed action budget")
	var flee:=fresh()
	flee.cargo=5
	flee.begin_battle("pirates")
	flee.escape()
	check(flee.supplies==28 and flee.cargo==4 and flee.phase=="sailing","Escape cost and phase")
	var reward:=fresh()
	reward.begin_battle("kraken")
	reward.enemy.hp=1
	reward.play_card("fight")
	check(reward.phase=="reward" and reward.has_astrolabe,"Boss unlocks objective and reward")
	check(reward.reward_options.size()==3,"Three choices in reward")
	var deck_size:=reward.deck.size()
	reward.choose_reward(1)
	check(reward.deck.size()==deck_size+1 and reward.phase=="sailing","Reward joins run deck")
	check(not reward.choose_reward(1),"Cannot take reward twice")
	var found:=fresh()
	found.event_id="island"
	found.phase="event"
	found.choose_event(1)
	check(found.supplies==35,"Island forage gives supplies")
	found.event_id="island"
	found.phase="event"
	check(not found.choose_event(1),"Cannot repeatedly farm island supplies")
	var dead:=fresh()
	dead.begin_battle("kraken")
	dead.hull=1
	dead.harbor_charges=0
	dead.advance()
	check(dead.phase=="ended" and dead.result.cargo==0,"Battle death loses loot")
	var starving:=fresh()
	starving.supplies=1
	starving.advance()
	check(starving.phase=="ended","Supplies exhausted in navigation")
	var win:=fresh()
	win.turn=4
	win.actual=Model.PORT
	win.has_astrolabe=true
	win.cargo=8
	win.discoveries.assign(["bell","island"])
	check(win.dock() and win.result.coins==23,"Return banks cargo, commission and astrolabe")
	check(not win.dock() and not win.advance(),"Terminal state cannot progress or dock again")
	# JSON round-trip must preserve vectors, typed piles, phase, and RNG future.
	var saved:=fresh(777)
	saved.advance()
	var snapshot:Dictionary=Store.decode(JSON.parse_string(JSON.stringify(Store.encode(saved.snapshot()))))
	var restored:=Model.new()
	restored.restore(snapshot)
	check(restored.actual==saved.actual and restored.hand==saved.hand,"Restore navigation and deck")
	check(restored.rng.state==saved.rng.state,"RNG state restored exactly")
	saved.advance()
	restored.advance()
	check(saved.actual==restored.actual and saved.hand==restored.hand and saved.phase==restored.phase,"Resume reproduces next turn")
	var battle_saved:=fresh()
	battle_saved.begin_battle("kraken")
	battle_saved.play_card("look")
	var br:=Model.new()
	br.restore(Store.decode(JSON.parse_string(JSON.stringify(Store.encode(battle_saved.snapshot())))))
	check(br.phase=="battle" and int(br.enemy.hp)==int(battle_saved.enemy.hp) and int(br.enemy.intent)==int(battle_saved.enemy.intent) and br.enemy.name==battle_saved.enemy.name and br.aim==2,"Restore unfinished encounter")
	var p:=Store.fresh()
	p.coins=30
	check(Store.buy(p,"hull") and p.coins==22 and p.upgrades.hull==1,"Persistent upgrade costs currency")
	check(not Store.buy(p,"unknown"),"Unknown upgrade rejected")
	p.voyage=saved.snapshot()
	check(Store.write(p,"user://test_profile_v2.json")==OK,"Atomic save write")
	var loaded:=Store.load_profile("user://test_profile_v2.json")
	check(loaded.coins==22 and loaded.upgrades.hull==1,"Disk persistence")
	var guard:=fresh(17,"guard")
	check(guard.basic_ids().has("command") and not guard.basic_ids().has("stars"),"Crew owns distinct basic skill")
	check(guard.card_reason("stars")!="","Cannot play another crew's basic skill")
	var far:=fresh()
	far.actual=Vector2(240,290)
	far.observe(160)
	check(far.discoveries.has("bell") and not far.dispatch_site(),"Long-range sight does not teleport to site event")
	far.actual=Vector2(330,290)
	check(far.dispatch_site() and far.event_id=="bell","Queued discovery triggers upon approach")
	var rw:=fresh()
	rw.open_reward()
	var rr:=Model.new()
	rr.restore(Store.decode(JSON.parse_string(JSON.stringify(Store.encode(rw.snapshot())))))
	check(rr.phase=="reward" and rr.reward_options==rw.reward_options,"Restore unclaimed three-card reward")
	var successes:=0
	var objectives:=0
	for seed_value in [1731,17,27,53,73,101,202,404,777,999]:
		var pilot:=fresh(seed_value)
		for step in range(260):
			if pilot.phase=="ended": break
			pilot_step(pilot)
		check(pilot.phase=="ended","Full run terminates seed %d"%seed_value)
		if pilot.result.get("success",false): successes+=1
		if pilot.result.get("astrolabe",false): objectives+=1
		print("PILOT seed=%d success=%s astrolabe=%s days=%d encounters=%d hull=%d"%[seed_value,pilot.result.get("success",false),pilot.result.get("astrolabe",false),pilot.turn,pilot.encounters_seen,pilot.hull])
	check(successes>=6,"Most prepared pilots can return")
	check(objectives>=3,"Astrolabe objective achievable across seeds")
	print("TESTS v2: %d passed, %d failed; returns %d/10, objectives %d/10"%[passed,failed,successes,objectives])
	quit(1 if failed else 0)

func pilot_step(m: VoyageModel) -> void:
	match m.phase:
		"event":
			if m.event_id=="merchant": m.choose_event(0 if m.cargo>=2 and m.supplies<15 else 2)
			elif m.event_id=="haven": m.choose_event(0 if m.cargo>=2 else 2)
			else: m.choose_event(0)
		"reward":
			var choice:=0
			for id in ["harpoon","trim","patch","chain"]:
				if m.reward_options.has(id): choice=m.reward_options.find(id); break
			m.choose_reward(choice)
		"battle":
			if m.hull<7: m.play_card("blessing"); m.play_card("patch")
			if m.encounter=="storm":
				m.play_card("trim")
				m.play_card("brace")
			else:
				if m.card_reason("chain")=="": m.play_card("chain")
				if m.card_reason("harpoon")=="" and m.encounter=="kraken": m.play_card("harpoon")
				elif m.weak>0 and m.card_reason("grapple")=="": m.play_card("grapple")
				elif m.ap>=2:
					if m.card_reason("fight")=="":
						if m.ap>=3: m.play_card("look")
						m.play_card("fight")
					else: m.play_card("broadside")
				if m.phase=="battle": m.play_card("brace")
			if m.phase=="battle":
				if m.hull<4: m.escape()
				else: m.advance()
		"sailing":
			if m.can_dock(): m.dock(); return
			if not m.return_ordered and (m.has_astrolabe or m.turn>=15 or m.supplies<12): m.return_to_port()
			if m.supplies<18: m.play_card("ration")
			if m.hull<m.max_hull-3: m.play_card("patch")
			if m.turn%3==0:
				if not m.play_card("survey"):
					if not m.play_card("compass"): m.play_card("star_chart")
			if m.phase=="sailing":
				if not m.return_ordered and m.turn%3==0: m.play_card("look")
				if m.phase=="sailing": m.advance()
