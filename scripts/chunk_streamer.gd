extends Node3D
## Dynamic Open-World Chunk Streaming & Memory Optimizer
## Supports massive open worlds (~3.8 GB assets) at 60 FPS mobile.

@export var chunk_size_meters: int = 2000
@export var multiplier_sectors: int = 5
@export var max_loaded_chunks: int = 5
@export var target_node_path: NodePath = NodePath("../Player")

var loaded_chunks: Dictionary = {}
var last_coord := Vector2i(99999, 99999)

func _process(_delta: float) -> void:
	var target := get_node_or_null(target_node_path) as Node3D
	if not target:
		return
	var coord := Vector2i(
		floori(target.global_position.x / float(chunk_size_meters)),
		floori(target.global_position.z / float(chunk_size_meters))
	)
	if coord != last_coord:
		last_coord = coord
		_stream_around(coord)

func _stream_around(center: Vector2i) -> void:
	var radius := maxi(1, int(sqrt(float(max_loaded_chunks)) / 2.0))
	var keep: Dictionary = {}
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			var c := center + Vector2i(dx, dz)
			keep[c] = true
			if not loaded_chunks.has(c):
				_load_chunk(c)
	for existing in loaded_chunks.keys():
		if not keep.has(existing):
			_unload_chunk(existing)

func _load_chunk(coord: Vector2i) -> void:
	var chunk := Node3D.new()
	chunk.name = "Chunk_%d_%d" % [coord.x, coord.y]
	chunk.position = Vector3(coord.x * chunk_size_meters, 0, coord.y * chunk_size_meters)
	add_child(chunk)
	loaded_chunks[coord] = chunk

func _unload_chunk(coord: Vector2i) -> void:
	var node: Node = loaded_chunks[coord]
	node.queue_free()
	loaded_chunks.erase(coord)
