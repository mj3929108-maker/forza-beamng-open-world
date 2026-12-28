extends Node3D
## WorldLoader (Runtime & Pre-Imported GLTFDocument + GLTFState Loader)
## Scans res://assets/models/ recursively and loads every .glb via ResourceLoader or GLTFDocument,
## attaches meshes into the live scene (add_child), builds trimesh collision, and binds vehicle/hero physics.

@export var models_dir: String = "res://assets/models"
@export var manifest_path: String = "res://assets_manifest.json"

var _loaded_paths: Dictionary = {}

func _ready() -> void:
	call_deferred("_load_all_world_glbs")

func _load_all_world_glbs() -> void:
	var world := get_parent()
	if world == null:
		return
	var aligner: Node = null
	var aligners := get_tree().get_nodes_in_group("glb_auto_aligner")
	if aligners.size() > 0:
		aligner = aligners[0]

	# Collect already-instanced GLBs so we never duplicate pre-mounted models
	_mark_existing_glbs(world)

	var candidates := _discover_glb_paths()
	var maps_root := world.get_node_or_null("WorldMaps")
	var props_root := world.get_node_or_null("HarvestedAssets")
	var primary_veh := world.get_node_or_null("PrimaryVehicle")
	var player := world.get_node_or_null("Player")
	var mounted_count := 0

	for entry in candidates:
		var res_path: String = str(entry.get("path", ""))
		var cat: String = str(entry.get("category", "prop"))
		if res_path.is_empty() or _loaded_paths.has(res_path):
			continue
		var scene_node := _load_glb_node(res_path)
		if scene_node == null:
			continue
		_loaded_paths[res_path] = true
		scene_node.set_meta("res_path", res_path)
		mounted_count += 1

		var lower_p := res_path.to_lower()
		var is_veh := false and (cat == "vehicle" or "car" in lower_p or "suv" in lower_p or "truck" in lower_p or "vehicle" in lower_p)
		var is_char := (cat == "character" or "character" in lower_p or "hero" in lower_p or "player" in lower_p or "soldier" in lower_p)
		var is_map := (cat == "environment" or "map" in lower_p or "city" in lower_p or "desert" in lower_p or "terrain" in lower_p or "track" in lower_p or "island" in lower_p)

		if is_veh and primary_veh is Node3D:
			var veh_root := primary_veh.get_node_or_null("GLBModelRoot")
			if veh_root is Node3D and veh_root.find_children("*", "MeshInstance3D", true, false).size() == 0:
				veh_root.add_child(scene_node)
				if aligner != null and aligner.has_method("parse_and_rig_vehicle"):
					aligner.parse_and_rig_vehicle(veh_root)
				continue

		if is_char and player is Node3D:
			var rig := player.get_node_or_null("VisualRig")
			if rig is Node3D and rig.find_children("*", "MeshInstance3D", true, false).size() == 0:
				rig.add_child(scene_node)
				if aligner != null and aligner.has_method("parse_and_rig_character"):
					aligner.parse_and_rig_character(rig)
				continue

		if is_map and maps_root is Node3D:
			maps_root.add_child(scene_node)
			scene_node.add_to_group("world_maps")
			_generate_trimesh_colliders(scene_node)
			if aligner != null and aligner.has_method("align_map_instance"):
				aligner.align_map_instance(scene_node)
			continue

		var target_parent := props_root if props_root is Node3D else world
		var col := (mounted_count - 1) % 4
		var row := int((mounted_count - 1) / 4)
		scene_node.position = Vector3((col - 1.5) * 16.0, 0.0, -16.0 - row * 18.0)
		target_parent.add_child(scene_node)
		_generate_trimesh_colliders(scene_node)
		if aligner != null and aligner.has_method("snap_node_to_map"):
			aligner.snap_node_to_map(scene_node)

func _mark_existing_glbs(root: Node) -> void:
	var stack: Array = [root]
	while stack.size() > 0:
		var n = stack.pop_back()
		if n is Node:
			var rp: String = str(n.get_meta("res_path", ""))
			if not rp.is_empty():
				_loaded_paths[rp] = true
			if not str(n.scene_file_path).is_empty() and str(n.scene_file_path).to_lower().ends_with(".glb"):
				_loaded_paths[str(n.scene_file_path)] = true
			for ch in n.get_children():
				stack.append(ch)

func _discover_glb_paths() -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	if FileAccess.file_exists(manifest_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
		if parsed is Dictionary and parsed.has("assets") and parsed["assets"] is Array:
			for item in parsed["assets"]:
				if item is Dictionary:
					var p := str(item.get("targetResPath", item.get("path", item.get("localPath", ""))))
					if p.to_lower().ends_with(".glb") and not seen.has(p):
						seen[p] = true
						out.append({"path": p, "category": str(item.get("category", "prop"))})
	_scan_dir_glbs(models_dir, out, seen)
	return out

func _scan_dir_glbs(dir_path: String, out: Array, seen: Dictionary) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var fn := dir.get_next()
	while fn != "":
		if fn.begins_with("."):
			fn = dir.get_next()
			continue
		var full := dir_path.path_join(fn)
		if dir.current_is_dir():
			_scan_dir_glbs(full, out, seen)
		elif fn.to_lower().ends_with(".glb") and not seen.has(full):
			seen[full] = true
			out.append({"path": full, "category": "character" if "/characters/" in full else "prop"})
		fn = dir.get_next()
	dir.list_dir_end()

func _load_glb_node(res_path: String) -> Node3D:
	if ResourceLoader.exists(res_path):
		var pk := load(res_path) as PackedScene
		if pk != null:
			var inst := pk.instantiate() as Node3D
			if inst != null:
				return inst
	if FileAccess.file_exists(res_path):
		var gltf := GLTFDocument.new()
		var state := GLTFState.new()
		var bytes := FileAccess.get_file_as_bytes(res_path)
		var err := ERR_CANT_OPEN
		if bytes.size() > 64:
			err = gltf.append_from_buffer(bytes, res_path.get_base_dir() + "/", state)
		else:
			err = gltf.append_from_file(res_path, state)
		if err == OK:
			var root_node := gltf.generate_scene(state)
			if root_node is Node3D:
				return root_node as Node3D
	return null

func _generate_trimesh_colliders(root: Node) -> void:
	var stack: Array = [root]
	while stack.size() > 0:
		var cur = stack.pop_back()
		if cur is MeshInstance3D and cur.mesh != null:
			var has_col := false
			for ch in cur.get_children():
				if ch is StaticBody3D:
					has_col = true
					break
			if not has_col:
				cur.create_trimesh_collision()
		for ch in cur.get_children():
			stack.append(ch)
