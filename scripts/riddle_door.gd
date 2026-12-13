class_name RiddleDoor
extends Interactable
## Enchanted door: answer chemical-vs-physical change riddles (MS-PS1-2) to open it.

signal use_requested

var _door: Node3D
var _block: StaticBody3D
var opened := false


func setup(along_x: bool) -> void:
	if along_x:
		rotation.y = PI / 2.0
	_make_zone(Vector3(2.0, 3.0, 6.0))
	var frame := Models.instance("Wall_UnevenBrick_Door_Round")
	add_child(frame)
	var back := Models.instance("Wall_UnevenBrick_Door_Round")
	back.rotation.y = PI
	add_child(back)
	for side in [0.0, PI]:
		var lintel := Models.instance(Level.WALL)
		lintel.position.y = Level.WALL_H
		lintel.rotation.y = side
		add_child(lintel)
	_door = Node3D.new()
	_door.position = Vector3(-0.55, 0, 0)
	add_child(_door)
	var door := Models.instance("Door_1_Round")
	door.position.z = -0.1
	_door.add_child(door)
	_block = _blocker(Vector3(2.0, Level.WALL_H * 2.0, 0.5), Vector3(0, Level.WALL_H, 0))
	var rune := Label3D.new()
	rune.font = ThemeDB.fallback_font   # bundled font with subscripts
	rune.text = "✦ Answer my riddles,\napprentice ✦"
	rune.font_size = 72
	rune.outline_size = 14
	rune.pixel_size = 0.004
	rune.modulate = Color(0.75, 0.6, 1.0)
	rune.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rune.position = Vector3(0, 3.0, 0.5)
	add_child(rune)
	_light(Color(0.7, 0.5, 1.0), 1.5, 5.0, Vector3(0, 2.2, 1.0))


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
