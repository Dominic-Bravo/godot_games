extends CharacterBody3D

@export_group("Spell")
@export var projectile_scene: PackedScene
@export var spell_anim := "CharacterArmature|Gun_Shoot"
@export var aim_turn_speed := 12.0
@export var aim_max_distance := 60.0
@export_flags_3d_physics var aim_collision_mask := 0xFFFFFFFF

@onready var spell_spawn_point: Marker3D = _resolve_spell_spawn_point()
@onready var aim_indicator: Node3D = _resolve_aim_indicator()

var is_aiming_spell := false
var aim_direction := Vector3.BACK

@export_group("Camera")
@export var mouse_sensitivity := 0.003
@export var min_pitch_deg := -55.0
@export var max_pitch_deg := 65.0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D

@export_group("Movement")
@export var speed := 5.0
@export var sprint_speed := 8.5
@export var gravity := 9.8

@export_group("Jump")
@export var jump_velocity := 6.5
@export var double_jump_velocity := 15
@export var double_jump_window := 0.28

@export_group("Roll")
@export var roll_speed := 6.0
@export var roll_cooldown := 0.25

@export_group("Combat")
@export var punch_damage := 25
@export var max_punch_damage := 60
@export var punch_push_force := 8.0
@export var max_punch_push_force := 20.0
@export var max_charge_time := 1.0
@export var hitbox_delay := 0.22
@export var hitbox_active_duration := 0.16

@export_group("Animations")
@export var walk_anim := "CharacterArmature|Walk"
@export var idle_anim := "CharacterArmature|Idle_Neutral"
@export var run_anim := "CharacterArmature|Run"
@export var jump_anim := ""
@export var roll_anim := "CharacterArmature|Roll"
@export var punch_left_anim := "CharacterArmature|Punch_Left"
@export var punch_right_anim := "CharacterArmature|Punch_Right"

@onready var model: Node3D = $Man
@onready var animation_player: AnimationPlayer = $"Man/AnimationPlayer"
@onready var punch_hitbox: Area3D = $Man/PunchHitbox

var is_charging := false
var charge_time := 0.0
var active_punch_damage := 25
var active_punch_push_force := 8.0

var is_punching := false
var use_left_punch := true
var punch_attack_id := 0
var hit_targets_this_swing: Array[Node] = []

var is_rolling := false
var roll_direction := Vector3.FORWARD
var _roll_timer := 0.0
var _roll_cooldown_timer := 0.0

var _double_jump_window_timer := 0.0

func _resolve_spell_spawn_point() -> Marker3D:
	if has_node("Man/SpellSpawnPoint"):
		return get_node("Man/SpellSpawnPoint") as Marker3D
	if has_node("SpellSpawnPoint"):
		return get_node("SpellSpawnPoint") as Marker3D
	return null

func _resolve_aim_indicator() -> Node3D:
	if has_node("Man/SpellSpawnPoint/AimIndicator"):
		return get_node("Man/SpellSpawnPoint/AimIndicator") as Node3D
	if has_node("SpellSpawnPoint/AimIndicator"):
		return get_node("SpellSpawnPoint/AimIndicator") as Node3D
	if has_node("Man/AimIndicator"):
		return get_node("Man/AimIndicator") as Node3D
	return null

func _ready() -> void:
	_setup_camera()
	_setup_hitbox()
	_setup_animation_player()
	_setup_spell_ui()

func _setup_camera() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _setup_hitbox() -> void:
	if punch_hitbox == null:
		return
	punch_hitbox.monitoring = false
	if not punch_hitbox.body_entered.is_connected(_on_punch_hitbox_body_entered):
		punch_hitbox.body_entered.connect(_on_punch_hitbox_body_entered)
	if not punch_hitbox.area_entered.is_connected(_on_punch_hitbox_area_entered):
		punch_hitbox.area_entered.connect(_on_punch_hitbox_area_entered)

func _setup_animation_player() -> void:
	if model == null:
		push_warning("Model node not found under Player.")
	if animation_player == null:
		push_warning("AnimationPlayer not found at Man/AnimationPlayer.")
		return
	if not animation_player.animation_finished.is_connected(_on_animation_finished):
		animation_player.animation_finished.connect(_on_animation_finished)

func _handle_camera_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not is_aiming_spell:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and camera_pivot:
		camera_pivot.rotation.y -= event.relative.x * mouse_sensitivity
		var next_pitch: float = camera_pivot.rotation.x - event.relative.y * mouse_sensitivity
		camera_pivot.rotation.x = clampf(next_pitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))

func _get_camera_relative_direction(input_dir: Vector2) -> Vector3:
	if input_dir == Vector2.ZERO:
		return Vector3.ZERO

	if camera_pivot == null:
		return Vector3(input_dir.x, 0.0, input_dir.y).normalized()

	var cam_forward := -camera_pivot.global_transform.basis.z
	cam_forward.y = 0.0
	cam_forward = cam_forward.normalized()

	var cam_right := camera_pivot.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()

	var world_dir := (cam_right * input_dir.x) + (cam_forward * (-input_dir.y))
	return world_dir.normalized()

func _unhandled_input(event: InputEvent) -> void:
	_handle_camera_input(event)

	if is_rolling:
		return

	if _is_roll_just_pressed(event):
		_set_aiming_spell(false)
		_try_roll()
		return

	if _is_jump_just_pressed(event):
		_try_jump()

	if _is_spell_toggle_just_pressed(event) and not is_punching and not is_charging:
		_set_aiming_spell(not is_aiming_spell)
		return

	if animation_player == null:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if is_aiming_spell:
			if event.pressed and not is_punching:
				_fire_spell_projectile()
			return

		if event.pressed and not is_punching and not is_charging:
			_begin_charge()
		elif not event.pressed and is_charging:
			_release_charge_and_punch()

func _is_spell_toggle_just_pressed(event: InputEvent) -> bool:
	if InputMap.has_action("aim_spell"):
		return event.is_action_pressed("aim_spell") and not event.is_echo()
	return event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Q

func _is_roll_just_pressed(event: InputEvent) -> bool:
	if InputMap.has_action("roll"):
		return event.is_action_pressed("roll") and not event.is_echo()
	return event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C

func _try_roll() -> void:
	if is_rolling or is_punching or is_charging or not is_on_floor() or _roll_cooldown_timer > 0.0:
		return

	if animation_player == null or not animation_player.has_animation(roll_anim):
		push_warning("Roll animation not found: " + roll_anim)
		return

	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var move_dir := _get_camera_relative_direction(input_dir)

	if move_dir != Vector3.ZERO:
		roll_direction = move_dir
		if model:
			model.rotation.y = atan2(roll_direction.x, roll_direction.z)
	elif model:
		roll_direction = Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y)).normalized()
	else:
		roll_direction = Vector3.BACK

	is_rolling = true
	_double_jump_window_timer = 0.0
	_stop_horizontal_motion()
	animation_player.play(roll_anim)

	var clip_len := animation_player.get_animation(roll_anim).length
	_roll_timer = clip_len / maxf(absf(animation_player.speed_scale), 0.01)

func _finish_roll() -> void:
	if not is_rolling:
		return
	is_rolling = false
	_roll_timer = 0.0
	_roll_cooldown_timer = roll_cooldown
	_stop_horizontal_motion()

func _is_jump_just_pressed(event: InputEvent) -> bool:
	if InputMap.has_action("jump"):
		return event.is_action_pressed("jump") and not event.is_echo()
	return event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE

func _try_jump() -> void:
	if is_punching or is_charging or is_rolling:
		return

	if is_on_floor():
		velocity.y = jump_velocity
		_double_jump_window_timer = double_jump_window
		_play_jump_anim_if_set()
	elif _double_jump_window_timer > 0.0:
		velocity.y = double_jump_velocity
		_double_jump_window_timer = 0.0
		_play_jump_anim_if_set()

func _play_jump_anim_if_set() -> void:
	if jump_anim != "":
		_play_anim_if_needed(jump_anim)

func _begin_charge() -> void:
	is_charging = true
	charge_time = 0.0
	_stop_horizontal_motion()
	_play_anim_if_needed(idle_anim)

func _release_charge_and_punch() -> void:
	var charge_ratio := _get_charge_ratio()
	var low_dmg := mini(punch_damage, max_punch_damage)
	var high_dmg := maxi(punch_damage, max_punch_damage)
	active_punch_damage = clampi(int(round(lerp(float(punch_damage), float(max_punch_damage), charge_ratio))), low_dmg, high_dmg)

	var low_force := minf(punch_push_force, max_punch_push_force)
	var high_force := maxf(punch_push_force, max_punch_push_force)
	active_punch_push_force = clampf(lerp(punch_push_force, max_punch_push_force, charge_ratio), low_force, high_force)

	is_charging = false
	charge_time = 0.0
	_start_next_punch()

func _get_charge_ratio() -> float:
	if max_charge_time <= 0.0:
		return 1.0
	return clampf(charge_time / max_charge_time, 0.0, 1.0)

func _start_next_punch() -> void:
	var anim_name := punch_left_anim if use_left_punch else punch_right_anim
	if not animation_player.has_animation(anim_name):
		push_warning("Animation not found: " + anim_name)
		return

	is_punching = true
	use_left_punch = not use_left_punch
	punch_attack_id += 1
	hit_targets_this_swing.clear()
	_stop_horizontal_motion()
	_set_hitbox_active(false)
	animation_player.play(anim_name)
	_run_hitbox_window(punch_attack_id)

func _run_hitbox_window(attack_id: int) -> void:
	if hitbox_delay > 0.0:
		await get_tree().create_timer(hitbox_delay).timeout
	if not is_inside_tree() or not is_punching or attack_id != punch_attack_id:
		return

	_set_hitbox_active(true)

	if hitbox_active_duration > 0.0:
		await get_tree().create_timer(hitbox_active_duration).timeout
	if not is_inside_tree() or attack_id != punch_attack_id:
		return

	_set_hitbox_active(false)

func _set_hitbox_active(active: bool) -> void:
	if punch_hitbox:
		punch_hitbox.monitoring = active

func _on_punch_hitbox_body_entered(body: Node3D) -> void:
	if body is StaticBody3D and not body.is_in_group("punchable"):
		return
	_apply_punch_hit(body)

func _on_punch_hitbox_area_entered(area: Area3D) -> void:
	var owner_node := area.get_parent()
	_apply_punch_hit(owner_node if owner_node != null else area)

func _apply_punch_hit(target: Node) -> void:
	if not is_punching or target == null or target == self or target in hit_targets_this_swing:
		return
	hit_targets_this_swing.append(target)

	if target.has_method("take_damage"):
		target.take_damage(active_punch_damage)

	if target is RigidBody3D:
		var push_dir: Vector3 = (target.global_position - global_position)
		push_dir.y = 0.2
		push_dir = push_dir.normalized()
		target.apply_central_impulse(push_dir * active_punch_push_force)

func _on_animation_finished(anim_name: String) -> void:
	if anim_name == roll_anim:
		_finish_roll()
		return

	is_punching = false
	_set_hitbox_active(false)

func _physics_process(delta: float) -> void:
	if _double_jump_window_timer > 0.0:
		_double_jump_window_timer = maxf(_double_jump_window_timer - delta, 0.0)
	if _roll_cooldown_timer > 0.0:
		_roll_cooldown_timer = maxf(_roll_cooldown_timer - delta, 0.0)

	_apply_gravity(delta)

	if is_rolling:
		_roll_timer -= delta
		velocity.x = roll_direction.x * roll_speed
		velocity.z = roll_direction.z * roll_speed
		move_and_slide()
		if _roll_timer <= 0.0:
			_finish_roll()
		return

	if is_charging:
		charge_time = minf(charge_time + delta, max_charge_time)
		_damp_horizontal_motion()
		move_and_slide()
		return

	if is_punching:
		_damp_horizontal_motion()
		move_and_slide()
		return

	if is_aiming_spell:
		_update_aim_direction(delta)

	_handle_movement_and_animation()
	move_and_slide()

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

func _is_sprinting() -> bool:
	if InputMap.has_action("sprint"):
		return Input.is_action_pressed("sprint")
	return Input.is_key_pressed(KEY_SHIFT)

func _stop_horizontal_motion() -> void:
	velocity.x = 0.0
	velocity.z = 0.0

func _damp_horizontal_motion() -> void:
	velocity.x = move_toward(velocity.x, 0.0, speed)
	velocity.z = move_toward(velocity.z, 0.0, speed)

func _handle_movement_and_animation() -> void:
	if is_rolling or is_punching or is_charging:
		return

	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var direction := _get_camera_relative_direction(input_dir)

	if direction != Vector3.ZERO:
		var sprinting := _is_sprinting()
		var current_speed := sprint_speed if sprinting else speed
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed

		if model:
			model.rotation.y = atan2(direction.x, direction.z)

		_play_anim_if_needed(run_anim if sprinting else walk_anim)
	else:
		_damp_horizontal_motion()
		_play_anim_if_needed(idle_anim)

func _setup_spell_ui() -> void:
	_set_aiming_spell(false)

func _set_aiming_spell(active: bool) -> void:
	is_aiming_spell = active
	if aim_indicator:
		aim_indicator.visible = active
	if active:
		aim_direction = _get_current_facing_dir()

func _get_current_facing_dir() -> Vector3:
	if model:
		return Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y)).normalized()
	return Vector3.BACK

func _get_camera_aim_target_point() -> Vector3:
	if camera == null:
		var fallback_origin := spell_spawn_point.global_position if spell_spawn_point else global_position
		return fallback_origin + _get_current_facing_dir() * aim_max_distance

	var ray_origin := camera.global_position
	var ray_forward := -camera.global_transform.basis.z.normalized()
	var ray_end := ray_origin + ray_forward * aim_max_distance

	var space_state := get_world_3d().direct_space_state
	if space_state:
		var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_end, aim_collision_mask)
		query.exclude = [self]
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			return hit.position

	return ray_end

func _update_aim_direction(delta: float) -> void:
	var target_point := _get_camera_aim_target_point()
	var spawn_pos := spell_spawn_point.global_position if spell_spawn_point else (global_position + Vector3.UP * 1.2)
	var to_target := target_point - spawn_pos

	if to_target.length_squared() > 0.0001:
		aim_direction = to_target.normalized()

	var flat_dir := Vector3(aim_direction.x, 0.0, aim_direction.z)
	if model and flat_dir.length_squared() > 0.0001:
		flat_dir = flat_dir.normalized()
		var target_yaw := atan2(flat_dir.x, flat_dir.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_yaw, minf(aim_turn_speed * delta, 1.0))

	if aim_indicator and is_aiming_spell:
		aim_indicator.global_position = spawn_pos
		if aim_direction.length_squared() > 0.0001:
			aim_indicator.look_at(spawn_pos + aim_direction, Vector3.UP)

func _fire_spell_projectile() -> void:
	if projectile_scene == null:
		push_warning("projectile_scene is not assigned on Player.")
		return

	var spawn_pos := spell_spawn_point.global_position if spell_spawn_point else (global_position + Vector3.UP * 1.1 + aim_direction * 0.8)
	var target_point := _get_camera_aim_target_point()
	var fire_dir := target_point - spawn_pos
	if fire_dir.length_squared() > 0.0001:
		aim_direction = fire_dir.normalized()

	var projectile := projectile_scene.instantiate()
	get_tree().current_scene.add_child(projectile)

	if projectile is Node3D:
		projectile.global_position = spawn_pos

	if projectile.has_method("launch"):
		projectile.launch(aim_direction, self)

	if animation_player and spell_anim != "" and animation_player.has_animation(spell_anim):
		is_punching = true
		_stop_horizontal_motion()
		animation_player.play(spell_anim)

	_set_aiming_spell(false)

func _play_anim_if_needed(anim_name: String) -> void:
	if animation_player and animation_player.has_animation(anim_name) and animation_player.current_animation != anim_name:
		animation_player.play(anim_name)
