extends CharacterBody3D
## Player Controller - GDScript 2.0
## SkeletonIK3D foot placement, animation state machine, weapon holstering (back & hip).

enum Posture { IDLE, WALK, SPRINT, CROUCH, PRONE, CLIMB, SWIM, IN_VEHICLE, ABLUTION, PRAYER }

@export var move_speed: float = 4.50
@export var sprint_speed: float = 8.00
@export var jump_velocity: float = 4.6
@export var gravity: float = 9.81
@export var enable_weapons: bool = false
@export var enable_prayer_anims: bool = false

@onready var left_foot_ik: SkeletonIK3D = $VisualRig/Skeleton3D/LeftFootIK
@onready var right_foot_ik: SkeletonIK3D = $VisualRig/Skeleton3D/RightFootIK
@onready var holster_primary: BoneAttachment3D = $VisualRig/Skeleton3D/HolsterPrimaryBack
@onready var holster_secondary: BoneAttachment3D = $VisualRig/Skeleton3D/HolsterSecondaryBack
@onready var holster_hip: BoneAttachment3D = $VisualRig/Skeleton3D/HolsterSidearmHip
@onready var hand_mount: BoneAttachment3D = $VisualRig/Skeleton3D/RightHandWeaponMount
@onready var visual_rig: Node3D = $VisualRig
@onready var body_placeholder: Node3D = $VisualRig/BodyMesh

@export var hero_glb_path: String = "res://assets/models/player_hero.glb"

var current_posture: Posture = Posture.IDLE
var active_weapon_slot: int = 0
var recoil_pitch: float = 0.0
var is_scoped: bool = false

func _ready() -> void:
	_mount_real_hero_glb()
	if left_foot_ik:
		left_foot_ik.start()
	if right_foot_ik:
		right_foot_ik.start()
	_update_weapon_holsters()

func _mount_real_hero_glb() -> void:
	var candidates := [hero_glb_path, "res://assets/models/player_hero.glb"]
	for p in candidates:
		if ResourceLoader.exists(p):
			var packed := load(p) as PackedScene
			if packed != null:
				var inst := packed.instantiate() as Node3D
				if inst != null:
					visual_rig.add_child(inst)
					if body_placeholder:
						body_placeholder.visible = false
					return

func _physics_process(delta: float) -> void:
	if current_posture == Posture.IN_VEHICLE:
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_vec.x, 0, input_vec.y)).normalized()
	var active_speed := sprint_speed if Input.is_action_pressed("sprint") else move_speed

	if direction != Vector3.ZERO:
		velocity.x = direction.x * active_speed
		velocity.z = direction.z * active_speed
		current_posture = Posture.SPRINT if active_speed == sprint_speed else Posture.WALK
	else:
		velocity.x = move_toward(velocity.x, 0.0, active_speed * delta * 6.0)
		velocity.z = move_toward(velocity.z, 0.0, active_speed * delta * 6.0)
		current_posture = Posture.IDLE

	if Input.is_action_just_pressed("enter_exit_vehicle"):
		current_posture = Posture.IDLE if current_posture == Posture.IN_VEHICLE else Posture.IN_VEHICLE
	if global_position.y < -0.95:
		current_posture = Posture.SWIM

	if Input.is_action_just_pressed("crouch"):
		current_posture = Posture.CROUCH if current_posture != Posture.CROUCH else Posture.IDLE
	if enable_weapons and Input.is_action_just_pressed("swap_weapon"):
		active_weapon_slot = (active_weapon_slot + 1) % 3
		_update_weapon_holsters()
	if enable_weapons and Input.is_action_just_pressed("shoot"):
		_fire_weapon()

	recoil_pitch = lerpf(recoil_pitch, 0.0, delta * 8.5)
	_align_foot_ik_to_terrain()
	move_and_slide()

func _align_foot_ik_to_terrain() -> void:
	var space_state := get_world_3d().direct_space_state
	for offset_x in [-0.18, 0.18]:
		var origin := global_position + Vector3(offset_x, 0.9, 0)
		var query := PhysicsRayQueryParameters3D.create(origin, origin + Vector3(0, -1.6, 0))
		query.exclude = [self]
		var hit := space_state.intersect_ray(query)
		if hit:
			var marker_path := "IKTargets/LeftFootTarget" if offset_x < 0.0 else "IKTargets/RightFootTarget"
			if has_node(marker_path):
				get_node(marker_path).global_position = hit.position

func _update_weapon_holsters() -> void:
	if not enable_weapons:
		return
	# Physically mounts unused weapons on back (primary/secondary) or hip (sidearm).
	holster_primary.visible = (active_weapon_slot != 0)
	holster_secondary.visible = (active_weapon_slot != 1)
	holster_hip.visible = (active_weapon_slot != 2)
	hand_mount.visible = true

func _fire_weapon() -> void:
	recoil_pitch += 1.00 * 0.035
	is_scoped = Input.is_action_pressed("scope")

func perform_prayer_sequence() -> void:
	if enable_prayer_anims:
		current_posture = Posture.ABLUTION
		await get_tree().create_timer(3.0).timeout
		current_posture = Posture.PRAYER
