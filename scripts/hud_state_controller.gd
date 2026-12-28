extends CanvasLayer
## Dynamic Mobile Touch HUD Controller (NO Desktop WASD Keyboard UI)
## Automatically switches TouchScreenButton layouts when entering vehicles, aircraft, or boats.

enum ControlMode { ON_FOOT, IN_VEHICLE, AERIAL, NAVAL }

@export var on_foot_group: Control
@export var vehicle_group: Control
@export var aerial_group: Control
@export var naval_group: Control

var current_mode: ControlMode = ControlMode.ON_FOOT

func _ready() -> void:
	set_control_mode(current_mode)

func set_control_mode(mode: ControlMode) -> void:
	current_mode = mode
	if on_foot_group:
		on_foot_group.visible = (mode == ControlMode.ON_FOOT)
	if vehicle_group:
		vehicle_group.visible = (mode == ControlMode.IN_VEHICLE)
	if aerial_group:
		aerial_group.visible = (mode == ControlMode.AERIAL)
	if naval_group:
		naval_group.visible = (mode == ControlMode.NAVAL)
