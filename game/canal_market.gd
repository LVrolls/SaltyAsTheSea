extends RefCounted
## A market lasts for the whole reach of the canal. The seed fixes the
## published prices and commissions. Only purchases, high bids filled and
## paid orders need entries in the saved book when the boat doubles back.

const GOODS := ["米", "布", "茶", "盐", "木"]
const CAPACITY := 5
const EXTRA_PAY := 20
const COST := [2, 3, 4, 2, 3]

# Each pair lists the lots on the quay (the first is the local specialty)
# and the local shortage. The shortage is never offered for sale. One
# visiting merchant brings a small, seed-dependent lot to each quay too.
const QUAYS := [
	# 咸鱼、酒坛
	[
		["盐盐盐布", "木"],
		["米米米木", "盐"],
		["布布布茶", "盐"],
		["米米米布", "茶"],
		["盐盐木", "米"],
		["茶茶茶木", "米"],
		["木木木盐", "茶"],
		["布布米", "木"],
		["茶茶茶盐", "布"],
		["米米木", "布"],
	],
	# 木排、瓷窑
	[
		["木木木米", "布"],
		["布布木", "盐"],
		["盐盐米", "木"],
		["布布布茶", "木"],
		["米米茶", "布"],
		["木木木盐", "米"],
		["茶茶木", "布"],
		["布布布盐", "茶"],
		["盐盐茶", "木"],
		["木木布", "米"],
	],
	# 帆布、嫁衣
	[
		["布布布木", "茶"],
		["木木米", "布"],
		["茶茶米", "布"],
		["米米茶", "盐"],
		["布布茶", "米"],
		["盐盐盐米", "木"],
		["布布布木", "盐"],
		["木木茶", "布"],
		["盐盐布", "茶"],
		["木木木盐", "布"],
	],
	# 茶山、戏台
	[
		["茶茶茶盐", "木"],
		["布布米", "盐"],
		["盐盐茶", "米"],
		["茶茶茶木", "布"],
		["米米木", "茶"],
		["盐盐茶", "布"],
		["布布布木", "盐"],
		["木木木盐", "茶"],
		["米米布", "茶"],
		["木木米", "布"],
	],
	# 泡水的戏箱、回村的零担
	[
		["布布布米", "木"],
		["茶茶盐", "布"],
		["米米米盐", "茶"],
		["木木茶", "布"],
		["茶茶茶布", "米"],
		["米米木", "茶"],
		["木木布", "盐"],
		["盐盐盐木", "布"],
		["布布布盐", "茶"],
		["木木茶", "米"],
	],
	# 盐场开锅、鱼市开张
	[
		["米米木", "布"],
		["木木布", "盐"],
		["木木木布", "米"],
		["盐盐盐米", "木"],
		["布布米", "盐"],
		["米米米盐", "木"],
		["茶茶茶木", "盐"],
		["米米布", "茶"],
		["盐盐布", "木"],
		["木木茶", "布"],
	],
	# 船队、洋货
	[
		["布布木", "米"],
		["茶茶米", "布"],
		["米米布", "木"],
		["木木木盐", "茶"],
		["茶茶茶布", "米"],
		["盐盐米", "布"],
		["木木米", "茶"],
		["米米米茶", "木"],
		["布布布盐", "木"],
		["盐盐布", "茶"],
	],
	# 卸米起船、末班船
	[
		["木木布", "盐"],
		["布布布米", "木"],
		["米米米木", "布"],
		["盐盐盐茶", "米"],
		["茶茶茶米", "木"],
		["木木木布", "米"],
		["米米木", "盐"],
		["木木茶", "布"],
		["盐盐布", "茶"],
		["茶茶米", "木"],
	],
]

# A single wholesale buyer in each district takes a full batch. The
# remainder only need a small lot. Filling that bid floods the stall
# until the next day, so it can pay to split cargo among nearby buyers.
const WHOLESALE := [
	[1, 4, 7],
	[2, 3, 6],
	[1, 2, 9],
	[4, 7, 8],
	[1, 3, 5, 7],
	[3, 4, 6],
	[2, 6, 7],
	[1, 4, 9],
]

# One pair of open commissions per voyage and reach. Each line is a
# title, landing, last bell (inclusive), complete manifest, cash, trust and
# recommended places to stock up, in sailing order.
# Including trust, worst-case margins on each pair are 34, 36, then 37
# for the six later reaches. With 8 to start, even the most expensive
# recommended supplies leave the crew 300 at the shipyard.
const ORDERS := [
	[
		[
			["腌鱼鲞", 2, 3, {"盐": 2}, 18, 1, [0]],
			["封酒坛", 5, 7, {"米": 2, "布": 1}, 29, 1, [3]],
		],
	],
	[
		[
			["龙窑夜火", 3, 4, {"木": 3}, 30, 0, [0]],
			["排工饭", 9, 10, {"米": 2, "茶": 1}, 28, 2, [4]],
		],
		[
			["锯坊开料", 2, 3, {"木": 2}, 21, 1, [0]],
			["包瓷送礼", 6, 8, {"布": 3, "茶": 1}, 39, 1, [3]],
		],
	],
	[
		[
			["裁大帆", 2, 4, {"布": 2, "木": 1}, 31, 1, [0]],
			["双喜宴", 8, 9, {"米": 1, "茶": 1, "布": 1}, 32, 1, [2, 4]],
		],
		[
			["补蚕帐", 1, 3, {"布": 2}, 21, 1, [0]],
			["搭蓝篷", 9, 10, {"布": 3, "木": 1}, 39, 1, [6]],
		],
	],
	[
		[
			["头泡春茶", 4, 5, {"茶": 2}, 23, 1, [0]],
			["搭戏台", 9, 10, {"布": 2, "木": 1}, 33, 2, [6]],
		],
		[
			["给茶挡雨", 3, 5, {"布": 2}, 21, 1, [1]],
			["散场茶", 8, 9, {"茶": 3, "木": 1}, 44, 0, [3]],
		],
	],
	[
		[
			["赶戏衣", 1, 3, {"布": 2}, 20, 1, [0]],
			["回村零担", 9, 9, {"米": 2, "盐": 1, "木": 2}, 42, 2, [2, 3]],
		],
		[
			["换台布", 3, 4, {"布": 2, "米": 1}, 30, 1, [0]],
			["润嗓茶", 5, 7, {"茶": 3}, 32, 1, [4]],
		],
	],
	[
		[
			["开粥锅", 2, 3, {"米": 2, "木": 1}, 28, 2, [0]],
			["鱼市抢鲜", 6, 7, {"盐": 3}, 27, 0, [3]],
		],
		[
			["添灶火", 3, 5, {"木": 3}, 31, 0, [2]],
			["蟹行封缸", 4, 7, {"盐": 2, "米": 1}, 28, 1, [3]],
		],
	],
	[
		[
			["隔货舱", 2, 3, {"木": 1, "布": 1}, 22, 2, [0]],
			["洋行验茶", 6, 8, {"茶": 3, "布": 1, "木": 1}, 48, 0, [3, 4]],
		],
		[
			["船队认旗", 1, 3, {"布": 2}, 21, 1, [0]],
			["赶做新舵", 7, 8, {"木": 3, "盐": 1}, 38, 1, [3]],
		],
	],
	[
		[
			["船工饭", 5, 6, {"米": 2}, 18, 1, [2]],
			["备远航", 9, 11, {"木": 3, "布": 1}, 39, 2, [5]],
		],
		[
			["接拖缆", 4, 5, {"木": 2, "布": 1}, 30, 2, [0]],
			["末班船", 6, 8, {"盐": 2, "茶": 1}, 30, 1, [3]],
		],
	],
]


static func init(s: Dictionary) -> void:
	s.river.market = {"bought": {}, "sold": {}, "paid": []}


# Ports use 0–9. Separate draws choose the order pair and the bulk buyer.
static func _roll(s: Dictionary, stream: int) -> int:
	return hash([s.seed, s.river.leaf, s.river.get("extra", 0), stream])


static func market(s: Dictionary, at := -1) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if not s.has("river") or s.step >= 80 or s.paid or at < -1 or at > 9:
		return rows
	var here: int = s.step % 10
	if at == -1:
		at = here
	var quay: Array = QUAYS[s.river.leaf][at]
	var goods: String = quay[0]
	var wanted: String = quay[1]
	var roll := _roll(s, at)
	var visiting := GOODS.duplicate()
	visiting.erase(goods[0])
	visiting.erase(wanted)
	var extra: String = visiting[roll % visiting.size()]
	var buyers: Array = WHOLESALE[s.river.leaf]
	var bulk: bool = at == buyers[_roll(s, -2) % buyers.size()]
	var room := CAPACITY
	for good in GOODS:
		room -= s.cargo[good]
	for i in GOODS.size():
		var good: String = GOODS[i]
		var low := good == goods[0]
		var demand := 0
		var brought := int(good == extra)
		var bought: int = s.river.market.bought.get(str(at) + good, 0)
		var stock := goods.count(good) + brought - bought
		var swing := roll >> (3 + i * 5)
		var buy: int = COST[i] + (swing % 2)
		var sell := buy - 1
		if good == wanted:
			var quota := 3 if bulk else (2 if roll % 3 == 0 else 1)
			demand = quota - s.river.market.sold.get(str(at), 0)
			sell = COST[i]
			if demand:
				sell += (8 if bulk else 4) + swing % 3
			buy = sell + 2
		elif not low:
			sell = COST[i] + ((swing >> 1) % 3)
			buy = sell + 2 - brought
		elif s.step < 10 and at == 0:
			buy = 2
			sell = 1
		var row := {
			"good": good,
			"count": s.cargo[good],
			"stock": stock,
			"buy": buy,
			"sell": sell,
			"low": low,
			"high": demand > 0,
			"demand": demand,
			"base_sell": COST[i] if demand else sell,
			"can_buy": here == at and stock > 0 and room > 0 and s.coins >= buy,
			"can_sell": here == at and s.cargo[good] > 0,
		}
		rows.append(row)
	return rows


static func orders(s: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not s.has("river") or s.step >= 80 or s.paid:
		return result
	var selection: Array = ORDERS[s.river.leaf]
	var pair: Array = selection[_roll(s, -1) % selection.size()]
	for i in pair.size():
		var offer: Array = pair[i]
		var done: bool = i in s.river.market.paid
		var missing := {}
		var gaps := PackedStringArray()
		for good: String in offer[3]:
			var shortfall: int = offer[3][good] - s.cargo[good]
			if not done and shortfall > 0:
				missing[good] = shortfall
				gaps.append("%s%d" % [good, shortfall])
		var late: bool = not done and s.river.clock > offer[2]
		var reason := ""
		if done:
			reason = "已交货"
		elif late:
			reason = "已过期"
		elif missing:
			reason = "还缺" + " ".join(gaps)
		elif s.step % 10 != offer[1]:
			reason = "还没到埠"
		var bill := {
			"title": offer[0],
			"to": offer[1],
			"time": offer[2],
			"need": offer[3].duplicate(),
			"pay": offer[4] + (EXTRA_PAY if s.river.get("extra", 0) > 0 else 0),
			"rep": offer[5],
			"sources": offer[6].duplicate(),
			"done": done,
			"late": late,
			"available": reason.is_empty(),
			"reason": reason,
			"missing": missing,
		}
		result.append(bill)
	return result


static func _fulfil(s: Dictionary, i: int) -> String:
	var order := orders(s)[i]
	if not order.available:
		return ""
	for good: String in order.need:
		s.cargo[good] -= order.need[good]
	s.coins += order.pay
	s.reputation += order.rep
	s.river.market.paid.append(i)
	var credit := "，信义 +%d" % order.rep if order.rep else ""
	return "%s交齐，收%d文%s。" % [order.title, order.pay, credit]


static func _buy(s: Dictionary, item: Dictionary) -> String:
	if not item.can_buy:
		return ""
	var lot := str(s.step % 10) + String(item.good)
	var bought: Dictionary = s.river.market.bought
	bought[lot] = bought.get(lot, 0) + 1
	s.coins -= item.buy
	s.cargo[item.good] += 1
	return "买进%s一件，花了%d文。" % [item.good, item.buy]


static func _sell(s: Dictionary, item: Dictionary) -> String:
	if not item.can_sell:
		return ""
	s.coins += item.sell
	s.cargo[item.good] -= 1
	if item.high:
		var port := str(s.step % 10)
		var sold: Dictionary = s.river.market.sold
		sold[port] = sold.get(port, 0) + 1
	var note := "余货改收%d文。" % item.base_sell if item.demand == 1 else ""
	return "卖出%s一件，收了%d文。%s" % [item.good, item.sell, note]


static func act(s: Dictionary, id: String) -> String:
	if not s.has("river") or s.step >= 80 or s.paid:
		return ""
	match id:
		"fulfil0", "fulfil1":
			return _fulfil(s, int(id[-1]))
		"buy0", "buy1", "buy2", "buy3", "buy4":
			return _buy(s, market(s)[int(id[-1])])
		"sell0", "sell1", "sell2", "sell3", "sell4":
			return _sell(s, market(s)[int(id[-1])])
	return ""
