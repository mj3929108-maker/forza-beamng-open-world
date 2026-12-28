extends Node3D
## Living World & Interactive Props Physics (محاكاة التطعيس والعالم المفتوح)
## Drives hinged 65° doors, wind-swaying vegetation uniforms, ocean wave buoyancy,
## and breakable explosive debris physics.

@export var wind_strength: float = 0.65
@export var door_open_angle_deg: float = 65.0
@export var wave_amplitude_m: float = 1.35

var hinged_doors: Dictionary = {}
var wind_time: float = 0.0

func _process(delta: float) -> void:
	wind_time += delta * (0.8 + wind_strength)
	RenderingServer.global_shader_parameter_set("omni_wind_time", wind_time)
	RenderingServer.global_shader_parameter_set("omni_wind_strength", wind_strength)

func toggle_hinged_door(door_pivot: Node3D) -> bool:
	if door_pivot == null:
		return false
	var is_open: bool = bool(hinged_doors.get(door_pivot.get_instance_id(), false))
	var next_open := not is_open
	hinged_doors[door_pivot.get_instance_id()] = next_open
	var tween := create_tween()
	tween.tween_property(door_pivot, "rotation_degrees:y", door_open_angle_deg if next_open else 0.0, 0.38).set_trans(Tween.TRANS_SINE)
	return next_open

func sample_ocean_wave_height(x: float, z: float) -> float:
	return sin(x * 0.08 + wind_time * 1.4) * wave_amplitude_m + cos(z * 0.06 + wind_time * 1.1) * (wave_amplitude_m * 0.6)

func shatter_destructible_prop(prop_root: Node3D, impulse_origin: Vector3, force: float = 14.0) -> void:
	if prop_root == null:
		return
	for child in prop_root.get_children():
		if child is RigidBody3D:
			var dir: Vector3 = (child.global_position - impulse_origin).normalized()
			child.freeze = false
			child.apply_central_impulse(dir * force + Vector3.UP * (force * 0.35))
