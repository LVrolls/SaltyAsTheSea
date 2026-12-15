extends Node
## A separate printing table. It receives the player's sheet, never navigation or story data.
const Atlas = preload("res://game/atlas.gd")
const Chart = preload("res://game/chart.gd")
const Paper = preload("res://game/folio_paper.gdshader")
const SIZE := Vector2(1096, 605)
var selected := Vector2i.ZERO
var pages: Array[SubViewport] = []
var details: SubViewport
var stats: Array[Vector3i] = []
var notice := ""
var last_file := ""
var busy := false
var _chart
var _hud
var _stock := ShaderMaterial.new()


func setup(chart, hud) -> void:
	_chart = chart
	_hud = hud
	_stock.shader = Paper


static func index(id: Vector2i) -> int:
	return id.x + 1 + (id.y + 1) * 3


static func sheet(n: int) -> Vector2i:
	return Vector2i(n % 3 - 1, floori(n / 3.) - 1)


func paper(id: Vector2i):
	# Whitelist only permanent ink. Neither a purchased edition nor the pieces
	# on top of it should be baked into a personal manuscript.
	var leaf := Chart.new()
	leaf.whole_page(id)
	leaf.marker = Vector2.INF
	leaf.planning = false
	for mark in _chart.marks:
		if leaf.contains(mark.pos) and Atlas.page(mark.pos) == id:
			leaf.marks.append(mark.duplicate())
	var bounds := Rect2(Atlas.center(id) - Atlas.SIZE * .5, Atlas.SIZE)
	for path in _chart.strokes:
		if path.size() < 2:
			continue
		var box := Rect2(path[0], Vector2.ZERO)
		for p in path:
			box = box.expand(p)
		if bounds.intersects(box, true):
			leaf.strokes.append(path)
	return leaf


func _viewport(leaf: Chart, factor: float) -> SubViewport:
	var view := SubViewport.new()
	view.disable_3d = true
	view.size = Vector2i((SIZE * factor).ceil())
	view.oversampling_override = maxf(factor, 1.)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	var layout := Node2D.new()
	layout.scale = Vector2(view.size) / SIZE
	view.add_child(layout)
	var stock := ColorRect.new()
	stock.size = SIZE
	stock.material = _stock
	layout.add_child(stock)
	layout.add_child(leaf)
	return view


func open() -> void:
	clear()
	selected = _chart.page
	notice = ""
	for i in 9:
		var id := sheet(i)
		var leaf: Chart = paper(id)
		pages.append(_viewport(leaf, .5))
		stats.append(Vector3i(leaf.strokes.size(), leaf.marks.size(), 0))
	for pin in _chart.pins:
		stats[index(Atlas.page(pin.pos))].z += 1


func preview(offset := 0) -> void:
	selected = sheet(posmod(index(selected) + offset, 9))
	if details:
		details.queue_free()
	details = _viewport(paper(selected), 1.5)
	notice = ""


func overview() -> void:
	if details:
		details.queue_free()
		details = null
	selected = _chart.page
	notice = ""


func clear() -> void:
	overview()
	for view in pages:
		view.queue_free()
	pages.clear()
	stats.clear()


func reveal() -> void:
	if not last_file.is_empty() and FileAccess.file_exists(last_file):
		if OS.shell_show_in_file_manager(last_file) != OK:
			OS.shell_open(last_file.get_base_dir())


func _directory() -> String:
	var home := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if home.is_absolute_path():
		var folder := home.path_join("SaltyAsTheSea")
		if DirAccess.make_dir_recursive_absolute(folder) == OK:
			return folder
	var local := ProjectSettings.globalize_path("user://Charts")
	return local if DirAccess.make_dir_recursive_absolute(local) == OK else ""


func save_print(mosaic: bool) -> void:
	if busy:
		return
	if DisplayServer.get_name() == "headless":
		notice = "需要图形显示环境才能印制。"
		_hud.queue_redraw()
		return
	var id := selected
	busy = true
	notice = "正在印制九海合页…" if mosaic else "正在印制手稿…"
	_hud.queue_redraw()
	var copies: Array[SubViewport] = []
	for i in 9 if mosaic else 1:
		copies.append(_viewport(paper(sheet(i) if mosaic else id), 1. if mosaic else 2.))
	await RenderingServer.frame_post_draw
	var image: Image
	var dims := Vector2i(SIZE)
	if mosaic:
		image = Image.create(dims.x * 3 + 64, dims.y * 3 + 64, false, Image.FORMAT_RGBA8)
		image.fill(Color("20393a"))
	for i in copies.size():
		var page := copies[i].get_texture().get_image()
		copies[i].queue_free()
		if page == null or page.is_empty():
			image = null
			for k in range(i + 1, copies.size()):
				copies[k].queue_free()
			break
		if mosaic:
			if page.get_format() != Image.FORMAT_RGBA8:
				page.convert(Image.FORMAT_RGBA8)
			var pos := Vector2i(16, 16) + (dims + Vector2i(16, 16)) * (sheet(i) + Vector2i.ONE)
			image.blit_rect(page, Rect2i(Vector2i.ZERO, dims), pos)
		else:
			image = page
	var saved := _write_image(image, "九海合页" if mosaic else Atlas.title(id), _directory())
	busy = false
	if saved != "":
		last_file = saved
		notice = "已保存 · %s" % saved.get_file()
	else:
		notice = "保存失败，请检查图片目录与剩余磁盘空间。"
	_hud.queue_redraw()


static func _write_image(image: Image, title: String, directory: String) -> String:
	if directory.is_empty() or image == null or image.is_empty():
		return ""
	var now := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	var stem := directory.path_join(title + "_" + now)
	var path := stem + ".png"
	var serial := 1
	while FileAccess.file_exists(path):
		serial += 1
		path = stem + "_%d.png" % serial
	return path if image.save_png(path) == OK else ""
