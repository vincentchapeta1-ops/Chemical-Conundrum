extends Node
## Screenshot tour: godot --path . res://tests/shot.tscn -- --out=DIR

var main: Node3D
var out := "user://"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _f(3)
	await _snap("00_intro")
	main.ui._start("male")
	await _f(30)
	await _snap("01_start")
	var ui: GameUI = main.ui
	GameState.add_item("H2"); GameState.add_item("O2")
	ui.open_lab(); ui._selected = ["H2", "O2"]; ui._on_mix()
	ui._model_counts = {"H": 2, "O": 1, "C": 0}; ui._model_canvas.queue_redraw()
	await _f(3); await _snap("02_model")
	ui._check_model(); ui._coeffs = [2, 1, 1]; ui._refresh_balance()
	await _f(3); await _snap("03_balance")
	ui._coeffs = [2, 1, 2]; ui._check_balance()
	await _f(170); await _snap("04_energy")
	ui.close_modal()
	GameState.add_item("NaHCO3"); GameState.add_item("CH3COOH")
	ui.open_lab(); ui._selected = ["NaHCO3", "CH3COOH"]; ui._on_mix()
	await _f(3); await _snap("05_observe")
	ui.close_modal()
	ui.open_riddles()
	await _f(3); await _snap("06_riddle")
	ui.close_modal()
	var spots := [["07_fire", Vector2i(6, 16), -90.0, -15.0], ["08_ice", Vector2i(15, 3), -90.0, -15.0],
		["09_hall", Vector2i(14, 18), 0.0, -25.0], ["10_gate", Vector2i(18, 11), -90.0, -10.0],
		["11_pantry", Vector2i(23, 17), -60.0, -20.0], ["12_forge", Vector2i(24, 4), 120.0, -20.0]]
	for s in spots:
		main.player.global_position = main.level.cell_pos(s[1].x, s[1].y) + Vector3(0, 0.1, 0)
		main.player.yaw = s[2]
		main.player.pitch = s[3]
		main.player.snap_camera()
		await _f(40)
		await _snap(s[0])
	# Full spellbook (scrolls)
	for r in GameState.REACTIONS:
		if not r["id"] in GameState.completed:
			GameState.completed.append(r["id"])
	ui.show_book()
	await _f(5); await _snap("13_book")
	ui.modal_scroll.scroll_vertical = 10000
	await _f(5); await _snap("14_book_end")
	ui.close_modal()
	# Opened gates leave nothing behind
	for g in get_tree().get_nodes_in_group("interactable").duplicate():
		if g is Gate:
			g._open()
	await _f(150)
	for s in [["15_fire_open", Vector2i(6, 16), -90.0, -15.0], ["16_ice_open", Vector2i(15, 3), -90.0, -15.0],
			["17_gate_open", Vector2i(18, 11), -90.0, -10.0], ["18_windows", Vector2i(14, 18), 0.0, 12.0]]:
		main.player.global_position = main.level.cell_pos(s[1].x, s[1].y) + Vector3(0, 0.1, 0)
		main.player.yaw = s[2]
		main.player.pitch = s[3]
		main.player.snap_camera()
		await _f(40)
		await _snap(s[0])
	get_tree().quit()


func _f(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
