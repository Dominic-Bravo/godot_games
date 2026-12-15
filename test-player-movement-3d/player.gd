extends CharacterBody3D

@onready var weapon_wheel: Control = get_tree().current_scene.get_node_or_null("../CanvasLayer/WeaponWheel")

const SPEED = 10
const JUMP_VELOCITY = 10
const MOUSE_SENSITIVITY = 0.002
const BULLET_SCENE: PackedScene = preload("res://bullet.tscn")

@export var shoulder_offset: float = 0.7
@export var auto_shoulder_switch: bool = true
@export var look_switch_threshold: float = 45.0
var shoulder_side: float = 1.0 # 1.0 = right shoulder, -1.0 = left shoulder
var look_turn_accum: float = 0.0

@onready var body_mesh: MeshInstance3D = $MeshInstance3D # optional if you have one

@export var gun_damage: int = 25
@export var bullet_speed: float = 15.0
@export var min_zoom: float = 0.0
@export var max_zoom: float = 6.0
@export var zoom_step: float = 0.5

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var muzzle: Marker3D = $Muzzle
@onready var raycast: RayCast3D = $CameraPivot/SpringArm3D/Camera3D/RayCast3D
@onready var gun_mesh: MeshInstance3D = $GunBody
var default_gun_pos: Vector3

@onready var weapon_mount: Node3D = $WeaponMount
@onready var weapons: Array[Node3D] = [
	$WeaponMount/BulletWeapon,
	$WeaponMount/LaserWeapon
]
var active_weapon_index: int = 0

@export var third_person_crosshair_x_offset: float = 24.0 # pixels in third person

@onready var crosshair: ColorRect = get_tree().current_scene.get_node_or_null("CanvasLayer/ColorRect")

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	spring_arm.spring_length = min_zoom
	default_gun_pos = gun_mesh.position
	_update_crosshair_position()


func _input(event: InputEvent) -> void:
	if weapon_wheel and weapon_wheel.visible:
		return
	
	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return

	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return

	if event is InputEventMouseMotion:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		camera_pivot.rotate_x(-event.relative.y * MOUSE_SENSITIVITY)
		camera_pivot.rotation.x = clamp(camera_pivot.rotation.x, deg_to_rad(-80), deg_to_rad(80))

		if auto_shoulder_switch and spring_arm.spring_length > 0.1:
			look_turn_accum += event.relative.x
			if look_turn_accum >= look_switch_threshold:
				shoulder_side = -1.0 # Looking right -> left shoulder
				look_turn_accum = 0.0
			elif look_turn_accum <= -look_switch_threshold:
				shoulder_side = 1.0 # Looking left -> right shoulder
				look_turn_accum = 0.0

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			spring_arm.spring_length = clamp(spring_arm.spring_length - zoom_step, min_zoom, max_zoom)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			spring_arm.spring_length = clamp(spring_arm.spring_length + zoom_step, min_zoom, max_zoom)

	if event.is_action_pressed("shoulder_left"):
		shoulder_side = -1.0
		look_turn_accum = 0.0
	elif event.is_action_pressed("shoulder_right"):
		shoulder_side = 1.0
		look_turn_accum = 0.0


func equip_weapon(index: int) -> void:
	if weapons.is_empty():
		return
		
	active_weapon_index = posmod(index, weapons.size())
	for i in range(weapons.size()):
		var weapon := weapons[i]
		var equipped := (i == active_weapon_index)
		weapon.visible = equipped
		weapon.set_process(equipped)

func _update_crosshair_position() -> void:
	if crosshair == null:
		return
	var viewport_center: Vector2 = get_viewport().get_visible_rect().size * 0.5
	var offset_x: float = 0.0
	if spring_arm.spring_length > 0.1:
		offset_x = shoulder_side * third_person_crosshair_x_offset

	var target_center: Vector2 = viewport_center + Vector2(offset_x, 0.0)
	crosshair.position = target_center - (crosshair.size * 0.5)


func _get_crosshair_screen_center() -> Vector2:
	if crosshair != null:
		return crosshair.position + (crosshair.size * 0.5)
	return get_viewport().get_visible_rect().size * 0.5


func _physics_process(delta: float) -> void:
	# Gravity
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Jump
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var is_third_person := spring_arm.spring_length > 0.1
	if body_mesh:
		body_mesh.visible = is_third_person

	var target_x: float = shoulder_side * shoulder_offset if is_third_person else 0.0
	camera_pivot.position.x = lerp(camera_pivot.position.x, target_x, delta * 12.0)
	_update_crosshair_position()

	# WASD Movement
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if direction:
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)

	move_and_slide()

	# Shooting
	if Input.is_action_just_pressed("shoot"):
		shoot()

	# Smoothly return gun from recoil
	gun_mesh.position = gun_mesh.position.lerp(default_gun_pos, delta * 15.0)


func shoot() -> void:
	if weapons.is_empty():
		return

	var screen_pos: Vector2 = _get_crosshair_screen_center()
	var ray_origin: Vector3 = camera.project_ray_origin(screen_pos)
	var ray_dir: Vector3 = camera.project_ray_normal(screen_pos)

	var from_pos: Vector3 = ray_origin
	if spring_arm.spring_length > 0.1:
		var dist_to_player: float = ray_origin.distance_to(global_position)
		from_pos = ray_origin + (ray_dir * (dist_to_player + 1.5))

	var to_pos: Vector3 = from_pos + (ray_dir * 100.0)
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos)
	query.exclude = [self]
	query.collision_mask = 1

	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var aim_point: Vector3 = hit.position if not hit.is_empty() else to_pos

	weapons[active_weapon_index].fire(aim_point)
