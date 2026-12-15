extends Area3D

@export var speed := 18.0
@export var damage := 35
@export var lifetime := 3.0

var direction := Vector3.FORWARD
var shooter: Node = null
var _age := 0.0

func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)
	_align_to_direction()

func launch(fire_dir: Vector3, owner_node: Node) -> void:
	shooter = owner_node
	if fire_dir.length_squared() > 0.0001:
		direction = fire_dir.normalized()
	_align_to_direction()

func _align_to_direction() -> void:
	if direction.length_squared() > 0.0001:
		look_at(global_position + direction, Vector3.UP)

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	_age += delta
	if _age >= lifetime:
		queue_free()

func _on_body_entered(body: Node3D) -> void:
	if body == shooter:
		return
	if body.has_method("take_damage"):
		body.take_damage(damage)
	queue_free()

func _on_area_entered(area: Area3D) -> void:
	var target := area.get_parent()
	if target == shooter or area == shooter:
		return
	if target != null and target.has_method("take_damage"):
		target.take_damage(damage)
	elif area.has_method("take_damage"):
		area.take_damage(damage)
	queue_free()
