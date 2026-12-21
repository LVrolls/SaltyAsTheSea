extends SceneTree
## godot --headless --path . --script res://tests/canal_letters_test.gd
## Play the letters through the same dispatcher and saved book as a captain.
const Canal = preload("res://game/canal.gd")
const Letters = preload("res://game/canal_letters.gd")
const Body = preload("res://art/type/NotoSansCJK-Regular.otf")
var rules := Canal.new()
var checks := 0
var failures := 0
var texts := {}
var endings := {}
var longest := 0
var longest_reply := 0


func _check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(why)


# The 760 px slip leaves room for exactly two lines above its destinations.
func _fit(body: String) -> void:
	if texts.has(body):
		return
	texts[body] = true
	longest = maxi(longest, body.length())
	var row := ""
	var lines := 1
	for ch in body:
		if Body.get_string_size(row + ch, 0, -1, 23).x > 760:
			lines += 1
			row = ""
		row += ch
	_check(lines <= 2 and body.length() in range(1, 58), body)


func _note(s: Dictionary) -> Dictionary:
	var before := s.duplicate(true)
	var page := Letters.note(s)
	_check(s == before and page == Letters.note(s), "reading and rereading a letter are free")
	_fit(page.text)
	_check(page.title.length() in range(1, 10), page.title)
	_check(page.actions.size() <= 3 and page.targets.size() <= 3, "room on the slip")
	for t in page.targets:
		var name: String = Canal.STOPS[s.river.leaf * 10 + t][1]
		_check(
			t in range(10) and page.targets.count(t) == 1 and name in page.text,
			name + " in " + page.text
		)
	_check((s.step % 10 in page.targets) == (not page.actions.is_empty()), "only offer local work")
	for a in page.actions:
		_check(
			a.label.length() in range(1, 10) and a.effect.length() in range(1, 13),
			a.label + a.effect
		)
		_check(a.available == a.reason.is_empty() and a.reason.length() <= 12, "reason " + a.label)
	return page


func _reject(s: Dictionary, id: String) -> void:
	var before := s.duplicate(true)
	_check(rules.dispatch(s, id) == "" and s == before, "atomic rejection at %d: %s" % [s.step, id])


func _play(s: Dictionary, commands: String) -> void:
	for id in commands.split(" ", false):
		var reply := rules.dispatch(s, id)
		_check(not reply.is_empty(), "at %d, play %s in %s" % [s.step, id, commands])
		if id.begins_with("letter"):
			longest_reply = maxi(longest_reply, reply.length())
			_check(reply.length() <= 34 and Body.get_string_size(reply, 0, -1, 19).x <= 743, reply)
			_reject(s, id)
		_note(s)
	var saved: Dictionary = bytes_to_var(var_to_bytes(s))
	_check(Canal.valid(saved) and _note(saved) == _note(s), "replay at %d" % s.step)


func _start(leaf := 0) -> Dictionary:
	var s := Canal.fresh(79)
	_play(s, "open " + "go10 ".repeat(leaf))
	return s


func _finish(s: Dictionary, text: String) -> void:
	_play(s, "go10")
	var line := Letters.ending(s)
	endings[line] = true
	_check(
		s.step == 80 and text in line and line.length() <= 52, "expected " + text + " in " + line
	)
	_check(Letters.note(s).text == line, "the dock carries the same ending")
	_reject(s, "letter0")
	var changed := s.duplicate(true)
	changed.river.story["served"] = "forged"
	_check(not Canal.valid(changed), "an ending cannot be edited into a save")


func _family() -> void:
	var s := _start()
	_reject(s, "letter0")
	_play(s, "go1")
	_reject(s, "letter0")
	_play(s, "go0 buy3 go1 letter0")
	_check(s.cargo["盐"] == 0 and s.coins == 13 and s.flags.has("upper_fish"), "one sale")
	_play(s, "go4")
	_reject(s, "letter0")
	_play(s, "go10 go7 letter0 go10 go3 letter0 go6 letter0 go10 go9 letter0")
	_check(s.river.story.guest == "yan" and _note(s).targets.is_empty(), "the twins identify Yan")
	_play(s, "go10 go6 letter0 go8")
	var before: int = s.coins
	_play(s, "letter0")
	_check(s.coins == before - 6 and s.flags.has("lower_post"), "pay for repairs")
	_play(s, "go10 letter0 go5 letter0 go10")
	_check(0 in _note(s).targets and 5 in _note(s).targets, "borrow or ask Ji to come")
	_play(s, "go5 letter0 go10")
	var changed := s.duplicate(true)
	_play(changed, "go6 letter0")
	_finish(changed, "回程也算上")
	_play(s, "go8 letter0")
	_check(s.river.fees == 0, "the family route fits before dark")
	_finish(s, "你不吃")


func _party() -> void:
	var s := _start()
	_play(s, "go4 letter0 go10 buy4 go3 letter0 go10 go6 letter0")
	_check(_note(s).targets == [9], "Bai meets Qing's visitors downstream")
	_play(s, "go9 letter0")
	_check(s.cargo["木"] == 0 and s.river.story.bowl == "new", "new bowl costs firewood")
	_play(s, "go10 go5 letter0 go10 go6 letter0 go8 letter1 go10 go5 letter0 go0 letter0 go10")
	_check(0 in _note(s).targets and 5 not in _note(s).targets, "the message alone pays no repairs")
	_play(s, "letter0 go10")
	var home := s.duplicate(true)
	_play(home, "go8 letter0")
	_finish(home, "家里吃饭")
	_play(s, "go6 letter0")
	_check(s.river.fees == 0, "even the reverse lock route fits before dark")
	_finish(s, "豆官")


func _detours() -> void:
	var s := _start(1)
	_play(s, "go4 letter0 go7 letter0 go10 go10 go1 go0 go5")
	_check(s.river.clock == 5 and 5 in _note(s).targets, "the final bell is inclusive")
	var late := s.duplicate(true)
	_play(late, "go4")
	_check(_note(late).targets == [9], "after the curtain, take the other fork")
	_play(late, "go9 letter0 go10")
	_check(_note(late).targets == [6], "Douguan also opens the chest")
	_play(late, "go10 go10 go4 buy2 letter0 go10")
	var home := late.duplicate(true)
	_play(home, "go8 letter0")
	_finish(home, "铜钉")
	_play(late, "go6 letter0")
	_finish(late, "铜钉鱼碗")
	_play(s, "letter0 go10 go10 go10 go10")
	_finish(s, "碗还在")


func _skip() -> void:
	var s := _start(7)
	var stray := s.duplicate(true)
	_finish(stray, "半篓也捎")
	_play(stray, "extra0 go4")
	_check(_note(stray).targets.is_empty(), "no new letters on a return contract")
	_reject(stray, "letter0")
	_play(s, "go7 letter0")
	var quay := s.duplicate(true)
	_play(quay, "go6 letter0")
	_finish(quay, "三百只碗")
	_play(s, "go8 letter0")
	_finish(s, "第五双筷子")
	s = _start(4)
	var steamed := s.duplicate(true)
	_play(steamed, "go2 letter0 go6 letter0 go8")
	var short := steamed.duplicate(true)
	short.coins = 5
	_reject(short, "letter0")
	_check(_note(short).actions[1].available, "the free message is independent")
	_play(steamed, "deal0")
	_reject(steamed, "letter0")
	_play(steamed, "go10 go10 go10")
	_finish(steamed, "合订")
	_play(s, "buy1 go1 letter0 go6 letter0 go10 go10 go2 letter0 go10 go7 letter0 go6 letter0")
	_finish(s, "蛤嫂")


func _hold_and_promises() -> void:
	var s := _start()
	_play(s, "deal1 go6 deal0 go4 letter0 go10 go10 go10 go10 go10 go10 go10")
	_finish(s, "多盛一碗")
	s = _start(4)
	_play(s, "go1 deal2 go6 letter0 go8 letter0 go10 go10")
	_check(_note(s).targets == [4, 2, 5], "repair funds and no tide agreement")
	s = _start(5)
	_play(s, "go6 deal1 go9 deal1 go5 letter0")
	_check(_note(s).targets.is_empty(), "the original tide agreement is honoured")
	s = _start()
	_play(s, "deal1 go1 letter0")
	_check(s.cargo["盐"] == 0 and s.flags.has("upper_scale"), "the scales introduce Mrs Ge")
	s = _start()
	_play(s, "deal0 go1 deal1 letter0")
	_check(s.cargo["盐"] == 1, "a prior salt sale needs no more salt")
	s = _start()
	_play(s, "deal0 buy3 buy3 go8 work_fish go10 go10 go10 go9")
	_check(rules.used(s) == Canal.CAPACITY, "full skiff")
	_reject(s, "letter0")
	_play(s, "sell3 letter0 go10 go10 go10 go2")
	_reject(s, "letter0")
	_play(s, "sell3 letter0")
	_check(rules.used(s) == 3, "no phantom cargo after lightering")


func _first_boat() -> void:
	for who in ["陶二家的孩子", "豆官"]:
		var party := _start(5)
		_play(party, "letter0 go10 go10" if who == "陶二家的孩子" else "go5 letter0 go10 go10")
		var alone := party.duplicate(true)
		_finish(alone, who)
		_play(party, "go7 letter0 go6 letter0")
		_finish(party, who)
	var s := _start(5)
	_play(s, "letter0 go5 letter0 go10 letter0 go10 go7 letter0 go6 letter0")
	_finish(s, "陶二家的孩子")
	s = _start(6)
	_play(s, "go4 buy2 letter0 go10 go7 letter0 go6 letter0")
	_finish(s, "缺眼鱼碗")


func _initialize() -> void:
	_family()
	_party()
	_detours()
	_skip()
	_hold_and_promises()
	_first_boat()
	print(
		(
			"letters: %d texts, %d endings, longest letter %d, longest reply %d"
			% [texts.size(), endings.size(), longest, longest_reply]
		)
	)
	print("canal letters: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
