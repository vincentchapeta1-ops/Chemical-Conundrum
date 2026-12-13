extends Node3D
## Builds the castle, places objects and the player, wires up the UI, and runs
## the potion throwing (aiming, landing, chalk ledges) and the darkness.

const THROW_COOLDOWN := 0.7
const MAX_CHALK := 3
const AIM_RANGE := 18.0
const AIM_CONE := 65.0         # degrees either side of where the camera looks
const THROW_SPEED := 12.0      # a free throw (nothing to home in on) leaves the hand this fast...
const THROW_LIFT := 38.0       # ...this many degrees above where the camera looks
const LEDGE_LOW := 0.6         # a chalk ledge's top: at least this far above the floor in front of the wall...
const LEDGE_HIGH := 3.0        # ...and at most this far
const FLARE_TIME := 3.0        # a flare that misses the braziers lights things up this long
const FLARE_REACH := 9.0       # ...this far around
const ARC_DOTS := 12

var level: Level
var player: Player
var ui: GameUI
var env: Environment
var moon: DirectionalLight3D
var dark_zones: Array = []
var moats: Array = []
var books: Array = []
var pushers: Array = []
var pendulums: Array = []
var dam: IceDam
var vent: SteamVent
var aim := {}                  # the latest aim preview: point, normal, collider, auto, ledge
var _moat_of := {}             # Vector2i -> Moat
var _won := false
var _room := ""
var _started := false
var _throw_cd := 0.0
var _dark := 0.0               # 0 = normal light, 1 = pitch black, where the player is
var _in_dark := 0.0            # 1 while inside an unlit dark zone (fades in and out)
var _near_light := 0.0         # light from braziers and flares around the player (0..1)
var _dark_told := {}
var _lamps_on := true
var _glow: OmniLight3D         # a faint glow around the apprentice in the dark
var _chalk: Array = []
var _flares: Array = []        # [[point, seconds left], ...]
var _marker: MeshInstance3D
var _marker_mat: StandardMaterial3D
var _dots: MultiMeshInstance3D
var _ghost: Node3D
var _t := 0.0


func _ready() -> void:
	GameState.reset()
	_build_environment()
	level = Level.new()
	level.name = "Level"
	add_child(level)
	level.build()
	_place_objects()
	_build_aim_preview()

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
	_t += delta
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
	for f: Array in _flares:
		f[1] -= delta
	_flares = _flares.filter(func(f): return f[1] > 0.0)
	_update_darkness(delta)
	_update_aim()


func _physics_process(_delta: float) -> void:
	if not _started:
		return
	# Remember the last solid floor we stood on, to come back to after a fall.
	# In the dark only the spots a burning brazier lights up count.
	if player.is_on_floor() and player.floor_body == level._body and is_safe_spot(player.global_position):
		var c := level.cell_at(player.global_position)
		if level.is_floor(c.x, c.y) and absf(player.global_position.y - level.height(c.x, c.y)) < 0.3:
			GameState.checkpoint = level.cell_pos(c.x, c.y) + Vector3(0, 0.1, 0)


## Somewhere to come back to after a fall: not in the dark, not in reach of
## a stone ram or a swinging weight.
func is_safe_spot(p: Vector3) -> bool:
	var c := level.cell_at(p)
	if level.objects[c.y][c.x] in ["E", "M"]:
		return false
	var zone := _unlit_zone_at(p)
	return zone == null or zone.light_level(p, [player.get_rid()]) >= 0.5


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
	var zone := _unlit_zone_at(fell_at)
	if zone != null:
		if zone.lit_count() == 0:
			ui.show_toast("It's too dark to see the chasms! A flare lights things up for a few seconds. Land one ON a brazier to keep it burning.")
		else:
			ui.show_toast("Lost in the dark! You come back to the last spot a brazier lights up.")
	elif level.is_water(c.x, c.y) and not _moat_of[c].dry:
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


## How much light a burning flare gives at a point (0..1).
func flare_light(p: Vector3) -> float:
	var best := 0.0
	for f: Array in _flares:
		var d := (f[0] as Vector3).distance_to(p)
		best = maxf(best, clampf((FLARE_REACH - d) / 3.0, 0.0, 1.0) * clampf(f[1] / 0.6, 0.0, 1.0))
	return best


## Inside an unlit dark zone everything fades to black (thick black fog, no
## moonlight, almost no ambient light), so you can hardly see the chasms.
## Near a burning brazier or a flare the fog thins out a little.
func _update_darkness(delta: float) -> void:
	var p := player.global_position
	var zone := _unlit_zone_at(p)
	_in_dark = move_toward(_in_dark, 1.0 if zone else 0.0, delta * 1.5)
	var light := 0.0
	if zone:
		light = maxf(zone.light_level(p, [player.get_rid()]), flare_light(p))
	_near_light = move_toward(_near_light, light, delta * 2.5)
	_dark = _in_dark * (1.0 - _near_light)
	env.ambient_light_energy = lerpf(0.6, lerpf(0.02, 0.14, _near_light), _in_dark)
	env.fog_density = lerpf(0.008, lerpf(0.1, 0.035, _near_light), _in_dark)
	env.fog_light_color = Color(0.1, 0.08, 0.15).lerp(Color.BLACK, _in_dark)
	env.glow_enabled = _dark < 0.5
	moon.light_energy = lerpf(0.5, 0.0, _in_dark)
	_glow.light_energy = 0.6 * _dark
	# Lamps elsewhere have no shadows, so their light would leak through the
	# walls into a dark room: switch them off while the player is in the dark.
	var lamps_on := zone == null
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
	for group in level.water_groups():
		var m := Moat.new()
		add_child(m)
		m.setup(level, group)
		moats.append(m)
		for c: Vector2i in group:
			_moat_of[c] = m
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
			elif o == "E":
				# Stone rams take turns, so there is always a moment to dash past.
				var e := Pusher.new()
				add_child(e)
				e.global_position = pos
				e.setup(level.wall_side(c, r), pushers.size() * 1.07)
				pushers.append(e)
			elif o == "M":
				var w := Pendulum.new()
				add_child(w)
				w.global_position = Vector3(pos.x, 0, pos.z)
				w.setup(not _along_x(c, r), Level.TOP, pos.y, pendulums.size() / 3.0)
				pendulums.append(w)
			elif o == "D":
				dam = IceDam.new()
				add_child(dam)
				dam.global_position = pos
				dam.setup(level.wall_side(c, r), Level.CELL / 2.0)   # across both ledge cells
				dam.melted.connect(func(): GameState.add_flag("dam"))
			elif o == "V":
				vent = SteamVent.new()
				add_child(vent)
				vent.global_position = pos + Vector3(0.4, 0, 0)
				vent.setup()
				vent.steamed.connect(func(): GameState.add_flag("steam"))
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
				x.setup(level.dead_end_side(c, r))
				x.reached.connect(_on_exit)
	if dam:
		dam.basin = _moat_of.get(LevelData.DRY_BASIN.position)
	for i in LevelData.BOOKS.size():
		var spec: Array = LevelData.BOOKS[i]
		var b := FlyingBook.new()
		add_child(b)
		b.setup(_book_point(spec[0]), _book_point(spec[1]), spec[2], spec[3], i)
		books.append(b)
	for z in LevelData.DARK:
		var dz := DarkZone.new()
		add_child(dz)
		dz.setup(level, z[0], z[1])
		dz.lit_up.connect(func(_n): GameState.add_flag("dark"))
		dark_zones.append(dz)


## LevelData.BOOKS points are (column, height, row).
func _book_point(v: Vector3) -> Vector3:
	return Vector3(v.x * Level.CELL + Level.CELL / 2.0, v.y, v.z * Level.CELL + Level.CELL / 2.0)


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
	var from := hand()
	var potion := Potion.new()
	add_child(potion)
	potion.water_y = water_y
	potion.landed.connect(_on_potion_landed)
	player.act("throw", 0.35)
	var target := auto_target(kind, from)
	if target != Vector3.INF:
		player.face_point(target)
		potion.launch(kind, from, target, [player.get_rid()])
	else:
		var vel := throw_velocity()
		player.face_point(player.global_position + vel)
		potion.launch_free(kind, from, vel, [player.get_rid()])


## Where a thrown potion leaves the apprentice's hand.
func hand() -> Vector3:
	return player.global_position + Vector3(0, 1.5, 0) + player.forward() * 0.3


## A free throw goes where the camera looks, lobbed a little upward: look up
## to throw farther, down to throw closer.
func throw_velocity() -> Vector3:
	var elev := deg_to_rad(clampf(player.pitch + THROW_LIFT, -25.0, 55.0))
	return (player.forward() * cos(elev) + Vector3.UP * sin(elev)) * THROW_SPEED


## Something in front of the camera this potion works on (a gate, water to
## freeze, a brazier...), for the potion to home in on. Vector3.INF if there
## is nothing: then it's a free throw. Chalk never homes in: you place it.
func auto_target(kind: String, from: Vector3) -> Vector3:
	if kind == "stone":
		return Vector3.INF
	var fwd := player.forward()
	var best := Vector3.INF
	var best_score := INF
	for t in get_tree().get_nodes_in_group("potion_target"):
		var cone: float = t.aim_cone() if t.has_method("aim_cone") else AIM_CONE
		var reach: float = t.aim_range() if t.has_method("aim_range") else AIM_RANGE
		for p: Vector3 in t.aim_points(kind):
			var d := p - from
			var flat := Vector3(d.x, 0, d.z)
			var dist := flat.length()
			if dist < 0.5 or dist > reach:
				continue
			var ang := rad_to_deg(fwd.angle_to(flat))
			if ang > cone or not _clear_line(from, p):
				continue
			var score := dist + ang * 0.15
			if score < best_score:
				best_score = score
				best = p
	return best


func _clear_line(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(to) < 1.6


## Height of open water under a point, or -INF where there is none (ice and
## an empty basin have none). Water has no collision, so potions ask this.
func water_y(p: Vector3) -> float:
	var c := level.cell_at(p)
	var m: Moat = _moat_of.get(c)
	if m == null or m.dry or m.is_frozen(c):
		return -INF
	return Moat.WATER_LEVEL


## Follows a free throw exactly the way Potion flies, and returns where it
## lands: {point, normal, collider, path}.
func simulate(from: Vector3, vel: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var dt := 1.0 / Engine.physics_ticks_per_second
	var pos := from
	var last := from
	var path := [from]
	var steps := int(Potion.MAX_TIME / dt)
	for i in steps:
		var next := pos + vel * dt
		vel.y -= Potion.GRAVITY * dt
		if i % 3 == 2 or i == steps - 1 or next.y < water_y(next):
			var q := PhysicsRayQueryParameters3D.create(last, next)
			q.exclude = [player.get_rid()]
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				path.append(hit["position"])
				return {"point": hit["position"], "normal": hit["normal"], "collider": hit["collider"], "path": path}
			var wy := water_y(next)
			if next.y < wy:
				var at := Vector3(next.x, wy, next.z)
				path.append(at)
				return {"point": at, "normal": Vector3.UP, "collider": null, "path": path}
			last = next
			path.append(next)
		pos = next
	return {"point": pos, "normal": Vector3.UP, "collider": null, "path": path}


func _on_potion_landed(kind: String, point: Vector3, normal: Vector3, collider: Object) -> void:
	for t in get_tree().get_nodes_in_group("potion_target"):
		if t.hit(point, kind):
			t.on_potion(kind, point)
			return
	match kind:
		"stone":
			make_ledge(point, normal, collider)
		"flare":
			_flare_flash(point)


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


## A flare that bursts away from the braziers: burning magnesium fizzes and
## lights everything around for a few seconds, then it's dark again.
func _flare_flash(p: Vector3) -> void:
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = p
	var l := OmniLight3D.new()
	l.light_color = Color(1, 1, 0.92)
	l.light_energy = 7.0
	l.omni_range = FLARE_REACH + 1.0
	l.position.y = 0.8
	holder.add_child(l)
	var core := Models.sphere(0.13, Models.mat(Color(1, 1, 0.95), 8.0), Vector3(0, 0.12, 0))
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(core)
	var sparks := CPUParticles3D.new()
	sparks.amount = 40
	sparks.lifetime = 0.6
	sparks.position.y = 0.12
	sparks.direction = Vector3.UP
	sparks.spread = 70
	sparks.initial_velocity_min = 1.5
	sparks.initial_velocity_max = 3.5
	sparks.gravity = Vector3(0, -6, 0)
	sparks.mesh = SphereMesh.new()
	(sparks.mesh as SphereMesh).radius = 0.03
	(sparks.mesh as SphereMesh).height = 0.06
	sparks.material_override = Models.mat(Color(1, 0.98, 0.85), 6.0)
	holder.add_child(sparks)
	var tw := create_tween()
	tw.tween_interval(FLARE_TIME)
	tw.tween_callback(func(): sparks.emitting = false)
	tw.parallel().tween_property(l, "light_energy", 0.0, 0.6)
	tw.parallel().tween_property(core, "scale", Vector3.ONE * 0.05, 0.6)
	tw.tween_interval(0.6)
	tw.tween_callback(holder.queue_free)
	_flares.append([p, FLARE_TIME + 0.3])
	if _unlit_zone_at(p) != null and not _dark_told.has("flare"):
		_dark_told["flare"] = true
		ui.show_toast("FLASH! Burning magnesium gives off a brilliant LIGHT, but only for a few seconds. Land a flare right ON a brazier to keep a fire burning there.")


# ================================================================ chalk

## What a chalk potion bursting here would do. A rough stone wall gets a
## ledge: {"ok": true, "point", "normal", "top"}. Otherwise {"ok": false, "why"}.
func ledge_spec(point: Vector3, normal: Vector3, collider: Object) -> Dictionary:
	if collider != level._body:
		return {"ok": false, "why": "floor" if normal.y > 0.5 else "thing"}
	if absf(normal.y) > 0.4:
		return {"ok": false, "why": "floor"}
	var n := Vector3(normal.x, 0, normal.z).normalized()
	var wall := level.cell_at(point - n * 0.3)
	var front := level.cell_at(point + n * 0.3)
	if level.is_wall(front.x, front.y):
		return {"ok": false, "why": "thing"}
	if level.is_slick(wall.x, wall.y):
		return {"ok": false, "why": "slick"}
	# The ledge goes where the potion hit, but not too low or too high above
	# the floor in front of the wall (a chasm or water counts as ground level).
	var base := level.height(front.x, front.y)
	if level.is_pit(front.x, front.y) or level.is_water(front.x, front.y):
		base = 0.0
	var top := clampf(point.y, base + LEDGE_LOW, minf(base + LEDGE_HIGH, Level.TOP - 2.0))
	# On the side of a raised floor, no higher than the floor itself.
	if not level.is_wall(wall.x, wall.y) and point.y < level.height(wall.x, wall.y) + 0.05:
		top = minf(top, level.height(wall.x, wall.y))
	return {"ok": true, "point": point, "normal": n, "top": top}


## The chalk potion's precipitate hardens into a ledge on the wall where it
## burst. Only the newest few ledges stay.
func make_ledge(point: Vector3, normal: Vector3, collider: Object) -> ChalkLedge:
	var spec := ledge_spec(point, normal, collider)
	if not spec["ok"]:
		match spec["why"]:
			"slick":
				ui.show_toast("The chalk slides right off the polished marble! It needs a wall of ROUGH stone to grip.")
			"floor":
				ui.show_toast("Splat! The chalk spreads out flat on the floor. Throw it at a rough stone WALL: the solid hardens into a ledge sticking out of it.")
			_:
				ui.show_toast("The chalk splatters but doesn't stick. Throw it at a rough stone wall.")
		return null
	var ledge := ChalkLedge.new()
	add_child(ledge)
	ledge.setup(spec["point"], spec["normal"], spec["top"])
	# A new ledge replaces an old one in the same spot.
	for old: ChalkLedge in _chalk.duplicate():
		if is_instance_valid(old) and old.global_position.distance_to(ledge.global_position) < 1.6:
			_chalk.erase(old)
			old.crumble()
	_chalk.append(ledge)
	while _chalk.size() > MAX_CHALK:
		var old: ChalkLedge = _chalk.pop_front()
		if is_instance_valid(old):
			old.crumble()
	# Standing right where it grows? It lifts you up.
	var local := ledge.to_local(player.global_position)
	if absf(local.x) < ChalkLedge.WIDTH / 2.0 + 0.3 and local.z > -0.3 and local.z < ChalkLedge.DEPTH + 0.3 \
			and local.y < 0.0 and local.y > -ChalkLedge.THICK - 1.7:
		player.global_position.y = ledge.top() + 0.05
	if not GameState.flags.has("chalk"):
		GameState.add_flag("chalk")
		ui.show_toast("Two clear liquids made a white SOLID: a precipitate of chalk! It hardens into a ledge on the wall that you can climb. (Only your newest %d ledges stay.)" % MAX_CHALK)
	return ledge


# ================================================================ aim preview

## A ring where the potion will land, faint dots along its arc, and for chalk
## a ghost of the ledge it would make.
func _build_aim_preview() -> void:
	_marker_mat = StandardMaterial3D.new()
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_mat.disable_fog = true
	var ring := TorusMesh.new()
	ring.inner_radius = 0.3
	ring.outer_radius = 0.42
	ring.rings = 24
	ring.ring_segments = 6
	_marker = Models.mesh_node(ring, _marker_mat)
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	add_child(_marker)
	var dot := SphereMesh.new()
	dot.radius = 0.05
	dot.height = 0.1
	dot.radial_segments = 8
	dot.rings = 4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dot
	mm.instance_count = ARC_DOTS
	_dots = MultiMeshInstance3D.new()
	_dots.multimesh = mm
	_dots.material_override = _marker_mat
	_dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dots.visible = false
	add_child(_dots)
	var ghost_mat := Models.mat(Color(1, 1, 0.95), 0.0, 0.35)
	ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_mat.disable_fog = true
	_ghost = Node3D.new()
	_ghost.visible = false
	_ghost.add_child(Models.box(Vector3(ChalkLedge.WIDTH, ChalkLedge.THICK, ChalkLedge.DEPTH), ghost_mat,
		Vector3(0, -ChalkLedge.THICK / 2.0, ChalkLedge.DEPTH / 2.0)))
	add_child(_ghost)


func _update_aim() -> void:
	var kind := GameState.selected_potion
	if kind == "" or GameState.ui_open:
		aim = {}
		_marker.visible = false
		_dots.visible = false
		_ghost.visible = false
		return
	var from := hand()
	var target := auto_target(kind, from)
	var path: Array
	if target != Vector3.INF:
		aim = {"auto": true, "point": target, "normal": Vector3.UP, "collider": null}
		path = _homing_arc(from, target)
	else:
		aim = simulate(from, throw_velocity())
		aim["auto"] = false
		path = aim["path"]
	var color: Color = GameState.POTIONS[kind]["color"]
	_ghost.visible = false
	if kind == "stone":
		var spec := ledge_spec(aim["point"], aim["normal"], aim["collider"])
		aim["ledge"] = spec
		if spec["ok"]:
			_ghost.visible = true
			var n: Vector3 = spec["normal"]
			_ghost.global_basis = Basis.looking_at(-n, Vector3.UP)
			_ghost.global_position = Vector3(spec["point"].x, spec["top"], spec["point"].z) - n * 0.04
		else:
			color = Color(1.0, 0.35, 0.3)
	# The ring lies flat on whatever it lands on; it pulses when locked on.
	var up: Vector3 = (aim["normal"] as Vector3).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var size := 1.0 + (0.25 + 0.15 * sin(_t * 8.0) if aim["auto"] else 0.0)
	_marker.global_transform = Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3.ONE * size),
		(aim["point"] as Vector3) + up * 0.05)
	_marker_mat.albedo_color = Color(color, 0.85)
	_marker.visible = true
	var mm := _dots.multimesh
	for i in ARC_DOTS:
		var k := int(round(float(i + 1) * (path.size() - 1) / (ARC_DOTS + 1)))
		var xf := Transform3D(Basis.from_scale(Vector3.ONE * (0.0 if path.size() < 3 else 1.0)), path[clampi(k, 0, path.size() - 1)])
		mm.set_instance_transform(i, xf)
	_dots.visible = true


## The arc of a throw that homes in on a target (as Potion.launch flies it).
func _homing_arc(from: Vector3, to: Vector3) -> Array:
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	var time := clampf(flat / 11.0, 0.35, 1.1)
	var vel := (to - from) / time + Vector3.UP * 0.5 * Potion.GRAVITY * time
	var out := []
	for i in 21:
		var t := time * i / 20.0
		out.append(from + vel * t + Vector3.DOWN * 0.5 * Potion.GRAVITY * t * t)
	return out
