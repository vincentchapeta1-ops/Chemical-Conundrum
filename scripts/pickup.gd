class_name Pickup
extends Area3D
## An ingredient. Collected automatically on touch.

var item_key := ""
var _visual: Node3D
var _t := 0.0


func setup(key: String) -> void:
	item_key = key
	add_to_group("pickup")
	var info: Dictionary = GameState.ITEMS[key]
	var color: Color = info["color"]
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.8
	cs.shape = s
	cs.position.y = 0.6
	add_child(cs)

	_visual = Node3D.new()
	add_child(_visual)
	if info["kind"] == "flask":
		var f := Models.flask(color, 0.8)
		f.scale = Vector3.ONE * 1.4
		_visual.add_child(f)
	else:
		_visual.add_child(_jar(color))

	# Glowing pedestal ring so pickups are easy to spot.
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.45
	tm.outer_radius = 0.55
	ring.mesh = tm
	ring.material_override = Models.mat(color, 2.0)
	ring.position.y = 0.03
	add_child(ring)

	var label := Label3D.new()
	label.font = ThemeDB.fallback_font   # bundled font with subscripts
	label.text = GameState.pretty(info["formula"])
	label.font_size = 96
	label.outline_size = 20
	label.pixel_size = 0.004
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = color.lightened(0.4)
	label.position = Vector3(0, 1.35, 0)
	add_child(label)

	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.0
	light.omni_range = 3.0
	light.position = Vector3(0, 0.8, 0)
	light.add_to_group("lamp")
	add_child(light)
	body_entered.connect(_on_body_entered)


## A glass jar of powder with a cork lid.
func _jar(color: Color) -> Node3D:
	var root := Node3D.new()
	var glass := Models.mat(Color(0.85, 0.95, 1.0), 0.2, 0.45)
	glass.roughness = 0.1
	root.add_child(Models.cylinder(0.2, 0.42, glass, Vector3(0, 0.21, 0)))
	root.add_child(Models.cylinder(0.17, 0.26, Models.mat(color, 0.5), Vector3(0, 0.14, 0)))
	root.add_child(Models.cylinder(0.21, 0.08, Models.mat(Color(0.55, 0.38, 0.22)), Vector3(0, 0.46, 0)))
	return root


func _process(delta: float) -> void:
	_t += delta
	_visual.position.y = 0.15 + sin(_t * 2.5) * 0.08
	_visual.rotation.y += delta * 1.2


func _on_body_entered(body: Node) -> void:
	if body is Player:
		GameState.add_item(item_key)
		var info: Dictionary = GameState.ITEMS[item_key]
		GameState.toast.emit("Collected %s (%s)!\n%s" % [info["name"], GameState.pretty(info["formula"]), info["fact"]])
		body.act("pickup")
		queue_free()
