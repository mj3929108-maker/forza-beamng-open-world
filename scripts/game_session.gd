extends Node
## Autoload GameSession — carries player's 3D garage / menu selections into main_world.tscn

var selected_vehicle_index: int = 0
var selected_vehicle_path: String = ""
var selected_vehicle_color: Color = Color("#f59e0b")
var selected_character_index: int = 0
var selected_character_path: String = ""
var selected_weapon_index: int = 0
var selected_map_index: int = 0
var selected_map_path: String = ""
var selected_zone_index: int = 0
var menu_style_id: String = "auto_garage_showroom"

var vehicles: Array = [

]

var characters: Array = [

]

var maps: Array = [

]

var zones: Array = [
	{"id": "physics_arena", "name": "ساحة التجارب الفيزيائية", "x": 0.0, "z": 0.0},
	{"id": "desert_dunes", "name": "الصحراء والكثبان الرملية والوحل", "x": 5000.0, "z": 0.0},
	{"id": "downtown_city", "name": "المدينة الضخمة والمباني المفتوحة", "x": 0.0, "z": 5000.0},
	{"id": "rocky_mountains", "name": "الجبال والمنحدرات الصخرية الوعرة", "x": -5000.0, "z": 0.0}
]

var weapons: Array = [

]

var paint_presets: Array = [
	Color("#f59e0b"),
	Color("#dc2626"),
	Color("#f8fafc"),
	Color("#111827"),
	Color("#2563eb"),
	Color("#10b981")
]

func _ready() -> void:
	_refresh_from_models_index()

func _refresh_from_models_index() -> void:
	if not FileAccess.file_exists("res://assets/models_index.json"):
		return
	var raw := FileAccess.get_file_as_string("res://assets/models_index.json")
	var parsed = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var models: Array = parsed.get("models", [])
	for m in models:
		if not (m is Dictionary):
			continue
		var rp := str(m.get("resPath", ""))
		if rp.is_empty():
			continue
		var low := rp.to_lower()
		if ("car" in low or "suv" in low or "truck" in low or "vehicle" in low) and not _has_path(vehicles, rp):
			vehicles.append({"name": str(m.get("name", rp.get_file())), "path": rp})
		elif ("map" in low or "city" in low or "desert" in low or "terrain" in low or "landscape" in low or "arena" in low) and not _has_path(maps, rp):
			maps.append({"name": str(m.get("name", rp.get_file())), "path": rp})
		elif ("char" in low or "hero" in low or "soldier" in low or "player" in low or "fighter" in low) and not _has_path(characters, rp):
			characters.append({"name": str(m.get("name", rp.get_file())), "path": rp})
	if selected_vehicle_path.is_empty() and vehicles.size() > 0:
		selected_vehicle_path = vehicles[0]["path"]
	if selected_character_path.is_empty() and characters.size() > 0:
		selected_character_path = characters[0]["path"]
	if selected_map_path.is_empty() and maps.size() > 0:
		selected_map_path = maps[0]["path"]

func _has_path(arr: Array, rp: String) -> bool:
	for item in arr:
		if item is Dictionary and str(item.get("path", "")) == rp:
			return true
	return false

func get_spawn_position() -> Vector3:
	if zones.size() > 0:
		var z: Dictionary = zones[selected_zone_index % zones.size()]
		return Vector3(float(z.get("x", 0.0)), 0.0, float(z.get("z", 0.0)))
	return Vector3.ZERO
