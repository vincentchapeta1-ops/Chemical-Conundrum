class_name ExitDoor
extends Node3D
## Sunlight beyond the castle gate. Touching it wins the game.

signal reached


func setup(along_x: bool) -> void:
	if along_x:
		rotation.y = PI / 2.0
	var sun := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.0, Level.WALL_H)
	sun.mesh = q
	sun.material_override = Models.mat(Color(1.0, 0.95, 0.7), 4.0)
	sun.position = Vector3(0, Level.WALL_H / 2.0, -0.9)
	add_child(sun)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.95, 0.75)
	light.light_energy = 3.0
	light.omni_range = 8.0
	light.position = Vector3(0, 1.8, 0.5)
	add_child(light)
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 3.0, 1.2)
	cs.shape = box
	cs.position = Vector3(0, 1.5, -0.2)
	area.add_child(cs)
	area.body_entered.connect(func(b): if b is Player: reached.emit())
	add_child(area)
