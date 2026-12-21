extends RefCounted
## One slot on the skiff's register can go to either a delivery or the
## local patron. Progress is derived from actual deals, never button clicks.
const Water = preload("res://game/waterways.gd")
const Fair = preload("res://game/canal_fair.gd")
const NAMES := ["捎一桌饭", "替窑主投标", "认蓝布", "给皇上奉茶", "收三家零担", "押船闯滩", "借料开席", "请全船喝粥"]
const FEES := [20, 20, 20, 26, 13, 23, 18, 29]
const CARGO := [{}, {}, {}, {"茶": 1}, {}, {}, {}, {"米": 1, "盐": 1}]
const JOBS := [
	"纪伯要请客。配载交船时装上至少三块货板，再给葛嫂或小满回封信。两件事先办哪件都成。",
	"窑主想试试你的眼力。在同一场竞拍中拿下至少两批。窑主付脚钱，货也归你。",
	"小白认字，小青认花。两头都得问。要是先问小青，小白就跟着船走了。",
	"最晚第五刻到锣船坞，回信混进传菜队。再交一包茶，趁台上的皇上还没卸妆。",
	"替三家铺子解燃眉之急。在三个不同码头各卖出至少一件紧俏货，看河图上的方印。",
	"蟹爪沙缺个带船的。闯滩时至少带回六文脚钱。翻到一半记得收手，撞礁丢了钱不算。",
	"船东要摆三桌席。在百船埠开坊，借公料和上道菜的回礼，连做三单再结账。",
	"把小满的碗交到人手里，再出一份米、一包盐。赶末班船的每人都有一碗热粥。"
]


static func _tally(s: Dictionary, name: String) -> int:
	var best := 0
	for id in s.river.fair:
		var d: Dictionary = s.river.fair[id]
		if not d.result or Fair.title(s, int(id)) != name:
			continue
		match name:
			"配载":
				best = maxi(best, d.values.size() - d.values.count(-1))
			"竞拍":
				best = maxi(best, d.won)
			"开坊":
				best = maxi(best, d.values.size())
			"闯滩":
				if not d.get("bust", false):
					best = maxi(best, d.pot)
	return best


static func _tasks(s: Dictionary) -> Array:
	var m: Dictionary = s.river.story
	var tasks := []
	match s.river.leaf:
		0:
			tasks = [["配载", _tally(s, "配载"), 3], ["回信", int(m.has("host")), 1]]
		1:
			tasks = [["一场中标", _tally(s, "竞拍"), 2]]
		2:
			tasks = [["认字", int(m.has("ink")), 1], ["认花", int(m.has("blue")), 1]]
		3:
			tasks = [["上台", int(m.get("guest") == "stage"), 1]]
		4:
			tasks = [["解急", s.river.market.sold.size(), 3]]
		5:
			tasks = [["脚钱", _tally(s, "闯滩"), 6]]
		6:
			tasks = [["连做", _tally(s, "开坊"), 3]]
		_:
			tasks = [["送碗", int(m.has("served")), 1]]
	return tasks


# Some patrons are out of reach after a missed show or a failed bid.
static func _missed(s: Dictionary, tasks: Array) -> String:
	var leaf: int = s.river.leaf
	var m: Dictionary = s.river.story
	var here: int = s.step % 10
	if leaf == 3:
		if (
			m.get("guest") != "stage"
			and (m.has("guest") or s.river.clock + Water.cost(3, here, 5) > 5)
		):
			return "戏已散场，奉茶的差事没赶上。"
	var stalls := {0: "配载", 1: "竞拍", 5: "闯滩", 6: "开坊"}
	if leaf in stalls and tasks[0][1] < tasks[0][2]:
		for at in Fair.TABLES[leaf]:
			if (
				Fair.title(s, at) == stalls[leaf]
				and not Fair.done(s, at)
				and s.river.clock + Water.cost(leaf, here, at) <= 12
			):
				return ""
		return "这段的%s摊已经收了，或是赶不及了。" % stalls[leaf]
	return ""


static func offer(s: Dictionary) -> Dictionary:
	if (
		s.step >= 80
		or not s.has("river")
		or s.river.extra
		or (not s.river.chartered and s.river.leaf in s.river.get("net", {}).get("taken", []))
	):
		return {}
	var leaf: int = s.river.leaf
	var ready := true
	var items := PackedStringArray()
	var tasks := _tasks(s)
	for test in tasks:
		ready = ready and test[1] >= test[2]
		items.append("%s %d/%d" % [test[0], mini(test[1], test[2]), test[2]])
	var goods: Dictionary = CARGO[leaf]
	for good in goods:
		items.append("%s %d/1" % [good, mini(s.cargo[good], 1)])
		ready = ready and s.cargo[good] > 0
	return {
		"name": NAMES[leaf],
		"pay": FEES[leaf],
		"text": JOBS[leaf],
		"progress": "    ".join(items),
		"goods": goods,
		"missed": "" if ready else _missed(s, tasks),
		"ready": ready and 1 not in s.river.market.paid
	}


static func claim(s: Dictionary) -> String:
	var job := offer(s)
	if job.is_empty() or not job.ready:
		return ""
	for good in job.goods:
		s.cargo[good] -= job.goods[good]
	s.coins += job.pay
	s.river.market.paid.append(1)
	s.river.chartered = true
	s.river.orders += 1
	if s.river.has("net"):
		return "%s，收 %d 文。已抵第二单。" % [job.name, job.pay]
	return "%s，收 %d 文。本折第二单已换成这趟差事。" % [job.name, job.pay]
