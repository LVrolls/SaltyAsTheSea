extends RefCounted
## Only the next missing step is printed on the brass plate. The choice to
## unload always belongs to the captain, even at the end of the food supply.


static func next(g) -> String:
	if not g.nav.port.is_empty():
		return _port(g)
	if g.story.pending:
		return "红叉是目标 · 点图摆船" if g.tool == 7 else "切回摆船，再点海图"
	if g.chart.route.is_empty():
		if g.tool == 1:
			return "从船棋出发，拖画航线"
		if g.tool != 0:
			return "切回定向，在圈内选目标"
		return "点虚线圈内，选下个目标"
	return _hand(g)


static func _port(g) -> String:
	var v = g.v
	var payout := "卸货 +%d 银" % v.loot if v.loot > 0 else "空舱靠港"
	if v.food == 0:
		return "补给用尽 · " + payout
	if g.story.pending:
		return payout + " · 先摆船可续航" if g.tool == 7 else "切回摆船，或靠港卸货"
	if g.chart.route.is_empty():
		return payout + " · 先选目标"
	return payout + (" · 先出牌" if v.ap == 2 else " · 或续航")


static func _hand(g) -> String:
	var v = g.v
	if g.can_coast():
		return "出牌，或弃牌快航"
	if v.ap == 2:
		if v.event_key == "start":
			return "按 3「捞起浮箱」"
		return "先打出一张耗行动点的牌"
	if v.food == 1:
		return "仅剩一份补给，尽快靠港"
	if v.ap == 0:
		return "向%s航行 · 不耗行动点" % g.planned_heading()
	return "向%s %.1f 海里 · 补给 −1" % [g.planned_heading(), g.remaining()]


static func card_reason(v, index: int) -> String:
	if v.phase != "sailing" or index < 0 or index >= v.cards.size():
		return ""
	var c: Dictionary = v.cards[index]
	if v.food == 0:
		return "补给已尽，靠港卸货"
	if c.used:
		if c.cooldown > 0:
			return "%s还需等 %d 回合" % [c.title, c.cooldown]
		return "这张牌已经用过了"
	if c.cost > v.ap:
		return "要 %d 行动，只剩 %d" % [c.cost, v.ap]
	return (
		{
			"supply": "补给已满，留到赶路时用",
			"journal": "本回合没有可用的判定牌",
		}
		. get(c.key, "这张牌暂时不能用")
	)
