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
	ui._start()
	await _f(30)
	await _snap("01_start")
	# Lab screens
	GameState.add_item("Ba(OH)2"); GameState.add_item("NH4Cl")
	ui.open_lab("frost"); ui._selected = ["Ba(OH)2", "NH4Cl"]; ui._on_mix()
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
		["08b_book_close", Vector2i(2, 15), 20.0, 12.0],
		["09_gallery", Vector2i(13, 13), 90.0, -8.0],
		["10_forge", Vector2i(17, 22), -45.0, -12.0],
		["11_mine_dark", Vector2i(20, 14), 0.0, -12.0],
		["12_cistern", Vector2i(32, 5), -90.0, -15.0],
		["12b_storeroom_fire", Vector2i(32, 5), 180.0, -10.0],
		["13_quarry", Vector2i(44, 4), 0.0, -8.0],
		["13b_quarry_flood", Vector2i(44, 4), 180.0, -4.0],
		["14_final_a", Vector2i(34, 26), 60.0, -6.0],
		["15_final_dam", Vector2i(34, 23), 15.0, 2.0],
		["16_final_island", Vector2i(34, 24), 90.0, -6.0],
		["18_riddle", Vector2i(26, 24), 90.0, -6.0],
		["17_steam_pan", Vector2i(28, 23), 150.0, -20.0],
		["30_ember_steps", Vector2i(46, 19), 140.0, -14.0],
		["30b_ember_from_walkway", Vector2i(44, 17), 150.0, -26.0],
		["30d_ember_from_landing", Vector2i(34, 28), -75.0, -12.0],
		["24_hall_south", Vector2i(8, 19), 180.0, -10.0],
		["25_hall_west", Vector2i(6, 21), 90.0, -10.0],
		["26_forge", Vector2i(20, 18), 160.0, -12.0],
		["27_elements_south", Vector2i(34, 30), 160.0, -12.0],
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
	await _view("21e_mine_gate", Vector2i(28, 4), -90.0, -6.0)
	await _view("21f_mine_ice_wall", Vector2i(22, 14), 0.0, -6.0)
	if _wanted("21g_ram_slot"):
		# One stone ram up close, from over the chasm: at rest in its slot, then out.
		var ram: Pusher = main.pushers[1]
		var cam := Camera3D.new()
		main.add_child(cam)
		var face := ram.global_position + Vector3(-1.0, 1.0, 0)
		cam.global_position = face + Vector3(3.6, 0.9, 2.6)
		cam.look_at(face)
		cam.make_current()
		var lamp := OmniLight3D.new()     # the mine is dark: light the close-up
		lamp.light_energy = 2.5
		lamp.omni_range = 9.0
		cam.add_child(lamp)
		for n in ["21g_ram_slot_in", "21g_ram_slot_out"]:
			var want_out: bool = n.ends_with("out")
			for i in 400:
				if (ram._out > 0.99) == want_out and (want_out or ram._out < 0.01):
					break
				await _f(1)
			await _snap(n)
		main.player.camera.make_current()
		cam.queue_free()
	for m in main.moats:
		for c in m.cells:
			if c.x <= 36 and c.y <= 10:
				m.freeze(c)
	await _f(30)
	await _view("22_ice", Vector2i(33, 5), -90.0, -15.0)
	if _wanted("23_chalk"):
		# Look at the rough stone under the walkway and throw.
		var flood: Moat = main._moat_of[Vector2i(44, 9)]
		for y in range(7, 11):
			for x in range(43, 46):
				flood.freeze(Vector2i(x, y))
		await _goto(Vector2i(44, 6), 180.0, 4.0)
		GameState.select_potion("stone")
		main._throw_cd = 0.0
		main.throw_potion()
		await _f(24); await _snap("23_chalk_throw")
		await _f(60)
		main.make_ledge(Vector3(94, 2.0, 9.0), Vector3(-1, 0, 0), lv._body)
		await _f(40)
		await _goto(Vector2i(43, 6), 160.0, -2.0)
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
	if _wanted("08c_book_pages"):
		# A close look at one book's page stack, a little below and to the
		# side, at two moments of the fan.
		var bk: FlyingBook = main.books[1]   # over the open pit
		var cam := Camera3D.new()
		main.add_child(cam)
		for n in ["08c_book_pages_a", "08c_book_pages_b"]:
			cam.global_position = bk.global_position + Vector3(0.6, -1.3, 3.4)
			cam.look_at(bk.global_position + Vector3(0, -0.35, 0))
			cam.make_current()
			await _f(2); await _snap(n)
			await _f(20)
		main.player.camera.make_current()
		cam.queue_free()
	if _wanted("30c_ember_doused"):
		var st: FireStep = main.fire_steps[0]
		st.on_potion("water", st.global_position)
		await _goto(Vector2i(45, 20), 160.0, -16.0)
		await _f(20); await _snap("30c_ember_doused")
	for r in GameState.REACTIONS:
		if not r["id"] in GameState.completed:
			GameState.completed.append(r["id"])
	ui.show_book()
	await _f(5); await _snap("24_book")
	ui.close_modal()
	if _wanted("18b_riddle_wrong"):
		# A wrong answer at the riddle door: why, and a different riddle next.
		await _goto(Vector2i(25, 24), 90.0, -6.0)
		ui.open_riddles()
		await _f(3)
		var rd: Dictionary = ui._riddle
		_click(ui.modal_box, "Physical change" if rd["chemical"] else "Chemical change")
		await _f(5); await _snap("18b_riddle_wrong")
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


## Presses the first visible button in `n` whose text starts with `prefix`.
func _click(n: Node, prefix: String) -> void:
	for b: Button in n.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with(prefix):
			b.pressed.emit()
			return
