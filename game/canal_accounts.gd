extends RefCounted
## Skiff accounts used by the live chart and legacy receipt replay. Quoting a
## purchase must give the same silver as the resulting signed ship contract.
const Routes = preload("res://game/river_routes.gd")
const Market = preload("res://game/canal_market.gd")
const LEGS := 80
const PRICE := 300
const CAPACITY := 5
const GOODS := ["米", "布", "茶", "盐", "木"]
const SALVAGE := 2
const SURETY := 2
const SILVER := 70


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
	return "货舱 %d/%d · %s" % [used(s), Market.capacity(s), " ".join(list) if list else "空舱"]


func capital(s: Dictionary) -> int:
	if s.paid:
		return s.coins
	var stamps: Array = s.get("river", {}).get("net", {}).get("seals", [])
	return (
		s.coins + used(s) * SALVAGE + maxi(0, s.reputation) * SURETY + stamps.size() * Routes.VALUE
	)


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
	if s.get("river", {}).has("net"):
		timely = int(s.river.net.seals.size() >= 4)
	return mini(3, timely + _silver(surplus))
