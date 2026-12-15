extends Node3D

@onready var particles: GPUParticles3D = $GPUParticles3D

func _ready() -> void:
	if particles:
		particles.emitting = true
		particles.finished.connect(queue_free)
	else:
		await get_tree().create_timer(1.0).timeout
		queue_free()
