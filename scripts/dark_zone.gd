class_name DarkZone
extends Node3D
## A place with no light at all (see LevelData.DARK). A flare potion lights it
## up for a few seconds wherever it bursts. A flare that bursts on (or right
## next to) a brazier sets that brazier alight for good, and it lights up its
## corner. Once every brazier burns, the darkness is gone.

signal brazier_lit(zone_name: String)
signal lit_up(zone_name: String)

const GLOW_NEAR := 4.0        # full brazier light within this distance...
const GLOW_FAR := 8.0         # ...fading to nothing here

var zone_name := ""
var rect: Rect2i
var lit := false
var level: Level
var braziers: Array[Brazier] = []
var _told := false


func setup(lv: Level, n: String, r: Rect2i) -> void:
	level = lv
	zone_name = n
	rect = r
	add_to_group("potion_target")
	for cell in level.object_cells("B"):
		if rect.has_point(cell):
			var b := Brazier.new()
			add_child(b)
			b.global_position = level.cell_pos(cell.x, cell.y) + _toward_walls(cell) * 0.62
			braziers.append(b)


## Braziers stand against the walls (in a corner if there is one), out of the way.
func _toward_walls(cell: Vector2i) -> Vector3:
	var sum := Vector2.ZERO
	var first := Vector2.ZERO
	for d: Vector2i in Level.NEIGHBORS_4:
		if level.is_wall(cell.x + d.x, cell.y + d.y):
			sum += Vector2(d)
			if first == Vector2.ZERO:
				first = Vector2(d)
	var v := sum.normalized() if sum.length() > 0.1 else first
	return Vector3(v.x, 0, v.y)


func contains(p: Vector3) -> bool:
	return rect.has_point(level.cell_at(p))


func lit_count() -> int:
	return braziers.filter(func(b): return b.lit).size()


func obstacle() -> String:
	return "dark"


## Flares only home in on a brazier you are looking right at.
func aim_cone() -> float:
	return 20.0


## ...and only from fairly close.
func aim_range() -> float:
	return 12.0


func aim_points(kind: String) -> Array:
	if lit or kind != "flare":
		return []
	var out := []
	for b in braziers:
		if not b.lit:
			out.append(b.global_position + Vector3(0, 1.1, 0))
	return out


func hit(point: Vector3, kind: String) -> bool:
	if lit:
		return false
	if _brazier_near(point) != null:
		return true
	# Any other potion thrown into the dark: explain why it doesn't help.
	return kind != "flare" and contains(point)


func _brazier_near(point: Vector3) -> Brazier:
	for b in braziers:
		if not b.lit and b.near(point):
			return b
	return null


func on_potion(k: String, point: Vector3) -> void:
	if k != "flare":
		GameState.toast.emit(GameState.WRONG["dark"].get(k, "Nothing happens."))
		return
	var b := _brazier_near(point)
	if b == null:
		return
	b.ignite()
	brazier_lit.emit(zone_name)
	var n := lit_count()
	if n == braziers.size():
		lit = true
		remove_from_group("potion_target")
		GameState.toast.emit("Every brazier is burning. The whole %s is lit!" % zone_name)
		lit_up.emit(zone_name)
	elif not _told:
		_told = true
		GameState.toast.emit("FLASH! The burning magnesium sets the brazier alight. Its light stays, but only around it. (%d of %d braziers lit)" % [n, braziers.size()])
	else:
		GameState.toast.emit("Another brazier is burning! (%d of %d)" % [n, braziers.size()])


## How much brazier light reaches a point: 0 (pitch dark) to 1. A brazier only
## counts if no wall is in the way.
func light_level(p: Vector3, exclude: Array[RID] = []) -> float:
	if lit:
		return 1.0
	var best := 0.0
	var space := get_world_3d().direct_space_state
	for b in braziers:
		if not b.lit:
			continue
		var from := b.global_position + Vector3(0, 1.6, 0)
		var d := from.distance_to(p)
		if d > GLOW_FAR:
			continue
		var q := PhysicsRayQueryParameters3D.create(from, p + Vector3(0, 1.0, 0))
		q.exclude = exclude
		if not space.intersect_ray(q).is_empty():
			continue
		best = maxf(best, clampf((GLOW_FAR - d) / (GLOW_FAR - GLOW_NEAR), 0.0, 1.0))
	return best
