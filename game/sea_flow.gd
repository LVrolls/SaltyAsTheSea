extends RefCounted
## Only the next missing step is printed on the brass plate. The choice to
## unload always belongs to the captain, even at the end of the food supply.


static func next(g) -> String:
	if not g.nav.port.is_empty():
		return _port(g)
	if g.story.pending:
		if g.tool != 7:
			return "切回摆船，再点海图"
		if g.chart.last_target.is_finite() and not g.chart.contains(g.chart.last_target):
			return "按空格找回上段目标"
		if g.desk.focused or _opening(g):
			return "点估计船位，再点下个目标"
		return "红叉是旧目标 · 点图摆船"
	if g.chart.route.is_empty():
		if g.tool == 1:
			return "从船棋出发，拖画航线"
		if g.tool != 0:
			return "切回定向，在圈内选目标"
		return "点虚线圈内，选下个目标"
	return _hand(g)


static func _opening(g) -> bool:
	return g.v.phase == "sailing" and g.v.runs == 1 and g.v.turn <= 4 and g.v.food > 0


## This key describes the player's drawing. It never consults the navigator.
static func chart_key(g) -> String:
	if not _opening(g):
		return ""
	if g.story.pending and g.tool == 7 and g.chart.contains(g.chart.last_target):
		return "上段目标  ·  看水流和岸影，点图摆船"
	if g.tool != 0:
		return ""
	if g.chart.route.is_empty():
		return "以船棋为起点  ·  点圈内定向" if g.chart.contains(g.chart.marker) else ""
	if not g.chart.contains(g.chart.route[-1]):
		return ""
	return "本段目标  ·  向%s %s 海里  ·  点圈内改线" % [g.planned_heading(), String.num(g.remaining(), 2)]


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
		return "出牌后按空格，或弃牌快航"
	if v.ap == 2:
		return "花行动点出牌后，空格航行"
	if v.food == 1:
		return "仅剩一份补给，尽快靠港"
	if v.ap == 0 or v.event_key == "start":
		return "向%s航行 · 不耗行动点" % g.planned_heading()
	return "向%s %s 海里 · 补给 −1" % [g.planned_heading(), String.num(g.remaining(), 2)]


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
