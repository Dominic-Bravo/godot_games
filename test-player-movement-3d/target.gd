extends StaticBody3D

@export var max_health: int = 100
var current_health: int

@onready var mesh: MeshInstance3D = $MeshInstance3D
@onready var label: Label3D = $Label3D

func _ready() -> void:
	current_health = max_health
	update_label()
	# Create a unique material so targets flash individually when hit
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mesh.material_override = mat

func take_damage(amount: int) -> void:
	current_health -= amount
	update_label()
	flash_hit()
	
	if current_health <= 0:
		# Reset the target after breaking so you can keep practicing
		label.text = "DESTROYED!"
		await get_tree().create_timer(1.0).timeout
		current_health = max_health
		update_label()

func update_label() -> void:
	label.text = "HP: " + str(current_health)

func flash_hit() -> void:
	mesh.material_override.albedo_color = Color.RED
	await get_tree().create_timer(0.1).timeout
	mesh.material_override.albedo_color = Color.WHITE
	
