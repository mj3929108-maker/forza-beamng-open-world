extends Node3D
## Diverse Crowd Spawner & Civilian GOAP AI (محاكاة التطعيس والعالم المفتوح)
## Cycles through distinct Sketchfab human .glb characters so streets never repeat.
## Behaviors: sidewalk_patrol, flee_gunshots, hold_umbrella_rain, head_to_mosque_azan.

@export var max_active_pedestrians: int = 36
@export var spawn_radius_meters: float = 110.0
@export var crowd_glb_paths: PackedStringArray = PackedStringArray(["res://assets/models/char_human.glb", "res://assets/models/characters/npc_civilian_m2_2.glb", "res://assets/models/characters/npc_civilian_f1_3.glb", "res://assets/models/characters/npc_civilian_m1_4.glb", "res://assets/models/characters/npc_soldier_5.glb"])
@export var mosque_anchor_position: Vector3 = Vector3(120, 0, -90)

var active_npcs: Array[Node3D] = []
var is_raining: bool = false
var is_azan_playing: bool = false

func _ready() -> void:
	_populate_initial_crowd()

func _populate_initial_crowd() -> void:
	if crowd_glb_paths.is_empty():
		return
	for i in range(max_active_pedestrians):
		var path := crowd_glb_paths[i % crowd_glb_paths.size()]
		var angle := (float(i) / float(max_active_pedestrians)) * TAU
		var dist := randf_range(12.0, spawn_radius_meters)
		var pos := Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		_spawn_npc(path, pos, i)

func _spawn_npc(glb_path: String, spawn_pos: Vector3, slot_idx: int) -> void:
	var npc := CharacterBody3D.new()
	npc.name = "Civilian_%02d" % slot_idx
	npc.position = spawn_pos
	npc.set_meta("glb_source", glb_path)
	npc.set_meta("goap_state", "sidewalk_patrol")
	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			npc.add_child(inst)
	add_child(npc)
	active_npcs.append(npc)

func notify_gunshot_heard(origin: Vector3) -> void:
	for npc in active_npcs:
		if npc.global_position.distance_to(origin) < 55.0:
			npc.set_meta("goap_state", "flee_gunshots")

func notify_weather_changed(raining: bool) -> void:
	is_raining = raining
	for npc in active_npcs:
		if npc.get_meta("goap_state") != "flee_gunshots":
			npc.set_meta("goap_state", "hold_umbrella_rain" if raining else "sidewalk_patrol")

func notify_azan_started() -> void:
	is_azan_playing = true
	for npc in active_npcs:
		if npc.get_meta("goap_state") != "flee_gunshots":
			npc.set_meta("goap_state", "head_to_mosque_azan")
			npc.set_meta("target_pos", mosque_anchor_position)
