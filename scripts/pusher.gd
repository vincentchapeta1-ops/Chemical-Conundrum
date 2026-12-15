class_name Pusher
extends Node3D
## A stone ram (LevelData "E") that slams out of a slot in the wall across a
## corridor every few seconds. Get caught in front of it and it shoves you
## away, into the chasm on the other side if there is one. In the dark you only
## see it by the light of a flare or a burning brazier.
##
## The slot is a real opening (Level.ram_slots leaves out the bottom block of
## that wall), lined here with dark stone. Every face is a few centimetres
## clear of the next one, so nothing flickers where two faces would meet.

const REACH := 1.79           # how far the ram slides out of its slot
const SIZE := Vector3(1.9, 1.9, 1.9)
const REST_Z := -1.04         # its front face at rest, just inside the wall face (1 m from the cell centre)
const PERIOD := 3.2
## Timeline of one cycle (seconds): rest, slam, hold, pull back.
const REST := 1.5
const SLAM := 0.22
const HOLD := 0.6

var phase := 0.0
var _t := 0.0
var _ram: AnimatableBody3D
var _out := 0.0               # 0 = in the wall, 1 = all the way out
var _rune_mat: StandardMaterial3D
var _cooldown := 0.0


## `d` points from the corridor cell toward the wall the ram comes out of.
func setup(d: Vector2i, phase_s: float) -> void:
	phase = phase_s
	rotation.y = atan2(-float(d.x), -float(d.y))       # local -Z = into the wall, +Z = the push
	_build_slot()
	_ram = AnimatableBody3D.new()
	_ram.sync_to_physics = true
	add_child(_ram)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = SIZE
	cs.shape = shape
	cs.position = Vector3(0, SIZE.y / 2.0, -SIZE.z / 2.0)
	_ram.add_child(cs)
	var stone := Models.instance(Level.BLOCK)
	stone.scale = SIZE
	stone.position = Vector3(0, 0, -SIZE.z / 2.0)
	_ram.add_child(stone)
	# A dull iron boss on its face: no glow, so in the dark you only see it by
	# the light of a flare or a brazier.
	_rune_mat = Models.mat(Color(0.22, 0.2, 0.2))
	_rune_mat.metallic = 0.5
	_rune_mat.roughness = 0.6
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.55
	ring.mesh = tm
	ring.material_override = _rune_mat
	ring.rotation.x = PI / 2.0
	ring.position = Vector3(0, SIZE.y / 2.0, 0.02)
	_ram.add_child(ring)
	for a in [0.0, PI / 2.0]:
		var bar := Models.box(Vector3(0.75, 0.1, 0.05), _rune_mat, Vector3(0, SIZE.y / 2.0, 0.03))
		bar.rotation.z = a + PI / 4.0
		_ram.add_child(bar)
	_place()


## The slot's dark stone lining: back, sides, roof and floor, each set a few
## centimetres inside the opening (x -1..1, y 0..2, z -3..-1 in local space).
func _build_slot() -> void:
	var stone := Models.textured("cobblestone", Color(0.22, 0.21, 0.22))
	var h := Level.RAM_SLOT_H
	for spec in [
		[Vector3(2.0, h, 0.1), Vector3(0, h / 2.0, -3.02)],      # back
		[Vector3(0.1, h, 2.0), Vector3(-1.02, h / 2.0, -2.0)],   # sides
		[Vector3(0.1, h, 2.0), Vector3(1.02, h / 2.0, -2.0)],
		[Vector3(2.0, 0.1, 2.0), Vector3(0, h + 0.02, -2.0)],    # roof
		[Vector3(2.0, 0.1, 2.0), Vector3(0, -0.06, -2.0)],       # floor
	]:
		var panel := Models.box(spec[0], stone, spec[1])
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(panel)


## Fully in, the ram sits just inside its slot.
func _place() -> void:
	_ram.position = Vector3(0, 0, REST_Z + _out * REACH)


func _physics_process(delta: float) -> void:
	_t += delta
	_cooldown -= delta
	var t := fmod(_t + phase, PERIOD)
	var was := _out
	if t < REST:
		_out = 0.0
	elif t < REST + SLAM:
		_out = (t - REST) / SLAM
	elif t < REST + SLAM + HOLD:
		_out = 1.0
	else:
		_out = 1.0 - (t - REST - SLAM - HOLD) / (PERIOD - REST - SLAM - HOLD)
	_place()
	# Sliding out: shove whoever is in the way.
	if _out > was and _cooldown <= 0.0:
		_check_hit()


func _check_hit() -> void:
	var front_z := REST_Z + _out * REACH
	for p: Player in get_tree().get_nodes_in_group("player"):
		var local := to_local(p.global_position)
		if absf(local.x) < SIZE.x / 2.0 + 0.3 and local.y > -0.5 and local.y < SIZE.y \
				and local.z > front_z - 0.6 and local.z < front_z + 0.45:
			var push := global_basis * Vector3(0, 0, 1)
			p.knock(push * 9.0 + Vector3.UP * 3.0)
			_cooldown = 0.6
			GameState.toast.emit("WHAM! A stone ram shoves you away. Light up the passage, watch the rams, and time your run.")
