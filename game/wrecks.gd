extends RefCounted
## Each letter has a navigable clue. Never send the survey positions to the desk.
const ITEMS := [
	{
		"title": "报晓号",
		"relic": "旧铜钟",
		"profile": 0,
		"text": "天不亮，娘就把铺子开了。她说，等你敲了头遍钟，面也该醒了。",
		"clue": "从白帆港向东两海里，再向北一海里半。",
		"hazard": "水静。上头几层好走，留口气开船长室。",
		"ending": "面馆门上挂了只铜钟。第二天，半条街都来吃早面。",
		"origin": "白帆港",
		"lengths": [2.5]
	},
	{
		"title": "白鲸号",
		"relic": "鲸牙梳",
		"profile": 1,
		"text": "小满要出嫁了。爹给她磨的梳子少一根齿，谁捡着都认得。",
		"clue": "离拾贝滩和灯塔港各两海里半，取北边的交点。",
		"hazard": "银箱比寻常的多一层。价钱好，压得人喘不上气。",
		"ending": "新娘笑了。梳背上还刻着她六岁时写反的「满」字。",
		"origin": "拾贝滩",
		"lengths": [2.5]
	},
	{
		"title": "无名私掠船",
		"relic": "纹章戒",
		"profile": 2,
		"text": "他们叫我把戒指交出来。我咬住它，等到船翻。你去查查，是谁准他们出港的。",
		"clue": "从白帆港向西两海里，再往北找沉钟礁。",
		"hazard": "隔一层就有一股急流。下双数层前先看气表。",
		"ending": "把戒面摁进封蜡，正好盖住了总督的印。",
		"origin": "白帆港",
		"lengths": [2, 2.5]
	},
	{
		"title": "慢半刻",
		"relic": "回潮表",
		"profile": 3,
		"text": "我把表拨慢了一刻，好叫渡船再等等你。等到河口起雾，你还没来。",
		"clue": "从泥螺埠正南走两海里，没到榕荫港。",
		"hazard": "雾封了舱窗，耗气难估。点灯能看清一层。",
		"ending": "表盖里塞着一张船票。背面写着「我游来的」。",
		"origin": "泥螺埠",
		"lengths": [2]
	},
	{
		"title": "碎瓷船",
		"relic": "彩釉瓶",
		"profile": 4,
		"text": "掌柜说，烧坏的都得砸了。我偷偷留了一只。瓶口缺了一小块，插枝花就看不出来。",
		"clue": "从灯塔港往东五海里，折向正北再走五海里。",
		"hazard": "碎瓷下埋着珍珠，浅舱也值得翻找。",
		"ending": "窑口照着缺边又烧了百来只，还是头一只最俏。",
		"origin": "灯塔港",
		"lengths": [5, 7]
	},
	{
		"title": "夜巡艇",
		"relic": "银哨",
		"profile": 5,
		"text": "夜里吹两声短的，岸上就知道是我。昨夜海面响了一声，守灯人等到天亮。",
		"clue": "过了南边的图缝，沿椰林港正南走两海里半。",
		"hazard": "底舱藏金。越往下，耗气越快。",
		"ending": "两声短哨。隔了片刻，岸上有人回了两声。",
		"origin": "椰林港",
		"lengths": [2.5]
	}
]
const SITES := [
	Vector2(2, -1.5),
	Vector2(4.5, -2),
	Vector2(-2, -1.73),
	Vector2(.25, 7.5),
	Vector2(11, -5),
	Vector2(0, 19.5)
]

const Dive = preload("res://game/dive.gd")


static func empty() -> Dictionary:
	return {"found": [], "spent": [], "live": []}


static func end_voyage(state: Dictionary) -> void:
	state.spent.clear()
	state.live.clear()


static func _index(i) -> bool:
	return i is int and i >= 0 and i < ITEMS.size()


static func replay(dive, record: Dictionary) -> bool:
	dive.relic_name = ITEMS[record.site].relic
	dive.start(record.seed, ITEMS[record.site].profile)
	for step in record.steps:
		if not step is String or not dive.act(step) or dive.done:
			return false
	return true


static func valid(state) -> bool:
	if not state is Dictionary or state.size() != 3:
		return false
	for key in ["found", "spent", "live"]:
		if not state.get(key) is Array or state[key].size() > ITEMS.size():
			return false
		var seen := {}
		for x in state[key]:
			var site = x
			if key == "live":
				if (
					not x is Dictionary
					or x.size() != 3
					or not x.get("seed") is int
					or not x.get("steps") is Array
					or x.steps.size() > Dive.MAX_DEPTH
				):
					return false
				site = x.get("site")
				if not _index(site) or not site in state.spent or not replay(Dive.new(), x):
					return false
			if not _index(site) or seen.has(site):
				return false
			seen[site] = true
	return true
