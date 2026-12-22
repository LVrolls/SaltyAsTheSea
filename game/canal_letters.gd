extends RefCounted
## The fifth bowl. A letter is an invitation to land at a particular quay.
## Reading it, passing through a quay and leaving a leaf cost no story progress.
## Only act() writes to the run. The caller records and replays that decision.
const GE_PRICE := 7
const Market = preload("res://game/canal_market.gd")
const Water = preload("res://game/waterways.gd")


static func _letter(title: String, text: String, offers := []) -> Dictionary:
	return {"title": title, "text": text, "offers": offers}


# A cargo payment always takes a single package. A space requirement is for
# work alongside the skiff, completed before sailing, and never reserves cargo.
static func _offer(
	quay: int,
	label: String,
	reply: String,
	memory: Dictionary,
	coins := 0,
	reputation := 0,
	good := "",
	space := 0,
	promise := ""
) -> Dictionary:
	return {
		"quay": quay,
		"label": label,
		"reply": reply,
		"memory": memory,
		"coins": coins,
		"reputation": reputation,
		"good": good,
		"space": space,
		"promise": promise,
	}


static func _reason(s: Dictionary, a: Dictionary) -> String:
	if a.good != "" and s.cargo[a.good] < 1:
		return "还缺%s1" % a.good
	if s.coins + a.coins < 0:
		return "还差%d文" % (-a.coins - s.coins)
	if a.space:
		var room := Market.capacity(s)
		for n in s.cargo.values():
			room -= n
		if room < a.space:
			return "再腾%d格舱" % (a.space - room)
	return ""


static func _effect(a: Dictionary) -> String:
	var parts := PackedStringArray()
	if a.good != "":
		parts.append("%s-1" % a.good)
	if a.coins:
		parts.append("%+d文" % a.coins)
	if a.reputation:
		parts.append("信义%+d" % a.reputation)
	return " ".join(parts)


static func note(s: Dictionary) -> Dictionary:
	var page := _page(s)
	var targets: Array[int] = []
	var actions: Array[Dictionary] = []
	for a in page.offers:
		if not targets.has(a.quay):
			targets.append(a.quay)
		if a.quay != s.step % 10:
			continue
		var why := _reason(s, a)
		var action := {
			"label": a.label,
			"effect": _effect(a),
			"available": why.is_empty(),
			"reason": why,
		}
		actions.append(action)
	return {"title": page.title, "text": page.text, "targets": targets, "actions": actions}


static func act(s: Dictionary, index: int) -> String:
	if index < 0:
		return ""
	for a in _page(s).offers:
		if a.quay != s.step % 10:
			continue
		if index > 0:
			index -= 1
			continue
		if _reason(s, a) != "":
			return ""
		if a.good != "":
			s.cargo[a.good] -= 1
		s.coins += a.coins
		s.reputation += a.reputation
		if a.promise != "":
			s.flags[a.promise] = true
		s.river.story.merge(a.memory, true)
		return a.reply
	return ""


static func _page(s: Dictionary) -> Dictionary:
	if s.step >= 80 or s.paid or s.river.get("extra", 0) > 0:
		return _letter("第五只碗", ending(s))
	var m: Dictionary = s.river.story
	var page := {}
	match s.river.leaf:
		0:
			page = _supper(s, m)
		1:
			page = _kiln(s, m)
		2:
			page = _twins(s, m)
		3:
			page = _matinee(s, m)
		4:
			page = _accounts(s, m)
		5:
			page = _lock(s, m)
		6:
			page = _passage(s, m)
		_:
			page = _last_boat(s, m)
	return page


# 1. Both the old salt delivery and the scales are introductions to Mrs Ge.
static func _supper(s: Dictionary, m: Dictionary) -> Dictionary:
	if m.get("host") == "ge":
		return _letter("缺一只眼", "葛嫂拿鱼尾巴蘸了点酱油，往纸上一拍。「照这个找。九娘烧的碗，碗底有条鱼，缺一只眼。」")
	if m.has("host"):
		return _letter("第五双筷子", "「我娘，我，纪伯，你。」小满数完四只碗，又摆一双筷子。「第五只问九娘要。碗底那条鱼，少一只眼。」")
	var greeting := "「逢五船欠我一只碗。三年啦，饭都热几回了？」"
	if s.flags.has("upper_five"):
		greeting = "「船头挂着个五！可逮着你了。这船欠了我三年的碗！」"
	var friend: bool = s.flags.has("upper_fish") or s.flags.has("upper_scale")
	var work := "找葛嫂拿碗样" if friend else "给葛嫂送一包盐"
	var ge := _offer(1, "印下鱼尾", "葛嫂抖开纸，鱼尾巴还在动。", {"host": "ge"}, 2, 1)
	if not friend:
		ge = _offer(
			1, "匀盐给葛嫂", "银鱼下了缸。葛嫂把碗样塞进你袖口。", {"host": "ge"}, GE_PRICE, 0, "盐", 0, "upper_fish"
		)
	return _letter(
		"第五只碗",
		greeting + "去银鱼汊%s，或去锅巴巷帮小满摆桌。" % work,
		[ge, _offer(4, "替小满摆桌", "一、二、三、四。第五双筷子架在哪儿？", {"host": "xiaoman"}, 2, 1)]
	)


# 2. Missed the first letter? The kiln keeps a duplicate waiting at market.
static func _kiln(s: Dictionary, m: Dictionary) -> Dictionary:
	match m.get("bowl"):
		"old":
			return _letter("铜钉作眼", "锔匠在裂口上打了颗小铜钉。小鱼有眼了。九娘把一块蓝包袱皮也递过来，上头的字洗掉了半边。")
		"new":
			return _letter("一模一样", "新碗出了窑。九娘特意少画一只眼。「小满的碗，怎么托人送去戏班呢？你看这蓝包袱，上头还有字。」")
	if not m.has("host") and not m.has("ticket") and not s.flags.has("upper_bowls"):
		return _letter(
			"没人认领的碗",
			"九娘在碗儿市收摊，筐里还躺着一只碗。「芦灯来的？替我瞧瞧，谁家订的，搁了三年也没取。」",
			[_offer(4, "翻看碗底", "订碗的叫葛小满。底下还画了条独眼鱼。", {"ticket": true}, 2)]
		)
	return _letter(
		"裂了道缝",
		"「小满的碗找着啦，裂了！」带一捆木去龙窑埠重烧，或到白瓷荡找锔匠。只能带走一只。",
		[
			_offer(3, "添柴烧只新的", "九娘举着笔问，鱼眼也照旧少画一个？", {"bowl": "new"}, 8, 0, "木"),
			_offer(7, "给锔匠打下手", "你扶碗，他落锤。末了小鱼睁了眼。", {"bowl": "old"}, 3, 1),
		]
	)


# 3. If Qing goes first, Bai has moved downstream with the laundry.
static func _twins(s: Dictionary, m: Dictionary) -> Dictionary:
	if m.has("ink") and m.has("blue"):
		return _letter("请皇上吃饭", "小白认出「皇上」，小青认出「四喜班」。合在一处，连船夫都笑了。「找严大娘啊！她在茶山唱老生。」")
	var intro := "九娘托人送来包碗的蓝布。" if not m.has("bowl") else "蓝包袱上，谁的名字？"
	var text := intro + "竹帘桥的小白认得墨迹，晒蓝沙的小青认得花样。凑齐两半，去茶山能直接找人。"
	var offers := []
	if m.has("ink"):
		text = "小白认出两个字，「皇上」。堂堂皇上也用鱼碗？晒蓝沙的小青认得底下那朵花。"
	else:
		var quay := 9 if m.has("blue") else 3
		offers.append(_offer(quay, "请小白认字", "小白摇头。「不得了，你得进京一趟。」", {"ink": true}, 3))
	if m.has("blue"):
		text = "「四瓣红花，四喜班的记号！你找谁？」小青拍了下脑门。「小白去蓝篷口收衣裳了。追上她认字去！」"
	else:
		var known: bool = s.flags.has("upper_silk") or s.flags.has("upper_blue")
		var label := "拿栀子作比" if known else "请小青认花"
		offers.append(_offer(6, label, "小青翻出一件龙袍，袍角也有朵四瓣红花。", {"blue": true}, 4 if known else 2, 1))
	return _letter("蓝布上半行字", text, offers)


# 4. The curtain goes up once. A late arrival can still reach Douguan.
static func _matinee(s: Dictionary, m: Dictionary) -> Dictionary:
	match m.get("guest"):
		"stage":
			return _letter("当朝传菜", "你端着空托盘上了台。皇上拍案大喝「饭呢？」听你说出锅巴巷三个字，她一把扯掉了胡子。")
		"yan":
			return _letter("严大娘回头了", "「小满还留着我的位子？」严大娘站在船头，胡子被风吹得糊了一脸。「豆官，把鼓箱钥匙给这位船家。」")
		"dou":
			return _letter("一把白胡子", "豆官钻出船篷，抱着一把白胡子。「演皇上的是严大娘。她说回村吃饭可以，先叫老纪把两本账看全喽！」")
	var named: bool = m.has("ink") and m.has("blue")
	var early: bool = s.river.clock + Water.cost(3, s.step % 10, 5) <= 5
	var text := "小满请唱皇上的回家吃饭。最迟第5刻到锣船坞上台传菜。" if early else "锣船坞的戏赶不上了。演皇上的严大娘要跟船走啦。"
	var offers := []
	if early:
		offers.append(_offer(5, "混进送菜的队", "你端着盘子上殿。皇上当场忘了词。", {"guest": "stage"}, 4, 1))
	if named or s.flags.has("upper_costume"):
		text += "你认得戏班，去听戏桥能直接喊住严大娘。"
		offers.append(_offer(9, "喊严大娘吃饭", "满河都是笑声。严大娘摘了胡子望着你。", {"guest": "yan"}, 3, 1))
	else:
		text += "听戏桥的豆官能递话，留一格空舱给他换戏服。"
		offers.append(_offer(9, "借舱给豆官", "豆官换下戏服。咦，腰里还缠了把胡子！", {"guest": "dou"}, 4, 0, "", 1))
	return _letter("请皇上吃饭", text, offers)


# 5. Spending the six wen is optional. The receipt travels faster than the boat.
static func _accounts(s: Dictionary, m: Dictionary) -> Dictionary:
	if m.has("post"):
		var line := "信封里叮当响。严大娘嘱咐跑腿的，「告诉老纪，这是头一趟挣的六文。拿它把船修了，亲自来接！」"
		if not m.post:
			line = "「只捎口信？成。」严大娘又添了句，「老纪，饭凉了你去热。我唱完这出就回来。」"
		return _letter("给老纪的信", line)
	if m.has("profit"):
		if s.flags.has("lower_post") or s.flags.has("lower_wait"):
			return _letter("信已经上路", "十六减七，再减三。严大娘把余下六文给了你。「快脚铺的已经走啦。这笔账等老纪回来自己算。」")
		return _letter(
			"这六文怎么花",
			"去程亏七文，回程挣十六，扣三文灯油。严大娘把余下的六文给了你。去快脚铺寄给纪伯修船，或只捎口信。",
			[
				_offer(8, "夹六文修船钱", "捎信人把六枚钱穿成串，系在腰上。", {"post": true}, -6, 1, "", 0, "lower_post"),
				_offer(
					8, "只捎口信", "他一路唱着「饭凉了你去热」，唱上了坡。", {"post": false}, 0, 1, "", 0, "lower_wait"
				),
			]
		)
	var opened: bool = (
		m.has("guest")
		or m.has("steam")
		or s.flags.has("upper_drum")
		or s.flags.has("lower_dry")
		or s.flags.has("lower_abacus")
	)
	if not opened:
		return _letter(
			"鼓箱落了水",
			"严大娘从鼓箱捞出回程的红账，纸全粘住了。去甑糕巷借笼热气，或给水衣坊送一匹干布。",
			[
				_offer(2, "上甑子蒸一蒸", "糕婆婆揭下头一页。「哎哟，这页别卖！」", {"steam": true}, 2),
				_offer(
					1, "拿干布吸水", "布上印出一排倒字。严大娘拿了面镜子来。", {"steam": true}, 7, 0, "布", 0, "lower_dry"
				),
			]
		)
	return _letter(
		"黑账配红账",
		"严大娘晾干了鼓箱里的红账。「老纪光记出村的亏空！来算盘桥，咱把回村收的那些零担也算进去。」",
		[_offer(6, "两本账摊开算", "红账里夹了张字条。小满写的，给严姨留碗。", {"profit": true}, 6)]
	)


# 6. Whoever signs first gets the first boat. A second signature secures
# the return tide. The original lock settlement already covers that trip.
static func _lock(s: Dictionary, m: Dictionary) -> Dictionary:
	var existing: bool = s.flags.has("lower_return")
	if m.has("first"):
		var workers: bool = m.first == "salt"
		var first := "灶工" if workers else "戏班"
		if m.has("tide") or existing:
			return _letter("两趟都开", "头船先接%s。回程也留了水，阿孟答应在百船埠等你。「船是有了，你张罗几个吃饭的来！」" % first)
		var other := "青砖闸找闸婆" if workers else "淋卤棚找陶二"
		return _letter(
			"还差一个手印",
			"头船给了%s。再去%s按个手印，让船回来接另一拨人。阿孟认这张潮约。" % [first, other],
			[
				_offer(
					5 if workers else 0,
					"讨一趟回潮",
					"两个手印一左一右。回村的人都有船坐了。",
					{"tide": true},
					3,
					1,
					"",
					0,
					"lower_return"
				)
			]
		)
	var text := "一条渡船，两岸等着回家吃饭。先去哪儿派船，哪拨人先走。淋卤棚是灶工，青砖闸是戏班。"
	text += "已有回潮。" if existing else "两岸都签，留回潮。"
	return _letter(
		"头船先接谁",
		text,
		[
			_offer(0, "先接灶工", "陶二先送孩子上船。小家伙还拎着口锅。", {"first": "salt"}, 3),
			_offer(5, "先接戏班", "豆官把胡子捋到脑后，跳上头船。", {"first": "troupe"}, 0, 2),
		]
	)


# 7. Freight will buy supper. A tide agreement or a repaired boat can
# carry people instead. Commit to one host before the boats disperse.
static func _passage(s: Dictionary, m: Dictionary) -> Dictionary:
	match m.get("ride"):
		"ji":
			return _letter("一船木屑", "纪伯的信里掉出一撮刨花。「船修好了。问她，汤里还搁不搁葱？」信背面又写了两个字，「不搁。」")
		"meng":
			return _letter("阿孟的长桌", "阿孟把跳板架在两条船之间。「再来十个人也坐得下。到五更市把碗摆上吧，咱连桌子都省了。」")
		"tea":
			return _letter("茶钱抵饭钱", "常九包了茶船，留下一只大肚茶壶。「谁说没船就不能开席？把锅抬上岸，我请沿街的人喝茶。」")
	var repaired: bool = m.get("post", false) or s.flags.has("lower_repair")
	var tide: bool = m.has("tide") or s.flags.has("lower_return") or s.flags.has("lower_loan")
	var text := "晚饭谁做东？茶梗洲交一包茶，常九请客。"
	var offers := [_offer(4, "交茶办岸席", "常九拉开茶棚，头一排座位朝着河面。", {"ride": "tea"}, 8, 0, "茶")]
	if tide:
		text += "百船埠凭潮约借船。"
		offers.append(_offer(0, "拿潮约借船", "阿孟收了潮约，给你架好一张水上长桌。", {"ride": "meng"}, 3, 1))
	else:
		text += "空仓栈腾两格帮阿孟驳货，她借你船。"
		offers.append(_offer(2, "驳货借船", "两船一靠，阿孟把跳板架成了饭桌。", {"ride": "meng"}, 4, 0, "", 2))
	if repaired:
		text += "飞递闸还能请纪伯来接。"
		offers.append(_offer(5, "请纪伯亲自来", "纪伯回了句「不去」。底下小字，几时到？", {"ride": "ji"}, 6, 1))
	return _letter("这席在哪儿吃", text, offers)


static func _last_boat(s: Dictionary, m: Dictionary) -> Dictionary:
	if m.has("served"):
		return _letter("开饭了", ending(s))
	if not m.has("bowl"):
		return _letter(
			"最后一只包袱",
			"红账房来了只蓝布包。严大娘认得九娘那笔字。「葛小满三年前订的碗！逢五船停了这么久，总算捎到了。」",
			[_offer(7, "替小满领碗", "解开包袱，碗底一条鱼，缺一只眼。", {"bowl": "late"}, 0, 1)]
		)
	var call := "小满捎话，「碗给严姨，让她回来吃饭。她要忙，就把汤端给等船的人。」"
	if m.get("ride") == "ji":
		call = "纪伯在归乡门等严大娘。五更市的散客也想喝口热汤。"
	elif m.get("ride") == "tea":
		call = "常九的岸席摆到了五更市。严大娘还在归乡门等船。"
	elif m.get("ride") == "meng":
		call = "阿孟把长桌支在五更市。严大娘在归乡门探着头找你。"
	if not m.has("ride"):
		call += "归乡门送人，五更市分汤。"
	else:
		call += "把小满的碗端去哪儿？"
	return _letter(
		"一碗银鱼汤",
		call,
		[
			_offer(8, "端给严大娘", "严大娘双手接过空碗。「走，回去盛饭。」", {"served": "home"}, 2, 2),
			_offer(6, "给等船的盛汤", "小满的鱼碗转了一圈。最后轮到你了。", {"served": "quay"}, 5, 1),
		]
	)


static func ending(s: Dictionary) -> String:
	var m: Dictionary = s.river.story
	var n: Dictionary = s.river.get("net", {})
	if n.get("reverse", false):
		return _homecoming(m, n.path)
	if m.get("served") == "home":
		return _home(m)
	if m.get("served") == "quay":
		return _soup(m)
	return _missed(m)


static func _homecoming(m: Dictionary, path: Array) -> String:
	if m.get("served") == "home":
		return "锅巴巷的灶火还亮着。严大娘拿筷子敲了敲第五只碗。「船老大，来吃饭。」"
	if m.get("served") == "quay":
		return "埠头支了口大锅。小满指着排长队的街坊，「五更市那锅粥，咱们也学会了。」"
	if m.has("bowl"):
		return "小满接过碗，翻过来看碗底的鱼。「下回过窑口，问问九娘还缺不缺徒弟。」"
	return _village(path)


static func _village(path: Array) -> String:
	if 1 in path or 2 in path:
		return "一靠岸就有人来问窑口的价。葛嫂没吭声，把一摞新碗扣在摊上，挨个敲给他们听。"
	if 3 in path or 4 in path:
		return "河堤上几个孩子围着空箩筐唱戏。锣是锅盖，台上演的是你的船过闸。"
	if 5 in path or 6 in path:
		return "芦灯村的渡船换了根新缆绳。纪伯喊你上岸搭把手。你还没答应，他先往你手里塞了只热馒头。"
	return "芦灯村起雾了。纪伯提着灯站在堤脚，等你把船拴稳才吹灭灯芯。"


static func _home(m: Dictionary) -> String:
	if m.get("ride") == "ji":
		return "纪伯把船摇到锅巴巷。小满数了五只碗。严大娘刚要开口，纪伯把葱花一拨，「知道，你不吃。」"
	if m.get("bowl") == "old":
		return "严大娘回到锅巴巷，指着碗底的铜钉笑。「连这条鱼都睁着眼等我呢。」小满给她盛得冒了尖。"
	if m.has("profit"):
		return "红账上添了最后一笔。锅巴巷，银鱼汤五碗。纪伯拿过笔，划掉价钱，写上「家里吃饭」。"
	return "小满又摆出第五双筷子。这回严大娘没等人叫，自己进灶间盛了饭。胡子落在锅边，猫叼走了。"


static func _soup(m: Dictionary) -> String:
	if m.get("ride") == "ji":
		return "纪伯把船摇到五更市。严大娘捧着热汤，腾不出手来拨算盘。老纪替她拨，头一回把回程也算上了。"
	if m.get("ride") == "meng":
		return "阿孟拿跳板当桌。头碗汤递给%s，末碗归你。后来每逢初五，两条船都在五更市靠成一桌。" % _first_guest(m)
	if m.get("ride") == "tea":
		var mark := "铜钉鱼碗" if m.get("bowl") == "old" else "缺眼鱼碗"
		return "常九的茶棚添了口汤锅。%s成了招牌。捎半篓蛤蜊也好，一捆灯芯也好，都管一顿热饭。" % mark
	return "小满的鱼碗先递给%s。隔了十天，你又收到一张单子。五更市，照样再订三百只碗。" % _first_guest(m)


static func _missed(m: Dictionary) -> String:
	if m.has("bowl"):
		return "末班船解了缆。你摸摸包袱，碗还在。小满来信只问一句，「下趟初五，回来吃饭吗？」"
	if m.has("first") or m.has("tide"):
		return "头船载着%s回村。葛嫂把鱼锅端到埠头。有人问少只碗怎么办？小满端起了锅。" % _first_guest(m)
	if m.has("profit"):
		return "黑账和红账合订成了一本。此后逢五开船，头一笔总是灯油三文，末一笔总有人画条鱼。"
	if m.has("host"):
		return "小满在碗柜边贴了张船期。「下个初五再摆第五双筷子。」葛嫂说用不着，哪天你回来，她哪天就多盛一碗。"
	return "白帆港的潮水漫过石阶。你听见有人喊，「逢五船开啦！半篓也捎！」一只蓝布包赶在收缆前上了船。"


static func _first_guest(m: Dictionary) -> String:
	match m.get("first"):
		"salt":
			return "陶二家的孩子"
		"troupe":
			return "豆官"
		_:
			return "等船最久的蛤嫂"
