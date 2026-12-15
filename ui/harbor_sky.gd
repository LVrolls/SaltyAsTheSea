extends Node2D
## The harbour print stays fixed. Small highlights and birds share the scene
## without displacing the paper, title lettering or distant ship.
const VIEW = preload("res://art/harbor.png")
var elapsed := 0.
var calm := false


func _process(dt: float) -> void:
	if visible and not calm:
		elapsed += minf(.12, dt)
		queue_redraw()


func _draw() -> void:
	draw_texture_rect(VIEW, Rect2(-35, -7, 1792, 1008), false)
	if not calm:
		for i in 38:
			var k := sin(elapsed * 1.6 + i * 99.3)
			var p := Vector2(675 + fmod(i * 179., 676.), 646 + fmod(i * 71., 319.))
			var intensity := maxf(k, 0.) ** 4
			if intensity > .008:
				var v := Vector2(3. + i % 10, -.65) * intensity
				var center := p + Vector2(sin(elapsed * .64 + i) * 8., cos(elapsed + i) * 1.8)
				draw_line(center - v, center + v, Color(1., .87, .58, .85 * intensity), 1.7, true)
				if i % 4 == 0:
					draw_line(
						center - Vector2(0, 4),
						center + Vector2(0, 4),
						Color(1., .96, .75, .8 * intensity),
						1.2,
						true
					)
		for i in 4:
			var phase := elapsed * .024 + i * .032
			var p := Vector2(
				1800 - fposmod(phase * 1120. + 298, 1240.), 145 + sin(phase * 14.) * 42 + i * 14
			)
			var u := Vector2(12. - i, 1.)
			var rise := Vector2(0, -6 + sin(elapsed * 1.9 + i) * 4.)
			draw_polyline(
				[p - u, p - .55 * u + rise, p, p + .6 * u + rise, p + u],
				Color("163a40ba"),
				1.8,
				true
			)
	# The frame is the gilt edge of the printed endpaper.
	for j in 2:
		draw_rect(
			Rect2(23 + j * 6, 23 + j * 6, 1554 - 12 * j, 954 - 12 * j), Color("31251b88"), false, 2.
		)
		draw_rect(
			Rect2(24 + j * 6, 24 + j * 6, 1552 - 12 * j, 952 - 12 * j), Color("fbe5bdb5"), false, 1.
		)
