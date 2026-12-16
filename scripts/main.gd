extends Node3D
## Builds the castle, places objects and the player, wires up the UI, and runs
## the potion throwing (aiming, landing, chalk ledges) and the darkness.

const THROW_COOLDOWN := 0.7
const MAX_CHALK := 3
const THROW_RANGE := 16.0      # farthest a potion flies (flat distance)
const THROW_RISE := 3.0        # highest it climbs above the hand
const LEDGE_LOW := 0.6         # a chalk ledge's top: at least this far above the floor in front of the wall...
const LEDGE_HIGH := 3.0        # ...and at most this far
const FLARE_TIME := 3.0        # a flare that misses the braziers lights things up this long
const FLARE_REACH := 9.0       # ...this far around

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
var gates: Array = []          # iron gates out of the dark zones
var fire_steps: Array = []     # the stone pillars in the Ember Steps
var stashes: Array = []        # chests, cupboards, crates and barrels with ingredients inside
var _burned := 0.0             # a burning stone just threw the apprentice off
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
var _t := 0.0
var _warm_cam: Camera3D        # shows the castle to the GPU behind the title screen


func _ready() -> void:
	GameState.reset()
	_fit_3d_resolution()
	get_viewport().size_changed.connect(_fit_3d_resolution)
	_build_environment()
	level = Level.new()
	level.name = "Level"
	add_child(level)
	level.build()
	_place_objects()
	_trim_shadow_casters()

	ui = GameUI.new()
	add_child(ui)
	ui.restart_requested.connect(func(): get_tree().reload_current_scene())
	ui.start_requested.connect(_spawn_player)
	ui.throw_requested.connect(throw_potion)
	ui.show_intro()
	_warm_up()


## The moon's shadow pass draws every shadow caster again, and on an iPad
## that was most of the cost of a frame. So apart from the stone walls (see
## Level), only the things you jump on or dodge cast a shadow: it shows where
## they are. The apprentice's own Mage model casts one too.
func _trim_shadow_casters() -> void:
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if g.get_parent() == level and g is MultiMeshInstance3D:
			continue    # the castle itself: Level chose its casters
		var n: Node = g
		while n != self and not (n is FlyingBook or n is Pusher or n is Pendulum):
			n = n.get_parent()
		if n == self:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The 3D view is drawn with at most about this many pixels, then stretched to
## fill the screen (the text and buttons stay sharp). An iPad's screen has
## three or four times as many, and lighting every one of them every frame
## made the game slow there.
const MAX_3D_PIXELS := 1.3e6


func _fit_3d_resolution() -> void:
	var vp := get_viewport()
	var pixels := float(vp.size.x) * float(vp.size.y)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = clampf(sqrt(MAX_3D_PIXELS / maxf(pixels, 1.0)), 0.5, 1.0)


## Places to look from while the title screen is up: [cell, facing].
## The Workshop first, where the game starts, then a view of every room.
const WARM_UP_VIEWS := [
	[Vector2i(4, 29), 0.0], [Vector2i(4, 29), 180.0], [Vector2i(4, 26), 90.0], [Vector2i(4, 26), 270.0],
	[Vector2i(8, 21), 270.0], [Vector2i(8, 21), 90.0], [Vector2i(4, 15), 0.0], [Vector2i(13, 13), 90.0],
	[Vector2i(19, 20), 0.0], [Vector2i(19, 20), 180.0], [Vector2i(20, 14), 0.0], [Vector2i(18, 6), 270.0],
	[Vector2i(33, 5), 90.0], [Vector2i(33, 5), 270.0], [Vector2i(44, 4), 0.0], [Vector2i(44, 4), 180.0],
	[Vector2i(46, 19), 140.0], [Vector2i(34, 24), 90.0], [Vector2i(34, 24), 0.0], [Vector2i(26, 24), 90.0],
]


## The first time the browser draws each kind of surface it has to build a
## shader for it, and on an iPad that froze the game for seconds when you
## pressed Begin, then kept it stuttering for the first minute as new rooms
## came into view. So while the title screen is up (and fully covers the
## screen), a hidden camera looks around every room once, with a Mage in
## front of it like the player's, to get all of that out of the way. Then the
## castle shows dimly behind the title. Pressing Begin early just stops it.
func _warm_up() -> void:
	await get_tree().process_frame
	await get_tree().process_frame   # let the title screen show first
	if _started:
		return
	ui.dim.color.a = 1.0
	_warm_cam = Camera3D.new()
	_warm_cam.fov = 65
	add_child(_warm_cam)
	_warm_cam.make_current()
	var mage := Apprentice.new()
	add_child(mage)
	mage.build()
	for v: Array in WARM_UP_VIEWS:
		if _started:
			break
		var at := level.cell_pos(v[0].x, v[0].y)
		var fwd := Vector3(-sin(deg_to_rad(v[1])), 0, -cos(deg_to_rad(v[1])))
		mage.global_position = at
		mage.rotation.y = deg_to_rad(v[1]) + PI
		_warm_cam.global_position = at + Vector3(0, 3.2, 0) - fwd * 5.0
		_warm_cam.look_at(at + fwd * 6.0 + Vector3(0, 1.0, 0))
		await get_tree().process_frame
		await get_tree().process_frame
	mage.queue_free()
	if _started:
		return
	# Done: the Workshop, where the game starts, dimly behind the title.
	var start: Vector2i = level.object_cells("P")[0]
	var p := level.cell_pos(start.x, start.y)
	_warm_cam.global_position = p + Vector3(0, 3.4, 5.0)
	_warm_cam.look_at(p + Vector3(0, 1.5, -6.0))
	create_tween().tween_property(ui.dim, "color:a", 0.6, 1.0)


func _spawn_player() -> void:
	if _warm_cam:
		_warm_cam.queue_free()
		_warm_cam = null
	ui.dim.color.a = 0.6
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
	ui.show_toast("The cauldron here makes water, H₂O. Search the chests, cupboards, crates and barrels: which ingredients have the atoms to make it?")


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


func _physics_process(delta: float) -> void:
	if not _started:
		return
	_burned -= delta
	# Remember the last solid floor we stood on, to come back to after a fall.
	# In the dark only the spots a burning brazier lights up count.
	if player.is_on_floor() and player.floor_body == level._body and is_safe_spot(player.global_position):
		var c := level.cell_at(player.global_position)
		if level.is_floor(c.x, c.y) and absf(player.global_position.y - level.height(c.x, c.y)) < 0.3:
			GameState.checkpoint = level.cell_pos(c.x, c.y) + Vector3(0, 0.1, 0)
			# Over the Ember Steps: on the strip of floor along the basin.
			if LevelData.EMBER_LANDING.has_point(c) and not GameState.flags.has("crossed"):
				GameState.add_flag("crossed")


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
	elif _burned > 0.0:
		ui.show_toast("Too hot! The fire threw you into the pit. Put each burning stone out with WATER before you jump on it.")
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
	# Two shadow maps instead of four: each one draws the walls again, and
	# side by side the shadows look the same.
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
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
	# Glow fades out rather than switching off: turning it off swaps the
	# screen's post-processing shader, which has to be compiled on the spot.
	env.glow_intensity = 0.8 * clampf(1.0 - 2.0 * _dark, 0.0, 1.0)
	moon.light_energy = lerpf(0.5, 0.0, _in_dark)
	_glow.light_energy = 0.6 * _dark
	# Lamps elsewhere have no shadows, so their light would leak through the
	# walls into a dark room: dim them to nothing while the player is in the
	# dark. (They stay switched on: hiding a light changes the shader every
	# surface near it needs, and compiling those all at once made the game
	# freeze for a moment on the way into the mine, above all on iPads.)
	var lamps_on := zone == null
	if lamps_on != _lamps_on:
		_lamps_on = lamps_on
		for l: Light3D in get_tree().get_nodes_in_group("lamp"):
			if not l.has_meta("energy"):
				l.set_meta("energy", l.light_energy)
			l.set_meta("dim", 1.0 if lamps_on else 0.0)
			l.light_energy = l.get_meta("energy") * l.get_meta("dim")
	if zone and not _dark_told.has(zone.zone_name):
		_dark_told[zone.zone_name] = true
		ui.show_toast("It's pitch dark in the %s! You can't see the chasms. You need something that gives off LIGHT." % zone.zone_name)


# ================================================================ objects

## Where the cauldron in a room stands (free-standing containers face it).
func _cauldron_in(room: String) -> Vector3:
	for r in level.rows:
		for c in level.cols:
			if level.objects[r][c] == "L" and level.room_of(Vector2i(c, r)) == room:
				return level.cell_pos(c, r)
	return Vector3.ZERO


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
			if Stash.NAMES.has(o):
				var spec: Array = LevelData.STASHES[Vector2i(c, r)]
				var st := Stash.new()
				add_child(st)
				st.global_position = pos
				var room := level.room_of(Vector2i(c, r))
				st.setup(o, spec[0], LevelData.CAULDRONS.get(room, ""),
					spec[1] if spec.size() > 1 else level.wall_side(c, r), _cauldron_in(room))
				stashes.append(st)
			elif o == "L":
				var k := Cauldron.new()
				add_child(k)
				k.global_position = pos
				k.setup(LevelData.CAULDRONS.get(level.room_of(Vector2i(c, r)), ""))
				k.use_requested.connect(func(): ui.open_lab(k.reaction_id))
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
			elif o == "|":
				var pc := Portcullis.new()
				add_child(pc)
				pc.global_position = pos
				gates.append(pc)
			elif o == "X":
				var x := ExitDoor.new()
				add_child(x)
				x.global_position = pos
				x.setup(level.dead_end_side(c, r))
				x.reached.connect(_on_exit)
	if dam:
		dam.basin = _moat_of.get(LevelData.DRY_BASIN.position)
	for spec: Array in LevelData.FIRE_STEPS:
		var st := FireStep.new()
		add_child(st)
		st.setup(_book_point(spec[0]), spec[1])
		st.burned.connect(func(): _burned = 3.0)
		st.doused.connect(func():
			GameState.flags["embers"] = GameState.flags.get("embers", 0) + 1
			GameState.inventory_changed.emit())   # the goal shows the count
		fire_steps.append(st)
	var crust := _crust_material()
	for rect: Rect2i in LevelData.EMBER_PIT:
		_ember_pit(rect, crust)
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
		dz.brazier_lit.connect(func(_n):
			GameState.flags["braziers"] = dz.lit_count()
			GameState.inventory_changed.emit())   # the goal shows the count
		dark_zones.append(dz)
	# Each iron gate belongs to the dark zone it leads out of.
	for pc: Portcullis in gates:
		var c := level.cell_at(pc.global_position)
		for dz: DarkZone in dark_zones:
			for d: Vector2i in Level.NEIGHBORS_4:
				if dz.rect.has_point(c + d) and pc.zone == null:
					pc.setup(_along_x(c.x, c.y), dz)


## Dark cooled crust with glowing cracks, for the bottom of the Ember Steps' pit.
func _crust_material() -> StandardMaterial3D:
	var crust := StandardMaterial3D.new()
	var cracks := _crack_texture()
	crust.albedo_texture = cracks
	crust.emission_enabled = true
	crust.emission_texture = cracks
	crust.emission = Color.BLACK   # added to the texture, so the cracks alone glow
	crust.emission_energy_multiplier = 1.4
	crust.roughness = 1.0
	crust.uv1_triplanar = true
	crust.uv1_world_triplanar = true
	crust.uv1_scale = Vector3.ONE / 3.0   # one tile every 3 m
	return crust


## A red glow and drifting sparks over one rectangle of the Ember Steps' pit.
func _ember_pit(rect: Rect2i, crust: Material) -> void:
	var size := Vector3(rect.size.x * Level.CELL, 0.0, rect.size.y * Level.CELL)
	var mid := Vector3((rect.position.x + rect.size.x / 2.0) * Level.CELL, Level.PIT + 0.08,
		(rect.position.y + rect.size.y / 2.0) * Level.CELL)
	var glow := Models.box(Vector3(size.x, 0.05, size.z), crust, mid)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	var embers := Models.particles()
	embers.amount = maxi(12, rect.get_area() / 2)
	embers.lifetime = 3.5
	embers.position = mid + Vector3(0, 0.3, 0)
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(size.x / 2.0, 0.1, size.z / 2.0)
	embers.direction = Vector3.UP
	embers.spread = 15
	embers.gravity = Vector3(0, 0.3, 0)
	embers.initial_velocity_min = 1.5
	embers.initial_velocity_max = 3.0
	var mesh := SphereMesh.new()
	mesh.radius = 0.05
	mesh.height = 0.1
	mesh.radial_segments = 4
	mesh.rings = 2
	embers.mesh = mesh
	embers.material_override = Models.mat(Color(1.0, 0.5, 0.15), 3.0)
	add_child(embers)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.35, 0.1)
	light.light_energy = 1.4
	light.omni_range = maxf(size.x, size.z) / 2.0 + 6.0
	light.position = mid + Vector3(0, 2.5, 0)
	add_child(light)


## Dark cooled crust split by glowing cracks: a small seamless Voronoi pattern,
## made once (the distance wraps around, so the tiles join up).
static func _crack_texture() -> ImageTexture:
	const N := 64
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pts: Array[Vector2] = []
	for i in 14:
		pts.append(Vector2(rng.randf() * N, rng.randf() * N))
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			var d1 := INF
			var d2 := INF
			for p in pts:
				var dx := absf(x + 0.5 - p.x)
				var dy := absf(y + 0.5 - p.y)
				var d := Vector2(minf(dx, N - dx), minf(dy, N - dy)).length()
				if d < d1:
					d2 = d1
					d1 = d
				elif d < d2:
					d2 = d
			var hot := pow(clampf(1.0 - (d2 - d1) / 3.0, 0.0, 1.0), 2.0)
			img.set_pixel(x, y, Color(0.07, 0.025, 0.015).lerp(Color(1.0, 0.4, 0.08), hot))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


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
	# The Mage winds up with the bottle in its hand (standing still), and it
	# flies when the arm whips forward.
	var mage := player.look
	var delay := Apprentice.release_delay()
	player.act("throw", delay + 0.1)
	mage.hold(Models.flask(GameState.POTIONS[kind]["color"], 2.0), 0.8)
	await get_tree().create_timer(delay, false).timeout
	if not is_instance_valid(player):
		return
	var from := mage.let_go()
	var potion := Potion.new()
	add_child(potion)
	potion.water_y = water_y
	potion.landed.connect(_on_potion_landed)
	potion.launch(kind, from, throw_velocity(from, aim_point()), [player.get_rid()])


## Where a thrown potion leaves the Mage's hand (see Apprentice.THROW_RELEASE).
func hand() -> Vector3:
	return player.look.to_global(Apprentice.HAND_AT_RELEASE)


## Where a potion thrown now is aimed: the first thing on a line from the
## Mage's head, straight ahead the way it faces, tilted up or down like the
## camera. (Open water has no collision: the line stops at its surface.)
func aim_point() -> Vector3:
	var from := player.global_position + Vector3(0, Player.CAM_HEIGHT, 0)
	var to := from + player.aim_dir() * 40.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = to if hit.is_empty() else hit["position"]
	var steps := int(from.distance_to(end) / 0.25)
	for i in steps:
		var p := from.lerp(end, float(i + 1) / steps)
		var wy := water_y(p)
		if p.y < wy:
			return Vector3(p.x, wy, p.z)
	return end


## A lob from the hand toward `target`. Too far away (or too high up) and it
## falls short: a potion flies at most THROW_RANGE and climbs THROW_RISE.
func throw_velocity(from: Vector3, target: Vector3) -> Vector3:
	var d := target - from
	var flat := Vector3(d.x, 0, d.z)
	var dist := flat.length()
	if dist > THROW_RANGE:
		d = flat * (THROW_RANGE / dist) + Vector3.UP * d.y * (THROW_RANGE / dist)
		dist = THROW_RANGE
	var time := clampf(dist / 12.0, 0.25, 1.2)
	var vel := d / time + Vector3.UP * (0.5 * Potion.GRAVITY * time)
	vel.y = minf(vel.y, sqrt(2.0 * Potion.GRAVITY * THROW_RISE))
	return vel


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
	# A gate or pool hit inside a dark zone counts before the darkness itself.
	var zone: DarkZone = null
	for t in get_tree().get_nodes_in_group("potion_target"):
		if t.hit(point, kind):
			if t is DarkZone:
				zone = t
				continue
			t.on_potion(kind, point)
			return
	if zone:
		zone.on_potion(kind, point)
		return
	match kind:
		"stone":
			make_ledge(point, normal, collider)
		"flare":
			_flare_flash(point)


func _splash(p: Vector3) -> void:
	var s := Models.particles()
	s.one_shot = true
	s.explosiveness = 0.9
	s.amount = 30
	s.lifetime = 0.9
	s.direction = Vector3.UP
	s.spread = 35
	s.initial_velocity_min = 2.5
	s.initial_velocity_max = 4.5
	s.gravity = Vector3(0, -12, 0)
	s.mesh = Models.dot(0.08)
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
	var sparks := Models.particles()
	sparks.amount = 40
	sparks.lifetime = 0.6
	sparks.position.y = 0.12
	sparks.direction = Vector3.UP
	sparks.spread = 70
	sparks.initial_velocity_min = 1.5
	sparks.initial_velocity_max = 3.5
	sparks.gravity = Vector3(0, -6, 0)
	sparks.mesh = Models.dot(0.03)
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
