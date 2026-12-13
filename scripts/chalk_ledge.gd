class_name ChalkLedge
extends StaticBody3D
## The chalk potion's precipitate, splashed on a rough stone wall: the white
## solid settles out and hardens into a ledge sticking out of the wall.

const WIDTH := 2.0
const DEPTH := 1.3
const THICK := 0.35

var _mesh: Node3D


## `normal` points out of the wall; `top` is the height of the ledge's top.
func setup(wall_point: Vector3, normal: Vector3, top: float) -> void:
	add_to_group("chalk")
	var n := Vector3(normal.x, 0, normal.z).normalized()
	global_basis = Basis.looking_at(-n, Vector3.UP)     # +Z sticks out of the wall
	global_position = Vector3(wall_point.x, top, wall_point.z) - n * 0.04
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(WIDTH, THICK, DEPTH)
	cs.shape = shape
	cs.position = Vector3(0, -THICK / 2.0, DEPTH / 2.0)
	add_child(cs)
	var chalk := Models.mat(Color(0.98, 0.97, 0.92), 0.35)
	chalk.roughness = 1.0
	_mesh = Node3D.new()
	add_child(_mesh)
	_mesh.add_child(Models.box(Vector3(WIDTH, THICK, DEPTH), chalk, Vector3(0, -THICK / 2.0, DEPTH / 2.0)))
	# Drips and lumps, so it looks splashed on rather than built.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(wall_point.x * 13.0 + wall_point.z * 7.0 + top * 3.0))
	for i in 6:
		var w := rng.randf_range(0.15, 0.35)
		var h := rng.randf_range(0.2, 0.6)
		_mesh.add_child(Models.box(Vector3(w, h, w), chalk,
			Vector3(rng.randf_range(-0.85, 0.85), -THICK - h / 2.0 + 0.05, rng.randf_range(0.05, 0.4))))
	for i in 4:
		var lump := Models.sphere(rng.randf_range(0.12, 0.22), chalk,
			Vector3(rng.randf_range(-0.8, 0.8), 0.0, rng.randf_range(0.2, DEPTH - 0.2)))
		lump.scale = Vector3(1.4, 0.45, 1.2)
		_mesh.add_child(lump)
	# Grows out of the wall as the solid settles out of the splash.
	_mesh.scale = Vector3(1.1, 0.2, 0.05)
	var tw := create_tween()
	tw.tween_property(_mesh, "scale", Vector3(1.05, 1.2, 0.8), 0.3).set_ease(Tween.EASE_OUT)
	tw.tween_property(_mesh, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var dust := CPUParticles3D.new()
	dust.one_shot = true
	dust.explosiveness = 0.7
	dust.amount = 30
	dust.lifetime = 1.0
	dust.position = Vector3(0, -0.1, DEPTH / 2.0)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(1, 0.1, 0.6)
	dust.direction = Vector3.UP
	dust.spread = 70
	dust.initial_velocity_min = 0.5
	dust.initial_velocity_max = 1.6
	dust.gravity = Vector3(0, -1, 0)
	dust.mesh = SphereMesh.new()
	(dust.mesh as SphereMesh).radius = 0.1
	(dust.mesh as SphereMesh).height = 0.2
	dust.material_override = Models.mat(Color(0.95, 0.95, 0.9), 0.3, 0.6)
	add_child(dust)
	dust.emitting = true


func top() -> float:
	return global_position.y


## Crumbles away (only the newest few ledges are kept).
func crumble() -> void:
	remove_from_group("chalk")
	collision_layer = 0
	var tw := create_tween()
	tw.tween_property(_mesh, "scale", Vector3(1.1, 0.05, 0.05), 0.5)
	tw.tween_callback(queue_free)
