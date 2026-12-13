class_name FlyingBook
extends AnimatableBody3D
## A huge enchanted spellbook flapping its covers like wings (LevelData.BOOKS).
## It glides back and forth between two points: stand on its pages to ride it.

const SIZE := Vector3(2.4, 0.3, 1.7)  # the open pages you stand on
const COVERS := [Color(0.55, 0.12, 0.14), Color(0.13, 0.25, 0.55), Color(0.15, 0.42, 0.25)]

var from := Vector3.ZERO      # world position of the middle of the top, at each end
var to := Vector3.ZERO
var period := 5.0
var phase := 0.0
var _t := 0.0
var _left: Node3D
var _right: Node3D
var _pages: Array[Node3D] = []


func setup(a: Vector3, b: Vector3, seconds: float, phase_frac: float, index: int) -> void:
	from = a
	to = b
	period = seconds
	phase = phase_frac
	sync_to_physics = true
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = SIZE
	cs.shape = shape
	cs.position.y = -SIZE.y / 2.0
	add_child(cs)
	var cover := Models.mat(COVERS[index % COVERS.size()])
	cover.roughness = 0.7
	var gold := Models.mat(Color(0.95, 0.75, 0.3), 0.6)
	gold.metallic = 0.7
	var paper := Models.mat(Color(0.96, 0.92, 0.8))
	# Spine along Z; each half (cover + pages) is hinged at the spine.
	add_child(Models.cylinder(0.12, SIZE.z + 0.05, cover, Vector3(0, -0.2, 0)))
	get_child(get_child_count() - 1).rotation.x = PI / 2.0
	for side in [-1.0, 1.0]:
		var half := Node3D.new()
		half.position = Vector3(0, -0.12, 0)
		add_child(half)
		half.add_child(Models.box(Vector3(SIZE.x / 2.0, 0.06, SIZE.z), cover, Vector3(side * SIZE.x / 4.0, -0.1, 0)))
		half.add_child(Models.box(Vector3(SIZE.x / 2.0 - 0.1, 0.16, SIZE.z - 0.14), paper, Vector3(side * (SIZE.x / 4.0 - 0.02), 0.02, 0)))
		half.add_child(Models.box(Vector3(0.06, 0.07, SIZE.z), gold, Vector3(side * (SIZE.x / 2.0 - 0.03), -0.09, 0)))
		# A rune on the cover underneath.
		var rune := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.22
		tm.outer_radius = 0.28
		rune.mesh = tm
		rune.material_override = gold
		rune.position = Vector3(side * SIZE.x / 4.0, -0.14, 0)
		half.add_child(rune)
		if side < 0:
			_left = half
		else:
			_right = half
	# A few loose pages that flutter.
	for i in 3:
		var page := Node3D.new()
		page.position = Vector3(0, 0.1, -0.5 + i * 0.5)
		add_child(page)
		var sheet := Models.box(Vector3(SIZE.x / 2.0 - 0.15, 0.015, 0.45), paper, Vector3(0.55, 0, 0))
		page.add_child(sheet)
		_pages.append(page)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.85, 0.5)
	glow.light_energy = 0.6
	glow.omni_range = 3.5
	glow.position.y = -0.6
	add_child(glow)
	global_position = _pos_at(0.0)


func _pos_at(t: float) -> Vector3:
	var k := 0.5 - 0.5 * cos(TAU * (t / period + phase))
	return from.lerp(to, k)


## Where the book will be `ahead` seconds from now (the tests aim with this).
func position_in(ahead: float) -> Vector3:
	return _pos_at(_t + ahead)


func _physics_process(delta: float) -> void:
	_t += delta
	global_position = _pos_at(_t)


func _process(_delta: float) -> void:
	# Flap: the covers beat like wings and the loose pages riffle. The pages
	# you stand on stay flat (the collision box doesn't move).
	var beat := sin(Time.get_ticks_msec() / 1000.0 * 7.0 + phase * 10.0)
	_left.rotation.z = deg_to_rad(-6.0 - 14.0 * beat)
	_right.rotation.z = deg_to_rad(6.0 + 14.0 * beat)
	for i in _pages.size():
		var flick := sin(Time.get_ticks_msec() / 1000.0 * 5.0 + i * 1.7 + phase * 6.0)
		_pages[i].rotation.z = deg_to_rad(clampf(90.0 + 85.0 * flick, 10.0, 170.0))
