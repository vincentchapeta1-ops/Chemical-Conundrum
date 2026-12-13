class_name Apprentice
extends Node3D
## The apprentice's 3D look: Quaternius Universal Base Character + Modular Outfit
## + hair, all skinned to the Universal Animation Library skeleton.

const LOOKS := {
	"female": {   # hooded ranger
		"body": "Superhero_Female_FullBody",
		"outfit": ["Female_Ranger_Body", "Female_Ranger_Body_Belts", "Female_Ranger_Arms", "Female_Ranger_Arms_Bracer",
			"Female_Ranger_Legs", "Female_Ranger_Feet_Boots", "Female_Ranger_Head_Hood", "Female_Ranger_Acc_Pauldrons"],
		"hair": [], "hair_color": Color(0.42, 0.25, 0.13),
	},
	"male": {     # peasant with parted hair
		"body": "Superhero_Male_FullBody",
		"outfit": ["Male_Peasant_Body", "Male_Peasant_Arms", "Male_Peasant_Legs", "Male_Peasant_Feet"],
		"hair": "Hair_SimpleParted", "hair_color": Color(0.16, 0.12, 0.1),
	},
}

## Animation names in UAL1_Standard.glb
const ANIMS := {
	"idle": "Idle", "walk": "Walk", "run": "Jog_Fwd",
	"jump": "Jump_Start", "fall": "Jump", "land": "Jump_Land",
	"interact": "Interact", "cast": "Spell_Simple_Shoot", "pickup": "PickUp_Table",
	"dance": "Dance",
}

const HAIR_PUFF := 1.05

var skeleton: Skeleton3D
var anim: AnimationPlayer
var _rig: Node3D
var _one_shot := ""


func build(look: String) -> void:
	build_from(LOOKS.get(look, LOOKS.values()[0]))


## cfg: {"body": model, "outfit": [models], "hair": model or [models], "hair_color": Color}
func build_from(cfg: Dictionary) -> void:
	_rig = Models.instance("UAL1_Standard")
	add_child(_rig)
	skeleton = Models.find_first(_rig, "Skeleton3D")
	anim = Models.find_first(_rig, "AnimationPlayer")
	# Hide the grey mannequin that ships with the animation library.
	for c in skeleton.get_children():
		if c is MeshInstance3D:
			c.queue_free()
	# Put on the outfit and remember where the cloth is.
	var cloth := ClothGrid.new()
	for piece in cfg["outfit"]:
		for mi in _wear(piece):
			cloth.add_mesh(mi, skeleton)
	# Base body: drop the skin that sits under cloth so it can't poke through.
	var head_bind := Transform3D.IDENTITY
	for mi in _wear(cfg["body"]):
		mi.mesh = cloth.hide_covered(mi, skeleton)
		var names := _bind_names(mi.skin)
		var hi := names.find("Head")
		if hi >= 0:
			head_bind = mi.skin.get_bind_pose(hi)
	var color: Color = cfg.get("hair_color", Color.WHITE)
	_tint_meshes("Eyebrows", color)
	var hairs = cfg.get("hair", [])
	if hairs is String:
		hairs = [hairs]
	for h in hairs:
		_attach_to_bone(h, "Head", head_bind, color)
	for n in ["idle", "walk", "run", "fall", "dance"]:
		var a := anim.get_animation(ANIMS[n])
		if a:
			a.loop_mode = Animation.LOOP_LINEAR
	anim.animation_finished.connect(func(_n): _one_shot = "")
	play("idle")


## Moves every skinned mesh of `model` onto our animated skeleton and returns them.
func _wear(model: String) -> Array:
	var meshes: Array = []
	if not Models.exists(model):
		return meshes
	var inst := Models.instance(model)
	_find_meshes(inst, meshes)
	for mi: MeshInstance3D in meshes:
		mi.get_parent().remove_child(mi)
		mi.owner = null
		skeleton.add_child(mi)
		mi.transform = Transform3D.IDENTITY
		mi.skeleton = NodePath("..")
	inst.free()
	return meshes


func _bind_names(skin: Skin) -> PackedStringArray:
	var names := PackedStringArray()
	for i in skin.get_bind_count():
		var n := String(skin.get_bind_name(i))
		if n == "":
			n = skeleton.get_bone_name(skin.get_bind_bone(i))
		names.append(n)
	return names


## Tints meshes whose name contains `name_part` (e.g. eyebrows to match the hair).
func _tint_meshes(name_part: String, color: Color) -> void:
	for mi in skeleton.get_children():
		if mi is MeshInstance3D and name_part in mi.name:
			for si in mi.mesh.get_surface_count():
				var m = mi.mesh.surface_get_material(si)
				if m is BaseMaterial3D:
					m = m.duplicate()
					m.albedo_color = color
					mi.set_surface_override_material(si, m)


## Hair is not skinned: it follows the head bone. `bind` is the body's
## mesh-to-bone transform for that bone, so the hair sits where the body's head is.
func _attach_to_bone(model: String, bone_name: String, bind: Transform3D, tint := Color.WHITE) -> void:
	if not Models.exists(model) or skeleton.find_bone(bone_name) < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = bone_name
	skeleton.add_child(att)
	# Puff the hair up a little around its centre so the scalp can't show through.
	var parts := Models.parts(model)
	var box := AABB()
	for i in parts.size():
		var pb: AABB = parts[i][1] * (parts[i][0] as Mesh).get_aabb()
		box = pb if i == 0 else box.merge(pb)
	var c := box.get_center()
	var puff := Transform3D(Basis.from_scale(Vector3.ONE * HAIR_PUFF), c - c * HAIR_PUFF)
	for p in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.transform = bind * puff * p[1]
		if tint != Color.WHITE:
			for si in mi.mesh.get_surface_count():
				var m = mi.mesh.surface_get_material(si)
				if m is BaseMaterial3D:
					m = m.duplicate()
					m.albedo_color = tint   # multiplies the grey hair texture
					mi.set_surface_override_material(si, m)
		att.add_child(mi)


## Spatial index of outfit triangles used to find skin hidden under cloth.
## Outfits and body have different bind poses, so everything is compared
## where it is actually drawn: skinned onto the skeleton's rest pose.
class ClothGrid:
	const CELL := 0.05
	const OUT := 0.10    # look this far outward from the skin for cloth
	const IN := 0.07     # ...and this far inward (bulky skin that pokes out)
	const FACING := 0.3  # the cloth must face roughly the same way as the skin
	const GAP := 0.02    # cloth on both sides closer than this closes a gap
	var cells := {}
	var tris := PackedVector3Array()
	var tri_n := PackedVector3Array()
	var bones_worn := {}   # bone name -> number of outfit vertices that mainly follow it

	func _key(p: Vector3) -> Vector3i:
		return Vector3i(floori(p.x / CELL), floori(p.y / CELL), floori(p.z / CELL))

	## Rest-pose positions and normals of surface `s` of a skinned mesh instance.
	static func posed(mi: MeshInstance3D, skel: Skeleton3D, arrays: Array) -> Array:
		var skin := mi.skin
		var xfs: Array[Transform3D] = []
		var names := PackedStringArray()
		for i in skin.get_bind_count():
			var b := skin.get_bind_bone(i)
			var bn := String(skin.get_bind_name(i))
			if bn != "":
				b = skel.find_bone(bn)
			names.append(skel.get_bone_name(b) if b >= 0 else "")
			xfs.append(skel.get_bone_global_rest(b) * skin.get_bind_pose(i) if b >= 0 else Transform3D.IDENTITY)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var bones = arrays[Mesh.ARRAY_BONES]
		var weights = arrays[Mesh.ARRAY_WEIGHTS]
		var pv := PackedVector3Array()
		var pn := PackedVector3Array()
		var main := PackedStringArray()
		pv.resize(verts.size())
		pn.resize(verts.size())
		main.resize(verts.size())
		var per: int = bones.size() / maxi(verts.size(), 1) if bones != null else 0
		for v in verts.size():
			var p := Vector3.ZERO
			var basis := Basis()
			var best := -1.0
			for k in per:
				var w: float = weights[v * per + k]
				if w <= 0.0:
					continue
				var bi: int = bones[v * per + k]
				var xf: Transform3D = xfs[bi]
				p += (xf * verts[v]) * w
				if w > best:
					best = w
					basis = xf.basis
					main[v] = names[bi] if bi < names.size() else ""
			pv[v] = p if best > 0.0 else verts[v]
			if v < normals.size():
				pn[v] = (basis * normals[v]).normalized()
		return [pv, pn, main]

	func add_mesh(mi: MeshInstance3D, skel: Skeleton3D) -> void:
		var mesh := mi.mesh
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var idx = arrays[Mesh.ARRAY_INDEX]
			if idx == null or idx.is_empty():
				continue
			var pr := posed(mi, skel, arrays)
			var verts: PackedVector3Array = pr[0]
			var normals: PackedVector3Array = pr[1]
			for bone in pr[2]:
				bones_worn[bone] = bones_worn.get(bone, 0) + 1
			for t in range(0, idx.size(), 3):
				var a := verts[idx[t]]
				var b := verts[idx[t + 1]]
				var c := verts[idx[t + 2]]
				var id := tris.size() / 3
				tris.append_array([a, b, c])
				tri_n.append((normals[idx[t]] + normals[idx[t + 1]] + normals[idx[t + 2]]).normalized())
				var lo := _key(a.min(b).min(c))
				var hi := _key(a.max(b).max(c))
				for x in range(lo.x, hi.x + 1):
					for y in range(lo.y, hi.y + 1):
						for z in range(lo.z, hi.z + 1):
							var k := Vector3i(x, y, z)
							if not cells.has(k):
								cells[k] = []   # (a PackedArray here would be copied, not appended to)
							cells[k].append(id)

	## Skin is covered if cloth lies over it, or on both sides of it (a small gap
	## between two pieces), but not if cloth is only on one side (a neckline or cuff).
	func covered(p: Vector3, n: Vector3) -> bool:
		if _hit(p, n):
			return true
		var t1 := n.cross(Vector3.UP)
		if t1.length() < 0.1:
			t1 = n.cross(Vector3.RIGHT)
		t1 = t1.normalized() * GAP
		var t2 := n.cross(t1)
		return (_hit(p + t2, n) and _hit(p - t2, n)) or (_hit(p + t1, n) and _hit(p - t1, n))

	## Bones whose body skin is always hidden: feet inside shoes, hands inside full gloves.
	## (The base body's hands and feet are bigger than the gloves and shoes.)
	func hidden_bones() -> Dictionary:
		var out := {}
		for side in ["l", "r"]:
			if bones_worn.get("ball_" + side, 0) > 8:
				out["foot_" + side] = true
				out["ball_" + side] = true
			if bones_worn.get("index_03_" + side, 0) > 8:
				out["hand_" + side] = true
				for finger in ["index", "middle", "pinky", "ring", "thumb"]:
					for i in range(1, 5):
						out["%s_0%d_%s" % [finger, i, side]] = true
		return out

	func _hit(p: Vector3, n: Vector3) -> bool:
		var a := p - n * IN
		var b := p + n * OUT
		var lo := _key(a.min(b))
		var hi := _key(a.max(b))
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					var list = cells.get(Vector3i(x, y, z))
					if list == null:
						continue
					for id in list:
						if tri_n[id].dot(n) > FACING and Geometry3D.segment_intersects_triangle(a, b, tris[id * 3], tris[id * 3 + 1], tris[id * 3 + 2]) != null:
							return true
		return false

	## Copy of the instance's mesh without the triangles that are completely under cloth.
	func hide_covered(mi: MeshInstance3D, skel: Skeleton3D) -> Mesh:
		var mesh := mi.mesh
		if tris.is_empty():
			return mesh
		var always := hidden_bones()
		var out := ArrayMesh.new()
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var idx = arrays[Mesh.ARRAY_INDEX]
			if idx == null or idx.is_empty():
				continue
			var pr := posed(mi, skel, arrays)
			var verts: PackedVector3Array = pr[0]
			var normals: PackedVector3Array = pr[1]
			var main: PackedStringArray = pr[2]
			var hidden := PackedByteArray()
			hidden.resize(verts.size())
			for v in verts.size():
				hidden[v] = 1 if always.has(main[v]) or covered(verts[v], normals[v]) else 0
			var kept := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				if not (hidden[idx[t]] and hidden[idx[t + 1]] and hidden[idx[t + 2]]):
					kept.append_array([idx[t], idx[t + 1], idx[t + 2]])
			if kept.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = kept
			for ch in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
				arrays[ch] = null   # unused extra channels need their own format flags
			var flags: int = (mesh as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if mesh is ArrayMesh else 0
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
			out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
		return out


func _find_meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).skin != null:
		out.append(n)
	for c in n.get_children():
		_find_meshes(c, out)


## Plays a looping state animation (ignored while a one-shot is playing).
func play(state: String, blend := 0.2) -> void:
	if _one_shot != "" and anim.is_playing() and anim.current_animation == _one_shot:
		return
	var n: String = ANIMS.get(state, "")
	if n != "" and anim.current_animation != n and anim.has_animation(n):
		anim.play(n, blend)


## Plays an animation once (e.g. interact); state animations resume afterwards.
func play_once(state: String, speed := 1.0) -> void:
	var n: String = ANIMS.get(state, "")
	if n == "" or not anim.has_animation(n):
		return
	_one_shot = n
	anim.play(n, 0.15, speed)


func busy() -> bool:
	return _one_shot != "" and anim.is_playing() and anim.current_animation == _one_shot
