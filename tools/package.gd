extends SceneTree
## Run after the export preset. No external packer is required.
const OUTPUT := "res://deliverables/"
const PACKAGE := "SaltyAsTheSea-Windows-x64.zip"


func _initialize() -> void:
	if "--licenses-only" in OS.get_cmdline_user_args():
		var file := FileAccess.open("res://GODOT-LICENSES.txt", FileAccess.WRITE)
		if not file:
			push_error("Cannot write license file")
			quit(1)
			return
		file.store_string(_licenses())
		file.close()
		quit(0)
		return
	var package := ZIPPacker.new()
	var output := OUTPUT + PACKAGE
	if package.open(output) != OK:
		push_error("Cannot open " + output)
		quit(1)
		return
	for path in [
		OUTPUT + "SaltyAsTheSea.exe",
		OUTPUT + "SaltyAsTheSea.pck",
		"res://art/type/OFL.txt",
		"res://docs/试玩说明.txt"
	]:
		var data := FileAccess.get_file_as_bytes(path)
		if not _add(package, path.get_file(), data):
			quit(1)
			return
	if not _add(package, "GODOT-LICENSES.txt", _licenses().to_utf8_buffer()) or package.close() != OK:
		quit(1)
		return
	print(PACKAGE, " SHA256 ", FileAccess.get_sha256(output))
	quit(0)


func _add(package: ZIPPacker, filename: String, data: PackedByteArray) -> bool:
	if data.is_empty() or package.start_file("SaltyAsTheSea/" + filename) != OK:
		push_error("Missing or unwritable " + filename)
		return false
	return package.write_file(data) == OK and package.close_file() == OK


func _licenses() -> String:
	var text := Engine.get_license_text() + "\nGodot third-party components\n"
	for info in Engine.get_copyright_info():
		text += info.name + "\n"
		for part in info.parts:
			for line in part.copyright:
				text += "    " + line + "\n"
			text += "    License: " + part.license + "\n"
	var licenses := Engine.get_license_info()
	for key in licenses:
		text += "\n" + key + "\n" + licenses[key] + "\n"
	return text
