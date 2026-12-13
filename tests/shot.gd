extends Node
## Screenshot tour: godot --path . res://tests/shot.tscn -- --out=DIR [--only=NAME,NAME...]

var main: Node3D
var ui: GameUI
var out := "user://"
var only: PackedStringArray = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
	# One physics step per rendered frame, so fast things (a thrown flask)
	# show up in the screenshots even when rendering is slow.
	Engine.max_physics_steps_per_frame = 1
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _f(3)
	ui = main.ui
	await _snap("00_intro")
	ui._start("female")
	await _f(30)
	await _snap("01_start")
	# Lab screens
	GameState.add_item("Ba(OH)2"); GameState.add_item("NH4Cl")
	ui.open_lab(); ui._selected = ["Ba(OH)2", "NH4Cl"]; ui._on_mix()
	await _f(3); await _snap("02_observe")
	ui._next_stage(); ui._coeffs = [1, 2, 1, 1, 1]; ui._refresh_balance()
	await _f(3); await _snap("03_balance")
	ui._coeffs = [1, 2, 1, 2, 2]; ui._check_balance()
	await _f(170); await _snap("04_energy")
	ui._next_stage()
	await _f(3); await _snap("05_complete")
	ui.close_modal()
	for id in GameState.POTION_ORDER:
		GameState.add_potion(id)
	GameState.unlock("double_jump")
	GameState.select_potion("heat")
	ui.show_potion_tip()
	var views := [
		["06_workshop", Vector2i(4, 30), 0.0, -12.0],
		["06b_furniture", Vector2i(4, 28), 15.0, -12.0],
		["06c_furniture", Vector2i(4, 29), 180.0, -22.0],
		["06d_bookcase", Vector2i(2, 28), 0.0, -14.0],
		["07_hall", Vector2i(8, 22), 0.0, -2.0],
		["07b_hall_high", Vector2i(8, 21), 180.0, 8.0],
		["08_stair", Vector2i(4, 18), 10.0, 4.0],
		["09_gallery", Vector2i(13, 13), 90.0, -8.0],
		["10_forge", Vector2i(17, 22), -45.0, -12.0],
		["11_mine_dark", Vector2i(20, 14), 0.0, -12.0],
		["12_cistern", Vector2i(32, 5), -90.0, -15.0],
		["13_quarry", Vector2i(44, 7), 0.0, -8.0],
		["14_final_a", Vector2i(44, 19), 90.0, -6.0],
		["15_final_dam", Vector2i(38, 19), 70.0, 2.0],
		["16_final_island", Vector2i(35, 24), 90.0, -6.0],
		["18_riddle", Vector2i(26, 24), 90.0, -6.0],
		["24_hall_south", Vector2i(8, 19), 180.0, -10.0],
		["25_hall_west", Vector2i(6, 21), 90.0, -10.0],
		["26_forge", Vector2i(20, 18), 160.0, -12.0],
		["27_elements_south", Vector2i(36, 30), 180.0, -12.0],
		["28_side_room", Vector2i(36, 20), 0.0, -10.0],
		["29_workshop_south", Vector2i(4, 30), 180.0, -14.0],
	]
	for v in views:
		await _view(v[0], v[1], v[2], v[3])
	# Potions in action
	var lv: Level = main.level
	await _goto(Vector2i(4, 26), 0.0, -12.0)
	GameState.select_potion("water")
	main.throw_potion()
	await _f(14); await _snap("19_throw")
	await _f(80); await _snap("20_fire_out")
	var mine: DarkZone = main.dark_zones[0]
	if _wanted("21_flare"):
		await _goto(Vector2i(20, 15), 0.0, -40.0)
		GameState.select_potion("flare")
		main._throw_cd = 0.0
		main.throw_potion()
		await _f(70); await _snap("21_flare")
	for b: Brazier in mine.braziers:
		if lv.cell_at(b.global_position) != Vector2i(29, 2):
			b.ignite()
	await _f(30)
	await _view("21b_mine_braziers", Vector2i(18, 14), 30.0, -10.0)
	await _view("21c_mine_rams", Vector2i(16, 13), 0.0, -8.0)
	await _view("21d_mine_bridge", Vector2i(18, 4), -90.0, -12.0)
	for m in main.moats:
		for c in m.cells:
			if c.x <= 36 and c.y <= 10:
				m.freeze(c)
	await _f(30)
	await _view("22_ice", Vector2i(33, 5), -90.0, -15.0)
	if _wanted("23_chalk"):
		await _goto(Vector2i(44, 7), 180.0, -10.0)
		GameState.select_potion("stone")
		var best := 0.0
		var off := INF
		var p: Player = main.player
		for i in 140:
			p.pitch = -60.0 + i * 0.5
			var land: Vector3 = main.simulate(main.hand(), main.throw_velocity())["point"]
			if land.distance_to(Vector3(89, 2.4, 22)) < off:
				off = land.distance_to(Vector3(89, 2.4, 22))
				best = p.pitch
		p.pitch = best
		await _f(10); await _snap("23_chalk_aim")
		main.make_ledge(Vector3(89, 2.4, 22.0), Vector3(0, 0, -1), lv._body)
		main.make_ledge(Vector3(94, 2.0, 15.0), Vector3(-1, 0, 0), lv._body)
		await _f(60)
		await _goto(Vector2i(43, 7), 160.0, -8.0)
		await _snap("23b_chalk_ledge")
	if _wanted("23c_dam"):
		main.dam.melt()
		await _goto(Vector2i(38, 19), 60.0, 0.0)
		await _f(200); await _snap("23c_dam")
		var basin: Moat = main.dam.basin
		for x in range(29, 34):
			for y in range(23, 26):
				basin.freeze(Vector2i(x, y))
		main.vent.brazier.ignite()
		await _goto(Vector2i(35, 24), 90.0, -4.0)
		await _f(30); await _snap("23d_vent_lit")
		main.vent._start_steam()
		await _f(70); await _snap("23e_steam")
	for r in GameState.REACTIONS:
		if not r["id"] in GameState.completed:
			GameState.completed.append(r["id"])
	ui.show_book()
	await _f(5); await _snap("24_book")
	ui.close_modal()
	ui.show_win()
	await _f(5); await _snap("25_win")
	get_tree().quit()


func _goto(c: Vector2i, yaw: float, pitch: float) -> void:
	var p: Player = main.player
	p.global_position = main.level.cell_pos(c.x, c.y) + Vector3(0, 0.1, 0)
	p.velocity = Vector3.ZERO
	p.face(yaw)
	p.pitch = pitch
	p.snap_camera()
	await _f(30)


func _view(n: String, c: Vector2i, yaw: float, pitch: float) -> void:
	if not _wanted(n):
		return
	await _goto(c, yaw, pitch)
	await _snap(n)


func _f(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wanted(n: String) -> bool:
	if only.is_empty():
		return true
	for o in only:
		if n.contains(o):
			return true
	return false


func _snap(n: String) -> void:
	if not _wanted(n):
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
