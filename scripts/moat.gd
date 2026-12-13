class_name Moat
extends Node3D
## A pool of icy water (LevelData "~"). Too wide to jump across, too cold to swim.
## A frost potion freezes the water around where it lands into slippery ice; a
## heat potion melts the ice back into water. A dry basin (LevelData.DRY_BASIN)
## has no water at all until something fills it.

signal frozen_cell
signal filled

const WATER_LEVEL := -0.35
const ICE_TOP := 0.0          # flush with the floor, so you can walk onto it
const RADIUS := 1             # a frost potion freezes a 3 x 3 patch

var level: Level
var cells: Array = []         # Vector2i
var frozen := {}              # Vector2i -> StaticBody3D
var dry := false
var _surface: MeshInstance3D  # one sheet of water over the whole pool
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
	_water_mat.emission_enabled = true
	_water_mat.emission = Color(0.05, 0.12, 0.2)
	_ice_mat = Models.mat(Color(0.75, 0.93, 1.0), 0.35, 0.92)
	_ice_mat.roughness = 0.05
	_ice_mat.metallic_specular = 1.0
	# The floors and walls around the pool hide the parts of the sheet that
	# aren't over water.
	var box := Rect2i(cells[0], Vector2i.ONE)
	for c: Vector2i in cells:
		box = box.expand(c).expand(c + Vector2i.ONE)
	var plane := PlaneMesh.new()
	plane.size = Vector2(box.size) * Level.CELL
	_water_mat.uv1_scale = Vector3(box.size.x * 2, box.size.y * 2, 1)
	_surface = Models.mesh_node(plane, _water_mat)
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_surface)
	_surface.global_position = Vector3((box.position.x + box.size.x / 2.0) * Level.CELL, WATER_LEVEL,
		(box.position.y + box.size.y / 2.0) * Level.CELL)
	dry = LevelData.DRY_BASIN.has_point(cells[0])
	if dry:
		_surface.visible = false


## Water pours in: the surface rises from the bottom of the basin.
func fill(seconds: float) -> void:
	if not dry or _surface.visible:
		return
	_surface.visible = true
	_surface.position.y = Level.WATER_BED + 0.1
	var tw := create_tween()
	tw.tween_property(_surface, "position:y", WATER_LEVEL, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		dry = false
		filled.emit())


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
func aim_points(kind: String) -> Array:
	if dry or kind != "frost":
		return []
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
	var at := level.cell_at(point)
	if dry:
		if k == "water":
			GameState.toast.emit("Splash! A little puddle at the bottom. It would take a LOT more water to fill this basin. Where could it come from?")
		elif k == "frost":
			GameState.toast.emit("There's no water down there to freeze. The basin is empty!")
		else:
			GameState.toast.emit("The potion smashes at the bottom of the empty basin.")
		return
	if k == "heat" and frozen.has(at):
		_melt_around(at)
		return
	if k == "stone" and frozen.has(at):
		GameState.toast.emit("The chalk splats on the ice and slides off. It needs a rough stone wall to harden against.")
		return
	if k != "frost":
		GameState.toast.emit(GameState.WRONG["water"].get(k, "Splash!"))
		return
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
	frozen_cell.emit()


## A heat potion on the ice: it melts back into water (and you'd better not
## be standing on it).
func _melt_around(at: Vector2i) -> void:
	for dx in range(-RADIUS, RADIUS + 1):
		for dy in range(-RADIUS, RADIUS + 1):
			var c := at + Vector2i(dx, dy)
			if frozen.has(c):
				var body: StaticBody3D = frozen[c]
				frozen.erase(c)
				body.collision_layer = 0
				var tw := create_tween()
				tw.tween_property(body, "scale", Vector3(1, 0.05, 1), 0.5)
				tw.tween_callback(body.queue_free)
	GameState.toast.emit("The heat potion RELEASES thermal energy, and the ice melts back into water. Melting and freezing are both physical changes: it's H₂O the whole time!")
