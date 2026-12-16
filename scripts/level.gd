class_name Level
extends Node3D
## Builds the castle from LevelData with Kenney's Retro Fantasy Kit: every wall,
## ledge and pillar is a stack of 2 m stone blocks, so all the pieces line up.

const CELL := 2.0
const BLOCK_H := 2.0           # one stone block (Retro "wall" scaled x2)
## Collision layer of the castle itself (walls, floors, ceiling, and closed
## doors and gates) but not its furniture or anything that moves: what the
## camera bumps into.
const CAMERA_LAYER := 4
const TOP := 10.0              # height of the castle walls and ceiling
const DOOR_H := 4.0            # stone arch over a doorway
const HIGH_DOOR_H := 9.0       # ...and over a high doorway
const PIT := -6.0
const RAM_SLOT_H := BLOCK_H   # the opening a stone ram (E) slides out of
const WATER_BED := -2.5
const HEIGHTS := {".": 0.0, ",": 0.0, ";": 5.0, "_": 1.0, "=": 2.5, "^": 5.0, "p": PIT, "~": WATER_BED}
const BLOCK := "retro/wall"
const WINDOW := "retro/wall-window"    # the window is on the block's -Z face
const FLOORS := {"stone": "retro/floor", "flat": "retro/floor-flat", "wood": "retro/wood-floor"}
const CEILING := "retro/wood-floor"
const S := 2.0                 # Retro and Town kit pieces are 1 unit = 1 cell
const FURNITURE_S := 2.3       # the Furniture Kit is smaller

## char -> [model, scale, against a wall?, solid?, look, things on top (optional)]
## "flask" on top means a little potion bottle.
const DECOR := {
	"K": ["furniture/bookcaseClosedWide", FURNITURE_S, true, true],
	"T": ["furniture/tableCloth", FURNITURE_S, true, true, "", ["flask", "furniture/books", "flask", "flask"]],
	"S": ["furniture/sideTableDrawers", FURNITURE_S, true, true, "", ["furniture/books", "flask"]],
	"J": ["furniture/bedSingle", FURNITURE_S, true, true],
	"G": ["furniture/pottedPlant", FURNITURE_S, true, true],
	"U": ["furniture/rugRound", FURNITURE_S, false, false],
	"W": ["furniture/rugRectangle", FURNITURE_S, false, false],
	"R": ["retro/barrels", 2.6, true, true],
	"C": ["retro/detail-crate", 3.2, true, true],
	"A": ["town/stall-red", 1.7, true, true],
	"Y": ["town/cart", 2.2, true, true, "wood"],
	"O": ["town/rock-large", 1.4, false, true, "rock"],
	"Z": ["town/rock-wide", 1.2, true, true, "rock"],
}

## Extra furniture each room gets along its walls, placed only where it cannot
## block a way through or help anyone skip a puzzle.
## [model, scale, things standing on top, loose (slid and turned a little)?, look]
const DRESSING := {
	"Alchemist's Workshop": [
		["furniture/bookcaseClosed", FURNITURE_S, [], false],
		["furniture/bookcaseClosedDoors", FURNITURE_S, [], false],
		["furniture/bookcaseOpenLow", FURNITURE_S, ["flask", "furniture/books", "furniture/plantSmall2"], false],
		["furniture/table", FURNITURE_S, ["furniture/books", "flask", "flask", "furniture/plantSmall1"], false],
		["furniture/sideTable", FURNITURE_S, ["flask", "furniture/books"], false],
		["furniture/coatRackStanding", FURNITURE_S, [], true],
		["retro/detail-crate", 3.2, [], true],
	],
	"Great Hall": [
		["furniture/bench", FURNITURE_S, [], false],
		["furniture/tableCross", FURNITURE_S, ["furniture/books", "flask", "furniture/plantSmall3"], false],
		["furniture/bookcaseOpenLow", FURNITURE_S, ["furniture/books", "furniture/books"], false],
		["retro/barrels", 2.6, [], true],
		["retro/detail-barrel", 3.2, [], true],
		["retro/detail-crate", 3.2, ["retro/detail-crate-small"], true],
	],
	"Forge": [
		["retro/detail-crate", 3.2, ["retro/detail-crate-small"], true],
		["retro/detail-crate-ropes", 3.2, [], true],
		["retro/barrels", 2.6, [], true],
		["retro/detail-barrel", 3.2, [], true],
		["town/wheel", 2.2, [], true, "wood"],
	],
	"Frozen Cistern": [
		["retro/barrels", 2.6, [], true],
		["retro/detail-barrel", 3.2, [], true],
		["retro/detail-crate-ropes", 3.2, [], true],
	],
	"Chalk Quarry": [
		["retro/detail-crate", 3.2, ["retro/detail-crate-small"], true],
		["retro/detail-crate-small", 3.2, [], true],
		["town/rock-small", 1.0, [], true, "rock"],
		["town/wheel", 2.2, [], true, "wood"],
		["retro/barrels", 2.6, [], true],
	],
	"Hall of Elements": [
		["furniture/bench", FURNITURE_S, [], false],
		["furniture/bookcaseClosed", FURNITURE_S, [], false],
		["furniture/bookcaseOpenLow", FURNITURE_S, ["furniture/books", "furniture/plantSmall1"], false],
		["retro/barrels", 2.6, [], true],
		["retro/detail-barrel", 3.2, [], true],
		["retro/detail-crate-ropes", 3.2, [], true],
	],
}
const DRESS_CHANCE := 0.55
const FLASK_COLORS := [Color(0.3, 0.8, 1.0), Color(1.0, 0.45, 0.2), Color(0.5, 1.0, 0.4),
	Color(0.85, 0.4, 1.0), Color(1.0, 0.9, 0.3)]
## Rooms that get banners between their torches.
const BANNER_ROOMS := ["Great Hall", "Forge", "Hall of Elements", "Frozen Cistern"]
## Rooms with little wall shelves of books and bottles: chance per free wall.
const WALL_SHELF_ROOMS := {"Alchemist's Workshop": 0.8, "Great Hall": 0.45, "Forge": 0.35,
	"Frozen Cistern": 0.3, "Chalk Quarry": 0.3}
## Rooms with tall tapestries high on the walls.
const TAPESTRY_ROOMS := ["Great Hall", "Hall of Elements", "The Broken Stair", "Forge",
	"Frozen Cistern", "Alchemist's Workshop"]
## Rooms with oak beams and posts on their stone walls (not the marble hall).
const TIMBER_ROOMS := ["Alchemist's Workshop", "Great Hall", "The Broken Stair", "Forge",
	"Frozen Cistern", "Chalk Quarry"]
const BEAM_Y := 4.0            # the wall beam runs just above the doorway arches
const BOOK_COLORS := [Color(0.55, 0.12, 0.12), Color(0.14, 0.24, 0.5), Color(0.16, 0.38, 0.2),
	Color(0.42, 0.22, 0.48), Color(0.5, 0.33, 0.16), Color(0.22, 0.19, 0.17), Color(0.66, 0.52, 0.26)]
const TAPESTRY_COLORS := [Color(0.5, 0.08, 0.1), Color(0.1, 0.18, 0.45), Color(0.1, 0.32, 0.18),
	Color(0.32, 0.12, 0.42)]
const JAR_COLORS := [Color(0.5, 0.7, 0.4), Color(0.75, 0.55, 0.25), Color(0.55, 0.6, 0.7), Color(0.7, 0.3, 0.25)]

const NEIGHBORS_8 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const NEIGHBORS_4 := [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]
## The 8 cells around a cell, in order around the circle.
const RING := [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
	Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]

var terrain: Array[String] = LevelData.TERRAIN
var objects: Array[String] = LevelData.OBJECTS
var rows := 0
var cols := 0
var _batch := Models.Batch.new()
var _body: StaticBody3D       # walls, floors and ceiling
var _props: StaticBody3D      # the solid furniture (you bump into it; the camera doesn't)
var decor_cells := {}          # Vector2i -> true: cells with solid furniture
var prop_shapes: Array[CollisionShape3D] = []   # the solid furniture's boxes (tests check none is a step up to a ledge)
var ram_slots := {}            # Vector2i -> true: wall cells with a slot a stone ram (E) slides out of
var _fill_rng := RandomNumberGenerator.new()
static var _shelf_cache := {}


func build() -> void:
	rows = terrain.size()
	cols = terrain[0].length()
	_body = StaticBody3D.new()
	_body.name = "Castle"
	_body.collision_layer = 1 | CAMERA_LAYER
	add_child(_body)
	_props = StaticBody3D.new()
	_props.name = "Furniture"
	add_child(_props)
	_batch.looks["deep"] = Models.textured("cobblestone", Color(0.3, 0.3, 0.36))
	_batch.looks["rock"] = Models.mat(Color(0.56, 0.54, 0.52))
	_batch.looks["wood"] = Models.textured("planks", Color(0.8, 0.62, 0.48))
	_batch.looks["marble"] = Models.world_textured("marble", 0.5, 0.08)
	_fill_rng.seed = 4242
	_make_gen_models()
	for cell in object_cells("E"):
		var slot: Vector2i = cell + wall_side(cell.x, cell.y)
		if is_wall(slot.x, slot.y):
			ram_slots[slot] = true
	_build_collision()
	_build_floors()
	_build_blocks()
	_build_ceiling()
	_build_decor()
	# Only the stone walls cast the moon's shadows across the floors: the
	# furniture, books and bottles stand against them, in their shadow anyway.
	_batch.casters = {BLOCK: true, WINDOW: true}
	# The camera doesn't bump into furniture. Looking up, it can pass through
	# a bookcase, and it can skim right over a market stall's roof (which is
	# about as high as the camera), so those dissolve close up.
	_batch.fade_near = {DECOR["K"][0]: Vector2(0.3, 1.3), DECOR["A"][0]: Vector2(1.2, 2.8)}
	_batch.build(self)


# ------------------------------------------------------------------ queries

func ch(c: int, r: int) -> String:
	if r < 0 or r >= rows or c < 0 or c >= cols:
		return "#"
	return terrain[r][c]


func is_wall(c: int, r: int) -> bool:
	return ch(c, r) == "#"


func is_water(c: int, r: int) -> bool:
	return ch(c, r) == "~"


func is_pit(c: int, r: int) -> bool:
	return ch(c, r) == "p"


## Polished marble (LevelData.SLICK): chalk can't stick to these walls.
func is_slick(c: int, r: int) -> bool:
	for rect: Rect2i in LevelData.ROUGH:
		if rect.has_point(Vector2i(c, r)):
			return false
	for rect: Rect2i in LevelData.SLICK:
		if rect.has_point(Vector2i(c, r)):
			return true
	return false


## Can you stand here (a floor that isn't a chasm or water)?
func is_floor(c: int, r: int) -> bool:
	return not (is_wall(c, r) or is_pit(c, r) or is_water(c, r))


## Floor height of a cell (walls: the top of the castle).
func height(c: int, r: int) -> float:
	return HEIGHTS.get(ch(c, r), TOP)


## World position of a cell's floor center.
func cell_pos(c: int, r: int) -> Vector3:
	return Vector3(c * CELL + CELL / 2.0, height(c, r), r * CELL + CELL / 2.0)


func cell_at(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / CELL)), int(floor(p.z / CELL)))


func room_at(p: Vector3) -> String:
	return room_of(cell_at(p))


func room_of(c: Vector2i) -> String:
	for room in LevelData.ROOMS:
		if (room[1] as Rect2i).has_point(c):
			return room[0]
	return ""


func object_cells(o: String) -> Array:
	var out := []
	for r in rows:
		for c in cols:
			if objects[r][c] == o:
				out.append(Vector2i(c, r))
	return out


## Direction (unit grid step) of the nearest wall next to a cell, or ZERO.
func wall_side(c: int, r: int) -> Vector2i:
	for d in NEIGHBORS_4:
		if is_wall(c + d.x, r + d.y) or height(c + d.x, r + d.y) > height(c, r) + 0.1:
			return d
	return Vector2i.ZERO


## For a dead end (one way out): the direction of the wall facing that way out.
## Otherwise the same as wall_side().
func dead_end_side(c: int, r: int) -> Vector2i:
	var open := []
	for d in NEIGHBORS_4:
		if not is_wall(c + d.x, r + d.y) and absf(height(c + d.x, r + d.y) - height(c, r)) < 0.1:
			open.append(d)
	if open.size() == 1:
		return -open[0]
	return wall_side(c, r)


## Groups of touching water cells: [[Vector2i, ...], ...]
func water_groups() -> Array:
	var seen := {}
	var groups := []
	for r in rows:
		for c in cols:
			if not is_water(c, r) or seen.has(Vector2i(c, r)):
				continue
			var group := []
			var todo := [Vector2i(c, r)]
			seen[Vector2i(c, r)] = true
			while not todo.is_empty():
				var p: Vector2i = todo.pop_back()
				group.append(p)
				for d in NEIGHBORS_4:
					var n: Vector2i = p + d
					if is_water(n.x, n.y) and not seen.has(n):
						seen[n] = true
						todo.append(n)
			groups.append(group)
	return groups


## Lowest floor next to a cell (walls ignored), or INF if it has no open neighbours.
func lowest_neighbor(c: int, r: int) -> float:
	var lo := INF
	for d in NEIGHBORS_8:
		if not is_wall(c + d.x, r + d.y):
			lo = minf(lo, height(c + d.x, r + d.y))
	return lo


# ------------------------------------------------------------------ building

func _add_box(size: Vector3, center: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
	_body.add_child(cs)


func _build_collision() -> void:
	# Merge horizontal runs of equal height into single boxes.
	for r in rows:
		var c := 0
		while c < cols:
			var h := height(c, r)
			var start := c
			while c < cols and is_equal_approx(height(c, r), h):
				c += 1
			var length := c - start
			var top := (TOP + 4.0) if h >= TOP else h
			var bottom := PIT - 2.0
			_add_box(Vector3(length * CELL, top - bottom, CELL),
				Vector3(start * CELL + length * CELL / 2.0, (top + bottom) / 2.0, r * CELL + CELL / 2.0))
	# Arches over doorways, and one solid ceiling over the whole castle.
	for r in rows:
		for c in cols:
			var arch := _arch_height(c, r)
			if arch < TOP:
				_add_box(Vector3(CELL, TOP - arch, CELL), Vector3(c * CELL + CELL / 2.0, (TOP + arch) / 2.0, r * CELL + CELL / 2.0))
	_add_box(Vector3(cols * CELL, 0.5, rows * CELL), Vector3(cols * CELL / 2.0, TOP + 0.25, rows * CELL / 2.0))


func _arch_height(c: int, r: int) -> float:
	match ch(c, r):
		",": return DOOR_H
		";": return HIGH_DOOR_H
	return TOP


func _floor_style(c: int, r: int) -> String:
	for room in LevelData.ROOMS:
		if (room[1] as Rect2i).has_point(Vector2i(c, r)):
			return room[2]
	return "stone"


func _floor_model(c: int, r: int) -> String:
	if is_pit(c, r) or is_water(c, r):
		return FLOORS["flat"]
	return FLOORS[_floor_style(c, r)]


## Thickness of a floor tile once scaled.
func _tile_t(model: String) -> float:
	return Models.aabb(model).size.y * S


func _build_floors() -> void:
	for r in rows:
		for c in cols:
			if is_wall(c, r):
				continue
			var model := _floor_model(c, r)
			var p := Vector3(c * CELL + CELL / 2.0, height(c, r) - _tile_t(model), r * CELL + CELL / 2.0)
			var look := "deep" if is_pit(c, r) or is_water(c, r) else ""
			_batch.add(model, Transform3D(Basis.from_scale(Vector3.ONE * S), p), look)


## Stacks of stone blocks: walls from the ceiling down to the lowest floor next
## to them, and raised floors from their top down to the floor below them.
func _build_blocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	for r in rows:
		for c in cols:
			var lo := lowest_neighbor(c, r)
			if lo == INF:
				continue
			if is_wall(c, r) and ram_slots.has(Vector2i(c, r)):
				# A stone ram's slot: an opening one block high at the bottom
				# (the Pusher lines it), so the ram slides out of a real hole
				# instead of through solid stone.
				_stack(c, r, TOP, maxf(lo, RAM_SLOT_H))
				continue
			if is_wall(c, r):
				# Some walls that face a ground-level room get a window.
				var window_dir := Vector2i.ZERO
				for d in NEIGHBORS_4:
					if ch(c + d.x, r + d.y) == "." and objects[r + d.y][c + d.x] == "." and rng.randf() < 0.14:
						window_dir = d
						break
				_stack(c, r, TOP, lo, window_dir)
				continue
			var h := height(c, r)
			if lo < h:
				# Just below the tile: the flat tiles have no thickness, and a block
				# top at the same height would flicker through them (z-fighting).
				_stack(c, r, h - _tile_t(_floor_model(c, r)) - 0.03, lo)
			var arch := _arch_height(c, r)
			if arch < TOP:
				_stack(c, r, TOP, arch)


## `window_dir` points from the wall into the room the window faces.
func _stack(c: int, r: int, top: float, bottom: float, window_dir := Vector2i.ZERO) -> void:
	var y := top
	while y > bottom + 0.01:
		var base := y - BLOCK_H
		var model := BLOCK
		var yaw := 0.0
		# Windows go in the second block up (2-4 m above the floor).
		if window_dir != Vector2i.ZERO and absf(base - 2.0) < 0.1:
			model = WINDOW
			yaw = atan2(-float(window_dir.x), -float(window_dir.y))   # turn -Z toward the room
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * S),
			Vector3(c * CELL + CELL / 2.0, base, r * CELL + CELL / 2.0))
		if base < bottom:
			# Last block: squash it so it ends at the floor instead of poking below it.
			xf = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(S, y - bottom, S)),
				Vector3(c * CELL + CELL / 2.0, bottom, r * CELL + CELL / 2.0))
		# Stone below the floor (the sides of chasms and water) is dark, so
		# a chasm reads as a deep hole. The last hall is polished white marble
		# (chalk can't grip it), apart from its patches of ordinary rough stone.
		var look := ""
		if is_slick(c, r):
			look = "marble"
		elif y <= 0.5:
			look = "deep"
		_batch.add(model, xf, look)
		y = base


## Plank ceiling with beams over every room. It also stops jumps and keeps the
## camera inside.
func _build_ceiling() -> void:
	var batch := Models.Batch.new()
	var flip := Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * S)
	var t := _tile_t(CEILING)
	var beams: Array[Transform3D] = []
	for r in rows:
		for c in cols:
			if is_wall(c, r):
				continue
			var p := Vector3(c * CELL + CELL / 2.0, TOP + t, r * CELL + CELL / 2.0)
			batch.add(CEILING, Transform3D(flip, p))
			if r % 2 == 0:
				beams.append(Transform3D(Basis.IDENTITY, Vector3(p.x, TOP - 0.15, p.z - CELL / 2.0)))
	var holder := Node3D.new()
	holder.name = "Ceiling"
	add_child(holder)
	batch.build(holder, false)
	var beam := BoxMesh.new()
	beam.size = Vector3(CELL + 0.02, 0.3, 0.3)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = beam
	mm.instance_count = beams.size()
	for i in beams.size():
		mm.set_instance_transform(i, beams[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Beams"
	mmi.multimesh = mm
	mmi.material_override = Models.textured("planks", Color(0.55, 0.42, 0.35))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mmi)


func _build_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for r in rows:
		for c in cols:
			var o := objects[r][c]
			if DECOR.has(o):
				var info: Array = DECOR[o]
				var xf := _place_decor(info, c, r)
				var tops: Array = info[5] if info.size() > 5 else []
				var size := Models.aabb(info[0]).size * float(info[1])
				for i in tops.size():
					_put_on_top(tops[i], float(info[1]), xf, size, i, tops.size(), rng)
			elif o == "N":
				_banner(c, r)
			elif o == "H":
				_hanging_lamp(cell_pos(c, r))
	_dress_rooms()
	# Torches along the walls: on every few wall faces next to a ground-level
	# floor, and banners between them in the big halls.
	var n := 0
	for r in rows:
		for c in cols:
			if ch(c, r) != "." or objects[r][c] != "." or _in_dark_room(c, r):
				continue
			for d in NEIGHBORS_4:
				if not is_wall(c + d.x, r + d.y) or ram_slots.has(Vector2i(c, r) + d):
					continue
				n += 1
				if n % 6 == 0:
					var edge := cell_pos(c, r) + Vector3(d.x, 0, d.y) * (CELL / 2.0 - 0.12)
					_torch(edge + Vector3(0, 2.6, 0), d)
				elif n % 6 == 3 and room_of(Vector2i(c, r)) in BANNER_ROOMS and not _near_doorway(c, r):
					_banner(c, r, d)
				elif n % 6 in [2, 4] and not decor_cells.has(Vector2i(c, r)) and not _near_doorway(c, r) \
						and _fill_rng.randf() < WALL_SHELF_ROOMS.get(room_of(Vector2i(c, r)), 0.0):
					_wall_shelf(c, r, d)
	_dress_walls()


## Furniture along the walls (see DRESSING). Row by row, so each piece already
## placed counts as an obstacle when the next one checks that the way is clear.
func _dress_rooms() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1789
	for r in rows:
		for c in cols:
			var props: Array = DRESSING.get(room_of(Vector2i(c, r)), [])
			if props.is_empty() or not _can_dress(c, r) or rng.randf() > DRESS_CHANCE:
				continue
			var info: Array = props[rng.randi() % props.size()]
			var size := Models.aabb(info[0]).size * float(info[1])
			var slide := 0.0
			var turn := 0.0
			if info[3]:
				slide = rng.randf_range(-1.0, 1.0) * maxf(0.0, CELL / 2.0 - size.x / 2.0 - 0.1)
				turn = rng.randf_range(-0.3, 0.3)
			var piece := [info[0], info[1], true, true, info[4] if info.size() > 4 else ""]
			var xf := _place_decor(piece, c, r, slide, turn)
			var tops: Array = info[2]
			for i in tops.size():
				_put_on_top(tops[i], float(info[1]), xf, size, i, tops.size(), rng)


## A free wall-side cell in a room, away from doorways, chasms, water, ledges
## (a bookcase must not become a step up) and anything a puzzle uses.
func _can_dress(c: int, r: int) -> bool:
	if ch(c, r) != "." or objects[r][c] != "." or _in_dark_room(c, r) or decor_cells.has(Vector2i(c, r)):
		return false
	if wall_side(c, r) == Vector2i.ZERO:
		return false
	for dr in range(-4, 5):
		for dc in range(-4, 5):
			var t := ch(c + dc, r + dr)
			if t in ["=", "^", ";", "_"]:
				return false
			if maxi(absi(dc), absi(dr)) > 1:
				continue
			if t != "." and t != "#":
				return false
			var o: String = objects[r + dr][c + dc] if t == "." else "."
			if not (o == "." or o == "N" or o == "H" or DECOR.has(o)):
				return false
	# The free cells around this one must stay joined up without it, so the
	# piece never cuts a corridor or closes a turn.
	var runs := 0
	for i in RING.size():
		var a: Vector2i = RING[i]
		var b: Vector2i = RING[i - 1]
		if _walkable(c + a.x, r + a.y) and not _walkable(c + b.x, r + b.y):
			runs += 1
	return runs == 1


func _walkable(c: int, r: int) -> bool:
	return ch(c, r) == "." and not decor_cells.has(Vector2i(c, r))


func _near_doorway(c: int, r: int) -> bool:
	for d in NEIGHBORS_8:
		if ch(c + d.x, r + d.y) in [",", ";"]:
			return true
	return false


## Books, plants or a small crate on top of a piece of furniture. Slot i of n
## along the piece's width.
func _put_on_top(model: String, sc: float, base: Transform3D, size: Vector3, i: int, n: int, rng: RandomNumberGenerator) -> void:
	var w := size.x / n
	var x := -size.x / 2.0 + w * (i + 0.5) + rng.randf_range(-0.1, 0.1) * w
	var z := rng.randf_range(-0.2, 0.2) * size.z
	var xf := base * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)), Vector3(x, size.y, z))
	if model == "flask":
		_batch.add("gen/flask-%d" % (rng.randi() % FLASK_COLORS.size()), xf.scaled_local(Vector3.ONE * 0.7))
		return
	var box := Models.aabb(model)
	var centre := box.get_center() * sc
	_batch.add(model, xf * Transform3D(Basis.from_scale(Vector3.ONE * sc), -Vector3(centre.x, box.position.y * sc, centre.z)))


func _in_dark_room(c: int, r: int) -> bool:
	for z: Array in LevelData.DARK:
		if (z[1] as Rect2i).grow(1).has_point(Vector2i(c, r)):
			return true
	return false


## Places one DECOR or DRESSING piece in a cell and returns where its base
## centre ended up (facing away from the wall). `slide` moves it along the wall.
func _place_decor(info: Array, c: int, r: int, slide := 0.0, turn := 0.0) -> Transform3D:
	var model: String = info[0]
	var sc: float = info[1]
	var box := Models.aabb(model)
	var size := box.size * sc
	var pos := cell_pos(c, r)
	var yaw := 0.0
	var d := wall_side(c, r) if info[2] else Vector2i.ZERO
	if d != Vector2i.ZERO:
		yaw = atan2(-float(d.x), -float(d.y))   # front (+Z) faces away from the wall
		pos += Vector3(d.x, 0, d.y) * (CELL / 2.0 - size.z / 2.0 - 0.08)
		pos += Vector3(-d.y, 0, d.x) * slide
	var xf := Transform3D(Basis(Vector3.UP, yaw + turn), pos)
	var centre := box.get_center() * sc
	var look: String = info[4] if info.size() > 4 else ""
	var model_xf := xf * Transform3D(Basis.from_scale(Vector3.ONE * sc), -Vector3(centre.x, box.position.y * sc, centre.z))
	_batch.add(model, model_xf, look)
	if model.begins_with("furniture/bookcase") and not model.ends_with("Doors"):
		for shelf: Array in _shelves(model):
			var corner := model_xf * Vector3(shelf[2], shelf[0], shelf[4])
			_fill_shelf(Transform3D(xf.basis, corner), (shelf[3] - shelf[2]) * sc, shelf[1] * sc, (shelf[5] - shelf[4]) * sc)
	if info[3]:
		decor_cells[Vector2i(c, r)] = true
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(minf(size.x, CELL), size.y, minf(size.z, CELL))
		cs.shape = shape
		cs.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, size.y / 2.0, 0))
		_props.add_child(cs)
		prop_shapes.append(cs)
	return xf


func _banner(c: int, r: int, d := Vector2i.ZERO) -> void:
	if d == Vector2i.ZERO:
		d = wall_side(c, r)
	if d == Vector2i.ZERO:
		return
	# Town kit banners hang on the +X side of their origin; turn +X toward the wall.
	var yaw := atan2(-float(d.y), float(d.x))
	var model := "town/banner-red" if (c + r) % 2 == 0 else "town/banner-green"
	var sc := 2.6
	var wall := cell_pos(c, r) + Vector3(d.x, 0, d.y) * (CELL / 2.0 - 0.04)
	var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc)
	_batch.add(model, Transform3D(b, wall - b * Vector3(0.425, 0, 0) + Vector3(0, 2.4, 0)))


func _torch(pos: Vector3, d: Vector2i) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.basis = Basis(Vector3.UP, atan2(-float(d.x), -float(d.y)))
	add_child(holder)
	var wood := Models.cylinder(0.05, 0.55, Models.textured("planks", Color(0.6, 0.45, 0.35)), Vector3(0, 0, 0.18), 0.035)
	wood.rotation.x = 0.45
	holder.add_child(wood)
	holder.add_child(Models.box(Vector3(0.14, 0.2, 0.06), Models.mat(Color(0.2, 0.2, 0.22)), Vector3(0, -0.1, 0.03)))
	var flame := Models.sphere(0.11, Models.mat(Color(1.0, 0.6, 0.2), 4.0), Vector3(0, 0.3, 0.3))
	flame.scale = Vector3(1, 1.5, 1)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(flame)


func _hanging_lamp(floor_pos: Vector3) -> void:
	var p := Vector3(floor_pos.x, 6.6, floor_pos.z)
	var iron := Models.mat(Color(0.15, 0.14, 0.16))
	add_child(Models.cylinder(0.03, TOP - p.y, iron, p + Vector3(0, (TOP - p.y) / 2.0, 0)))
	add_child(Models.cylinder(0.12, 0.1, iron, p + Vector3(0, 0.33, 0), 0.32))
	add_child(Models.cylinder(0.32, 0.08, iron, p + Vector3(0, -0.33, 0), 0.2))
	var glow := Models.sphere(0.26, Models.mat(Color(1.0, 0.78, 0.45), 3.0), p)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.55)
	light.light_energy = 2.0
	light.omni_range = 15.0
	light.omni_attenuation = 0.8
	light.position = p + Vector3(0, -0.5, 0)
	light.add_to_group("lamp")
	add_child(light)


# ------------------------------------------------------------------ shelves and walls

## Small things built in code and drawn in batches like the Kenney models:
## books, bottles, jars, a wall shelf, oak beams and tapestries.
static func _make_gen_models() -> void:
	if Models.registered("gen/book"):
		return
	var one := Transform3D.IDENTITY
	var I := Basis.IDENTITY
	var gold := Models.mat(Color(0.85, 0.66, 0.28))
	gold.metallic = 0.6
	gold.roughness = 0.4
	var tinted := Models.mat(Color.WHITE)       # takes each copy's own color
	tinted.vertex_color_use_as_albedo = true
	tinted.vertex_color_is_srgb = true
	tinted.roughness = 0.85
	var glassy := Models.mat(Color.WHITE)
	glassy.vertex_color_use_as_albedo = true
	glassy.vertex_color_is_srgb = true
	glassy.roughness = 0.15
	glassy.metallic_specular = 0.9
	var cork := Models.mat(Color(0.55, 0.38, 0.22))
	var iron := Models.mat(Color(0.18, 0.17, 0.19))
	iron.metallic = 0.5
	iron.roughness = 0.5
	var oak := Models.textured("planks", Color(0.52, 0.38, 0.28))
	oak.uv1_triplanar = true
	oak.uv1_world_triplanar = true
	oak.uv1_scale = Vector3.ONE * 0.6
	# A book: a unit box standing on y = 0 (each copy is scaled to its size),
	# spine toward +Z with two gilt bands.
	Models.register("gen/book", [
		[Models.merged([[_bm(Vector3.ONE), Transform3D(I, Vector3(0, 0.5, 0))]], tinted), one],
		[Models.merged([[_bm(Vector3(1.06, 0.05, 0.04)), Transform3D(I, Vector3(0, 0.15, 0.5))],
			[_bm(Vector3(1.06, 0.05, 0.04)), Transform3D(I, Vector3(0, 0.85, 0.5))]], gold), one],
	])
	# Potion bottles, one model per color so each can glow its own color.
	for i in FLASK_COLORS.size():
		var glass := Models.mat(FLASK_COLORS[i], 0.6)
		glass.roughness = 0.15
		glass.metallic_specular = 0.9
		Models.register("gen/flask-%d" % i, [
			[Models.merged([[_sphere(0.17), Transform3D(I, Vector3(0, 0.17, 0))],
				[_cyl(0.06, 0.06, 0.16), Transform3D(I, Vector3(0, 0.38, 0))]], glass), one],
			[Models.merged([[_cyl(0.065, 0.065, 0.07), Transform3D(I, Vector3(0, 0.49, 0))]], cork), one],
		])
	# A jar of ingredients with a wooden lid.
	Models.register("gen/jar", [
		[Models.merged([[_cyl(0.1, 0.1, 0.22), Transform3D(I, Vector3(0, 0.11, 0))]], glassy), one],
		[Models.merged([[_cyl(0.108, 0.108, 0.05), Transform3D(I, Vector3(0, 0.245, 0))],
			[_sphere(0.03), Transform3D(I, Vector3(0, 0.28, 0))]], cork), one],
	])
	# A shelf on two iron brackets: origin on the wall, top of the board at
	# y = 0, sticking out toward +Z.
	var bracket := Basis(Vector3.RIGHT, -0.8)
	Models.register("gen/wall-shelf", [
		[Models.merged([[_bm(Vector3(1.6, 0.07, 0.36)), Transform3D(I, Vector3(0, -0.035, 0.18))]], oak), one],
		[Models.merged([
			[_bm(Vector3(0.05, 0.34, 0.04)), Transform3D(I, Vector3(-0.6, -0.24, 0.02))],
			[_bm(Vector3(0.05, 0.34, 0.04)), Transform3D(I, Vector3(0.6, -0.24, 0.02))],
			[_bm(Vector3(0.05, 0.04, 0.42)), Transform3D(bracket, Vector3(-0.6, -0.22, 0.16))],
			[_bm(Vector3(0.05, 0.04, 0.42)), Transform3D(bracket, Vector3(0.6, -0.22, 0.16))]], iron), one],
	])
	# An oak beam: a unit box each copy stretches.
	Models.register("gen/oak", [[Models.merged([[_bm(Vector3.ONE), one]], oak), one]])
	# A tapestry hanging from a rod at the origin, front toward +Z, with a
	# golden potion flask on it.
	Models.register("gen/tapestry", [
		[Models.merged([
			[_bm(Vector3(1.3, 2.9, 0.03)), Transform3D(I, Vector3(0, -1.5, 0.03))],
			[_prism(Vector3(1.3, 0.45, 0.03)), Transform3D(Basis(Vector3.BACK, PI), Vector3(0, -3.175, 0.03))]], tinted), one],
		[Models.merged([
			[_bm(Vector3(0.06, 2.9, 0.04)), Transform3D(I, Vector3(-0.6, -1.5, 0.035))],
			[_bm(Vector3(0.06, 2.9, 0.04)), Transform3D(I, Vector3(0.6, -1.5, 0.035))],
			[_bm(Vector3(1.3, 0.07, 0.04)), Transform3D(I, Vector3(0, -0.12, 0.035))],
			[_bm(Vector3(1.3, 0.07, 0.04)), Transform3D(I, Vector3(0, -2.88, 0.035))],
			[_cyl(0.3, 0.3, 0.04), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, -1.8, 0.04))],
			[_bm(Vector3(0.16, 0.4, 0.04)), Transform3D(I, Vector3(0, -1.36, 0.04))],
			[_bm(Vector3(0.3, 0.07, 0.04)), Transform3D(I, Vector3(0, -1.15, 0.04))],
			[_sphere(0.06), Transform3D(I, Vector3(0, -3.4, 0.03))],
			[_cyl(0.035, 0.035, 1.5), Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0, 0, 0.06))],
			[_sphere(0.06), Transform3D(I, Vector3(-0.76, 0, 0.06))],
			[_sphere(0.06), Transform3D(I, Vector3(0.76, 0, 0.06))]], gold), one],
	])


static func _bm(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _cyl(bottom: float, top: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = bottom
	c.top_radius = top
	c.height = h
	c.radial_segments = 12
	c.rings = 1
	return c


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	return s


static func _prism(size: Vector3) -> PrismMesh:
	var p := PrismMesh.new()
	p.size = size
	return p


## The shelves inside a bookcase model, found from its flat faces: a floor
## facing up with a shelf board facing down a little above it.
## Returns [[floor y, clear height, x0, x1, z0, z1], ...] in model units.
static func _shelves(model: String) -> Array:
	if _shelf_cache.has(model):
		return _shelf_cache[model]
	var ups := {}
	var downs := {}
	for part in Models.parts(model):
		var xf: Transform3D = part[1]
		var f := (part[0] as Mesh).get_faces()
		for i in range(0, f.size(), 3):
			var a: Vector3 = xf * f[i]
			var b: Vector3 = xf * f[i + 1]
			var c: Vector3 = xf * f[i + 2]
			var n := (c - a).cross(b - a)    # Godot's front faces wind clockwise
			if n.length() < 1e-9:
				continue
			n = n.normalized()
			if absf(n.y) < 0.95:
				continue
			var key := snappedf(a.y, 0.005)
			var into: Dictionary = ups if n.y > 0.0 else downs
			var box: AABB = into.get(key, AABB(a, Vector3.ZERO))
			into[key] = box.expand(a).expand(b).expand(c)
	var out := []
	for y: float in ups:
		var above := INF
		for y2: float in downs:
			if y2 > y + 0.02 and y2 < above:
				above = y2
		if above - y > 0.1 and above - y < 0.35:
			var box: AABB = ups[y]
			out.append([y, above - y, box.position.x + 0.03, box.end.x - 0.03, box.position.z, box.end.z])
	_shelf_cache[model] = out
	return out


## Fills one shelf with books, bottles and jars. `xf` puts the shelf's back
## left corner (on its floor) at the origin, +X along it and +Z out to the front.
func _fill_shelf(xf: Transform3D, width: float, clear: float, depth: float) -> void:
	var rng := _fill_rng
	var x := rng.randf_range(0.0, 0.1)
	while x < width - 0.08:
		var roll := rng.randf()
		if roll < 0.6:
			x = _book_run(xf, x, width, clear, depth)
		elif roll < 0.75:
			var s := minf(0.65, 0.85 * clear / 0.53)
			var w := 0.36 * s
			for i in rng.randi_range(1, 3):
				if x + w > width:
					break
				_batch.add("gen/flask-%d" % (rng.randi() % FLASK_COLORS.size()), xf * Transform3D(
					Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x + w / 2.0, 0, depth * rng.randf_range(0.4, 0.6))))
				x += w + 0.03
			x += 0.04
		elif roll < 0.87:
			var s := minf(1.0, 0.8 * clear / 0.31)
			var w := 0.22 * s
			for i in rng.randi_range(1, 2):
				if x + w > width:
					break
				_batch.add("gen/jar", xf * Transform3D(Basis.from_scale(Vector3.ONE * s),
					Vector3(x + w / 2.0, 0, depth * rng.randf_range(0.4, 0.6))), "", JAR_COLORS[rng.randi() % JAR_COLORS.size()])
				x += w + 0.03
			x += 0.04
		else:
			x = _book_pile(xf, x, width, clear, depth)


## Books standing in a row, sometimes with one leaning on the end. Returns
## where the next thing can go.
func _book_run(xf: Transform3D, x: float, width: float, clear: float, depth: float) -> float:
	var rng := _fill_rng
	var tall := rng.randf_range(0.6, 0.85) * clear
	for i in rng.randi_range(3, 10):
		var t := rng.randf_range(0.04, 0.085)
		if x + t > width:
			return width
		var h := minf(tall * rng.randf_range(0.85, 1.12), 0.94 * clear)
		var d := minf(depth - 0.03, depth * rng.randf_range(0.7, 0.92))
		_book(xf, Vector3(x + t / 2.0, 0, depth - d / 2.0 - 0.02), Vector3(t, h, d), Basis.IDENTITY)
		x += t + 0.003
	if rng.randf() < 0.4:
		# Leaning on the last one: it tips over its bottom left edge.
		var a := rng.randf_range(0.25, 0.5)
		var t := rng.randf_range(0.045, 0.08)
		var h := minf(rng.randf_range(0.6, 0.85) * clear, (0.94 * clear - t * sin(a)) / cos(a))
		var pivot := x + h * sin(a)
		if pivot + t * cos(a) < width:
			var d := depth * rng.randf_range(0.7, 0.9)
			_book(xf, Vector3(pivot + t / 2.0 * cos(a), t / 2.0 * sin(a), depth - d / 2.0 - 0.02), Vector3(t, h, d), Basis(Vector3.BACK, a))
			x = pivot + t * cos(a)
	return x + rng.randf_range(0.03, 0.14)


## A few books lying in a pile. Returns where the next thing can go.
func _book_pile(xf: Transform3D, x: float, width: float, clear: float, depth: float) -> float:
	var rng := _fill_rng
	var length := rng.randf_range(0.24, minf(0.36, depth * 1.1))
	if x + length > width:
		return x + 0.1
	var y := 0.0
	for i in rng.randi_range(2, 4):
		var th := rng.randf_range(0.04, 0.07)
		if y + th > clear * 0.9:
			break
		var d := minf(depth - 0.03, rng.randf_range(0.6, 0.85) * depth)
		# Turned on its side: its height runs along -X, its thickness up.
		var b := Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)) * Basis(Vector3.BACK, PI / 2.0)
		_book(xf, Vector3(x + length, y + th / 2.0, depth - d / 2.0 - 0.02), Vector3(th, length, d), b)
		y += th
	return x + length + rng.randf_range(0.04, 0.12)


func _book(xf: Transform3D, pos: Vector3, size: Vector3, b: Basis) -> void:
	var col: Color = BOOK_COLORS[_fill_rng.randi() % BOOK_COLORS.size()]
	col = col.lerp(Color(0.9, 0.85, 0.7), _fill_rng.randf_range(0.0, 0.18)).darkened(_fill_rng.randf_range(0.0, 0.25))
	_batch.add("gen/book", xf * Transform3D(b * Basis.from_scale(size), pos), "", col)


## A plank shelf on the wall at (c, r) side `d`, with books and bottles on it.
func _wall_shelf(c: int, r: int, d: Vector2i) -> void:
	var b := Basis(Vector3.UP, atan2(-float(d.x), -float(d.y)))   # +Z away from the wall
	var wall := cell_pos(c, r) + Vector3(d.x, 0, d.y) * (CELL / 2.0) + Vector3(0, 2.3, 0)
	_batch.add("gen/wall-shelf", Transform3D(b, wall))
	_fill_shelf(Transform3D(b, wall + b * Vector3(-0.75, 0, 0.02)), 1.5, 0.5, 0.32)


## Oak beams and posts on the stone walls, and tapestries high up.
func _dress_walls() -> void:
	var posts := {}
	var m := 0
	for r in rows:
		for c in cols:
			var h := height(c, r)
			if is_wall(c, r) or h > 0.5 or _in_dark_room(c, r):
				continue
			var room := room_of(Vector2i(c, r))
			for d in NEIGHBORS_4:
				if not is_wall(c + d.x, r + d.y) or ram_slots.has(Vector2i(c, r) + d):
					continue
				var b := Basis(Vector3.UP, atan2(-float(d.x), -float(d.y)))   # +Z away from the wall
				var wall := Vector3(c * CELL + CELL / 2.0, 0, r * CELL + CELL / 2.0) + Vector3(d.x, 0, d.y) * (CELL / 2.0)
				if room in TIMBER_ROOMS and not is_slick(c + d.x, r + d.y):
					_batch.add("gen/oak", Transform3D(b * Basis.from_scale(Vector3(CELL + 0.02, 0.32, 0.12)),
						wall + b * Vector3(0, BEAM_Y + 0.16, 0.06)))
					# A post at every third corner along the walls.
					for side: float in [-1.0, 1.0]:
						var corner := wall + b * Vector3(side * CELL / 2.0, 0, 0)
						var key := Vector2i(roundi(corner.x), roundi(corner.z))
						if posts.has(key) or (key.x / 2 + key.y / 2) % 3 != 0:
							continue
						posts[key] = true
						_batch.add("gen/oak", Transform3D(b * Basis.from_scale(Vector3(0.22, TOP - h, 0.1)),
							corner + b * Vector3(-side * 0.11, (TOP + h) / 2.0, 0.05)))
				if room in TAPESTRY_ROOMS:
					m += 1
					if m % 5 == 2:
						_batch.add("gen/tapestry", Transform3D(b, wall + Vector3(0, TOP - 0.9, 0)), "",
							TAPESTRY_COLORS[(m / 5) % TAPESTRY_COLORS.size()])
