extends VehicleBody3D
## Advanced 4x4 & Vehicle Physics - GDScript 2.0
## Automatic/Manual gearbox (P-R-N-D-4-3-2-L), 2H/4H/4L/Diff Lock, sand sinkage (25% radius),
## tire deflation, front winch, hinged doors (65°), hood, and chassis damage.

enum GearMode { P, R, N, D, G4, G3, G2, L }
enum DriveMode { H2, H4, L4, DIFF_LOCK }

@export var max_engine_force: float = 4500.0
@export var sand_sink_ratio: float = 0.35
@export var asphalt_grip: float = 1.20
@export var sand_grip: float = 0.50
@export var suspension_stiffness: float = 35.0
@export var suspension_travel: float = 0.45

var gear: GearMode = GearMode.D
var drive_mode: DriveMode = DriveMode.H2
var tire_psi: float = 35.0
var is_on_sand: bool = true
var winch_active: bool = false
var doors_open: bool = false
var headlights_on: bool = false
var blinker_timer: float = 0.0
var chassis_health: float = 100.0
var glass_intact: bool = true

@onready var winch_ray: RayCast3D = $WinchRay
@onready var sand_particles: GPUParticles3D = $SandSprayParticles
@onready var door_left: Node3D = $DoorLeftPivot
@onready var door_right: Node3D = $DoorRightPivot
@onready var hood: Node3D = $HoodPivot
@onready var headlight_l: SpotLight3D = get_node_or_null("HeadlightL")
@onready var headlight_r: SpotLight3D = get_node_or_null("HeadlightR")
@onready var brake_lights: OmniLight3D = get_node_or_null("BrakeLights")
@onready var reverse_lights: OmniLight3D = get_node_or_null("ReverseLights")
@onready var blinker_l: OmniLight3D = get_node_or_null("BlinkerL")
@onready var blinker_r: OmniLight3D = get_node_or_null("BlinkerR")
@onready var glb_root: Node3D = $GLBModelRoot
@onready var wheels: Array[VehicleWheel3D] = [$WheelFL, $WheelFR, $WheelRL, $WheelRR]

func _ready() -> void:
	if glb_root:
		var expected: String = str(glb_root.get_meta("expected_asset_glb", "res://assets/models/vehicle_hero.glb"))
		if ResourceLoader.exists(expected):
			var packed := load(expected) as PackedScene
			if packed != null:
				var inst := packed.instantiate() as Node3D
				if inst != null:
					glb_root.add_child(inst)

func _physics_process(delta: float) -> void:
	var throttle := Input.get_action_strength("accelerate")
	var brake_val := Input.get_action_strength("brake")
	var steer_val := Input.get_axis("steer_right", "steer_left")

	var slope_pitch := -rotation_degrees.x
	var gear_mult := _get_gear_multiplier()
	var mode_mult := 1.45 if drive_mode == DriveMode.L4 or drive_mode == DriveMode.DIFF_LOCK else 1.0
	var psi_grip := clampf(1.24 - (tire_psi - 12.0) * 0.028, 0.42, 1.2) if is_on_sand else 1.0
	var climb_capacity := absf(gear_mult) * mode_mult * psi_grip * 14.5
	var stalled := (gear != GearMode.P and gear != GearMode.N and throttle > 0.15 and slope_pitch > 9.5 and climb_capacity < slope_pitch)
	var traction_scale := 0.15 if stalled else 1.0

	engine_force = throttle * max_engine_force * gear_mult * mode_mult * traction_scale
	brake = brake_val * max_engine_force * 0.42
	steering = move_toward(steering, steer_val * 0.52, delta * 2.8)

	_apply_terrain_and_sinkage(throttle)
	_apply_winch_pull()
	_update_vehicle_lights(delta, brake_val, steer_val)

	if Input.is_action_just_pressed("toggle_diff_lock"):
		drive_mode = DriveMode.values()[(drive_mode + 1) % DriveMode.size()]
	if Input.is_action_just_pressed("deflate_tires"):
		tire_psi = 15.0 if tire_psi > 20.0 else 35.0
	if Input.is_action_just_pressed("winch_toggle"):
		winch_active = not winch_active
	if Input.is_action_just_pressed("open_doors"):
		_toggle_doors_and_hood()
	if Input.is_action_just_pressed("toggle_headlights"):
		headlights_on = not headlights_on

func _update_vehicle_lights(delta: float, brake_val: float, steer_val: float) -> void:
	blinker_timer += delta
	var pulse := sin(blinker_timer * TAU * 2.2) > 0.0
	if headlight_l: headlight_l.visible = headlights_on
	if headlight_r: headlight_r.visible = headlights_on
	if brake_lights: brake_lights.visible = brake_val > 0.1 or gear == GearMode.P
	if reverse_lights: reverse_lights.visible = (gear == GearMode.R)
	if blinker_l: blinker_l.visible = steer_val > 0.22 and pulse
	if blinker_r: blinker_r.visible = steer_val < -0.22 and pulse

func _get_gear_multiplier() -> float:
	match gear:
		GearMode.P, GearMode.N: return 0.0
		GearMode.R: return -0.75
		GearMode.L: return 1.65
		GearMode.G2: return 1.35
		GearMode.G3: return 1.12
		GearMode.G4: return 0.96
		_: return 1.0

func _apply_terrain_and_sinkage(throttle: float) -> void:
	var psi_bonus := 1.32 if tire_psi <= 18.0 else 1.0
	var base_grip := sand_grip * psi_bonus if is_on_sand else asphalt_grip
	if drive_mode == DriveMode.DIFF_LOCK:
		base_grip *= 1.25

	for w in wheels:
		w.wheel_friction_slip = base_grip
		w.suspension_stiffness = suspension_stiffness
		var sink_depth := w.wheel_radius * sand_sink_ratio * (0.45 if tire_psi <= 18.0 else 1.0)
		w.wheel_rest_length = max(0.08, suspension_travel - (sink_depth if is_on_sand else 0.0))

	if sand_particles:
		sand_particles.emitting = is_on_sand and throttle > 0.15 and linear_velocity.length() > 1.2

func _apply_winch_pull() -> void:
	if winch_active and winch_ray.is_colliding():
		var anchor := winch_ray.get_collision_point()
		var pull_dir := (anchor - global_position).normalized()
		apply_central_force(pull_dir * mass * 6.5)

func _toggle_doors_and_hood() -> void:
	doors_open = not doors_open
	var target_deg := 65.0 if doors_open else 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(door_left, "rotation_degrees:y", -target_deg, 0.45)
	tween.tween_property(door_right, "rotation_degrees:y", target_deg, 0.45)
	tween.tween_property(hood, "rotation_degrees:x", -48.0 if doors_open else 0.0, 0.5)

func apply_impact_damage(force_magnitude: float) -> void:
	if force_magnitude > 12.0:
		chassis_health = max(0.0, chassis_health - force_magnitude * 0.45)
		if chassis_health < 55.0:
			glass_intact = false
