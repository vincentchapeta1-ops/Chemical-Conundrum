class_name Models
extends RefCounted
## Helpers for the Quaternius models in res://assets/quaternius/ (all CC0).

const DIR := "res://assets/quaternius/"

static var _scenes := {}
static var _parts := {}


static func exists(model: String) -> bool:
	return ResourceLoader.exists(DIR + model + ".gltf") or ResourceLoader.exists(DIR + model + ".glb")


static func scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		var p := DIR + model + ".gltf"
		if not ResourceLoader.exists(p):
			p = DIR + model + ".glb"
		_scenes[model] = load(p) if ResourceLoader.exists(p) else null
		if _scenes[model] == null:
			push_warning("Model not found: " + model)
	return _scenes[model]


static func instance(model: String) -> Node3D:
	var s := scene(model)
	if s == null:
		return Node3D.new()
	return s.instantiate()


## Every mesh in a model with its transform relative to the model root.
## Returns [[Mesh, Transform3D], ...]. Cached.
static func parts(model: String) -> Array:
	if _parts.has(model):
		return _parts[model]
	var out := []
	var inst := instance(model)
	_collect(inst, Transform3D.IDENTITY, out)
	inst.free()
	_parts[model] = out
	return out


static func _collect(node: Node, xf: Transform3D, out: Array) -> void:
	var t := xf
	if node is Node3D:
		t = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		out.append([(node as MeshInstance3D).mesh, t])
	for c in node.get_children():
		_collect(c, t, out)


static func aabb(model: String) -> AABB:
	var box := AABB()
	var first := true
	for p in parts(model):
		var b: AABB = p[1] * (p[0] as Mesh).get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Tints every mesh of an instanced model with a flat (optionally glassy) color.
static func tint(root: Node, color: Color, glass := false) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, 0.75 if glass else 1.0)
	if glass:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.1
		m.metallic_specular = 1.0
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 0.35
	_apply(root, m)


static func _apply(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = m
	for c in n.get_children():
		_apply(c, m)


static func find_first(root: Node, type: String) -> Node:
	if root.is_class(type):
		return root
	for c in root.get_children():
		var f := find_first(c, type)
		if f:
			return f
	return null


static func mat(color: Color, emission := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


static func mesh_node(mesh: Mesh, material: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	return mi


## Collects many copies of models, then draws each mesh with one MultiMesh.
class Batch:
	var _xforms := {}   # model -> Array[Transform3D]

	func add(model: String, xf: Transform3D) -> void:
		if not _xforms.has(model):
			_xforms[model] = []
		_xforms[model].append(xf)

	func build(parent: Node3D, shadows := true) -> void:
		for model in _xforms:
			var list: Array = _xforms[model]
			for part in Models.parts(model):
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = part[0]
				mm.instance_count = list.size()
				for i in list.size():
					mm.set_instance_transform(i, list[i] * part[1])
				var mmi := MultiMeshInstance3D.new()
				mmi.name = model
				mmi.multimesh = mm
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				parent.add_child(mmi)
