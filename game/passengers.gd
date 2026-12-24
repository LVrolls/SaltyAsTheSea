extends RefCounted
## Two regulars at either end. A rider sets aside a berth until the
## captain puts them ashore or the route reaches its opposite terminus.
const Market = preload("res://game/canal_market.gd")
const Forecast = preload("res://game/river_forecast.gd")
const Water = preload("res://game/waterways.gd")
const CROSS := [0, 2, 1, 4, 3, 6, 5, 7]
const CHAPTERS = (
	preload("res://game/canal_upper.gd").CHAPTERS + preload("res://game/canal_lower.gd").CHAPTERS
)
const STOPS = Market.STOPS
const RIDERS := [
	{
		"name": "阿泥",
		"key": "kiln",
		"friend": "whistle",
		"leaf": 1,
		"quay": 3,
		"intro": "我捏的泥哨，就差一把火。",
		"again": "给我留个能晒泥哨的座儿。",
		"referral": "乔伯荐你，多给两文。",
		"reunion": "乔伯嫌哨太响，这回捏小点。",
		"terms": "龙窑埠下船付{fee}文，直去白帆港{direct}文。下船前在埠上卖过{good}，信义+1。",
		"button": "帮阿泥卸哨",
		"stop": "阿泥抱着泥哨跳上岸。九娘往窑里添了把柴。",
		"direct": "阿泥把哨子摆上白帆港的瓦墙。「晒也能晒干！」",
	},
	{
		"name": "钟先生",
		"key": "tale",
		"friend": "gong",
		"leaf": 3,
		"quay": 4,
		"intro": "忘带醒木了，借把桨使使？",
		"again": "书接上回。你那把桨呢？",
		"referral": "锣妹荐你，我多给两文。",
		"reunion": "锣妹说上回太短，我添了段。",
		"terms": "得闲楼收{good}，容我试讲。到港付{fee}文，直达{direct}文。最迟第4刻开讲，信义+1。",
		"button": "借桨给他开讲",
		"stop": "钟先生拿桨一拍，楼下的茶碗全跳了起来。",
		"direct": "钟先生在港口摆摊。刚说了个「且听」，潮就退了。",
		"arrival": "钟先生还没下船，得闲楼的听客先到了港口。",
	},
	{
		"name": "锣妹",
		"key": "gong",
		"friend": "tale",
		"leaf": 4,
		"quay": 3,
		"intro": "今儿我演云彩，得挑块白布。",
		"again": "我升了角儿！这回演雷公。",
		"referral": "钟先生荐你，多给两文！",
		"reunion": "钟先生又加戏，锣都敲瘪了！",
		"terms": "娘娘台下船付{fee}文，直回芦灯{direct}文。下船时让我看布样再卖，信义+1。",
		"button": "送锣妹上台",
		"stop": "锣妹翻了个跟头上台，顺脚敲响了开场锣。",
		"direct": "船到芦灯。锣妹举起铜锣，村里的鸡全醒了。",
	},
	{
		"name": "乔伯",
		"key": "whistle",
		"friend": "kiln",
		"leaf": 5,
		"quay": 6,
		"intro": "摆渡喊哑了嗓子，改吹哨。",
		"again": "上回教你的调子还记得吗？",
		"referral": "阿泥托我试哨，多给两文。",
		"reunion": "阿泥捏了只小的。听听，嘿！",
		"terms": "闸边鱼市收{good}，停船试哨后回村付{fee}文，直达{direct}文。空舱试哨，信义+1。",
		"button": "吹哨招渡客",
		"stop": "一声长，两声短。对岸的小船一齐掉头。",
		"direct": "乔伯一路没吹哨。离村半里地，倒先听见了回声。",
		"arrival": "乔伯到村一吹哨，埠头的孩子们齐声学给他听。",
	},
]


static func _used(s: Dictionary) -> int:
	var count := 0
	for n in s.cargo.values():
		count += n
	return count


static func _direct_fare(rider: Dictionary) -> int:
	return 4 if rider.has("arrival") else 3


static func _terms(net: Dictionary, rider: Dictionary, fee: int) -> String:
	var at := {"river": {"net": net, "leaf": rider.leaf}}
	var buyer: String = Market.quay(at, rider.quay)[1]
	return rider.terms.format({"fee": fee, "good": buyer, "direct": _direct_fare(rider)})


static func _quote(net: Dictionary, id: int) -> Dictionary:
	var rider: Dictionary = RIDERS[id]
	var memory: Dictionary = net.memory.get("passengers", {})
	var known := memory.has(rider.key)
	var introduced: bool = memory.get(rider.friend, false)
	var line: String = rider.again if known else rider.intro
	if introduced:
		line = rider.reunion if memory.get(rider.key, false) else rider.referral
	var through := rider.has("arrival")
	var fee := (14 if through else 9) + (2 if introduced else 0)
	var terms := _terms(net, rider, fee)
	return {
		"name": rider.name,
		"leaf": rider.leaf,
		"quay": rider.quay,
		"text": line + terms,
		"greeting": line,
		"terms": terms,
		"through": through,
		"direct": _direct_fare(rider),
		"fee": fee,
	}


# Show incompatible commissions before selling the captain a ticket.
static func room_warning(s: Dictionary, ticket: Dictionary) -> String:
	var net: Dictionary = s.river.net
	var sample := {
		"step": ticket.leaf * 10,
		"seed": s.seed,
		"paid": false,
		"cargo": s.cargo,
		"river": {"net": net, "leaf": ticket.leaf, "clock": 0}
	}
	var room := Market.capacity(s) - 1
	Market.init(sample)
	for o in Market.orders(sample):
		var size := 0
		for count in o.need.values():
			size += count
		if size > room:
			return "「%s」需%d格 · %s" % [o.title, size, "客随船到终点" if ticket.through else "需先送客"]
	return ""


static func offers(s: Dictionary) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	var net: Dictionary = s.get("river", {}).get("net", {})
	if net.is_empty() or s.paid:
		return choices
	var first := 2 if net.reverse else 0
	for id in range(first, first + 2):
		choices.append(_quote(net, id))
	return choices


# At the first lock the two regulars get a second chance to catch a
# working boat. Never reopen the book on another reach of the same trip.
static func taking_fares(s: Dictionary) -> bool:
	var r: Dictionary = s.get("river", {})
	var net: Dictionary = r.get("net", {})
	if net.is_empty() or s.paid or net.guest or net.path.size() != 1 or s.step >= 80:
		return false
	var origin := 7 if net.reverse else 0
	if r.leaf != origin or s.step / 10 != origin or net.path[0] != origin:
		return false
	if net.get("at_start", true):
		return s.step == (79 if net.reverse else 0) and r.clock == 0
	return r.clock > 0 and r.get("market", {}).get("paid", []).size() == 2


static func board(s: Dictionary, i: int) -> String:
	if i not in [0, 1] or not taking_fares(s):
		return ""
	var net: Dictionary = s.river.net
	if _used(s) >= Market.capacity(s):
		return ""
	var id := i + (2 if net.reverse else 0)
	var ticket := _quote(net, id)
	net.guest = {
		"id": id,
		"name": ticket.name,
		"leaf": ticket.leaf,
		"quay": ticket.quay,
		"fee": ticket.fee,
		"visited": false,
	}
	return (
		"%s上船，占一格舱。往「%s」的%s。"
		% [ticket.name, CHAPTERS[ticket.leaf], STOPS[ticket.leaf * 10 + ticket.quay][1]]
	)


# Tips depend on the state at the instant the captain acts. An empty hold
# echoes, a cloth sample stays aboard, and only the market's own bid counts.
static func _extra(s: Dictionary, id: int) -> bool:
	match id:
		0:
			return s.river.get("market", {}).get("sold", {}).get(str(s.step % 10), 0) > 0
		1:
			return s.river.clock <= 4
		2:
			return s.cargo.get("布", 0) > 0
		_:
			return _used(s) == 0


## A captain can still make a call on the current reach. Beyond its gate
## only the other arm of the same fork and the far terminus remain open.
static func can_reach(s: Dictionary, leaf: int) -> bool:
	var net: Dictionary = s.get("river", {}).get("net", {})
	if net.is_empty() or leaf < 0 or leaf >= CROSS.size() or s.step >= 80 or s.paid:
		return false
	var here: int = s.river.leaf
	var end := 0 if net.reverse else 7
	if leaf == here or leaf == end:
		return true
	if here == end or leaf in net.path:
		return false
	return net.path.size() == 1 or (net.path.size() == 2 and CROSS[here] == leaf)


static func _can_call(s: Dictionary, ticket: Dictionary) -> bool:
	if s.river.leaf != ticket.leaf:
		return can_reach(s, ticket.leaf)
	var cost := Water.cost(ticket.leaf, s.step % 10, ticket.quay, s.river.net.reverse)
	return s.river.clock + cost <= Water.BELLS


# This slip only measures a call. Boarding, choosing the landing,
# casting off and helping the guest remain separate actions.
static func _call(s: Dictionary, ticket: Dictionary) -> Dictionary:
	var r: Dictionary = s.river
	var here: int = s.step % 10
	var at: int = ticket.quay
	var leg := Water.cost(r.leaf, here, at, r.net.reverse)
	var arrival: int = r.clock + leg
	var after := arrival + Water.cost(r.leaf, at, 10, r.net.reverse)
	var hint := "第%d刻到 · 靠岸按 P" % arrival
	var bills := Market.orders(s)
	for i in bills.size():
		var bill: Dictionary = bills[i]
		if bill.done or bill.late:
			continue
		var direct := Forecast.order_time(s, i)
		if direct < 0:
			continue
		var via := Forecast.order_time(s, i, at, not RIDERS[ticket.id].has("arrival"))
		if via < 0:
			hint = "先去会误「%s」" % bill.title
		elif via <= direct:
			hint = "与「%s」顺路 · 不多走" % bill.title
		else:
			hint = "先去多走%d刻 · 「%s」赶得上" % [via - direct, bill.title]
		break
	if after > Water.BELLS:
		hint = "再出闸晚%d刻 · 夜航费最多%d文" % [after - Water.BELLS, (after - Water.BELLS) * Water.NIGHT]
	return {"hint": hint, "leg": leg, "arrival": arrival}


static func prompt(s: Dictionary) -> Dictionary:
	var ticket: Dictionary = s.get("river", {}).get("net", {}).get("guest", {})
	if ticket.is_empty() or s.paid:
		return {}
	var rider: Dictionary = RIDERS[ticket.id]
	var ready: bool = s.river.leaf == ticket.leaf and s.step == ticket.leaf * 10 + ticket.quay
	var terms := _terms(s.river.net, rider, ticket.fee)
	var line := "%s · %s" % [CHAPTERS[ticket.leaf], terms]
	var action: String = rider.button
	var fare: int = ticket.fee
	var to := "芦灯渔村" if s.river.net.reverse else "白帆港"
	if ticket.visited:
		line = "%s办完了事，仍占一格舱。到%s付%d文。" % [ticket.name, to, ticket.fee]
		ready = false
		action = ""
	elif not _can_call(s, ticket):
		fare = _direct_fare(rider)
		line = "这趟没办成事。%s跟船到%s，照说好的付%d文。" % [ticket.name, to, fare]
		action = ""
	elif ready:
		line = terms
		if _extra(s, ticket.id):
			line += "现在办，能得信义。"
		elif ticket.id == 1:
			line += "迟了点，船钱照付。"
	return {
		"name": ticket.name,
		"text": line,
		"action": action,
		"call": _call(s, ticket) if action and not ready and s.river.leaf == ticket.leaf else {},
		"ready": ready,
		"fee": fare,
		"through": rider.has("arrival") or action == "",
		"direct": _direct_fare(rider),
		"leaf": ticket.leaf,
		"quay": ticket.quay
	}


# A direct ride leaves an acquaintance. A favour earns a referral on the
# opposite journey. Preserve it on later direct rides, without stacking fees.
static func _pay(s: Dictionary, line: String, helped: bool) -> String:
	var net: Dictionary = s.river.net
	var ticket: Dictionary = net.guest
	var rider: Dictionary = RIDERS[ticket.id]
	var fare: int = ticket.fee if helped else _direct_fare(rider)
	var memory: Dictionary = net.memory.get("passengers", {})
	memory[rider.key] = helped or memory.get(rider.key, false)
	net.memory["passengers"] = memory
	s.coins += fare
	net.guest = {}
	return line + "收%d文。" % fare


static func visit(s: Dictionary) -> String:
	if not prompt(s).get("ready", false):
		return ""
	var ticket: Dictionary = s.river.net.guest
	var rider: Dictionary = RIDERS[ticket.id]
	var extra := _extra(s, ticket.id)
	var line: String = rider.stop
	if rider.has("arrival"):
		ticket.visited = true
		line += "到岸收%d文。" % ticket.fee
	else:
		line = _pay(s, line, true)
	if extra:
		s.reputation += 1
		line += "信义+1"
	return line


# The route controller calls this as it crosses the far gate, while the
# boat may still be rendered at the previous quay.
static func settle(s: Dictionary) -> String:
	var ticket: Dictionary = s.get("river", {}).get("net", {}).get("guest", {})
	if ticket.is_empty() or s.paid or s.river.leaf != (0 if s.river.net.reverse else 7):
		return ""
	var rider: Dictionary = RIDERS[ticket.id]
	return _pay(s, rider.arrival if ticket.visited else rider.direct, ticket.visited)
