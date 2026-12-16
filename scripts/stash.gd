class_name Stash
extends Interactable
## A chest, cupboard, crate or barrel with one ingredient hidden inside.
## Search it and the lid (or the doors) swing open, the ingredient floats up
## with its formula, and it goes into your satchel. What's inside each one is
## in LevelData.STASHES.

signal searched(key: String)

const NAMES := {"c": "chest", "u": "cupboard", "x": "crate", "b": "barrel"}
const OPEN_TIME := 0.45    # seconds for the lid to swing open
const SHOW_TIME := 2.4     # how long the ingredient hovers over it

var kind := "chest"
var item_key := ""
var reaction_id := ""      # the reaction of the room's cauldron
var opened := false
var top := 0.7             # height of its top, and half its footprint (the
var half := 0.6            # tests check it is no step up to a ledge)
var _depth := 0.6
var _open := 0.0           # 0 shut .. 1 open
var _movers: Array = []    # [node, shut Transform3D, open Transform3D]
var _item: Node3D
var _label: Label3D
var _glint: CPUParticles3D
var _t := 0.0


## Call once it is in the middle of its cell. `kind_char` is c, u, x or b.
## It backs up against `wall` (a grid step, or ZERO to stand free), with room
## behind for its lid to swing open; a free one faces `toward`.
func setup(kind_char: String, key: String, reaction: String, wall: Vector2i, toward: Vector3) -> void:
	kind = NAMES[kind_char]
	item_key = key
	reaction_id = reaction
	var facing := -Vector3(wall.x, 0, wall.y) if wall != Vector2i.ZERO else toward - global_position
	rotation.y = atan2(facing.x, facing.z)
	_make_zone(Vector3(3.2, 3.0, 3.2), Vector3(0, 1.5, 0.4))
	match kind:
		"chest": _build_chest()
		"cupboard": _build_cupboard()
		"crate": _build_crate()
		"barrel": _build_barrel()
	_no_shadows(self)
	if wall != Vector2i.ZERO:
		global_position += Vector3(wall.x, 0, wall.y) * (Level.CELL / 2.0 - _depth / 2.0 - 0.3)
	_build_item()
	# A few golden glints drift up from under the lid until it's searched.
	_glint = _particles(5, Color(1.0, 0.85, 0.4, 0.9), 0.025)
	_glint.position = Vector3(0, top - 0.05, 0)
	_glint.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_glint.emission_box_extents = Vector3(half * 0.6, 0.02, half * 0.4)
	_glint.direction = Vector3.UP
	_glint.spread = 15.0
	_glint.gravity = Vector3.ZERO
	_glint.initial_velocity_min = 0.15
	_glint.initial_velocity_max = 0.35
	_glint.lifetime = 1.6


func prompt() -> String:
	return "Search the %s" % kind


func interact(player: Player) -> void:
	if opened:
		return
	opened = true
	remove_from_group("interactable")
	_glint.emitting = false
	player.act("interact")
	var info: Dictionary = GameState.ITEMS[item_key]
	var what := "%s (%s)" % [info["name"], GameState.pretty(info["formula"])]
	if reaction_id in GameState.completed:
		# Nothing to carry about: this room's cauldron is done with.
		var r := GameState.reaction_by_id(reaction_id)
		GameState.toast.emit("In the %s: %s. You've already brewed %s here, so you leave it." %
			[kind, what, GameState.products_text(r)])
	else:
		GameState.add_item(item_key)
		GameState.toast.emit("You search the %s and find %s!\n%s" % [kind, what, info["fact"]])
	searched.emit(item_key)


func _process(delta: float) -> void:
	if not opened:
		return
	_t += delta
	var k := clampf(_t / OPEN_TIME, 0.0, 1.0)
	if k != _open:
		_open = k
		var e := ease(k, -2.2)
		for m: Array in _movers:
			(m[0] as Node3D).transform = (m[1] as Transform3D).interpolate_with(m[2], e)
	# The ingredient rises out of it, turns, and is gone into the satchel.
	var rise := clampf((_t - OPEN_TIME * 0.6) / 0.6, 0.0, 1.0)
	var gone := clampf((_t - SHOW_TIME) / 0.35, 0.0, 1.0)
	_item.visible = rise > 0.0 and gone < 1.0
	_label.visible = _item.visible and rise >= 1.0
	if _item.visible:
		_item.position.y = lerpf(top * 0.4, top + 0.55, ease(rise, -2.0)) + sin(_t * 3.0) * 0.04 * rise
		_item.rotation.y += delta * 1.5
		_item.scale = Vector3.ONE * (1.0 - gone)
	if gone >= 1.0:
		set_process(false)


# ------------------------------------------------------------------ models

func _wood() -> StandardMaterial3D:
	return Models.textured("planks", Color(0.66, 0.46, 0.3))


func _iron() -> StandardMaterial3D:
	var m := Models.mat(Color(0.2, 0.19, 0.21))
	m.metallic = 0.6
	m.roughness = 0.5
	return m


## Something that swings open: a pivot node at `hinge`, turned to `open_rot`.
func _hinged(hinge: Vector3, open_rot: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = hinge
	add_child(pivot)
	var shut := pivot.transform
	var opened_xf := Transform3D(Basis.from_euler(open_rot), hinge)
	_movers.append([pivot, shut, opened_xf])
	return pivot


func _solid(size: Vector3) -> void:
	_blocker(size, Vector3(0, size.y / 2.0, 0))
	top = size.y
	half = Vector2(size.x, size.z).length() / 2.0
	_depth = size.z


## A wooden chest bound with iron, with a gold lock. The lid swings up and back.
func _build_chest() -> void:
	var w := 1.05
	var d := 0.64
	var h := 0.5
	var wood := _wood()
	var iron := _iron()
	var gold := Models.mat(Color(0.9, 0.7, 0.3))
	gold.metallic = 0.8
	gold.roughness = 0.3
	add_child(Models.box(Vector3(w, h, d), wood, Vector3(0, h / 2.0, 0)))
	for x in [-0.36, 0.36]:
		add_child(Models.box(Vector3(0.07, h + 0.01, d + 0.02), iron, Vector3(x, h / 2.0, 0)))
	add_child(Models.box(Vector3(0.16, 0.18, 0.03), gold, Vector3(0, h - 0.12, d / 2.0 + 0.01)))
	var lid := _hinged(Vector3(0, h, -d / 2.0), Vector3(-1.95, 0, 0))
	# A rounded lid: a half barrel lying along the chest.
	# (Its lower half is hidden inside the chest while it's shut.)
	var round := Models.cylinder(d / 2.0, w, wood, Vector3(0, 0, d / 2.0))
	round.rotation.z = PI / 2.0
	round.scale = Vector3(0.45, 1, 1)   # squashed: local x is up, once turned
	lid.add_child(round)
	for x in [-0.36, 0.36]:
		var band := Models.cylinder(d / 2.0 + 0.012, 0.07, iron, Vector3(x, 0, d / 2.0))
		band.rotation.z = PI / 2.0
		band.scale = Vector3(0.47, 1, 1)
		lid.add_child(band)
	lid.add_child(Models.box(Vector3(0.12, 0.1, 0.03), gold, Vector3(0, 0.0, d + 0.01)))
	_solid(Vector3(w, h + d * 0.225, d))


## A wooden cupboard with two doors that swing open.
func _build_cupboard() -> void:
	var model := "furniture/kitchenCabinetUpperDouble"
	var sc := 2.5
	var box := Models.aabb(model)
	var body := Models.instance(model)
	body.scale = Vector3.ONE * sc
	# Its origin is at the back left corner; put the middle of its base here.
	body.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * sc
	add_child(body)
	for door_name in ["doorLeft", "doorRight"]:
		var door := body.find_child(door_name, true, false) as Node3D
		if door == null:
			continue
		var turn := -1.9 if door_name == "doorLeft" else 1.9
		_movers.append([door, door.transform, door.transform * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)])
	var size := box.size * sc
	_solid(Vector3(size.x, size.y, size.z))


## A wooden crate with a plank lid that is pried up on one edge.
func _build_crate() -> void:
	var model := "retro/detail-crate"
	var sc := 3.0
	var box := Models.aabb(model)
	var size := box.size * sc
	var body := Models.instance(model)
	body.scale = Vector3.ONE * sc
	body.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * sc
	add_child(body)
	var lid := _hinged(Vector3(0, size.y, -size.z / 2.0), Vector3(-1.75, 0, 0))
	var wood := _wood()
	var planks := []
	for i in 3:
		var z := size.z * (i + 0.5) / 3.0
		planks.append([BoxMesh.new(), Transform3D(Basis.IDENTITY, Vector3(0, 0.035, z))])
		(planks[-1][0] as BoxMesh).size = Vector3(size.x + 0.04, 0.07, size.z / 3.0 - 0.02)
	planks.append([BoxMesh.new(), Transform3D(Basis.IDENTITY, Vector3(0, 0.08, size.z / 2.0))])
	(planks[-1][0] as BoxMesh).size = Vector3(0.12, 0.03, size.z)
	lid.add_child(Models.mesh_node(Models.merged(planks, wood), wood))
	_solid(Vector3(size.x, size.y + 0.07, size.z))


## A barrel with a round wooden lid that flips over to one side.
func _build_barrel() -> void:
	var model := "retro/detail-barrel"
	var sc := 3.2
	var box := Models.aabb(model)
	var size := box.size * sc
	var body := Models.instance(model)
	body.scale = Vector3.ONE * sc
	body.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * sc
	add_child(body)
	var r := size.x / 2.0 - 0.03
	var lid := _hinged(Vector3(r, size.y, 0), Vector3(0, 0, -2.0))
	lid.add_child(Models.cylinder(r, 0.05, _wood(), Vector3(-r, 0.025, 0)))
	lid.add_child(Models.box(Vector3(0.06, 0.05, r * 1.2), _iron(), Vector3(-r, 0.07, 0)))
	_solid(Vector3(size.x, size.y + 0.05, size.z))


## The ingredient, hidden inside until the lid opens: a flask or a jar, with
## its formula floating over it.
func _build_item() -> void:
	var info: Dictionary = GameState.ITEMS[item_key]
	var color: Color = info["color"]
	_item = Node3D.new()
	_item.visible = false
	add_child(_item)
	if info["kind"] == "flask":
		var f := Models.flask(color, 0.8)
		f.scale = Vector3.ONE * 1.2
		_item.add_child(f)
	else:
		_item.add_child(jar(color))
	_no_shadows(_item)
	_label = Label3D.new()
	_label.font = ThemeDB.fallback_font   # bundled font with subscripts
	_label.text = GameState.pretty(info["formula"])
	_label.font_size = 96
	_label.outline_size = 20
	_label.pixel_size = 0.004
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.modulate = color.lightened(0.4)
	_label.position.y = 0.85
	_label.visible = false
	_item.add_child(_label)


## A glass jar of powder with a cork lid.
static func jar(color: Color) -> Node3D:
	var root := Node3D.new()
	var glass := Models.mat(Color(0.85, 0.95, 1.0), 0.2, 0.45)
	glass.roughness = 0.1
	root.add_child(Models.cylinder(0.2, 0.42, glass, Vector3(0, 0.21, 0)))
	root.add_child(Models.cylinder(0.17, 0.26, Models.mat(color, 0.5), Vector3(0, 0.14, 0)))
	root.add_child(Models.cylinder(0.21, 0.08, Models.mat(Color(0.55, 0.38, 0.22)), Vector3(0, 0.46, 0)))
	return root


static func _no_shadows(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadows(c)
