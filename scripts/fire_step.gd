class_name FireStep
extends StaticBody3D
## A stone pillar standing in the Ember Steps' pit (LevelData.FIRE_STEPS).
## While its top is on fire it throws you off the moment you land on it: put
## the fire out with water first. (Water absorbs thermal energy from the
## flames, the same reaction as the wall of fire at the very start.)

signal doused
signal burned          # it just threw the apprentice off

const SIZE := 2.0             # the top is SIZE x SIZE metres
const KNOCK := Vector3(6.0, 6.5, 0.0)   # sideways (away from the middle) and up

var burning := true
var _flames: CPUParticles3D
var _sparks: CPUParticles3D
var _light: OmniLight3D
var _coals: StandardMaterial3D
var _ouch_cd := 0.0


## `top` = the middle of the top surface.
func setup(top: Vector3, is_burning: bool) -> void:
	global_position = top
	add_to_group("potion_target")
	# A rough stone column from deep in the pit up to a slightly wider cap.
	var depth := top.y - Level.PIT + 1.0
	var stone := Models.textured("cobblestone", Color(0.6, 0.55, 0.52))
	stone.uv1_triplanar = true
	stone.uv1_world_triplanar = true
	stone.uv1_scale = Vector3.ONE * 0.5
	add_child(Models.box(Vector3(SIZE - 0.25, depth, SIZE - 0.25), stone, Vector3(0, -depth / 2.0 - 0.2, 0)))
	add_child(Models.box(Vector3(SIZE, 0.35, SIZE), stone, Vector3(0, -0.175, 0)))
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(SIZE, depth, SIZE)
	cs.shape = shape
	cs.position.y = -depth / 2.0
	add_child(cs)
	# A bed of coals on top: glowing while it burns, grey ash once it's out.
	_coals = Models.mat(Color(1.0, 0.42, 0.1), 2.5)
	var bed := Models.box(Vector3(SIZE - 0.45, 0.06, SIZE - 0.45), _coals, Vector3(0, 0.03, 0))
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)
	_flames = _fire_particles()
	add_child(_flames)
	_sparks = _spark_particles()
	add_child(_sparks)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.light_energy = 2.4
	_light.omni_range = 7.0
	_light.position.y = 1.2
	add_child(_light)
	burning = is_burning
	if not burning:
		_go_out(false)


func _fire_particles() -> CPUParticles3D:
	var f := CPUParticles3D.new()
	f.amount = 56
	f.lifetime = 0.6
	f.position.y = 0.1
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	f.emission_box_extents = Vector3(SIZE / 2.0 - 0.3, 0.05, SIZE / 2.0 - 0.3)
	f.direction = Vector3.UP
	f.spread = 8
	f.gravity = Vector3(0, 1.0, 0)
	f.initial_velocity_min = 1.2
	f.initial_velocity_max = 2.4
	f.scale_amount_min = 0.8
	f.scale_amount_max = 1.5
	var curve := Curve.new()      # flames shrink as they rise
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.2))
	f.scale_amount_curve = curve
	var mesh := SphereMesh.new()
	mesh.radius = 0.15
	mesh.height = 0.36
	mesh.radial_segments = 8
	mesh.rings = 4
	f.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	f.material_override = m
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.9, 0.45, 1.0))
	grad.add_point(0.35, Color(1.0, 0.45, 0.06, 0.95))
	grad.set_color(1, Color(0.7, 0.08, 0.0, 0.0))
	f.color_ramp = grad
	return f


func _spark_particles() -> CPUParticles3D:
	var s := CPUParticles3D.new()
	s.amount = 12
	s.lifetime = 1.6
	s.position.y = 0.4
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	s.emission_box_extents = Vector3(SIZE / 2.0 - 0.3, 0.1, SIZE / 2.0 - 0.3)
	s.direction = Vector3.UP
	s.spread = 25
	s.gravity = Vector3(0, 0.5, 0)
	s.initial_velocity_min = 2.0
	s.initial_velocity_max = 4.0
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	mesh.radial_segments = 4
	mesh.rings = 2
	s.mesh = mesh
	s.material_override = Models.mat(Color(1.0, 0.7, 0.3), 4.0)
	return s


func obstacle() -> String:
	return "fire"


## Did a potion burst on (or right next to) the burning top?
func hit(point: Vector3, _kind: String) -> bool:
	if not burning:
		return false
	var d := point - global_position
	var reach := SIZE / 2.0 + 0.8
	return absf(d.x) < reach and absf(d.z) < reach and d.y > -1.5 and d.y < 3.0


func on_potion(k: String, _point: Vector3) -> void:
	if k == "water":
		_go_out(true)
		GameState.toast.emit("Sssss! The water absorbs thermal energy from the flames, and the fire goes out. That stone is safe to stand on now.")
		doused.emit()
		return
	GameState.toast.emit(GameState.WRONG["fire"].get(k, "Nothing happens."))
	if k == "heat" or k == "flare":
		var tw := create_tween()
		tw.tween_property(_light, "light_energy", 7.0, 0.15)
		tw.tween_property(_light, "light_energy", 2.4, 0.8)


func _go_out(puff: bool) -> void:
	burning = false
	_flames.emitting = false
	_sparks.emitting = false
	_coals.albedo_color = Color(0.22, 0.21, 0.2)
	_coals.emission_enabled = false
	if puff:
		var steam := CPUParticles3D.new()
		steam.one_shot = true
		steam.explosiveness = 0.8
		steam.amount = 40
		steam.lifetime = 1.6
		steam.position.y = 0.3
		steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		steam.emission_box_extents = Vector3(0.8, 0.1, 0.8)
		steam.direction = Vector3.UP
		steam.spread = 20
		steam.gravity = Vector3(0, 0.6, 0)
		steam.initial_velocity_min = 1.0
		steam.initial_velocity_max = 2.5
		steam.scale_amount_min = 2.0
		steam.scale_amount_max = 3.5
		var mesh := SphereMesh.new()
		mesh.radius = 0.15
		mesh.height = 0.3
		steam.mesh = mesh
		steam.material_override = Models.mat(Color(0.92, 0.92, 0.97), 0.3, 0.55)
		add_child(steam)
		steam.emitting = true
		steam.finished.connect(steam.queue_free)
		create_tween().tween_property(_light, "light_energy", 0.0, 0.8)
	else:
		_light.light_energy = 0.0
	_light.visible = puff


func _physics_process(delta: float) -> void:
	_ouch_cd -= delta
	if not burning:
		if _light.visible and _light.light_energy <= 0.01:
			_light.visible = false
		return
	for p: Player in get_tree().get_nodes_in_group("player"):
		var d := p.global_position - global_position
		var edge := SIZE / 2.0 + 0.3
		if absf(d.x) < edge and absf(d.z) < edge and d.y > -0.4 and d.y < 2.0:
			# Thrown back off the side you came from.
			var out := Vector3(d.x, 0, d.z)
			if out.length() < 0.2:
				out = -Vector3(p.velocity.x, 0, p.velocity.z)
			if out.length() < 0.01:
				out = Vector3.RIGHT
			out = out.normalized()
			p.knock(out * KNOCK.x + Vector3.UP * KNOCK.y, 0.6)
			burned.emit()
			if _ouch_cd <= 0.0:
				_ouch_cd = 2.0
				GameState.toast.emit("OUCH! That stone is on FIRE! Put the flames out before you jump on it: throw a potion that soaks up their thermal energy.")
