extends RefCounted
## One optional pilot job at each of the three working stops on a chart leaf.
## Read only the public sheet, ledger and quotes. Canal.pilot pays the reward.
const Canal = preload("res://game/canal.gd")
const Water = preload("res://game/waterways.gd")
const Market = preload("res://game/canal_market.gd")


static func build(rules, state: Dictionary, sheet) -> Dictionary:
	var job: String = rules.pilot_action(state)
	if job.is_empty() or rules.pilot_amount(state, job) == 0:
		return {}
	var good: String = rules.pilot_good(state)
	var title := ""
	var task := _river_task(state, sheet) if state.has("river") else []
	match job:
		"tow":
			title = "牵缆  ·  %d 文" % rules.pilot_amount(state, job)
			if task.is_empty():
				task = _tow(state.step, sheet)
		"sound":
			title = "试水  ·  信义 +%d" % rules.pilot_amount(state, job)
			if task.is_empty():
				task = _sound(state.step, sheet)
		"fish":
			title = "捞货  ·  " + good + "一件"
			if task.is_empty():
				task = _fish(rules, state, sheet, good)
	if task.is_empty():
		return {}
	# A task contains a question, its answer, two distractors and a retry hint.
	# Rotate a copy so reopening the same puzzle cannot change the winning key.
	var labels := task.slice(1, 4)
	for i in posmod(hash([state.seed, state.step]), 3):
		labels.push_front(labels.pop_back())
	return {
		"title": title,
		"text": task[0],
		"labels": labels,
		"answer": task[1],
		"job": job,
		"tip": task[4],
	}


# The old pilot's directions referred to one-way arrows, a bridge and the
# previous stop. The open river can be sailed in either direction. Questions
# refer to visible forks instead and don't assume the player has picked a route.
static func _river_task(state: Dictionary, sheet) -> Array:
	var names: Array = sheet.names
	var task := []
	match state.step:
		1:
			var forks := [0, 2, 3]
			forks.sort_custom(func(a, b): return sheet.nodes[a].y < sheet.nodes[b].y)
			task = [
				"葛嫂把缆绳扔给你。银鱼汊连着三个码头，牵鱼船去图上最靠北的那个。在哪儿解缆？",
				names[forks[0]],
				names[forks[1]],
				names[forks[2]],
				"看从银鱼汊伸出的三条汊，比比哪块圆牌最高。"
			]
		14:
			task = [
				"瓷船从碗儿市往右试水。右手两条汊里，有一条只需一刻就能靠岸。哪儿的水深记在头一页？",
				names[15],
				names[18],
				names[19],
				"从碗儿市往右看，找只画了一个白点的那条汊。"
			]
		21:
			task = [
				"桑阴渡的缆绳要晾两刻。六婆让你挂在船头，挑一条不用转汊、正好到岸就干的水路。往哪儿牵？",
				names[20],
				names[22],
				names[23],
				"一个白点算一刻。找一条连着桑阴渡、有两个白点的汊。"
			]
		28:
			var south: bool = sheet.nodes[9].y > sheet.nodes[8].y
			task = [
				"图纸上方是北。从双喜街把船头对准蓝篷口，浮箱贴着右舷漂过来。该往哪边抛钩？",
				"西边" if south else "东边",
				"东边" if south else "西边",
				"正南边",
				"指尖从双喜街指向蓝篷口，想想船头朝哪儿，右手又在哪边。"
			]
		41:
			task = [
				"水衣坊的戏服没晾干。班主要你牵着船慢慢走，在连着水衣坊的三条汊里挑最费时的那条。去哪儿？",
				names[44],
				names[42],
				names[40],
				"从水衣坊起数。哪一段河道上的白点最多？"
			]
		51:
			var bells := Water.cost(5, 1, 5) + Water.cost(5, 5, 0)
			task = [
				"从车轴坊牵船去青砖闸，交完缆绳再回淋卤棚。两程都走最快的水路，光行船要几刻？",
				"%d 刻" % bells,
				"%d 刻" % (bells - 1),
				"%d 刻" % (bells + 1),
				"往青砖闸先过蟹爪沙。回淋卤棚还要再数一趟。"
			]
		68:
			task = [
				"倒流汊涨潮，一只浮箱漂上了只画一个白点的河汊。派人到那条汊的另一头拦住它，去哪儿？",
				names[69],
				names[65],
				names[67],
				"沿倒流汊伸出去的两条水路数白点。只要一刻的那条。"
			]
	return task


static func _tow(step: int, sheet) -> Array:
	var names: Array = sheet.names
	var task := []
	match step:
		1:
			task = [
				"葛嫂把缆绳扔给你。鱼船只跟一站。看河图，沿箭头顺流走，在哪儿解缆？",
				names[step + 1],
				names[step - 1],
				names[step + 2],
				"从银鱼汊沿水路走，找套了圈的下一站。"
			]
		11:
			task = [
				"余七的两张木排，各宽四尺。桥洞宽九尺，两边还得各留一尺。木排不拆，怎么牵过去？",
				"一前一后牵",
				"两排并肩牵",
				"并排贴右岸牵",
				"左右各让一尺，只剩七尺宽。"
			]
		21:
			task = [
				"蚕船要去竹帘桥。六婆托你在桥前最后一站换条干缆。沿河图逆着箭头，从桥往回找。去哪儿换？",
				names[22],
				names[24],
				names[20],
				"从竹帘桥往上游退一站，别退到桑阴渡。"
			]
		31:
			task = [
				"桃姐约好，短短长，收缆。长长短，放缆。山谷会把每声号子原样再送回来两遍。听！短短长、短短长、短短长。",
				"收缆一次",
				"收缆三次",
				"放缆一次",
				"第一串才是桃姐吹的，后两串都是回声。"
			]
		41:
			task = [
				"娘娘台要接皇后，台后水门要接皇上。两处正中间还有一站，约了接牵缆的伙计。替班主把地名补上。",
				names[44],
				names[42],
				names[46],
				"找出娘娘台和台后水门，沿河看两地之间。"
			]
		51:
			# On leaf six a wooden bridge spans the first reach past the axle shop.
			task = [
				"瞧图上横跨河道的木板桥。从车轴坊顺流走，过第一座木板桥就把新缆送上岸。哪儿有人等你？",
				names[52],
				names[53],
				names[55],
				"看图上车轴坊右边的横木。桥头往下游数一站。"
			]
		61:
			task = [
				"要把缆头送上空仓号。它在正北，横流偏往东推船。船速够快，船头得往哪边让一点，才好直直靠过去？",
				"朝北偏西",
				"朝北偏东",
				"朝正东",
				"先朝北，再往水推你的反方向偏一点。"
			]
		71:
			task = [
				"阿澜教你认回程的路。出栈桥时朝东北牵缆，一路没拐弯。现在得原路折回去取第二根缆，船头朝哪儿？",
				"西南",
				"东南",
				"西北",
				"原路掉头，东西换边，南北也得换边。"
			]
	return task


static func _sound(step: int, sheet) -> Array:
	var names: Array = sheet.names
	var task := []
	match step:
		4:
			task = [
				"小满把刻了尺数的竹竿直插到河底。拔起来一看，四尺那道墨线湿了，五尺那道还是干的。能在桩上写什么？",
				"四尺到五尺之间",
				"不到四尺",
				"超过五尺",
				"水面在最后一道湿印和第一道干印之间。"
			]
		14:
			task = [
				"瓷船最怕在急弯擦底。看看这折河图，水路从上排兜回下排，在哪两站之间得多探几篙？",
				"%s到%s" % [names[15], names[16]],
				"%s到%s" % [names[14], names[15]],
				"%s到%s" % [names[16], names[17]],
				"看最右边那道大弯，两头的地名都得对上。"
			]
		24:
			task = [
				"试水绳底下坠了铅，刚碰到河床。水急，绳子斜绷着。把放出去的绳长当成水深，报出来会怎样？",
				"报得太深",
				"报得太浅",
				"正好一样",
				"从水面到河床，斜着走比直上直下走得远。"
			]
		34:
			task = [
				"茶博士指着楼下石阶。早茶时淹到第二级，午后淹到第五级。刚收完茶钱，第五级又露了出来。眼下水在怎么走？",
				"正在退",
				"还在涨",
				"从早上就没变",
				"只看上一次和现在。刚才还泡在水里的台阶露出来了。"
			]
		44:
			task = [
				"船娘说，从岸上到河心，河底先是碎石，再是细沙，最后是黑泥。你从河心往岸边放三回试水铅，底下的蜡该依次粘起什么？",
				"黑泥、细沙、碎石",
				"碎石、细沙、黑泥",
				"细沙、黑泥、碎石",
				"船娘从岸边说起，你的船却从河心往回走。"
			]
		54:
			task = [
				"螃蟹爬过三条汊。东汊前深六尺后深三尺，西汊前后都深五尺，中汊入口深四尺。盐船吃水四尺，底下还得留一尺。哪条能走？",
				"西汊",
				"东汊",
				"中汊",
				"最浅的地方也要有五尺水，只看入口可不行。"
			]
		64:
			var points := [2, 5, 8]
			points.sort_custom(func(a, b): return sheet.nodes[a].x > sheet.nodes[b].x)
			task = [
				"常九托你在三处试水，先去图上最靠右的那一处插红旗。看看三个站点的圆心，你该先去哪儿？",
				names[60 + points[0]],
				names[60 + points[1]],
				names[60 + points[2]],
				"比三处圆点离纸张右边的距离，别量字。"
			]
		74:
			task = [
				"阿澜让你给暗沙定个位置。暗沙在灯塔正西，又在浮标正北。图纸上方是北。两道线怎么画，才交在暗沙上？",
				"塔往左，标往上",
				"塔往右，标往上",
				"塔往左，标往下",
				"从两处地标各画一条线，西朝左，北朝上。"
			]
	return task


static func _fish(rules, state: Dictionary, sheet, good: String) -> Array:
	var names: Array = sheet.names
	var room: int = Market.capacity(state) - rules.used(state)
	var task := []
	match state.step:
		8:
			var free := room - 1
			task = [
				"老乔钩住了漂来的箱子。看上头的货舱，一件货占一个圆格。把这箱%s搬上来以后，还能空几格？" % good,
				"%d 格" % free,
				"%d 格" % room,
				"%d 格" % (free - 1 if free > 0 else 2),
				"空圆圈就是空舱，刚捞的箱子得占掉一个。"
			]
		18:
			var i := Canal.GOODS.find(good)
			var here: int
			var there: int
			if state.has("river"):
				here = Market.market(state, 8)[i].sell
				there = Market.market(state, 9)[i].sell
			else:
				var row: Dictionary = rules.market(state)[i]
				here = row.sell
				there = row.next
			var options := ["在穿针口卖", "到圆桌洲卖", "两处一样"]
			var best := 2 if here == there else (0 if here > there else 1)
			task = [
				"一箱%s，穿针口的集市收%d文，圆桌洲收%d文。只看这两处的收价，在哪儿出手更划算？" % [good, here, there],
				options[best],
				options[(best + 1) % 3],
				options[(best + 2) % 3],
				"比两处愿意付的价。价钱相同就不用挑了。"
			]
		28:
			var west: bool = sheet.nodes[sheet.next].x < sheet.nodes[sheet.stop].x
			task = [
				"把图纸上方当北。船头从双喜街对准蓝篷口，浮箱就在右舷外。面朝船头看，浮箱偏在图的哪一边？",
				"北边" if west else "南边",
				"南边" if west else "北边",
				"正东边",
				"用手指从双喜街指向蓝篷口，像站在船上那样找右手边。"
			]
		38:
			var assets: int = rules.capital(state)
			task = [
				"豆官瞧见一只浮箱！捞货不添现钱，船坞却肯把每件余货折%d文。看上头的船资，捞上这箱%s后共有多少？" % [Canal.SALVAGE, good],
				"%d 文" % (assets + Canal.SALVAGE),
				"%d 文" % assets,
				"%d 文" % (assets + Canal.SALVAGE * 2),
				"从船资这一栏起算，只添一件余货的折价。"
			]
		48:
			var left := 0
			var options := 3
			if state.has("river"):
				for row in Market.market(state):
					left += row.stock
				options = Market.capacity(state)
			else:
				left = rules.market(state)[0].stock
			var fits := mini(left, room - 1)
			task = [
				"快脚铺今天还肯卖你%d件货，舱里空着%d格。捞起一箱%s不占买货的名额。先不管钱，也不卸货，捞完最多还能买几件装进舱？" % [left, room, good],
				"%d 件" % fits,
				"%d 件" % ((fits + 1) % options),
				"%d 件" % ((fits + 2) % options),
				"空舱先扣一格，再和铺子肯卖的件数比，取小的。"
			]
		58:
			task = [
				"邻船钩住了浮箱，正往你这边递。你的船左舷比右舷沉。新箱子搁哪边，才能把左舷抬起来一点？",
				"搁右舷",
				"搁左舷",
				"压在正中线",
				"想想跷跷板，要抬起较低的一头，得压哪边？"
			]
		68:
			task = [
				"倒流汊涨潮了，浮箱逆着图上箭头，往刚才来过的地方漂。派人去紧挨着的上一站拦，去哪儿？",
				names[67],
				names[69],
				names[66],
				"这回要逆着箭头，从倒流汊退一站。"
			]
		78:
			var balance: int = rules.capital(state) + Canal.SALVAGE - Canal.PRICE
			var receipt := "还差%d文船款" % -balance if balance < 0 else "扣掉船款剩%d文" % balance
			var silver := mini(3, floori(float(maxi(0, balance)) / Canal.SILVER))
			var prompt := (
				"捞到这箱%s，按眼下的账，%s。余钱每满%d文换一枚出海银币，最多三枚。阿澜该备几枚？" % [good, receipt, Canal.SILVER]
			)
			var tip := "不满一整份的零钱先放下，满三枚就停。"
			if state.has("river"):
				var landed := state.duplicate()
				landed.cargo = state.cargo.duplicate()
				landed.cargo[good] += 1
				silver = rules.projected_bonus(landed) if balance >= 0 else 0
				var first := "头趟买下另奖一枚" if state.river.extra == 0 else "回运没有头趟奖"
				if state.river.has("net"):
					first = "你有%d枚船印，满四枚另奖一枚" % state.river.net.seals.size()
				prompt = (
					"捞起这箱%s，%s。买船才能领银币，余钱每满%d文换一枚，%s，最多三枚。按这笔账能领几枚？"
					% [good, receipt, Canal.SILVER, first]
				)
				tip = "先看船款够不够，够了再数余钱和额外奖励。"
			task = [
				prompt,
				"%d 枚" % silver,
				"%d 枚" % ((silver + 1) % 4),
				"%d 枚" % ((silver + 2) % 4),
				tip
			]
	return task
