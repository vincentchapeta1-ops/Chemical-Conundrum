class_name Moat
extends Node3D
## A pool of icy water (LevelData "~"). Too wide to jump across, too cold to swim.
## A frost potion freezes the water around where it lands into slippery ice.

signal frozen_cell

const WATER_LEVEL := -0.35
const ICE_TOP := 0.0          # flush with the floor, so you can walk onto it
const RADIUS := 1             # a frost potion freezes a 3 x 3 patch

var level: Level
var cells: Array = []         # Vector2i
var frozen := {}              # Vector2i -> StaticBody3D
var _water := {}              # Vector2i -> MeshInstance3D
var _water_mat: StandardMaterial3D
var _ice_mat: StandardMaterial3D
var _told := false
var _t := 0.0


func setup(lv: Level, group: Array) -> void:
	level = lv
	cells = group
	add_to_group("potion_target")
	_water_mat = Models.textured("water", Color(0.75, 0.9, 1.0, 0.88))
	_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_mat.uv1_scale = Vector3(2, 2, 1)
	_water_mat.emission_enabled = true
	_water_mat.emission = Color(0.05, 0.12, 0.2)
	_ice_mat = Models.mat(Color(0.75, 0.93, 1.0), 0.35, 0.92)
	_ice_mat.roughness = 0.05
	_ice_mat.metallic_specular = 1.0
	var plane := PlaneMesh.new()
	plane.size = Vector2(Level.CELL, Level.CELL)
	for c: Vector2i in cells:
		var mi := Models.mesh_node(plane, _water_mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = _center(c)
		_water[c] = mi


func _center(c: Vector2i) -> Vector3:
	return Vector3(c.x * Level.CELL + Level.CELL / 2.0, WATER_LEVEL, c.y * Level.CELL + Level.CELL / 2.0)


func _process(delta: float) -> void:
	_t += delta
	_water_mat.uv1_offset = Vector3(_t * 0.03, _t * 0.05, 0)


func obstacle() -> String:
	return "water"


func is_frozen(c: Vector2i) -> bool:
	return frozen.has(c)


func all_frozen() -> bool:
	return frozen.size() == cells.size()


## Unfrozen water next to solid ground or ice: the next place to freeze.
func aim_points(_kind: String) -> Array:
	var out := []
	for c: Vector2i in cells:
		if frozen.has(c):
			continue
		for d in Level.NEIGHBORS_4:
			var n: Vector2i = c + d
			if frozen.has(n) or level.is_floor(n.x, n.y):
				out.append(_center(c))
				break
	return out


func hit(point: Vector3, _kind: String) -> bool:
	return level.cell_at(point) in cells and point.y < ICE_TOP + 0.6


func on_potion(k: String, point: Vector3) -> void:
	if k != "frost":
		GameState.toast.emit(GameState.WRONG["water"].get(k, "Splash!"))
		return
	var at := level.cell_at(point)
	var n := 0
	for dx in range(-RADIUS, RADIUS + 1):
		for dy in range(-RADIUS, RADIUS + 1):
			var c := at + Vector2i(dx, dy)
			if c in cells and not frozen.has(c):
				get_tree().create_timer(0.05 * (absi(dx) + absi(dy))).timeout.connect(freeze.bind(c))
				n += 1
	if not _told:
		_told = true
		GameState.toast.emit("Crackle! The frost potion ABSORBS thermal energy from the water (endothermic), and the water freezes solid. Careful: ice is slippery!")
	elif n == 0:
		GameState.toast.emit("That water is already frozen. Throw the frost potion at the open water.")


func freeze(c: Vector2i) -> void:
	if frozen.has(c):
		return
	var body := StaticBody3D.new()
	body.add_to_group("ice")
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(Level.CELL, 0.6, Level.CELL)
	cs.shape = shape
	cs.position.y = -0.3
	body.add_child(cs)
	var slab := Models.box(Vector3(Level.CELL - 0.06, 0.6, Level.CELL - 0.06), _ice_mat, Vector3(0, -0.3, 0))
	body.add_child(slab)
	var rng := RandomNumberGenerator.new()
	rng.seed = c.x * 73 + c.y * 19
	for i in 3:
		var shard := Models.mesh_node(PrismMesh.new(), _ice_mat,
			Vector3(rng.randf_range(-0.8, 0.8), 0.05, rng.randf_range(-0.8, 0.8)))
		(shard.mesh as PrismMesh).size = Vector3(0.18, 0.22, 0.18)
		body.add_child(shard)
	add_child(body)
	body.global_position = Vector3(_center(c).x, ICE_TOP, _center(c).z)
	frozen[c] = body
	# Grow up out of the water.
	slab.scale = Vector3(1, 0.05, 1)
	create_tween().tween_property(slab, "scale", Vector3.ONE, 0.35)
	if _water.has(c):
		_water[c].visible = false
	frozen_cell.emit()
