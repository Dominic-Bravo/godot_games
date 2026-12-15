extends CharacterBody2D

@export var move_speed: float = 100.0
@export var fire_rate: float = 0.16

@onready var camera: Camera2D = $Camera2D

# recoil animation 
@export var recoil_strength: float = 5.0
@export var anticipation_strength: float = 0.08

var original_scale: Vector2 = Vector2.ONE
var is_anticipating: bool = false

@export var max_charge_time: float = 2.0

var is_charging: bool = false
var charge_time: float = 0.0

# recoil

const BULLET_SCENE: PackedScene = preload("res://scenes/bullet.tscn")

var fire_cooldown: float = 0.0

func _ready() -> void:
	# Add WASD to Godot's built-in arrow-key movement actions.
	_add_key_to_action("ui_up", KEY_W)
	_add_key_to_action("ui_down", KEY_S)
	_add_key_to_action("ui_left", KEY_A)
	_add_key_to_action("ui_right", KEY_D)
	
	original_scale = scale

func screen_shake() -> void:
	var tween = create_tween()

	tween.tween_property(
		camera,
		"offset",
		Vector2(randf_range(-4, 4), randf_range(-4, 4)),
		0.03
	)

	tween.tween_property(
		camera,
		"offset",
		Vector2.ZERO,
		0.08
	)

# recoil animation 
func play_shoot_animation(direction: Vector2) -> void:
	var tween = create_tween()

	# Anticipation: compress the character.
	tween.tween_property(
		self,
		"scale",
		Vector2(0.85, 1.15),
		anticipation_strength
	)

	# Recoil: move slightly backward.
	position -= direction * recoil_strength

	# Recover to normal size.
	tween.tween_property(
		self,
		"scale",
		original_scale,
		0.12
	)

func _physics_process(delta: float) -> void:
	var input_direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	velocity = input_direction * move_speed
	move_and_slide()

	var aim_direction := get_global_mouse_position() - global_position
	if aim_direction.length_squared() > 0.001:
		rotation = aim_direction.angle()

	fire_cooldown -= delta
	if Input.is_action_just_pressed("shoot"):
		is_charging = true
		charge_time = 0.0
		
	if is_charging and Input.is_action_pressed("shoot"):
		charge_time += delta
		charge_time = min(charge_time, max_charge_time)
		
	if is_charging and Input.is_action_just_released("shoot"):
		is_charging = false

		var charge_ratio = charge_time / max_charge_time

		shoot(aim_direction.normalized(), charge_ratio)
	
	queue_redraw()



func shoot(direction: Vector2, charge: float) -> void:
	
	# recoil dunction 
	play_shoot_animation(direction)
	screen_shake()
	
	if direction == Vector2.ZERO:
		return

	var space_state = get_world_2d().direct_space_state

	var start = global_position + direction * 25.0
	var end = start + direction * 1000.0

	var query = PhysicsRayQueryParameters2D.create(start, end)
	query.collision_mask = 2

	var result = space_state.intersect_ray(query)

	if result:
		var target = result.collider

		if target.has_method("take_damage"):
			var damage = roundi(1 + charge * 9)
			target.take_damage(damage)

	var laser = Line2D.new()

	laser.add_point(start)
	laser.add_point(end if result.is_empty() else result.position)

	laser.width = lerpf(3.0, 14.0, charge)
	laser.default_color = Color.CYAN.lerp(Color.WHITE, charge)

	get_tree().current_scene.add_child(laser)
	laser.global_position = Vector2.ZERO

	await get_tree().create_timer(0.15).timeout
	laser.queue_free()

func _draw() -> void:
	# Simple player body and barrel, drawn in the player's local space.
	draw_circle(Vector2.ZERO, 14.0, Color("#54c7ff"))
	draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 32, Color("#d8f4ff"), 2.0)
	draw_line(Vector2(4, 0), Vector2(25, 0), Color("#eaf7ff"), 7.0, true)

func _add_key_to_action(action_name: StringName, key: Key) -> void:
	var key_event := InputEventKey.new()
	key_event.physical_keycode = key
	InputMap.action_add_event(action_name, key_event)
