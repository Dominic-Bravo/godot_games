extends CharacterBody3D

@export var speed := 5.0
@export var gravity := 9.8
@export var punch_damage := 25
@export var punch_push_force := 8.0
@export var hit_effect_height_offset := 1.0
@export var walk_anim := "CharacterArmature|Walk"
@export var idle_anim := "CharacterArmature|Idle_Neutral"
@export var punch_left_anim := "CharacterArmature|Punch_Left"
@export var punch_right_anim := "CharacterArmature|Punch_Right"

# Effects
@export var hit_effect_scene: PackedScene

@onready var model: Node3D = $Man
@onready var animation_player: AnimationPlayer = $"Man/AnimationPlayer"
@onready var punch_hitbox: Area3D = $Man/PunchHitbox

var is_punching := false
var use_left_punch := true
var hit_targets_this_swing: Array[Node] = []

func _ready() -> void:
	if punch_hitbox:
		punch_hitbox.monitoring = false
		if not punch_hitbox.body_entered.is_connected(_on_punch_hitbox_body_entered):
			punch_hitbox.body_entered.connect(_on_punch_hitbox_body_entered)
		if not punch_hitbox.area_entered.is_connected(_on_punch_hitbox_area_entered):
			punch_hitbox.area_entered.connect(_on_punch_hitbox_area_entered)

	if model == null:
		push_warning("Model node not found under Player. Check the Scene tree name.")
	if animation_player:
		print(animation_player.get_animation_list())
		if not animation_player.animation_finished.is_connected(_on_animation_finished):
			animation_player.animation_finished.connect(_on_animation_finished)
	else:
		push_warning("AnimationPlayer not found! Check its path in the Scene tree.")

# Effects
func _spawn_hit_effect(world_pos: Vector3) -> void:
	if hit_effect_scene == null:
		push_warning("hit_effect_scene is not assigned in the Inspector!")
		return
	var effect := hit_effect_scene.instantiate()
	get_tree().current_scene.add_child(effect)
	if effect is Node3D:
		effect.global_position = world_pos + Vector3.UP * hit_effect_height_offset

func _unhandled_input(event: InputEvent) -> void:
	if is_punching or animation_player == null:
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var chosen_anim := punch_left_anim if use_left_punch else punch_right_anim
		if animation_player.has_animation(chosen_anim):
			is_punching = true
			use_left_punch = not use_left_punch
			hit_targets_this_swing.clear()
			velocity.x = 0.0
			velocity.z = 0.0
			animation_player.play(chosen_anim)
			_set_hitbox_active(true)
		else:
			push_warning("Animation not found: " + chosen_anim)

func _set_hitbox_active(active: bool) -> void:
	if punch_hitbox:
		punch_hitbox.monitoring = active

func _on_punch_hitbox_body_entered(body: Node3D) -> void:
	if not is_punching or body == self or body in hit_targets_this_swing:
		return
	if body is StaticBody3D and not body.is_in_group("punchable"):
		return

	hit_targets_this_swing.append(body)
	print("Punch hit body: ", body.name)

	var spawn_pos := punch_hitbox.global_position if punch_hitbox else (body.global_position + Vector3.UP * hit_effect_height_offset)
	_spawn_hit_effect(spawn_pos)

	if body.has_method("take_damage"):
		body.take_damage(punch_damage)

	if body is RigidBody3D:
		var push_dir := (body.global_position - global_position)
		push_dir.y = 0.2
		push_dir = push_dir.normalized()
		body.apply_central_impulse(push_dir * punch_push_force)

func _on_punch_hitbox_area_entered(area: Area3D) -> void:
	var owner_node := area.get_parent()
	if not is_punching or owner_node == null or owner_node == self or owner_node in hit_targets_this_swing:
		return
	hit_targets_this_swing.append(owner_node)

	if owner_node is Node3D:
		_spawn_hit_effect(owner_node.global_position)
	else:
		_spawn_hit_effect(area.global_position)

	if owner_node.has_method("take_damage"):
		owner_node.take_damage(punch_damage)
	elif area.has_method("take_damage"):
		area.take_damage(punch_damage)

func _on_animation_finished(_anim_name: String) -> void:
	is_punching = false
	_set_hitbox_active(false)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if is_punching:
		velocity.x = move_toward(velocity.x, 0.0, speed)
		velocity.z = move_toward(velocity.z, 0.0, speed)
		move_and_slide()
		return

	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var direction := Vector3(input_dir.x, 0.0, input_dir.y).normalized()

	if direction != Vector3.ZERO:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		if model:
			model.rotation.y = atan2(direction.x, direction.z)
		if animation_player and animation_player.has_animation(walk_anim) and animation_player.current_animation != walk_anim:
			animation_player.play(walk_anim)
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed)
		velocity.z = move_toward(velocity.z, 0.0, speed)
		if animation_player and animation_player.has_animation(idle_anim) and animation_player.current_animation != idle_anim:
			animation_player.play(idle_anim)

	move_and_slide()
