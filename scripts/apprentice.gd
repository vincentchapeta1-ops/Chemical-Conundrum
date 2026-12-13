class_name Apprentice
extends Node3D
## The apprentice's 3D look: a Kenney "Protagonists" body wearing an apprentice
## skin (res://assets/characters/, made from Kenney's CC0 skins by tools/make_skins.py),
## animated with the clips from the "Anime" folder.

const LOOKS := {
	"female": {"body": "chara/character-feminine", "skin": "apprentice-ada", "height": 1.62},
	"male": {"body": "chara/character-medium", "skin": "apprentice-rafa", "height": 1.7},
}

## Clip files in the animation folder. Each holds one named animation.
const CLIPS := ["idle", "walk", "run", "jump", "attack", "punch", "shoot", "crouch", "kick", "death"]
const LOOPING := ["idle", "walk", "run"]

## Game states -> [clip, speed]
const ANIMS := {
	"idle": ["idle", 1.0], "walk": ["walk", 1.0], "run": ["run", 1.0],
	"jump": ["jump", 1.0], "fall": ["jump", 0.0], "land": ["crouch", 2.0],
	"interact": ["punch", 1.3], "pickup": ["crouch", 1.2], "throw": ["attack", 1.6],
	"dance": ["jump", 0.8],
}

static var _library: AnimationLibrary

var skeleton: Skeleton3D
var anim: AnimationPlayer
var _rig: Node3D
var _one_shot := ""
var _state := ""


static func library() -> AnimationLibrary:
	if _library:
		return _library
	_library = AnimationLibrary.new()
	for clip in CLIPS:
		var inst := Models.instance("anim/" + clip)
		var ap: AnimationPlayer = Models.find_first(inst, "AnimationPlayer")
		if ap:
			for n in ap.get_animation_list():
				if n.begins_with("0_") or n == "RESET":
					continue   # the T-pose that comes with every file
				var a: Animation = ap.get_animation(n).duplicate()
				a.loop_mode = Animation.LOOP_LINEAR if clip in LOOPING else Animation.LOOP_NONE
				_library.add_animation(clip, a)
				break
		inst.free()
	return _library


func build(look: String) -> void:
	var cfg: Dictionary = LOOKS.get(look, LOOKS["female"])
	_rig = Models.instance(cfg["body"])
	add_child(_rig)
	skeleton = Models.find_first(_rig, "Skeleton3D")
	var mi: MeshInstance3D = Models.find_first(_rig, "MeshInstance3D")
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/characters/%s.png" % cfg["skin"])
	m.roughness = 0.85
	mi.material_override = m
	var h := Models.aabb(cfg["body"]).size.y
	_rig.scale = Vector3.ONE * (float(cfg["height"]) / maxf(h, 0.01))
	anim = AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	_rig.add_child(anim)
	anim.root_node = NodePath("..")   # tracks are "Root/Skeleton3D:<bone>"
	anim.add_animation_library("", library())
	anim.animation_finished.connect(func(_n): _one_shot = "")
	play("idle")


## Plays a state animation (ignored while a one-shot is playing).
func play(state: String, blend := 0.2) -> void:
	if busy() or not ANIMS.has(state):
		return
	if state == _state and (anim.is_playing() or ANIMS[state][1] == 0.0):
		return
	var clip: String = ANIMS[state][0]
	var speed: float = ANIMS[state][1]
	_state = state
	if not anim.has_animation(clip):
		return
	if speed == 0.0:
		# A held pose: the middle of the jump is our "falling" pose.
		anim.play(clip, blend, 1.0)
		anim.seek(anim.current_animation_length * 0.55, true)
		anim.pause()
	else:
		anim.play(clip, blend, speed)


## Plays an animation once (e.g. throwing); state animations resume afterwards.
func play_once(state: String, speed_mul := 1.0) -> void:
	if not ANIMS.has(state):
		return
	var clip: String = ANIMS[state][0]
	if not anim.has_animation(clip):
		return
	_one_shot = clip
	_state = ""
	anim.play(clip, 0.1, float(ANIMS[state][1]) * speed_mul)


func busy() -> bool:
	return _one_shot != "" and anim.is_playing() and anim.current_animation == _one_shot
