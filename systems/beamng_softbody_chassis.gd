class_name BeamNGSoftbodyChassis
extends Node3D

@export var mesh_instance: MeshInstance3D
@export var max_deformation: float = 0.5
@export var stiffness: float = 120.0
@export var damping: float = 15.0
@export var impact_threshold: float = 3.0

var original_vertices: PackedVector3Array
var current_vertices: PackedVector3Array
var velocity_vertices: PackedVector3Array
var is_repaired: bool = false

func _ready() -> void:
	if not mesh_instance:
		for child in get_children():
			if child is MeshInstance3D:
				mesh_instance = child
				break
	
	if mesh_instance and mesh_instance.mesh:
		var mesh_data = MeshDataTool.new()
		mesh_data.create_from_surface(mesh_instance.mesh, 0)
		original_vertices.resize(mesh_data.get_vertex_count())
		current_vertices.resize(mesh_data.get_vertex_count())
		velocity_vertices.resize(mesh_data.get_vertex_count())
		
		for i in range(mesh_data.get_vertex_count()):
			var v = mesh_data.get_vertex(i)
			original_vertices[i] = v
			current_vertices[i] = v
			velocity_vertices[i] = Vector3.ZERO

func _process(delta: float) -> void:
	if not mesh_instance or original_vertices.is_empty():
		return
		
	if is_repaired:
		var all_settled = true
		var mesh_data = MeshDataTool.new()
		mesh_data.create_from_surface(mesh_instance.mesh, 0)
		
		for i in range(original_vertices.size()):
			current_vertices[i] = current_vertices[i].lerp(original_vertices[i], delta * 5.0)
			mesh_data.set_vertex(i, current_vertices[i])
			if current_vertices[i].distance_to(original_vertices[i]) > 0.001:
				all_settled = false
				
		mesh_instance.mesh = mesh_data.commit_to_arrays()
		if all_settled:
			is_repaired = false
		return

	var mesh_data = MeshDataTool.new()
	mesh_data.create_from_surface(mesh_instance.mesh, 0)
	
	for i in range(original_vertices.size()):
		var target = original_vertices[i]
		var curr = current_vertices[i]
		var vel = velocity_vertices[i]
		
		var force = (target - curr) * stiffness - vel * damping
		vel += force * delta
		curr += vel * delta
		
		if curr.distance_to(target) > max_deformation:
			curr = target + (curr - target).normalized() * max_deformation
			
		current_vertices[i] = curr
		velocity_vertices[i] = vel
		mesh_data.set_vertex(i, curr)
		
	mesh_instance.mesh = mesh_data.commit_to_arrays()

func apply_impact(world_pos: Vector3, force_magnitude: float) -> void:
	if force_magnitude < impact_threshold or original_vertices.is_empty():
		return
		
	var local_pos = mesh_instance.to_local(world_pos)
	for i in range(original_vertices.size()):
		var v = original_vertices[i]
		var dist = v.distance_to(local_pos)
		if dist < 2.0:
			var falloff = 1.0 - (dist / 2.0)
			var push_dir = (v - local_pos).normalized()
			if push_dir == Vector3.ZERO:
				push_dir = Vector3.UP
			velocity_vertices[i] += push_dir * force_magnitude * falloff * 5.0

func repair_car() -> void:
	is_repaired = true
	for i in range(velocity_vertices.size()):
		velocity_vertices[i] = Vector3.ZERO
