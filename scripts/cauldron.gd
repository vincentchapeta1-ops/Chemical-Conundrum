class_name Cauldron
extends Interactable
## Alchemy cauldron: opens the reaction lab. Also a checkpoint.

signal use_requested


func _ready() -> void:
	_make_zone()
	var c := Models.instance("Cauldron")
	c.scale = Vector3.ONE * 1.3
	add_child(c)
	_blocker(Vector3(1.3, 1.1, 1.3), Vector3(0, 0.55, 0))
	var bubbles := _particles(14, Color(0.4, 1.0, 0.5, 0.8), 0.08)
	bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bubbles.emission_sphere_radius = 0.35
	bubbles.position.y = 1.05
	bubbles.direction = Vector3.UP
	bubbles.gravity = Vector3(0, 0.5, 0)
	bubbles.initial_velocity_min = 0.2
	bubbles.initial_velocity_max = 0.6
	bubbles.lifetime = 1.2
	var brew := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 0.02
	brew.mesh = cyl
	brew.material_override = Models.mat(Color(0.3, 0.9, 0.4), 2.0)
	brew.position.y = 0.95
	add_child(brew)
	_light(Color(0.45, 1.0, 0.55), 1.6, 5.0, Vector3(0, 1.8, 0))
	var label := Label3D.new()
	label.font = ThemeDB.fallback_font   # bundled font with subscripts
	label.text = "Alchemy Cauldron"
	label.font_size = 84
	label.outline_size = 16
	label.pixel_size = 0.004
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(0.7, 1.0, 0.7)
	label.position.y = 2.0
	add_child(label)


func prompt() -> String:
	return "Brew at the cauldron"


func interact(player: Player) -> void:
	player.act("interact")
	use_requested.emit()


func check_checkpoint(player: Player) -> bool:
	var spot := global_position + Vector3(0, 0.1, 1.6)
	if GameState.checkpoint.distance_to(spot) > 0.5:
		GameState.checkpoint = spot
		return true
	return false
