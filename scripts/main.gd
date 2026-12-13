extends Node3D
## Builds the castle, places objects and the player, and wires up the UI.

var level: Level
var player: Player
var ui: GameUI
var cauldrons: Array = []
var _won := false
var _room := ""
var _started := false


func _ready() -> void:
	GameState.reset()
	_build_environment()
	level = Level.new()
	level.name = "Level"
	add_child(level)
	level.build()
	_place_objects()

	ui = GameUI.new()
	add_child(ui)
	ui.restart_requested.connect(func(): get_tree().reload_current_scene())
	ui.character_chosen.connect(_spawn_player)
	ui.show_intro()


func _spawn_player(look: String) -> void:
	GameState.character = look
	player = Player.new()
	player.name = "Player"
	add_child(player)
	var start: Vector2i = level.object_cells("P")[0]
	player.global_position = level.cell_pos(start.x, start.y) + Vector3(0, 0.1, 0)
	GameState.checkpoint = player.global_position
	player.face(-90.0)     # look east, toward the fire door
	player.snap_camera()
	player.respawned.connect(func(): ui.show_toast("Whoops! Back to the last cauldron you used."))
	ui.touch.player = player
	GameState.start_time_msec = Time.get_ticks_msec()
	_started = true
	ui.show_toast("Find the hydrogen (H₂) and oxygen (O₂) flasks, then brew at the cauldron.")


func _process(_delta: float) -> void:
	if not _started:
		return
	var target = _current_interactable()
	ui.set_prompt(target.prompt() if target and not GameState.ui_open else "")
	if target and not GameState.ui_open and Input.is_action_just_pressed("interact"):
		target.interact(player)
	var room := level.room_at(player.global_position)
	if room != "" and room != _room:
		_room = room
		ui.show_room(room)
	for c in cauldrons:
		if c.global_position.distance_to(player.global_position) < 3.0 and c.check_checkpoint(player):
			ui.show_toast("Checkpoint! The cauldron's glow will guide you back here.")


func _current_interactable():
	var best = null
	var best_d := INF
	for o in player.interactables:
		if is_instance_valid(o) and o.is_in_group("interactable"):
			var d: float = o.global_position.distance_to(player.global_position)
			if d < best_d:
				best_d = d
				best = o
	return best


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.5, 0.7)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.1, 0.08, 0.15)
	env.fog_density = 0.008
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.8, 0.8, 1.0)
	moon.light_energy = 0.55
	moon.rotation_degrees = Vector3(-55, -35, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 40.0
	add_child(moon)


## Is the doorway at (c, r) part of an east-west corridor?
func _along_x(c: int, r: int) -> bool:
	return not level.is_wall(c - 1, r) and not level.is_wall(c + 1, r)


func _place_objects() -> void:
	for r in level.rows:
		for c in level.cols:
			var ch: String = level.objects[r][c]
			var pos := level.cell_pos(c, r)
			if GameState.PICKUP_CHARS.has(ch):
				var p := Pickup.new()
				add_child(p)
				p.global_position = pos
				p.setup(GameState.PICKUP_CHARS[ch])
			elif ch == "L":
				var k := Cauldron.new()
				add_child(k)
				k.global_position = pos
				k.use_requested.connect(func(): ui.open_lab())
				cauldrons.append(k)
			elif GameState.GATES.has(ch):
				var g := Gate.new()
				add_child(g)
				g.global_position = pos
				g.setup(ch, _along_x(c, r))
			elif ch == "Q":
				var q := RiddleDoor.new()
				add_child(q)
				q.global_position = pos
				q.setup(_along_x(c, r))
				q.use_requested.connect(func(): ui.open_riddles())
				ui_connect_riddle.call_deferred(q)
			elif ch == "X":
				var x := ExitDoor.new()
				add_child(x)
				x.global_position = pos + Vector3(0.3, 0, 0)
				x.setup(_along_x(c, r))
				x.reached.connect(_on_exit)


func ui_connect_riddle(q: RiddleDoor) -> void:
	ui.riddles_solved.connect(q.open)


func _on_exit() -> void:
	if _won:
		return
	_won = true
	player.look.play("dance")
	ui.show_win()
