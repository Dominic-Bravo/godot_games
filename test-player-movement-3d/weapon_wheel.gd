extends Control

@export var player_path: NodePath = NodePath("../../Player")
@export var weapon_label_path: NodePath = NodePath("../WeaponLabel")
@export var wheel_radius: float = 120.0

@onready var ring: Control = $Ring

var player: Node = null
var weapon_label: Label = null
var selected_index: int = 0
var buttons: Array[Button] = []

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	if has_node(player_path):
		player = get_node(player_path)
	if has_node(weapon_label_path):
		weapon_label = get_node(weapon_label_path) as Label
	call_deferred("_rebuild_buttons")
	call_deferred("_sync_weapon_label")

func _rebuild_buttons() -> void:
	for child in ring.get_children():
		child.queue_free()
	buttons.clear()

	if player == null or not ("weapons" in player):
		return

	var count: int = player.weapons.size()
	if count == 0:
		return

	for i in range(count):
		var weapon_node: Node = player.weapons[i]
		var btn := Button.new()
		btn.text = weapon_node.name
		btn.custom_minimum_size = Vector2(110, 42)
		btn.mouse_filter = Control.MOUSE_FILTER_STOP

		# Start at top (-PI/2) and space all weapons evenly around the full circle (TAU)
		var angle: float = -PI * 0.5 + (TAU * float(i) / float(count))
		var circle_pos := Vector2(cos(angle), sin(angle)) * wheel_radius
		btn.position = circle_pos - (btn.custom_minimum_size * 0.5)

		var idx := i
		btn.pressed.connect(func() -> void:
			_select_weapon(idx, true)
		)

		ring.add_child(btn)
		buttons.append(btn)

	selected_index = player.active_weapon_index if "active_weapon_index" in player else 0
	_highlight_selected()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("weapon_wheel"):
		if visible:
			close_wheel()
		else:
			open_wheel()
		get_viewport().set_input_as_handled()
		return

	if not visible:
		return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle_weapon(-1)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle_weapon(1)
			get_viewport().set_input_as_handled()

func open_wheel() -> void:
	if buttons.is_empty():
		_rebuild_buttons()
	if player and "active_weapon_index" in player:
		selected_index = player.active_weapon_index
	_highlight_selected()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_wheel() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _cycle_weapon(step: int) -> void:
	if buttons.is_empty():
		return
	var next_index := posmod(selected_index + step, buttons.size())
	_select_weapon(next_index, false)

func _select_weapon(index: int, should_close: bool) -> void:
	selected_index = posmod(index, buttons.size())
	if player and player.has_method("equip_weapon"):
		player.equip_weapon(selected_index)
	_highlight_selected()
	_sync_weapon_label()
	if should_close:
		close_wheel()

func _highlight_selected() -> void:
	for i in range(buttons.size()):
		var btn := buttons[i]
		var active := (i == selected_index)
		btn.modulate = Color(1.0, 0.85, 0.2, 1.0) if active else Color(0.85, 0.85, 0.85, 0.85)
		btn.scale = Vector2(1.08, 1.08) if active else Vector2.ONE

func _sync_weapon_label() -> void:
	if weapon_label == null or player == null:
		return
	if "weapons" in player and not player.weapons.is_empty():
		var idx: int = player.active_weapon_index if "active_weapon_index" in player else selected_index
		weapon_label.text = player.weapons[posmod(idx, player.weapons.size())].name
