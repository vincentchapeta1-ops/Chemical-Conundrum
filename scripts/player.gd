class_name Player
extends CharacterBody3D
## Third-person apprentice controller. Movement is relative to the camera.

signal respawned(fell_at: Vector3)
signal knocked

const WALK_SPEED := 5.5
const GROUND_ACCEL := 60.0
const AIR_ACCEL := 30.0
const ICE_ACCEL := 3.5            # slippery: slow to start, slow to stop
const GRAVITY := 25.0
const JUMP_VELOCITY := 9.5        # apex ≈ 1.8 m (one jump); two jumps ≈ 3.6 m
const COYOTE_TIME := 0.12
const CAM_DISTANCE := 5.5
const CAM_EASE_OUT := 4.0        # how fast the camera moves back out after a wall (1/s)
const CAM_MARGIN := 0.3          # how close the camera may get to a wall
const CAM_HEIGHT := 1.95         # camera pivot above the feet (just over the Mage's hat)...
const CAM_SHOULDER := 0.65       # ...and to the right: the hat doesn't hide the middle of the screen
const CAM_MIN_PITCH := -60.0
const CAM_MAX_PITCH := 30.0        # looking up (to aim a throw up a wall)
const FALL_LIMIT := -1.0         # below every floor: fell into a chasm or the water

var look: Apprentice
var cam_pivot: Node3D
var camera: Camera3D
var _cam_len := CAM_DISTANCE      # how far behind the pivot the camera is
var _cam_probe := PhysicsShapeQueryParameters3D.new()   # a ball swept back from the pivot
var yaw := 0.0
var pitch := -18.0
var air_jumps_left := 0
var coyote := 0.0
var interactables: Array = []
var touch_move := Vector2.ZERO     # set by on-screen joystick
var on_ice := false
var floor_body: Object = null      # what we are standing on
var _fizz: CPUParticles3D
var _was_on_floor := true
var _frozen := 0.0
var _stunned := 0.0               # knocked back: no steering for a moment
var updraft := 0.0                # set each frame by rising steam: upward speed to reach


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
	look.build()

	# Camera rig: a pivot (yaw/pitch) with the camera behind it, as far back
	# as the walls allow (see _cam_room).
	cam_pivot = Node3D.new()
	cam_pivot.top_level = true
	add_child(cam_pivot)
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	_cam_probe.shape = probe
	_cam_probe.collision_mask = Level.CAMERA_LAYER
	_cam_probe.exclude = [get_rid()]
	camera = Camera3D.new()
	camera.fov = 65
	camera.current = true
	camera.position.z = CAM_DISTANCE
	cam_pivot.add_child(camera)

	_fizz = Models.particles()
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
	var sm := Models.dot(0.05)
	_fizz.mesh = sm
	_fizz.material_override = Models.mat(Color(0.85, 0.95, 1.0), 1.5, 0.8)
	add_child(_fizz)


func face(dir_yaw_deg: float) -> void:
	yaw = dir_yaw_deg
	look.rotation.y = deg_to_rad(dir_yaw_deg) + PI


## Turns the apprentice (not the camera) toward a point.
func face_point(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.1:
		look.rotation.y = atan2(d.x, d.z)


## Flat direction the camera looks along.
func forward() -> Vector3:
	return Vector3(-sin(deg_to_rad(yaw)), 0, -cos(deg_to_rad(yaw)))


## Flat direction the Mage faces (it turns the way it walks).
func facing() -> Vector3:
	return Vector3(sin(look.rotation.y), 0, cos(look.rotation.y))


## The way a potion goes when thrown: the way the Mage faces, tilted up or
## down as far as the camera is (look up to throw higher and farther).
func aim_dir() -> Vector3:
	var p := deg_to_rad(pitch)
	return facing() * cos(p) + Vector3.UP * sin(p)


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
	if _stunned > 0.0:
		_stunned -= delta
		input = Vector2.ZERO

	# Camera-relative direction on the ground plane
	var basis_y := Basis(Vector3.UP, deg_to_rad(yaw))
	var dir := basis_y * Vector3(input.x, 0, input.y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	var accel := GROUND_ACCEL if is_on_floor() else AIR_ACCEL
	if on_ice and is_on_floor():
		accel = ICE_ACCEL
	if _stunned > 0.0:
		accel = 2.0                   # flying back: hardly slow down
	var hv := Vector2(velocity.x, velocity.z).move_toward(Vector2(dir.x, dir.z) * WALK_SPEED, accel * delta)
	velocity.x = hv.x
	velocity.z = hv.y

	if is_on_floor():
		coyote = COYOTE_TIME
		air_jumps_left = 1 if GameState.has_ability("double_jump") else 0
	else:
		coyote -= delta
		velocity.y -= GRAVITY * delta
	if updraft != 0.0:
		# Rising steam carries you up (and lets you jump again once out of it).
		velocity.y = move_toward(velocity.y, updraft, 45.0 * delta)
		air_jumps_left = 1 if GameState.has_ability("double_jump") else 0
		updraft = 0.0

	if not GameState.ui_open and Input.is_action_just_pressed("jump"):
		if coyote > 0.0:
			velocity.y = JUMP_VELOCITY
			coyote = 0.0
			look.play_once("jump", 1.3)
		elif air_jumps_left > 0:
			air_jumps_left -= 1
			velocity.y = JUMP_VELOCITY
			_fizz.restart()
			_fizz.emitting = true
			look.play_once("jump", 1.3)

	move_and_slide()
	_check_floor()

	# Face the direction of travel
	if dir.length() > 0.05:
		var target := atan2(dir.x, dir.z)
		look.rotation.y = lerp_angle(look.rotation.y, target, 12.0 * delta)

	# Animation state
	var speed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor():
		if velocity.y < 0.0:
			look.play("fall")
	elif not _was_on_floor:
		look.play_once("land")
	elif speed > 0.3 and dir.length() > 0.05:
		look.play("run" if speed > 3.5 else "walk")
	else:
		look.play("idle")
	_was_on_floor = is_on_floor()

	if global_position.y < FALL_LIMIT:
		respawn()


## What are we standing on? Ice makes us slide.
func _check_floor() -> void:
	on_ice = false
	floor_body = null
	if not is_on_floor():
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.6:
			floor_body = c.get_collider()
			if floor_body is Node and (floor_body as Node).is_in_group("ice"):
				on_ice = true
			return


func _process(delta: float) -> void:
	# Smooth camera follow
	cam_pivot.global_position = cam_pivot.global_position.lerp(cam_target(), 1.0 - exp(-14.0 * delta))
	cam_pivot.rotation_degrees = Vector3(pitch, yaw, 0)
	# Pull in at once when a wall comes between (so it never hides the
	# apprentice), but ease back out: snapping straight back out, a moment
	# after snapping in, flung the camera about like a slingshot.
	var room := _cam_room()
	if room < _cam_len:
		_cam_len = room
	else:
		_cam_len = lerpf(_cam_len, room, 1.0 - exp(-CAM_EASE_OUT * delta))
	camera.position = Vector3(0, 0, _cam_len)
	# Right up against a wall the camera would be inside the Mage's hat.
	look.visible = _cam_len > 0.8


## How far behind the pivot the camera can go before it would touch a wall.
## Only the castle's walls, floors and ceiling count, and the closed doors and
## gates (collision layer Level.CAMERA_LAYER). Furniture and moving things
## don't: next to a bookcase the camera used to snap in to the Mage's head
## and fling back out again.
func _cam_room() -> float:
	_cam_probe.transform = Transform3D(Basis.IDENTITY, cam_pivot.global_position)
	_cam_probe.motion = cam_pivot.global_basis.z * CAM_DISTANCE
	var safe := get_world_3d().direct_space_state.cast_motion(_cam_probe)
	return maxf(CAM_DISTANCE * safe[0] - CAM_MARGIN, 0.0)


## Where the camera pivots: over the apprentice's right shoulder (pulled in if
## a wall is in the way), so the hat doesn't hide the middle of the screen.
func cam_target() -> Vector3:
	var head := global_position + Vector3(0, CAM_HEIGHT, 0)
	var right := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.RIGHT
	var q := PhysicsRayQueryParameters3D.create(head, head + right * (CAM_SHOULDER + 0.3))
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var side := CAM_SHOULDER
	if not hit.is_empty():
		side = clampf(head.distance_to(hit["position"]) - 0.3, 0.0, CAM_SHOULDER)
	return head + right * side


## Something hit you: fly off with this velocity and lose control for a moment.
func knock(v: Vector3, stun := 0.45) -> void:
	velocity = v
	_stunned = stun
	coyote = 0.0
	look.play_once("hit")
	knocked.emit()


## Short animation + freeze while using something.
func act(kind := "interact", freeze := 0.6) -> void:
	look.play_once(kind)
	_frozen = freeze


func respawn() -> void:
	var fell_at := global_position
	global_position = GameState.checkpoint
	velocity = Vector3.ZERO
	_stunned = 0.0
	respawned.emit(fell_at)


func snap_camera() -> void:
	cam_pivot.global_position = cam_target()
	cam_pivot.rotation_degrees = Vector3(pitch, yaw, 0)
	_cam_len = _cam_room()
	camera.position = Vector3(0, 0, _cam_len)
