class_name Pendulum
extends Node3D
## A heavy iron weight on a chain (LevelData "M") swinging across a walkway.
## It knocks you sideways if it catches you. In the dark you only see it by
## the light of a flare or a burning brazier.

const BOB_R := 0.6
const PERIOD := 3.4
const SWING := 27.0           # degrees either side

var phase := 0.0
var length := 8.4
var _arm: Node3D
var _t := 0.0
var _cooldown := 0.0
var _angle := 0.0
var _speed := 0.0             # degrees per second, signed


## `along_x` = true when it swings along X. `top` = height of the pivot.
func setup(along_x: bool, top: float, floor_y: float, phase_frac: float) -> void:
	phase = phase_frac * PERIOD
	if along_x:
		rotation.y = PI / 2.0     # local Z (the swing) becomes world X
	position.y = top
	length = top - floor_y - 1.0
	var iron := Models.mat(Color(0.2, 0.19, 0.22))
	iron.metallic = 0.6
	iron.roughness = 0.45
	add_child(Models.box(Vector3(0.6, 0.25, 0.6), iron, Vector3.ZERO))
	_arm = Node3D.new()
	add_child(_arm)
	var chain := Models.cylinder(0.05, length, iron, Vector3(0, -length / 2.0, 0))
	_arm.add_child(chain)
	var ball := Models.sphere(BOB_R, iron, Vector3(0, -length, 0))
	_arm.add_child(ball)
	var band := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = BOB_R - 0.02
	tm.outer_radius = BOB_R + 0.07
	band.mesh = tm
	band.material_override = Models.mat(Color(0.35, 0.26, 0.16))   # a dull bronze band, no glow
	band.rotation.z = PI / 2.0
	band.position = Vector3(0, -length, 0)
	_arm.add_child(band)
	_swing()


func _swing() -> void:
	var w := TAU / PERIOD
	var x := w * (_t + phase)
	_angle = SWING * sin(x)
	_speed = SWING * w * cos(x)
	_arm.rotation_degrees.x = -_angle     # positive angle swings toward local +Z


## Where the weight is right now (world space).
func bob_position() -> Vector3:
	return _arm.global_transform * Vector3(0, -length, 0)


func _physics_process(delta: float) -> void:
	_t += delta
	_cooldown -= delta
	_swing()
	if _cooldown > 0.0:
		return
	var bob := bob_position()
	for p: Player in get_tree().get_nodes_in_group("player"):
		# The player is a capsule from 0.35 to 1.4 m above their feet.
		var feet := p.global_position
		var y := clampf(bob.y, feet.y + 0.35, feet.y + 1.4)
		var closest := Vector3(feet.x, y, feet.z)
		if closest.distance_to(bob) < BOB_R + 0.4:
			var dir := global_basis * Vector3(0, 0, signf(_speed) if absf(_speed) > 1.0 else 1.0)
			p.knock(dir * 10.0 + Vector3.UP * 4.0)
			_cooldown = 0.8
			GameState.toast.emit("CLANG! The swinging weight knocks you flying. Wait for it to swing past, then run!")
