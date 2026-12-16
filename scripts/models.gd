class_name Models
extends RefCounted
## Helpers for the 3D models: Kenney's kits in res://assets/kenney/ (CC0,
## www.kenney.nl) and KayKit's Mage in res://assets/kaykit/ (CC0, Kay Lousberg).
## A model is named "<kit>/<file>", for example "retro/wall" or "furniture/table".

const KITS := {
	"town": "res://assets/kenney/GLB format/",         # Fantasy Town Kit 2.0
	"retro": "res://assets/kenney/GLB format Retro/",  # Retro Fantasy Kit
	"furniture": "res://assets/kenney/GLTF format/",   # Furniture Kit
	"kaykit": "res://assets/kaykit/",                  # KayKit Mage + its animation packs
}

static var _scenes := {}
static var _parts := {}
static var _near_faded := {}   # "mesh id|fade" -> its copy that dissolves close to the camera
static var _furniture_mats := {}


static func path(model: String) -> String:
	var i := model.find("/")
	return KITS.get(model.left(i), "res://") + model.substr(i + 1) + ".glb"


static func exists(model: String) -> bool:
	return _parts.has(model) or ResourceLoader.exists(path(model))


## Adds a model built in code ("gen/..."), so Batch can draw many copies of it.
## `list` is [[Mesh, Transform3D], ...] like parts() returns.
static func register(model: String, list: Array) -> void:
	_parts[model] = list


static func registered(model: String) -> bool:
	return _parts.has(model)


## Joins simple meshes into one, so they cost one draw call.
## `list` is [[PrimitiveMesh, Transform3D], ...].
static func merged(list: Array, material: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for item in list:
		st.append_from(item[0], 0, item[1])
	st.set_material(material)
	return st.commit()


static func scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		var p := path(model)
		_scenes[model] = load(p) if ResourceLoader.exists(p) else null
		if _scenes[model] == null:
			push_warning("Model not found: " + model)
		else:
			var inst: Node = (_scenes[model] as PackedScene).instantiate()
			_use_lighting(inst)
			if model.begins_with("furniture/"):
				_restyle_furniture(inst)
			inst.free()
	return _scenes[model]


## Kenney's GLB files ask for unlit (flat) materials. Switch them to normal
## lighting so lamps, shadows and the dark rooms work on them. The materials are
## shared, so this fixes every copy of the model.
static func _use_lighting(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mesh := (n as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i) as BaseMaterial3D
			if m and m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
				m.roughness = 0.9
				m.metallic_specular = 0.2
	for c in n.get_children():
		_use_lighting(c)


## The Furniture Kit has no textures, only pale flat colors (its parts are
## named "wood", "carpet", "metal"...). Give each kind of part a look that
## matches the castle: the Retro kit's plank texture for wood, deep red cloth,
## linen sheets, dark iron.
static func _restyle_furniture(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mesh := (n as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var old := mesh.surface_get_material(i)
			var m := _furniture_mat(old.resource_name if old else "")
			if m:
				mesh.surface_set_material(i, m)
	for c in n.get_children():
		_restyle_furniture(c)


static func _furniture_mat(part: String) -> Material:
	if _furniture_mats.has(part):
		return _furniture_mats[part]
	var m: StandardMaterial3D = null
	match part:
		"wood", "woodDark":
			# Triplanar: the kit's models have no texture coordinates to use.
			m = textured("planks", Color(1.0, 0.9, 0.8) if part == "wood" else Color(0.72, 0.6, 0.5))
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 1.6
		"carpet":
			m = mat(Color(0.45, 0.1, 0.13))
			m.roughness = 1.0
		"carpetWhite":
			m = mat(Color(0.86, 0.82, 0.72))
			m.roughness = 1.0
		"metal":
			m = mat(Color(0.32, 0.31, 0.34))
			m.metallic = 0.6
			m.roughness = 0.5
		"plant":
			m = mat(Color(0.3, 0.6, 0.34))
	_furniture_mats[part] = m
	return m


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


## A copy of `mesh` that dissolves, in a fine dither pattern, close to the
## camera: gone nearer than `fade.x` metres, solid beyond `fade.y`. The camera
## doesn't bump into furniture (that flung it about), so it can end up inside
## a bookcase or just over the roof of a market stall; this way they don't
## fill the screen. Only for a few models: a material that can dissolve is
## slower to draw on an iPad.
static func near_faded(mesh: Mesh, fade: Vector2) -> Mesh:
	var key := "%d|%s" % [mesh.get_instance_id(), fade]
	if _near_faded.has(key):
		return _near_faded[key]
	var out := mesh
	if mesh is ArrayMesh:
		out = mesh.duplicate()
		for i in out.get_surface_count():
			var m := out.surface_get_material(i) as BaseMaterial3D
			if m:
				m = m.duplicate()
				m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				m.distance_fade_min_distance = fade.x
				m.distance_fade_max_distance = fade.y
				(out as ArrayMesh).surface_set_material(i, m)
	_near_faded[key] = out
	return out


static func aabb(model: String) -> AABB:
	var box := AABB()
	var first := true
	for p in parts(model):
		var b: AABB = p[1] * (p[0] as Mesh).get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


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


## A material that uses one of the Retro kit's pixel textures (cobblestone, planks...).
static func textured(texture: String, tint := Color.WHITE, uv_scale := Vector3.ONE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(KITS["retro"] + "Textures/" + texture + ".png")
	m.albedo_color = tint
	m.uv1_scale = uv_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.95
	return m


## A material with one of the generated textures (res://assets/textures/,
## made by tools/make_textures.py), laid over the world rather than each
## model's own UVs, so it runs on seamlessly from one block to the next.
## `scale` = tiles per metre.
static func world_textured(texture: String, scale: float, roughness := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/%s.png" % texture)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = roughness
	return m


static func mesh_node(mesh: Mesh, material: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	return mi


static func box(size: Vector3, material: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh_node(b, material, pos)


static func cylinder(radius: float, height: float, material: Material, pos := Vector3.ZERO, top := -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = radius
	c.top_radius = radius if top < 0.0 else top
	c.height = height
	c.radial_segments = 16
	c.rings = 1
	return mesh_node(c, material, pos)


## A particle system for flames, sparks, dust and steam. Particles never cast
## shadows: the moon's shadow pass would draw every one of them again.
static func particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## A small, cheap sphere for particles. Every particle draws the whole mesh,
## and Godot's default sphere (4,224 triangles) times a hundred flames came to
## millions of triangles a frame, far too many for an iPad.
static func dot(radius: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 8
	s.rings = 4
	return s


## A ring (Godot's default torus has 4,096 triangles; this has 384).
static func ring(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 24
	t.ring_segments = 8
	return t


static func sphere(radius: float, material: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 16
	s.rings = 8
	return mesh_node(s, material, pos)


## A little glass potion bottle with a cork, built from simple shapes.
static func flask(color: Color, glow := 1.2) -> Node3D:
	var root := Node3D.new()
	var glass := mat(color, glow, 0.85)
	glass.roughness = 0.15
	root.add_child(sphere(0.17, glass, Vector3(0, 0.17, 0)))
	root.add_child(cylinder(0.06, 0.16, glass, Vector3(0, 0.38, 0)))
	root.add_child(cylinder(0.065, 0.07, mat(Color(0.55, 0.38, 0.22)), Vector3(0, 0.49, 0)))
	return root


## Collects many copies of models, then draws each mesh with MultiMeshes,
## one per chunk of the castle so lights only have to reach nearby pieces.
## A "look" (e.g. "dark") draws the same model with a different material.
## A color tints each copy, on materials that use vertex colors as albedo.
class Batch:
	const CHUNK := 16.0   # metres
	var _xforms := {}     # "model|look|chunk" -> [model, look, Array[Transform3D], Array[Color]]
	var looks := {}       # look -> Material
	## The models that cast the moon's shadow (all of them if empty). Each
	## caster is drawn again for every shadow split, so only the big pieces
	## whose shadows you'd notice should be on this list.
	var casters := {}
	## Tall models the camera can pass through or right over: model -> the
	## distances from the camera (metres) between which they dissolve (see
	## Models.near_faded).
	var fade_near := {}

	func add(model: String, xf: Transform3D, look := "", color := Color.WHITE) -> void:
		var ck := Vector2i(floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK))
		var key := "%s|%s|%d,%d" % [model, look, ck.x, ck.y]
		if not _xforms.has(key):
			_xforms[key] = [model, look, [], []]
		_xforms[key][2].append(xf)
		_xforms[key][3].append(color)

	func build(parent: Node3D, shadows := true) -> void:
		for key in _xforms:
			var model: String = _xforms[key][0]
			var look: String = _xforms[key][1]
			var list: Array = _xforms[key][2]
			var colors: Array = _xforms[key][3]
			var tinted := colors.any(func(c): return c != Color.WHITE)
			for part in Models.parts(model):
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = tinted
				mm.mesh = Models.near_faded(part[0], fade_near[model]) if fade_near.has(model) else part[0]
				mm.instance_count = list.size()
				for i in list.size():
					mm.set_instance_transform(i, list[i] * part[1])
					if tinted:
						mm.set_instance_color(i, colors[i])
				var mmi := MultiMeshInstance3D.new()
				mmi.name = model.get_file()
				mmi.multimesh = mm
				if looks.has(look):
					mmi.material_override = looks[look]
				var cast := shadows and (casters.is_empty() or casters.has(model))
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				parent.add_child(mmi)
