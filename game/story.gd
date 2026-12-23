extends RefCounted
## Persistent chapter progress. The ship and chart survive even a failed voyage.
const Atlas = preload("res://game/atlas.gd")
const Canal = preload("res://game/canal.gd")
const Archipelago = preload("res://game/archipelago.gd")
const Pilotage = preload("res://game/pilotage.gd")
const Wrecks = preload("res://game/wrecks.gd")
const STOPS := ["芦灯渔村", "柳堤", "旧水闸", "白帆港"]
const HULLS := ["芦叶舟", "归燕号", "观潮号"]
const MILES := [0., 2.5, 3.25]
const PEOPLE := ["纪伯", "阿澜", "鲁克", "弥拉"]
const JOBS := ["芦灯村 · 老渔夫", "白帆港 · 领航员", "远航船坞 · 造船师", "星图馆 · 守图人"]
const LESSONS := [
	["鱼筐上船", "替我送筐活鱼，我教你过闸。摊开图，点一下柳堤。", "摊开河图"],
	["沿河过闸", "这筐鱼够我换张新网了。说好的，教你过闸。从船头画到旧水闸。", "画航线"],
	["水下有桩", "瞧，浅滩那块红布！底下是根断桩，画一笔提醒自己。", "标出暗桩"],
	["归燕号待售", "归燕号，三百文。先搭我的船回村吧。借你八文钱，捎两包盐去鱼鲞街，头一趟就有得赚。", "摊开河图"]
]

var salvage := Wrecks.empty()
var canal: Dictionary = {}
var islands: Dictionary = {}
var trading := false
var supplied: Array[String] = []
var river := 0
var briefed := false
var ship := 0
var oceans: Array[int] = []
var rolls: Array[int] = [4]
var bound: Array[int] = [4]
var reports: Array[int] = []
var lights: Dictionary = {}
var samples: Array[String] = []
var landfall := false
var licensed := false
var final_delivery := false
var pending := false
var logbook: Array[String] = []
var sight := ""
var first_crossing := false


func inland() -> bool:
	return river < 4


func reach(id: Vector2i) -> bool:
	if id == Vector2i.ZERO or id.x not in range(-1, 2) or id.y not in range(-1, 2):
		return false
	var key := Pilotage.Folio.index(id)
	if oceans.has(key):
		return false
	oceans.append(key)
	if oceans.size() == 1:
		first_crossing = true
	return true


func has_letters() -> bool:
	return oceans.any(func(id): return Pilotage.eligible(self, id))


func soundings(id: Vector2i) -> bool:
	if id.x not in range(-1, 2) or id.y not in range(-1, 2):
		return false
	var key := Pilotage.Folio.index(id)
	if key in reports or not Pilotage.eligible(self, key):
		return false
	reports.append(key)
	note("引水笺 · 记下%s的水文，登岸捎一句口信就能换图。" % Atlas.title(id))
	return true


func stitch(id: int) -> bool:
	if id not in rolls or not Pilotage.adjacent(id, bound):
		return false
	bound.append(id)
	return true


func record_survey(sights: Array) -> String:
	var additions := PackedStringArray()
	for site in Atlas.public_sites(Vector2i.ZERO):
		if site.name == "白帆港" or samples.has(site.name):
			continue
		if sights.any(func(s): return s.name == site.name):
			samples.append(site.name)
			additions.append(site.name)
	return "、".join(additions)


func note(text: String) -> void:
	logbook.push_front(text)
	if logbook.size() > 24:
		logbook.pop_back()


func can_claim() -> bool:
	return oceans.size() >= 2 and samples.size() >= 3 and landfall and not licensed


func can_build(v) -> bool:
	return ship == 1 and not oceans.is_empty() and (v.loot >= 3 or v.coins >= 4)


func shipyard(v) -> bool:
	if not can_build(v):
		return false
	if v.loot >= 3:
		v.loot -= 3
	else:
		v.coins -= 4
	ship = 2
	v.improve_hull()
	return true


func restock(port: String, v) -> bool:
	if v.phase != "sailing" or port in ["", "白帆港"] or supplied.has(port):
		return false
	supplied.append(port)
	v.food = v.max_food
	v.hull = mini(v.max_hull, v.hull + 1)
	v._update_rates()
	note(port + " · 补足口粮，修船一格。")
	return true


func unload(id: Vector2i, cargo: int) -> String:
	if id == Vector2i.ZERO:
		return ""
	if cargo <= 0:
		return "空舱靠港，未取得卸货凭据。"
	landfall = true
	if licensed and not final_delivery and Atlas.danger(id) >= 1.5 and cargo >= 2:
		final_delivery = true
		return "边港收到了补给，航约已盖印。"
	return "取得外海港印。"


func objective() -> String:
	if final_delivery:
		return "边港航约已完成 · 凭引水笺换图" if has_letters() else "边港航约已完成 · 继续绘制海图"
	if licensed:
		return "第二章 · 带两份货去东南的黑石港卸货"
	if oceans.is_empty():
		return "向北或南驶入外海，留意引水笺"
	if can_claim():
		return "与弥拉交谈，领取白帆海正本"
	return "拆开引水笺，替阿澜校灯换图" if has_letters() else _curator_hint()


func _curator_hint() -> String:
	if not landfall:
		return "星图馆要一枚港印，带货去外港卸货"
	if samples.size() < 3:
		return "星图馆还缺 %d 处白帆海的测绘记录" % (3 - samples.size())
	return "再到一片陌生海域，替星图馆添一枚航历印"


func conversation(who: int, v) -> Array:
	if inland():
		return LESSONS[river]
	match who:
		0:
			return ["一盏不灭的灯", "退潮时贴着船板听，能听见钟响。沉钟礁在白帆港西北两里多。", "记下了"]
		1:
			if v.runs == 0:
				return ["灯塔港", "从白帆港往东走三里，能看见拾贝滩。再往东三里，去灯塔港卸货换银币。", "回到桌前"]
			return ["风里有盐", "朝北或朝南出海，过了纸边留心引水笺。帮我校灯，或带回当地的测绘稿和岸上口信，我就给你图卷。", "回到桌前"]
		2:
			if ship == 2:
				return ["观潮号", "观潮号多四格舱，能多带两份吃的。一趟最远三又四分之一里。", "多谢了"]
			return [
				"一根上好的龙骨", "观潮号，三份货。没货就四枚银币。旧船那张海图我替你收好了。", "交货换船" if v.loot >= 3 else "付 4 银币换船"
			]
		_:
			return _curator()


func _curator() -> Array:
	if final_delivery:
		return ["航约上的印", "边港航约签了。你那张手稿还卖吗？我想看看正本上漏了什么。", "继续探索"]
	if licensed:
		return ["边海来信", "摊开白帆海图卷，正本就能和手稿对照了。边港缺粮，往东南的黑石港捎两份货吧。", "接受航约"]
	if can_claim():
		return ["星图馆的火漆", "字都被海水泡花了……港印倒还清楚。拿好，白帆海正本。", "领取正本"]
	return ["绘图人的凭据", "两片外海的航历，一张外港卸货单，另加三处白帆海的测绘记录。母港不算。", "继续收集"]


func pack() -> Dictionary:
	return {
		"river": river,
		"salvage": salvage.duplicate(true),
		"canal": canal,
		"islands": islands,
		"trading": trading,
		"supplied": supplied,
		"briefed": briefed,
		"ship": ship,
		"oceans": oceans,
		"rolls": rolls.duplicate(),
		"bound": bound.duplicate(),
		"reports": reports.duplicate(),
		"lights": lights.duplicate(),
		"samples": samples,
		"landfall": landfall,
		"licensed": licensed,
		"delivery": final_delivery,
		"pending": pending,
		"log": logbook,
		"sight": sight,
		"crossing": first_crossing
	}


static func _valid_travel(p: Dictionary) -> bool:
	if (
		not p.get("canal", {}) is Dictionary
		or not p.get("islands", {}) is Dictionary
		or not p.get("supplied", []) is Array
		or not p.get("trading", false) is bool
	):
		return false
	var visited := {}
	for port in p.get("supplied", []):
		if (
			not port is String
			or visited.has(port)
			or port == "白帆港"
			or Atlas.site(port).get("type") != "port"
		):
			return false
		visited[port] = true
	if not p.get("canal", {}).is_empty() and not Canal.valid(p.canal):
		return false
	if (
		p.get("trading", false)
		and (p.get("canal", {}).is_empty() or p.get("river", 0) not in [3, 4] or p.canal.paid)
	):
		return false
	return Archipelago.valid(p.get("islands", {}))


static func valid(p: Dictionary) -> bool:
	if not _valid_travel(p) or (p.has("salvage") and not Wrecks.valid(p.salvage)):
		return false
	for key in ["briefed", "landfall", "licensed", "delivery", "pending", "crossing"]:
		if not p.get(key) is bool:
			return false
	if (
		not p.get("river") is int
		or p.river not in range(5)
		or not p.get("ship") is int
		or p.ship not in range(3)
	):
		return false
	if (p.ship == 0) != (p.river < 4) or not p.get("sight") is String:
		return false
	return _valid_records(p)


static func _valid_records(p: Dictionary) -> bool:
	for key in ["oceans", "samples", "log"]:
		if not p.get(key) is Array:
			return false
	if not Pilotage.valid(p):
		return false
	for entries in [p.samples, p.log]:
		for item in entries:
			if not item is String:
				return false
	return true


func restore(p: Dictionary) -> void:
	if p.is_empty() or not valid(p):
		return
	salvage = p.get("salvage", Wrecks.empty()).duplicate(true)
	canal = p.get("canal", {})
	islands = p.get("islands", {})
	trading = p.get("trading", false)
	supplied.assign(p.get("supplied", []))
	river = p.river
	ship = p.ship
	briefed = p.briefed
	landfall = p.landfall
	licensed = p.licensed
	final_delivery = p.delivery
	pending = p.pending
	first_crossing = p.crossing
	oceans.assign(p.oceans)
	rolls.assign(p.get("rolls", [4]))
	bound.assign(p.get("bound", [4]))
	reports.assign(p.get("reports", []))
	lights = p.get("lights", {}).duplicate()
	samples.assign(p.samples)
	logbook.assign(p.log)
	sight = p.sight
