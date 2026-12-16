class_name Gate
extends Interactable
## A doorway blocked by magic fire (F) or ice (I). Throw the right potion at it.

signal opened(kind: String)

var kind := ""
var info: Dictionary
var is_open := false
var _block: StaticBody3D
var _fx: Array = []
var _light_node: OmniLight3D
var _t := 0.0


## `along_x` = true when the corridor runs east-west (gate faces along X).
func setup(k: String, along_x: bool) -> void:
	kind = k
	info = GameState.GATES[k]
	add_to_group("potion_target")
	if along_x:
		rotation.y = PI / 2.0
	_make_zone(Vector3(2.0, 3.0, 6.0))
	_block = _blocker(Vector3(2.0, Level.DOOR_H, 0.6), Vector3(0, Level.DOOR_H / 2.0, 0))
	_block.collision_layer = 1 | Level.CAMERA_LAYER   # a wall, as far as the camera is concerned
	match kind:
		"F": _build_fire()
		"I": _build_ice()
	var label := Label3D.new()
	label.font = ThemeDB.fallback_font   # bundled font with subscripts
	label.text = info["name"]
	label.font_size = 84
	label.outline_size = 16
	label.pixel_size = 0.004
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = Level.DOOR_H + 0.5
	add_child(label)
	_fx.append(label)


func obstacle() -> String:
	return info["obstacle"]


func prompt() -> String:
	return "Examine the %s" % info["name"].to_lower()


func interact(player: Player) -> void:
	player.act("interact")
	var tip := "\nPick a potion from your pouch, then THROW it at the %s." % info["name"].to_lower()
	GameState.toast.emit(info["locked"] + ("" if GameState.potions.is_empty() else tip))


func hit(point: Vector3, _kind: String) -> bool:
	if is_open:
		return false
	var d := point - global_position
	return Vector2(d.x, d.z).length() < 1.9 and d.y > -0.5 and d.y < Level.DOOR_H + 0.5


func on_potion(k: String, _point: Vector3) -> void:
	if k == info["needs"]:
		GameState.toast.emit(info["opened"])
		_open()
		opened.emit(kind)
	else:
		GameState.toast.emit(GameState.WRONG[obstacle()].get(k, "Nothing happens."))
		if kind == "F" and (k == "heat" or k == "flare"):
			_flare_up()


func _flare_up() -> void:
	if is_instance_valid(_light_node):
		var tw := create_tween()
		tw.tween_property(_light_node, "light_energy", 9.0, 0.15)
		tw.tween_property(_light_node, "light_energy", 3.0, 0.8)


func _open() -> void:
	is_open = true
	remove_from_group("interactable")
	remove_from_group("potion_target")
	_block.queue_free()
	var steam := _particles(60, Color(0.92, 0.92, 0.97, 0.6), 0.16)
	steam.one_shot = true
	steam.explosiveness = 0.8
	steam.lifetime = 1.6
	steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	steam.emission_box_extents = Vector3(0.9, 1.4, 0.3)
	steam.position.y = 1.5
	steam.direction = Vector3.UP
	steam.initial_velocity_min = 1.0
	steam.initial_velocity_max = 3.0
	steam.emitting = true
	steam.finished.connect(steam.queue_free)
	# Burn out / melt everything, then remove it so nothing is left behind.
	var tw := create_tween().set_parallel(true)
	for n in _fx:
		if n is CPUParticles3D:
			n.emitting = false
		elif n is Label3D:
			tw.tween_property(n, "modulate:a", 0.0, 0.6)
			tw.tween_property(n, "outline_modulate:a", 0.0, 0.6)
		else:
			# Shrink down onto the floor (meshes are centred, so move the centre down too).
			tw.tween_property(n, "scale", Vector3(n.scale.x, 0.01, n.scale.z), 1.2)
			tw.tween_property(n, "position:y", 0.0, 1.2)
	if _light_node:
		tw.tween_property(_light_node, "light_energy", 0.0, 1.2)
	tw.chain().tween_callback(_clear_fx)


func _clear_fx() -> void:
	for n in _fx:
		if is_instance_valid(n):
			n.queue_free()
	_fx.clear()
	if is_instance_valid(_light_node):
		_light_node.queue_free()
	_light_node = null


func _process(delta: float) -> void:
	_t += delta
	if kind == "F" and is_instance_valid(_light_node) and not is_open:
		# ("dim" is 0 while the player is in a dark room: see Main._update_darkness)
		_light_node.light_energy = (3.0 + sin(_t * 17.0) * 0.5 + sin(_t * 7.0) * 0.4) * _light_node.get_meta("dim", 1.0)


func _build_fire() -> void:
	var fire := _particles(90, Color(1, 1, 1, 1), 0.28)
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fire.emission_box_extents = Vector3(0.9, 0.1, 0.25)
	fire.direction = Vector3.UP
	fire.spread = 8
	fire.gravity = Vector3.ZERO
	fire.initial_velocity_min = 2.8
	fire.initial_velocity_max = 4.0
	fire.lifetime = 0.95
	fire.scale_amount_min = 0.6
	fire.scale_amount_max = 1.5
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.9, 0.35, 1))
	grad.set_color(1, Color(1.0, 0.15, 0.05, 0))
	fire.color_ramp = grad
	_fx.append(fire)
	var glow := Models.box(Vector3(1.9, Level.DOOR_H - 0.2, 0.3), Models.mat(Color(1.0, 0.4, 0.1), 2.0, 0.25), Vector3(0, Level.DOOR_H / 2.0 - 0.1, 0))
	add_child(glow)
	_fx.append(glow)
	_light_node = _light(Color(1.0, 0.5, 0.2), 3.0, 8.0, Vector3(0, 1.5, 0))


func _build_ice() -> void:
	var block := Models.box(Vector3(1.98, Level.DOOR_H - 0.02, 0.9), Models.mat(Color(0.6, 0.88, 1.0), 0.4, 0.75), Vector3(0, Level.DOOR_H / 2.0, 0))
	add_child(block)
	_fx.append(block)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 12:
		var shard := Models.mesh_node(PrismMesh.new(), Models.mat(Color(0.85, 0.97, 1.0), 0.6, 0.85),
			Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.3, Level.DOOR_H - 0.4), rng.randf_range(-0.55, 0.55)))
		(shard.mesh as PrismMesh).size = Vector3(0.35, 0.8, 0.35)
		shard.rotation = Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.7, 0.7))
		add_child(shard)
		_fx.append(shard)
	_light_node = _light(Color(0.6, 0.85, 1.0), 1.5, 6.0, Vector3(0, 1.5, 0))
