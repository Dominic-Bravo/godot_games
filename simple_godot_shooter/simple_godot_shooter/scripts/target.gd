extends StaticBody2D

@export var health: int = 5

func _draw() -> void:
    draw_circle(Vector2.ZERO, 18.0, Color("#ff5d73"))
    draw_arc(Vector2.ZERO, 18.0, 0.0, TAU, 40, Color("#ffe1e5"), 2.0)
    draw_circle(Vector2.ZERO, 7.0, Color("#7d2034"))

func take_damage(amount: int) -> void:
    health -= amount
    queue_redraw()
    if health <= 0:
        queue_free()
