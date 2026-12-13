class_name DarkZone
extends Node3D
## A place with no light at all (see LevelData.DARK). A flare potion thrown into
## it lights every brazier inside and the darkness lifts for good.

signal lit_up(zone_name: String)

var zone_name := ""
var rect: Rect2i
var lit := false
var level: Level
var _braziers: Array = []   # [{pos, flame, light}]


func setup(lv: Level, n: String, r: Rect2i) -> void:
	level = lv
	zone_name = n
	rect = r
	add_to_group("potion_target")
	for cell in level.object_cells("B"):
		if rect.has_point(cell):
			_add_brazier(level.cell_pos(cell.x, cell.y) + _toward_walls(cell) * 0.62)


## Braziers stand against the walls (in a corner if there is one), out of the way.
func _toward_walls(cell: Vector2i) -> Vector3:
	var sum := Vector2.ZERO
	var first := Vector2.ZERO
	for d: Vector2i in Level.NEIGHBORS_4:
		if level.is_wall(cell.x + d.x, cell.y + d.y):
			sum += Vector2(d)
			if first == Vector2.ZERO:
				first = Vector2(d)
	var v := sum.normalized() if sum.length() > 0.1 else first
	return Vector3(v.x, 0, v.y)


func contains(p: Vector3) -> bool:
	return rect.has_point(level.cell_at(p))


func obstacle() -> String:
	return "dark"


func aim_points(_kind: String) -> Array:
	if lit:
		return []
	return _braziers.map(func(b): return b["pos"] + Vector3(0, 1.0, 0))


func hit(point: Vector3, _kind: String) -> bool:
	if lit:
		return false
	if rect.grow(1).has_point(level.cell_at(point)):
		return true
	for b in _braziers:
		if (b["pos"] as Vector3).distance_to(point) < 2.5:
			return true
	return false


func on_potion(k: String, point: Vector3) -> void:
	if k != "flare":
		GameState.toast.emit(GameState.WRONG["dark"].get(k, "Nothing happens."))
		return
	GameState.toast.emit("FLASH! Burning magnesium releases energy as brilliant LIGHT (and heat). The braziers catch fire, and the %s is lit!" % zone_name)
	light_up(point)


func light_up(from := Vector3.ZERO) -> void:
	if lit:
		return
	lit = true
	remove_from_group("potion_target")
	# A blinding flash where the flare burst...
	if from != Vector3.ZERO:
		var flash := OmniLight3D.new()
		flash.light_color = Color(1, 1, 0.92)
		flash.light_energy = 12.0
		flash.omni_range = 16.0
		add_child(flash)
		flash.global_position = from + Vector3(0, 1.0, 0)
		var tw := create_tween()
		tw.tween_property(flash, "light_energy", 0.0, 1.8)
		tw.tween_callback(flash.queue_free)
	# ...then the braziers light one after another, nearest first.
	var order := _braziers.duplicate()
	order.sort_custom(func(a, b): return (a["pos"] as Vector3).distance_to(from) < (b["pos"] as Vector3).distance_to(from))
	for i in order.size():
		get_tree().create_timer(0.2 + i * 0.18).timeout.connect(_ignite.bind(order[i]))
	lit_up.emit(zone_name)


func _ignite(b: Dictionary) -> void:
	(b["flame"] as CPUParticles3D).emitting = true
	(b["core"] as Node3D).visible = true
	var light: OmniLight3D = b["light"]
	light.visible = true
	create_tween().tween_property(light, "light_energy", 2.6, 0.5)


func _add_brazier(pos: Vector3) -> void:
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = pos
	var iron := Models.mat(Color(0.16, 0.15, 0.17))
	holder.add_child(Models.cylinder(0.08, 0.9, iron, Vector3(0, 0.45, 0)))
	holder.add_child(Models.cylinder(0.35, 0.08, iron, Vector3(0, 0.04, 0)))
	holder.add_child(Models.cylinder(0.45, 0.3, iron, Vector3(0, 1.0, 0), 0.25))
	holder.add_child(Models.cylinder(0.36, 0.05, Models.mat(Color(0.12, 0.1, 0.1)), Vector3(0, 1.14, 0)))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.32
	shape.height = 1.2
	cs.shape = shape
	cs.position.y = 0.6
	body.add_child(cs)
	holder.add_child(body)
	var core := Models.sphere(0.28, Models.mat(Color(1.0, 0.85, 0.5), 4.0), Vector3(0, 1.25, 0))
	core.scale = Vector3(1, 0.6, 1)
	core.visible = false
	holder.add_child(core)
	var flame := CPUParticles3D.new()
	flame.amount = 26
	flame.lifetime = 0.7
	flame.emitting = false
	flame.position.y = 1.2
	flame.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flame.emission_sphere_radius = 0.22
	flame.direction = Vector3.UP
	flame.spread = 12
	flame.gravity = Vector3.ZERO
	flame.initial_velocity_min = 1.2
	flame.initial_velocity_max = 2.0
	flame.mesh = SphereMesh.new()
	(flame.mesh as SphereMesh).radius = 0.12
	(flame.mesh as SphereMesh).height = 0.24
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame.material_override = m
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.95, 0.7, 1))
	grad.set_color(1, Color(1.0, 0.3, 0.05, 0))
	flame.color_ramp = grad
	holder.add_child(flame)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.5)
	light.light_energy = 0.0
	light.omni_range = 11.0
	light.position.y = 1.8
	light.visible = false
	holder.add_child(light)
	_braziers.append({"pos": pos, "flame": flame, "light": light, "core": core})
