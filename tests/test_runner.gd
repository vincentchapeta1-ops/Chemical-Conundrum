extends Node
## Automated play-through. Run:  godot --headless --path . res://tests/test_runner.tscn
## Plays the whole castle with real movement physics: every lab stage, every
## potion throw and obstacle, the double jump, the dark mazes, ice, chalk blocks
## and the riddle door. Prints PASS/FAIL for each check.

var main: Node3D
var player: Player
var ui: GameUI
var lv: Level
var fails := 0
var respawns := 0


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(3)
	ui = main.ui
	lv = main.level
	ui._start("female")
	await _frames(20)
	player = main.player
	player.respawned.connect(func(_at): respawns += 1)
	await _run()
	print("RESULT: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(1 if fails else 0)


func check(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1


# ================================================================ helpers

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _place(c: int, r: int, yaw := 0.0) -> void:
	var pos := lv.cell_pos(c, r)
	if lv.is_water(c, r):
		pos.y = Moat.ICE_TOP     # standing on ice
	player.global_position = pos + Vector3(0, 0.1, 0)
	player.velocity = Vector3.ZERO
	player.face(yaw)
	await _frames(15)


## Holds move keys for `frames`.
func _hold(actions: Array, frames: int) -> void:
	for a in actions:
		Input.action_press(a)
	await _frames(frames)
	for a in actions:
		Input.action_release(a)


func _steer(goal: Vector3) -> float:
	var d := goal - player.global_position
	player.yaw = rad_to_deg(atan2(-d.x, -d.z))
	return Vector2(d.x, d.z).length()


## Walks (steering like a player would) to the middle of a cell.
func _walk_to(target: Vector2i, max_frames := 300) -> bool:
	var goal := lv.cell_pos(target.x, target.y)
	Input.action_press("move_forward")
	for f in max_frames:
		if _steer(goal) < 0.3:
			break
		await get_tree().physics_frame
	Input.action_release("move_forward")
	await _frames(8)
	return lv.cell_at(player.global_position) == target


## Runs and jumps toward a cell (jumping again in mid-air if `double`),
## steering in the air and stopping over the middle of the cell.
func _jump_to(target: Vector2i, double := true) -> void:
	var goal := lv.cell_pos(target.x, target.y)
	var r0 := respawns
	for f in 170:
		var far := _steer(goal) > 0.3
		if far:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
		if f == 1 or (double and f == 21):
			Input.action_press("jump")
		elif f == 3 or f == 23:
			Input.action_release("jump")
		await get_tree().physics_frame
		if (f > 10 and player.is_on_floor() and not far) or respawns != r0:
			break
	Input.action_release("move_forward")
	Input.action_release("jump")
	await _frames(10)


## Is the player standing on cell `c` at height `y`?
func _on(c: Vector2i, y: float) -> bool:
	return player.is_on_floor() and lv.cell_at(player.global_position) == c \
		and absf(player.global_position.y - y) < 0.3


## Follows a route of cells: neighbours are walked to; a cell further away
## (across a chasm or up a pillar) is jumped to.
func _route(cells: Array, double := false) -> bool:
	for c: Vector2i in cells:
		var here := lv.cell_at(player.global_position)
		var r0 := respawns
		if absi(c.x - here.x) + absi(c.y - here.y) <= 1 and lv.height(c.x, c.y) <= lv.height(here.x, here.y) + 0.5:
			await _walk_to(c)
		else:
			await _jump_to(c, double)
		if respawns != r0 or lv.cell_at(player.global_position) != c:
			print("    (route stopped at %s, wanted %s)" % [lv.cell_at(player.global_position), c])
			return false
	return true


func _throw(kind: String, wait := 100) -> void:
	GameState.select_potion(kind)
	main._throw_cd = 0.0
	main.throw_potion()
	await _frames(wait)


func _toast() -> String:
	return ui.toast_label.text if ui.toast_panel.visible else ""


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


func _gate_at(c: int, r: int) -> Gate:
	for n in main.get_children():
		if n is Gate and lv.cell_at((n as Gate).global_position) == Vector2i(c, r):
			return n
	return null


func _moat_at(c: Vector2i) -> Moat:
	for m: Moat in main.moats:
		if c in m.cells:
			return m
	return null


func _zone(zone_name: String) -> DarkZone:
	for z: DarkZone in main.dark_zones:
		if z.zone_name == zone_name:
			return z
	return null


func _chalk_at(c: Vector2i) -> ChalkBlock:
	for b in main._chalk:
		if is_instance_valid(b) and lv.cell_at(b.global_position) == c:
			return b
	return null


func _any_lamp_on() -> bool:
	for l in get_tree().get_nodes_in_group("lamp"):
		if (l as Node3D).visible:
			return true
	return false


## Freezes a strip of ice along row `row`, from the shore at column `shore`
## toward column `last`, by standing on the newest ice and throwing again.
func _freeze_path(moat: Moat, shore: int, last: int, row: int) -> void:
	var step := signi(last - shore)
	var yaw := -90.0 if step > 0 else 90.0
	for i in 6:
		if moat.is_frozen(Vector2i(last, row)):
			return
		var far := shore
		var cx := shore + step
		while moat.is_frozen(Vector2i(cx, row)):
			far = cx
			cx += step
		await _place(far, row, yaw)
		await _throw("frost", 60)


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
		if ui._stage_i > ui._stages.size():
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
		var first := ui.modal_box.get_child(0) if ui.modal_box.get_child_count() > 0 else null
		if first is Label and (first as Label).text.begins_with("✦"):
			break
	ui.close_modal()
	return r


# ================================================================ the game

func _run() -> void:
	await _chemistry_checks()
	await _workshop()
	await _great_hall()
	await _forge_and_mine()
	await _cistern()
	await _quarry()
	await _final_hall()


func _chemistry_checks() -> void:
	var p := GameState.parse_formula("Ba(OH)2")
	check(p == {"Ba": 1, "O": 2, "H": 2}, "formula parser handles brackets: Ba(OH)2 = %s" % p)
	for r in GameState.REACTIONS:
		var a: Array = r["answer"]
		var n: int = r["reactants"].size()
		var left := GameState.side_atoms(r["reactants"], a.slice(0, n))
		var right := GameState.side_atoms(r["products"], a.slice(n))
		check(left == right, "%s equation is balanced (atoms are conserved)" % r["id"])
		if r.has("temp"):
			var hot: bool = r["temp"][1] > r["temp"][0]
			if r.has("potion") and r["potion"] in ["heat", "flare"]:
				check(hot, "%s potion comes from an exothermic reaction" % r["id"])
			if r.get("potion", "") == "frost":
				check(not hot, "frost potion comes from an endothermic reaction")


func _workshop() -> void:
	await _frames(20)
	check(player.is_on_floor() and absf(player.global_position.y) < 0.2, "player spawns standing on the floor")
	check(lv.room_at(player.global_position) == "Alchemist's Workshop", "player starts in the Workshop")
	var fire := _gate_at(4, 24)
	check(fire != null and fire.kind == "F", "a wall of fire blocks the Workshop door")
	await _place(4, 26, 0.0)
	await _hold(["move_forward"], 90)
	check(player.global_position.z > 24 * 2.0 + 1.0, "the fire blocks the doorway (z=%.1f)" % player.global_position.z)
	main.throw_potion()
	check(GameState.stats["throws"] == 0 and _toast().contains("empty"), "nothing to throw before brewing a potion")

	await _place(2, 26)
	await _place(7, 31)
	check(GameState.has_item("H2") and GameState.has_item("O2"), "picked up H2 and O2 by walking onto them")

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
	check("water" in GameState.potions and GameState.selected_potion == "water", "the water potion goes into the tool pouch")
	check(not GameState.has_item("H2") and not GameState.has_item("O2"), "reactants are used up")
	_press("Continue")
	await _frames(3)
	check(ui.pouch.visible and not GameState.ui_open, "the tool pouch shows on screen")

	await _place(4, 26, 0.0)
	await _throw("water")
	check(fire.is_open and GameState.flags.get("fire", 0) >= 1, "a thrown water potion puts out the fire")
	check(GameState.potions.has("water"), "potions refill: water is still in the pouch")
	await _hold(["move_forward"], 90)
	check(player.global_position.z < 24 * 2.0, "walk through into the Great Hall (z=%.1f)" % player.global_position.z)


func _great_hall() -> void:
	await _place(3, 21)
	await _place(12, 22)
	check(GameState.has_item("NaHCO3") and GameState.has_item("CH3COOH"), "picked up baking soda and vinegar")
	await _place(2, 17, 0.0)
	var r0 := respawns
	await _jump_to(Vector2i(2, 15), false)
	check(not _on(Vector2i(2, 15), 2.5) and respawns > r0, "one jump cannot reach the first pillar: you fall into the chasm")

	var r := await _brew(["NaHCO3", "CH3COOH"])
	check(r.get("id", "") == "fizz" and GameState.has_ability("double_jump"), "the fizz reaction gives Fizz Boots (double jump)")
	check(GameState.potions == ["water"], "Fizz Boots are worn, not thrown")

	await _place(2, 17, 0.0)
	var ok := await _route([Vector2i(2, 15), Vector2i(5, 15), Vector2i(8, 15), Vector2i(11, 15), Vector2i(13, 15)], true)
	check(ok and player.global_position.y > 4.7, "double jumps climb the Broken Stair to the gallery")
	await _place(9, 12)
	await _place(7, 13)
	check(GameState.has_item("Fe") and GameState.has_item("O2"), "picked up iron filings and oxygen in the gallery")
	r = await _brew(["Fe", "O2"])
	check(r.get("id", "") == "heat" and "heat" in GameState.potions, "rusting iron (4Fe + 3O2 -> 2Fe2O3) makes the Heat Potion")
	await _place(13, 16, 180.0)
	await _walk_to(Vector2i(13, 17))
	await _frames(40)
	check(player.global_position.y < 0.3 and lv.room_at(player.global_position) == "Great Hall", "drop down from the gallery to the hall")

	var ice := _gate_at(15, 20)
	check(ice != null and ice.kind == "I", "a wall of ice blocks the Forge door")
	await _place(13, 20, -90.0)
	await _hold(["move_forward"], 90)
	check(player.global_position.x < 15 * 2.0 + 0.5, "the ice blocks the doorway (x=%.1f)" % player.global_position.x)
	await _place(13, 20, -90.0)
	await _throw("water")
	check(not ice.is_open and _toast() != "", "water does not melt ice (and the game explains why)")
	await _throw("heat")
	check(ice.is_open and GameState.flags.get("ice", 0) >= 1, "an exothermic heat potion melts the ice")
	await _hold(["move_forward"], 120)
	check(lv.room_at(player.global_position) == "Forge", "walk through into the Forge")


func _forge_and_mine() -> void:
	await _place(18, 22)
	await _place(22, 18)
	check(GameState.has_item("Mg") and GameState.has_item("O2"), "picked up magnesium and oxygen")
	var r := await _brew(["Mg", "O2"])
	check(r.get("id", "") == "flare" and "flare" in GameState.potions, "burning magnesium makes the Flare Potion")

	var mine := _zone("Dark Mine")
	await _place(20, 17, 0.0)
	await _walk_to(Vector2i(20, 15))
	await _frames(60)
	check(lv.room_at(player.global_position) == "Dark Mine" and main._dark > 0.9, "the Dark Mine is pitch dark")
	check(not _any_lamp_on(), "lamps outside are switched off so no light leaks in")
	var r0 := respawns
	await _place(18, 12, 0.0)
	Input.action_press("move_forward")
	for f in 90:
		if respawns > r0:
			break
		await get_tree().physics_frame
	Input.action_release("move_forward")
	await _frames(5)
	check(respawns > r0 and not mine.contains(player.global_position), "in the dark you fall into a chasm and end up back outside")
	await _place(20, 15, 0.0)
	await _throw("heat")
	check(not mine.lit, "a heat potion does not light up the mine")
	await _throw("flare", 60)
	check(mine.lit and GameState.flags.has("dark"), "a flare potion lights the braziers")
	await _frames(60)
	check(main._dark < 0.05 and _any_lamp_on(), "once lit, the mine is no longer dark")
	var ok := await _route([Vector2i(20, 14), Vector2i(18, 14), Vector2i(18, 12), Vector2i(18, 10), Vector2i(22, 10),
		Vector2i(22, 8), Vector2i(24, 8), Vector2i(24, 10), Vector2i(26, 10), Vector2i(26, 8), Vector2i(28, 8),
		Vector2i(28, 6), Vector2i(24, 6), Vector2i(24, 4), Vector2i(29, 4), Vector2i(31, 4)])
	check(ok and lv.room_at(player.global_position) == "Frozen Cistern", "with light you can jump the chasms and solve the maze")


func _cistern() -> void:
	await _place(31, 3)
	await _place(32, 9)
	var r := await _brew(["Ba(OH)2", "NH4Cl"])
	check(r.get("id", "") == "frost" and "frost" in GameState.potions, "an endothermic reaction makes the Frost Potion")
	var r0 := respawns
	await _place(33, 5, -90.0)
	await _hold(["move_forward"], 50)
	await _frames(20)
	check(respawns > r0, "the water is too deep and cold to wade through")
	var moat := _moat_at(Vector2i(34, 5))
	await _place(33, 5, -90.0)
	await _throw("heat", 60)
	check(moat.frozen.is_empty(), "a heat potion does not freeze water")
	await _throw("frost", 60)
	check(moat.is_frozen(Vector2i(34, 5)), "a frost potion freezes the water into ice")
	await _freeze_path(moat, 33, 38, 5)
	check(moat.is_frozen(Vector2i(38, 5)), "a path of ice reaches across the cistern")

	# Ice physics: slow to start, keeps sliding after you let go.
	await _place(34, 5, -90.0)
	await _hold(["move_forward"], 45)
	var on_ice := player.on_ice
	await _frames(12)
	var slide := Vector2(player.velocity.x, player.velocity.z).length()
	check(on_ice and slide > 1.5, "ice is slippery: you keep sliding after letting go (%.1f m/s)" % slide)
	await _place(32, 3, 180.0)
	await _hold(["move_forward"], 45)
	await _frames(12)
	slide = Vector2(player.velocity.x, player.velocity.z).length()
	check(slide < 0.2, "on a stone floor you stop at once (%.1f m/s)" % slide)
	await _place(33, 5, -90.0)
	var ok := await _walk_to(Vector2i(40, 5), 400)
	check(ok and lv.room_at(player.global_position) == "Chalk Quarry", "slide across the ice into the Chalk Quarry")


func _quarry() -> void:
	await _place(45, 3)
	await _place(41, 9)
	var r := await _brew(["CaCl2", "Na2CO3"])
	check(r.get("id", "") == "stone" and "stone" in GameState.potions, "two clear liquids make a solid precipitate: the Chalk Potion")
	await _place(44, 10, 180.0)
	await _jump_to(Vector2i(44, 11))
	check(player.global_position.y < 4.0, "the high ledge (5 m) is out of reach even with a double jump")
	await _place(44, 8, 180.0)
	await _throw("stone", 90)
	var block := _chalk_at(Vector2i(44, 10))
	check(block != null and absf(block.top() - 2.0) < 0.05, "the chalk potion hardens into a 2 m block on the marked spot")
	await _place(44, 9, 180.0)
	await _jump_to(Vector2i(44, 10))
	check(_on(Vector2i(44, 10), 2.0), "you can stand on the chalk block (y=%.2f)" % player.global_position.y)
	await _jump_to(Vector2i(44, 11))
	check(_on(Vector2i(44, 11), 5.0), "from the block, a double jump reaches the high ledge (y=%.2f)" % player.global_position.y)
	await _walk_to(Vector2i(44, 15))
	await _walk_to(Vector2i(44, 17))
	check(lv.room_at(player.global_position) == "Hall of Elements", "drop into the Hall of Elements")


func _final_hall() -> void:
	# A: wall of fire
	var fire := _gate_at(39, 19)
	await _place(41, 19, 90.0)
	await _throw("heat")
	check(not fire.is_open, "heat makes the fire worse, not better")
	await _throw("water")
	check(fire.is_open, "final hall: water puts out the fire")
	# B: wall of ice
	var ice := _gate_at(33, 19)
	await _place(35, 19, 90.0)
	await _throw("frost")
	check(not ice.is_open, "frost does not melt ice")
	await _throw("heat")
	check(ice.is_open, "final hall: heat melts the ice")
	# C: the Shadow Hall
	var shadow := _zone("Shadow Hall")
	await _walk_to(Vector2i(32, 19))
	await _frames(60)
	check(main._dark > 0.9, "the Shadow Hall is pitch dark")
	await _throw("flare", 60)
	check(shadow.lit, "final hall: a flare lights the Shadow Hall")
	await _frames(40)
	var ok := await _route([Vector2i(32, 21), Vector2i(30, 21), Vector2i(30, 19), Vector2i(30, 17), Vector2i(30, 16),
		Vector2i(28, 16), Vector2i(28, 18), Vector2i(28, 20), Vector2i(28, 21), Vector2i(26, 21), Vector2i(26, 19),
		Vector2i(26, 17), Vector2i(26, 16), Vector2i(24, 16), Vector2i(24, 18), Vector2i(24, 20), Vector2i(24, 23)])
	check(ok, "through the Shadow Hall maze")
	# D: freezing water
	var moat := _moat_at(Vector2i(27, 25))
	await _place(26, 25, -90.0)
	await _freeze_path(moat, 26, 31, 25)
	check(moat.is_frozen(Vector2i(31, 25)), "final hall: frost freezes a path over the water")
	await _place(26, 25, -90.0)
	ok = await _walk_to(Vector2i(34, 25), 400)
	check(ok, "slide across the ice")
	# E: pillars over the chasm (double jump)
	ok = await _route([Vector2i(36, 25), Vector2i(39, 24), Vector2i(41, 26), Vector2i(43, 24), Vector2i(45, 24)], true)
	check(ok, "final hall: double jumps across the pillars")
	ok = await _route([Vector2i(45, 25), Vector2i(45, 26), Vector2i(45, 27), Vector2i(45, 28), Vector2i(45, 29), Vector2i(44, 29)])
	await _frames(40)
	check(ok and player.global_position.y < 0.3, "along the walkway and down")
	# F: chalk block up to the riddle ledge
	await _place(31, 31, 90.0)
	await _throw("stone", 90)
	check(_chalk_at(Vector2i(29, 31)) != null, "final hall: a chalk block below the high ledge")
	await _place(30, 31, 90.0)
	await _jump_to(Vector2i(29, 31))
	await _jump_to(Vector2i(28, 31))
	check(_on(Vector2i(28, 31), 5.0), "climb the chalk block up to the ledge (y=%.2f)" % player.global_position.y)
	await _walk_to(Vector2i(24, 30))
	check(GameState.flags.has("fire") and GameState.flags.has("ice") and GameState.flags.has("dark") and GameState.flags.has("chalk"), \
		"every potion was needed on the way")

	# The riddle door
	await _place(24, 30, 90.0)
	await _hold(["move_forward"], 40)
	check(player.global_position.x > 23 * 2.0 + 1.0, "the riddle door is shut (x=%.1f)" % player.global_position.x)
	await _use(24, 30, 90.0)
	check(GameState.ui_open, "the riddle door asks its riddles")
	for i in GameState.RIDDLE_COUNT:
		var rd: Dictionary = ui._riddles[ui._riddle_i]
		_press("Physical change" if rd["chemical"] else "Chemical change")
		check(not _find_button(ui.modal_box, "Next").is_visible_in_tree(), "riddle %d: wrong answer rejected" % (i + 1))
		_press("Chemical change" if rd["chemical"] else "Physical change")
		_press("Next")
	_press("Continue")
	await _frames(100)
	check(ui.objective().contains("escape"), "the goal is now to escape")
	await _place(24, 30, 90.0)
	await _walk_to(Vector2i(21, 30), 200)
	await _frames(10)
	check(main._won, "walked through the riddle door and escaped the castle!")
	print("Completed reactions: ", GameState.completed, "  potions thrown: ", GameState.stats["throws"])
