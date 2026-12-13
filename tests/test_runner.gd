extends Node
## Automated play-through. Run:  godot --headless --path . res://tests/test_runner.tscn
## Plays the whole game (movement physics, every lab stage, every gate) and prints PASS/FAIL.

var main: Node3D
var player: Player
var ui: GameUI
var lv: Level
var fails := 0


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(3)
	ui = main.ui
	lv = main.level
	ui._start("female")
	await _frames(20)
	player = main.player
	await _run()
	print("RESULT: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(1 if fails else 0)


func check(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _place(c: int, r: int, yaw := 0.0) -> void:
	player.global_position = lv.cell_pos(c, r) + Vector3(0, 0.1, 0)
	player.velocity = Vector3.ZERO
	player.yaw = yaw
	await _frames(15)


## Holds move keys for `frames`; presses jump on the listed frames.
func _hold(actions: Array, frames: int, jumps := []) -> void:
	for a in actions:
		Input.action_press(a)
	for f in frames:
		if f in jumps:
			Input.action_press("jump")
		elif f - 3 in jumps:
			Input.action_release("jump")
		await get_tree().physics_frame
	for a in actions:
		Input.action_release(a)
	Input.action_release("jump")


func _press(prefix: String) -> bool:
	var b := _find_button(ui.modal_box, prefix)
	if b and b.is_visible_in_tree() and not b.disabled:
		b.pressed.emit()
		return true
	return false


func _find_button(n: Node, prefix: String) -> Button:
	if n is Button and (n as Button).text.begins_with(prefix):
		return n
	for c in n.get_children():
		var f := _find_button(c, prefix)
		if f:
			return f
	return null


func _use(c: int, r: int, yaw := 0.0) -> void:
	await _place(c, r, yaw)
	var t = main._current_interactable()
	if t:
		t.interact(player)
	await _frames(5)


## Runs a full reaction in the lab UI, answering every stage correctly.
func _brew(ingredients: Array) -> Dictionary:
	ui.open_lab()
	ui._selected = ingredients.duplicate()
	ui._on_mix()
	var r: Dictionary = ui._reaction
	if r.is_empty():
		ui.close_modal()
		return r
	for guard in 12:
		if not ui._reaction.has("stages") or ui._stage_i > ui._stages.size():
			break
		var stage: String = ui._stages[ui._stage_i - 1]
		match stage:
			"model":
				var need := GameState.parse_formula(r["model_target"])
				for el in ui._model_counts:
					ui._model_counts[el] = int(need.get(el, 0))
				ui._check_model()
			"balance":
				ui._coeffs = r["answer"].duplicate()
				ui._check_balance()
			"observe":
				# Correct answer is choices[0]; find its button by text.
				var progressed := false
				for qid in GameState.QUESTIONS:
					if _press(GameState.QUESTIONS[qid]["choices"][0]):
						progressed = _press("Continue")
						break
				if not progressed:
					break
			"energy":
				var hot: bool = r["temp"][1] > r["temp"][0]
				_press("Thermal energy was RELEASED" if hot else "Thermal energy was ABSORBED")
				_press("Continue")
		await _frames(1)
		if _find_button(ui.modal_box, "Continue") and ui.modal_box.get_child(0) is Label \
				and (ui.modal_box.get_child(0) as Label).text.begins_with("✦"):
			break
	ui.close_modal()
	return r


func _run() -> void:
	await _frames(20)
	check(player.is_on_floor() and absf(player.global_position.y) < 0.2, "player spawns standing on the floor")

	# --- Workshop: fire blocks the way east
	await _place(5, 16, -90.0)
	await _hold(["move_forward"], 120)
	check(player.global_position.x < 8 * 2.0 + 0.8, "fire wall blocks the doorway (x=%.1f)" % player.global_position.x)

	# Collect H2 and O2 by walking onto them
	await _place(2, 15)
	await _place(5, 18)
	check(GameState.has_item("H2") and GameState.has_item("O2"), "picked up H2 and O2")

	# Wrong mix does nothing; then water with all stages
	ui.open_lab()
	ui._selected = ["H2"]
	ui._on_mix()
	check(ui._reaction.is_empty(), "one ingredient alone does not react")
	ui.close_modal()
	ui.open_lab()
	ui._selected = ["H2", "O2"]
	ui._on_mix()
	ui._model_counts = {"H": 1, "O": 1, "C": 0}
	ui._check_model()
	check(ui._stage_i == 1, "wrong water model (HO) is rejected")
	ui._model_counts = {"H": 2, "O": 1, "C": 0}
	ui._check_model()
	check(ui._stage_i == 2, "correct H2O model moves on to balancing")
	ui._coeffs = [1, 1, 1]
	ui._check_balance()
	check(ui._stage_i == 2, "unbalanced equation rejected")
	ui._coeffs = [4, 2, 4]
	ui._check_balance()
	check(ui._stage_i == 2, "non-lowest coefficients rejected")
	ui._coeffs = [2, 1, 2]
	ui._check_balance()
	check(ui._stage_i == 3, "balanced 2H2 + O2 -> 2H2O accepted")
	_press("Thermal energy was ABSORBED")
	check(not _find_button(ui.modal_box, "Continue").is_visible_in_tree(), "wrong energy answer does not continue")
	_press("Thermal energy was RELEASED")
	_press("Continue")
	check(GameState.has_item("H2O") and not GameState.has_item("H2"), "water made, reactants used up")
	ui.close_modal()

	# Douse the fire and walk into the hall
	await _use(7, 16, -90.0)
	await _frames(70)
	await _hold(["move_forward"], 90)
	check(player.global_position.x > 9 * 2.0, "fire is out, can enter the Great Hall (x=%.1f)" % player.global_position.x)

	# --- Balcony: unreachable with one jump
	await _place(14, 12, 0.0)
	await _hold(["move_forward"], 90, [10])
	check(player.global_position.y < 1.0, "single jump cannot reach the balcony (y=%.2f)" % player.global_position.y)

	# --- Pantry: vinegar sits on a ledge you reach with a single jump
	await _place(23, 18)
	check(GameState.has_item("NaHCO3"), "picked up baking soda")
	await _place(25, 15, -90.0)
	await _hold(["move_forward"], 70, [5])
	check(GameState.has_item("CH3COOH"), "jumped onto the pantry ledge and got vinegar")

	var r := await _brew(["NaHCO3", "CH3COOH"])
	check(r.get("id", "") == "fizz" and GameState.has_ability("double_jump"), "fizz reaction grants double jump")

	await _place(14, 12, 0.0)
	await _hold(["move_forward"], 90, [8, 30])
	check(player.global_position.y > 3.0, "double jump reaches the balcony (y=%.2f)" % player.global_position.y)

	# --- Armory (upper level): iron + oxygen -> heat pack
	await _place(11, 6, 0.0)
	await _hold(["move_forward"], 30)
	await _place(10, 2)
	await _place(14, 5)
	check(GameState.has_item("Fe") and GameState.has_item("O2"), "picked up iron filings and oxygen")
	r = await _brew(["Fe", "O2"])
	check(GameState.has_item("heat_pack"), "heat pack reaction (4Fe + 3O2 -> 2Fe2O3)")

	# --- Frozen gallery
	await _place(16, 3, -90.0)
	await _hold(["move_forward"], 90)
	check(player.global_position.x < 17 * 2.0 + 0.8, "ice wall blocks the gallery (x=%.1f)" % player.global_position.x)
	await _use(16, 3, -90.0)
	check(GameState.has_item("Fe2O3"), "melting the ice leaves rust (Fe2O3) behind")
	await _frames(70)
	await _hold(["move_forward"], 120)
	check(player.global_position.x > 20 * 2.0, "can walk through to the forge (x=%.1f)" % player.global_position.x)

	# --- Forge: aluminum + rust -> thermite
	await _place(26, 2)
	check(GameState.has_item("Al"), "picked up aluminum")
	r = await _brew(["Fe2O3", "Al"])
	check(GameState.has_item("molten_iron"), "thermite makes molten iron")

	# --- Gatehouse
	await _place(20, 11, -90.0)
	await _hold(["move_forward"], 90)
	check(player.global_position.x < 21 * 2.0 + 0.5, "iron portcullis blocks (x=%.1f)" % player.global_position.x)
	await _use(20, 11, -90.0)
	await _frames(70)
	await _hold(["move_forward"], 90)
	check(player.global_position.x > 22 * 2.0, "portcullis melted, into the gatehouse (x=%.1f)" % player.global_position.x)

	# --- Riddle door
	await _use(26, 10, -90.0)
	for i in GameState.RIDDLE_COUNT:
		var rd: Dictionary = ui._riddles[ui._riddle_i]
		_press("Physical change" if rd["chemical"] else "Chemical change")
		check(not _find_button(ui.modal_box, "Next").is_visible_in_tree(), "riddle %d: wrong answer rejected" % (i + 1))
		_press("Chemical change" if rd["chemical"] else "Physical change")
		_press("Next")
	_press("Continue")
	await _frames(100)
	await _place(26, 10, -90.0)
	await _hold(["move_forward"], 120)
	check(main._won, "walked through the riddle door and escaped the castle!")
	print("Completed reactions: ", GameState.completed)
