class_name Potion
extends Node3D
## A thrown potion. Flies in an arc to its target and bursts on the first thing it hits.

signal landed(kind: String, point: Vector3)

const GRAVITY := 16.0

var kind := ""
var _vel := Vector3.ZERO
var _target := Vector3.ZERO
var _time := 0.0
var _t := 0.0
var _exclude: Array[RID] = []
var _flask: Node3D


## Throws from `from` so that the potion reaches `to`. Returns the flight time.
func launch(k: String, from: Vector3, to: Vector3, exclude: Array[RID]) -> float:
	kind = k
	_exclude = exclude
	_target = to
	global_position = from
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	_time = clampf(flat / 11.0, 0.35, 1.1)
	_vel = (to - from) / _time
	_vel.y += 0.5 * GRAVITY * _time
	var color: Color = GameState.POTIONS[kind]["color"]
	_flask = Models.flask(color, 2.0)
	_flask.scale = Vector3.ONE * 0.8
	add_child(_flask)
	var trail := CPUParticles3D.new()
	trail.amount = 24
	trail.lifetime = 0.4
	trail.local_coords = false
	trail.gravity = Vector3(0, 1, 0)
	trail.initial_velocity_min = 0.1
	trail.initial_velocity_max = 0.4
	trail.mesh = SphereMesh.new()
	(trail.mesh as SphereMesh).radius = 0.05
	(trail.mesh as SphereMesh).height = 0.1
	trail.material_override = Models.mat(color, 2.5, 0.8)
	trail.scale_amount_curve = _fade_curve()
	add_child(trail)
	var glow := OmniLight3D.new()
	glow.light_color = color
	glow.light_energy = 1.2
	glow.omni_range = 3.0
	add_child(glow)
	return _time


func _fade_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	return c


func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= _time:
		_burst(_target)
		return
	var next := global_position + _vel * delta
	_vel.y -= GRAVITY * delta
	var q := PhysicsRayQueryParameters3D.create(global_position, next)
	q.exclude = _exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_burst(hit["position"])
		return
	global_position = next
	_flask.rotation.x += delta * 9.0
	_flask.rotation.z += delta * 4.0


func _burst(point: Vector3) -> void:
	set_physics_process(false)
	global_position = point
	_flask.visible = false
	var color: Color = GameState.POTIONS[kind]["color"]
	var splash := CPUParticles3D.new()
	splash.one_shot = true
	splash.explosiveness = 0.95
	splash.amount = 40
	splash.lifetime = 0.8
	splash.direction = Vector3.UP
	splash.spread = 70
	splash.initial_velocity_min = 2.0
	splash.initial_velocity_max = 4.5
	splash.gravity = Vector3(0, -9, 0)
	splash.mesh = SphereMesh.new()
	(splash.mesh as SphereMesh).radius = 0.06
	(splash.mesh as SphereMesh).height = 0.12
	splash.material_override = Models.mat(color, 2.0, 0.9)
	splash.scale_amount_curve = _fade_curve()
	add_child(splash)
	splash.emitting = true
	var flash := OmniLight3D.new()
	flash.light_color = color
	flash.light_energy = 4.0
	flash.omni_range = 5.0
	flash.position.y = 0.4
	add_child(flash)
	create_tween().tween_property(flash, "light_energy", 0.0, 0.6)
	landed.emit(kind, point)
	get_tree().create_timer(1.2).timeout.connect(queue_free)
