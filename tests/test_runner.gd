extends Node
## Automated play-through. Run:  godot --headless --path . res://tests/test_runner.tscn
## Plays the whole castle with real movement physics: every lab stage, every
## potion throw and obstacle, the double jump, the flying books, the dark mine
## and its hazards, ice, chalk ledges, the final hall and the riddle door.
## Prints PASS/FAIL for each check.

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
	ui._start()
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
	player.pitch = -18.0
	await _frames(15)


## Walks up to a chest, cupboard, crate or barrel and searches it (the E key).
## Returns whether its prompt was the one on screen.
func _search(st: Stash) -> bool:
	var fwd: Vector3 = st.global_transform.basis.z
	player.global_position = st.global_position + fwd * (st.half + 0.45) + Vector3(0, 0.1, 0)
	player.velocity = Vector3.ZERO
	var d := st.global_position - player.global_position
	player.face(rad_to_deg(atan2(-d.x, -d.z)))
	await _frames(10)
	var shown: bool = main._current_interactable() == st and ui.prompt_label.text.contains("Search the %s" % st.kind)
	Input.action_press("interact")
	await _frames(2)
	Input.action_release("interact")
	await _frames(3)
	return shown and st.opened


func _stashes_in(room: String) -> Array:
	return main.stashes.filter(func(st): return lv.room_at(st.global_position) == room)


## Searches every container in a room; checks the prompts and what was found.
func _search_room(room: String, skip := "") -> void:
	var ok := true
	var found := []
	for st: Stash in _stashes_in(room):
		if st.item_key == skip:
			continue
		ok = await _search(st) and ok
		found.append(st.item_key)
	var r := GameState.reaction_by_id(LevelData.CAULDRONS[room])
	var all_there := found.all(func(k): return GameState.has_item(k))
	check(ok and all_there and found.size() == r["reactants"].size() + r["decoys"].size() - (1 if skip else 0),
		"searched the %s: %s" % [room, ", ".join(found)])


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
	await _jump_to_point(lv.cell_pos(target.x, target.y), double)


func _jump_to_point(goal: Vector3, double := true) -> void:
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


## Throws a potion the way the Mage faces. `wait` counts from when the
## bottle leaves the hand.
func _throw(kind: String, wait := 100) -> void:
	GameState.select_potion(kind)
	main._throw_cd = 0.0
	player.snap_camera()
	main.throw_potion()
	await _frames(ceili(Apprentice.release_delay() * 60.0) + 1 + wait)


## Throws like _throw and watches the bottle: how many frames of the wind-up
## it stayed in the hand, how far into the Throw animation the arm was when it
## flew, and where it flew from (and where the hand was meant to be).
func _watch_throw(kind: String) -> Dictionary:
	var t := {"held": 0, "windup": ceili(Apprentice.release_delay() * 60.0), "clip": "", "at": -1.0,
		"from": Vector3.INF, "hand": main.hand()}
	var potion: Array = []
	var on_add := func(c: Node) -> void:
		if c is Potion and potion.is_empty():
			potion.append(c)
			t["clip"] = player.look.anim.current_animation
			t["at"] = player.look.anim.current_animation_position
	main.child_entered_tree.connect(on_add)
	GameState.select_potion(kind)
	main._throw_cd = 0.0
	player.snap_camera()
	main.throw_potion()
	for i in t["windup"] + 3:
		await _frames(1)
		if potion.is_empty() and is_instance_valid(player.look._held):
			t["held"] += 1
	main.child_entered_tree.disconnect(on_add)
	if not potion.is_empty() and is_instance_valid(potion[0]):
		t["from"] = potion[0].thrown_from
	await _frames(100)
	return t


func _toast() -> String:
	return ui.toast_label.text if ui.toast_panel.visible else ""


func _press(prefix: String) -> bool:
	var b := _find_button(ui.modal_box, prefix)
	if b and b.is_visible_in_tree() and not b.disabled:
		b.pressed.emit()
		return true
	return false


## Is there a label in `n` whose text contains `part`?
func _find_label(n: Node, part: String) -> bool:
	if n is Label and (n as Label).text.contains(part):
		return true
	for c in n.get_children():
		if _find_label(c, part):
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


func _ledges() -> Array:
	return main._chalk.filter(func(b): return is_instance_valid(b) and b.is_in_group("chalk"))


## Lines up a throw at a point, the way a player does: turns the Mage to face
## it and tilts the camera up or down to it (as far as the camera tilts).
## Potions fly the way the Mage faces, as high as the camera looks.
func _face_toward(p: Vector3) -> void:
	var d := p - (player.global_position + Vector3(0, Player.CAM_HEIGHT, 0))
	player.look.rotation.y = atan2(d.x, d.z)
	player.yaw = rad_to_deg(atan2(-d.x, -d.z))
	player.pitch = clampf(rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length())), Player.CAM_MIN_PITCH, Player.CAM_MAX_PITCH)
	player.snap_camera()
	await _frames(2)


## Aims the way a player does (see _face_toward). Returns how far from the
## spot the potion will land.
func _aim_at(p: Vector3) -> float:
	await _face_toward(p)
	var from: Vector3 = main.hand()
	var land: Vector3 = main.simulate(from, main.throw_velocity(from, main.aim_point()))["point"]
	return land.distance_to(p)


## Runs and double jumps onto a flying book, steering after it.
func _jump_onto_book(book: FlyingBook) -> bool:
	var r0 := respawns
	for f in 170:
		var goal := book.position_in(0.25)
		var far := _steer(goal) > 0.3
		if far:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
		if f == 1 or f == 21:
			Input.action_press("jump")
		elif f == 3 or f == 23:
			Input.action_release("jump")
		await get_tree().physics_frame
		if (f > 10 and player.is_on_floor() and player.floor_body == book) or respawns != r0:
			break
	Input.action_release("move_forward")
	Input.action_release("jump")
	await _frames(5)
	return player.floor_body == book and respawns == r0


## Waits until a stone ram has just pulled back into the wall: then there is
## 1.5 s before it slams out again.
func _wait_for_ram(e: Pusher) -> void:
	for f in 400:
		if fmod(e._t + e.phase, Pusher.PERIOD) < 0.1:
			return
		await get_tree().physics_frame


## Waits until a swinging weight has just swept past the walkway: then there is
## over a second before it comes back.
func _wait_for_swing(w: Pendulum) -> void:
	for f in 400:
		if absf(w._angle) > 8.0 and absf(w._angle) < 14.0 and signf(w._angle) == signf(w._speed):
			return
		await get_tree().physics_frame


func _brazier_at(z: DarkZone, c: Vector2i) -> Brazier:
	for b in z.braziers:
		if lv.cell_at(b.global_position) == c:
			return b
	return null


## Lights a brazier from where the player stands: look at it, throw a flare.
func _light(b: Brazier) -> void:
	await _face_toward(b.global_position + Vector3(0, 1.2, 0))
	await _throw("flare", 60)


func _count(prefix: String) -> int:
	var n := 0
	for key: String in lv._batch._xforms:
		if key.begins_with(prefix):
			n += (lv._batch._xforms[key][2] as Array).size()
	return n


func _any_lamp_on() -> bool:
	for l: Light3D in get_tree().get_nodes_in_group("lamp"):
		if l.is_visible_in_tree() and l.light_energy > 0.01:
			return true
	return false


## Freezes a straight strip of ice from the cell `shore` (dry ground) to the
## cell `last`: stand on the newest ice, look at the water just past it, throw.
func _freeze_line(moat: Moat, shore: Vector2i, last: Vector2i) -> void:
	var step := (last - shore).sign()
	for i in 8:
		if moat.is_frozen(last):
			return
		var far := shore
		var c := shore + step
		while moat.is_frozen(c):
			far = c
			c += step
		await _place(far.x, far.y)
		var p := lv.cell_pos(c.x, c.y)
		await _aim_at(Vector3(p.x, Moat.WATER_LEVEL, p.z))
		await _throw("frost", 60)


## Runs a full reaction in the lab UI, answering every stage correctly.
func _brew(id: String, ingredients: Array) -> Dictionary:
	ui.open_lab(id)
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
				_press("Continue")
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
	_decor_checks()
	_skip_checks()
	_speed_checks()
	await _workshop()
	await _great_hall()
	await _forge_and_mine()
	await _cistern()
	await _quarry()
	await _ember_steps()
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
	for r in GameState.REACTIONS:
		var prod := GameState.elements_of(r["products"])
		check(GameState.elements_of(r["reactants"]) == prod and ui.mix_problem(r, r["reactants"]) == "",
			"%s: the reactants bring exactly the kinds of atoms in the products" % r["id"])
		var decoys: Array = r.get("decoys", [])
		var bad := decoys.filter(func(k): return not GameState.ITEMS.has(k) \
			or GameState.elements_of([k]).keys().all(func(el): return prod.has(el)) \
			or ui.mix_problem(r, [r["reactants"][0], k]) == "")
		check(decoys.size() >= 2 and bad.is_empty(),
			"%s: %s are decoys, each with an element that isn't in %s" % [r["id"], ", ".join(decoys), GameState.products_text(r)])
	# The containers: every one in the map says what's in it, and each brewing
	# room hides its reaction's reactants and decoys, nothing else.
	var in_room := {}
	var marked := 0
	for row in lv.rows:
		for col in lv.cols:
			if Stash.NAMES.has(lv.objects[row][col]):
				marked += 1
	for cell: Vector2i in LevelData.STASHES:
		check(Stash.NAMES.has(lv.objects[cell.y][cell.x]), "there's a container at %s" % cell)
		var room := lv.room_of(cell)
		in_room[room] = in_room.get(room, []) + [LevelData.STASHES[cell][0]]
	check(marked == LevelData.STASHES.size(), "every container in the map has something in it (%d)" % marked)
	for room in LevelData.CAULDRONS:
		var r := GameState.reaction_by_id(LevelData.CAULDRONS[room])
		var want: Array = r["reactants"] + r["decoys"]
		var have: Array = in_room.get(room, [])
		want.sort()
		have.sort()
		check(have == want, "%s: hidden in its containers: %s" % [room, ", ".join(have)])
	for n in main.find_children("*", "Cauldron", true, false):
		var k: Cauldron = n
		check(k.reaction_id == LevelData.CAULDRONS.get(lv.room_at(k.global_position), "?"), "the cauldron in the %s makes %s" % [lv.room_at(k.global_position), k.reaction_id])
	for r in GameState.REACTIONS:
		if r.has("model_target"):
			check(GameState.SHAPES.has(r["model_target"]), "the lab can show the real shape of %s" % r["model_target"])
	for f in GameState.SHAPES:
		var n := {}
		for a in GameState.SHAPES[f]["atoms"]:
			n[a[0]] = n.get(a[0], 0) + 1
		check(n == GameState.parse_formula(f), "the shape of %s has exactly its atoms %s" % [f, n])


func _decor_checks() -> void:
	var books := _count("gen/book|")
	check(books > 300, "the bookcases and wall shelves are full of books (%d)" % books)
	var bottles := 0
	for i in Level.FLASK_COLORS.size():
		bottles += _count("gen/flask-%d|" % i)
	check(bottles > 24 and _count("gen/jar|") > 10, "...and potion bottles and jars (%d bottles)" % bottles)
	check(_count("gen/wall-shelf|") >= 4, "wall shelves hang on the walls (%d)" % _count("gen/wall-shelf|"))
	check(_count("gen/tapestry|") >= 8, "tapestries hang high on the walls (%d)" % _count("gen/tapestry|"))
	check(_count("gen/oak|") > 100, "oak beams and posts frame the stone walls (%d)" % _count("gen/oak|"))
	check(_count("retro/wall|marble|") > 50, "the last hall is built of polished marble")
	var marble: StandardMaterial3D = lv._batch.looks["marble"]
	check(marble.albedo_texture.resource_path.ends_with("marble.png") and marble.uv1_world_triplanar,
		"marble walls are white veined marble slabs, nothing like the rough stone ones")
	check(lv.is_slick(47, 8) and lv.is_slick(42, 11) and not lv.is_slick(44, 11) and not lv.is_slick(47, 4),
		"the flooded end of the quarry is marble too, except the rough stone under the walkway")
	check(lv.is_slick(24, 20) and lv.is_slick(26, 24) and not lv.is_slick(33, 17) and not lv.is_slick(23, 20),
		"marble everywhere in the last hall except the rough stone by the ice dam")
	check(lv.is_wall(22, 23) and lv.is_wall(23, 23), "the exit corridor is walled off from the Forge")
	# Everything on a bookcase shelf stays inside the bookcase.
	var shelves: Array = Level._shelves("furniture/bookcaseClosedWide")
	check(shelves.size() == 3, "found the 3 shelves inside the wide bookcase")


## What keeps the game quick on a school iPad.
func _speed_checks() -> void:
	var heavy := []
	var shadows := 0
	for n in main.find_children("*", "CPUParticles3D", true, false):
		var ps := n as CPUParticles3D
		# Every particle draws the whole mesh, even one not alive yet.
		if ps.mesh and ps.mesh.get_faces().size() / 3 > 300:
			heavy.append(ps.get_parent().name)
		if ps.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadows += 1
	check(heavy.is_empty(), "particles are small low-poly bits, not 4,000-triangle spheres %s" % [heavy])
	check(shadows == 0, "particles don't cast the moon's shadow (%d do)" % shadows)
	var casters := 0
	for n in lv.find_children("*", "GeometryInstance3D", true, false):
		if (n as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			casters += 1
	check(lv._batch.casters.has(Level.BLOCK) and not lv._batch.casters.has("gen/book"),
		"only the walls cast the moon's shadow, not every book and bottle (%d things in the castle do)" % casters)


## Walk about the Workshop with the on-screen stick: past the bookcases the
## camera used to snap in to the Mage's head and fling back out again.
func _camera_walk() -> void:
	await _place(4, 30, 0.0)
	var worst := 0.0
	var behind_wall := 0
	for stick: Vector2 in [Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0), Vector2(0, 1), Vector2(0.7, -0.7)]:
		player.touch_move = stick
		var last := player.camera.global_position
		for i in 90:
			await _frames(1)
			var cam := player.camera.global_position
			worst = maxf(worst, cam.distance_to(last))
			last = cam
			var q := PhysicsRayQueryParameters3D.create(player.cam_pivot.global_position, cam, Level.CAMERA_LAYER)
			if not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				behind_wall += 1
		player.touch_move = Vector2.ZERO
		await _frames(20)
	check(worst < 0.6, "walking with the stick, the camera glides along: never jumps (worst %.2f m in a frame)" % worst)
	check(behind_wall == 0, "...and it never ends up behind a wall (%d frames)" % behind_wall)


## The furthest you can get sideways in one go and land `rise` metres higher:
## run, jump, and (with Fizz Boots, if `double`) jump again in mid-air at the
## best moment. Includes some slack: the round bottom of the capsule slides up
## onto a corner, you can still jump just after running off an edge ("coyote
## time"), and the capsule's width at both ends. -1 = too high to reach at all.
func _max_reach(rise: float, double := true) -> float:
	var g := Player.GRAVITY
	var v := Player.JUMP_VELOCITY
	var r := rise - 0.35
	var best := -1.0
	if v * v - 2.0 * g * r >= 0.0:          # one jump
		best = (v + sqrt(v * v - 2.0 * g * r)) / g
	if double:
		for i in 201:
			var t1 := i * (2.0 * v / g) / 200.0   # when the second jump is pressed
			var y1 := v * t1 - 0.5 * g * t1 * t1
			var disc := v * v - 2.0 * g * (r - y1)
			if disc >= 0.0:
				best = maxf(best, t1 + (v + sqrt(disc)) / g)
	if best < 0.0:
		return -1.0
	return (best + Player.COYOTE_TIME) * Player.WALK_SPEED + 0.7


## Gap between two rectangles on the ground (Rect2 in x/z metres).
func _gap(a: Rect2, b: Rect2) -> float:
	var dx := maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
	var dz := maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	return Vector2(dx, dz).length()


## Gap between two places on the ground: a Rect2, or a round one given as
## Vector3(x, z, radius).
func _gap_round(a: Variant, b: Variant) -> float:
	if a is Rect2 and b is Rect2:
		return _gap(a, b)
	if a is Vector3 and b is Vector3:
		return maxf(0.0, Vector2(a.x - b.x, a.y - b.y).length() - a.z - b.z)
	var c: Vector3 = a if a is Vector3 else b
	var r: Rect2 = b if a is Vector3 else a
	var near := Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y))
	return maxf(0.0, near.distance_to(Vector2(c.x, c.y)) - c.z)


## Like a player: run toward `goal` until `stop` metres from it (the edge you
## jump from), then jump and double jump, without stopping in between.
func _leap(goal: Vector3, stop: float) -> void:
	Input.action_press("move_forward")
	for f in 120:
		if _steer(goal) <= stop:
			break
		await get_tree().physics_frame
	await _jump_to_point(goal)


## Is there a wall between two points on the ground?
func _wall_between(a: Vector2, b: Vector2) -> bool:
	var n := int(ceil(a.distance_to(b) / 0.4))
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		var c := lv.cell_at(Vector3(p.x, 0, p.y))
		if lv.is_wall(c.x, c.y):
			return true
	return false


## Nothing you can stand on (furniture, barrels, crates, braziers, cauldrons)
## may be a step up to a 5 m ledge you're meant to reach some other way.
func _skip_checks() -> void:
	var steps := []    # [footprint Rect2, top height, what]
	for cs: CollisionShape3D in lv.prop_shapes:
		var box: BoxShape3D = cs.shape
		var o := cs.global_position
		var half := Vector2(box.size.x, box.size.z).length() / 2.0   # covers a turned box
		steps.append([Rect2(o.x - half, o.z - half, half * 2.0, half * 2.0), o.y + box.size.y / 2.0, "furniture at %s" % lv.cell_at(o)])
	for n in main.find_children("*", "Brazier", true, false):
		var b: Brazier = n
		var rad := 0.62 if b.low else 0.32
		var o := b.global_position
		steps.append([Rect2(o.x - rad, o.z - rad, rad * 2.0, rad * 2.0), o.y + (0.34 if b.low else 1.2), "brazier at %s" % lv.cell_at(o)])
	for n in main.find_children("*", "Cauldron", true, false):
		var o: Vector3 = n.global_position
		steps.append([Rect2(o.x - 0.65, o.z - 0.65, 1.3, 1.3), o.y + 1.2, "cauldron at %s" % lv.cell_at(o)])
	for st: Stash in main.stashes:
		var o := st.global_position
		steps.append([Rect2(o.x - st.half, o.z - st.half, st.half * 2.0, st.half * 2.0), o.y + st.top, "%s at %s" % [st.kind, lv.cell_at(o)]])
	var bad := []
	var tallest := 0.0
	for st in steps:
		var foot: Rect2 = st[0]
		var top: float = st[1]
		var under := lv.cell_at(Vector3(foot.get_center().x, 0, foot.get_center().y))
		tallest = maxf(tallest, top - lv.height(under.x, under.y))
		for r in lv.rows:
			for c in lv.cols:
				var h := lv.height(c, r)
				if lv.is_wall(c, r) or h < 4.9 or h - lv.height(under.x, under.y) <= 4.0:
					continue    # not a high ledge, or one you can reach from the floor here anyway
				var reach := _max_reach(h - top)
				var cell := Rect2(c * Level.CELL, r * Level.CELL, Level.CELL, Level.CELL)
				if reach < 0.0 or _gap(foot, cell) > reach:
					continue
				if _wall_between(foot.get_center(), cell.get_center()):
					continue
				bad.append("%s -> ledge %s" % [st[2], Vector2i(c, r)])
				break
	check(steps.size() > 40 and bad.is_empty(),
		"nothing you can stand on is a step up to a 5 m ledge (%d things checked, tallest %.1f m)%s"
			% [steps.size(), tallest, "" if bad.is_empty() else ": " + ", ".join(bad.slice(0, 6))])
	# The model agrees with what was found by playing: a 1.2 m brazier right by
	# the balcony let you jump up, and the low pan of coals doesn't.
	check(_max_reach(5.0 - 1.2) > 0.8 and _max_reach(5.0 - 0.34) < 0.0,
		"standing on a 1.2 m brazier you could reach a 5 m ledge; on the low pan of coals you can't")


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

	var cauldron: Cauldron = main.find_children("*", "Cauldron", true, false).filter(
		func(k): return lv.room_at(k.global_position) == "Alchemist's Workshop")[0]
	check(cauldron.reaction_id == "water" and cauldron._label.text.contains("H₂O"),
		"the Workshop's cauldron makes water, and says so: %s" % cauldron._label.text.replace("\n", " / "))
	ui.open_lab("water")
	check(_find_label(ui.modal_box, "Makes:  H₂O") and _find_label(ui.modal_box, "satchel is empty"),
		"at the cauldron: it makes H₂O, and the satchel is empty")
	ui.close_modal()
	var stashes := _stashes_in("Alchemist's Workshop")
	var kinds := stashes.map(func(st): return st.kind)
	kinds.sort()
	check(kinds == ["barrel", "chest", "crate", "cupboard"], "the Workshop has a chest, a cupboard, a crate and a barrel: %s" % [kinds])
	var chest: Stash = stashes.filter(func(st): return st.kind == "chest")[0]
	var lid: Node3D = chest._movers[0][0]
	var shut := lid.transform
	check(not chest._item.visible and not GameState.has_item(chest.item_key), "what's in the chest is hidden until you search it")
	check(await _search(chest), "walk up to the chest: \"Search the chest\", press E")
	await _frames(50)
	check(not lid.transform.is_equal_approx(shut) and chest._item.visible and chest._label.visible
		and chest._label.text == GameState.pretty(GameState.item_formula(chest.item_key)),
		"the lid swings open and the %s floats up out of it, with its formula" % chest.item_key)
	check(GameState.has_item(chest.item_key) and _toast().contains("chest"), "...and goes into the satchel (%s)" % _toast().get_slice("\n", 0))
	await _frames(120)
	check(not chest._item.visible and not lid.transform.is_equal_approx(shut) and not chest.is_in_group("interactable"),
		"the chest stays open and can't be searched again")
	await _search_room("Alchemist's Workshop", chest.item_key)
	check(GameState.inventory.size() == 4, "four things found, but water needs only two of them: %s" % [GameState.inventory.keys()])
	await _camera_walk()

	var water := GameState.reaction_by_id("water")
	ui.open_lab("water")
	ui._selected = ["H2"]
	ui._on_mix()
	check(ui._reaction.is_empty() and ui._feedback.text.contains("at least two"), "one ingredient alone does not react")
	ui._selected = ["H2", "N2"]
	ui._on_mix()
	check(ui._reaction.is_empty() and ui._feedback.text.contains("nitrogen (N)") and ui._feedback.text.contains("H₂O"),
		"N₂ can't make water: %s" % ui._feedback.text)
	ui._selected = ["O2", "CO2", "H2"]
	ui._on_mix()
	check(ui._reaction.is_empty() and ui._feedback.text.contains("carbon (C)"), "...nor can CO₂: %s" % ui._feedback.text)
	var missing := ui.mix_problem(water, ["H2", "H2"])
	check(missing.contains("oxygen (O)") and missing.contains("appear"), "without O₂ there's no oxygen to make H₂O: %s" % missing)
	ui.close_modal()
	ui.open_lab("water")
	ui._selected = ["O2", "H2"]
	ui._on_mix()
	ui._model_counts = {"H": 1, "O": 1, "C": 0}
	ui._check_model()
	check(ui._stage_i == 1, "wrong water model (HO) is rejected")
	ui._model_counts = {"H": 2, "O": 1, "C": 0}
	ui._check_model()
	var shape := ui.modal_box.get_node_or_null("Shape") as MoleculeView
	check(shape != null and shape._atoms.size() == 3 and shape._bonds.size() == 2,
		"correct H2O model: the real shape appears, an O with two H bonded to it")
	var h1: Vector3 = shape._atoms[1][1] - shape._atoms[0][1]
	var h2: Vector3 = shape._atoms[2][1] - shape._atoms[0][1]
	check(absf(rad_to_deg(h1.angle_to(h2)) - 104.5) < 1.0 and absf(h1.length() - 0.96) < 0.02,
		"...bent at 104.5°, not in a line (%.1f°)" % rad_to_deg(h1.angle_to(h2)))
	_press("Continue")
	check(ui._stage_i == 2, "...then on to balancing")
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
	check(GameState.inventory.is_empty() and _find_label(ui.modal_box, "N₂ and CO₂ you didn't need"),
		"the decoys are left by the cauldron: the satchel is empty again")
	_press("Continue")
	await _frames(3)
	check(ui.pouch.visible and not GameState.ui_open, "the tool pouch shows on screen")

	var look: Apprentice = player.look
	check(Models.find_first(look, "MeshInstance3D").name.begins_with("Mage") and look.anim.has_animation("Throw"),
		"you play as the Mage, with KayKit's animations")
	check(not main.has_method("auto_target") and not "_marker" in main, "no aim ring, no arc, no lock-on")
	# Potions don't home in, and go the way the Mage faces, not the camera:
	# facing away from the fire, with the camera looking at it, they miss.
	await _place(4, 26, 90.0)
	var d := fire.global_position - player.global_position
	player.yaw = rad_to_deg(atan2(-d.x, -d.z))
	await _throw("water")
	check(not fire.is_open, "facing away from the fire (the camera looking right at it), the potion misses: it goes the way the Mage faces")
	# Facing the fire, with the camera turned well away, they hit.
	await _place(4, 26, 0.0)
	await _aim_at(fire.global_position + Vector3(0, 1.3, 0))
	player.yaw += 70.0
	var t := await _watch_throw("water")
	check(fire.is_open and GameState.flags.get("fire", 0) >= 1, "face the fire and throw (the camera turned away): the water puts it out")
	check(t["held"] >= t["windup"] - 1, "the bottle is in the Mage's hand while it winds up (%d of %d frames)" % [t["held"], t["windup"]])
	check(t["clip"] == "Throw" and absf(t["at"] - Apprentice.THROW_RELEASE) < 0.05,
		"...and flies as the arm whips forward over the shoulder (%.2f s into the throw; the swing peaks at %.2f)" % [t["at"], Apprentice.THROW_RELEASE])
	check(t["from"].distance_to(t["hand"]) < 0.15, "...out of the Mage's hand (%.2f m from it)" % t["from"].distance_to(t["hand"]))
	player.face(0.0)   # the camera back behind the Mage, to walk on through
	check(GameState.potions.has("water"), "potions refill: water is still in the pouch")
	await _hold(["move_forward"], 90)
	check(player.global_position.z < 24 * 2.0, "walk through into the Great Hall (z=%.1f)" % player.global_position.z)




func _great_hall() -> void:
	await _search_room("Great Hall", "KNO3")
	ui.open_lab("fizz")
	ui._selected = ["NaHCO3", "NaCl"]
	ui._on_mix()
	check(ui._reaction.is_empty() and ui._feedback.text.contains("chlorine (Cl)") and ui._feedback.text.contains("the products"),
		"salt can't go into the fizz: %s" % ui._feedback.text)
	ui.close_modal()
	await _place(2, 17, 0.0)
	var r0 := respawns
	await _jump_to(Vector2i(2, 15), false)
	check(not _on(Vector2i(2, 15), 2.5) and respawns > r0, "one jump cannot reach the first pillar: you fall into the chasm")

	var r := await _brew("fizz", ["NaHCO3", "CH3COOH"])
	check(r.get("id", "") == "fizz" and GameState.has_ability("double_jump"), "the fizz reaction gives Fizz Boots (double jump)")
	check(GameState.potions == ["water"], "Fizz Boots are worn, not thrown")
	check(GameState.inventory.is_empty(), "the salt is left behind too")
	var saltpeter: Stash = _stashes_in("Great Hall").filter(func(st): return st.item_key == "KNO3")[0]
	await _search(saltpeter)
	check(not GameState.has_item("KNO3") and _toast().contains("already brewed"),
		"a container searched after brewing: you see what's in it, and leave it (%s)" % _toast())
	ui.open_lab("fizz")
	check(_find_label(ui.modal_box, "already brewed"), "the Great Hall's cauldron is done with")
	ui.close_modal()

	# The Broken Stair: a pillar, then two flying books.
	var lift: FlyingBook = main.books[0]
	var glide: FlyingBook = main.books[1]
	var a := glide.global_position
	var b := lift.global_position
	var flap: float = lift._left.rotation.z
	var spreads: Array[float] = []
	var rocked := 0.0
	for f in 140:     # a whole fan-out and back (about 2.1 s)
		spreads.append(lift.page_spread())
		rocked = maxf(rocked, absf(lift._left.rotation.z - flap))
		await get_tree().physics_frame
	check(glide.global_position.distance_to(a) + lift.global_position.distance_to(b) > 0.3 and rocked > 0.01,
		"the flying books move, their covers rocking a little at the spine")
	var under := true
	for pg: Node3D in lift._pages:
		var cover: Node3D = lift._covers[0 if pg.get_meta("side") < 0.0 else 1]
		under = under and pg.get_child(0).global_position.y < cover.global_position.y - 0.02
	check(under and lift._pages.size() >= 8, "the books fly cover-up, with a stack of page sheets underneath")
	check(spreads.max() - spreads.min() > 2.0 and spreads.max() < 20.0,
		"the sheets fan apart a little and close again (%.0f-%.0f degrees), no flapping pages" % [spreads.min(), spreads.max()])
	await _place(2, 17, 0.0)
	await _jump_to(Vector2i(2, 15))
	check(_on(Vector2i(2, 15), 2.5), "a double jump reaches the first pillar")
	for f in 400:
		if lift.position_in(0.7).y < 2.6:
			break
		await get_tree().physics_frame
	var ok := await _jump_onto_book(lift)
	check(ok, "hop onto the book that flies up and down")
	for f in 1200:
		if lift.global_position.y > 6.0 and glide.position_in(0.8).x < 10.5:
			break
		await get_tree().physics_frame
	check(player.global_position.y > 5.8 and player.floor_body == lift, "ride the book up (y=%.1f)" % player.global_position.y)
	ok = await _jump_onto_book(glide)
	check(ok, "leap across to the book gliding toward the gallery")
	for f in 600:
		if glide.global_position.x > 15.2:
			break
		await get_tree().physics_frame
	await _jump_to(Vector2i(10, 12))
	check(_on(Vector2i(10, 12), 5.0), "from the gliding book, jump to the gallery (y=%.2f)" % player.global_position.y)

	await _search_room("The Broken Stair")
	r = await _brew("heat", ["Fe", "O2"])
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
	await _aim_at(ice.global_position + Vector3(0, 1.3, 0))
	await _throw("water")
	check(not ice.is_open and _toast() != "", "water does not melt ice (and the game explains why)")
	await _throw("heat")
	check(ice.is_open and GameState.flags.get("ice", 0) >= 1, "an exothermic heat potion melts the ice")
	await _hold(["move_forward"], 120)
	check(lv.room_at(player.global_position) == "Forge", "walk through into the Forge")


func _forge_and_mine() -> void:
	await _search_room("Forge")
	var r := await _brew("flare", ["Mg", "O2"])
	check(r.get("id", "") == "flare" and "flare" in GameState.potions, "burning magnesium makes the Flare Potion")

	var mine := _zone("Dark Mine")
	check(mine.braziers.size() == 5, "the Dark Mine has 5 braziers")
	await _place(20, 17, 0.0)
	await _walk_to(Vector2i(20, 15))
	await _frames(60)
	check(lv.room_at(player.global_position) == "Dark Mine" and main._dark > 0.9, "the Dark Mine is pitch dark")
	check(not _any_lamp_on(), "lamps outside are dimmed to nothing so no light leaks in")
	var r0 := respawns
	await _place(24, 14, -90.0)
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
	check(mine.lit_count() == 0, "a heat potion does not light anything")
	# A flare on the floor: a few seconds of light, then dark again.
	player.pitch = -45.0
	await _throw("flare", 50)
	check(main._flares.size() == 1 and main._dark < 0.3, "a flare on the floor lights up the dark (dark=%.2f)" % main._dark)
	await _frames(240)
	check(main._dark > 0.9 and mine.lit_count() == 0, "...for only a few seconds, and lights no brazier")
	# A flare right on a brazier lights it for good.
	await _light(_brazier_at(mine, Vector2i(19, 14)))
	check(mine.lit_count() == 1 and _brazier_at(mine, Vector2i(19, 14)).lit, "a flare thrown at a brazier lights it")
	await _place(19, 13, 0.0)
	await _frames(60)
	check(main._dark < 0.3 and main.is_safe_spot(player.global_position), "it stays light around the burning brazier (dark=%.2f)" % main._dark)
	await _place(23, 14, -90.0)
	await _light(_brazier_at(mine, Vector2i(26, 14)))
	# The passage to the third brazier is frozen shut: heat from the Great Hall.
	var mine_ice := _gate_at(22, 12)
	check(mine_ice != null and mine_ice.kind == "I", "a wall of ice blocks the passage to one brazier")
	await _place(22, 13, 0.0)
	await _light(_brazier_at(mine, Vector2i(22, 8)))
	check(mine.lit_count() == 2, "a flare can't get through the ice to the brazier")
	await _aim_at(mine_ice.global_position + Vector3(0, 1.3, 0))
	await _throw("heat")
	check(mine_ice.is_open, "a heat potion melts the ice in the dark mine (an earlier potion)")
	await _walk_to(Vector2i(22, 12))
	await _light(_brazier_at(mine, Vector2i(22, 8)))
	check(mine.lit_count() == 3 and not mine.lit, "3 of 5 braziers burn; the rest of the mine is still dark")
	check(ui.objective().contains("3/5"), "the goal counts the braziers: %s" % ui.objective())

	# Stone rams shove you into the chasm beside them.
	var rams: Array = main.pushers
	check(rams.size() == 3, "three stone rams guard the west passage")
	var ram: Pusher = rams[2]
	for f in 400:
		var t := fmod(ram._t + ram.phase, Pusher.PERIOD)
		if t > Pusher.REST - 0.45 and t < Pusher.REST - 0.35:
			break
		await get_tree().physics_frame
	r0 = respawns
	await _place(16, 12, 0.0)
	for f in 90:
		if respawns > r0:
			break
		await get_tree().physics_frame
	check(respawns > r0, "a stone ram shoves you into the chasm")
	check(main.is_safe_spot(GameState.checkpoint), "...and you come back where a brazier lights the way")
	# Time the dash between rams.
	await _place(16, 13, 0.0)
	r0 = respawns
	for i in [2, 1, 0]:
		var e: Pusher = rams[i]
		await _wait_for_ram(e)
		await _walk_to(lv.cell_at(e.global_position) + Vector2i(0, -1))
	await _walk_to(Vector2i(16, 4))
	check(respawns == r0 and lv.cell_at(player.global_position) == Vector2i(16, 4), "dash past the rams while they are pulled back")
	await _light(_brazier_at(mine, Vector2i(16, 2)))

	# Swinging weights over the bridge.
	var swings: Array = main.pendulums
	check(swings.size() == 3, "three weights swing over the bridge")
	r0 = respawns
	await _place(21, 4, -90.0)
	for f in 300:
		if respawns > r0:
			break
		await get_tree().physics_frame
	check(respawns > r0, "a swinging weight knocks you off the bridge")
	await _place(20, 4, -90.0)
	r0 = respawns
	for w: Pendulum in swings:
		await _wait_for_swing(w)
		await _walk_to(lv.cell_at(w.global_position) + Vector2i(1, 0))
	await _walk_to(Vector2i(29, 4))
	check(respawns == r0 and lv.cell_at(player.global_position) == Vector2i(29, 4), "run under the weights between swings")
	# The iron gate out of the mine stays shut until every brazier burns.
	var gate: Portcullis = main.gates[0]
	check(gate.zone == mine and not gate.is_open and gate._plaque.text.contains("4 / 5"), "the iron gate is shut: 4 of 5 braziers lit")
	await _place(29, 4, -90.0)
	await _hold(["move_forward"], 60)
	check(player.global_position.x < 30 * 2.0 + 0.6, "the iron gate blocks the way out (x=%.1f)" % player.global_position.x)
	await _place(29, 4, 0.0)
	await _light(_brazier_at(mine, Vector2i(29, 2)))
	check(mine.lit and GameState.flags.has("dark"), "with all 5 braziers burning, the whole mine is lit")
	await _frames(130)
	check(gate.is_open, "...and the iron gate grinds open")
	await _frames(60)
	check(main._dark < 0.05 and _any_lamp_on(), "once lit, the mine is no longer dark")
	var ok := await _walk_to(Vector2i(31, 4))
	check(ok and lv.room_at(player.global_position) == "Frozen Cistern", "out of the mine into the Frozen Cistern")


func _cistern() -> void:
	var store: Stash = _stashes_in("Frozen Cistern").filter(func(st): return lv.cell_at(st.global_position) == Vector2i(31, 9))[0]
	for st: Stash in _stashes_in("Frozen Cistern"):
		if st != store:
			check(await _search(st), "search the %s in the cistern: %s" % [st.kind, st.item_key])
	# The Ba(OH)2 is in a storeroom on fire: water from the Workshop puts it out.
	var store_fire := _gate_at(32, 8)
	check(store_fire != null and store_fire.kind == "F", "a wall of fire blocks the cistern's storeroom")
	await _place(32, 6, 180.0)
	await _hold(["move_forward"], 70)
	check(player.global_position.z < 8 * 2.0 + 0.6, "the fire blocks the storeroom (z=%.1f)" % player.global_position.z)
	await _place(32, 6, 180.0)
	await _aim_at(store_fire.global_position + Vector3(0, 1.3, 0))
	await _throw("water")
	check(store_fire.is_open and GameState.flags.get("fire", 0) >= 2, "water puts out the storeroom fire (an earlier potion)")
	var ok := await _walk_to(Vector2i(32, 9))
	check(ok and not store.opened, "walk into the storeroom: there's a cupboard")
	ok = await _search(store)
	check(ok and GameState.has_item("Ba(OH)2"), "search it: barium hydroxide")
	var r := await _brew("frost", ["Ba(OH)2", "NH4Cl"])
	check(r.get("id", "") == "frost" and "frost" in GameState.potions, "an endothermic reaction makes the Frost Potion")
	var r0 := respawns
	await _place(33, 5, -90.0)
	await _hold(["move_forward"], 50)
	await _frames(20)
	check(respawns > r0, "the water is too deep and cold to wade through")
	var moat := _moat_at(Vector2i(34, 5))
	await _place(33, 5, -90.0)
	await _throw("heat", 90)
	check(moat.frozen.is_empty(), "a heat potion does not freeze water")
	await _aim_at(Vector3(69.0, Moat.WATER_LEVEL, 11.0))
	await _throw("frost", 60)
	check(moat.is_frozen(Vector2i(34, 5)), "a frost potion freezes the water into ice")
	var tops := []
	for body: Node in moat.frozen.values():
		for m in body.get_children():
			if m is MeshInstance3D:
				tops.append(((m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()).end.y)
	check(tops.max() < Moat.ICE_TOP + 0.01, "the ice is one flat sheet: nothing sticks up out of it (%.3f)" % tops.max())
	await _freeze_line(moat, Vector2i(33, 5), Vector2i(38, 5))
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
	ok = await _walk_to(Vector2i(40, 5), 400)
	check(ok and lv.room_at(player.global_position) == "Chalk Quarry", "slide across the ice into the Chalk Quarry")


func _quarry() -> void:
	await _search_room("Chalk Quarry")
	var r := await _brew("stone", ["CaCl2", "Na2CO3"])
	check(r.get("id", "") == "stone" and "stone" in GameState.potions, "two clear liquids make a solid precipitate: the Chalk Potion")
	var flood := _moat_at(Vector2i(44, 9))
	check(flood != null and not flood.dry and flood.cells.size() == 28, "the far end of the quarry is flooded")

	# Chalk goes exactly where you aim. On the floor it just splats.
	await _place(44, 3, 180.0)
	await _aim_at(lv.cell_pos(43, 6))
	await _throw("stone", 90)
	check(_ledges().is_empty() and _toast().contains("floor"), "chalk on the floor just splats: it needs a wall")
	# Four ledges on the rough east wall: only the newest three stay.
	await _place(45, 4, -90.0)
	for row in [2, 3, 4, 5]:
		await _aim_at(Vector3(94.0, 2.0, row * 2.0 + 1.0))
		await _throw("stone", 70)
	check(_ledges().size() == 3, "only the newest %d chalk ledges stay (%d)" % [main.MAX_CHALK, _ledges().size()])
	await _aim_at(Vector3(94.0, 2.2, 11.0))
	await _throw("stone", 70)
	var near := _ledges().filter(func(b): return (b as Node3D).global_position.distance_to(Vector3(94, 2, 11)) < 2.0)
	check(near.size() == 1, "a new ledge replaces an old one in the same spot")
	# By the flood the walls are polished marble.
	var n := _ledges().size()
	await _place(45, 6, -90.0)
	await _aim_at(Vector3(94.0, 2.0, 15.0))
	await _throw("stone", 70)
	check(_ledges().size() == n and _toast().contains("marble"), "chalk slides off the marble walls by the flood")

	# The rough stone under the walkway takes a ledge, but from the shore it's
	# too far away to jump to.
	await _place(44, 6, 180.0)
	var off := await _aim_at(Vector3(89.0, 2.4, 22.0))
	await _throw("stone", 90)
	var ledge: ChalkLedge = main._chalk.back()
	check(off < 0.5 and is_instance_valid(ledge) and absf(ledge.top() - 2.4) < 0.4,
		"chalk hardens into a ledge where you aimed, on the rough stone (top %.2f m)" % ledge.top())
	var r0 := respawns
	await _place(44, 6, 180.0)
	await _jump_to_point(Vector3(89.0, 2.4, 21.5))
	check(respawns > r0 and player.floor_body != ledge, "but from the shore it's too far to jump to: splash")
	# Frost from the Cistern: a path of ice across the flood, then climb.
	await _freeze_line(flood, Vector2i(44, 6), Vector2i(44, 10))
	check(flood.is_frozen(Vector2i(44, 10)), "freeze a path across the flooded quarry (an earlier potion)")
	await _place(44, 8, 180.0)
	await _jump_to(Vector2i(44, 10))
	check(player.floor_body == ledge, "from the ice, jump onto the chalk ledge (y=%.2f)" % player.global_position.y)
	await _jump_to(Vector2i(44, 11))
	check(_on(Vector2i(44, 11), 5.0), "from the ledge, a double jump reaches the high walkway (y=%.2f)" % player.global_position.y)
	await _walk_to(Vector2i(44, 15))
	await _walk_to(Vector2i(44, 17))
	check(lv.room_at(player.global_position) == "The Ember Steps" and _on(Vector2i(44, 17), 5.0),
		"along the walkway into the Hall of Elements, high over the Ember Steps")


func _final_hall() -> void:
	var basin: Moat = main.dam.basin
	check(basin != null and basin.dry, "the big basin in the Hall of Elements is empty")
	# The basin is dry: nothing to freeze, and you can't cross it.
	await _place(34, 24, 90.0)
	await _aim_at(Vector3(62.0, Level.WATER_BED, 49.0))
	await _throw("frost", 90)
	check(basin.frozen.is_empty() and _toast().contains("empty"), "frost does nothing in the empty basin")
	await _place(34, 24, 90.0)
	var r0 := respawns
	await _hold(["move_forward"], 60)
	await _frames(30)
	check(respawns > r0, "drop into the deep empty basin and you have to start again")
	# The ice dam is up on the ledge, out of reach of a throw from the floor.
	await _place(35, 18, 0.0)
	await _aim_at(main.dam.global_position + Vector3(0, 1.3, 0))
	await _throw("heat", 100)
	check(not main.dam.is_melted, "a potion thrown from the floor can't reach the ice dam")
	# 1) Chalk on the rough stone, 2) climb to the dam.
	await _place(35, 17, 90.0)
	await _aim_at(Vector3(68.0, 2.4, 35.0))
	await _throw("stone", 90)
	var ledge: ChalkLedge = main._chalk.back()
	check(is_instance_valid(ledge) and _toast().find("marble") < 0 and absf(ledge.global_position.x - 68.0) < 0.2,
		"chalk sticks to the rough stone below the dam")
	await _place(35, 17, 90.0)
	await _jump_to_point(Vector3(68.7, 2.4, 35.0))
	check(player.floor_body == ledge, "climb onto the chalk ledge")
	await _jump_to_point(Vector3(66.5, 5.0, 35.5))
	check(player.global_position.y > 4.8 and lv.cell_at(player.global_position).y == 17, "double jump up to the ice dam")
	# 3) Heat melts the dam: water fills the basin.
	await _aim_at(main.dam.global_position + Vector3(0, 1.3, 0))
	await _throw("water", 60)
	check(not main.dam.is_melted, "water doesn't melt the dam")
	await _throw("heat", 60)
	check(main.dam.is_melted and GameState.flags.has("dam"), "the heat potion melts the ice dam")
	await _frames(420)
	check(not basin.dry, "the water pours out and fills the basin")
	# 4) Frost: an ice path to the island.
	await _place(34, 24, 90.0)
	await _freeze_line(basin, Vector2i(34, 24), Vector2i(29, 24))
	check(basin.is_frozen(Vector2i(29, 24)), "freeze a path of ice to the island")
	await _place(34, 24, 90.0)
	var ok := await _walk_to(Vector2i(28, 24), 400)
	check(ok, "slide over the ice to the island")
	await _jump_to(Vector2i(26, 24))
	check(player.global_position.y < 4.0, "the balcony is too high to jump to")
	# The coals sit in a low pan on the grate: it's no step up to the balcony.
	player.global_position = main.vent.brazier.global_position + Vector3(0, 0.5, 0)
	player.velocity = Vector3.ZERO
	await _frames(15)
	check(player.is_on_floor() and player.global_position.y > 0.25 and player.global_position.y < 0.5,
		"the coals sit in a low pan (you can stand on it: y=%.2f)" % player.global_position.y)
	await _jump_to(Vector2i(26, 24))
	check(player.global_position.y < 4.0, "...but even from the pan the balcony is out of reach")
	await _place(28, 24, 90.0)
	var n := _ledges().size()
	await _aim_at(Vector3(54.0, 2.0, 49.0))
	await _throw("stone", 80)
	check(_ledges().size() == n, "and its marble wall won't take a chalk ledge")
	# 5) Flare lights the coals, 6) water on the hot coals makes steam.
	var top: Vector3 = main.vent.brazier.global_position + Vector3(0, main.vent.brazier.coal_y, 0)
	player.global_position = main.vent.global_position + Vector3(1.5, 0.1, 0)
	player.face(90.0)
	player.pitch = -18.0
	await _frames(10)
	await _aim_at(top)
	await _throw("water", 60)
	check(main.vent.steaming <= 0.0 and _toast().contains("cold"), "water on cold coals just drips through")
	await _face_toward(top)
	await _throw("flare", 60)
	check(main.vent.brazier.lit, "a flare lights the coals under the grate")
	await _face_toward(top)
	await _throw("water", 30)
	check(main.vent.steaming > 0.0 and GameState.flags.has("steam"), "water on the hot coals boils into steam")
	for f in 240:
		if player.global_position.y > 6.0:
			break
		await get_tree().physics_frame
	check(player.global_position.y > 6.0, "the rising steam carries you up (y=%.1f)" % player.global_position.y)
	await _walk_to(Vector2i(25, 24), 200)
	await _frames(30)
	check(_on(Vector2i(25, 24), 5.0), "step off the steam onto the balcony")
	check(GameState.flags.has("fire") and GameState.flags.has("ice") and GameState.flags.has("dark") \
		and GameState.flags.has("chalk") and GameState.flags.has("dam") and GameState.flags.has("steam"),
		"every potion was needed on the way")

	# The riddle door
	await _place(25, 24, 90.0)
	await _hold(["move_forward"], 40)
	check(player.global_position.x > 24 * 2.0 + 1.0, "the riddle door is shut (x=%.1f)" % player.global_position.x)
	await _use(25, 24, 90.0)
	check(GameState.ui_open, "the riddle door asks its riddles")
	for i in GameState.RIDDLE_COUNT:
		# Answer wrong first: it doesn't count, the buttons lock, and a
		# different riddle comes up (no second guess at the same one).
		var rd: Dictionary = ui._riddle
		_press("Physical change" if rd["chemical"] else "Chemical change")
		var right_btn := _find_button(ui.modal_box, "Chemical change" if rd["chemical"] else "Physical change")
		check(right_btn.disabled and not _find_button(ui.modal_box, "Next").is_visible_in_tree() \
			and _find_button(ui.modal_box, "Try a different riddle").is_visible_in_tree() and ui._riddle_right == i,
			"riddle %d: a wrong answer doesn't count, and you can't just pick the other answer" % (i + 1))
		_press("Try a different riddle")
		check(ui._riddle != rd, "riddle %d: a different riddle comes up instead" % (i + 1))
		rd = ui._riddle
		_press("Chemical change" if rd["chemical"] else "Physical change")
		_press("Next")
	check(ui._riddle_right == GameState.RIDDLE_COUNT, "%d right answers open the door" % GameState.RIDDLE_COUNT)
	_press("Continue")
	await _frames(100)
	check(ui.objective().contains("escape"), "the goal is now to escape (%s)" % ui.objective())
	await _place(25, 24, 90.0)
	await _walk_to(Vector2i(22, 24), 200)
	await _frames(10)
	check(main._won, "walked through the riddle door and escaped the castle!")
	print("Completed reactions: ", GameState.completed, "  potions thrown: ", GameState.stats["throws"])


## The start of the Hall of Elements: off the end of the quarry walkway, down
## onto a little floor, and across a pit of embers on three burning stones to
## the strip of floor along the empty basin.
func _ember_steps() -> void:
	var steps: Array = main.fire_steps
	check(steps.size() == 3 and steps.all(func(st: FireStep): return st.burning),
		"the Ember Steps: three burning stones over a pit of embers")
	check(ui.objective().contains("Ember Steps") and ui.objective().contains("0/3"),
		"the goal is to cross the Ember Steps (%s)" % ui.objective())
	await _walk_to(Vector2i(45, 17))
	await _walk_to(Vector2i(45, 19), 200)
	await _frames(30)
	check(_on(Vector2i(45, 19), 0.0) and lv.room_at(player.global_position) == "The Ember Steps",
		"drop down off the walkway onto the floor by the pit")
	for st: FireStep in steps:
		check(st.global_position.y < 0.3 and lv.room_at(st.global_position) == "The Ember Steps",
			"a stone stands in the pit, its top level with the floor")

	# Every burning stone has to be put out on the way across: you can't jump
	# past one, from the floor, the end of the walkway or the stone before it.
	var places := {"floor": [Rect2(90, 36, 4, 6), 0.0], "floor corner": [Rect2(92, 34, 2, 2), 0.0],
		"walkway end": [Rect2(86, 34, 6, 2), 5.0], "basin side": [Rect2(68, 34, 2, 30), 0.0],
		"basin side top": [Rect2(70, 34, 2, 8), 0.0]}
	for i in steps.size():   # round stones: Vector3(x, z, radius)
		var p: Vector3 = steps[i].global_position
		places["stone %d" % (i + 1)] = [Vector3(p.x, p.z, FireStep.RADIUS), p.y]
	var can_reach := func(skip: String) -> bool:
		var seen := {"floor": true, "floor corner": true, "walkway end": true}
		var todo := seen.keys()
		while not todo.is_empty():
			var a: String = todo.pop_back()
			for b: String in places:
				if seen.has(b) or b == skip:
					continue
				var reach := _max_reach(places[b][1] - places[a][1])
				if reach >= 0.0 and _gap_round(places[a][0], places[b][0]) <= reach:
					seen[b] = true
					todo.append(b)
		return seen.has("basin side") or seen.has("basin side top")
	check(can_reach.call(""), "you can get across on the stones")
	var needed := true
	for i in steps.size():
		needed = needed and not can_reach.call("stone %d" % (i + 1))
	check(needed, "...and every burning stone is on the only way across (you can't jump past one)")
	var hops := ["floor", "stone 1", "stone 2", "stone 3"]
	var all_double := true
	for i in 3:
		var g := _gap_round(places[hops[i]][0], places[hops[i + 1]][0])
		all_double = all_double and g > _max_reach(0.0, false) and g < _max_reach(0.0) - 2.0
	check(all_double, "each hop onto a stone takes a double jump, with room to spare")
	# The walls are marble, so chalk can't make a way round.
	await _place(45, 20, 180.0)
	var n := _ledges().size()
	await _aim_at(Vector3(94.0, 2.0, 46.0))
	await _throw("stone", 80)
	check(_ledges().size() == n and _toast().contains("marble"), "the walls are marble: no chalk ledges round the fire")

	# Jump onto a burning stone and the fire throws you off.
	var a: FireStep = steps[0]
	await _place(45, 20, 180.0)
	var r0 := respawns
	await _jump_to_point(a.global_position)
	await _frames(60)
	check(a.burning and player.floor_body != a and (respawns > r0 or _toast().contains("FIRE")),
		"jump onto a burning stone and the fire throws you off")
	# The wrong potions don't help; water does.
	await _place(45, 20, 180.0)
	await _aim_at(a.global_position + Vector3(0, 0.1, 0))
	await _throw("heat", 60)
	check(a.burning and _toast().contains("hotter"), "a heat potion only makes the fire burn hotter")
	await _throw("frost", 60)
	check(a.burning, "frost crystals just sizzle away on the fire")
	await _throw("water", 60)
	check(not a.burning and _toast().contains("absorbs thermal energy"), "water puts the burning stone out")
	check(ui.objective().contains("1/3"), "the goal counts the stones put out (%s)" % ui.objective())
	# Across, putting each fire out from the stone before it. Run to the edge,
	# then jump and double jump straight away (no need to wait for the top of
	# the first jump: the hops aren't as far as the longest double jump).
	await _leap(a.global_position, _gap_round(places["floor"][0], places["stone 1"][0]) + FireStep.RADIUS + 0.4)
	check(player.floor_body == a, "double jump onto the first stone")
	for i in [1, 2]:
		var st: FireStep = steps[i]
		await _aim_at(st.global_position + Vector3(0, 0.1, 0))
		await _throw("water", 60)
		check(not st.burning, "put out stone %d from the one before it" % (i + 1))
		await _leap(st.global_position, _gap_round(places["stone %d" % i][0], places["stone %d" % (i + 1)][0]) + FireStep.RADIUS + 0.4)
		check(player.floor_body == st, "double jump across to stone %d (%s)" % [i + 1, player.global_position])
	check(ui.objective().contains("Ember Steps") and not ui.objective().contains("water"),
		"every fire is out: now jump across (%s)" % ui.objective())
	await _jump_to(Vector2i(34, 27))
	await _frames(20)
	check(_on(Vector2i(34, 27), 0.0) and GameState.flags.has("crossed"),
		"jump down onto the floor along the basin: across the Ember Steps")
	check(lv.room_at(player.global_position) == "Hall of Elements" and ui.objective().contains("dam"),
		"next, the ice dam (%s)" % ui.objective())
