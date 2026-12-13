class_name Interactable
extends Node3D
## Base for things the player can use. Adds a trigger zone; override prompt()/interact().

var radius := 2.2


func _make_zone(size := Vector3(3.5, 3.0, 3.5), center := Vector3(0, 1.5, 0)) -> void:
	add_to_group("interactable")
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
	area.add_child(cs)
	area.body_entered.connect(func(b): if b is Player: b.interactables.append(self))
	area.body_exited.connect(func(b): if b is Player: b.interactables.erase(self))
	add_child(area)


func prompt() -> String:
	return ""


func interact(_player: Player) -> void:
	pass


func _light(color: Color, energy: float, rng: float, pos: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.position = pos
	l.add_to_group("lamp")
	add_child(l)
	return l


func _blocker(size: Vector3, center: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
	body.add_child(cs)
	add_child(body)
	return body


func _particles(amount: int, color: Color, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	p.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	p.material_override = m
	add_child(p)
	return p
