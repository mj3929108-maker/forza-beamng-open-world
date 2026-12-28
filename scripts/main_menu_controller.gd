extends Node3D
## Dynamic Genre-Based Main Menu & 3D Garage Controller (auto_garage_showroom)

@export var showcase_mode: String = "turntable_garage"
@export var menu_style_id: String = "auto_garage_showroom"

@onready var turntable: Node3D = $TurntableStage
@onready var anchor: Node3D = $TurntableStage/ShowcaseAnchor
@onready var primary_label: Label = $CanvasLayer/Root/BottomPanel/VBox/SelectionRow/PrimaryNameLabel
@onready var prev_btn: Button = $CanvasLayer/Root/BottomPanel/VBox/SelectionRow/PrevPrimaryBtn
@onready var next_btn: Button = $CanvasLayer/Root/BottomPanel/VBox/SelectionRow/NextPrimaryBtn
@onready var map_btn: Button = $CanvasLayer/Root/BottomPanel/VBox/MapWeaponRow/SwitchMapBtn
@onready var weapon_btn: Button = $CanvasLayer/Root/BottomPanel/VBox/MapWeaponRow/SwitchWeaponBtn
@onready var paint_row: HBoxContainer = $CanvasLayer/Root/BottomPanel/VBox/PaintRow
@onready var start_btn: Button = $CanvasLayer/Root/BottomPanel/VBox/StartPlayBtn

var _current_paint: Color = Color("#f59e0b")
var _spin_speed: float = 0.45

func _ready() -> void:
	prev_btn.pressed.connect(_on_prev_primary)
	next_btn.pressed.connect(_on_next_primary)
	map_btn.pressed.connect(_on_switch_map)
	weapon_btn.pressed.connect(_on_switch_weapon)
	start_btn.pressed.connect(_on_start_play)
	if paint_row != null:
		for btn in paint_row.get_children():
			if btn is Button:
				var hex := str(btn.get_meta("paint_hex", "#f59e0b"))
				btn.pressed.connect(_on_pick_paint.bind(Color(hex)))
	_refresh_labels()
	_center_anchor_model()

func _process(delta: float) -> void:
	if turntable != null:
		turntable.rotate_y(_spin_speed * delta)

func _get_session() -> Node:
	return get_node_or_null("/root/GameSession")

func _on_prev_primary() -> void:
	_cycle_primary(-1)

func _on_next_primary() -> void:
	_cycle_primary(1)

func _cycle_primary(step: int) -> void:
	var s := _get_session()
	if s == null:
		return
	if showcase_mode == "turntable_garage" and s.vehicles.size() > 0:
		s.selected_vehicle_index = posmod(s.selected_vehicle_index + step, s.vehicles.size())
		var v: Dictionary = s.vehicles[s.selected_vehicle_index]
		s.selected_vehicle_path = str(v.get("path", ""))
		_load_preview_glb(s.selected_vehicle_path)
	elif s.characters.size() > 0:
		s.selected_character_index = posmod(s.selected_character_index + step, s.characters.size())
		var c: Dictionary = s.characters[s.selected_character_index]
		s.selected_character_path = str(c.get("path", ""))
		_load_preview_glb(s.selected_character_path)
	_refresh_labels()

func _on_switch_map() -> void:
	var s := _get_session()
	if s == null:
		return
	if s.zones.size() > 0:
		s.selected_zone_index = posmod(s.selected_zone_index + 1, s.zones.size())
	if s.maps.size() > 0:
		s.selected_map_index = posmod(s.selected_map_index + 1, s.maps.size())
		s.selected_map_path = str(s.maps[s.selected_map_index].get("path", ""))
	_refresh_labels()

func _on_switch_weapon() -> void:
	var s := _get_session()
	if s == null:
		return
	if showcase_mode == "turntable_garage" and s.paint_presets.size() > 0:
		var next_idx := randi() % s.paint_presets.size()
		_on_pick_paint(s.paint_presets[next_idx])
		return
	if s.weapons.size() > 0:
		s.selected_weapon_index = posmod(s.selected_weapon_index + 1, s.weapons.size())
	_refresh_labels()

func _on_pick_paint(col: Color) -> void:
	_current_paint = col
	var s := _get_session()
	if s != null:
		s.selected_vehicle_color = col
	_apply_paint_recursive(anchor, col)

func _load_preview_glb(glb_path: String) -> void:
	if glb_path.is_empty() or not ResourceLoader.exists(glb_path):
		return
	for ch in anchor.get_children():
		ch.queue_free()
	var pk := load(glb_path) as PackedScene
	if pk == null:
		return
	var inst := pk.instantiate() as Node3D
	if inst == null:
		return
	anchor.add_child(inst)
	_center_anchor_model()
	if showcase_mode == "turntable_garage":
		_apply_paint_recursive(anchor, _current_paint)

func _center_anchor_model() -> void:
	var target_size := 4.4 if showcase_mode == "turntable_garage" else 1.85
	var box := AABB()
	var found := false
	var stack: Array = [anchor]
	while stack.size() > 0:
		var cur = stack.pop_back()
		if cur is MeshInstance3D and cur.mesh != null:
			var wb: AABB = cur.global_transform * cur.mesh.get_aabb()
			if not found:
				box = wb
				found = true
			else:
				box = box.merge(wb)
		for ch in cur.get_children():
			stack.append(ch)
	if not found:
		return
	var max_dim := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if max_dim > 0.01:
		var s := target_size / max_dim
		for ch in anchor.get_children():
			if ch is Node3D:
				ch.scale = Vector3.ONE * s
				ch.position.y = -box.position.y * s

func _apply_paint_recursive(root: Node, col: Color) -> void:
	var stack: Array = [root]
	while stack.size() > 0:
		var cur = stack.pop_back()
		if cur is MeshInstance3D and cur.mesh != null:
			var ln := cur.name.to_lower()
			if "wheel" in ln or "tire" in ln or "rim" in ln or "glass" in ln or "window" in ln or "light" in ln:
				continue
			var mat := StandardMaterial3D.new()
			mat.albedo_color = col
			mat.metallic = 0.65
			mat.roughness = 0.24
			cur.material_override = mat
		for ch in cur.get_children():
			stack.append(ch)

func _refresh_labels() -> void:
	var s := _get_session()
	if s == null:
		return
	if showcase_mode == "turntable_garage" and s.vehicles.size() > 0:
		primary_label.text = str(s.vehicles[s.selected_vehicle_index % s.vehicles.size()].get("name", "السيارة"))
	elif s.characters.size() > 0:
		primary_label.text = str(s.characters[s.selected_character_index % s.characters.size()].get("name", "الشخصية"))
	if s.zones.size() > 0:
		map_btn.text = "🗺️ الخريطة: " + str(s.zones[s.selected_zone_index % s.zones.size()].get("name", ""))
	if showcase_mode != "turntable_garage" and s.weapons.size() > 0:
		weapon_btn.text = "⚔️ السلاح: " + str(s.weapons[s.selected_weapon_index % s.weapons.size()].get("name", ""))

func _on_start_play() -> void:
	get_tree().change_scene_to_file("res://scenes/main_world.tscn")
