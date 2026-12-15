extends RefCounted
## Persistent chapter progress. The ship and chart survive even a failed voyage.
const Atlas = preload("res://game/atlas.gd")
const STOPS := ["芦灯渔村", "柳堤", "旧水闸", "白帆港"]
const HULLS := ["芦叶舟", "归燕号", "观潮号"]
const MILES := [0., 2.5, 3.25]
const PEOPLE := ["纪伯", "阿澜", "鲁克", "弥拉"]
const JOBS := ["芦灯村 · 老渔夫", "白帆港 · 领航员", "远航船坞 · 造船师", "星图馆 · 守图人"]
const LESSONS := [
	["第一课  ·  看图识路", "潮水替你推船，可不会替你认路。白帆海这张纸上，只有咱们河口一带画好了。放大瞧瞧，点圈里的柳堤，再解缆。", "我来掌舵"],
	["第二课  ·  顺流落笔", "记得那座闸吗？每年开春，银鱼都在那儿等着。按住鼠标左键，从柳堤沿河画到旧水闸。", "试着画航线"],
	["第三课  ·  留下记号", "岸上拴了条红布，提醒来往的船别撞上暗桩。你也在图上用墨笔留一笔，再点白帆港。", "拿起墨笔"],
	["交船  ·  白帆港", "纪伯让我把归燕号交给你。还用这张图，往外的空白得靠你自己填。航后红叉只记目标，等你看过水色和岸影，再亲手摆船。", "接过归燕号"]
]

var river := 0
var briefed := false
var ship := 0
var oceans: Array[int] = []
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
	if id == Vector2i.ZERO:
		return false
	var key := (id.y + 1) * 3 + id.x + 1
	if oceans.has(key):
		return false
	oceans.append(key)
	if oceans.size() == 1:
		first_crossing = true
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


func unload(id: Vector2i, cargo: int) -> String:
	if id == Vector2i.ZERO:
		return ""
	if cargo <= 0:
		return "空舱靠港，未取得卸货凭据。"
	landfall = true
	if licensed and not final_delivery and Atlas.danger(id) >= 1.5 and cargo >= 2:
		final_delivery = true
		return "边港收到了补给，九海航约已盖印。"
	return "取得外海港印。"


func objective() -> String:
	if final_delivery:
		return "九海航约已完成 · 继续绘制九张海图"
	if licensed:
		return "第二章 · 带两份货物到任一角海港卸货"
	if oceans.is_empty():
		return "第一章 · 从白帆港向北或南寻找外海"
	if can_claim():
		return "与弥拉交谈，领取白帆海正本"
	return (
		"外海 %d/2   测绘 %d/3   港印 %d/1"
		% [mini(oceans.size(), 2), mini(samples.size(), 3), int(landfall)]
	)


func conversation(who: int, v) -> Array:
	if inland():
		return LESSONS[river]
	match who:
		0:
			return ["一盏不灭的灯", "你画过的水道，就算沉了船也没人拿得走。白帆港向西北约两海里，退潮时，沉钟礁的铜钟还在水下响。", "记下了"]
		1:
			return ["风里有盐", "正东三海里是拾贝滩，再三里是灯塔港。东北有鲸骨岬，琥珀岛在东南。靠近后打出测绘牌，替弥拉抄下观测。南北各五里有外港。", "回到桌前"]
		2:
			if ship == 2:
				return ["观潮号", "我给你添了两格船体、两份补给和四格货舱。每次最远三又四分之一海里。船再大也得让着潮水。", "多谢了"]
			return [
				"一根上好的龙骨",
				"新船叫观潮号，能扛住外海的浪。给我三份船货，或四枚银币，今天就能换船。你画的图我会原样搬过去。",
				"交货换船" if v.loot >= 3 else "付 4 银币换船"
			]
		_:
			if final_delivery:
				return ["航约上的第九道印", "最后一座边港也升起了信旗。你的图上还有不少空白，海港的正本从不记录那些无名之地。", "继续探索"]
			if licensed:
				return ["第二章  ·  边海来信", "正本已经装入图册，随时可以对照手稿。四角海域的边港急需补给，带至少两份货物，去任一座边港卸货。", "接受航约"]
			if can_claim():
				return ["星图馆的火漆", "两片外海的航历、三处沿岸实测，还有引水员的港印。你有资格保管白帆海正本了。现在，轮到边港向你求援了。", "领取正本"]
			return ["绘图人的凭据", "去过两片不同的外海，在外港卸过一次货，再用测绘牌观测白帆海的三处具名海岸。白帆港不算。我会把每次航行的凭据都收好。", "继续收集"]


func pack() -> Dictionary:
	return {
		"river": river,
		"briefed": briefed,
		"ship": ship,
		"oceans": oceans,
		"samples": samples,
		"landfall": landfall,
		"licensed": licensed,
		"delivery": final_delivery,
		"pending": pending,
		"log": logbook,
		"sight": sight,
		"crossing": first_crossing
	}


static func valid(p: Dictionary) -> bool:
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
	for key in ["oceans", "samples", "log"]:
		if not p.get(key) is Array:
			return false
	for id in p.oceans:
		if not id is int or id not in range(9) or id == 4:
			return false
	for entries in [p.samples, p.log]:
		for item in entries:
			if not item is String:
				return false
	return true


func restore(p: Dictionary) -> void:
	if p.is_empty() or not valid(p):
		return
	river = p.river
	ship = p.ship
	briefed = p.briefed
	landfall = p.landfall
	licensed = p.licensed
	final_delivery = p.delivery
	pending = p.pending
	first_crossing = p.crossing
	oceans.assign(p.oceans)
	samples.assign(p.samples)
	logbook.assign(p.log)
	sight = p.sight
