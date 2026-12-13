class_name ExitDoor
extends Node3D
## Sunlight through the castle's last doorway. Touching it wins the game.

signal reached


## `d` points from this cell toward the wall the doorway is in.
func setup(d: Vector2i) -> void:
	rotation.y = atan2(-float(d.x), -float(d.y))   # local -Z faces the wall
	var sun := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.8, 3.6)
	sun.mesh = q
	var m := Models.mat(Color(1.0, 0.95, 0.7), 4.0)
	m.disable_fog = true
	sun.material_override = m
	sun.position = Vector3(0, 1.8, -0.97)
	add_child(sun)
	var wood := Models.textured("planks", Color(0.7, 0.5, 0.38))
	for x in [-1.0, 1.0]:
		add_child(Models.box(Vector3(0.2, 3.8, 0.3), wood, Vector3(x * 0.95, 1.9, -0.9)))
	add_child(Models.box(Vector3(2.1, 0.25, 0.3), wood, Vector3(0, 3.8, -0.9)))
	var rays := CPUParticles3D.new()
	rays.amount = 20
	rays.lifetime = 2.0
	rays.position = Vector3(0, 1.8, -0.8)
	rays.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rays.emission_box_extents = Vector3(0.8, 1.6, 0.1)
	rays.direction = Vector3(0, 0, 1)
	rays.spread = 20
	rays.gravity = Vector3.ZERO
	rays.initial_velocity_min = 0.3
	rays.initial_velocity_max = 0.7
	rays.mesh = SphereMesh.new()
	(rays.mesh as SphereMesh).radius = 0.04
	(rays.mesh as SphereMesh).height = 0.08
	rays.material_override = Models.mat(Color(1, 0.95, 0.7), 3.0, 0.8)
	add_child(rays)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.95, 0.75)
	light.light_energy = 3.0
	light.omni_range = 8.0
	light.position = Vector3(0, 1.8, 0.5)
	add_child(light)
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 3.0, 1.6)
	cs.shape = box
	cs.position = Vector3(0, 1.5, -0.3)
	area.add_child(cs)
	area.body_entered.connect(func(b): if b is Player: reached.emit())
	add_child(area)
