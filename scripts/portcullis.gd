class_name Portcullis
extends Interactable
## An iron gate (LevelData "|") across a doorway out of a dark zone. It is
## chained shut until every brazier in the zone burns, then it grinds up into
## the arch.

signal opened

var zone: DarkZone
var is_open := false
var _bars: Node3D
var _block: StaticBody3D
var _plaque: Label3D             # the sign on the near side (the far side has a copy)
var _signs: Array[Label3D] = []


## `along_x` = true when the corridor runs east-west (gate faces along X).
func setup(along_x: bool, z: DarkZone) -> void:
	zone = z
	if along_x:
		rotation.y = PI / 2.0
	_make_zone(Vector3(2.0, 3.0, 5.0))
	_block = _blocker(Vector3(2.0, Level.DOOR_H, 0.4), Vector3(0, Level.DOOR_H / 2.0, 0))
	_block.collision_layer = 1 | Level.CAMERA_LAYER   # a wall, as far as the camera is concerned
	var iron := Models.mat(Color(0.17, 0.16, 0.18))
	iron.metallic = 0.6
	iron.roughness = 0.5
	_bars = Node3D.new()
	add_child(_bars)
	for i in 7:
		var x := -0.9 + i * 0.3
		_bars.add_child(Models.cylinder(0.045, Level.DOOR_H, iron, Vector3(x, Level.DOOR_H / 2.0, 0)))
	for y in [0.6, 1.8, 3.0]:
		_bars.add_child(Models.box(Vector3(2.0, 0.12, 0.08), iron, Vector3(0, y, 0)))
	# A heavy chain and padlock, on both sides.
	var brass := Models.mat(Color(0.55, 0.42, 0.18))
	brass.metallic = 0.7
	for side in [-1.0, 1.0]:
		var lock := Models.box(Vector3(0.3, 0.34, 0.12), brass, Vector3(0, 1.3, side * 0.12))
		_bars.add_child(lock)
	# A sign hung in front of the bars on each side, so the bars never cut
	# through the writing. Light doesn't change it, so it can be read in the dark.
	for side in [1.0, -1.0]:
		var board := Label3D.new()
		board.font = ThemeDB.fallback_font
		board.font_size = 64
		board.outline_size = 12
		board.pixel_size = 0.004
		board.modulate = Color(1.0, 0.85, 0.55)
		board.double_sided = false   # from behind you only see the other side's sign
		board.position = Vector3(0, 2.4, side * 0.25)
		board.rotation.y = 0.0 if side > 0.0 else PI
		add_child(board)
		_signs.append(board)
	_plaque = _signs[0]
	zone.brazier_lit.connect(func(_n): _refresh())
	zone.lit_up.connect(func(_n): open())
	_refresh()


func _refresh() -> void:
	for board in _signs:
		board.text = "Braziers lit: %d / %d" % [zone.lit_count(), zone.braziers.size()]


func prompt() -> String:
	return "" if is_open else "Examine the iron gate"


func interact(player: Player) -> void:
	player.act("interact")
	GameState.toast.emit("An iron gate, chained shut. Its lock is linked to the mine's braziers: light ALL %d of them to open it. (%d lit so far.)"
		% [zone.braziers.size(), zone.lit_count()])


func open() -> void:
	if is_open:
		return
	is_open = true
	_block.collision_layer = 0
	for board in _signs:
		board.visible = false
	var tw := create_tween()
	tw.tween_property(_bars, "position:y", Level.DOOR_H - 0.35, 2.0).set_trans(Tween.TRANS_SINE)
	GameState.toast.emit("All the braziers are burning! With a rattle of chains, the iron gate grinds open.")
	opened.emit()
