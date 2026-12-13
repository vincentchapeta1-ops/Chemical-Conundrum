class_name FlyingBook
extends AnimatableBody3D
## A huge enchanted spellbook flying face down (LevelData.BOOKS): you stand on
## its cover while its pages riffle and flap underneath it like wings. It
## glides back and forth between two points.

const SIZE := Vector3(2.4, 0.3, 1.7)  # the open book you stand on
const COVERS := [Color(0.55, 0.12, 0.14), Color(0.13, 0.25, 0.55), Color(0.15, 0.42, 0.25)]

var from := Vector3.ZERO      # world position of the middle of the top, at each end
var to := Vector3.ZERO
var period := 5.0
var phase := 0.0
var _t := 0.0
var _flap_t := 0.0
var _left: Node3D
var _right: Node3D
var _pages: Array[Node3D] = []
var _visual: Node3D             # the book itself, upside down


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
	# The book is built page side up, then turned over: the cover ends up on
	# top (flush with the collision box) and the pages hang underneath.
	_visual = Node3D.new()
	_visual.rotation.z = PI
	_visual.position.y = -0.33
	add_child(_visual)
	# Spine along Z; each half (cover + pages) is hinged at the spine.
	var spine := Models.cylinder(0.12, SIZE.z + 0.05, cover, Vector3(0, -0.2, 0))
	spine.rotation.x = PI / 2.0
	_visual.add_child(spine)
	for side in [-1.0, 1.0]:
		var half := Node3D.new()
		half.position = Vector3(0, -0.12, 0)
		_visual.add_child(half)
		half.add_child(Models.box(Vector3(SIZE.x / 2.0, 0.06, SIZE.z), cover, Vector3(side * SIZE.x / 4.0, -0.1, 0)))
		half.add_child(Models.box(Vector3(SIZE.x / 2.0 - 0.1, 0.16, SIZE.z - 0.14), paper, Vector3(side * (SIZE.x / 4.0 - 0.02), 0.02, 0)))
		half.add_child(Models.box(Vector3(0.06, 0.07, SIZE.z), gold, Vector3(side * (SIZE.x / 2.0 - 0.03), -0.09, 0)))
		# A gold rune on the cover (on top once the book is turned over).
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
	# Loose pages that riffle underneath.
	for i in 5:
		var page := Node3D.new()
		page.position = Vector3(0, 0.08, -0.6 + i * 0.3)
		_visual.add_child(page)
		var sheet := Models.box(Vector3(SIZE.x / 2.0 - 0.15, 0.015, 0.28), paper, Vector3(0.55, 0, 0))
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


func _process(delta: float) -> void:
	# Flap: the pages underneath riffle from side to side like wings, and the
	# covers you stand on rock just a little (the collision box stays flat).
	_flap_t += delta
	var beat := sin(_flap_t * 7.0 + phase * 10.0)
	_left.rotation.z = deg_to_rad(-3.0 - 4.0 * beat)
	_right.rotation.z = deg_to_rad(3.0 + 4.0 * beat)
	for i in _pages.size():
		var flick := sin(_flap_t * 6.0 + i * 1.3 + phase * 6.0)
		_pages[i].rotation.z = deg_to_rad(clampf(90.0 + 85.0 * flick, 10.0, 170.0))
