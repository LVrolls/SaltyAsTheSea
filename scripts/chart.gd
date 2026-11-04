class_name PlayerChart
extends Node2D
var font: Font = preload("res://assets/fonts/NotoSansSC.ttf")
var data: Dictionary = {}
var strokes: Array = []
var notes: Array[Dictionary] = []
var active_stroke := PackedVector2Array()
var preview_route := PackedVector2Array()
var ink := Color("354942")

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1000, 650), Color("d8c49b"))
	var random := RandomNumberGenerator.new()
	random.seed = 75
	for i in range(2200):
		var p := Vector2(random.randf_range(0, 1000), random.randf_range(0, 650))
		draw_circle(p, random.randf_range(0.4, 1.5), Color(0.30, 0.22, 0.12, 0.07))
	draw_rect(Rect2(20, 20, 960, 610), Color("ad986f"), false, 1.2)
	draw_rect(Rect2(26, 26, 948, 598), Color("ad986f"), false, 0.6)
	for x in range(70, 960, 40):
		draw_line(Vector2(x, 20), Vector2(x, 26 if x % 80 else 33), Color("ad986f"))
	for y in range(60, 620, 40):
		draw_line(Vector2(20, y), Vector2(26, y), Color("ad986f"))
	draw_line(Vector2(500, 30), Vector2(503, 620), Color(0.8, 0.7, 0.5, 0.19), 3)
	draw_string(font, Vector2(48, 66), "归 潮 港 外 海", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, ink)
	draw_string(font, Vector2(50, 92), "航海者手记  /  未经校准", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("877750"))
	_draw_compass(Vector2(883, 527))
	if data.is_empty():
		return
	var port: Vector2 = data.port
	draw_circle(port, 9, ink, false, 2)
	draw_line(port + Vector2(-14, 0), port + Vector2(14, 0), ink, 2)
	draw_line(port + Vector2(0, -14), port + Vector2(0, 14), ink, 2)
	draw_string(font, port + Vector2(-28, 35), "归潮港", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)
	var trail: Array = data.trail
	if trail.size() > 1:
		draw_polyline(PackedVector2Array(trail), Color(0.25, 0.38, 0.34, 0.42), 2, true)
	var route: Array = data.route
	var start: Vector2 = data.estimate
	for i in range(int(data.route_index), route.size()):
		var p: Vector2 = route[i]
		draw_dashed_line(start, p, Color("986440"), 2, 9, true)
		draw_circle(p, 6, Color("986440"), false, 1.6)
		draw_string(font, p + Vector2(9, -9), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("986440"))
		start = p
	for mark in data.marks:
		var p: Vector2 = mark.pos
		var shape := PackedVector2Array([p+Vector2(-22, 12), p+Vector2(-14, -8), p+Vector2(-3, -16), p+Vector2(4, -3), p+Vector2(15, -11), p+Vector2(23, 10), p+Vector2(-22, 12)])
		draw_colored_polygon(shape, Color(0.36, 0.41, 0.29, 0.18))
		draw_polyline(shape, ink, 2, true)
		draw_string(font, p + Vector2(-35, 33), mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
	for stroke in strokes:
		if stroke.size() > 1:
			draw_polyline(stroke, ink, 2.3, true)
	if active_stroke.size() > 1:
		draw_polyline(active_stroke, ink, 2.3, true)
	if preview_route.size() > 1:
		draw_polyline(preview_route, Color("986440"), 2, true)
	for note in notes:
		var p: Vector2 = note.pos
		draw_line(p - Vector2(5, 5), p + Vector2(5, 5), ink, 2)
		draw_line(p + Vector2(-5, 5), p + Vector2(5, -5), ink, 2)
		draw_string(font, p + Vector2(9, 5), note.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, ink)
	var ep: Vector2 = data.estimate
	draw_circle(ep, 16, Color("b17b43"), false, 1.5)
	draw_string(font, ep + (Vector2(22, -16) if ep.distance_to(port)<50 else Vector2(17,22)), "推算船位", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("765537"))

func _draw_compass(c: Vector2) -> void:
	var faint := Color("96845f")
	draw_circle(c, 48, faint, false, 1)
	draw_circle(c, 39, faint, false, 1)
	for i in range(8):
		var a := i * PI / 4
		var direction := Vector2(sin(a), -cos(a))
		var side := direction.orthogonal() * 5
		draw_colored_polygon(PackedVector2Array([c+direction*55, c+side, c, c-side]), Color("807654") if i % 2 == 0 else Color("b4a17a"))
	draw_string(font, c + Vector2(-7, -65), "北", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, faint)
	draw_string(font, c + Vector2(-61, 82), "每段航程 ≈ 52 海里", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, faint)
