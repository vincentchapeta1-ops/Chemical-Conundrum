class_name Apprentice
extends Node3D
## The apprentice's 3D look: KayKit's Mage (res://assets/kaykit/, CC0, by Kay
## Lousberg), animated with clips from KayKit's "Rig_Medium" animation packs,
## which share the Mage's skeleton.

const BODY := "kaykit/Mage"
const HEIGHT := 1.75          # metres, to the tip of the hat

## Animation pack -> the clips the game uses from it.
const PACKS := {
	"kaykit/Rig_Medium_General": ["Idle_A", "Interact", "PickUp", "Throw", "Hit_A"],
	"kaykit/Rig_Medium_MovementBasic": ["Walking_A", "Running_A", "Jump_Start", "Jump_Idle", "Jump_Land"],
	"kaykit/Rig_Medium_Simulation": ["Cheering"],
}
const LOOPING := ["Idle_A", "Walking_A", "Running_A", "Jump_Idle", "Cheering"]

## Game states -> [clip, speed, where to start in the clip (optional)]
const ANIMS := {
	"idle": ["Idle_A", 1.0], "walk": ["Walking_A", 1.0], "run": ["Running_A", 1.0],
	"jump": ["Jump_Start", 1.0], "fall": ["Jump_Idle", 1.0], "land": ["Jump_Land", 1.6],
	"hit": ["Hit_A", 1.0], "interact": ["Interact", 1.4], "pickup": ["PickUp", 1.4],
	"throw": ["Throw", 1.6, 0.2], "dance": ["Cheering", 1.0],   # (the throw skips the clip's slow start)
}

## The throw: the arm winds back, then whips forward. THROW_RELEASE seconds
## into the "Throw" clip it passes the shoulder, at the top of its swing and
## going fastest: that's when the bottle leaves the hand...
const THROW_RELEASE := 0.66
## ...from about here (metres from the Mage's feet; +Z is the way it faces,
## -X its right hand).
const HAND_AT_RELEASE := Vector3(-0.41, 0.92, 0.32)
const HAND_BONE := "handslot.r"   # KayKit's spot in the right hand for holding things

static var _library: AnimationLibrary

var skeleton: Skeleton3D
var anim: AnimationPlayer
var _rig: Node3D
var _one_shot := ""
var _state := ""
var _hand: BoneAttachment3D   # follows the right hand
var _held: Node3D             # what's in it


static func library() -> AnimationLibrary:
	if _library:
		return _library
	_library = AnimationLibrary.new()
	for pack: String in PACKS:
		var inst := Models.instance(pack)
		var ap: AnimationPlayer = Models.find_first(inst, "AnimationPlayer")
		if ap:
			for clip: String in PACKS[pack]:
				if not ap.has_animation(clip):
					push_warning("%s has no animation %s" % [pack, clip])
					continue
				var a: Animation = ap.get_animation(clip).duplicate()
				a.loop_mode = Animation.LOOP_LINEAR if clip in LOOPING else Animation.LOOP_NONE
				_library.add_animation(clip, a)
		inst.free()
	return _library


func build() -> void:
	_rig = Models.instance(BODY)
	add_child(_rig)
	skeleton = Models.find_first(_rig, "Skeleton3D")
	var h := Models.aabb(BODY).size.y
	_rig.scale = Vector3.ONE * (HEIGHT / maxf(h, 0.01))
	anim = AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	_rig.add_child(anim)
	anim.root_node = NodePath("..")   # tracks are "Rig_Medium/Skeleton3D:<bone>"
	anim.add_animation_library("", library())
	anim.animation_finished.connect(func(_n): _one_shot = "")
	play("idle")


## Plays a state animation (ignored while a one-shot is playing).
func play(state: String, blend := 0.2) -> void:
	if busy() or not ANIMS.has(state):
		return
	if state == _state and anim.is_playing():
		return
	var clip: String = ANIMS[state][0]
	_state = state
	if anim.has_animation(clip):
		anim.play(clip, blend, ANIMS[state][1])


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
	if ANIMS[state].size() > 2:
		anim.seek(ANIMS[state][2])


## Seconds from starting the throw until the bottle leaves the hand.
static func release_delay() -> float:
	var a: Array = ANIMS["throw"]
	return (THROW_RELEASE - float(a[2])) / float(a[1])


## Puts something in the right hand (at `size` times its own size).
func hold(item: Node3D, size := 1.0) -> void:
	let_go()
	if _hand == null:
		_hand = BoneAttachment3D.new()
		_hand.bone_name = HAND_BONE
		skeleton.add_child(_hand)
	_held = item
	_hand.add_child(item)
	# The rig is scaled to the Mage's height; keep the item its own size.
	item.scale = Vector3.ONE * size / skeleton.global_basis.get_scale().x


## Takes whatever is in the hand away; returns where it was.
func let_go() -> Vector3:
	if not is_instance_valid(_held):
		_held = null
		return to_global(HAND_AT_RELEASE)
	var at := _held.global_position
	_held.queue_free()
	_held = null
	return at


func busy() -> bool:
	return _one_shot != "" and anim.is_playing() and anim.current_animation == _one_shot
