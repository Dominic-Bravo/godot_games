extends Area3D

@export var speed: float = 100
@export var damage: int = 25
@export var max_distance: float = 100.0

@onready var cleanup_timer: Timer = $CleanupTimer

var traveled_distance: float = 0.0

func _ready() -> void:
	monitoring = true
	body_entered.connect(_on_body_entered)
	if cleanup_timer:
		cleanup_timer.timeout.connect(queue_free)

func _physics_process(delta: float) -> void:
	var step := -global_transform.basis.z * speed * delta
	global_position += step
	traveled_distance += step.length()
	if traveled_distance >= max_distance:
		queue_free()

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		return
	if body.has_method("take_damage"):
		body.take_damage(damage)
	queue_free()
