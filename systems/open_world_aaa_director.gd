class_name OpenWorldAAADirector
extends Node

@export var player_node: Node3D
@export var chunk_load_distance: float = 150.0
@export var target_fps: int = 60

var chunks: Array[Node3D] = []
var dynamic_lod_enabled: bool = true

func _ready() -> void:
	Engine.max_fps = target_fps
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	call_deferred("_discover_chunks")

func _discover_chunks() -> void:
	for child in get_tree().root.get_children():
		if child is Node3D and child.is_in_group("chunk"):
			chunks.append(child)

func _process(_delta: float) -> void:
	if not player_node:
		var p = get_tree().get_first_node_in_group("player")
		if p is Node3D:
			player_node = p
		return
		
	var p_pos = player_node.global_position
	for chunk in chunks:
		if not is_instance_valid(chunk):
			continue
		var dist = chunk.global_position.distance_to(p_pos)
		if dist > chunk_load_distance:
			if chunk.visible:
				chunk.visible = false
				set_chunk_collision(chunk, false)
		else:
			if not chunk.visible:
				chunk.visible = true
				set_chunk_collision(chunk, true)
				
			if dynamic_lod_enabled:
				apply_lod(chunk, dist)

func set_chunk_collision(chunk: Node3D, enabled: bool) -> void:
	for node in chunk.find_children("*", "CollisionShape3D", true, false):
		if node is CollisionShape3D:
			node.disabled = not enabled

func apply_lod(chunk: Node3D, distance: float) -> void:
	for node in chunk.find_children("*", "MeshInstance3D", true, false):
		if node is MeshInstance3D:
			if distance > chunk_load_distance * 0.7:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
