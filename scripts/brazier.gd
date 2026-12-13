class_name Brazier
extends Node3D
## An iron fire basket. A flare potion that bursts on it, or right next to it,
## sets the coals alight. A `low` one is just a shallow pan of coals sitting on
## the floor (on the steam grate), too low to be a step up to anything.

signal lit_changed(is_lit: bool)

const REACH := 1.9            # a flare bursting this close (sideways) lights it

var lit := false
var light_range := 8.0
var low := false              # set before adding it to the tree
var coal_y := 1.14            # height of the coals
var _flame: CPUParticles3D
var _core: MeshInstance3D
var _light: OmniLight3D


func _ready() -> void:
	var iron := Models.mat(Color(0.16, 0.15, 0.17))
	var shape := CylinderShape3D.new()
	if low:
		# A wide, shallow iron pan on three stubby feet.
		coal_y = 0.3
		add_child(Models.cylinder(0.62, 0.22, iron, Vector3(0, 0.2, 0), 0.5))
		for i in 3:
			var a := TAU * i / 3.0
			add_child(Models.box(Vector3(0.12, 0.1, 0.12), iron, Vector3(cos(a) * 0.4, 0.05, sin(a) * 0.4)))
		add_child(Models.cylinder(0.58, 0.05, Models.mat(Color(0.35, 0.12, 0.06), 0.4), Vector3(0, coal_y, 0)))
		shape.radius = 0.62
		shape.height = 0.34
	else:
		add_child(Models.cylinder(0.08, 0.9, iron, Vector3(0, 0.45, 0)))
		add_child(Models.cylinder(0.35, 0.08, iron, Vector3(0, 0.04, 0)))
		add_child(Models.cylinder(0.45, 0.3, iron, Vector3(0, 1.0, 0), 0.25))
		# Cold coals with a faint ember glow, so a flare's flash shows them up.
		add_child(Models.cylinder(0.36, 0.05, Models.mat(Color(0.35, 0.12, 0.06), 0.4), Vector3(0, coal_y, 0)))
		shape.radius = 0.32
		shape.height = 1.2
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = shape.height / 2.0
	body.add_child(cs)
	add_child(body)
	_core = Models.sphere(0.28 if not low else 0.4, Models.mat(Color(1.0, 0.85, 0.5), 4.0), Vector3(0, coal_y + 0.11, 0))
	_core.scale = Vector3(1, 0.6 if not low else 0.35, 1)
	_core.visible = false
	add_child(_core)
	_flame = CPUParticles3D.new()
	_flame.amount = 26
	_flame.lifetime = 0.7
	_flame.emitting = false
	_flame.position.y = coal_y + 0.06
	_flame.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_flame.emission_sphere_radius = 0.22 if not low else 0.4
	_flame.direction = Vector3.UP
	_flame.spread = 12
	_flame.gravity = Vector3.ZERO
	_flame.initial_velocity_min = 1.2
	_flame.initial_velocity_max = 2.0
	_flame.mesh = SphereMesh.new()
	(_flame.mesh as SphereMesh).radius = 0.12
	(_flame.mesh as SphereMesh).height = 0.24
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flame.material_override = m
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.95, 0.7, 1))
	grad.set_color(1, Color(1.0, 0.3, 0.05, 0))
	_flame.color_ramp = grad
	add_child(_flame)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.8, 0.5)
	_light.light_energy = 0.0
	_light.omni_range = light_range
	_light.position.y = coal_y + 0.66
	_light.visible = false
	add_child(_light)


## Did a potion burst close enough to reach the coals?
func near(p: Vector3) -> bool:
	var d := p - global_position
	return Vector2(d.x, d.z).length() < REACH and d.y > -1.0 and d.y < 3.0


func ignite() -> void:
	if lit:
		return
	lit = true
	_flame.emitting = true
	_core.visible = true
	_light.visible = true
	_light.light_energy = 0.0
	create_tween().tween_property(_light, "light_energy", 2.6, 0.5)
	lit_changed.emit(true)


func extinguish() -> void:
	if not lit:
		return
	lit = false
	_flame.emitting = false
	_core.visible = false
	var tw := create_tween()
	tw.tween_property(_light, "light_energy", 0.0, 0.6)
	tw.tween_callback(func(): _light.visible = lit)
	lit_changed.emit(false)
