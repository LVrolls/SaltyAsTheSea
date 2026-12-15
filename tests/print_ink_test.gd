extends SceneTree
## The same engraved lines must survive printing in every dye.
const Art = preload("res://game/seal_art.gd")
var failures := 0


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _compare(index: int) -> void:
	var block: Texture2D = Art._BLOCKS[index]
	var name: String = Art.NAMES[index]
	var original := block.get_image().get_data()
	var texture := Art.FILES[index]
	var printout := texture.get_image().get_data()
	_check(texture == Art.FILES[index], name + " reuses its texture")
	_check(
		Art._ink(block, index).get_image().get_data() == printout,
		name + " produces the same impression after reload"
	)
	if original.size() != printout.size():
		_check(false, name + " changed texture format or size")
		return
	var before := 0
	var after := 0
	var flecks := 0
	var stride := block.get_width() * 4
	for a in range(3, original.size(), 4):
		before += original[a]
		after += printout[a]
		if printout[a] > original[a] or (original[a] > 0 and printout[a] == 0):
			_check(false, name + " changed the silhouette")
			return
		if printout[a] < original[a] * .75:
			flecks += 1
			for offset in [-4, 4, -stride, stride]:
				if original[a + offset] < 128:
					_check(false, name + " chipped a fine line")
					return
	var ratio := float(after) / before
	_check(ratio > .85 and ratio < .99 and flecks > 0, name + " has restrained ink variation")
	print("%s  %.1f%% ink retained, %d fleck pixels" % [name, ratio * 100., flecks])


func _init() -> void:
	_check(Art.FILES.size() == Art.NAMES.size(), "one impression for each stamp")
	for i in Art.FILES.size():
		_compare(i)
	print("print ink: %d blocks, %d failed" % [Art.FILES.size(), failures])
	quit(1 if failures else 0)
