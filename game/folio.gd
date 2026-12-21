extends Node
## The press takes a proof only from an owned sheet laid on the table.
const Atlas = preload("res://game/atlas.gd")
const Chart = preload("res://game/chart.gd")
const Paper = preload("res://game/folio_paper.gdshader")
const SIZE := Vector2(1096, 605)
const PRINT_SCALE := 2
const FIELD := Rect2i(Chart.AREA.position * PRINT_SCALE, Chart.AREA.size * PRINT_SCALE)
var selected := Vector2i.ZERO
var details: SubViewport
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


func paper(id: Vector2i) -> Chart:
	# The assembly may also need to show a loose roll before it is sewn on.
	if id != id.clamp(-Vector2i.ONE, Vector2i.ONE):
		return null
	if _hud != null and index(id) not in _hud.g.story.rolls:
		return null
	# Whitelist only permanent ink. Neither a purchased edition nor the pieces
	# on top of it should be baked into a personal manuscript.
	var leaf := Chart.new()
	leaf.bound = [index(id)]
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


func laid() -> Array[Vector2i]:
	var sheets: Array[Vector2i] = []
	if _hud != null:
		var story = _hud.g.story
		for n in story.bound:
			if n >= 0 and n < 9 and n in story.rolls and sheet(n) not in sheets:
				sheets.append(sheet(n))
	return sheets


func open_print(n: int) -> bool:
	if details or busy or n < 0 or n >= 9 or sheet(n) not in laid():
		return false
	selected = sheet(n)
	details = _viewport(paper(selected), PRINT_SCALE)
	notice = ""
	return true


func clear() -> void:
	if details:
		details.queue_free()
		details = null
	notice = ""


func reveal() -> void:
	if busy or last_file.is_empty():
		return
	if not FileAccess.file_exists(last_file):
		last_file = ""
		notice = "找不到上次印制的图片。"
	elif OS.shell_show_in_file_manager(last_file) != OK:
		if OS.shell_open(last_file.get_base_dir()) != OK:
			notice = last_file
	_hud.queue_redraw()


func _directory() -> String:
	var home := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if home.is_absolute_path():
		var folder := home.path_join("SaltyAsTheSea")
		if DirAccess.make_dir_recursive_absolute(folder) == OK:
			return folder
	var local := ProjectSettings.globalize_path("user://Charts")
	return local if DirAccess.make_dir_recursive_absolute(local) == OK else ""


# The assembly joins the nautical fields, without the individual title
# plates. Keep only one additional render target alive even on a wide spread.
func _impression(sheets: Array[Vector2i], mosaic: bool) -> Image:
	var image: Image
	var bounds := Rect2i(selected, Vector2i.ONE)
	if mosaic:
		for id in sheets:
			bounds = bounds.merge(Rect2i(id, Vector2i.ONE))
		var size := bounds.size * FIELD.size
		image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		image.fill(Color.TRANSPARENT)
	for id: Vector2i in sheets if mosaic else [selected]:
		var view := details
		if mosaic:
			# Even the selected plate needs the shared compass and rhumbs.
			# Keep its framed, standalone proof intact for subsequent prints.
			var leaf := paper(id)
			view = _viewport(leaf, PRINT_SCALE)
			leaf.spread()
		await RenderingServer.frame_post_draw
		if mosaic:
			view.queue_free()
		# Closing the press while it is drawing cancels the whole impression.
		if not details or sheets != laid():
			return null
		var page := view.get_texture().get_image()
		if page == null or page.is_empty():
			return null
		if not mosaic:
			return page
		if page.get_format() != Image.FORMAT_RGBA8:
			page.convert(Image.FORMAT_RGBA8)
		image.blit_rect(page, FIELD, (id - bounds.position) * FIELD.size)
	return image


func save_print(mosaic: bool) -> void:
	if busy or not details:
		return
	var sheets := laid()
	if selected not in sheets or (mosaic and sheets.size() < 2):
		return
	if DisplayServer.get_name() == "headless":
		notice = "需要图形显示环境才能印制。"
		_hud.queue_redraw()
		return
	busy = true
	notice = "正在印制拼接海图…" if mosaic else "正在印制手稿…"
	_hud.queue_redraw()
	var image := await _impression(sheets, mosaic)
	busy = false
	if not details:
		return
	var saved := _write_image(image, "拼接海图" if mosaic else Atlas.title(selected), _directory())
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
