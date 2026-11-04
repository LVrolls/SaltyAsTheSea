class_name CaptainSave
extends RefCounted
const PATH := "user://captain_v2.json"
static func encode(value: Variant) -> Variant:
	if value is Vector2: return {"@v":[value.x,value.y]}
	if value is Vector2i: return {"@i":[value.x,value.y]}
	if value is Dictionary:
		var out := {}
		for key in value: out[key]=encode(value[key])
		return out
	if value is Array or value is PackedVector2Array:
		var out := []
		for item in value: out.append(encode(item))
		return out
	return value
static func decode(value: Variant) -> Variant:
	if value is Dictionary:
		if value.has("@v"): return Vector2(value["@v"][0],value["@v"][1])
		if value.has("@i"): return Vector2i(value["@i"][0],value["@i"][1])
		var out := {}
		for key in value: out[key]=decode(value[key])
		return out
	if value is Array:
		var out := []
		for item in value: out.append(decode(item))
		return out
	return value
static func fresh() -> Dictionary:
	return {"version":2,"coins":0,"upgrades":{"hull":0,"hold":0,"sextant":0},"history":[],"voyage":{},"ink":[],"notes":[]}
static func load_profile(path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path): return fresh()
	var data: Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("version",0)!=2:
		return fresh()
	var profile: Dictionary=decode(data)
	for key in fresh():
		if not profile.has(key): profile[key]=fresh()[key]
	return profile
static func write(profile: Dictionary, path: String = PATH) -> Error:
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file==null: return FileAccess.get_open_error()
	file.store_string(JSON.stringify(encode(profile)))
	file.close()
	return DirAccess.rename_absolute(path+".tmp",path)
static func buy(profile: Dictionary, key: String) -> bool:
	if key not in ["hull","hold","sextant"]: return false
	var level := int(profile.upgrades.get(key,0))
	var price := 8+level*6
	if level>=3 or int(profile.coins)<price: return false
	profile.coins-=price
	profile.upgrades[key]=level+1
	return true
