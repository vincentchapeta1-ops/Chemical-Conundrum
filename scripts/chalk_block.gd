class_name ChalkBlock
extends StaticBody3D
## The chalk potion's precipitate: a white solid that settles out and hardens
## into a 2 m block you can stand on.

const SIZE := 2.0

var _mesh: Node3D


func _ready() -> void:
	add_to_group("chalk_block")
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * SIZE
	cs.shape = shape
	cs.position.y = SIZE / 2.0
	add_child(cs)
	_mesh = Models.instance(Level.BLOCK)
	_mesh.scale = Vector3.ONE * SIZE
	# Bright, smooth white: easy to tell apart from the castle's grey stone.
	var m := Models.mat(Color(0.98, 0.97, 0.92), 0.45)
	m.roughness = 1.0
	Models._apply(_mesh, m)
	add_child(_mesh)
	# Settles out of the splash as a cloudy white solid, then hardens.
	_mesh.scale = Vector3(SIZE * 1.15, 0.05, SIZE * 1.15)
	var tw := create_tween()
	tw.tween_property(_mesh, "scale", Vector3(SIZE * 1.05, SIZE * 0.6, SIZE * 1.05), 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_property(_mesh, "scale", Vector3.ONE * SIZE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var dust := CPUParticles3D.new()
	dust.one_shot = true
	dust.explosiveness = 0.7
	dust.amount = 40
	dust.lifetime = 1.2
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(1, 0.2, 1)
	dust.direction = Vector3.UP
	dust.spread = 60
	dust.initial_velocity_min = 0.5
	dust.initial_velocity_max = 1.8
	dust.gravity = Vector3(0, -1, 0)
	dust.mesh = SphereMesh.new()
	(dust.mesh as SphereMesh).radius = 0.12
	(dust.mesh as SphereMesh).height = 0.24
	dust.material_override = Models.mat(Color(0.95, 0.95, 0.9), 0.3, 0.6)
	add_child(dust)
	dust.emitting = true


func top() -> float:
	return global_position.y + SIZE


## Crumbles away (only the newest few blocks are kept).
func crumble() -> void:
	remove_from_group("chalk_block")
	collision_layer = 0
	var tw := create_tween()
	tw.tween_property(_mesh, "scale", Vector3(SIZE * 1.1, 0.02, SIZE * 1.1), 0.5)
	tw.tween_callback(queue_free)
