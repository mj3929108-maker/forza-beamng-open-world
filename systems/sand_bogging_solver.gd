class_name SandBoggingSolver
extends Node3D

@export var raycasts: Array[RayCast3D] = []
@export var sink_depth_max: float = 0.4
@export var bogging_strength: float = 8.0
@export var traction_loss_multiplier: float = 0.5

var current_sink_depth: float = 0.0
var is_in_soft_terrain: bool = false

func _ready() -> void:
	for child in get_children():
		if child is RayCast3D:
			raycasts.append(child)

func calculate_bogging(vehicle_velocity: Vector3, wheel_rpm: float) -> Dictionary:
	var active_sinks = 0.0
	var total_sink = 0.0
	
	for rc in raycasts:
		rc.force_raycast_update()
		if rc.is_colliding():
			var collider = rc.get_collider()
			if collider and (collider.is_in_group("sand") or collider.is_in_group("mud") or collider.is_in_group("terrain")):
				active_sinks += 1.0
				total_sink += sink_depth_max
	
	if active_sinks > 0:
		is_in_soft_terrain = true
		current_sink_depth = total_sink / active_sinks
		
		var slip = abs(wheel_rpm) * 0.01 - vehicle_velocity.length()
		var resistance = current_sink_depth * bogging_strength * (1.0 + max(0.0, slip))
		
		return {
			"sink_depth": current_sink_depth,
			"resistance": resistance,
			"traction_multiplier": max(0.1, 1.0 - (current_sink_depth * traction_loss_multiplier))
		}
	else:
		is_in_soft_terrain = false
		current_sink_depth = move_toward(current_sink_depth, 0.0, 0.1)
		return {
			"sink_depth": 0.0,
			"resistance": 0.0,
			"traction_multiplier": 1.0
		}
