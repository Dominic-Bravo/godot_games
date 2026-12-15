extends CharacterBody3D

const SPEED = 5.0
const JUMP_VELOCITY = 4.5
const MOUSE_SENSITIVITY = 0.002

@export var punch_force: float = 15.0

var is_acting: bool = false

@onready var animation_player: AnimationPlayer = $Robot/AnimationPlayer
@onready var camera_3d: Camera3D = $SpringArm3D/Camera3D

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# 1. Connect the finished signal so is_acting resets when dancing ends
	animation_player.animation_finished.connect(_on_animation_finished)

func _on_area_3d_body_entered(body: Node3D) -> void:
	if body is RigidBody3D:
		var push_dir = -global_transform.basis.z
		push_dir.y = 0.25
		body.apply_central_impulse(push_dir.normalized() * punch_force)

func _unhandled_input(event: InputEvent) -> void:
	# Rotate player and camera when moving the mouse
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		camera_3d.rotate_x(-event.relative.y * MOUSE_SENSITIVITY)
		camera_3d.rotation.x = clamp(camera_3d.rotation.x, deg_to_rad(-85), deg_to_rad(85))
	
	if event.is_action_pressed("robot_action") and not is_acting:
		is_acting = true
		animation_player.play("RobotArmature|Robot_Punch")
		
	# Press Escape to free the mouse cursor (click window to re-lock)
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	# 3. Single gravity block
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Handle jump
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# Get the input direction and handle the movement/deceleration
	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if direction:
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)

	move_and_slide()
	
	# 2. Only play movement animations when NOT dancing
	if not is_acting:
		if not is_on_floor():
			animation_player.play("RobotArmature|Robot_Jump")
		elif direction != Vector3.ZERO:
			animation_player.play("RobotArmature|Robot_Walking")
		else:
			animation_player.play("RobotArmature|Robot_Idle")

func _on_animation_finished(anim_name: StringName) -> void:
	# Reset the flag once the action animation finishes
	if anim_name == "RobotArmature|Robot_Punch":
		is_acting = false
