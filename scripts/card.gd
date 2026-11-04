class_name VoyageCard
extends Control
signal requested(id: String, drop: Vector2, dragged: bool)
const Art = preload("res://scripts/nautical_art.gd")
const FONT = preload("res://assets/fonts/NotoSansSC.ttf")
var id := ""
var data := {}
var reason := ""
var home := Vector2.ZERO
var dragging := false
var moved := false
var press_pos := Vector2.ZERO
var hover := false
var selected := false
var intro := 0.0
var lift := 0.0
func _ready() -> void:
	custom_minimum_size=Vector2(132,182)
	size=Vector2(132,182)
	pivot_offset=size/2
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func(): hover=true; z_index=8; queue_redraw())
	mouse_exited.connect(func():
		hover=false
		if not dragging: z_index=0
		queue_redraw())
	tooltip_text=data.get("desc","")+ ("\n"+reason if reason!="" else "\n点击出牌，或拖到桌面中央")
func _process(delta: float) -> void:
	var target:=1.06 if hover or dragging else 1.0
	scale=scale.lerp(Vector2.ONE*target,minf(1,delta*16))
	rotation=lerp_angle(rotation,0.035 if dragging else 0.0,minf(1,delta*12))

func _draw() -> void:
	var ink:=Color("263b3b")
	var paper:=Color("dfd0a7") if reason=="" else Color("929784")
	var border:=Color("d4ad65") if hover or selected else Color("6c745f")
	draw_style_box(box(Color(0,0,0,0.4),Color.TRANSPARENT),Rect2(5,6,132,182))
	draw_style_box(box(paper,border),Rect2(Vector2.ZERO,size))
	draw_rect(Rect2(6,6,120,170),Color("8e8e73"),false,0.6)
	var accent:=Color("744e43") if data.get("type","") in ["战斗","稀有"] else Color("41685d")
	draw_rect(Rect2(7,7,118,23),accent)
	draw_string(FONT,Vector2(14,23),data.get("type","手牌"),HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("f2dfb7"))
	draw_circle(Vector2(115,19),14,Color("253e39"))
	draw_string(FONT,Vector2(110,25),str(data.get("cost",1)),HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("efc776"))
	Art.icon(self,data.get("icon","anchor"),Vector2(66,62),21,ink)
	draw_string(FONT,Vector2(10,103),data.get("title",""),HORIZONTAL_ALIGNMENT_CENTER,112,15,ink)
	var desc:String=data.get("desc","")
	var lines:=PackedStringArray()
	while desc.length()>0:
		lines.append(desc.left(10))
		desc=desc.substr(10)
	for i in range(mini(4,lines.size())):
		draw_string(FONT,Vector2(11,121+i*13),lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,11,ink)
	if reason!="":
		draw_rect(Rect2(7,160,118,16),Color("465449"))
		draw_string(FONT,Vector2(9,173),reason,HORIZONTAL_ALIGNMENT_CENTER,114,10,Color("e3dabd"))
func box(color: Color,border: Color) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=color
	s.border_color=border
	s.set_border_width_all(2)
	s.set_corner_radius_all(7)
	return s
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		dragging=true
		moved=false
		press_pos=get_global_mouse_position()
		home=position
		z_index=30
		accept_event()
func _input(event: InputEvent) -> void:
	if not dragging: return
	if event is InputEventMouseMotion:
		var delta:=get_global_mouse_position()-press_pos
		if delta.length()>9: moved=true
		if moved: position=home+delta
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		dragging=false
		var drop:=get_global_mouse_position()
		position=home
		z_index=0
		requested.emit(id,drop,moved)
		queue_redraw()
