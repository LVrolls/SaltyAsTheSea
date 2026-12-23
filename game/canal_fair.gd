extends RefCounted
## Fair tables share the skiff's purse and hold. Only an opened table, an
## irreversible turn or a settlement belongs in the replayable receipt book.
## In particular, rotating a tile and changing a sealed bid are free drafts.
const Market = preload("res://game/canal_market.gd")
const GOODS := Market.GOODS
const TABLES := [
	{0: "配载", 2: "竞拍", 4: "开坊", 7: "配载", 8: "闯滩"},
	{0: "竞拍", 2: "开坊", 3: "配载", 6: "竞拍", 8: "闯滩"},
	{0: "开坊", 2: "配载", 4: "竞拍", 6: "闯滩", 7: "开坊"},
	{0: "闯滩", 2: "竞拍", 5: "配载", 6: "闯滩", 8: "开坊"},
	{0: "配载", 1: "开坊", 4: "竞拍", 7: "闯滩", 9: "配载"},
	{0: "竞拍", 2: "开坊", 4: "闯滩", 6: "竞拍", 9: "配载"},
	{0: "开坊", 2: "配载", 4: "闯滩", 6: "竞拍", 8: "闯滩"},
	{0: "闯滩", 2: "竞拍", 5: "配载", 6: "开坊", 9: "配载"},
]
# Each pattern is a complete, playable packing. Dots are the two mast feet.
# The paper shows only those feet and two of the painted cargo seals.
const BERTHS := [
	[".0111", "0023.", "22233"],
	["33002", "3.022", "111.2"],
	[".2330", "22300", "2.111"],
	["2233.", "22.30", "11100"],
	["3.001", "33021", "3222."],
	["12000", "1233.", ".2233"],
]
const BARGES := [
	[".2221", "44211", "4433.", "00033"],
	["00222", "0.231", "44331", "443.1"],
	["2000.", "22433", "24413", ".4113"],
	["11.22", "13002", "33042", "3.444"],
	["11422", "14442", ".0332", "00.33"],
	[".3044", "33044", "32011", "222.1"],
]
const COOKERY := {
	"米布": "扎米袋",
	"米茶": "茶泡饭",
	"米盐": "咸粥",
	"米木": "木甑饭",
	"布茶": "茶香包",
	"布盐": "热盐囊",
	"布木": "缝船帆",
	"茶盐": "煮盐茶",
	"茶木": "烘茶",
	"盐木": "熬盐",
}
const CHANNELS := [[1, 1, 2, 0], [3, 5, 0, 0]]
const HEADS := {"配载": "fair_load", "竞拍": "fair_bid", "开坊": "fair_make"}


static func _place(s: Dictionary, at: int) -> int:
	return int(s.step) % 10 if at == -1 else at


static func title(s: Dictionary, at: int = -1) -> String:
	if not s.has("river") or s.step < 0 or s.step >= 80 or s.river.leaf not in range(8):
		return ""
	return TABLES[s.river.leaf].get(_place(s, at), "")


static func hint(s: Dictionary, at: int = -1) -> String:
	match title(s, at):
		"配载":
			return "拼货板赚脚钱，满载加信义"
		"竞拍":
			return "四批货投暗标，中标才付钱"
		"开坊":
			return "公料搭自货，接单赚回礼"
		"闯滩":
			return "两汊翻牌，见好就收"
	return ""


static func started(s: Dictionary, at: int = -1) -> bool:
	return title(s, at) != "" and s.river.fair.has(str(_place(s, at)))


static func done(s: Dictionary, at: int = -1) -> bool:
	return started(s, at) and s.river.fair[str(_place(s, at))].result != ""


static func progress(s: Dictionary) -> Dictionary:
	return s.river.fair.get(str(_place(s, -1)), {})


# Use no global draws. The same station must deal exactly the same tiles,
# bids and shoals when reopening the modal, replaying or restoring a book.
static func _roll(s: Dictionary, tag: String, n: int) -> int:
	var lap: int = s.river.get("net", {}).get("lap", 0)
	if lap > 0:
		return posmod(hash([s.seed, lap, s.step, "turn", tag]), n)
	return posmod(hash([s.seed, s.river.get("extra", 0), s.step, tag]), n)


static func _deal(s: Dictionary, tag: String, cards: Array) -> Array:
	var deck := cards.duplicate()
	for i in range(deck.size() - 1, 0, -1):
		var j := _roll(s, tag + str(i), i + 1)
		var card = deck[i]
		deck[i] = deck[j]
		deck[j] = card
	return deck


static func _turn(v: Vector2i, n: int) -> Vector2i:
	for i in n:
		v = Vector2i(-v.y, v.x)
	return v


static func board(s: Dictionary) -> Dictionary:
	var fleet: Array = BERTHS if s.river.leaf < 3 else BARGES
	var plan: Array = fleet[_roll(s, "hull", fleet.size())].duplicate()
	var n := plan.size() + 1
	var names := _deal(s, "boxes", GOODS)
	var seals := _deal(s, "stamps", range(n)).slice(0, 2)
	var pieces := []
	var masts := []
	if _roll(s, "keel", 2):
		plan.reverse()
	if _roll(s, "prow", 2):
		for j in plan.size():
			plan[j] = plan[j].reverse()
	var grid := "".join(plan)
	for j in grid.length():
		if grid[j] == ".":
			masts.append(j)
	for i in n:
		var points := []
		var center := Vector2.ZERO
		for j in grid.length():
			if grid[j] == str(i):
				var p := Vector2i(j % 5, floori(j / 5.))
				points.append(p)
				center += Vector2(p)
		center /= points.size()
		var pivot: Vector2i = points[0]
		for p in points:
			if center.distance_squared_to(p) < center.distance_squared_to(pivot):
				pivot = p
		var spin := _roll(s, "spin" + str(i), 4)
		var offsets := []
		for p in points:
			offsets.append(_turn(p - pivot, spin))
		var stamp := pivot.x + 5 * pivot.y if i in seals else -1
		pieces.append({"good": names[i], "offsets": offsets, "stamp": stamp})
	return {"height": plan.size(), "pieces": pieces, "masts": masts}


# The brass pin of a tile goes at cell 0..19. Each further 20 is a
# clockwise quarter-turn about the pin. The unplaced sentinel is -1.
static func footprint(b: Dictionary, i: int, code: int) -> Array:
	if code < 0 or code >= 80:
		return []
	var origin := Vector2i(code % 5, floori((code % 20) / 5.))
	var cells := []
	for offset in b.pieces[i].offsets:
		var p := origin + _turn(offset, floori(code / 20.))
		if p.x < 0 or p.x >= 5 or p.y < 0 or p.y >= b.height:
			return []
		cells.append(p.y * 5 + p.x)
	return cells


static func manifest(b: Dictionary, loads: Array) -> Dictionary:
	if loads.size() != b.pieces.size():
		return {}
	var cells := []
	cells.resize(5 * b.height)
	cells.fill(-1)
	for mast in b.masts:
		cells[mast] = -2
	var n := 0
	var stamps := 0
	for i in loads.size():
		if loads[i] == -1:
			continue
		var part := footprint(b, i, loads[i])
		if part.is_empty():
			return {}
		for j in part:
			if cells[j] != -1:
				return {}
			cells[j] = i
		stamps += int(b.pieces[i].stamp in part)
		n += 1
	var full := int(n == loads.size())
	return {"cells": cells, "n": n, "stamps": stamps, "rep": full, "coins": n + stamps + 2 * full}


static func _load(s: Dictionary, loads: Array) -> String:
	var report := manifest(board(s), loads)
	if report.is_empty() or report.n == 0:
		return ""
	s.coins += report.coins
	s.reputation += report.rep
	var extra := "，满载信义+1" if report.rep else ""
	return "配载 · 装了%d板，合印%d处，得%d文%s。" % [report.n, report.stamps, report.coins, extra]


# Sealed bids. Quote exactly the winning interval. The quay's shortage
# is never among the goods on offer, even when the market is sold out.
static func lots(s: Dictionary) -> Array:
	var goods := _deal(s, "lots", GOODS)
	goods.erase(Market.quay(s, s.step % 10)[1])
	var result := []
	var pair := _roll(s, "pair", 4)
	for i in goods.size():
		var qty := 2 if i == pair else 1
		var lo := qty + _roll(s, "low" + str(i), 2)
		result.append({"good": goods[i], "count": qty, "lo": lo, "hi": lo + 2})
	return result


static func threshold(leaf: int) -> int:
	return leaf + 1


static func priority(s: Dictionary) -> bool:
	# Later deliveries can raise reputation. A completed auction must still
	# show the tie-break in force when the seals were broken.
	return progress(s).get("priority", s.reputation >= threshold(s.river.leaf))


static func chance(s: Dictionary, lot: Dictionary, price: int) -> int:
	return clampi(price - lot.lo + int(priority(s)), 0, 3)


static func bid_error(s: Dictionary, sale: Array, bids: Array) -> String:
	if bids.size() != sale.size():
		return "投标单不完整。"
	var slots := 0
	var cost := 0
	for good in GOODS:
		slots += s.cargo[good]
	for i in bids.size():
		var price: int = bids[i]
		if price == 0:
			continue
		if price > sale[i].hi + 1 - int(priority(s)):
			return "这批货不必出这么多，点钱串下调。"
		if price < 0 or chance(s, sale[i], price) == 0:
			return "这份标太低，同行一定会拿走。"
		cost += price
		slots += sale[i].count
	if cost == 0:
		return "点钱串投标，可以同时投几批。"
	if slots > Market.capacity(s):
		return "全中还差%d格舱。撤一标或先去卖货。" % (slots - Market.capacity(s))
	return "全中还差%d文。点价钱改标。" % (cost - s.coins) if cost > s.coins else ""


static func rival(s: Dictionary, lot: Dictionary, i: int) -> int:
	return lot.lo + _roll(s, "bid" + str(i), 3)


static func _bid(s: Dictionary, bids: Array) -> String:
	var sale := lots(s)
	if bid_error(s, sale, bids) != "":
		return ""
	var won := PackedStringArray()
	var cost := 0
	for i in bids.size():
		if bids[i] + int(priority(s)) <= rival(s, sale[i], i):
			continue
		var lot: Dictionary = sale[i]
		won.append("%s%d" % [lot.good, lot.count])
		s.cargo[lot.good] += lot.count
		cost += bids[i]
	s.coins -= cost
	progress(s).won = won.size()
	if cost == 0:
		return "竞拍 · 同行把货都拍走了，原钱退回。"
	return "竞拍 · 拍得%s，共付%d文。" % ["、".join(won), cost]


# A patron supplies three ingredients. Two different orders can start a
# chain. Tips are more ingredients, useful only during this workshop.
static func shop(s: Dictionary) -> Dictionary:
	var pool := _deal(s, "pantry", GOODS)
	var orders := []
	var bonus := _roll(s, "favour", 2)
	for item in [
		[0, 1, 3, 3 + bonus], [2, 3, 4, 4], [1, 2, 4, 4 - bonus], [0, 4, 3, 3], [3, 4, 0, 6]
	]:
		var a: String = pool[item[0]]
		var b: String = pool[item[1]]
		var name: String = COOKERY.get(a + b, COOKERY.get(b + a, ""))
		orders.append({"name": name, "need": [a, b], "tip": pool[item[2]], "pay": item[3]})
	return {"free": pool.slice(0, 3), "cards": _deal(s, "recipes", orders)}


static func cook(s: Dictionary, counter: Dictionary, picks: Array) -> Dictionary:
	if picks.size() > 3:
		return {}
	var pantry: Array = counter.free.duplicate()
	var used := []
	var served := []
	var coins := 0
	for i in picks:
		if i < 0 or i >= counter.cards.size() or i in served:
			return {}
		var card: Dictionary = counter.cards[i]
		for good in card.need:
			if good in pantry:
				pantry.erase(good)
			elif s.cargo[good] > used.count(good):
				used.append(good)
			else:
				return {}
		pantry.append(card.tip)
		served.append(i)
		coins += card.pay
	return {"free": pantry, "used": used, "coins": coins, "rep": int(served.size() == 3)}


static func _make(s: Dictionary, picks: Array) -> String:
	if picks.is_empty():
		return ""
	var report := cook(s, shop(s), picks)
	if report.is_empty():
		return ""
	for good in report.used:
		s.cargo[good] -= 1
	s.coins += report.coins
	s.reputation += report.rep
	var fee := "用自货" + "、".join(report.used) if report.used else "只用公料"
	var perk := "，信义+1" if report.rep else ""
	return "开坊 · %s做%d单，收%d文%s。" % [fee, picks.size(), report.coins, perk]


static func shoals(s: Dictionary) -> Array:
	return _deal(s, "creek", CHANNELS[0]) + _deal(s, "rapids", CHANNELS[1])


static func _card(s: Dictionary, d: Dictionary, id: String) -> String:
	if id == "fair_bank" and d.pot > 0:
		s.coins += d.pot
		d.result = "闯滩 · 见好就收，带回%d文。" % d.pot
		return d.result
	if id in ["fair_rope", "fair_timber"] and not d.guard and not d.repaired:
		if id == "fair_rope" and s.coins >= 3:
			s.coins -= 3
		elif id == "fair_timber" and s.cargo["木"] > 0:
			s.cargo["木"] -= 1
		else:
			return ""
		d.guard = true
		d.repaired = true
		return "闯滩 · %s，能再挡一次险。" % ("花3文换缆" if id == "fair_rope" else "用木1补船")
	if id.length() != 10 or not id.begins_with("fair_flip") or id[-1] not in "01234567":
		return ""
	return _flip(s, d, int(id[-1]))


static func _flip(s: Dictionary, d: Dictionary, i: int) -> String:
	if i in d.seen:
		return ""
	d.seen.append(i)
	var pay: int = shoals(s)[i]
	if pay == 0:
		if d.guard:
			d.guard = false
			return "闯滩 · 护缆断了，保住%d文。再遇险就丢掉脚钱。" % d.pot
		d.result = "闯滩 · 撞上暗礁，漂走了%d文。舱里的货还在。" % d.pot
		d.bust = true
		return d.result
	d.pot += pay
	d.safe += 1
	if d.safe == 5:
		s.coins += d.pot
		s.reputation += 1
		d.result = "闯滩 · 五趟全走通了，收%d文，信义+1。" % d.pot
		return d.result
	return "闯滩 · 赚到%d文脚钱，现在收手能带走%d文。" % [pay, d.pot]


static func claim(name: String, values: Array) -> String:
	return HEADS[name] + "_" + "_".join(values)


static func act(s: Dictionary, id: String) -> String:
	var name := title(s)
	if name == "" or done(s) or id.length() > 32:
		return ""
	if id == "fair_open" and not started(s):
		var d := {"result": "", "values": []}
		if name == "闯滩":
			d.merge({"guard": true, "repaired": false, "pot": 0, "safe": 0, "seen": []})
		s.river.fair[str(s.step % 10)] = d
		return name + " · " + hint(s)
	if not started(s):
		return ""
	var d := progress(s)
	if name == "闯滩":
		return _card(s, d, id)
	return _settle(s, d, name, id)


static func _settle(s: Dictionary, d: Dictionary, name: String, id: String) -> String:
	var head: String = HEADS[name] + "_"
	if not id.begins_with(head):
		return ""
	var values := []
	for part in id.trim_prefix(head).split("_"):
		if part.length() > 2 or str(part.to_int()) != part:
			return ""
		values.append(part.to_int())
	var result := ""
	match name:
		"配载":
			result = _load(s, values)
		"竞拍":
			result = _bid(s, values)
		"开坊":
			result = _make(s, values)
	if result != "":
		if name == "竞拍":
			d.priority = priority(s)
		d.result = result
		d.values = values
	return result
