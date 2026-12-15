extends Node3D

@export var hp := 100

func take_damage(amount: int) -> void:
	hp -= amount
	print(name, " took ", amount, " damage. Remaining HP: ", hp)
	if hp <= 0:
		queue_free()
