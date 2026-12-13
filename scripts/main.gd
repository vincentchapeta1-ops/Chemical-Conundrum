extends Node3D
## Builds the castle, places objects and the player, wires up the UI, and runs
## the potion throwing (aiming, landing, chalk blocks) and the darkness.

const THROW_COOLDOWN := 0.7
const MAX_CHALK := 3
const AIM_RANGE := 18.0
const AIM_CONE := 65.0         # degrees either side of where the camera looks

var level: Level
var player: Player
var ui: GameUI
var env: Environment
var moon: DirectionalLight3D
var dark_zones: Array = []
var moats: Array = []
var _won := false
var _room := ""
var _started := false
var _throw_cd := 0.0
var _dark := 0.0               # 0 = normal light, 1 = pitch black
var _dark_told := {}
var _lamps_on := true
var _glow: OmniLight3D        # a faint glow around the apprentice in the dark
var _chalk: Array = []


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
	ui.throw_requested.connect(throw_potion)
	ui.show_intro()


func _spawn_player(look: String) -> void:
	GameState.character = look
	player = Player.new()
	player.name = "Player"
	add_child(player)
	var start: Vector2i = level.object_cells("P")[0]
	player.global_position = level.cell_pos(start.x, start.y) + Vector3(0, 0.1, 0)
	GameState.checkpoint = player.global_position
	player.face(0.0)       # look north, toward the wall of fire
	player.snap_camera()
	player.respawned.connect(_on_respawned)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.75, 0.7, 1.0)
	_glow.light_energy = 0.0
	_glow.omni_range = 1.8
	_glow.position = Vector3(0, 1.2, 0)
	player.add_child(_glow)
	ui.touch.player = player
	GameState.start_time_msec = Time.get_ticks_msec()
	_started = true
	ui.show_toast("Find the hydrogen (H₂) and oxygen (O₂) flasks, then brew at the cauldron.")


func _process(delta: float) -> void:
	if not _started:
		return
	_throw_cd -= delta
	var target = _current_interactable()
	ui.set_prompt(target.prompt() if target and not GameState.ui_open else "")
	if not GameState.ui_open:
		if target and Input.is_action_just_pressed("interact"):
			target.interact(player)
		if Input.is_action_just_pressed("throw"):
			throw_potion()
		for i in GameState.POTION_ORDER.size():
			if Input.is_action_just_pressed("potion_%d" % (i + 1)) and i < GameState.potions.size():
				GameState.select_potion(GameState.potions[i])
				ui.show_potion_tip()
	var room := level.room_at(player.global_position)
	if room != "" and room != _room:
		_room = room
		ui.show_room(room)
		if not GameState.visited.has(room):
			GameState.visited[room] = true
			GameState.inventory_changed.emit()   # the goal may have changed
	_update_darkness(delta)


func _physics_process(_delta: float) -> void:
	if not _started:
		return
	# Remember the last solid floor we stood on, to come back to after a fall.
	# (Not in an unlit dark zone: a fall there sends you back to its entrance.)
	if player.is_on_floor() and player.floor_body == level._body and _unlit_zone_at(player.global_position) == null:
		var c := level.cell_at(player.global_position)
		if level.is_floor(c.x, c.y) and absf(player.global_position.y - level.height(c.x, c.y)) < 0.3:
			GameState.checkpoint = level.cell_pos(c.x, c.y) + Vector3(0, 0.1, 0)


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


func _on_respawned(fell_at: Vector3) -> void:
	var c := level.cell_at(fell_at)
	if _unlit_zone_at(fell_at) != null:
		ui.show_toast("It's too dark to see where you're going! You need a potion that makes LIGHT.")
	elif level.is_water(c.x, c.y):
		_splash(Vector3(fell_at.x, Moat.WATER_LEVEL, fell_at.z))
		ui.show_toast("Brrr! The water is freezing cold, and too deep to wade. Find a way to cross on top of it.")
	else:
		ui.show_toast("Whoops! Back to solid ground.")


# ================================================================ environment

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.55, 0.72)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.1, 0.08, 0.15)
	env.fog_density = 0.008
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.8, 0.8, 1.0)
	moon.light_energy = 0.5
	moon.rotation_degrees = Vector3(-55, -35, 0)
	moon.shadow_enabled = true
	moon.shadow_bias = 0.3            # no striped "shadow acne" on the thin floor tiles
	moon.shadow_normal_bias = 3.0
	moon.directional_shadow_max_distance = 40.0
	add_child(moon)


func _unlit_zone_at(p: Vector3) -> DarkZone:
	for z: DarkZone in dark_zones:
		if not z.lit and z.contains(p):
			return z
	return null


## Inside an unlit dark zone everything fades to black (thick black fog, no
## moonlight or ambient light), so you can hardly see the chasms.
func _update_darkness(delta: float) -> void:
	var zone := _unlit_zone_at(player.global_position)
	var want := 1.0 if zone else 0.0
	_dark = move_toward(_dark, want, delta * 1.5)
	env.ambient_light_energy = lerpf(0.6, 0.02, _dark)
	env.fog_density = lerpf(0.008, 0.1, _dark)
	_glow.light_energy = 0.6 * _dark
	env.fog_light_color = Color(0.1, 0.08, 0.15).lerp(Color.BLACK, _dark)
	env.glow_enabled = _dark < 0.5
	moon.light_energy = lerpf(0.5, 0.0, _dark)
	# Lamps elsewhere have no shadows, so their light would leak through the
	# walls into a dark room: switch them off while the player is in the dark.
	var lamps_on := _dark < 0.5
	if lamps_on != _lamps_on:
		_lamps_on = lamps_on
		for l in get_tree().get_nodes_in_group("lamp"):
			(l as Node3D).visible = lamps_on
	if zone and not _dark_told.has(zone.zone_name):
		_dark_told[zone.zone_name] = true
		ui.show_toast("It's pitch dark in the %s! You can't see the chasms. You need something that gives off LIGHT." % zone.zone_name)


# ================================================================ objects

## Is the doorway at (c, r) part of an east-west corridor?
func _along_x(c: int, r: int) -> bool:
	return not level.is_wall(c - 1, r) and not level.is_wall(c + 1, r)


func _place_objects() -> void:
	for r in level.rows:
		for c in level.cols:
			var o: String = level.objects[r][c]
			var pos := level.cell_pos(c, r)
			if GameState.PICKUP_CHARS.has(o):
				var p := Pickup.new()
				add_child(p)
				p.global_position = pos
				p.setup(GameState.PICKUP_CHARS[o])
			elif o == "L":
				var k := Cauldron.new()
				add_child(k)
				k.global_position = pos
				k.use_requested.connect(func(): ui.open_lab())
			elif GameState.GATES.has(o):
				var g := Gate.new()
				add_child(g)
				g.global_position = pos
				g.setup(o, _along_x(c, r))
				g.opened.connect(func(kind): GameState.add_flag("fire" if kind == "F" else "ice"))
			elif o == "k":
				var s := StoneSpot.new()
				add_child(s)
				s.global_position = pos
				s.setup(Vector2i(c, r))
				s.build_requested.connect(func(spot): make_chalk(spot.cell))
			elif o == "Q":
				var q := RiddleDoor.new()
				add_child(q)
				q.global_position = pos
				q.setup(_along_x(c, r))
				q.use_requested.connect(func(): ui.open_riddles())
				_connect_riddle.call_deferred(q)
			elif o == "X":
				var x := ExitDoor.new()
				add_child(x)
				x.global_position = pos
				x.setup(level.wall_side(c, r))
				x.reached.connect(_on_exit)
	for z in LevelData.DARK:
		var dz := DarkZone.new()
		add_child(dz)
		dz.setup(level, z[0], z[1])
		dz.lit_up.connect(func(_n): GameState.add_flag("dark"))
		dark_zones.append(dz)
	for group in level.water_groups():
		var m := Moat.new()
		add_child(m)
		m.setup(level, group)
		moats.append(m)


func _connect_riddle(q: RiddleDoor) -> void:
	ui.riddles_solved.connect(func():
		q.open()
		GameState.flags["riddles"] = 1
		GameState.inventory_changed.emit())


func _on_exit() -> void:
	if _won:
		return
	_won = true
	player.look.play_once("dance")
	ui.show_win()


# ================================================================ throwing

func throw_potion() -> void:
	if not _started or GameState.ui_open or _throw_cd > 0.0:
		return
	var kind := GameState.selected_potion
	if kind == "":
		ui.show_toast("Your tool pouch is empty. Brew a potion at a cauldron first!")
		return
	_throw_cd = THROW_COOLDOWN
	GameState.stats["throws"] += 1
	var hand := player.global_position + Vector3(0, 1.5, 0)
	var aim := pick_target(kind, hand)
	player.face_point(aim)
	player.act("throw", 0.35)
	var potion := Potion.new()
	add_child(potion)
	potion.landed.connect(_on_potion_landed)
	potion.launch(kind, hand + player.forward() * 0.3, aim, [player.get_rid()])


## Auto-aim: the best target in front of the camera, or a spot on the floor ahead.
func pick_target(kind: String, hand: Vector3) -> Vector3:
	var fwd := player.forward()
	var best := Vector3.INF
	var best_score := INF
	for t in get_tree().get_nodes_in_group("potion_target"):
		for p: Vector3 in t.aim_points(kind):
			var d := p - hand
			var flat := Vector3(d.x, 0, d.z)
			var dist := flat.length()
			if dist < 0.5 or dist > AIM_RANGE:
				continue
			var ang := rad_to_deg(fwd.angle_to(flat))
			if ang > AIM_CONE or not _clear_line(hand, p):
				continue
			var score := dist + ang * 0.15
			if score < best_score:
				best_score = score
				best = p
	if best != Vector3.INF:
		return best
	return _floor_ahead(hand, fwd, 3.5 if kind == "stone" else 6.0)


func _clear_line(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(to) < 1.6


## Where a potion thrown `dist` metres straight ahead would land.
func _floor_ahead(hand: Vector3, fwd: Vector3, dist: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(hand, hand + fwd * dist)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	var spot := hand + fwd * dist
	if not hit.is_empty():
		spot = (hit["position"] as Vector3) - fwd * 0.3
	var down := PhysicsRayQueryParameters3D.create(spot, spot + Vector3(0, -20, 0))
	down.exclude = [player.get_rid()]
	var ground := space.intersect_ray(down)
	if not ground.is_empty():
		spot = ground["position"]
	var c := level.cell_at(spot)
	if level.is_water(c.x, c.y):
		spot.y = maxf(spot.y, Moat.WATER_LEVEL)
	return spot


func _on_potion_landed(kind: String, point: Vector3) -> void:
	for t in get_tree().get_nodes_in_group("potion_target"):
		if t.hit(point, kind):
			t.on_potion(kind, point)
			return
	var c := level.cell_at(point)
	if level.is_water(c.x, c.y):
		_splash(Vector3(point.x, Moat.WATER_LEVEL, point.z))
		return
	if kind == "stone":
		make_chalk(c)
	elif kind == "flare":
		_flash(point)


func _splash(p: Vector3) -> void:
	var s := CPUParticles3D.new()
	s.one_shot = true
	s.explosiveness = 0.9
	s.amount = 30
	s.lifetime = 0.9
	s.direction = Vector3.UP
	s.spread = 35
	s.initial_velocity_min = 2.5
	s.initial_velocity_max = 4.5
	s.gravity = Vector3(0, -12, 0)
	s.mesh = SphereMesh.new()
	(s.mesh as SphereMesh).radius = 0.08
	(s.mesh as SphereMesh).height = 0.16
	s.material_override = Models.mat(Color(0.6, 0.8, 1.0), 0.5, 0.8)
	add_child(s)
	s.global_position = p
	s.emitting = true
	get_tree().create_timer(1.5).timeout.connect(s.queue_free)


func _flash(p: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1, 1, 0.92)
	l.light_energy = 8.0
	l.omni_range = 12.0
	add_child(l)
	l.global_position = p + Vector3(0, 1, 0)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 1.5)
	tw.tween_callback(l.queue_free)


## The chalk potion's precipitate hardens into a block on the floor where it
## landed (on top of another block if there is one). Only the newest few stay.
func make_chalk(c: Vector2i) -> void:
	if level.is_pit(c.x, c.y):
		ui.show_toast("The chalk falls down into the chasm... It needs a floor to harden on.")
		return
	if not level.is_floor(c.x, c.y):
		return
	var o: String = level.objects[c.y][c.x]
	if level.decor_cells.has(c) or not o in [".", "k", "U", "W", "H", "N", "P"]:
		ui.show_toast("Something is in the way. Throw the chalk potion onto an empty patch of floor.")
		return
	var base := level.height(c.x, c.y)
	for b: ChalkBlock in _chalk:
		if is_instance_valid(b) and level.cell_at(b.global_position) == c:
			base = maxf(base, b.top())
	if base + ChalkBlock.SIZE > Level.TOP - 2.5:
		ui.show_toast("That stack is tall enough!")
		return
	var block := ChalkBlock.new()
	add_child(block)
	block.global_position = Vector3(c.x * Level.CELL + Level.CELL / 2.0, base, c.y * Level.CELL + Level.CELL / 2.0)
	_chalk.append(block)
	while _chalk.size() > MAX_CHALK:
		var old: ChalkBlock = _chalk.pop_front()
		if is_instance_valid(old):
			old.crumble()
	# Standing right there? The block lifts you up.
	var pp := player.global_position
	if level.cell_at(pp) == c and pp.y < base + ChalkBlock.SIZE and pp.y > base - 1.0:
		player.global_position.y = base + ChalkBlock.SIZE + 0.05
	if not GameState.flags.has("chalk"):
		GameState.add_flag("chalk")
		ui.show_toast("Two clear liquids made a white SOLID: a precipitate of chalk! It hardens into a block you can climb. (Only your newest %d blocks stay.)" % MAX_CHALK)
