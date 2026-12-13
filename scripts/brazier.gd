class_name Brazier
extends Node3D
## An iron fire basket. A flare potion that bursts on it, or right next to it,
## sets the coals alight.

signal lit_changed(is_lit: bool)

const REACH := 1.9            # a flare bursting this close (sideways) lights it

var lit := false
var light_range := 8.0
var _flame: CPUParticles3D
var _core: MeshInstance3D
var _light: OmniLight3D


func _ready() -> void:
	var iron := Models.mat(Color(0.16, 0.15, 0.17))
	add_child(Models.cylinder(0.08, 0.9, iron, Vector3(0, 0.45, 0)))
	add_child(Models.cylinder(0.35, 0.08, iron, Vector3(0, 0.04, 0)))
	add_child(Models.cylinder(0.45, 0.3, iron, Vector3(0, 1.0, 0), 0.25))
	# Cold coals with a faint ember glow, so a flare's flash shows them up.
	add_child(Models.cylinder(0.36, 0.05, Models.mat(Color(0.35, 0.12, 0.06), 0.4), Vector3(0, 1.14, 0)))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.32
	shape.height = 1.2
	cs.shape = shape
	cs.position.y = 0.6
	body.add_child(cs)
	add_child(body)
	_core = Models.sphere(0.28, Models.mat(Color(1.0, 0.85, 0.5), 4.0), Vector3(0, 1.25, 0))
	_core.scale = Vector3(1, 0.6, 1)
	_core.visible = false
	add_child(_core)
	_flame = CPUParticles3D.new()
	_flame.amount = 26
	_flame.lifetime = 0.7
	_flame.emitting = false
	_flame.position.y = 1.2
	_flame.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_flame.emission_sphere_radius = 0.22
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
	_light.position.y = 1.8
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
