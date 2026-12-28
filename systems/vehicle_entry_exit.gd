class_name VehicleEntryExit
extends Node

@export var player: CharacterBody3D
@export var interaction_range: float = 4.0
@export var camera_controller: Node3D

var current_vehicle: RigidBody3D = null
var nearby_vehicle: RigidBody3D = null

signal vehicle_entered(vehicle)
signal vehicle_exited(vehicle)

func _ready() -> void:
	if not player:
		player = get_node_or_null("../../Player")

func _process(delta: float) -> void:
	_detect_nearest_vehicle()
	if Input.is_action_just_pressed("interact"):
		if current_vehicle:
			exit_vehicle()
		elif nearby_vehicle:
			enter_vehicle(nearby_vehicle)

func _detect_nearest_vehicle() -> void:
	if current_vehicle:
		return
	var vehicles = get_tree().get_nodes_in_group("driveable_vehicles")
	var min_dist = interaction_range
	var closest: RigidBody3D = null
	for v in vehicles:
		if v is RigidBody3D:
			var dist = player.global_position.distance_to(v.global_position)
			if dist < min_dist:
				min_dist = dist
				closest = v
	nearby_vehicle = closest

func enter_vehicle(vehicle: RigidBody3D) -> void:
	current_vehicle = vehicle
	player.visible = false
	player.set_process(false)
	player.set_physics_process(false)
	
	if vehicle.has_method("on_entered_by_player"):
		vehicle.on_entered_by_player(player)
	
	if camera_controller and camera_controller.has_method("set_target_vehicle"):
		camera_controller.set_target_vehicle(vehicle)
	
	emit_signal("vehicle_entered", vehicle)

func exit_vehicle() -> void:
	if not current_vehicle:
		return
	
	var exit_pos = current_vehicle.global_position + current_vehicle.global_transform.basis.x * 2.5 + Vector3(0, 1, 0)
	player.global_position = exit_pos
	player.visible = true
	player.set_process(true)
	player.set_physics_process(true)
	
	if current_vehicle.has_method("on_exited_by_player"):
		current_vehicle.on_exited_by_player()
	
	if camera_controller and camera_controller.has_method("set_target_character"):
		camera_controller.set_target_character(player)
	
	var old_vehicle = current_vehicle
	current_vehicle = null
	emit_signal("vehicle_exited", old_vehicle)
