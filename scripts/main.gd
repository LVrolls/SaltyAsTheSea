extends Control
const Model=preload("res://scripts/voyage.gd")
const Table=preload("res://scripts/table.gd")
const Art=preload("res://scripts/nautical_art.gd")
const Card=preload("res://scripts/card.gd")
const Store=preload("res://scripts/save_store.gd")
const Sound=preload("res://scripts/sound.gd")
const FONT=preload("res://assets/fonts/NotoSansSC.ttf")
const CREAM=Color("ece0bf")
const GOLD=Color("c9a665")
var model: VoyageModel
var table: VoyageTable
var sound: VoyageSound
var profile: Dictionary
var test_mode:=false
var profile_path:=Store.PATH
var stat_label: Label
var objective: Label
var detail: Label
var phase_label: Label
var toast: Label
var hint: Label
var deck_count: Label
var side_art: NauticalArt
var advance_button: Button
var return_button: Button
var dock_button: Button
var port_button: Button
var explore_button: Button
var card_layer: Control
var combat_layer: Control
var modal_layer: Control
var modal_key:=""
var tool:="waypoint"
var tool_buttons: Array[Button]=[]
var note_input: LineEdit
var drawing:=false
var ink_history: Array[String]=[]
var crew_choice:="navigator"
var sponsor_choice:="chart"
var clock:=0.0
var toast_age:=0.0
var auto_save_age:=0.0
var latest_action:=""
var saved_ok:=true
var battle_art: NauticalArt
var battle_title: Label
var battle_hp: ProgressBar
var battle_intent: Label
var toast_tween: Tween
var settlement_seen:=false

func _ready() -> void:
	test_mode="--ui-smoke" in OS.get_cmdline_user_args() or "--manual-test" in OS.get_cmdline_user_args()
	if test_mode: profile_path="user://ui_smoke_v2_%d.json"%OS.get_process_id()
	if "--manual-test" in OS.get_cmdline_user_args(): profile_path="user://ui_manual_v2.json"
	if DisplayServer.get_name()!="headless":
		var usable:=DisplayServer.screen_get_usable_rect().size
		get_window().size=Vector2i(mini(1280,usable.x-40),mini(854,usable.y-80))
	var theme_asset:=Theme.new()
	theme_asset.default_font=FONT
	theme_asset.default_font_size=16
	theme=theme_asset
	profile=Store.fresh() if test_mode else Store.load_profile(profile_path)
	crew_choice=profile.get("crew_choice","navigator")
	sponsor_choice=profile.get("sponsor_choice","chart")
	ink_history.assign(profile.get("ink_history",[]))
	sound=Sound.new()
	add_child(sound)
	build_ui()
	new_model()
	if not profile.voyage.is_empty():
		model.restore(profile.voyage)
		table.chart.strokes=profile.ink.duplicate()
		table.chart.notes.assign(profile.notes)
		settlement_seen=model.result.get("banked",false)
	refresh(true)
	if "--ui-smoke" in OS.get_cmdline_user_args(): ui_smoke.call_deferred()
	else: show_title()

func _draw() -> void:
	draw_rect(Rect2(0,0,1440,960),Color("121d1d"))
	for i in range(36):
		draw_line(Vector2(i*41,0),Vector2(i*41+19,960),Color(0.35,0.30,0.22,0.045),2)
	draw_line(Vector2(28,77),Vector2(1412,77),Color("554d39"),1)
	draw_line(Vector2(28,718),Vector2(1412,718),Color("554d39"),1)

func style(color: Color,border: Color=Color("596052"),radius: int=6) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=color
	s.border_color=border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left=14
	s.content_margin_right=14
	s.content_margin_top=10
	s.content_margin_bottom=10
	return s

func label(text: String,pos: Vector2,dimensions: Vector2,font_size: int=17,color: Color=CREAM,parent: Node=self) -> Label:
	var l:=Label.new()
	l.position=pos
	l.size=dimensions
	l.text=text
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func button(text: String,callback: Callable,pos: Vector2,dimensions: Vector2,parent: Node=self,primary: bool=false) -> Button:
	var b:=Button.new()
	b.position=pos
	b.size=dimensions
	b.text=text
	b.add_theme_stylebox_override("normal",style(Color("76613e") if primary else Color("263a35"),GOLD if primary else Color("546052")))
	b.add_theme_stylebox_override("hover",style(Color("486251"),GOLD))
	b.add_theme_stylebox_override("pressed",style(Color("8b754c"),GOLD))
	b.add_theme_stylebox_override("disabled",style(Color("202c29"),Color("34433b")))
	b.add_theme_color_override("font_color",CREAM)
	b.add_theme_color_override("font_disabled_color",Color("6e7b6d"))
	b.add_theme_font_size_override("font_size",16)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func art(kind: String,pos: Vector2,dimensions: Vector2,parent: Node) -> NauticalArt:
	var a:=Art.new()
	a.kind=kind
	a.position=pos
	a.size=dimensions
	parent.add_child(a)
	return a

func build_ui() -> void:
	label("咸得要死",Vector2(30,12),Vector2(220,44),31)
	label("失踪船长的星盘  /  航海篇",Vector2(219,23),Vector2(400,30),15,GOLD)
	phase_label=label("",Vector2(590,20),Vector2(310,36),20)
	button("航海日志",show_journal,Vector2(1000,21),Vector2(110,36))
	button("规则",show_help,Vector2(1120,21),Vector2(80,36))
	button("声音",func(): var muted:=sound.toggle(); notify("声音已关闭" if muted else "声音已开启"),Vector2(1210,21),Vector2(80,36))
	button("船长室",show_title,Vector2(1300,21),Vector2(110,36))
	table=Table.new()
	table.position=Vector2(14,131)
	table.size=Vector2(1016,530)
	add_child(table)
	var titles:=["航点","手绘航路","墨笔","注记"]
	var ids:=["waypoint","route","ink","mark"]
	for i in range(4):
		var id:String=ids[i]
		var b:=button(titles[i],func(): set_tool(id),Vector2(32+i*112,92),Vector2(104,34))
		b.set_meta("tool",id)
		tool_buttons.append(b)
	button("撤销",undo_ink,Vector2(488,92),Vector2(75,34))
	button("重画航线",func(): model.set_route([]),Vector2(573,92),Vector2(112,34))
	button("导出图纸",export_chart,Vector2(695,92),Vector2(112,34))
	note_input=LineEdit.new()
	note_input.position=Vector2(817,92)
	note_input.size=Vector2(200,34)
	note_input.placeholder_text="注记内容…"
	note_input.max_length=24
	note_input.visible=false
	add_child(note_input)
	hint=label("",Vector2(35,665),Vector2(970,42),15,GOLD)
	var panel:=Panel.new()
	panel.position=Vector2(1042,92)
	panel.size=Vector2(370,602)
	panel.add_theme_stylebox_override("panel",style(Color("20312d")))
	add_child(panel)
	stat_label=label("",Vector2(1060,108),Vector2(334,60),19)
	side_art=art("harbor",Vector2(1060,180),Vector2(334,155),self)
	objective=label("",Vector2(1060,348),Vector2(334,118),17)
	detail=label("",Vector2(1060,468),Vector2(334,62),14,Color("b3c1aa"))
	advance_button=button("扬帆启航",advance,Vector2(1060,543),Vector2(334,48),self,true)
	return_button=button("规划返港",func(): model.return_to_port(),Vector2(1060,604),Vector2(160,38))
	dock_button=button("靠港结算",func(): model.dock(),Vector2(1230,604),Vector2(164,38))
	port_button=button("船员与赞助",show_port,Vector2(1060,604),Vector2(334,38))
	explore_button=button("察看近岸",visit_again,Vector2(1060,650),Vector2(334,31))
	toast=label("",Vector2(190,142),Vector2(710,44),23,Color("f2ce8c"))
	toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	toast.z_index=40
	label("船员技能 · 冷却回手",Vector2(35,727),Vector2(600,26),14,GOLD)
	deck_count=label("",Vector2(727,727),Vector2(680,26),14,GOLD)
	card_layer=Control.new()
	card_layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(card_layer)
	label("点击卡牌或拖到海图上出牌  ·  空格结束回合  ·  Esc 暂停  ·  F11 全屏",Vector2(35,935),Vector2(1040,24),12,Color("88998a"))
	combat_layer=Control.new()
	combat_layer.position=Vector2(38,169)
	combat_layer.size=Vector2(967,470)
	combat_layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(combat_layer)
	var frame:=Panel.new()
	frame.size=combat_layer.size
	frame.add_theme_stylebox_override("panel",style(Color("172a2d"),GOLD,10))
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	combat_layer.add_child(frame)
	battle_art=art("pirates",Vector2(15,15),Vector2(937,300),combat_layer)
	battle_title=label("",Vector2(30,326),Vector2(580,36),27,CREAM,combat_layer)
	battle_hp=ProgressBar.new()
	battle_hp.position=Vector2(30,374)
	battle_hp.size=Vector2(560,16)
	battle_hp.show_percentage=false
	battle_hp.add_theme_stylebox_override("background",style(Color("0e1b1e")))
	battle_hp.add_theme_stylebox_override("fill",style(Color("a25845"),Color("a25845")))
	combat_layer.add_child(battle_hp)
	battle_intent=label("",Vector2(622,327),Vector2(320,118),20,GOLD,combat_layer)
	label("拖入卡牌应对威胁，或点击手牌。",Vector2(32,411),Vector2(570,32),16,Color("91a69d"),combat_layer)

func new_model() -> void:
	model=Model.new(1731+int(profile.get("serial",0))*137)
	model.upgrades=profile.upgrades.duplicate()
	model.crew=crew_choice
	model.changed.connect(func(): refresh(); save_game())
	model.feedback.connect(on_feedback)

func refresh(instant: bool=false) -> void:
	table.show_data(model.chart_data(),instant)
	var planning:=model.phase=="planning"
	var sailing:=model.phase=="sailing"
	var battle:=model.phase=="battle"
	phase_label.text="港口 · 出发之前" if planning else ("遭遇 · 第 %d 回合"%model.battle_round if battle else "航海第 %02d 日 · %s"%[model.turn,model.weather])
	if model.phase=="ended": phase_label.text="航次结束 · 图纸归档"
	stat_label.text="船体 %d/%d    补给 %d\n货物 %d    行动 %d / 3"%[model.hull,model.max_hull,model.supplies,model.cargo,model.ap]
	if planning: stat_label.text="归潮港 · 小船也能去远方\n船厂积蓄  %d 银币"%int(profile.coins)
	objective.text="[ %s ] 找到钟鸣礁\n[ %s ] 发现双峰岛\n[ %s ] 夺回船长的星盘\n[ %s ] 带着战利品返港"%["✓" if model.discoveries.has("bell") else " ","✓" if model.discoveries.has("island") else " ","✓" if model.has_astrolabe else " ","✓" if model.result.get("success",false) else " "]
	if battle:
		objective.text="防护  %d     瞄准  %d\n削弱敌方攻击  %d\n港口庇护剩余  %d 次\n%s"%[model.block,model.aim,model.weak,model.harbor_charges,"用防护与调帆熬过风暴。" if model.encounter=="storm" else "先瞄准或削弱，再进行攻击。"]
	detail.text="酒馆传闻：东北的钟鸣礁留着线索。\n先选船员，再在纸上画出航路。" if planning else model.last_measurement
	if model.has_astrolabe and sailing: detail.text="星盘已入舱。返港保住它，可额外获得 10 银币。"
	side_art.kind="harbor" if planning else (model.encounter if battle else ("storm" if model.weather=="阴雨" else "sea"))
	advance_button.text="扬帆启航 →" if planning else ("结束应对 · 敌方行动" if battle else "结束回合 · 航行 →")
	advance_button.disabled=(planning and model.route.is_empty()) or model.phase not in ["planning","sailing","battle"]
	port_button.visible=planning
	return_button.visible=not planning
	dock_button.visible=not planning
	return_button.text="紧急撤退" if battle else "规划返港"
	# Replace connection only when phase changes through one shared handler.
	for connection in return_button.pressed.get_connections():
		return_button.pressed.disconnect(connection.callable)
	return_button.pressed.connect(func():
		if model.phase=="battle": model.escape()
		else: model.return_to_port())
	return_button.disabled=model.phase not in ["battle","sailing"]
	dock_button.disabled=not model.can_dock()
	explore_button.visible=sailing
	explore_button.disabled=nearby_site()==""
	hint.text={"waypoint":"在纸面点击追加航点。船标沿这条计划航线移动，洋流却未必答应。","route":"按住左键绘制航路，松开替换原路线。海上也能改道。","ink":"画出你相信的岸线。测量会修正船位，但不会替你改掉旧墨迹。","mark":"在右侧输入名称，再点击纸面标记。你可以给发现取自己的名字。"}[tool]
	if sailing and model.route_index>=model.route.size(): hint.text="推算已到末航点：先测量判断船位，再追加航点或规划返港。"
	if battle: hint.text="撤退会消耗 2 补给、1 货物并承受 2 伤害。活着带回去才算数。"
	combat_layer.visible=battle
	if battle:
		battle_art.kind=model.encounter
		battle_title.text="%s    %d / %d"%[model.enemy.name,maxi(0,int(model.enemy.hp)),model.enemy.max_hp]
		battle_hp.max_value=model.enemy.max_hp
		battle_hp.value=maxi(0,int(model.enemy.hp))
		battle_intent.text="下一步意图\n%d 伤害 → 你的船\n当前可抵消 %d"%[model.enemy.intent,model.block+model.weak]
	rebuild_cards()
	if model.phase=="event" and modal_key!="event:"+model.event_id: show_event.call_deferred()
	elif model.phase=="reward" and modal_key!="reward": show_reward.call_deferred()
	elif model.phase=="ended":
		bank_result()
		if not settlement_seen:
			settlement_seen=true
			show_result.call_deferred()

func rebuild_cards() -> void:
	for child in card_layer.get_children():
		card_layer.remove_child(child)
		child.queue_free()
	var basics: Array[String]=model.basic_ids()
	for i in range(5): make_card(basics[i],Vector2(35+i*138,755),card_layer)
	for i in range(model.hand.size()): make_card(model.hand[i],Vector2(727+i*138,755),card_layer)
	deck_count.text="航次牌组 · 抽牌 %d / 弃牌 %d / 消耗 %d"%[model.draw_pile.size(),model.discard_pile.size(),model.exhausted.size()]
	if model.phase=="planning":
		label("启航后抽取 5 张手牌。\n经历遭遇，选择新牌，组成这一航次的打法。",Vector2(752,790),Vector2(620,90),20,Color("839b8c"),card_layer)

func make_card(id: String,pos: Vector2,parent: Node,reward: bool=false) -> VoyageCard:
	var c:=Card.new()
	c.id=id
	c.data=Model.CARDS[id]
	c.reason="" if reward else model.card_reason(id)
	c.position=pos
	c.home=pos
	parent.add_child(c)
	if not reward: c.requested.connect(card_request)
	return c

func card_request(id: String,drop: Vector2,dragged: bool) -> void:
	if modal_layer!=null or table.busy: return
	if dragged and not Rect2(20,130,1010,535).has_point(drop):
		notify("把卡牌拖到海图中央，或直接点击出牌。")
		return
	var reason:=model.card_reason(id)
	if reason!="": notify(reason); return
	model.play_card(id)

func advance() -> void:
	if table.busy or modal_layer!=null or drawing: return
	if model.phase=="planning":
		model.start(crew_choice,sponsor_choice)
	else: model.advance()

func nearby_site() -> String:
	return model.nearby_site()

func visit_again() -> void:
	model.revisit_site()

func on_feedback(kind: String,message: String) -> void:
	sound.play(kind)
	notify(message)
	if kind in ["cannon","damage"]:
		var shake:=create_tween()
		var original:=table.position
		shake.tween_property(table,"position",original+Vector2(5,-3),0.05)
		shake.tween_property(table,"position",original-Vector2(4,1),0.06)
		shake.tween_property(table,"position",original,0.09)

func notify(message: String) -> void:
	toast.text=message
	toast.modulate.a=1
	toast_age=0

func _process(delta: float) -> void:
	clock+=delta
	toast_age+=delta
	if toast_age>2.8: toast.modulate.a=maxf(0,1-(toast_age-2.8))

func save_game() -> void:
	if not model or not table: return
	profile.crew_choice=crew_choice
	profile.sponsor_choice=sponsor_choice
	profile.ink_history=ink_history.duplicate()
	profile.voyage=model.snapshot()
	profile.ink=table.chart.strokes.duplicate()
	profile.notes=table.chart.notes.duplicate(true)
	saved_ok=Store.write(profile,profile_path)==OK
	if not saved_ok: notify("自动保存失败：请检查用户目录权限。")

func bank_result() -> void:
	if model.result.get("banked",false): return
	model.result.banked=true
	profile.coins+=int(model.result.coins)
	profile.history.append({"result":model.result.duplicate(),"chart":model.chart_data(),"ink":table.chart.strokes.duplicate(),"notes":table.chart.notes.duplicate(true)})
	if profile.history.size()>12: profile.history.pop_front()
	save_game()

func close_modal() -> void:
	if modal_layer:
		modal_layer.queue_free()
		modal_layer=null
	modal_key=""

func modal(title: String,key: String,dimensions: Vector2=Vector2(1020,730)) -> Control:
	close_modal()
	modal_key=key
	modal_layer=Control.new()
	modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_layer.z_index=60
	add_child(modal_layer)
	var dim:=ColorRect.new()
	dim.color=Color(0.02,0.06,0.06,0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(dim)
	var box:=Panel.new()
	box.size=dimensions
	box.position=(Vector2(1440,960)-dimensions)/2
	box.add_theme_stylebox_override("panel",style(Color("20352f"),GOLD,12))
	modal_layer.add_child(box)
	label(title,Vector2(28,18),Vector2(dimensions.x-56,50),29,GOLD,box)
	return box

func show_title() -> void:
	save_game()
	var box:=modal("咸得要死  ·  SALTY AS THE SEA","title")
	art("harbor",Vector2(28,80),Vector2(964,305),box)
	label("第一章：失踪船长的星盘",Vector2(42,405),Vector2(920,45),29,CREAM,box)
	label("白鹭号失踪之后，只留下一张没有画完的海图。\n你有一艘小船、一群不太靠谱的船员，还有足够撑起一次远航的补给。\n这次，带点什么回来。",Vector2(42,463),Vector2(930,112),20,Color("b3c4ae"),box)
	button("继续航次" if model.phase!="planning" else "出港准备",resume_game,Vector2(42,608),Vector2(286,54),box,true)
	button("新的航次",confirm_new,Vector2(350,608),Vector2(200,54),box)
	button("航海档案",show_archive,Vector2(570,608),Vector2(200,54),box)
	button("游戏规则",show_help,Vector2(790,608),Vector2(184,54),box)
	label("自动保存已开启 · 港口积蓄 %d 银币 · 已记录 %d 次航行"%[int(profile.coins),profile.history.size()],Vector2(42,682),Vector2(930,26),14,GOLD,box)

func resume_game() -> void:
	close_modal()
	if model.phase=="planning": show_port()
	elif model.phase=="ended": show_result()
	else: refresh()

func show_port() -> void:
	if model.phase!="planning": return
	var box:=modal("归潮港  /  你的船还在等你","port",Vector2(1080,780))
	art("harbor",Vector2(28,79),Vector2(300,266),box)
	label("母亲的祝福",Vector2(43,367),Vector2(270,34),23,GOLD,box)
	label("「别逞强。活着回来。」\n\n每次启航获得一张祝福卡；港口庇护抵消前两次伤害各 2 点。\n\n制图师：带回两处发现。\n商会：带回至少 8 货物。",Vector2(43,413),Vector2(270,240),18,CREAM,box)
	label("招募船员 · 决定你的手段",Vector2(360,85),Vector2(670,35),21,GOLD,box)
	var crews:=[["navigator","领航员","精准测量 ±8\n初始星图\n观星积累瞄准"],["guard","炮手","船体 24\n基础炮击 6\n号令：防护与瞄准"],["trader","打捞手","船体 20\n打捞额外货物\n审时：抽牌与交涉"]]
	for i in range(3):
		var id:String=crews[i][0]
		button(("✓ " if crew_choice==id else "")+crews[i][1]+"\n\n"+crews[i][2],func(): crew_choice=id; model.crew=id; save_game(); show_port(),Vector2(360+i*226,132),Vector2(212,157),box,crew_choice==id)
	label("接受赞助 · 货物与发现都可以换来未来",Vector2(360,311),Vector2(670,35),21,GOLD,box)
	button(("✓ " if sponsor_choice=="chart" else "")+"制图师协会\n额外罗盘 · 发现 2 处，奖励 5 银币",func(): sponsor_choice="chart"; save_game(); show_port(),Vector2(360,355),Vector2(325,80),box,sponsor_choice=="chart")
	button(("✓ " if sponsor_choice=="salvage" else "")+"远洋商会\n补给 +4 · 带回 8 货物，奖励 5 银币",func(): sponsor_choice="salvage"; save_game(); show_port(),Vector2(701,355),Vector2(325,80),box,sponsor_choice=="salvage")
	label("修船厂 · 银币 %d"%int(profile.coins),Vector2(360,458),Vector2(660,35),21,GOLD,box)
	var types:=[["hull","加固船壳","最大船体 +3"],["hold","扩充货舱","初始补给 +3"],["sextant","校准六分仪","测量误差 -2"]]
	for i in range(3):
		var id:String=types[i][0]
		var level:=int(profile.upgrades[id])
		var price:=8+level*6
		var b:=button("%s  %d/3\n%s\n%s"%[types[i][1],level,types[i][2],"已满级" if level>=3 else "%d 银币"%price],func():
			if Store.buy(profile,id):
				model.upgrades=profile.upgrades.duplicate()
				save_game()
				show_port(),Vector2(360+i*226,505),Vector2(212,112),box)
		b.disabled=level>=3 or int(profile.coins)<price
	button("去海图上规划航线 →",func(): close_modal(); refresh(),Vector2(360,672),Vector2(666,56),box,true)

func show_event() -> void:
	if table.busy:
		await get_tree().create_timer(0.7).timeout
	if model.phase!="event" or modal_key=="event:"+model.event_id: return
	var entry:Dictionary=Model.EVENTS[model.event_id]
	var box:=modal(entry.title,"event:"+model.event_id,Vector2(1000,760))
	art(entry.art,Vector2(28,83),Vector2(944,270),box)
	label(entry.text,Vector2(40,375),Vector2(920,110),21,CREAM,box)
	for i in range(3):
		var choice:=i
		var reason:=model.option_reason(i)
		var b:=button(str(entry.options[i])+("  /  "+reason if reason!="" else ""),func(): close_modal(); model.choose_event(choice),Vector2(40,505+i*68),Vector2(920,54),box,i==0)
		b.disabled=reason!=""

func show_reward() -> void:
	if model.phase!="reward": return
	var box:=modal("留下这段经历，成为下一次的本事","reward",Vector2(870,560))
	label("选择 1 张牌加入本航次牌组。新牌进入弃牌堆，下次洗牌时可以抽到。",Vector2(35,88),Vector2(800,60),18,CREAM,box)
	for i in range(model.reward_options.size()):
		var index:=i
		var id:=model.reward_options[i]
		var c:=make_card(id,Vector2(95+i*240,179),box,true)
		c.scale=Vector2(1.35,1.35)
		c.requested.connect(func(_id: String,_drop: Vector2,_drag: bool): close_modal(); model.choose_reward(index))
		button("选择这张牌",func(): close_modal(); model.choose_reward(index),Vector2(75+i*240,457),Vector2(190,48),box,true)

func show_result() -> void:
	if model.phase!="ended": return
	bank_result()
	var r:=model.result
	var title:="你把星盘带回来了" if r.astrolabe else ("平安归航" if r.success else "海没有归还一切")
	var box:=modal(title,"result")
	art("harbor" if r.success else "storm",Vector2(28,80),Vector2(964,230),box)
	label(r.reason,Vector2(40,331),Vector2(930,35),23,CREAM,box)
	label("%d 日航行    %d 处发现    %d 次测量    %d 场遭遇\n\n带回货物  %d      委托奖励  %d      星盘奖励  %d\n\n本次入账  %d 银币    ·    船厂积蓄  %d 银币"%[r.turns,r.discoveries,r.measurements,r.encounters,r.cargo,r.bonus,10 if r.astrolabe else 0,r.coins,int(profile.coins)],Vector2(40,383),Vector2(930,176),22,GOLD,box)
	label("图纸和航次已自动归档。回港后可以加固船壳、扩充货舱，或者提高测量精度。",Vector2(40,571),Vector2(930,55),17,Color("b6c3aa"),box)
	button("回看海图",close_modal,Vector2(40,648),Vector2(200,48),box)
	button("导出航海图",export_chart,Vector2(261,648),Vector2(225,48),box)
	button("回港整备下一航次",start_new,Vector2(508,648),Vector2(470,48),box,true)

func confirm_new() -> void:
	if model.phase in ["planning","ended"]: start_new(); return
	var box:=modal("放弃这次航行？","confirm",Vector2(780,400))
	label("未结算的货物和星盘不会带回港口。\n你可以关闭游戏，之后从自动保存的航次继续。",Vector2(40,100),Vector2(700,140),22,CREAM,box)
	button("继续当前航次",func(): close_modal(); refresh(),Vector2(40,285),Vector2(325,58),box,true)
	button("放弃并回港",start_new,Vector2(390,285),Vector2(345,58),box)

func start_new() -> void:
	close_modal()
	profile.serial=int(profile.get("serial",0))+1
	new_model()
	settlement_seen=false
	table.chart.strokes.clear()
	table.chart.notes.clear()
	ink_history.clear()
	table.chart.active_stroke.clear()
	table.chart.preview_route.clear()
	drawing=false
	refresh(true)
	save_game()
	show_port()

func show_journal() -> void:
	var box:=modal("航海日志 / 这一次的故事","journal")
	var text:=RichTextLabel.new()
	text.position=Vector2(35,86)
	text.size=Vector2(950,540)
	text.text="\n\n".join(model.logs)
	text.add_theme_font_size_override("normal_font_size",19)
	text.scroll_following=true
	box.add_child(text)
	button("回到当前航次",func(): close_modal(); refresh(),Vector2(35,649),Vector2(950,48),box,true)

func show_archive() -> void:
	var box:=modal("航海档案 / 留下的图纸","archive")
	if profile.history.is_empty():
		label("还没有航次记录。完成远航后，图纸会留在这里。",Vector2(40,110),Vector2(920,100),23,CREAM,box)
	else:
		var scroll:=ScrollContainer.new()
		scroll.position=Vector2(35,90)
		scroll.size=Vector2(950,535)
		box.add_child(scroll)
		var column:=VBoxContainer.new()
		column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation",12)
		scroll.add_child(column)
		for i in range(profile.history.size()-1,-1,-1):
			var index:=i
			var r:Dictionary=profile.history[i].result
			var b:=button("航次 %d · %s\n%d 日 / %d 处发现 / %d 银币 / %s\n查看当时的海图 →"%[i+1,r.reason,r.turns,r.discoveries,r.coins,"带回星盘" if r.astrolabe else "星盘仍在海上"],func(): show_archive_chart(index),Vector2.ZERO,Vector2(920,115),column)
			b.custom_minimum_size=Vector2(920,115)
	button("回船长室",show_title,Vector2(35,649),Vector2(950,48),box,true)

func show_archive_chart(index: int) -> void:
	var entry:Dictionary=profile.history[index]
	var box:=modal("航次 %d / 当时相信的世界"%(index+1),"old_chart",Vector2(1080,800))
	var view:=SubViewport.new()
	view.size=Vector2i(1000,650)
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	box.add_child(view)
	var old_chart:=preload("res://scripts/chart.gd").new()
	old_chart.data=entry.chart.duplicate(true)
	old_chart.strokes=entry.ink.duplicate()
	old_chart.notes.assign(entry.notes)
	view.add_child(old_chart)
	var display:=TextureRect.new()
	display.position=Vector2(40,85)
	display.size=Vector2(1000,610)
	display.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	display.texture=view.get_texture()
	box.add_child(display)
	button("返回档案",show_archive,Vector2(40,720),Vector2(300,48),box)
	var carry:=button("把旧图的笔记带入新航次",func():
		for stroke in entry.ink: table.chart.strokes.append(stroke.duplicate())
		for note in entry.notes: table.chart.notes.append(note.duplicate())
		for mark in entry.chart.marks: table.chart.notes.append({"pos":mark.pos,"text":"旧图·"+str(mark.name)})
		table.chart.queue_redraw()
		close_modal()
		save_game()
		notify("旧图记忆已落笔。它依旧可能有误。"),Vector2(365,720),Vector2(675,48),box,true)
	carry.disabled=model.phase!="planning"

func show_help() -> void:
	var box:=modal("船长须知","help")
	label("1  出港：选船员和赞助，在海图上点击航点或拖出航路。钟鸣礁在东北，那里有星盘的线索。\n\n2  航行：每回合 3 行动点，手牌每回合重新抽取。船标是推算；洋流只影响真正的位置。观星只修正纬度，近岸测绘与罗盘估计经纬度。\n\n3  遭遇：先看敌方意图。防护抵挡伤害；瞄准提高下次攻击；链弹削弱之后接跳帮可以打出高伤害。风暴要靠固索和调帆脱险。\n\n4  发现：地貌进入目视范围才会落笔；落笔依旧可能有误。用墨笔和注记记录自己的判断。探索的选择和战利品会改变你的牌组。\n\n5  归航：有命带回去才是战利品。规划返港不是传送；真正接近港口才能结算。船体或补给耗尽会失去货物，但完成的图纸仍会归档。",Vector2(40,96),Vector2(940,520),21,CREAM,box)
	button("记住了，回到航次",func(): close_modal(); refresh(),Vector2(40,648),Vector2(940,50),box,true)

func set_tool(id: String) -> void:
	tool=id
	note_input.visible=id=="mark"
	for b in tool_buttons: b.modulate=Color("e5bd79") if b.get_meta("tool")==id else Color.WHITE
	refresh()

func _input(event: InputEvent) -> void:
	if model==null: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F11:
			get_window().mode=Window.MODE_WINDOWED if get_window().mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			return
		if event.keycode==KEY_ESCAPE:
			if modal_layer: close_modal(); refresh()
			else: show_title()
			return
		if event.keycode==KEY_SPACE and not note_input.has_focus(): advance(); return
	if modal_layer!=null or model.phase not in ["planning","sailing"] or table.busy: return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if not event.pressed and drawing:
			drawing=false
			if tool=="ink" and table.chart.active_stroke.size()>1:
				table.chart.strokes.append(table.chart.active_stroke.duplicate())
				ink_history.append("stroke")
			elif tool=="route" and table.chart.preview_route.size()>1:
				var points:Array[Vector2]=[]
				for p in table.chart.preview_route:
					if points.is_empty() or points.back().distance_to(p)>40: points.append(p)
				points.append(table.chart.preview_route[-1])
				model.set_route(points)
			table.chart.active_stroke.clear()
			table.chart.preview_route.clear()
			table.chart.queue_redraw()
			save_game()
			return
		if not event.pressed or not table.get_global_rect().has_point(event.position): return
		var p:=table.pick(event.position)
		if not Rect2(28,28,944,594).has_point(p): return
		match tool:
			"waypoint": model.add_waypoint(p)
			"mark":
				table.chart.notes.append({"pos":p,"text":note_input.text if note_input.text!="" else "疑似地标"})
				ink_history.append("note")
				table.chart.queue_redraw()
				save_game()
			"ink","route":
				drawing=true
				if tool=="ink": table.chart.active_stroke=PackedVector2Array([p])
				else: table.chart.preview_route=PackedVector2Array([model.estimate,p])
	elif event is InputEventMouseMotion and drawing:
		var p:=table.pick(event.position)
		if Rect2(28,28,944,594).has_point(p):
			if tool=="ink": table.chart.active_stroke.append(p)
			else: table.chart.preview_route.append(p)
			table.chart.queue_redraw()

func undo_ink() -> void:
	if modal_layer or model.phase not in ["planning","sailing"]: return
	if not ink_history.is_empty():
		if ink_history.pop_back()=="note": table.chart.notes.pop_back()
		else: table.chart.strokes.pop_back()
	table.chart.queue_redraw()
	save_game()

func export_chart() -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://charts")
	var base:="user://charts/voyage_v2_"+str(Time.get_unix_time_from_system()).replace(".","_")
	var err:=table.chart_view.get_texture().get_image().save_png(base+".png")
	var file:=FileAccess.open(base+".json",FileAccess.WRITE)
	if err!=OK or not file: notify("导出失败：用户目录无法写入。"); return
	file.store_string(JSON.stringify(Store.encode({"result":model.result,"chart":model.chart_data(),"ink":table.chart.strokes,"notes":table.chart.notes,"logs":model.logs}),"\t"))
	notify("已导出图纸 · "+ProjectSettings.globalize_path(base+".png"))
	if not test_mode: OS.shell_open(ProjectSettings.globalize_path("user://charts"))

func ui_smoke() -> void:
	await get_tree().process_frame
	model.set_route([Vector2(390,290),Vector2(640,220)])
	model.start("navigator","chart")
	await get_tree().create_timer(0.9).timeout
	for i in range(5):
		if model.phase=="sailing": model.advance()
		elif model.phase=="event": model.choose_event(0)
		elif model.phase=="battle": model.escape()
		elif model.phase=="reward": model.choose_reward(0)
		close_modal()
		await get_tree().create_timer(0.7).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/salty-v2-voyage.png")
	close_modal()
	model.begin_battle("kraken")
	model.changed.emit()
	await get_tree().create_timer(0.8).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/salty-v2-battle.png")
	model.enemy.hp=1
	model.ap=3
	model.cooldowns.clear()
	model.play_card("fight")
	await get_tree().create_timer(0.6).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/salty-v2-reward.png")
	close_modal()
	model.choose_reward(0)
	model.turn=20
	model.actual=Model.PORT
	model.dock()
	await get_tree().create_timer(0.6).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/salty-v2-result.png")
		await export_chart()
	var coins:int=profile.coins
	bank_result()
	if profile.coins!=coins: printerr("Duplicate settlement"); get_tree().quit(1); return
	close_modal()
	show_archive_chart(profile.history.size()-1)
	await get_tree().create_timer(0.4).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/salty-v2-archive.png")
	close_modal()
	start_new()
	await get_tree().create_timer(0.5).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/salty-v2-port.png")
	if not saved_ok: get_tree().quit(1); return
	sound.stop_all()
	await get_tree().create_timer(0.25).timeout
	print("UI_SMOKE_OK v2: voyage, battle, reward, settlement, export, port, autosave")
	get_tree().quit()
