extends Node3D

@export var damage: int = 15
@export var max_range: float = 100.0
@export var beam_duration: float = 0.08
@export var recoil_kick: float = 0.08

@onready var mesh: Node3D = $MeshInstance3D
@onready var muzzle: Marker3D = $Muzzle
var default_mesh_pos: Vector3

func _ready() -> void:
	if mesh:
		default_mesh_pos = mesh.position

func _process(delta: float) -> void:
	if mesh:
		mesh.position = mesh.position.lerp(default_mesh_pos, delta * 15.0)

func fire(aim_point: Vector3) -> void:
	if mesh:
		mesh.position.z += recoil_kick

	var start_pos: Vector3 = muzzle.global_position
	var to_target: Vector3 = aim_point - start_pos
	if to_target.length() <= 0.05:
		return

	var dir: Vector3 = to_target.normalized()
	var end_pos: Vector3 = start_pos + (dir * min(to_target.length(), max_range))

	var query := PhysicsRayQueryParameters3D.create(start_pos, end_pos)
	query.collision_mask = 1
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)

	if not hit.is_empty():
		end_pos = hit.position
		var collider: Object = hit.collider
		if collider and collider.has_method("take_damage"):
			collider.take_damage(damage)

	_spawn_beam(start_pos, end_pos)

func _spawn_beam(start_pos: Vector3, end_pos: Vector3) -> void:
	var diff: Vector3 = end_pos - start_pos
	var length: float = diff.length()
	if length <= 0.01:
		return

	var beam := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.015
	cylinder.bottom_radius = 0.015
	cylinder.height = 1.0
	cylinder.radial_segments = 8

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.15, 0.15, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.1, 0.1, 1.0)
	mat.emission_energy_multiplier = 3.0
	cylinder.material = mat

	beam.mesh = cylinder
	get_tree().current_scene.add_child(beam)
	beam.global_position = (start_pos + end_pos) * 0.5

	var dir: Vector3 = diff.normalized()
	var up_ref: Vector3 = Vector3.FORWARD if abs(dir.dot(Vector3.UP)) > 0.99 else Vector3.UP
	var x_axis: Vector3 = up_ref.cross(dir).normalized()
	var z_axis: Vector3 = dir.cross(x_axis).normalized()
	beam.global_transform.basis = Basis(x_axis, dir, z_axis)
	beam.scale = Vector3(1.0, length, 1.0)

	get_tree().create_timer(beam_duration).timeout.connect(beam.queue_free)
