extends Node3D
## GLB Auto-Aligner & BoundingBox Grounding (Anti-Cube Protocol)
## Computes merged AABB of imported real Sketchfab .glb meshes,
## scales to target real-world height, aligns forward axis to -Z,
## grounds bottom edge to Y = 0.0, and attaches real collision shapes.

@export var target_height_meters: float = 1.75
@export var forward_yaw_degrees: float = 0.0
@export var auto_generate_collision: bool = true

func load_and_mount_glb(
	parent_node: Node3D,
	glb_path: String,
	desired_height: float = 1.75,
	hide_placeholders: Array = []
) -> Node3D:
	if parent_node == null or glb_path.is_empty():
		return null
	if not ResourceLoader.exists(glb_path):
		return null
	var packed := load(glb_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	target_height_meters = desired_height
	parent_node.add_child(inst)
	align_instance(inst)
	for placeholder in hide_placeholders:
		if placeholder is Node3D:
			placeholder.visible = false
	return inst

func align_instance(model_root: Node3D) -> void:
	if model_root == null:
		return
	model_root.rotation_degrees.y = forward_yaw_degrees
	var aabb := _compute_merged_aabb(model_root)
	if aabb.size.y > 0.001:
		var scale_factor := target_height_meters / aabb.size.y
		model_root.scale = Vector3.ONE * scale_factor
		aabb = _compute_merged_aabb(model_root)
	# Snap lowest vertex exactly to Y = 0.0
	model_root.position.y -= aabb.position.y
	if auto_generate_collision:
		_attach_mesh_collision(model_root)

func _compute_merged_aabb(node: Node) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array = [node]
	while stack.size() > 0:
		var current = stack.pop_back()
		if current is MeshInstance3D and current.mesh != null:
			var local_box: AABB = current.mesh.get_aabb()
			var xform: Transform3D = current.global_transform
			var world_box: AABB = xform * local_box
			if not has_any:
				result = world_box
				has_any = true
			else:
				result = result.merge(world_box)
		for child in current.get_children():
			stack.append(child)
	return result

func _attach_mesh_collision(node: Node) -> void:
	var stack: Array = [node]
	while stack.size() > 0:
		var current = stack.pop_back()
		if current is MeshInstance3D and current.mesh != null:
			current.create_trimesh_collision()
		for child in current.get_children():
			stack.append(child)
