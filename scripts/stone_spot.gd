class_name StoneSpot
extends Node3D
## A chalk-marked spot below a high ledge (LevelData "k"): a hint for where a
## chalk block would help, and a place thrown chalk potions aim for.

signal build_requested(spot: StoneSpot)

var cell := Vector2i.ZERO
var _ring: MeshInstance3D
var _t := 0.0


func setup(c: Vector2i) -> void:
	cell = c
	add_to_group("potion_target")
	var chalk := Models.mat(Color(0.95, 0.95, 0.88), 0.6, 0.7)
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.7
	tm.outer_radius = 0.8
	_ring.mesh = tm
	_ring.material_override = chalk
	_ring.position.y = 0.03
	_ring.scale = Vector3(1, 0.2, 1)
	add_child(_ring)
	for a in [PI / 4.0, -PI / 4.0]:
		var stroke := Models.box(Vector3(1.0, 0.02, 0.1), chalk, Vector3(0, 0.03, 0))
		stroke.rotation.y = a
		add_child(stroke)


func _process(delta: float) -> void:
	_t += delta
	_ring.transparency = 0.3 + 0.3 * sin(_t * 3.0)


func obstacle() -> String:
	return "floor"


func aim_points(kind: String) -> Array:
	return [global_position + Vector3(0, 0.05, 0)] if kind == "stone" else []


func hit(point: Vector3, kind: String) -> bool:
	return kind == "stone" and Vector2(point.x - global_position.x, point.z - global_position.z).length() < 1.6 \
		and point.y < global_position.y + 4.5


func on_potion(_k: String, _point: Vector3) -> void:
	build_requested.emit(self)
