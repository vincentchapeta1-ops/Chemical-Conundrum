class_name RiddleDoor
extends Interactable
## Enchanted door: answer chemical-vs-physical change riddles (MS-PS1-2) to open it.

signal use_requested

const DOOR_H := 3.9

var _door: Node3D
var _block: StaticBody3D
var opened := false


func setup(along_x: bool) -> void:
	if along_x:
		rotation.y = PI / 2.0
	_make_zone(Vector3(2.0, 3.0, 6.0))
	# Hinged on the left; planks with iron bands and a ring handle.
	_door = Node3D.new()
	_door.position = Vector3(-0.95, 0, 0)
	add_child(_door)
	var planks := Models.textured("planks", Color(0.75, 0.55, 0.42), Vector3(2, 3, 1))
	_door.add_child(Models.box(Vector3(1.9, DOOR_H, 0.18), planks, Vector3(0.95, DOOR_H / 2.0, 0)))
	var iron := Models.mat(Color(0.2, 0.19, 0.22))
	for y in [0.6, DOOR_H - 0.6]:
		_door.add_child(Models.box(Vector3(1.8, 0.12, 0.24), iron, Vector3(0.95, y, 0)))
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.08
	tm.outer_radius = 0.12
	ring.mesh = tm
	ring.material_override = iron
	ring.rotation.x = PI / 2.0
	ring.position = Vector3(1.6, 1.6, 0.14)
	_door.add_child(ring)
	var rune_mat := Models.mat(Color(0.75, 0.55, 1.0), 2.5)
	for side in [0.1, -0.1]:
		var rune := Models.mesh_node(TorusMesh.new(), rune_mat, Vector3(0.95, 2.3, side))
		(rune.mesh as TorusMesh).inner_radius = 0.28
		(rune.mesh as TorusMesh).outer_radius = 0.34
		rune.rotation.x = PI / 2.0
		_door.add_child(rune)
	_block = _blocker(Vector3(2.0, DOOR_H + 0.2, 0.5), Vector3(0, DOOR_H / 2.0, 0))
	var label := Label3D.new()
	label.font = ThemeDB.fallback_font   # bundled font with subscripts
	label.text = "✦ Answer my riddles,\napprentice ✦"
	label.font_size = 72
	label.outline_size = 14
	label.pixel_size = 0.004
	label.modulate = Color(0.75, 0.6, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, DOOR_H + 0.6, 0.5)
	add_child(label)
	_light(Color(0.7, 0.5, 1.0), 1.5, 5.0, Vector3(0, 2.2, 1.0))
	_light(Color(0.7, 0.5, 1.0), 1.5, 5.0, Vector3(0, 2.2, -1.0))


func prompt() -> String:
	return "Speak to the riddle door"


func interact(player: Player) -> void:
	player.act("interact")
	use_requested.emit()


func open() -> void:
	opened = true
	remove_from_group("interactable")
	_block.queue_free()
	create_tween().tween_property(_door, "rotation:y", deg_to_rad(-100), 1.5)
