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
		["07_hall", Vector2i(8, 22), 0.0, -2.0],
		["08_stair", Vector2i(3, 18), -20.0, -22.0],
		["09_gallery", Vector2i(7, 12), -90.0, -15.0],
		["10_forge", Vector2i(17, 22), -45.0, -12.0],
		["11_mine_dark", Vector2i(20, 14), 0.0, -12.0],
		["12_cistern", Vector2i(32, 5), -90.0, -15.0],
		["13_quarry", Vector2i(44, 7), 0.0, -8.0],
		["14_final_a", Vector2i(44, 18), 90.0, -12.0],
		["15_final_d", Vector2i(25, 25), -90.0, -12.0],
		["16_final_e", Vector2i(33, 25), -90.0, -24.0],
		["17_final_f", Vector2i(36, 30), 90.0, -8.0],
		["18_riddle", Vector2i(25, 30), 90.0, -8.0],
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
	for z in main.dark_zones:
		z.light_up(lv.cell_pos(20, 14))
	await _f(60)
	await _view("21_mine_lit", Vector2i(20, 14), 0.0, -12.0)
	for m in main.moats:
		for c in m.cells:
			if c.x <= 36:
				m.freeze(c)
	await _f(30)
	await _view("22_ice", Vector2i(33, 5), -90.0, -15.0)
	main.make_chalk(Vector2i(44, 10))
	await _f(60)
	await _view("23_chalk", Vector2i(44, 7), 180.0, -10.0)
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
