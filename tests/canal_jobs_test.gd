extends SceneTree
## godot --headless --path . --script res://tests/canal_jobs_test.gd
const Canal = preload("res://game/canal.gd")
const Jobs = preload("res://game/canal_jobs.gd")
const Sheet = preload("res://game/canal_sheet.gd")
# Use literal place names here so a change in the drawn route or its captions
# cannot quietly move the answer to an unrelated wharf.
const ANSWERS := {
	1: "鱼鲞街",
	4: "四尺到五尺之间",
	11: "一前一后牵",
	14: "三声闸到听瓷巷",
	21: "剪风坞",
	24: "报得太深",
	28: "北边",
	31: "收缆一次",
	34: "正在退",
	41: "隔河茶楼",
	44: "黑泥、细沙、碎石",
	51: "咸粥摊",
	54: "西汊",
	58: "搁右舷",
	61: "朝北偏西",
	64: "飞递闸",
	68: "燕尾坞",
	71: "西南",
	74: "塔往左，标往上",
}
var rules := Canal.new()
var sheet := Sheet.new()
var checks := 0
var failures := 0


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _expected(s: Dictionary) -> String:
	var answer: String = ANSWERS.get(s.step, "")
	match s.step:
		8:
			answer = "%d 格" % (Canal.CAPACITY - rules.used(s) - 1)
		18:
			var quote := rules.market(s)[Canal.GOODS.find(rules.pilot_good(s))]
			answer = "两处一样"
			if quote.sell > quote.next:
				answer = "在穿针口卖"
			elif quote.sell < quote.next:
				answer = "到圆桌洲卖"
		38:
			var received := s.duplicate(true)
			rules.pilot(received, "fish")
			answer = "%d 文" % rules.capital(received)
		48:
			# Try actual purchases, with cash deliberately removed as a constraint.
			var loaded := s.duplicate(true)
			loaded.coins = 1000
			rules.pilot(loaded, "fish")
			var count := 0
			while count < 3 and rules.trade(loaded, "米", 1) != "":
				count += 1
			answer = "%d 件" % count
		78:
			var paid := s.duplicate(true)
			rules.pilot(paid, "fish")
			paid.step = Canal.LEGS
			if rules.ready(paid):
				rules.choose(paid, 0)
			answer = "%d 枚" % rules.bonus(paid)
	return answer


func _trial(s: Dictionary) -> String:
	var start := s.duplicate(true)
	var puzzle := Jobs.build(rules, s, sheet)
	var where := "step %d / seed %d" % [s.step, s.seed]
	_check(not puzzle.is_empty(), "job available " + where)
	if puzzle.is_empty():
		return ""
	_check(s == start and Jobs.build(rules, s, sheet) == puzzle, "read-only, stable " + where)
	_check(puzzle.job == rules.pilot_action(s), "local job " + where)
	var expected := _expected(s)
	_check(puzzle.answer == expected, "correct answer " + where)
	var labels: Array = puzzle.labels
	_check(labels.size() == 3 and labels.count(expected) == 1, "unique solution " + where)
	for label: String in labels:
		_check(
			label.length() in range(1, 12) and labels.count(label) == 1, "distinct labels " + where
		)
	var index := posmod(hash([s.seed, s.step]), 3)
	_check(labels[index] == expected, "rotated answer " + where)
	_check(puzzle.title.length() in range(1, 14), "short title " + where)
	_check(puzzle.text.length() in range(1, 83), "short prompt " + where)
	_check(puzzle.tip.length() in range(1, 36), "retry hint " + where)
	var titles := {
		"tow": "牵缆  ·  %d 文" % rules.pilot_amount(s, "tow"),
		"sound": "试水  ·  信义 +%d" % rules.pilot_amount(s, "sound"),
		"fish": "捞货  ·  " + rules.pilot_good(s) + "一件",
	}
	_check(puzzle.title == titles[puzzle.job], "reward as posted " + where)
	_check(rules.pilot(s, puzzle.job) != "", "actual reward " + where)
	_check(Jobs.build(rules, s, sheet).is_empty(), "one job only " + where)
	return puzzle.text


func _variants() -> void:
	var unique := {}
	var quotes := {}
	for i in Canal.LEGS:
		var s := Canal.fresh(0)
		s.step = i
		sheet.build(rules.places(s), i, rules.current(s).chapter)
		if i % 10 not in [1, 4, 8]:
			_check(Jobs.build(rules, s, sheet).is_empty(), "no job at %d" % i)
			continue
		var positions := {}
		for seed_id in 48:
			var sample := Canal.fresh(seed_id)
			sample.step = i
			sample.coins = seed_id * 17
			sample.reputation = seed_id - 12
			sample.cargo["布"] = seed_id % Canal.CAPACITY
			if i == 48:
				sample.bought = seed_id % 3
			if i == 18:
				quotes[_expected(sample)] = true
			var problem := _trial(sample)
			if seed_id == 0:
				unique[problem] = true
			positions[posmod(hash([seed_id, i]), 3)] = true
		_check(positions.size() == 3, "every answer position at %d" % i)
		if i % 10 == 8:
			s.cargo["木"] = Canal.CAPACITY
			_check(Jobs.build(rules, s, sheet).is_empty(), "no salvage with a full hold")
	_check(unique.size() == 24, "24 different jobs")
	_check(quotes.size() == 3, "market includes both bids and a tie")


func _boundaries() -> void:
	# A bent or reflected route must change the helmsman's answer.
	var s := Canal.fresh(11)
	s.step = 28
	sheet.build(rules.places(s), s.step, rules.current(s).chapter)
	sheet.nodes[sheet.next].x = sheet.nodes[sheet.stop].x + 150.0
	_check(Jobs.build(rules, s, sheet).answer == "南边", "right-hand shore follows the heading")
	s.step = 64
	sheet.build(rules.places(s), s.step, rules.current(s).chapter)
	sheet.nodes[2].x = 1000.0
	var altered := Jobs.build(rules, s, sheet)
	_check(
		altered.answer == "空仓栈" and altered.labels.count(altered.answer) == 1, "chart point moved"
	)
	# A single salvaged unit can make the difference at the settlement threshold.
	s.step = 78
	sheet.build(rules.places(s), s.step, rules.current(s).chapter)
	for mark in 5:
		for offset in [-1, 0, 1]:
			var wallet := s.duplicate(true)
			wallet.coins = Canal.PRICE - Canal.SALVAGE + mark * Canal.SILVER + offset
			_trial(wallet)


func _voyage() -> void:
	var s := Canal.fresh(518)
	var played := 0
	for i in Canal.LEGS:
		if rules.can_pilot(s):
			if rules.used(s) == Canal.CAPACITY:
				for row in rules.market(s):
					if row.can_sell:
						rules.trade(s, row.good, -1)
						break
			sheet.build(rules.places(s), i, rules.current(s).chapter)
			_trial(s)
			played += 1
		var choices: Array = rules.current(s).choices
		for j in choices.size():
			if choices[j].available:
				rules.choose(s, j)
				break
	_check(played == 24 and s.step == Canal.LEGS, "24 jobs in one playable voyage")
	_check(Canal.valid(bytes_to_var(var_to_bytes(s))), "earned rewards survive a checkpoint")
	_check(Jobs.build(rules, s, sheet).is_empty(), "no job at settlement")


func _initialize() -> void:
	_variants()
	_boundaries()
	_voyage()
	sheet.free()
	print("canal jobs: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
