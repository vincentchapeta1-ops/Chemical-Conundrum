class_name Gate
extends Interactable
## A doorway blocked by fire (F), ice (I) or an iron portcullis (M).

var kind := ""
var info: Dictionary
var _block: StaticBody3D
var _fx: Array = []
var _light_node: OmniLight3D
var _t := 0.0


## `along_x` = true when the corridor runs east-west (gate faces along X).
func setup(k: String, along_x: bool) -> void:
	kind = k
	info = GameState.GATES[k]
	if along_x:
		rotation.y = PI / 2.0
	_make_zone(Vector3(2.0, 3.0, 6.0))
	_block = _blocker(Vector3(2.0, 3.2, 0.6), Vector3(0, 1.6, 0))
	# Stone lintel above the doorway, and an invisible wall up to the castle top,
	# so nobody can jump over the gate.
	var room_left := Level.TOP - global_position.y - Level.WALL_H
	if room_left > 0.5:
		for side in [0.0, PI]:
			var lintel := Models.instance(Level.WALL)
			lintel.position = Vector3(0, Level.WALL_H, 0)
			lintel.rotation.y = side
			add_child(lintel)
	var top := Level.TOP + 4.0 - global_position.y
	_blocker(Vector3(2.0, top - 3.2, 0.4), Vector3(0, (top + 3.2) / 2.0, 0))
	match kind:
		"F": _build_fire()
		"I": _build_ice()
		"M": _build_gate()
	var label := Label3D.new()
	label.font = ThemeDB.fallback_font   # bundled font with subscripts
	label.text = info["name"]
	label.font_size = 84
	label.outline_size = 16
	label.pixel_size = 0.004
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 3.4
	add_child(label)
	_fx.append(label)


func prompt() -> String:
	if GameState.has_item(info["needs"]):
		return "Use %s on the %s" % [GameState.item_name(info["needs"]), info["name"].to_lower()]
	return "Examine the %s" % info["name"].to_lower()


func interact(player: Player) -> void:
	var need: String = info["needs"]
	if GameState.has_item(need):
		player.act("cast")
		GameState.add_item(need, -1)
		GameState.add_item(info["returns"])
		GameState.toast.emit(info["opened"])
		_open()
	else:
		player.act("interact")
		GameState.toast.emit(info["locked"])


func _open() -> void:
	remove_from_group("interactable")
	_block.queue_free()
	var puff := _particles(60, Color(0.9, 0.9, 0.95, 0.6) if kind != "M" else Color(1.0, 0.6, 0.2, 0.9), 0.15)
	puff.one_shot = true
	puff.explosiveness = 0.8
	puff.lifetime = 1.5
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	puff.emission_box_extents = Vector3(0.9, 1.4, 0.3)
	puff.position.y = 1.5
	puff.direction = Vector3.UP
	puff.initial_velocity_min = 1.0
	puff.initial_velocity_max = 3.0
	puff.emitting = true
	puff.finished.connect(puff.queue_free)
	# Melt / burn out / raise everything, then remove it so nothing is left behind.
	var tw := create_tween().set_parallel(true)
	for n in _fx:
		if n is CPUParticles3D:
			n.emitting = false
		elif n is Label3D:
			tw.tween_property(n, "modulate:a", 0.0, 0.6)
			tw.tween_property(n, "outline_modulate:a", 0.0, 0.6)
		elif kind == "M":
			tw.tween_property(n, "position:y", n.position.y + Level.WALL_H, 1.4) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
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
	if kind == "F" and is_instance_valid(_light_node) and is_in_group("interactable"):
		_light_node.light_energy = 3.0 + sin(_t * 17.0) * 0.5 + sin(_t * 7.0) * 0.4


func _build_fire() -> void:
	var fire := _particles(90, Color(1, 1, 1, 1), 0.28)
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fire.emission_box_extents = Vector3(0.9, 0.1, 0.25)
	fire.direction = Vector3.UP
	fire.spread = 8
	fire.gravity = Vector3.ZERO
	fire.initial_velocity_min = 2.5
	fire.initial_velocity_max = 3.6
	fire.lifetime = 0.9
	fire.scale_amount_min = 0.6
	fire.scale_amount_max = 1.5
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.9, 0.35, 1))
	grad.set_color(1, Color(1.0, 0.15, 0.05, 0))
	fire.color_ramp = grad
	_fx.append(fire)
	var glow := Models.mesh_node(BoxMesh.new(), Models.mat(Color(1.0, 0.4, 0.1), 2.0, 0.25), Vector3(0, 1.4, 0))
	(glow.mesh as BoxMesh).size = Vector3(1.9, 2.8, 0.3)
	add_child(glow)
	_fx.append(glow)
	_light_node = _light(Color(1.0, 0.5, 0.2), 3.0, 8.0, Vector3(0, 1.5, 0))


func _build_ice() -> void:
	var block := Models.mesh_node(BoxMesh.new(), Models.mat(Color(0.6, 0.88, 1.0), 0.4, 0.75), Vector3(0, 1.5, 0))
	(block.mesh as BoxMesh).size = Vector3(1.95, 3.0, 0.8)
	add_child(block)
	_fx.append(block)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 10:
		var shard := Models.mesh_node(PrismMesh.new(), Models.mat(Color(0.85, 0.97, 1.0), 0.6, 0.85),
			Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.3, 2.6), rng.randf_range(-0.5, 0.5)))
		(shard.mesh as PrismMesh).size = Vector3(0.35, 0.8, 0.35)
		shard.rotation = Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.7, 0.7))
		add_child(shard)
		_fx.append(shard)
	_light_node = _light(Color(0.6, 0.85, 1.0), 1.5, 6.0, Vector3(0, 1.5, 0))


func _build_gate() -> void:
	var fence := Models.instance("Prop_MetalFence_Ornament")
	add_child(fence)
	var box := Models.aabb("Prop_MetalFence_Ornament")
	fence.scale = Vector3(2.0 / box.size.x, Level.WALL_H / box.size.y, 1.0)
	_fx.append(fence)
