extends RefCounted
## One captain's cards and resources. Only the navigator determines what is
## encountered. No coordinates or chart data enter the deck or the career save.

const MAX_LEVEL := 3
const STORE_TITLES := ["口粮", "修船木料", "护舷索"]
const CREWS := [
	{"hull": 6, "food": 10, "capacity": 8, "oars": 2, "skill": "scout"},
	{"hull": 6, "food": 8, "capacity": 14, "oars": 1, "skill": "trade"},
	{"hull": 8, "food": 8, "capacity": 10, "oars": 3, "skill": "board"},
]
# Event title, description, damage on entry, pool for the new opportunity card.
const EVENTS := {
	"start": ["趁潮出港", "顺着潮水，开始第一段航程。", 0, ["flotsam"]],
	"calm": ["风平浪静", "帆影掠过海面，正适合整理船舱。", 0, ["flotsam", "oar", "net"]],
	"storm": ["逆浪拍舷", "暴雨打裂船板，船体 −1。", 1, ["patch", "wreck"]],
	"pirate": ["黑帆逼近", "陌生快船擦过船舷，船体 −1。", 1, ["fight", "wreck"]],
	"fish": ["银鳞如雨", "鱼群跃过船尾。趁潮退前收网。", 0, ["net", "pearls"]],
	"ruin": ["浅滩遗珍", "古老的货舱里，还躺着封蜡的香料箱。", 0, ["spice", "hold"]],
	"beast": ["深海巨影", "巨大的触手拍上船舷，船体 −2。", 2, ["fight", "amber"]],
	"port": ["港灯长明", "引水船已靠近。卸货即可安全结算。", 0, ["patch"]],
}
# Titles, illustrations, action point costs and rules for individual cards.
const DEFINITIONS := {
	"survey": ["测绘", "compass", 1, "观测方位 · 采集地标"],
	"scout": ["侦查", "sail", 1, "成功得 2 货物"],
	"trade": ["交易", "crate", 1, "成功得 3 货物"],
	"board": ["跳帮", "anchor", 1, "成功得 4 货物\n失败船体 −1"],
	"flotsam": ["捞起浮箱", "crate", 1, "货物 +1"],
	"oar": ["备用船桨", "sail", 1, "本航次船桨 +1\n货物 +1"],
	"net": ["抛网捕鱼", "fish", 1, "补给 +1 · 货物 +1"],
	"patch": ["紧急修补", "repair", 1, "船体 +2"],
	"wreck": ["回收残骸", "crate", 1, "船体 +1 · 货物 +1"],
	"fight": ["迎战", "anchor", 2, "成功得 5 货物\n失败船体 −1"],
	"pearls": ["珍珠母贝", "fish", 1, "货物 +3"],
	"spice": ["古港香料", "crate", 2, "货物 +5"],
	"hold": ["扩建货舱", "crate", 1, "本航次容量 +3\n货物 +2"],
	"amber": ["鲸腹龙涎", "fish", 2, "货物 +4 · 船体 +1"],
	"supply": ["引航补给", "fish", 1, ""],
	"journal": ["船长手记", "compass", 0, "未用时成功率 +10%\n打出后本回合必成\n每航次限用一次"],
}

var large_hull := false
var phase := "port"
var turn := 0
var hull := 6
var max_hull := 6
var food := 10
var max_food := 10
var capacity := 8
var oars := 2
var loot := 0
var coins := 0
var level := 0
var ap := 0
var runs := 0
var last_gain := 0
var last_success := false
var build_id := 0
var sponsored := false
var location := "白帆港"
var event_key := "port"
var event_title := ""
var event_text := ""
var note := ""
var cards: Array[Dictionary] = []
# Each card costs its index + 1 cargo slots while held.
# 0 = still available, 1 = held, 2 = played this voyage.
var stores: Array[int] = [0, 0, 0]
var guard := false
var discards: Array[String] = []
# One slip per discarded title. An empty dictionary means a title-only save.
var slips: Array[Dictionary] = []
var draw_clue := ""

var _rng := RandomNumberGenerator.new()
var _journal_turn := 0
var _at_port := false


func begin(crew: int = 0, sponsor: bool = false) -> bool:
	if phase != "port" or crew < 0 or crew >= CREWS.size():
		return false
	phase = "sailing"
	runs += 1
	turn = 1
	last_gain = 0
	last_success = false
	loot = 0
	_clear_supplies()
	build_id = crew
	sponsored = sponsor
	_reset_ship()
	_journal_turn = 0
	_at_port = false
	location = "白帆港外"
	cards.assign(
		[
			_card("survey", "基础"),
			_card(CREWS[crew].skill, "基础"),
			{},
			_card("supply", "港口"),
			_card("journal", "永久")
		]
	)
	_deal("start")
	note = "每回合 2 点，航行消耗 1 补给。"
	return true


func _card(key: String, kind: String) -> Dictionary:
	var def: Array = DEFINITIONS[key]
	var desc: String = def[3]
	if key == "supply":
		desc = "补给 +%d\n每航次限一次" % (2 + level)
	return {
		"key": key,
		"kind": kind,
		"title": def[0],
		"icon": def[1],
		"cost": def[2],
		"text": desc,
		"used": false,
		"cooldown": 0,
		"rate": 0
	}


func _deal(key: String) -> void:
	event_key = key
	draw_clue = ""
	var event: Array = EVENTS[key]
	event_title = event[0]
	event_text = event[1]
	ap = 2
	for i in 2:
		var card := cards[i]
		card.cooldown = maxi(0, card.cooldown - 1)
		card.used = card.cooldown > 0
	var pool: Array = event[3]
	cards[2] = _card(pool[_rng.randi_range(0, pool.size() - 1)], "机缘")
	_update_rates()


func _discard(played: bool) -> void:
	var card := cards[2]
	discards.append(card.title)
	var slip := {
		"turn": turn,
		"key": card.key,
		"event": event_key,
		"played": played,
		"detail": note if played else "",
		"clue": draw_clue,
	}
	slips.append(slip)
	draw_clue = ""


func reserved() -> int:
	var occupied := 0
	for i in stores.size():
		if stores[i] == 1:
			occupied += i + 1
	return occupied


func free_slots() -> int:
	return capacity - loot - reserved()


func can_exchange(i: int) -> bool:
	return (
		phase == "sailing"
		and i >= 0
		and i < stores.size()
		and stores[i] == 0
		and free_slots() >= i + 1
	)


func exchange(i: int) -> bool:
	if not can_exchange(i):
		return false
	stores[i] = 1
	note = "换得%s，占用 %d 格货舱。" % [STORE_TITLES[i], i + 1]
	return true


func can_use_store(i: int) -> bool:
	if phase != "sailing" or i < 0 or i >= stores.size() or stores[i] != 1:
		return false
	match i:
		0:
			return food < max_food
		1:
			return hull < max_hull
		2:
			return not guard
	return false


func use_store(i: int) -> bool:
	if not can_use_store(i):
		return false
	stores[i] = 2
	match i:
		0:
			var gain := mini(2, max_food - food)
			food += gain
			note = "使用口粮，补给 +%d。" % gain
		1:
			var gain := mini(2, max_hull - hull)
			hull += gain
			_update_rates()
			note = "用木料修船，船体 +%d。" % gain
		2:
			guard = true
			note = "已系护舷索，下次遇险抵消至多 2 点损伤。"
	return true


func _update_rates() -> void:
	for card in cards:
		var base: int
		match card.key:
			"scout":
				base = 50 + oars * 10
			"trade":
				base = 40 + capacity * 3
			"board", "fight":
				base = 25 + oars * 7 + hull * 3
			_:
				continue
		var passive := 10 if _journal_turn == 0 else 0
		card.rate = 100 if _journal_turn == turn else mini(95, base + passive)


func can_play(index: int) -> bool:
	if phase != "sailing" or index < 0 or index >= cards.size() or food == 0:
		return false
	var card := cards[index]
	if card.used or card.cost > ap:
		return false
	if card.key == "supply":
		return food < max_food
	if card.key == "journal":
		# Don't spend the journal unless there's still a roll it can affect.
		for other in cards:
			if other.rate > 0 and not other.used and other.cost <= ap:
				return true
		return false
	return true


func cooldown_for(card: Dictionary) -> int:
	if card.kind != "基础":
		return 0
	return 1 if build_id == 0 and card.key == "survey" else 2


func play(index: int) -> bool:
	if not can_play(index):
		return false
	var card := cards[index]
	card.used = true
	ap -= card.cost
	if card.kind == "基础":
		# One turn to return the scholar's chart, two for every other skill.
		card.cooldown = cooldown_for(card)
	last_success = card.rate == 0 or _rng.randi_range(1, 100) <= card.rate
	var previous := [loot, food, hull, capacity, oars]
	if last_success:
		_apply(card.key)
	elif card.key in ["board", "fight"]:
		hull -= 1
	loot = mini(loot, capacity - reserved())
	hull = mini(hull, max_hull)
	food = mini(food, max_food)
	if hull <= 0:
		_lose("船体破裂")
		return true
	_update_rates()
	note = _feedback(card, previous)
	if index == 2:
		_discard(true)
	return true


func _apply(key: String) -> void:
	match key:
		"scout":
			loot += 2
		"trade", "pearls":
			loot += 3
		"board":
			loot += 4
		"flotsam":
			loot += 1
		"oar":
			oars += 1
			loot += 1
		"net":
			food += 1
			loot += 1
		"patch":
			hull += 2
		"wreck":
			hull += 1
			loot += 1
		"fight", "spice":
			loot += 5
		"hold":
			capacity += 3
			loot += 2
		"amber":
			loot += 4
			hull += 1
		"supply":
			food += 2 + level
		"journal":
			_journal_turn = turn
		# The caller applies the chart observation to its own navigation state.
		"survey":
			pass


func _feedback(card: Dictionary, previous: Array) -> String:
	if card.key == "journal":
		return "船长手记 · 本回合的判定必定成功。"
	if card.key == "survey":
		return "正在测算航位。"
	var details := PackedStringArray()
	var current := [loot, food, hull, capacity, oars]
	for i in current.size():
		var change: int = current[i] - previous[i]
		if change:
			details.append("%s %+d" % [["货物", "补给", "船体", "容量", "船桨"][i], change])
	if last_success and details.is_empty():
		details.append("船体完好" if card.key == "patch" else "货舱已满")
	var outcome := "成功" if last_success else "失败"
	return (card.title + outcome + "  " + "  ".join(details)).strip_edges()


func can_move() -> bool:
	return phase == "sailing" and ap < 2 and food > 0


func can_coast() -> bool:
	return (
		phase == "sailing"
		and food > 1
		and ap == 2
		and event_key == "calm"
		and _journal_turn != turn
	)


func advance(encounter: Dictionary, carry_on := false) -> bool:
	# Selecting continuous sailing explicitly passes only uneventful hands.
	var coast := carry_on and can_coast()
	if (not can_move() and not coast) or not encounter.get("type") is String:
		return false
	var key: String = encounter.type
	if key not in EVENTS or key == "start" or not encounter.get("name", "") is String:
		return false
	# Record the old hand before the turn and encounter change.
	if not cards[2].used:
		_discard(false)
	turn += 1
	food -= 1
	event_key = key
	_at_port = key == "port"
	location = encounter.get("name", "")
	if location.is_empty():
		location = "港口" if _at_port else "远海"
	var damage: int = EVENTS[key][2]
	var blocked := mini(2, damage) if guard else 0
	if blocked > 0:
		guard = false
	hull = maxi(0, hull - (damage - blocked))
	if hull == 0:
		_lose("船体破裂")
	elif food == 0 and not _at_port:
		_lose("补给耗尽")
	else:
		_deal(key)
		note = "抵达%s，可以安全卸货。" % location if _at_port else "补给 −1 · 获得机缘「%s」" % cards[2].title
		if blocked > 0:
			event_text = event_text.get_slice("，", 0) + "，护舷索挡下 %d 点损伤。" % blocked
			note = "护舷索抵消 %d 点损伤 · " % blocked + note
	return true


func retire() -> void:
	if phase == "sailing":
		_lose("放弃本轮")


func _lose(reason: String) -> void:
	phase = "lost"
	note = "%s，遗失了 %d 份货物。" % [reason, loot]
	_end_hand()


func _end_hand() -> void:
	loot = 0
	ap = 0
	event_title = ""
	event_text = ""
	cards.clear()
	_clear_supplies()


func _clear_supplies() -> void:
	stores.fill(0)
	guard = false
	discards.clear()
	slips.clear()
	draw_clue = ""


func dock() -> bool:
	if phase != "sailing" or not _at_port:
		return false
	phase = "banked"
	last_gain = loot
	coins += loot
	note = "在%s卸货，获得 %d 银币。" % [location, last_gain]
	_end_hand()
	return true


func home() -> bool:
	if phase != "lost" and phase != "banked":
		return false
	phase = "port"
	event_key = "port"
	turn = 0
	location = "白帆港"
	note = ""
	_at_port = false
	sponsored = false
	_reset_ship()
	return true


# The harbour preview, the three-dimensional tray and the submitted loadout
# must always agree, including refits, the hired crew and sponsor's provisions.
func loadout(crew: int, large: bool, extra_food: int) -> Dictionary:
	var ship: Dictionary = CREWS[crew]
	return {
		"hull": ship.hull + (2 if large else 0),
		"food": ship.food + (2 if large else 0) + extra_food,
		"capacity": ship.capacity + level * 2 + (4 if large else 0),
		"oars": ship.oars + level
	}


func _reset_ship() -> void:
	var spec := loadout(build_id, large_hull, 2 if sponsored else 0)
	max_hull = spec.hull
	max_food = spec.food
	hull = max_hull
	food = max_food
	capacity = spec.capacity
	oars = spec.oars


func upgrade_cost() -> int:
	return 5 + 3 * level


func upgrade() -> bool:
	if phase != "port" or level >= MAX_LEVEL or coins < upgrade_cost():
		return false
	coins -= upgrade_cost()
	level += 1
	_reset_ship()
	note = "改装完成 · 容量 +2，船桨 +1，港口补给 +1。"
	return true


func snapshot() -> Dictionary:
	return {"coins": coins, "level": level, "runs": runs}


func restore(data: Dictionary) -> bool:
	if phase != "port":
		return false
	# JSON reads numbers as floats. Reject malformed saves before assigning.
	for key in ["coins", "level", "runs"]:
		var n = data.get(key)
		if (
			typeof(n) not in [TYPE_INT, TYPE_FLOAT]
			or not is_finite(n)
			or n < 0
			or n > 100000000
			or int(n) != n
		):
			return false
	if data.level > MAX_LEVEL:
		return false
	coins = int(data.coins)
	level = int(data.level)
	runs = int(data.runs)
	_reset_ship()
	return true


func improve_hull() -> void:
	if large_hull:
		return
	large_hull = true
	max_hull += 2
	max_food += 2
	hull += 2
	food += 2
	capacity += 4
	_update_rates()
