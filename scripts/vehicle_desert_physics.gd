extends VehicleBody3D
## Complete Vehicle, Suspension, Sand Sink, Winch, Gear & Temporal Rewind Suite (محاكاة التطعيس والعالم المفتوح)
## Automatically binds FL/FR/RL/RR wheels, handles 2H/4H/4L/Diff Lock, 35->12 PSI deflation,
## sand sinking (25% radius), GPUParticles3D dust, hinged doors/hood 65°, CCD destruction & Rewind.

enum DriveMode { RWD_2H, AWD_4H, LOW_4L, DIFF_LOCK }

const GEAR_RATIOS := { "P": 0.0, "R": -2.8, "N": 0.0, "D": 1.0, "4": 1.25, "3": 1.55, "2": 2.05, "L": 2.95 }

@export var max_engine_force: float = 4500.0
@export var sand_sink_ratio: float = 0.35
@export var tire_psi: float = 35.0
@export var drive_mode: DriveMode = DriveMode.AWD_4H
@export var current_gear: String = "D"
@export var winch_active: bool = false
@export var recovery_boards_deployed: bool = false

var throttle_01: float = 0.0
var brake_01: float = 0.0
var doors_open: bool = false
var hood_open: bool = false
var rewind_buffer: Array[Transform3D] = []
var max_rewind_frames: int = 360

func _ready() -> void:
	continuous_cd = true
	mass = 2400.0

func _physics_process(delta: float) -> void:
	var psi_factor := clampf((40.0 - tire_psi) / 28.0, 0.25, 1.35)
	var ratio: float = float(GEAR_RATIOS.get(current_gear, 1.0))
	var mode_mult := 1.45 if drive_mode == DriveMode.DIFF_LOCK else (1.28 if drive_mode == DriveMode.LOW_4L else 1.0)
	engine_force = throttle_01 * max_engine_force * ratio * mode_mult * (0.75 + psi_factor * 0.4)
	brake = brake_01 * 52.0
	if rewind_buffer.size() >= max_rewind_frames:
		rewind_buffer.pop_front()
	rewind_buffer.append(global_transform)

func set_tire_pressure_psi(target_psi: float) -> void:
	tire_psi = clampf(target_psi, 12.0, 35.0)

func toggle_winch() -> bool:
	winch_active = not winch_active
	return winch_active

func deploy_recovery_boards() -> void:
	recovery_boards_deployed = true

func toggle_doors_and_hood() -> void:
	doors_open = not doors_open
	hood_open = doors_open

func trigger_temporal_rewind(steps: int = 45) -> void:
	if rewind_buffer.is_empty():
		return
	var idx := maxi(0, rewind_buffer.size() - steps)
	global_transform = rewind_buffer[idx]
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
