class_name Player
extends CharacterBody3D
## Third-person apprentice controller. Movement is relative to the camera.

signal respawned

const WALK_SPEED := 5.5
const GRAVITY := 25.0
const JUMP_VELOCITY := 9.5        # apex ≈ 1.8 m (one jump); two jumps ≈ 3.6 m
const COYOTE_TIME := 0.12
const CAM_DISTANCE := 5.5
const CAM_HEIGHT := 1.45         # camera pivot above the feet (low enough for the upstairs rooms)
const CAM_MIN_PITCH := -60.0
const CAM_MAX_PITCH := 10.0

var look: Apprentice
var cam_pivot: Node3D
var spring: SpringArm3D
var camera: Camera3D
var yaw := 0.0
var pitch := -18.0
var air_jumps_left := 0
var coyote := 0.0
var interactables: Array = []
var touch_move := Vector2.ZERO     # set by on-screen joystick
var _fizz: CPUParticles3D
var _was_on_floor := true
var _frozen := 0.0


func _ready() -> void:
	add_to_group("player")
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	shape.shape = cap
	shape.position.y = 0.875
	add_child(shape)
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50)

	look = Apprentice.new()
	look.name = "Look"
	add_child(look)
	look.build(GameState.character)

	# Camera rig: pivot (yaw/pitch) -> spring arm -> camera
	cam_pivot = Node3D.new()
	cam_pivot.top_level = true
	add_child(cam_pivot)
	spring = SpringArm3D.new()
	spring.spring_length = CAM_DISTANCE
	spring.margin = 0.3
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	spring.shape = probe
	spring.add_excluded_object(get_rid())
	cam_pivot.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 65
	camera.current = true
	spring.add_child(camera)

	_fizz = CPUParticles3D.new()
	_fizz.emitting = false
	_fizz.one_shot = true
	_fizz.amount = 30
	_fizz.lifetime = 0.7
	_fizz.explosiveness = 0.9
	_fizz.direction = Vector3.DOWN
	_fizz.spread = 60
	_fizz.initial_velocity_min = 2
	_fizz.initial_velocity_max = 4
	_fizz.gravity = Vector3(0, 2, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	_fizz.mesh = sm
	_fizz.material_override = Models.mat(Color(0.85, 0.95, 1.0), 1.5, 0.8)
	add_child(_fizz)


func face(dir_yaw_deg: float) -> void:
	yaw = dir_yaw_deg
	look.rotation.y = deg_to_rad(dir_yaw_deg) + PI


func rotate_camera(dx: float, dy: float) -> void:
	yaw -= dx
	pitch = clampf(pitch - dy, CAM_MIN_PITCH, CAM_MAX_PITCH)


func _unhandled_input(event: InputEvent) -> void:
	if GameState.ui_open:
		return
	# Desktop: drag with the mouse to look around (touch is handled by TouchControls).
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
			rotate_camera(event.relative.x * 0.3, event.relative.y * 0.3)


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if not GameState.ui_open and _frozen <= 0.0:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if touch_move.length() > 0.1:
			input = touch_move
		var cam_turn := Input.get_axis("cam_left", "cam_right")
		yaw -= cam_turn * 120.0 * delta
	_frozen -= delta

	# Camera-relative direction on the ground plane
	var basis_y := Basis(Vector3.UP, deg_to_rad(yaw))
	var dir := basis_y * Vector3(input.x, 0, input.y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	velocity.x = dir.x * WALK_SPEED
	velocity.z = dir.z * WALK_SPEED

	if is_on_floor():
		coyote = COYOTE_TIME
		air_jumps_left = 1 if GameState.has_ability("double_jump") else 0
	else:
		coyote -= delta
		velocity.y -= GRAVITY * delta

	if not GameState.ui_open and Input.is_action_just_pressed("jump"):
		if coyote > 0.0:
			velocity.y = JUMP_VELOCITY
			coyote = 0.0
			look.play_once("jump", 1.5)
		elif air_jumps_left > 0:
			air_jumps_left -= 1
			velocity.y = JUMP_VELOCITY
			_fizz.restart()
			_fizz.emitting = true
			look.play_once("jump", 1.5)

	move_and_slide()

	# Face the direction of travel
	if dir.length() > 0.05:
		var target := atan2(dir.x, dir.z)
		look.rotation.y = lerp_angle(look.rotation.y, target, 12.0 * delta)

	# Animation state
	if not is_on_floor():
		if velocity.y < 0.0:
			look.play("fall")
	elif not _was_on_floor:
		look.play_once("land", 1.5)
	elif dir.length() > 0.05:
		look.play("run" if dir.length() > 0.6 else "walk")
	else:
		look.play("idle")
	_was_on_floor = is_on_floor()

	if global_position.y < -10.0:
		respawn()


func _process(delta: float) -> void:
	# Smooth camera follow
	var target := global_position + Vector3(0, CAM_HEIGHT, 0)
	cam_pivot.global_position = cam_pivot.global_position.lerp(target, 1.0 - exp(-14.0 * delta))
	cam_pivot.rotation_degrees = Vector3(pitch, yaw, 0)


## Short animation + freeze while using something.
func act(kind := "interact") -> void:
	look.play_once(kind)
	_frozen = 0.6


func respawn() -> void:
	global_position = GameState.checkpoint
	velocity = Vector3.ZERO
	respawned.emit()


func snap_camera() -> void:
	cam_pivot.global_position = global_position + Vector3(0, CAM_HEIGHT, 0)
	cam_pivot.rotation_degrees = Vector3(pitch, yaw, 0)
