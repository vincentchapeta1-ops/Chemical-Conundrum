class_name Apprentice
extends Node3D
## The apprentice's 3D look: Quaternius Universal Base Character + Modular Outfit
## + hair, all skinned to the Universal Animation Library skeleton.

const LOOKS := {
	"female": {
		"body": "Superhero_Female_FullBody",
		"outfit": ["Female_Peasant_Body", "Female_Peasant_Arms", "Female_Peasant_Legs", "Female_Peasant_Feet"],
		"hair": "Hair_Buns", "hair_color": Color(0.45, 0.27, 0.15),
	},
	"male": {
		"body": "Superhero_Male_FullBody",
		"outfit": ["Male_Peasant_Body", "Male_Peasant_Arms", "Male_Peasant_Legs", "Male_Peasant_Feet"],
		"hair": "Hair_SimpleParted", "hair_color": Color(0.22, 0.15, 0.1),
	},
}

## Animation names in UAL1_Standard.glb
const ANIMS := {
	"idle": "Idle", "walk": "Walk", "run": "Jog_Fwd",
	"jump": "Jump_Start", "fall": "Jump", "land": "Jump_Land",
	"interact": "Interact", "cast": "Spell_Simple_Shoot", "pickup": "PickUp_Table",
	"dance": "Dance",
}

var skeleton: Skeleton3D
var anim: AnimationPlayer
var _rig: Node3D
var _one_shot := ""


func build(look: String) -> void:
	var cfg: Dictionary = LOOKS.get(look, LOOKS["female"])
	_rig = Models.instance("UAL1_Standard")
	add_child(_rig)
	skeleton = Models.find_first(_rig, "Skeleton3D")
	anim = Models.find_first(_rig, "AnimationPlayer")
	# Hide the grey mannequin that ships with the animation library.
	for c in skeleton.get_children():
		if c is MeshInstance3D:
			c.queue_free()
	var collar := -INF
	for piece in cfg["outfit"]:
		var top := _wear(piece)
		if piece.ends_with("_Body"):
			collar = top
	# Only the head and neck of the base body are needed: the outfit already has
	# arms, hands and boots, and the rest of the base body would poke through.
	_wear(cfg["body"], collar - 0.06)
	_attach_to_bone(cfg["hair"], "Head", cfg["hair_color"])
	for n in ["idle", "walk", "run", "fall", "dance"]:
		var a := anim.get_animation(ANIMS[n])
		if a:
			a.loop_mode = Animation.LOOP_LINEAR
	anim.animation_finished.connect(func(_n): _one_shot = "")
	play("idle")


## Moves every skinned mesh of `model` onto our animated skeleton.
## With `keep_above`, only triangles higher than that (in rest pose) are kept.
## Returns the highest point of the model in rest pose.
func _wear(model: String, keep_above := -INF) -> float:
	if not Models.exists(model):
		return -INF
	var inst := Models.instance(model)
	var meshes: Array = []
	_find_meshes(inst, meshes)
	var top := -INF
	for mi: MeshInstance3D in meshes:
		top = maxf(top, mi.mesh.get_aabb().end.y)
		if keep_above > -INF and mi.mesh.get_aabb().position.y < keep_above:
			mi.mesh = _crop_mesh(mi.mesh, keep_above)
		mi.get_parent().remove_child(mi)
		mi.owner = null
		skeleton.add_child(mi)
		mi.transform = Transform3D.IDENTITY
		mi.skeleton = NodePath("..")
	inst.free()
	return top


## Copy of `mesh` with only the triangles whose vertices are all above `min_y`.
func _crop_mesh(mesh: Mesh, min_y: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if verts[idx[t]].y > min_y and verts[idx[t + 1]].y > min_y and verts[idx[t + 2]].y > min_y:
				kept.append(idx[t])
				kept.append(idx[t + 1])
				kept.append(idx[t + 2])
		if kept.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = kept
		for ch in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			arrays[ch] = null   # unused extra channels need their own format flags
		var flags: int = (mesh as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if mesh is ArrayMesh else 0
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
	return out


## Attaches a rigid (unskinned) model such as hair to a bone, keeping its rest placement.
func _attach_to_bone(model: String, bone_name: String, tint := Color.WHITE) -> void:
	if not Models.exists(model):
		return
	var bone := skeleton.find_bone(bone_name)
	if bone < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = bone_name
	skeleton.add_child(att)
	# Model-space placement of the bone at rest (skeleton may sit under rotated nodes).
	var skel_xf := Transform3D.IDENTITY
	var n: Node = skeleton
	while n and n != self:
		if n is Node3D:
			skel_xf = (n as Node3D).transform * skel_xf
		n = n.get_parent()
	var bone_rest := skel_xf * skeleton.get_bone_global_rest(bone)
	for p in Models.parts(model):
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.transform = bone_rest.affine_inverse() * p[1]
		if tint != Color.WHITE:
			for si in mi.mesh.get_surface_count():
				var m = mi.mesh.surface_get_material(si)
				if m is BaseMaterial3D:
					m = m.duplicate()
					m.albedo_color = tint   # multiplies the grey hair texture
					mi.set_surface_override_material(si, m)
		att.add_child(mi)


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
