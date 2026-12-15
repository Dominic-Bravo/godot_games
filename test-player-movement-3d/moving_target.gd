extends "res://target.gd"

@export var move_distance: float = 3.0
@export var move_speed: float = 2.0

var start_x: float
var elapsed: float = 0.0

func _ready() -> void:
	super._ready()
	start_x = position.x

func _process(delta: float) -> void:
	elapsed += delta * move_speed
	position.x = start_x + sin(elapsed) * move_distance
