class_name Level
extends Node3D
## Builds the castle from LevelData using Quaternius Medieval Village MegaKit pieces.

const CELL := 2.0
const WALL_H := 3.12              # height of one wall module
const TOP := WALL_H * 2.0         # height of the castle walls
const WALL := "Wall_UnevenBrick_Straight"
const WALL_WINDOW := "Wall_UnevenBrick_Window_Thin_Round"

const DECOR := {
	"K": "Bookcase_2", "S": "Shelf_Small_Bottles", "T": "Table_Large", "C": "Chest_Wood",
	"R": "Barrel", "A": "Anvil", "W": "WeaponStand",
}

var terrain: Array[String] = LevelData.TERRAIN
var objects: Array[String] = LevelData.OBJECTS
var rows := 0
var cols := 0
var player_start := Vector3.ZERO
var _batch := Models.Batch.new()
var _body: StaticBody3D


func build() -> void:
	rows = terrain.size()
	cols = terrain[0].length()
	_body = StaticBody3D.new()
	_body.name = "Castle"
	add_child(_body)
	_build_collision()
	_build_floors()
	_build_walls()
	_build_caps()
	_build_decor()
	_batch.build(self)


# ------------------------------------------------------------------ queries

func is_wall(c: int, r: int) -> bool:
	if r < 0 or r >= rows or c < 0 or c >= cols:
		return true
	return terrain[r][c] == "#"


func height(c: int, r: int) -> float:
	if is_wall(c, r):
		return TOP
	match terrain[r][c]:
		"=": return WALL_H
		"_": return WALL_H / 2.0
	return 0.0


## World position of a cell's floor center.
func cell_pos(c: int, r: int) -> Vector3:
	return Vector3(c * CELL + CELL / 2.0, height(c, r), r * CELL + CELL / 2.0)


func cell_at(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / CELL)), int(floor(p.z / CELL)))


func room_at(p: Vector3) -> String:
	var c := cell_at(p)
	for room in LevelData.ROOMS:
		if (room[1] as Rect2i).has_point(c):
			return room[0]
	return ""


func object_cells(ch: String) -> Array:
	var out := []
	for r in rows:
		for c in cols:
			if objects[r][c] == ch:
				out.append(Vector2i(c, r))
	return out


## Direction (unit grid step) of the nearest wall next to a cell, or ZERO.
func wall_side(c: int, r: int) -> Vector2i:
	for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		if is_wall(c + d.x, r + d.y) or height(c + d.x, r + d.y) > height(c, r) + 0.1:
			return d
	return Vector2i.ZERO


# ------------------------------------------------------------------ building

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
			var top := h if h > 0.0 else 0.0
			var bottom := -1.0
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			var tall := (TOP + 4.0) if h >= TOP else top
			box.size = Vector3(length * CELL, tall - bottom, CELL)
			cs.shape = box
			cs.position = Vector3(start * CELL + length * CELL / 2.0, (tall + bottom) / 2.0, r * CELL + CELL / 2.0)
			_body.add_child(cs)


func _floor_model(c: int, r: int) -> String:
	for room in LevelData.ROOMS:
		if (room[1] as Rect2i).has_point(Vector2i(c, r)):
			return room[2]
	return "Floor_UnevenBrick"


func _build_floors() -> void:
	for r in rows:
		for c in cols:
			if not is_wall(c, r):
				_batch.add(_floor_model(c, r), Transform3D(Basis.IDENTITY, cell_pos(c, r)))


func _wall_xf(edge_center: Vector3, d: Vector2i, y: float, scale_y := 1.0) -> Transform3D:
	# Wall modules face +Z. Rotate so the face points back toward the open cell.
	var yaw := atan2(-float(d.x), -float(d.y))
	var b := Basis(Vector3.UP, yaw).scaled(Vector3(1, scale_y, 1))
	return Transform3D(b, Vector3(edge_center.x, y, edge_center.z))


func _build_walls() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	for r in rows:
		for c in cols:
			if is_wall(c, r):
				continue
			var h := height(c, r)
			var center := cell_pos(c, r)
			for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
				var nh := height(c + d.x, r + d.y)
				if nh <= h + 0.05:
					continue
				var edge := center + Vector3(d.x, 0, d.y) * (CELL / 2.0)
				var y := h
				while y < nh - 0.05:
					var seg: float = min(WALL_H, nh - y)
					var model := WALL
					if is_wall(c + d.x, r + d.y) and y >= WALL_H - 0.1 and rng.randf() < 0.18:
						model = WALL_WINDOW
					_batch.add(model, _wall_xf(edge, d, y, seg / WALL_H))
					y += seg


func _build_caps() -> void:
	# Dark stone tops on solid wall cells, so the castle looks solid from above.
	var cap := BoxMesh.new()
	cap.size = Vector3(CELL, 0.2, CELL)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cap
	var list := []
	for r in rows:
		for c in cols:
			if is_wall(c, r):
				list.append(Vector3(c * CELL + CELL / 2.0, TOP + 0.1, r * CELL + CELL / 2.0))
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, list[i]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Models.mat(Color(0.16, 0.15, 0.17))
	add_child(mmi)


func _build_decor() -> void:
	for r in rows:
		for c in cols:
			var ch := objects[r][c]
			if DECOR.has(ch):
				_place_decor(DECOR[ch], c, r)
			elif ch == "H":
				_chandelier(cell_pos(c, r) + Vector3(CELL / 2.0, TOP - 0.3, CELL / 2.0))
	# Torches along the walls: one on every third wall face at ground or upper level.
	var n := 0
	for r in rows:
		for c in cols:
			if is_wall(c, r):
				continue
			for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
				if not is_wall(c + d.x, r + d.y):
					continue
				n += 1
				if n % 5 != 0 or objects[r][c] != ".":
					continue
				var edge := cell_pos(c, r) + Vector3(d.x, 0, d.y) * (CELL / 2.0 - 0.1)
				_torch(edge + Vector3(0, 2.1, 0), d)


func _place_decor(model: String, c: int, r: int) -> void:
	var d := wall_side(c, r)
	var pos := cell_pos(c, r)
	var box := Models.aabb(model)
	var yaw := 0.0
	if d != Vector2i.ZERO:
		yaw = atan2(-float(d.x), -float(d.y))   # front (+Z) faces away from wall
		var depth := box.size.z
		pos += Vector3(d.x, 0, d.y) * (CELL / 2.0 - depth / 2.0 - 0.15)
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	_batch.add(model, xf * Transform3D(Basis.IDENTITY, -Vector3(box.get_center().x, 0, box.get_center().z)))
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	cs.shape = shape
	cs.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, box.size.y / 2.0, 0))
	_body.add_child(cs)


func _torch(pos: Vector3, d: Vector2i) -> void:
	var yaw := atan2(-float(d.x), -float(d.y))
	# Torch_Metal mounts on a wall with its bracket at -Z.
	_batch.add("Torch_Metal", Transform3D(Basis(Vector3.UP, yaw), pos))
	var flame := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.22
	flame.mesh = sm
	flame.material_override = Models.mat(Color(1.0, 0.6, 0.2), 4.0)
	flame.position = pos + Basis(Vector3.UP, yaw) * Vector3(0, 0.45, 0.3)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)


func _chandelier(pos: Vector3) -> void:
	_batch.add("Chandelier", Transform3D(Basis.IDENTITY, pos))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.55)
	light.light_energy = 2.0
	light.omni_range = 16.0
	light.position = pos + Vector3(0, -1.8, 0)
	add_child(light)
