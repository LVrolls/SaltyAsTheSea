class_name NauticalArt
extends Control
## Procedural nautical illustration: no world coordinates, only event mood.
var kind := "harbor"
var clock := 0.0
var animated := true
const GOLD := Color("d9b77a")
const INK := Color("182e32")
func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_contents=true
func _process(delta: float) -> void:
	if animated:
		clock+=delta
		queue_redraw()
func _draw() -> void:
	var s:=size
	var night := kind in ["storm","kraken","fog"]
	draw_rect(Rect2(Vector2.ZERO,s),Color("14272c") if night else Color("334e53"))
	for i in range(15):
		var y:=float(i)/15*s.y
		draw_rect(Rect2(0,y,s.x,s.y/15+1),Color(0.08,0.15,0.17,float(i)/22))
	var moon:=Vector2(s.x*0.77,s.y*0.22)
	draw_circle(moon, s.y*0.13,Color("a99b78") if night else Color("dfbe82"))
	draw_circle(moon+Vector2(7,2),s.y*0.12,Color("243b40") if night else Color("334e53"))
	for i in range(19):
		var x:=fmod(i*73.9+19,s.x)
		var y:=fmod(i*19.7+12,s.y*0.45)
		draw_circle(Vector2(x,y),1.1,Color(0.9,0.83,0.65,0.35+sin(clock+i)*0.2))
	if kind in ["island","bell","harbor","wreck"]:
		var coastline:=PackedVector2Array([Vector2(0,s.y*0.72),Vector2(s.x*0.14,s.y*0.65),Vector2(s.x*0.28,s.y*0.70),Vector2(s.x*0.50,s.y*0.48),Vector2(s.x*0.62,s.y*0.65),Vector2(s.x*0.73,s.y*0.4),Vector2(s.x,s.y*0.73),Vector2(s.x,s.y),Vector2(0,s.y)])
		draw_colored_polygon(coastline,Color("1a3033"))
	if kind in ["bell","harbor"]:
		var x:=s.x*0.6
		draw_colored_polygon(PackedVector2Array([Vector2(x-20,s.y*0.73),Vector2(x-13,s.y*0.28),Vector2(x+12,s.y*0.28),Vector2(x+21,s.y*0.73)]),Color("0c2025"))
		draw_rect(Rect2(x-12,s.y*0.34,24,9),GOLD)
		draw_colored_polygon(PackedVector2Array([Vector2(x-24,s.y*0.28),Vector2(x,s.y*0.18),Vector2(x+24,s.y*0.28)]),Color("12262c"))
		if kind=="harbor":
			for i in range(5):
				draw_rect(Rect2(20+i*30,s.y*0.67-i%2*14,25,38),Color("14292b"))
	if kind=="kraken":
		for i in range(5):
			var points:=PackedVector2Array()
			for j in range(24):
				var t:=j/23.0
				points.append(Vector2(s.x*(0.48+i*0.08)+sin(t*5+i+clock)*s.x*0.05,s.y*(0.87-t*0.55)))
			draw_polyline(points,Color("101e25"),14-i,true)
			draw_polyline(points,Color("52716b"),2,true)
	if kind=="storm":
		for i in range(32):
			var p:=Vector2(fmod(i*43+clock*160,s.x),fmod(i*61+clock*230,s.y))
			draw_line(p,p+Vector2(-12,25),Color(0.65,0.77,0.77,0.35),1)
		if fmod(clock,4.0)<0.16:
			draw_polyline(PackedVector2Array([Vector2(s.x*0.7,0),Vector2(s.x*0.6,s.y*0.3),Vector2(s.x*0.69,s.y*0.26),Vector2(s.x*0.56,s.y*0.55)]),GOLD,3,true)
	for layer in range(5):
		var points:=PackedVector2Array()
		for i in range(65):
			var x:=s.x*i/64.0
			var y:=s.y*(0.69+layer*0.065)+sin(i*0.3+clock*(0.8+layer*0.2)+layer)*4
			points.append(Vector2(x,y))
		draw_polyline(points,Color(0.35,0.56,0.57,0.3+layer*0.08),1.5,true)
	if kind in ["pirates","merchant","sea","storm","kraken","wreck"]:
		draw_ship(self,Vector2(s.x*0.32,s.y*0.70+sin(clock*1.5)*3),s.y/200.0,Color("d5c69e"),false)
		if kind=="pirates": draw_ship(self,Vector2(s.x*0.77,s.y*0.70+sin(clock)*4),s.y/230.0,Color("8d5550"),true)
	if kind=="fog":
		for i in range(5):
			var y:=s.y*(0.22+i*0.13)
			draw_line(Vector2(sin(clock+i)*40,y),Vector2(s.x,y),Color(0.8,0.81,0.7,0.08),15)
	draw_rect(Rect2(1,1,s.x-2,s.y-2),Color("8a7958"),false,1)

static func draw_ship(c: CanvasItem,p: Vector2,scale_value: float,color: Color,pirate: bool=false) -> void:
	var shape:=PackedVector2Array([Vector2(-48,0),Vector2(45,-3),Vector2(27,16),Vector2(-30,16)])
	for i in range(shape.size()): shape[i]=p+shape[i]*scale_value
	c.draw_colored_polygon(shape,Color("102428"))
	c.draw_line(p+Vector2(0,-65)*scale_value,p+Vector2(0,4)*scale_value,color,2)
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(4,-61)*scale_value,p+Vector2(35,-11)*scale_value,p+Vector2(4,-14)*scale_value]),color)
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(-4,-55)*scale_value,p+Vector2(-29,-12)*scale_value,p+Vector2(-4,-14)*scale_value]),color.darkened(0.2))
	if pirate:
		c.draw_line(p+Vector2(-8,-66)*scale_value,p+Vector2(15,-66)*scale_value,Color("a66452"),3)

static func icon(c: CanvasItem,id: String,p: Vector2,r: float,color: Color) -> void:
	match id:
		"compass","stars":
			c.draw_circle(p,r,color,false,1.3)
			for i in range(4):
				var d:=Vector2.UP.rotated(i*PI/2)
				c.draw_colored_polygon(PackedVector2Array([p+d*r,p+d.orthogonal()*r*0.17,p-d*r*0.4]),color)
		"cannon","chain":
			c.draw_line(p+Vector2(-r*0.7,r*0.2),p+Vector2(r*0.6,-r*0.4),color,r*0.45)
			c.draw_circle(p+Vector2(-r*0.3,r*0.55),r*0.3,color,false,2)
			c.draw_line(p+Vector2(r*0.9,-r*0.8),p+Vector2(r*1.15,-r),color,2)
		"shield":
			var shape:=PackedVector2Array([p+Vector2(-r,-r),p+Vector2(r,-r),p+Vector2(r*0.7,r*0.4),p+Vector2(0,r),p+Vector2(-r*0.7,r*0.4),p+Vector2(-r,-r)])
			c.draw_polyline(shape,color,2,true)
			c.draw_line(p-Vector2(0,r*0.6),p+Vector2(0,r*0.6),color,2)
		"eye":
			c.draw_arc(p,r,0,PI,24,color,2,true)
			c.draw_arc(p,r,PI,TAU,24,color,2,true)
			c.draw_circle(p,r*0.3,color)
		"sail": draw_ship(c,p+Vector2(0,r*0.6),r/45,color)
		"anchor","sword":
			c.draw_line(p+Vector2(0,-r),p+Vector2(0,r*0.7),color,3)
			c.draw_arc(p,r*0.8,0,PI,16,color,2,true)
			c.draw_line(p+Vector2(-r*0.4,-r*0.3),p+Vector2(r*0.4,-r*0.3),color,2)
		"heart":
			c.draw_circle(p+Vector2(-r*0.35,-r*0.3),r*0.48,color)
			c.draw_circle(p+Vector2(r*0.35,-r*0.3),r*0.48,color)
			c.draw_colored_polygon(PackedVector2Array([p+Vector2(-r*0.8,-r*0.1),p+Vector2(r*0.8,-r*0.1),p+Vector2(0,r)]),color)
		_:
			c.draw_rect(Rect2(p-Vector2(r,r*0.6),Vector2(r*2,r*1.2)),color,false,2)
			c.draw_line(p-Vector2(0,r),p+Vector2(0,r),color,2)
