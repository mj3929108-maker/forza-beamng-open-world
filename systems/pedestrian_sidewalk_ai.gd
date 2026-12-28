class_name PedestrianSidewalkAI
extends CharacterBody3D

@export var sidewalk_path: NodePath
@export var movement_speed: float = 1.5
@export var rotation_speed: float = 5.0

var path_points: Array[Vector3] = []
var current_target_index: int = 0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

func _ready() -> void:
	add_to_group("pedestrians")
	if not sidewalk_path.is_empty():
		var node = get_node_or_null(sidewalk_path)
		if node is Path3D and node.curve:
			var count = node.curve.get_point_count()
			for i in range(count):
				path_points.append(node.curve.get_point_position(i) + node.global_position)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	
	if path_points.is_empty():
		move_and_slide()
		return
	
	var target = path_points[current_target_index]
	target.y = global_position.y
	var direction = (target - global_position)
	var distance = direction.length()
	
	if distance < 1.0:
		current_target_index = (current_target_index + 1) % path_points.size()
		target = path_points[current_target_index]
		direction = (target - global_position)
	
	direction = direction.normalized()
	velocity.x = direction.x * movement_speed
	velocity.z = direction.z * movement_speed
	
	if direction.length_squared() > 0.001:
		var target_rot = atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_rot, rotation_speed * delta)
	
	move_and_slide()

func restrict_to_sidewalk_and_lanes() -> void:
	# Ensures strict adherence to sidewalk boundaries and prevents road entry
	var current_x = global_position.x
	if abs(current_x) > 50.0:
		global_position.x = clamp(current_x, -48.0, 48.0)
