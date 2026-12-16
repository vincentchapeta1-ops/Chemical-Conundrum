class_name Cauldron
extends Interactable
## Alchemy cauldron: opens the reaction lab. Each one makes its room's
## reaction (LevelData.CAULDRONS), and shows the products it makes over it.

signal use_requested

var reaction_id := ""
var _label: Label3D


func _ready() -> void:
	_make_zone()
	var iron := Models.mat(Color(0.17, 0.16, 0.18))
	iron.metallic = 0.6
	iron.roughness = 0.45
	# Pot on three legs, over a little fire.
	var pot := Models.sphere(0.65, iron, Vector3(0, 0.72, 0))
	pot.scale = Vector3(1, 0.75, 1)
	add_child(pot)
	add_child(Models.cylinder(0.56, 0.12, iron, Vector3(0, 1.12, 0), 0.6))
	for i in 3:
		var a := TAU * i / 3.0
		var leg := Models.cylinder(0.05, 0.5, iron, Vector3(cos(a) * 0.42, 0.22, sin(a) * 0.42))
		leg.rotation = Vector3(sin(a) * 0.25, 0, -cos(a) * 0.25)
		add_child(leg)
	var log_mat := Models.textured("planks", Color(0.6, 0.4, 0.3))
	for a in [0.4, -0.5, 1.6]:
		var log := Models.cylinder(0.07, 0.8, log_mat, Vector3(0, 0.08, 0))
		log.rotation = Vector3(PI / 2.0, a, 0)
		add_child(log)
	var embers := _particles(16, Color(1.0, 0.55, 0.15, 0.9), 0.06)
	embers.position.y = 0.15
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 0.25
	embers.direction = Vector3.UP
	embers.gravity = Vector3(0, 1.0, 0)
	embers.initial_velocity_min = 0.2
	embers.initial_velocity_max = 0.5
	embers.lifetime = 0.6
	_blocker(Vector3(1.3, 1.2, 1.3), Vector3(0, 0.6, 0))
	var bubbles := _particles(14, Color(0.4, 1.0, 0.5, 0.8), 0.08)
	bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bubbles.emission_sphere_radius = 0.35
	bubbles.position.y = 1.15
	bubbles.direction = Vector3.UP
	bubbles.gravity = Vector3(0, 0.5, 0)
	bubbles.initial_velocity_min = 0.2
	bubbles.initial_velocity_max = 0.6
	bubbles.lifetime = 1.2
	add_child(Models.cylinder(0.52, 0.02, Models.mat(Color(0.3, 0.9, 0.4), 2.0), Vector3(0, 1.1, 0)))
	_light(Color(0.45, 1.0, 0.55), 1.6, 5.0, Vector3(0, 1.8, 0))
	_label = Label3D.new()
	_label.font = ThemeDB.fallback_font   # bundled font with subscripts
	_label.text = "Alchemy Cauldron"
	_label.font_size = 84
	_label.outline_size = 16
	_label.pixel_size = 0.004
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = Color(0.7, 1.0, 0.7)
	_label.position.y = 2.0
	add_child(_label)


func setup(reaction: String) -> void:
	reaction_id = reaction
	var r := GameState.reaction_by_id(reaction)
	if not r.is_empty():
		_label.text = "Alchemy Cauldron\nMakes %s" % GameState.products_text(r)
		_label.position.y = 2.2


func prompt() -> String:
	return "Brew at the cauldron"


func interact(player: Player) -> void:
	player.act("interact")
	use_requested.emit()
