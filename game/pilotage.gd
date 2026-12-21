extends RefCounted
## A letter is earned by the navigator. The brass dial models the lamps of a
## local rescue boat. Its notches are never sightings or a position fix.
const Atlas = preload("res://game/atlas.gd")
const Folio = preload("res://game/folio.gd")
const SIGNS = preload("res://game/navigation.gd").SIGNS
const WINDS := ["东", "东南", "南", "西南", "西", "西北", "北", "东北"]
const HOME := 4
const _FIELDS := ["rolls", "bound", "reports", "lights"]

# Opening, local lights, signed turns of an eight-point rose, reply.
const LETTERS := {
	0: ["灰鸦港的末班渡船困在薄冰里。鸦群一落，岸灯全黑了。", ["冰哨", "炭船", "渡口"], [2, -3, 4], "渡船进港了。孩子们拿黑面包喂鸦，今晚一盏灯也没遮住。"],
	1: ["北星港的印工把灯号刻反了。雪橇还在冰上等着接邮件。", ["雪橇", "邮船", "印坊"], [1, 2, -4], "第一袋信上岸了。印工这回先把印版举到了镜子前。"],
	2: ["镜灯港大雾，两条戏船跟着倒影兜圈子。听铃声辨真灯。", ["铃船", "戏台", "镜塔"], [-2, 3, 2], "雾里响起开场锣。今晚演《两条船》，连引水员都有词儿。"],
	3: ["赤帆港办水上婚礼。晚霞、红帆、喜灯，好一片红。", ["花船", "鼓楼", "喜棚"], [-1, -2, 4], "锣鼓靠岸了。新娘说，头一杯喜酒得敬掌灯的人。"],
	5: ["晨潮港的磨坊漏了面粉。岸上一阵白，麦船摸不着码头。", ["风磨", "麦船", "粮仓"], [1, -2, -1], "风磨转起来了。捎来一张热饼，纸包里夹着张图。"],
	6: ["珊瑚港起了横浪，采珠人吹响螺号。接应的灯排散了。", ["珠排", "螺台", "吊桥"], [3, -1, 2], "桥头的螺号一声接一声，最后一名采珠人也上岸了。"],
	7: ["椰林港的树影遮住了药铺。送药的小船还在浅滩打转。", ["椰树", "药船", "凉棚"], [-1, -1, 3], "药送到了。老船医还托我带句话，椰子别连壳煮。"],
	8: ["黑石港满天火星，炉工认不出引路灯。赶紧接他们回家。", ["铁炉", "班船", "石堤"], [-3, 2, 4], "炉工平安上了堤。铁匠送来一枚铜扣，正好扣住图卷。"],
}


static func title(id: int) -> String:
	return Atlas.title(Folio.sheet(id))


static func initial(id: int) -> int:
	var angle := Vector2(Folio.sheet(id)).angle()
	return posmod(roundi(angle / (PI / 4.)), 8)


static func route(id: int) -> Array[int]:
	var result: Array[int] = []
	if LETTERS.has(id):
		var bearing := initial(id)
		for turn in LETTERS[id][2]:
			bearing = posmod(bearing + turn, 8)
			result.append(bearing)
	return result


static func eligible(story, id: int) -> bool:
	return LETTERS.has(id) and id in story.oceans and id not in story.rolls


static func step(story, id: int) -> int:
	return story.lights.get(str(id), 0)


static func light(story, id: int, bearing: int) -> bool:
	if not eligible(story, id):
		return false
	var marks := route(id)
	var count := step(story, id)
	if count >= marks.size() or marks[count] != bearing:
		return false
	story.lights[str(id)] = count + 1
	return true


# A completed landing can be in an earlier voyage. Only use names written by
# shore_case after a real decision, never a sighting or a captain's freehand pin.
static func witness(story, id: int) -> String:
	var region := Folio.sheet(id)
	for place in story.islands:
		var site := Atlas.site(place)
		if not site.is_empty() and Atlas.page(site.at) == region:
			return place
	return ""


static func proof(story, id: int) -> String:
	if not LETTERS.has(id):
		return ""
	if step(story, id) == LETTERS[id][1].size():
		return "灯位笺"
	if id in story.reports and witness(story, id) != "":
		return "测绘稿和岸上口信"
	return ""


static func trade(story, id: int) -> bool:
	if not eligible(story, id):
		return false
	var receipt := proof(story, id)
	if receipt.is_empty():
		return false
	story.rolls.append(id)
	story.note("阿澜收下%s，递来「%s」图卷。" % [receipt, title(id)])
	return true


static func adjacent(id: int, sewn: Array) -> bool:
	if not LETTERS.has(id) or id in sewn:
		return false
	for other in sewn:
		var delta := (Folio.sheet(id) - Folio.sheet(other)).abs()
		if maxi(delta.x, delta.y) == 1:
			return true
	return false


static func _subset(entries, allowed: Array) -> bool:
	if not entries is Array or entries.size() > allowed.size():
		return false
	var seen := {}
	for id in entries:
		if not id is int or id not in allowed or seen.has(id):
			return false
		seen[id] = true
	return true


static func valid(p: Dictionary) -> bool:
	if not _subset(p.oceans, LETTERS.keys()):
		return false
	# Earlier books kept visits and ink, but no paper inventory. Reject partial
	# new records instead of treating a damaged inventory as a legacy save.
	if not _FIELDS.any(func(key): return p.has(key)):
		return true
	if (
		not p.has_all(_FIELDS)
		or not p.has("islands")
		or not p.lights is Dictionary
		or p.lights.size() > p.oceans.size()
		or not _subset(p.reports, p.oceans)
		or not _subset(p.rolls, [HOME] + p.oceans)
		or not _subset(p.bound, p.rolls)
		or p.bound.is_empty()
		or p.rolls.front() != HOME
		or p.bound.front() != HOME
		or not _valid_lights(p)
	):
		return false
	for id in p.rolls:
		if id != HOME and proof(p, id).is_empty():
			return false
	for i in range(1, p.bound.size()):
		if not adjacent(p.bound[i], p.bound.slice(0, i)):
			return false
	return true


static func _valid_lights(p: Dictionary) -> bool:
	for key in p.lights:
		if (
			not key is String
			or key.length() != 1
			or not key.is_valid_int()
			or int(key) not in p.oceans
		):
			return false
		if not p.lights[key] is int or p.lights[key] not in [1, 2, 3]:
			return false
	return true
