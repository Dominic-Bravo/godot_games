extends Area2D

@export var speed: float = 720.0
@export var lifetime: float = 1.4

var direction: Vector2 = Vector2.RIGHT
var time_left: float

func _ready() -> void:
    time_left = lifetime
    body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
    global_position += direction * speed * delta
    time_left -= delta
    if time_left <= 0.0:
        queue_free()

func _draw() -> void:
    draw_circle(Vector2.ZERO, 5.0, Color("#ffd166"))
    draw_circle(Vector2.ZERO, 2.0, Color("#fff4cf"))

func _on_body_entered(body: Node2D) -> void:
    if body.has_method("take_damage"):
        body.take_damage(1)
    queue_free()
