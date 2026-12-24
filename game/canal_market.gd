extends RefCounted
## A market lasts for the whole reach of the canal. The seed fixes the
## published prices and commissions. Only purchases, high bids filled and
## paid orders need entries in the saved book when the boat doubles back.

const STOPS := (
	preload("res://game/canal_upper.gd").STOPS + preload("res://game/canal_lower.gd").STOPS
)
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

# When the old fifth-day service comes back upriver, different merchants
# are still on the wharf. Entries use the same local indices as QUAYS.
# A return boat starts on the right (9) and exits just beyond 0.
const UPSTREAM := [
	# 空坛埠 → 闸下埠
	[
		["布布盐", "米"],
		["茶茶木", "盐"],
		["木木木米", "盐"],
		["米米米布", "茶"],
		["布布茶", "米"],
		["茶茶米", "木"],
		["盐盐盐茶", "布"],
		["米米米盐", "木"],
		["布布布盐", "木"],
		["木木木布", "米"],
	],
	# 圆桌洲 → 斜柳滩
	[
		["盐盐布", "米"],
		["木木茶", "盐"],
		["茶茶米", "木"],
		["布布茶", "木"],
		["米米米木", "茶"],
		["盐盐盐布", "米"],
		["茶茶茶木", "盐"],
		["木木木茶", "布"],
		["米米米木", "布"],
		["布布布米", "盐"],
	],
	# 蓝篷口 → 栀子埠
	[
		["茶茶盐", "木"],
		["米米茶", "木"],
		["盐盐茶", "布"],
		["茶茶茶布", "米"],
		["布布布盐", "茶"],
		["木木木米", "盐"],
		["茶茶茶布", "米"],
		["木木木米", "布"],
		["盐盐盐米", "茶"],
		["布布布木", "米"],
	],
	# 听戏桥 → 头锅岭
	[
		["茶茶布", "木"],
		["木木木米", "盐"],
		["茶茶盐", "米"],
		["布布茶", "木"],
		["米米米盐", "茶"],
		["茶茶茶木", "布"],
		["盐盐盐木", "米"],
		["木木木米", "布"],
		["布布布茶", "木"],
		["米米米盐", "茶"],
	],
	# 分盐口 → 铜锣滩
	[
		["茶茶米", "木"],
		["米米木", "布"],
		["布布布盐", "米"],
		["木木茶", "布"],
		["茶茶茶盐", "布"],
		["米米米盐", "茶"],
		["布布布茶", "木"],
		["米米米木", "盐"],
		["木木木布", "米"],
		["盐盐盐布", "茶"],
	],
	# 两家亭 → 淋卤棚
	[
		["木木布", "米"],
		["布布茶", "木"],
		["茶茶茶布", "盐"],
		["盐盐盐米", "木"],
		["木木木茶", "布"],
		["米米米盐", "木"],
		["茶茶茶木", "盐"],
		["茶茶茶布", "米"],
		["布布布米", "木"],
		["木木木布", "盐"],
	],
	# 避潮亭 → 百船埠
	[
		["木木茶", "米"],
		["盐盐米", "布"],
		["米米米布", "木"],
		["木木木米", "茶"],
		["茶茶茶木", "米"],
		["盐盐盐米", "布"],
		["茶茶茶木", "米"],
		["布布布茶", "木"],
		["木木木米", "盐"],
		["米米米布", "木"],
	],
	# 白帆港 → 燕子沙
	[
		["盐盐米", "木"],
		["布布米", "茶"],
		["米米米盐", "布"],
		["茶茶木", "盐"],
		["布布米", "木"],
		["木木木布", "米"],
		["盐盐盐布", "茶"],
		["茶茶茶米", "布"],
		["米米米木", "茶"],
		["布布布盐", "米"],
	],
]
# Each buyer differs from both adjacent downstream trips, even where
# the morning and evening traders both want the same goods.
const UPSTREAM_BUYERS := [
	[7, 1, 4],
	[5, 2, 7],
	[0, 5, 7],
	[0, 2, 5],
	[7, 2, 3, 6],
	[5, 0, 4],
	[1, 3, 4],
	[0, 1, 7],
]

# The right bank sends repairs, provisions and stage gear back to the
# people who supplied the downstream skiffs. Either pair fits five slots.
const RETURN_ORDERS := [
	[
		[
			["换牛杠", 7, 3, {"木": 1, "布": 1}, 21, 1, [9]],
			["小满夜饭", 4, 8, {"米": 2, "盐": 1}, 33, 1, [7]],
		],
		[
			["缝棚顶", 6, 4, {"布": 2}, 22, 1, [8]],
			["葛嫂摆席", 1, 8, {"盐": 1, "米": 1, "茶": 1}, 36, 1, [6, 3]],
		],
	],
	[
		[
			["垫瓷筐", 7, 3, {"布": 2}, 23, 0, [9]],
			["修水轮", 2, 7, {"木": 3, "布": 1}, 41, 1, [7, 5]],
		],
		[
			["闸丁饭", 5, 4, {"米": 2}, 20, 1, [8]],
			["桥下开席", 1, 9, {"盐": 1, "茶": 1, "布": 1}, 37, 1, [5, 6]],
		],
	],
	[
		[
			["试新花", 7, 3, {"布": 1, "木": 1}, 20, 1, [9]],
			["搭蚕架", 1, 7, {"木": 3, "布": 1}, 41, 1, [7, 3]],
		],
		[
			["染布固色", 5, 4, {"盐": 2}, 22, 1, [8]],
			["布庄扩铺", 0, 10, {"木": 2, "米": 1, "布": 2}, 43, 1, [5, 4]],
		],
	],
	[
		[
			["桃姐午饭", 2, 5, {"米": 2, "盐": 1}, 21, 1, [9]],
			["常九起灶", 0, 10, {"木": 3, "米": 1}, 39, 1, [1]],
		],
		[
			["补戏箱", 5, 5, {"布": 2}, 21, 1, [8]],
			["搭凉棚", 3, 9, {"木": 1, "米": 1, "茶": 1}, 39, 1, [5, 7]],
		],
	],
	[
		[
			["包蛤蜊", 7, 3, {"盐": 1, "布": 1}, 21, 1, [9]],
			["糕婆开甑", 2, 8, {"米": 2, "木": 1, "茶": 1}, 39, 1, [7, 4]],
		],
		[
			["修算盘", 6, 4, {"木": 2}, 22, 1, [8]],
			["娘娘上妆", 3, 8, {"布": 1, "茶": 1, "米": 1}, 37, 1, [6, 5]],
		],
	],
	[
		[
			["换闸板", 5, 3, {"木": 2}, 23, 1, [9]],
			["灶工送饭", 0, 8, {"米": 3, "茶": 1, "布": 1}, 43, 1, [5, 7]],
		],
		[
			["扎蟹篓", 4, 5, {"布": 2}, 22, 1, [8]],
			["新车轴", 1, 8, {"木": 2, "茶": 1}, 37, 1, [4]],
		],
	],
	[
		[
			["采茶饭", 4, 4, {"米": 1, "布": 1}, 20, 1, [9]],
			["阿孟配舱", 3, 9, {"茶": 2, "木": 1, "米": 1}, 42, 1, [4, 2]],
		],
		[
			["燕尾补舵", 7, 4, {"木": 2}, 21, 1, [8]],
			["翻新旧帆", 1, 9, {"布": 2, "木": 1}, 36, 1, [7, 3]],
		],
	],
	[
		[
			["包红账", 7, 3, {"布": 2}, 22, 1, [9]],
			["塔下值夜", 1, 9, {"茶": 1, "米": 1, "木": 1}, 37, 1, [7, 5]],
		],
		[
			["船棚加餐", 5, 6, {"米": 2}, 20, 1, [8]],
			["铺拖板", 0, 9, {"木": 3, "布": 1}, 40, 1, [5]],
		],
	],
]

# On repeat visits the introductory salt commission has been settled.
const REOPENED := [
	[
		["小满开灶", 4, 4, {"米": 2}, 20, 1, [3]],
		["换闸木", 7, 9, {"木": 3, "盐": 1}, 39, 1, [6]],
	],
	[
		["扛新篙", 7, 6, {"木": 2}, 22, 1, [6]],
		["护坛口", 9, 9, {"布": 2, "米": 1}, 34, 1, [7]],
	],
]


# A passenger has a place on board until disembarking. The unmodified
# five-place hold still applies to every earlier receipt book.
static func capacity(s: Dictionary) -> int:
	var net: Dictionary = s.get("river", {}).get("net", {})
	return CAPACITY + int(net.get("rig", 0) == 1) - (1 if net.get("guest", "") else 0)


static func init(s: Dictionary) -> void:
	s.river.market = {"bought": {}, "sold": {}, "paid": []}


# Ports use 0–9. Separate draws choose the order pair and the bulk buyer.
static func _roll(s: Dictionary, stream: int) -> int:
	var net: Dictionary = s.river.get("net", {})
	if net and (net.reverse or net.lap > 0):
		return hash([s.seed, s.river.leaf, net.reverse, net.lap, stream])
	return hash([s.seed, s.river.leaf, s.river.get("extra", 0), stream])


# Read the same board as the shop. A future reach has a fresh ledger,
# but advertising the current one must honour bids already filled.
static func outlook(s: Dictionary, leaf := -1, reverse := false, lap := -1) -> String:
	if not s.has("river") or not s.river.has("net") or leaf < -1 or leaf >= QUAYS.size():
		return ""
	var board := s
	var net: Dictionary = s.river.net
	var day: int = net.lap if lap < 0 else lap
	if leaf == -1:
		if s.step >= 80:
			return ""
		leaf = s.river.leaf
	elif s.step >= 80 or leaf != s.river.leaf or reverse != net.reverse or day != net.lap:
		board = {
			"seed": s.seed,
			"step": leaf * 10 + (9 if reverse else 0),
			"paid": false,
			"coins": 0,
			"cargo": {"米": 0, "布": 0, "茶": 0, "盐": 0, "木": 0},
			"river": {"leaf": leaf, "net": {"lap": day, "reverse": reverse}},
		}
		init(board)
	var port := _buyer(board)
	var place: String = STOPS[leaf * 10 + port][1]
	for q in market(board, port):
		if q.high:
			return "%s收%s%d件·每件%d文" % [place, q.good, q.demand, q.sell]
	return "%s已收足" % place


# Successive visits in the same direction are two legs apart. Rotate
# the customers, independently of the seeded prices, so a popular run
# has a new pair of bills and a different wholesale buyer next time.
static func _rotation(s: Dictionary, stream: int, count: int) -> int:
	var net: Dictionary = s.river.get("net", {})
	if not net or (not net.reverse and net.lap == 0):
		return _roll(s, stream) % count
	var first := hash([s.seed, s.river.leaf, 0, stream])
	return (first + floori(net.lap / 2.0)) % count


static func _buyer(s: Dictionary) -> int:
	var reverse: bool = s.river.has("net") and s.river.net.reverse
	var buyers: Array = (UPSTREAM_BUYERS if reverse else WHOLESALE)[s.river.leaf]
	return buyers[_rotation(s, -2, buyers.size())]


# The auctioneer excludes the same scarce good as the shop, even
# after the last high bid has already been filled on this visit.
static func quay(s: Dictionary, at: int) -> Array:
	var reverse: bool = s.river.has("net") and s.river.net.reverse
	return (UPSTREAM if reverse else QUAYS)[s.river.leaf][at]


static func market(s: Dictionary, at := -1) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if not s.has("river") or s.step >= 80 or s.paid or at < -1 or at > 9:
		return rows
	var here: int = s.step % 10
	if at == -1:
		at = here
	var net: Dictionary = s.river.get("net", {})
	var reverse: bool = not net.is_empty() and net.reverse
	var stall := quay(s, at)
	var goods: String = stall[0]
	var wanted: String = stall[1]
	var roll := _roll(s, at)
	var visiting := GOODS.duplicate()
	visiting.erase(goods[0])
	visiting.erase(wanted)
	var extra: String = visiting[roll % visiting.size()]
	var bulk := at == _buyer(s)
	var room := capacity(s)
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
		elif reverse and at == 9 and good == goods[-1]:
			# The small lot on the returning raft is sold at cost. Even
			# mixed first commissions can be funded with only eight wen.
			buy = COST[i]
			sell = buy - 1
		elif not low:
			sell = COST[i] + ((swing >> 1) % 3)
			buy = sell + 2 - brought
		elif s.step < 10 and at == 0 and (not net or (net.lap == 0 and not reverse)):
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
	if s.river.has("net"):
		if s.river.net.reverse:
			selection = RETURN_ORDERS[s.river.leaf]
		elif s.river.leaf == 0 and s.river.net.lap > 0:
			selection = REOPENED
	var pair: Array = selection[_rotation(s, -1, selection.size())]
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


# The manifest is a convenience for the exact same posted prices and stock.
# Distant suppliers can recommend a quay, but cannot debit the player.
static func bundle(s: Dictionary, order: Dictionary, at := -1) -> Dictionary:
	if order.done or order.late or order.missing.is_empty():
		return {}
	var items: Array[int] = []
	var captions := PackedStringArray()
	var price := 0
	var quotes := market(s, at)
	for i in quotes.size():
		var row: Dictionary = quotes[i]
		var n := mini(order.missing.get(row.good, 0), row.stock)
		if n > 0:
			for unit in n:
				items.append(i)
			captions.append("%s%d" % [row.good, n])
			price += row.buy * n
	if not items:
		return {}
	return {"cost": price, "items": items, "label": " ".join(captions)}
