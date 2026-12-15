extends Node2D

func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, Vector2(800, 600)), Color("#0e1118"))
    for x in range(0, 801, 40):
        draw_line(Vector2(x, 0), Vector2(x, 600), Color(1, 1, 1, 0.045), 1.0)
    for y in range(0, 601, 40):
        draw_line(Vector2(0, y), Vector2(800, y), Color(1, 1, 1, 0.045), 1.0)
