class_name SteamVent
extends Node3D
## A brazier standing on an iron grate (LevelData "V"). Light the coals with a
## flare, then throw water on the fire: the fire's thermal energy boils the
## water into a column of steam that carries you up. The water also puts the
## fire out, so it has to be lit again for the next ride.

signal steamed

const LIFT := 6.6             # the steam carries you this high above the grate
const STEAM_TIME := 7.0
const RADIUS := 1.8

var brazier: Brazier
var steaming := 0.0
var _steam: CPUParticles3D
var _hiss: CPUParticles3D
var _told_steam := false


func setup() -> void:
	add_to_group("potion_target")
	var iron := Models.mat(Color(0.14, 0.13, 0.15))
	var grate := Node3D.new()
	add_child(grate)
	for i in 5:
		grate.add_child(Models.box(Vector3(2.6, 0.06, 0.08), iron, Vector3(0, 0.03, -1.0 + i * 0.5)))
		grate.add_child(Models.box(Vector3(0.08, 0.06, 2.6), iron, Vector3(-1.0 + i * 0.5, 0.03, 0)))
	brazier = Brazier.new()
	brazier.light_range = 9.0
	add_child(brazier)
	_steam = _make_steam()
	add_child(_steam)
	var label := Label3D.new()
	label.font = ThemeDB.fallback_font
	label.text = "Steam grate"
	label.font_size = 64
	label.outline_size = 14
	label.pixel_size = 0.004
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.2
	add_child(label)


func _make_steam() -> CPUParticles3D:
	var s := CPUParticles3D.new()
	s.emitting = false
	s.amount = 90
	s.lifetime = 2.2
	s.local_coords = false
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	s.emission_sphere_radius = 0.9
	s.direction = Vector3.UP
	s.spread = 8
	s.gravity = Vector3(0, 0.5, 0)
	s.initial_velocity_min = 2.5
	s.initial_velocity_max = 4.0
	s.scale_amount_min = 2.0
	s.scale_amount_max = 4.0
	s.position.y = 0.8
	var mesh := SphereMesh.new()
	mesh.radius = 0.25
	mesh.height = 0.5
	s.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	s.material_override = m
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.55))
	grad.set_color(1, Color(0.9, 0.95, 1.0, 0.0))
	s.color_ramp = grad
	return s


func obstacle() -> String:
	return "vent"


func aim_cone() -> float:
	return 25.0


func aim_points(kind: String) -> Array:
	var top := brazier.global_position + Vector3(0, 1.1, 0)
	if kind == "flare" and not brazier.lit:
		return [top]
	if kind == "water" and brazier.lit:
		return [top]
	return []


func hit(point: Vector3, _kind: String) -> bool:
	return brazier.near(point)


func on_potion(k: String, _point: Vector3) -> void:
	match k:
		"flare":
			if brazier.lit:
				GameState.toast.emit("The coals are already burning.")
			else:
				brazier.ignite()
				GameState.toast.emit("The magnesium flare sets the coals alight! The grate gets HOT. What happens if water lands on something this hot?")
		"water":
			if brazier.lit:
				_start_steam()
			else:
				GameState.toast.emit("Splash! The coals are cold, so the water just drips through the grate. Light them first.")
		"heat":
			GameState.toast.emit("The coals get warm, but they don't catch fire. A potion that BURNS with a bright flame would light them.")
		"frost":
			if brazier.lit:
				brazier.extinguish()
				GameState.toast.emit("The frost potion ABSORBS the fire's thermal energy, and the flames go out.")
			else:
				GameState.toast.emit("Brrr. Cold coals just get colder.")
		_:
			GameState.toast.emit("The chalk splatters on the grate. Nothing else happens.")


func _start_steam() -> void:
	brazier.extinguish()
	steaming = STEAM_TIME
	_steam.emitting = true
	steamed.emit()
	if not _told_steam:
		_told_steam = true
		GameState.toast.emit("SSSSS! The fire's thermal energy BOILS the water into steam (water vapor). That's a physical change: it's still H₂O. Hot steam rises... stand in it and ride it up! (The water put the fire out.)")
	else:
		GameState.toast.emit("SSSSS! A column of steam. Quick, stand in it!")


func _physics_process(delta: float) -> void:
	if steaming <= 0.0:
		return
	steaming -= delta
	if steaming <= 0.0:
		_steam.emitting = false
		return
	var top := global_position.y + LIFT
	for p: Player in get_tree().get_nodes_in_group("player"):
		var d := p.global_position - global_position
		if Vector2(d.x, d.z).length() < RADIUS and p.global_position.y < top + 0.6:
			p.updraft = clampf((top - p.global_position.y) * 2.5, -1.0, 6.0)
