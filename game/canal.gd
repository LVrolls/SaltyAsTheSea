extends RefCounted
## A single downstream freight run. Cash, the five hold slots and promises
## made on the river belong to the little skiff until the ship changes hands.

const Freight = preload("res://game/freight.gd")
const Upper = preload("res://game/canal_upper.gd")
const Lower = preload("res://game/canal_lower.gd")
const CHAPTERS := Upper.CHAPTERS + Lower.CHAPTERS
const STOPS := Upper.STOPS + Lower.STOPS
const LEGS := 80
const PRICE := 300
const CAPACITY := 5
const GOODS := ["米", "布", "茶", "盐", "木"]
const KINDS := ["市集", "浅滩", "码头", "水闸", "船坞"]
const PILOTS := {1: "tow", 4: "sound", 8: "fish"}
const SALVAGE := 2
const SURETY := 2
const SILVER := 70
const DOCK := "白帆港船坞"

# Never ask a penniless crew to replay the campaign. These are whole
# contracts, payable only against the outstanding balance. A useful
# connection from the river gives access to a better one.
const WORK := [
	["替渡船跑十天", "桨柄磨亮了，十天工钱全交到船坞。", "upper_five", "承包逢五散货", "沿河人都认得这块牌子，船船满载。"],
	["替戏班搬箱", "二十箱行头送到戏园，工钱记进了船账。", "lower_crown", "押送全班戏服", "严大娘把整班的行头交给了你。"],
	["给鱼行运冰", "赶在太阳出来前，冰送到了鱼行。", "upper_fish", "合运银鱼", "葛嫂来信，几家鱼行的运脚都结清了。"],
	["替货栈点数", "货栈结账，东家派人给船坞送钱。", "lower_abacus", "替船行算账", "严大娘那把算盘，给你挣回了一袋钱。"],
	["给米行扛包", "粮船卸完了，谷壳粘了一背。", "upper_scale", "当一季秤手", "葛嫂担保的秤手，行里肯出高价。"],
	["去船台捻缝", "船底捻完最后一条缝，船钱也结清了。", "upper_sound", "带船过浅滩", "避过沙脊，船主把引航费送到了船坞。"],
]

# A promise points back to the stop where the player could have made it.
var _origins := {}
var _places: Array[String] = []


func _init() -> void:
	for stop in STOPS:
		_places.append(stop[1])
		for option in stop[4]:
			if option.size() > 6 and option[6] != "":
				_origins[option[6]] = stop[1]
	_places.append(DOCK)


static func fresh(market_seed := -1) -> Dictionary:
	return {
		"seed": randi() if market_seed < 0 else market_seed & 0xffffffff,
		"step": 0,
		"coins": 8,
		"cargo": {"米": 0, "布": 0, "茶": 0, "盐": 0, "木": 0},
		"bought": 0,
		"reputation": 0,
		"flags": {},
		"piloted": "",
		"last": "",
		"jobs": 0,
		"paid": false,
		"receipts": [],
	}


func places(_s: Dictionary) -> Array[String]:
	return _places.duplicate()


func used(s: Dictionary) -> int:
	var n := 0
	for good in GOODS:
		n += s.cargo[good]
	return n


func hold(s: Dictionary) -> String:
	var list := PackedStringArray()
	for good in GOODS:
		if s.cargo[good]:
			list.append("%s%d" % [good, s.cargo[good]])
	return "货舱 %d/%d · %s" % [used(s), CAPACITY, " ".join(list) if list else "空舱"]


func capital(s: Dictionary) -> int:
	if s.paid:
		return s.coins
	return s.coins + used(s) * SALVAGE + maxi(0, s.reputation) * SURETY


func status(s: Dictionary) -> String:
	return "船资 %d/%d · 现钱 %d · 信义 %d" % [capital(s), PRICE, s.coins, s.reputation]


func ready(s: Dictionary) -> bool:
	return s.step == LEGS and not s.paid and capital(s) >= PRICE


func done(s: Dictionary) -> bool:
	return s.paid


func _silver(amount: int) -> int:
	return mini(3, floori(float(amount) / SILVER))


func bonus(s: Dictionary) -> int:
	return projected_bonus(s) if done(s) else 0


func projected_bonus(s: Dictionary) -> int:
	var surplus: int = s.coins if done(s) else maxi(0, capital(s) - PRICE)
	var timely := int(s.has("river") and s.river.extra == 0)
	return mini(3, timely + _silver(surplus))


func can_pilot(s: Dictionary) -> bool:
	return s.step < LEGS and PILOTS.has(s.step % 10) and s.piloted == ""


func pilot_action(s: Dictionary) -> String:
	return PILOTS[s.step % 10] if can_pilot(s) else ""


func pilot_good(s: Dictionary) -> String:
	return GOODS[(s.seed + s.step * 7 + floori(float(s.step) / 10.)) % GOODS.size()]


func pilot_amount(s: Dictionary, action: String) -> int:
	if action == "" or action != pilot_action(s):
		return 0
	var kind: String = STOPS[s.step][0]
	match action:
		"tow":
			return 3 if kind in ["码头", "水闸"] else 2
		"sound":
			return 2 if kind in ["浅滩", "船坞"] else 1
		"fish":
			return int(used(s) < CAPACITY)
	return 0


func pilot(s: Dictionary, action: String) -> String:
	if s.has("river"):
		return ""
	var result := pilot_reward(s, action)
	if result != "":
		s.receipts.append(action)
	return result


func pilot_reward(s: Dictionary, action: String) -> String:
	var amount := pilot_amount(s, action)
	if not amount:
		return ""
	match action:
		"tow":
			s.coins += amount
			s.last = "替人带缆，得了%d文纤钱。" % amount
		"sound":
			s.reputation += amount
			s.last = "水深写上岸桩，过船都记你的好。信义 +%d" % amount
		"fish":
			var good := pilot_good(s)
			s.cargo[good] += 1
			s.last = "钩起一只浮箱，里头的%s还干着。%s +1" % [good, good]
	s.piloted = action
	return s.last


# A reputation for helping river folk earns the wholesale rate. Fees grow
# downstream so the first few favours cannot carry a trader to the sea.
func trusted(s: Dictionary) -> bool:
	return s.step < LEGS and s.reputation >= 2 * (1 + floori(float(s.step) / 10.))


# Binding prices to the voyage and stop prevents price changes on reload.
# Each quay imports one good and exports another. The public sell price is
# independent of reputation so next-stop quotes always hold.
func _prices(s: Dictionary, step: int, i: int) -> Vector2i:
	# The skiff's first salt and rice contracts set known local prices.
	# Choose the day's specialty and shortage from the remaining goods.
	var reserved := -1
	if step < 3:
		reserved = GOODS.find("盐")
		if i == reserved:
			return [Vector2i(3, 1), Vector2i(7, 4), Vector2i(6, 4)][step]
	elif step in [3, 5]:
		reserved = GOODS.find("米")
		if i == reserved:
			return Vector2i(3, 1) if step == 3 else Vector2i(7, 5)
	var pool := GOODS.size() - int(reserved >= 0)
	var rank := i - int(reserved >= 0 and i > reserved)
	var roll := hash([s.seed, step])
	var source := roll % pool
	if rank == source:
		return Vector2i(2 if trusted(s) else 3, 1)
	var wanted := (source + 1 + ((roll >> 5) % (pool - 1))) % pool
	var swing := (roll >> (9 + i * 3)) % 3
	var price := (5 if rank == wanted else 2) + swing
	var kind: String = STOPS[step][0]
	var margin := 1 if kind == "市集" else 2
	if kind in ["浅滩", "水闸"]:
		margin += 1
	return Vector2i(price + margin, price)


func _stock(s: Dictionary) -> int:
	return (2 if STOPS[s.step][0] == "市集" else 1) - s.bought


func market(s: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if s.step >= LEGS:
		return result
	var stock := _stock(s)
	var room := CAPACITY - used(s)
	for i in GOODS.size():
		var good: String = GOODS[i]
		var price := _prices(s, s.step, i)
		var following := SALVAGE
		if s.step + 1 < LEGS:
			following = _prices(s, s.step + 1, i).y
		var row := {
			"good": good,
			"count": s.cargo[good],
			"stock": stock,
			"buy": price.x,
			"sell": price.y,
			"next": following,
			"discount": price.x == 2,
			"can_buy": stock > 0 and room > 0 and s.coins >= price.x,
			"can_sell": s.cargo[good] > 0,
		}
		result.append(row)
	return result


func trade(s: Dictionary, good: String, quantity: int) -> String:
	if s.has("river") or s.step >= LEGS or good not in GOODS or quantity == 0:
		return ""
	if quantity < -s.cargo[good] or quantity > _stock(s) or used(s) + quantity > CAPACITY:
		return ""
	var prices := _prices(s, s.step, GOODS.find(good))
	var cost := quantity * (prices.x if quantity > 0 else prices.y)
	if cost > s.coins:
		return ""
	s.coins -= cost
	s.cargo[good] += quantity
	s.bought += maxi(0, quantity)
	s.receipts.append([good, quantity])
	s.last = (
		"%s%s%d，%s%d文。"
		% [
			"买入" if quantity > 0 else "卖出",
			good,
			absi(quantity),
			"花了" if quantity > 0 else "收了",
			absi(cost)
		]
	)
	return s.last


func _forecast(s: Dictionary) -> String:
	# A private contract can beat the wharf rate. Show the best paying
	# accessible delivery in the next three stops before the player buys.
	var value := 0
	var line := ""
	for i in range(s.step + 1, mini(s.step + 4, LEGS)):
		if STOPS[i].size() > 6 and STOPS[i][6]:
			continue
		for action in STOPS[i][4]:
			if action.size() < 5 or action[4] >= 0 or action[2] <= value:
				continue
			if action.size() > 7 and action[7] != "" and not s.flags.has(action[7]):
				continue
			value = action[2]
			line = "%d站后 · %s收%s%d，给%d文" % [i - s.step, STOPS[i][1], action[3], -action[4], value]
	if line != "":
		return line
	if not trusted(s) and s.step < LEGS - 1:
		return "信义满%d，特产便宜1文" % (2 * (1 + floori(float(s.step) / 10.)))
	return "靠港时每件余货抵%d文，每点信义抵%d文" % [SALVAGE, SURETY]


# Authored choices: label, result, cash, [commodity, units, reputation,
# promise made, promise required]. No inventory deltas are applied until
# all requirements pass, including when a stale button event is received.
func _reason(s: Dictionary, action: Array) -> String:
	if s.has("river") and action.size() > 6 and action[6] != "" and s.flags.has(action[6]):
		return "已办妥"
	if action.size() > 7 and action[7] != "" and not s.flags.has(action[7]):
		return "缺%s的约定" % _origins[action[7]]
	if s.coins + action[2] < 0:
		return "还差%d文" % (-action[2] - s.coins)
	if action.size() >= 5 and action[4] != 0:
		if used(s) + action[4] > CAPACITY:
			return "需腾出%d格舱" % (used(s) + action[4] - CAPACITY)
		var n: int = s.cargo[action[3]] + action[4]
		if n < 0:
			return "还缺%s%d" % [action[3], -n]
	return ""


func _effect(action: Array) -> String:
	var list := PackedStringArray()
	if action[2]:
		list.append("钱%+d" % action[2])
	if action.size() >= 5 and action[4]:
		list.append("%s%+d" % [action[3], action[4]])
	if action.size() >= 6 and action[5]:
		list.append("信义%+d" % action[5])
	if list:
		return " ".join(list)
	return "结下约定" if action.size() > 6 and action[6] != "" else "分文不取"


func current(s: Dictionary) -> Dictionary:
	var index: int = s.step
	if index == LEGS:
		return _shipyard(s)
	var stop: Array = STOPS[index]
	var chapter := floori(float(index) / 10.)
	var text: String = stop[3]
	if stop.size() > 5 and not stop[5].is_empty() and s.flags.has(stop[5][0]):
		text = stop[5][1]
	var choices: Array[Dictionary] = []
	for action in stop[4]:
		var reason := _reason(s, action)
		var choice := {
			"label": action[0],
			"effect": "选后揭晓" if stop.size() > 6 and stop[6] else _effect(action),
			"available": reason == "",
			"reason": reason,
		}
		choices.append(choice)
	return {
		"index": index,
		"chapter": CHAPTERS[chapter],
		"chapter_number": chapter + 1,
		"kind": stop[0],
		"place": stop[1],
		"speaker": stop[2],
		"text": text,
		"choices": choices,
		"forecast": _forecast(s),
	}


func choose(s: Dictionary, index: int) -> String:
	if index < 0 or done(s) or s.has("river"):
		return ""
	if s.step == LEGS:
		return _settle(s, index)
	var line := errand(s, index)
	if line == "":
		return ""
	s.receipts.append(index)
	s.step += 1
	s.bought = 0
	s.piloted = ""
	s.last = line
	return s.last


func errand(s: Dictionary, index: int) -> String:
	if s.step >= LEGS or index < 0:
		return ""
	var actions: Array = STOPS[s.step][4]
	if index >= actions.size():
		return ""
	var action: Array = actions[index]
	if _reason(s, action) != "":
		return ""
	s.coins += action[2]
	if action.size() > 4 and action[4]:
		s.cargo[action[3]] += action[4]
	if action.size() > 5:
		s.reputation += action[5]
	if action.size() > 6 and action[6] != "":
		s.flags[action[6]] = true
	return action[1]


func dispatch(s: Dictionary, id: String) -> String:
	return Freight.act(self, s, id)


func replay(s: Dictionary, entry: Variant) -> String:
	if entry is String and entry.begins_with("~"):
		return dispatch(s, entry.substr(1))
	if s.has("river"):
		return ""
	if entry is int:
		return choose(s, entry)
	if entry is String:
		return pilot(s, entry)
	if entry is Array and entry.size() == 2 and entry[0] is String and entry[1] is int:
		return trade(s, entry[0], entry[1])
	return ""


func _wage(s: Dictionary, index: int) -> int:
	return mini(PRICE - capital(s), ceili(float(PRICE) / WORK.size()) + 16 * index)


func _shipyard(s: Dictionary) -> Dictionary:
	var text := ""
	var choices: Array[Dictionary] = []
	var forecast := "余货每件抵%d文，信义每点抵%d文" % [SALVAGE, SURETY]
	var owed := PRICE - capital(s)
	if done(s):
		text = s.last
	elif ready(s):
		text = (
			"芦叶舟托人送回村里。余货折%d文，乡亲担保抵%d文。船钱够啦！瞧，归燕号在栈桥那头等你。"
			% [used(s) * SALVAGE, maxi(s.reputation, 0) * SURETY]
		)
		forecast = "余款%d文，出海带%d枚银币（每%d文兑1枚，最多3枚）" % [-owed, _silver(-owed), SILVER]
		choices.append(
			{"label": "买下归燕号", "effect": "船资-%d" % PRICE, "available": true, "reason": ""}
		)
	else:
		var row: Array = WORK[s.jobs]
		text = "船钱还差%d文。船主肯等，先把芦叶舟留下跑几趟。码头的活儿我打听过了，你挑一个，工钱直接抵船款。" % owed
		for i in 2:
			var unlocked: bool = i == 0 or s.flags.has(row[2])
			var wage := _wage(s, i)
			choices.append(
				{
					"label": row[i * 3],
					"effect": "钱+%d" % wage,
					"available": unlocked,
					"reason": "" if unlocked else "缺%s的约定" % _origins[row[2]]
				}
			)
	return {
		"index": LEGS,
		"chapter": CHAPTERS[-1],
		"chapter_number": CHAPTERS.size(),
		"kind": "船坞",
		"place": DOCK,
		"speaker": "阿澜",
		"text": text,
		"choices": choices,
		"forecast": forecast,
	}


func _settle(s: Dictionary, index: int) -> String:
	if ready(s):
		if index != 0:
			return ""
		s.coins = capital(s) - PRICE
		for good in GOODS:
			s.cargo[good] = 0
		s.paid = true
		s.last = "船契上落了你的名字。阿澜把归燕号的缆绳递给你。"
	else:
		var row: Array = WORK[s.jobs]
		if index > 1 or (index == 1 and not s.flags.has(row[2])):
			return ""
		s.coins += _wage(s, index)
		s.jobs += 1
		s.last = row[index * 3 + 1]
	s.receipts.append(index)
	return s.last


# Replay a bounded, data-only receipt book on save/load. A checkpoint
# cannot award a deal twice, invent cargo or skip straight to the ship.
static func valid(s: Dictionary) -> bool:
	if (
		not s.get("seed") is int
		or s.seed < 0
		or s.seed > 0xffffffff
		or not s.get("receipts") is Array
	):
		return false
	# Pre-chart receipts remain playable up to the migration boundary.
	# Each later day is bounded by the bell budget and local stock.
	if s.receipts.size() > 8192:
		return false
	var model := new()
	var restored := fresh(s.seed)
	for entry in s.receipts:
		if model.replay(restored, entry) == "":
			return false
	return restored == s
