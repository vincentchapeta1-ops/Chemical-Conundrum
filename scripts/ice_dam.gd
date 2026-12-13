class_name IceDam
extends Node3D
## A thick plug of ice (LevelData "D") frozen into the mouth of the castle's
## old water pipe, up on a ledge. Melt it with a heat potion and the water
## pours out over the ledge and fills the basin below.

signal melted

const SIZE := Vector3(3.4, 2.6, 0.8)   # sticks out 0.8 m: room to stand in front of it

var basin: Moat
var is_melted := false
var _ice: Node3D
var _body: StaticBody3D
var _fall: CPUParticles3D
var _label: Label3D


## `d` points from this cell toward the wall the pipe is in.
func setup(d: Vector2i, cell_centre_x_shift: float) -> void:
	add_to_group("potion_target")
	rotation.y = atan2(-float(d.x), -float(d.y))       # local -Z faces the wall
	position += global_basis * Vector3(cell_centre_x_shift, 0, 0)
	var iron := Models.mat(Color(0.2, 0.19, 0.22))
	# The pipe mouth: a dark round hole with an iron rim, in the wall.
	var hole := Models.cylinder(1.3, 0.1, Models.mat(Color(0.03, 0.03, 0.05)), Vector3(0, 1.4, -0.98))
	hole.rotation.x = PI / 2.0
	add_child(hole)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.25
	tm.outer_radius = 1.5
	rim.mesh = tm
	rim.material_override = iron
	rim.rotation.x = PI / 2.0
	rim.position = Vector3(0, 1.4, -0.95)
	add_child(rim)
	_ice = Node3D.new()
	add_child(_ice)
	var ice_mat := Models.mat(Color(0.7, 0.9, 1.0), 0.5, 0.8)
	ice_mat.roughness = 0.05
	ice_mat.metallic_specular = 1.0
	_ice.add_child(Models.box(SIZE, ice_mat, Vector3(0, SIZE.y / 2.0, -1.0 + SIZE.z / 2.0)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 7:
		var shard := Models.mesh_node(PrismMesh.new(), ice_mat,
			Vector3(rng.randf_range(-1.5, 1.5), rng.randf_range(0.3, 2.4), -1.0 + SIZE.z + 0.05))
		(shard.mesh as PrismMesh).size = Vector3(0.4, rng.randf_range(0.5, 0.9), 0.3)
		shard.rotation.z = rng.randf_range(-0.6, 0.6)
		_ice.add_child(shard)
	_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = SIZE
	cs.shape = box
	cs.position = Vector3(0, SIZE.y / 2.0, -1.0 + SIZE.z / 2.0)
	_body.add_child(cs)
	add_child(_body)
	_label = Label3D.new()
	_label.font = ThemeDB.fallback_font
	_label.text = "Ice dam"
	_label.font_size = 84
	_label.outline_size = 16
	_label.pixel_size = 0.004
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position = Vector3(0, SIZE.y + 0.5, 0)
	add_child(_label)
	_fall = _make_waterfall()
	add_child(_fall)


func _make_waterfall() -> CPUParticles3D:
	var f := CPUParticles3D.new()
	f.emitting = false
	f.amount = 160
	f.lifetime = 1.4
	f.local_coords = false
	f.position = Vector3(0, 0.3, 0.9)
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	f.emission_box_extents = Vector3(1.4, 0.1, 0.1)
	f.direction = Vector3(0, 0, 1)
	f.spread = 6
	f.gravity = Vector3(0, -14, 0)
	f.initial_velocity_min = 1.5
	f.initial_velocity_max = 2.5
	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	f.mesh = mesh
	f.scale_amount_min = 1.0
	f.scale_amount_max = 2.2
	f.material_override = Models.mat(Color(0.55, 0.78, 1.0), 0.4, 0.75)
	return f


func obstacle() -> String:
	return "ice"


## Only from up on the ledge: from the floor below you can't see the dam.
func aim_points(_kind: String) -> Array:
	if is_melted:
		return []
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or p.global_position.y < global_position.y - 0.6:
		return []
	return [global_position + global_basis * Vector3(0, 1.3, -0.4)]


func hit(point: Vector3, _kind: String) -> bool:
	if is_melted:
		return false
	var local := to_local(point)
	return absf(local.x) < SIZE.x / 2.0 + 0.25 and local.y > -0.2 and local.y < SIZE.y + 0.4 \
		and local.z > -1.2 and local.z < SIZE.z - 1.0 + 0.6


func on_potion(k: String, _point: Vector3) -> void:
	if k != "heat":
		GameState.toast.emit(GameState.WRONG["ice"].get(k, "Nothing happens."))
		return
	melt()


func melt() -> void:
	if is_melted:
		return
	is_melted = true
	remove_from_group("potion_target")
	_body.queue_free()
	_label.visible = false
	GameState.toast.emit("The heat potion RELEASES thermal energy into the ice. It melts, and the water behind it gushes out of the pipe and down into the basin!")
	var tw := create_tween()
	tw.tween_property(_ice, "scale", Vector3(0.7, 0.05, 0.7), 1.6)
	tw.tween_callback(_ice.queue_free)
	get_tree().create_timer(0.8).timeout.connect(func():
		_fall.emitting = true
		if basin:
			basin.fill(5.0))
	get_tree().create_timer(9.0).timeout.connect(func(): _fall.amount = 40)
	melted.emit()
