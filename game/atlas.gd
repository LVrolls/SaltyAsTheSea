extends RefCounted
## Global chart space, in nautical miles. Only a chart's printed edition uses
## public_sites(). The unabridged gazetteer is for simulation and sight checks.

const SIZE := Vector2(15, 8)
const EXTENT := SIZE * 1.5
const _H := 0.866025403784
const _TITLES := [
	["霜鸦海", "北星海", "镜雾海"],
	["落日海", "白帆海", "朝风海"],
	["珊瑚海", "暖潮海", "烬火海"],
]
const _PRINTED: Array[Dictionary] = [
	{"name": "白帆港", "at": Vector2.ZERO, "type": "port"},
	{"name": "灯塔港", "at": Vector2(6, 0), "type": "port"},
	{"name": "拾贝滩", "at": Vector2(3, 0), "type": "fish"},
	{"name": "沉钟礁", "at": Vector2(-2, -2 * _H), "type": "ruin"},
	{"name": "琥珀岛", "at": Vector2(1.5, 3 * _H), "type": "ruin"},
	{"name": "鲸骨岬", "at": Vector2(4.5, -3 * _H), "type": "beast"},
	{"name": "红树湾", "at": Vector2(6.5, 2 * _H), "type": "fish"},
	{"name": "灰鸦港", "at": Vector2(-8.5, -5), "type": "port"},
	{"name": "浮冰岬", "at": Vector2(-15, -8.5), "type": "beast"},
	{"name": "北星港", "at": Vector2(0, -5), "type": "port"},
	{"name": "雪鲸湾", "at": Vector2(4, -9), "type": "fish"},
	{"name": "镜灯港", "at": Vector2(8.5, -5), "type": "port"},
	{"name": "雾墙岛", "at": Vector2(14, -7), "type": "ruin"},
	{"name": "赤帆港", "at": Vector2(-8.5, 0), "type": "port"},
	{"name": "斜阳湾", "at": Vector2(-15, 2), "type": "fish"},
	{"name": "晨潮港", "at": Vector2(8.5, 0), "type": "port"},
	{"name": "风琴礁", "at": Vector2(14, -2), "type": "ruin"},
	{"name": "珊瑚港", "at": Vector2(-8.5, 5), "type": "port"},
	{"name": "赤砂滩", "at": Vector2(-14, 7), "type": "fish"},
	{"name": "椰林港", "at": Vector2(0, 5), "type": "port"},
	{"name": "金叶岛", "at": Vector2(-4, 9), "type": "fish"},
	{"name": "黑石港", "at": Vector2(8.5, 5), "type": "port"},
	{"name": "烟脊岬", "at": Vector2(15, 8.5), "type": "beast"},
]
const _UNMARKED: Array[Dictionary] = [
	{"name": "青螺洲", "at": Vector2(-5, 2), "type": "fish"},
	{"name": "漏沙礁", "at": Vector2(-5, -2.5), "type": "ruin"},
	{"name": "铁钟岛", "at": Vector2(-19, -6), "type": "ruin"},
	{"name": "极夜礁", "at": Vector2(-4.5, -7), "type": "beast"},
	{"name": "银鳐湾", "at": Vector2(19, -10), "type": "fish"},
	{"name": "锈锚礁", "at": Vector2(-19, -1.5), "type": "ruin"},
	{"name": "蓝鳍岛", "at": Vector2(19, 2), "type": "fish"},
	{"name": "泪珠礁", "at": Vector2(-19, 10), "type": "beast"},
	{"name": "龟背礁", "at": Vector2(4, 8), "type": "ruin"},
	{"name": "熔金岛", "at": Vector2(19, 6), "type": "ruin"},
]


static func inside(p: Vector2) -> bool:
	return p.is_finite() and absf(p.x) <= EXTENT.x and absf(p.y) <= EXTENT.y


static func page(p: Vector2) -> Vector2i:
	# Each shared edge belongs to its east or south neighbour. The very last
	# edge remains on the chart, so +22.5 and +12 are selectable.
	return Vector2i(
		clampi(floori((p.x + 7.5) / 15.0), -1, 1),
		clampi(floori((p.y + 4.0) / 8.0), -1, 1)
	)


static func center(id: Vector2i) -> Vector2:
	return Vector2(id) * SIZE


static func title(id: Vector2i) -> String:
	if absi(id.x) > 1 or absi(id.y) > 1:
		return "海图之外"
	return _TITLES[id.y + 1][id.x + 1]


static func danger(id: Vector2i) -> float:
	if id == Vector2i.ZERO:
		return 0.0
	return 1.5 if id.x != 0 and id.y != 0 else 1.0


static func public_sites(id: Vector2i) -> Array[Dictionary]:
	var visible: Array[Dictionary] = []
	for site in _PRINTED:
		if page(site.at) == id:
			visible.append(site.duplicate())
	return visible


static func sites() -> Array[Dictionary]:
	var all := _PRINTED.duplicate(true)
	all.append_array(_UNMARKED.duplicate(true))
	return all
