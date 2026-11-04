class_name VoyageModel
extends RefCounted
## True geography never crosses chart_data(). Phases gate all model actions.
signal changed
signal feedback(kind: String, message: String)
const PORT := Vector2(145, 390)
const SIZE := Vector2(1000, 650)
const HEX_RADIUS := 60.0
const SPEED := 52.0
const MAX_TURNS := 38
const LANDMARKS := [
	{"id":"bell", "name":"钟鸣礁", "pos":Vector2(390, 290)},
	{"id":"island", "name":"双峰岛", "pos":Vector2(640, 220)},
	{"id":"wreck", "name":"白鹭号残骸", "pos":Vector2(635, 465)},
	{"id":"haven", "name":"烛湾小港", "pos":Vector2(855, 365)}]
const CARDS := {
	"command":{"title":"甲板号令","desc":"获得 2 防护与 2 瞄准。炮手的专属基础技能。","cost":1,"cooldown":2,"basic":true,"type":"炮手","icon":"cannon"},
	"bargain":{"title":"审时度势","desc":"抽 2 张牌。面对海盗还造成 3 交涉进展。打捞手专属。","cost":1,"cooldown":2,"basic":true,"type":"交涉","icon":"coin"},
	"stars":{"title":"观星定纬","desc":"晴天修正纬度。领航员额外获得 1 瞄准。","cost":1,"cooldown":2,"basic":true,"type":"航海","icon":"stars"},
	"survey":{"title":"沿岸测绘","desc":"近岸估计经纬度；旧墨迹不自动校准。","cost":1,"cooldown":2,"basic":true,"type":"航海","icon":"compass"},
	"look":{"title":"登桅远眺","desc":"航行：扩大目视范围。战斗：获得 2 瞄准，提高下次攻击。","cost":1,"cooldown":1,"basic":true,"type":"船员","icon":"eye"},
	"brace":{"title":"收帆固索","desc":"获得 5 防护。风暴中还推进 3 点脱险；航行中减少漂移。","cost":1,"cooldown":1,"basic":true,"type":"船员","icon":"shield"},
	"fight":{"title":"舷炮齐射","desc":"攻击 4。炮手攻击 6。消耗瞄准追加伤害。","cost":1,"cooldown":1,"basic":true,"type":"船员","icon":"cannon"},
	"compass":{"title":"罗盘交会","desc":"任何天气修正经纬度。获得 1 瞄准。","cost":1,"type":"航海","icon":"compass"},
	"patch":{"title":"沥青与旧帆","desc":"修复 3 船体。若有防护，再修复 1。","cost":1,"type":"生存","icon":"repair"},
	"ration":{"title":"腌鱼与淡水","desc":"补给 +4。本航次消耗，不进入弃牌堆。","cost":1,"exhaust":true,"type":"补给","icon":"supply"},
	"broadside":{"title":"双倍火药","desc":"攻击 7。消耗瞄准追加伤害。","cost":2,"type":"战斗","icon":"cannon"},
	"chain":{"title":"链弹断桅","desc":"攻击 3。敌方下一次攻击 -3。","cost":1,"type":"战斗","icon":"chain"},
	"grapple":{"title":"跳帮夺船","desc":"攻击 5。敌方被削弱时攻击 9。消耗瞄准。","cost":2,"type":"战斗","icon":"sword"},
	"trim":{"title":"顺风调帆","desc":"获得 3 防护。风暴中推进 5 脱险；航行中减少漂移。","cost":1,"type":"航海","icon":"sail"},
	"focus":{"title":"老水手的眼睛","desc":"获得 3 瞄准，抽 1 张牌。可接下一次炮击。","cost":1,"type":"战术","icon":"eye"},
	"trade":{"title":"密封的银袋","desc":"海盗：交涉结束战斗。其他场合：货物 +2。本航次消耗。","cost":1,"exhaust":true,"type":"交涉","icon":"coin"},
	"salvage":{"title":"打捞绳网","desc":"获得 2 货物，消耗 1 补给。本航次消耗。","cost":1,"exhaust":true,"type":"探索","icon":"anchor"},
	"blessing":{"title":"母亲的祝福","desc":"修复 6 船体，获得 3 防护。本航次消耗。","cost":0,"exhaust":true,"type":"遗物","icon":"heart"},
	"star_chart":{"title":"残缺的星图","desc":"测得经纬度，获得 2 瞄准，抽 1 张牌。","cost":1,"type":"稀有","icon":"stars"},
	"harpoon":{"title":"捕鲸叉炮","desc":"攻击 6。对海怪攻击 10。消耗瞄准。","cost":2,"type":"稀有","icon":"anchor"}}
const EVENTS := {
	"bell":{"title":"雾里，钟声响了三次", "art":"bell", "text":"一座倾斜的石塔从浪花中升起。塔壁刻着白鹭号船长的名字，下面还有一道指向东北的划痕。", "options":["靠岸拓印 · 补给 -1，取得星图卡与线索", "拆下铜钟 · 货物 +3，船体 -2", "只记下轮廓，继续航行"]},
	"island":{"title":"双峰之间的潮汐神殿", "art":"island", "text":"石阶尽头放着失踪船长的星盘。海面之下，有什么正缠住船锚。取回它，你就能证明白鹭号确实到过这里。", "options":["打捞星盘 · 挑战深海守望者", "寻找补给 · 补给 +5，放弃本次打捞", "记下位置，暂时离开"]},
	"wreck":{"title":"白鹭号，还没有沉没", "art":"wreck", "text":"舱室一半浸在水里。木箱里可能是货物，也可能是留下来的东西。船员看着你，等你下令。", "options":["搜寻船舱 · 补给 -2，货物 +4，选一张新牌", "拆取船板 · 修复 5 船体", "不冒险，离开"]},
	"haven":{"title":"烛湾的港务官", "art":"harbor", "text":"这座小港也许不在任何官方海图上。港务官表示，缴纳两箱货物即可停泊，也可以购买补给继续远航。", "options":["缴税停泊 · 货物 -2，安全结束航次", "交换补给 · 货物 -2，补给 +8", "离开这座港口"]},
	"merchant":{"title":"两艘船之间的一块跳板", "art":"merchant", "text":"商人递来货单：淡水、旧船板，还有一本被海水泡皱的笔记。他只接受现货。", "options":["交换淡水 · 货物 -2，补给 +6", "交换手记 · 货物 -2，选一张新牌", "挥手道别"]},
	"castaway":{"title":"漂流桶里的敲击声", "art":"wreck", "text":"不是货物。一个学徒抱着木桶，嘴唇已经发白。他说自己认识东北那片海。", "options":["救他上船 · 补给 -2，获得星图卡", "分给他淡水 · 补给 -1，修复 2 船体（学徒帮忙）", "留下浮标，继续航行"]},
	"fog":{"title":"海，变得没有方向", "art":"fog", "text":"船钟的回声来自四面八方。舵手发誓自己没有转向。你可以花时间等待，也可以继续相信推算。", "options":["下锚等待 · 补给 -2，测得粗略经纬度", "穿过雾幕 · 推算保持，真实船位进一步漂移", "跟随回声 · 补给 -1，获得 2 货物并漂移"]}}
const SERIAL_FIELDS := ["voyage_seed","phase","actual","estimate","route","route_index","trail","marks","discoveries","visited","logs","turn","hull","max_hull","supplies","cargo","ap","weather","encounter","hand","cooldowns","crew","sponsor","protected","measurements","return_ordered","result","last_measurement","draw_pile","discard_pile","exhausted","deck","enemy","block","aim","weak","battle_round","event_id","site_queue","visited_sites","reward_options","rewards_taken","has_astrolabe","last_event_turn","encounters_seen","upgrades","harbor_charges","salvage_bonus","escape_count"]
var rng := RandomNumberGenerator.new()
var voyage_seed := 1731
var phase := "planning"
var actual := PORT
var estimate := PORT
var route: Array[Vector2] = []
var route_index := 0
var trail: Array[Vector2] = [PORT]
var marks: Array[Dictionary] = []
var discoveries: Array[String] = []
var visited: Array[Vector2i] = []
var logs: Array[String] = []
var turn := 0
var hull := 20
var max_hull := 20
var supplies := 30
var cargo := 0
var ap := 3
var weather := "晴朗"
var encounter := ""
var hand: Array[String] = []
var cooldowns := {}
var crew := "navigator"
var sponsor := "chart"
var protected := false
var measurements := 0
var return_ordered := false
var result := {}
var last_measurement := "船标是推算位置。海不会替你移动它。"
var draw_pile: Array[String] = []
var discard_pile: Array[String] = []
var exhausted: Array[String] = []
var deck: Array[String] = []
var enemy := {}
var block := 0
var aim := 0
var weak := 0
var battle_round := 0
var event_id := ""
var site_queue: Array[String] = []
var visited_sites: Array[String] = []
var reward_options: Array[String] = []
var rewards_taken := 0
var has_astrolabe := false
var last_event_turn := -3
var encounters_seen := 0
var upgrades := {"hull":0,"hold":0,"sextant":0}
var harbor_charges := 2
var salvage_bonus := false
var escape_count := 0

func _init(seed_value: int = 1731) -> void:
	voyage_seed = seed_value
	rng.seed = seed_value
	log_line("酒馆传闻：钟鸣礁在东北。找到白鹭号船长留下的线索，再决定是否深入双峰岛。")

func log_line(message: String) -> void:
	logs.append(message)
	if logs.size() > 160:
		logs.pop_front()

func start(selected_crew: String, selected_sponsor: String) -> bool:
	if phase != "planning" or route.is_empty():
		return false
	crew = selected_crew
	sponsor = selected_sponsor
	max_hull = 24 if crew == "guard" else 20
	max_hull += int(upgrades.get("hull",0)) * 3
	hull = max_hull
	supplies = 34 if sponsor == "salvage" else 30
	supplies += int(upgrades.get("hold",0)) * 3
	harbor_charges = 2
	deck.assign(["compass","compass","patch","patch","trim","chain","focus","broadside","ration"])
	deck.append("star_chart" if crew == "navigator" else ("grapple" if crew == "guard" else "trade"))
	deck.append("compass" if sponsor == "chart" else "salvage")
	deck.append("blessing")
	draw_pile = deck.duplicate()
	shuffle(draw_pile)
	phase = "sailing"
	visited.append(hex_at(actual))
	begin_turn()
	log_line("出港！港口祝福会挡住前两次伤害。母亲的祝福已放进这次的牌组。")
	feedback.emit("sail", "离港 · 第一张海图，由你落笔")
	changed.emit()
	return true

func shuffle(pile: Array[String]) -> void:
	for i in range(pile.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var old := pile[i]
		pile[i] = pile[j]
		pile[j] = old

func draw_cards(number: int) -> void:
	for _i in range(number):
		if hand.size() >= 5:
			break
		if draw_pile.is_empty():
			draw_pile = discard_pile.duplicate()
			discard_pile.clear()
			shuffle(draw_pile)
		if not draw_pile.is_empty():
			hand.append(draw_pile.pop_back())

func begin_turn() -> void:
	ap = 3
	block = 0
	for id in cooldowns:
		cooldowns[id] = maxi(0, int(cooldowns[id])-1)
	# Unplayed encounter cards cycle, so a hand cannot stay clogged forever.
	discard_pile.append_array(hand)
	hand.clear()
	draw_cards(5)
	if phase == "sailing":
		weather = "阴雨" if rng.randf() < 0.27 else "晴朗"

func set_route(points: Array[Vector2]) -> void:
	if phase not in ["planning","sailing"]:
		return
	route.clear()
	for point in points:
		var p := point.clamp(Vector2(35,35),SIZE-Vector2(35,35))
		if route.is_empty() or route.back().distance_to(p)>15:
			route.append(p)
	route_index = 0
	changed.emit()

func add_waypoint(point: Vector2) -> void:
	if phase not in ["planning","sailing"]:
		return
	if route_index>=route.size():
		route.clear()
		route_index=0
	route.append(point.clamp(Vector2(35,35),SIZE-Vector2(35,35)))
	changed.emit()

func hex_at(pos: Vector2) -> Vector2i:
	var q := (sqrt(3.0)/3.0*pos.x-pos.y/3.0)/HEX_RADIUS
	var r := 2.0/3.0*pos.y/HEX_RADIUS
	var x := roundi(q)
	var z := roundi(r)
	var y := roundi(-q-r)
	if absf(x-q)>absf(y+q+r) and absf(x-q)>absf(z-r):
		x=-y-z
	elif absf(z-r)>absf(y+q+r):
		z=-x-y
	return Vector2i(x,z)

func cell_properties(cell: Vector2i) -> Dictionary:
	var local := RandomNumberGenerator.new()
	local.seed = hash("%d:%d:%d" % [voyage_seed,cell.x,cell.y])
	return {"current":Vector2(local.randf_range(2,8),local.randf_range(3,9)),"danger":local.randf_range(0.16,0.34)}

func near_land() -> bool:
	if actual.distance_to(PORT)<100:
		return true
	for item in LANDMARKS:
		if actual.distance_to(item.pos)<130:
			return true
	return false

func basic_ids() -> Array[String]:
	var special: String="stars" if crew=="navigator" else ("command" if crew=="guard" else "bargain")
	return [special,"survey","look","brace","fight"]

func card_reason(id: String) -> String:
	if phase not in ["sailing","battle"]:
		return "请先完成当前选择"
	if not CARDS.has(id):
		return "未知卡牌"
	var c: Dictionary = CARDS[id]
	if ap<int(c.cost):
		return "行动点不足"
	if c.get("basic",false) and not basic_ids().has(id): return "当前船员不具备此技能"
	if int(cooldowns.get(id,0))>0:
		return "冷却 %d 回合" % cooldowns[id]
	if not c.get("basic",false) and not hand.has(id):
		return "不在手中"
	if id=="stars" and weather!="晴朗":
		return "云层遮住了星辰"
	if id=="survey" and not near_land():
		return "需要靠近岸线"
	if id in ["fight","broadside","chain","grapple","harpoon"]:
		if phase!="battle":
			return "没有攻击目标"
		if encounter=="storm":
			return "炮火无法驱散风暴"
	return ""

func play_card(id: String) -> bool:
	if card_reason(id)!="":
		return false
	var c: Dictionary = CARDS[id]
	ap-=int(c.cost)
	# Consume before resolution, so battle rewards cannot duplicate played cards.
	if c.get("basic",false):
		cooldowns[id]=int(c.cooldown)+1
	else:
		hand.erase(id)
		if c.get("exhaust",false):
			exhausted.append(id)
		else:
			discard_pile.append(id)
	match id:
		"command":
			block+=2
			aim+=2
		"bargain":
			draw_cards(2)
			if phase=="battle" and encounter=="pirates": enemy.hp-=3
		"stars":
			measure(false,"星象")
			if crew=="navigator": aim+=1
		"survey": measure(true,"沿岸测绘")
		"compass","star_chart":
			measure(true,"罗盘交会" if id=="compass" else "船长星图")
			aim+=1 if id=="compass" else 2
			if id=="star_chart": draw_cards(1)
		"look":
			if phase=="battle":
				aim+=2
			else:
				var old := discoveries.size()
				observe(160)
				log_line("桅顶报告：%s" % ("看见了新的轮廓。" if discoveries.size()>old else "目视范围内，没有新的陆地。"))
		"brace","trim":
			block+=5 if id=="brace" else 3
			protected=true
			if phase=="battle" and encounter=="storm":
				enemy.hp-=3 if id=="brace" else 5
		"fight": attack(6 if crew=="guard" else 4)
		"broadside": attack(7)
		"chain":
			attack(3)
			weak=3
		"grapple": attack(9 if weak>0 else 5)
		"harpoon": attack(10 if encounter=="kraken" else 6)
		"focus":
			aim+=3
			draw_cards(1)
		"patch": hull=mini(max_hull,hull+3+(1 if block>0 else 0))
		"blessing":
			hull=mini(max_hull,hull+6)
			block+=3
		"ration": supplies+=4
		"trade":
			if phase=="battle" and encounter=="pirates":
				log_line("银袋换来了平安。海盗放下跳板，撤回自己的船。")
				resume_sailing()
			else:
				cargo+=2
		"salvage":
			cargo+=2+(1 if crew=="trader" else 0)
			supplies-=1
	feedback.emit("cannon" if id in ["fight","broadside","chain","harpoon"] else "card", c.title)
	log_line("打出「%s」。" % c.title)
	if phase=="battle" and int(enemy.hp)<=0:
		win_battle()
	elif phase=="sailing":
		dispatch_site()
	check_loss()
	changed.emit()
	return true

func attack(power: int) -> void:
	enemy.hp-=power+aim
	aim=0

func measure(full: bool, source: String) -> void:
	var precision := maxf(3.0,(8.0 if crew=="navigator" else 17.0)-int(upgrades.get("sextant",0))*2)
	var old := estimate
	estimate.y=actual.y+rng.randf_range(-precision,precision)
	if full: estimate.x=actual.x+rng.randf_range(-precision,precision)
	measurements+=1
	last_measurement="%s · %s ±%d 海里" % [source,"经纬" if full else "仅纬度",int(precision)]
	log_line("%s；标记修正约 %d 海里。旧图纸仍保留原样。" % [last_measurement,roundi(old.distance_to(estimate))])
	trail.append(estimate)
	if not route.is_empty() and route_index>=route.size() and estimate.distance_to(route.back())>15:
		route_index=route.size()-1
	feedback.emit("measure","船标修正 · %d 海里" % roundi(old.distance_to(estimate)))

func observe(radius: float = 86.0) -> void:
	for item in LANDMARKS:
		if actual.distance_to(item.pos)<=radius and not discoveries.has(item.id):
			discoveries.append(item.id)
			marks.append({"id":item.id,"name":item.name,"pos":estimate+(item.pos-actual),"turn":turn})
			site_queue.append(item.id)
			log_line("目视发现「%s」。位置按你现在的船位估计落笔。" % item.name)
			feedback.emit("discovery","发现 · "+item.name)

func advance() -> bool:
	if phase=="battle":
		end_battle_round()
		return true
	if phase!="sailing": return false
	turn+=1
	supplies-=1
	var previous := actual
	var motion := Vector2.ZERO
	var distance := SPEED
	while route_index<route.size() and distance>0.01:
		var offset := route[route_index]-estimate
		var step := minf(distance,offset.length())
		var delta := offset.normalized()*step
		estimate+=delta
		motion+=delta
		distance-=step
		if estimate.distance_to(route[route_index])<0.1: route_index+=1
		else: break
	var drift: Vector2=cell_properties(hex_at(actual)).current
	if protected: drift*=0.20
	if weather=="阴雨": drift*=1.35
	actual+=motion+drift
	trail.append(estimate)
	protected=false
	var last := hex_at(previous)
	var pending := ""
	var steps := maxi(1,ceili(previous.distance_to(actual)/8.0))
	for i in range(1,steps+1):
		var cell := hex_at(previous.lerp(actual,float(i)/steps))
		if cell!=last:
			if not visited.has(cell): visited.append(cell)
			var roll := rng.randf() # Judge each entry; at most one pending encounter.
			if pending=="" and turn-last_event_turn>=3 and turn>=3:
				if roll<float(cell_properties(cell).danger): pending="pirates"
				elif roll<0.42: pending="storm"
				elif roll<0.51: pending="merchant"
				elif roll<0.59: pending="fog"
				elif roll<0.65: pending="castaway"
			last=cell
	if turn==3 and encounters_seen==0: pending="pirates"
	observe()
	if not Rect2(Vector2.ZERO,SIZE).has_point(actual):
		take_damage(2)
		log_line("外海涌浪猛烈，船体受损。")
	if check_loss():
		changed.emit()
		return true
	begin_turn()
	feedback.emit("sail","航行第 %d 日 · %s" % [turn,weather])
	if not dispatch_site() and pending!="" and not can_dock():
		last_event_turn=turn
		if pending in ["pirates","storm"]: begin_battle(pending)
		else:
			event_id=pending
			phase="event"
	if can_dock(): feedback.emit("harbor","港灯亮了。现在可以安全靠港。")
	changed.emit()
	return true

func dispatch_site() -> bool:
	if phase!="sailing" or site_queue.is_empty(): return false
	for id in site_queue:
		for site in LANDMARKS:
			if site.id==id and actual.distance_to(site.pos)<=105:
				event_id=id
				site_queue.erase(id)
				visited_sites.append(event_id)
				phase="event"
				return true
	return false

func option_reason(index: int) -> String:
	if phase!="event" or not EVENTS.has(event_id): return "没有待处理的事件"
	if index<0 or index>=3: return "未知选项"
	if event_id in ["merchant","haven"] and index<2 and cargo<2: return "需要 2 货物"
	if event_id=="island" and index==1 and visited_sites.has("island_forage"): return "岛上补给已取走"
	return ""

func choose_event(index: int) -> bool:
	if option_reason(index)!="": return false
	var id := event_id
	event_id=""
	phase="sailing"
	match id:
		"bell":
			if index==0:
				supplies-=1
				gain_card("star_chart")
				log_line("拓印上的字：从钟鸣礁向东北约 260 海里，两座山峰之间，星盘仍在。")
				feedback.emit("discovery","新线索 · 双峰之间，星盘仍在")
			elif index==1:
				cargo+=3
				take_damage(2)
		"island":
			if index==0: begin_battle("kraken")
			elif index==1:
				supplies+=5
				visited_sites.append("island_forage")
		"wreck":
			if index==0:
				supplies-=2
				cargo+=4
				open_reward()
			elif index==1: hull=mini(max_hull,hull+5)
		"haven":
			if index==0:
				cargo-=2
				finish(true,"在烛湾小港缴税停泊")
			elif index==1:
				cargo-=2
				supplies+=8
		"merchant":
			if index==0:
				cargo-=2
				supplies+=6
			elif index==1:
				cargo-=2
				open_reward()
		"castaway":
			if index==0:
				supplies-=2
				gain_card("star_chart")
			elif index==1:
				supplies-=1
				hull=mini(max_hull,hull+2)
		"fog":
			if index==0:
				supplies-=2
				measure(true,"雾散后的交会")
			else:
				actual+=Vector2(rng.randf_range(-30,30),rng.randf_range(20,40))
				if index==2:
					supplies-=1
					cargo+=2
	log_line("选择：%s" % EVENTS[id].options[index])
	check_loss()
	if phase=="sailing": dispatch_site()
	changed.emit()
	return true

func begin_battle(kind: String) -> void:
	phase="battle"
	encounter=kind
	encounters_seen+=1
	battle_round=1
	weak=0
	block=0
	var hp := 26 if kind=="kraken" else (12 if kind=="storm" else 15)
	enemy={"hp":hp,"max_hp":hp,"name":{"kraken":"深海守望者","storm":"黑帆风暴","pirates":"灰旗掠夺者"}[kind],"intent":4}
	if kind=="storm": weather="阴雨"
	begin_turn()
	feedback.emit("danger","遭遇 · "+str(enemy.name))
	log_line("%s。留意对方意图；可以战斗，也可以付出代价撤退。" % enemy.name)

func end_battle_round() -> void:
	var damage := maxi(0,int(enemy.intent)-weak-block)
	take_damage(damage)
	log_line("%s行动：%d 伤害被防护抵消，船体承受 %d。" % [enemy.name,mini(int(enemy.intent),block+weak),damage])
	weak=0
	battle_round+=1
	if battle_round%2==0: supplies-=1
	if check_loss():
		changed.emit()
		return
	enemy.intent=(6 if battle_round%3==0 else 4)+(2 if encounter=="kraken" else 0)+maxi(0,battle_round-6)
	begin_turn()
	feedback.emit("damage" if damage>0 else "block","%s · 第 %d 回合" % ["船身受击" if damage>0 else "成功抵御",battle_round])
	changed.emit()

func take_damage(amount: int) -> void:
	if amount<=0: return
	if harbor_charges>0:
		harbor_charges-=1
		amount=maxi(0,amount-2)
	hull-=amount

func win_battle() -> void:
	var old := encounter
	cargo+=3 if old!="storm" else 1
	if old=="kraken":
		has_astrolabe=true
		cargo+=4
		log_line("守望者沉入水中。你取回了白鹭号的星盘——现在，把它带回家。")
	feedback.emit("victory","星盘到手 · 该考虑回家了" if old=="kraken" else "危机解除 · 选择战利品")
	encounter=""
	enemy={}
	open_reward()

func escape() -> bool:
	if phase!="battle": return false
	supplies-=2
	cargo=maxi(0,cargo-1)
	take_damage(2)
	escape_count+=1
	log_line("割断缆绳撤退：补给 -2，货物 -1，承受 2 伤害。")
	resume_sailing()
	check_loss()
	changed.emit()
	return true

func resume_sailing() -> void:
	phase="sailing"
	encounter=""
	enemy={}
	block=0
	weak=0
	last_event_turn=turn
	dispatch_site()

func open_reward() -> void:
	phase="reward"
	var pool: Array[String]=["chain","grapple","trim","focus","star_chart","harpoon","patch","compass","ration","salvage"]
	shuffle(pool)
	reward_options.assign(pool.slice(0,3))

func gain_card(id: String) -> void:
	deck.append(id)
	discard_pile.append(id)
	log_line("新牌加入本航次牌组：「%s」。" % CARDS[id].title)

func choose_reward(index: int) -> bool:
	if phase!="reward" or index<0 or index>=reward_options.size(): return false
	gain_card(reward_options[index])
	rewards_taken+=1
	reward_options.clear()
	resume_sailing()
	changed.emit()
	return true

func nearby_site() -> String:
	if phase!="sailing": return ""
	for item in LANDMARKS:
		if discoveries.has(item.id) and actual.distance_to(item.pos)<100:
			if item.id=="island" and not has_astrolabe: return item.id
			if item.id=="haven": return item.id
	return ""

func revisit_site() -> bool:
	var id:=nearby_site()
	if id=="": return false
	event_id=id
	phase="event"
	changed.emit()
	return true

func return_to_port() -> void:
	if phase!="sailing": return
	return_ordered=true
	set_route([PORT])
	log_line("回港航线已设定。必要时测量纠偏，灯火只会在真正靠近港口时出现。")

func can_dock() -> bool:
	return phase=="sailing" and turn>2 and actual.distance_to(PORT)<85

func dock() -> bool:
	if not can_dock(): return false
	finish(true,"归潮港的灯火")
	return true

func check_loss() -> bool:
	if phase=="ended": return true
	if hull<=0: finish(false,"船体破损，被迫弃船")
	elif supplies<=0: finish(false,"补给耗尽，航次失利")
	elif turn>=MAX_TURNS: finish(false,"归航季已过，船员放弃远航")
	return phase=="ended"

func finish(success: bool, reason: String) -> void:
	if phase=="ended": return
	phase="ended"
	var fulfilled := discoveries.size()>=2 if sponsor=="chart" else cargo>=8
	result={"success":success,"reason":reason,"turns":turn,"discoveries":discoveries.size(),"measurements":measurements,"encounters":encounters_seen,"cargo":cargo if success else 0,"bonus":5 if success and fulfilled else 0,"sponsor_met":success and fulfilled,"astrolabe":success and has_astrolabe,"seed":voyage_seed,"rewards":rewards_taken}
	result.coins=int(result.cargo)+int(result.bonus)+(10 if result.astrolabe else 0)
	feedback.emit("victory" if success else "loss",reason)
	log_line("航次结束。图纸和经历将留在航海档案里。")
	changed.emit()

func chart_data() -> Dictionary:
	return {"estimate":estimate,"route":route.duplicate(),"route_index":route_index,"trail":trail.duplicate(),"marks":marks.duplicate(true),"port":PORT}

func snapshot() -> Dictionary:
	var saved := {}
	for key in SERIAL_FIELDS: saved[key]=get(key)
	saved["rng_state"]=str(rng.state)
	return saved

func restore(saved: Dictionary) -> void:
	for key in SERIAL_FIELDS:
		if not saved.has(key): continue
		var existing: Variant=get(key)
		if existing is Array: existing.assign(saved[key])
		else: set(key,saved[key])
	rng.seed=voyage_seed
	rng.state=int(saved.get("rng_state","0"))
