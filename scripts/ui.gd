class_name GameUI
extends CanvasLayer
## HUD, messages, the alchemy lab, the riddle door, and intro / win / spellbook screens.

signal restart_requested
signal start_requested
signal riddles_solved
signal throw_requested

var root: Control
var satchel_label: RichTextLabel
var prompt_label: Label
var room_label: Label
var toast_panel: PanelContainer
var toast_label: Label
var toast_timer := 0.0
var room_timer := 0.0
var dim: ColorRect
var modal: PanelContainer
var modal_box: VBoxContainer
var modal_scroll: ScrollContainer   # long pages (e.g. a full spellbook) scroll
var touch: TouchControls
var pouch: PotionPouch
var tip_label: Label
var tip_timer := 0.0
var use_touch_text := false

# Lab state
var _selected: Array = []
var _reaction: Dictionary = {}
var _target: Dictionary = {}    # what the open cauldron makes
var _stages: Array = []
var _stage_i := 0
var _coeffs: Array = []
var _hints := 0
var _coeff_labels: Array = []
var _atom_grid: GridContainer
var _feedback: Label
var _model_counts: Dictionary = {}
var _model_canvas: MoleculeView
var _question_queue: Array = []
var _thermo_value := 20.0
var _thermo_canvas: Control
var _locked := false     # modal that must not be closed with Esc

# Riddle state
var _riddles: Array = []        # riddles still to ask, in order (a missed one goes to the back)
var _riddle: Dictionary = {}    # the riddle on screen
var _riddle_right := 0          # correct answers so far


func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)

	touch = TouchControls.new()
	root.add_child(touch)
	pouch = PotionPouch.new()
	root.add_child(pouch)
	touch.pouch = pouch
	pouch.picked.connect(func(_id): show_potion_tip())

	var sp := PanelContainer.new()
	sp.position = Vector2(16, 16)
	sp.custom_minimum_size = Vector2(340, 0)
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sp)
	satchel_label = RichTextLabel.new()
	satchel_label.bbcode_enabled = true
	satchel_label.fit_content = true
	satchel_label.scroll_active = false
	satchel_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	satchel_label.add_theme_font_size_override("normal_font_size", 19)
	satchel_label.add_theme_font_size_override("bold_font_size", 21)
	sp.add_child(satchel_label)

	var book_btn := Button.new()
	book_btn.text = "Spellbook"
	book_btn.anchor_left = 1.0
	book_btn.anchor_right = 1.0
	book_btn.offset_left = -190
	book_btn.offset_right = -16
	book_btn.offset_top = 16
	book_btn.offset_bottom = 70
	book_btn.focus_mode = Control.FOCUS_NONE
	book_btn.pressed.connect(show_book)
	root.add_child(book_btn)

	room_label = _hud_label(34, Color(1, 0.85, 0.5))
	room_label.anchor_top = 0.0
	room_label.offset_top = 20
	room_label.offset_bottom = 70

	prompt_label = _hud_label(26, Color(1, 0.9, 0.5))
	prompt_label.anchor_top = 1.0
	prompt_label.anchor_bottom = 1.0
	prompt_label.offset_top = -250
	prompt_label.offset_bottom = -210

	tip_label = _hud_label(20, Color(0.95, 0.92, 1.0))
	tip_label.anchor_top = 1.0
	tip_label.anchor_bottom = 1.0
	tip_label.offset_top = -205
	tip_label.offset_bottom = -135
	tip_label.offset_left = 220
	tip_label.offset_right = -220
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_label.add_theme_constant_override("outline_size", 8)

	toast_panel = PanelContainer.new()
	toast_panel.anchor_left = 0.5
	toast_panel.anchor_right = 0.5
	toast_panel.offset_left = -340
	toast_panel.offset_right = 340
	toast_panel.offset_top = 80
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.visible = false
	root.add_child(toast_panel)
	toast_label = Label.new()
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.custom_minimum_size = Vector2(640, 0)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_panel.add_child(toast_label)

	dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	root.add_child(dim)
	var scroll_holder := CenterContainer.new()
	scroll_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(scroll_holder)
	modal = PanelContainer.new()
	modal.custom_minimum_size = Vector2(940, 0)
	modal.visible = false
	scroll_holder.add_child(modal)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	modal.add_child(margin)
	modal_scroll = ScrollContainer.new()
	modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(modal_scroll)
	modal_box = VBoxContainer.new()
	modal_box.add_theme_constant_override("separation", 12)
	modal_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_scroll.add_child(modal_box)
	modal_box.minimum_size_changed.connect(_fit_modal)
	get_viewport().size_changed.connect(_fit_modal)

	GameState.inventory_changed.connect(refresh_satchel)
	GameState.toast.connect(show_toast)
	refresh_satchel()


func _hud_label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	return l


func _process(delta: float) -> void:
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_panel.visible = false
	if room_timer > 0.0:
		room_timer -= delta
		room_label.modulate.a = clampf(room_timer, 0.0, 1.0)
	if tip_timer > 0.0:
		tip_timer -= delta
		tip_label.modulate.a = clampf(tip_timer, 0.0, 1.0)
	pouch.visible = not GameState.potions.is_empty() and not GameState.ui_open
	touch.visible = touch.enabled and not GameState.ui_open
	use_touch_text = touch.enabled


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and modal.visible and not _locked:
		close_modal()


# ================================================================ HUD

func refresh_satchel() -> void:
	var t := "[b]Satchel[/b]\n"
	if GameState.inventory.is_empty():
		t += "[color=#aaa](empty: search chests, cupboards, crates and barrels)[/color]\n"
	for key in GameState.inventory:
		var c: Color = GameState.ITEMS[key]["color"] if GameState.ITEMS.has(key) else Color.WHITE
		var n: int = GameState.inventory[key]
		t += "[color=#%s]●[/color] %s  [color=#bbb]%s%s[/color]\n" % [c.to_html(false),
			GameState.pretty(GameState.item_formula(key)), GameState.item_name(key), (" ×%d" % n) if n > 1 else ""]
	if GameState.has_ability("double_jump"):
		t += "[color=#9ef]★ Fizz Boots: jump again in mid-air![/color]\n"
	t += "[color=#e8c870]Goal: %s[/color]" % objective()
	satchel_label.text = t
	if pouch:
		pouch.refresh()


func objective() -> String:
	var done: Array = GameState.completed
	var f: Dictionary = GameState.flags
	var v: Dictionary = GameState.visited
	if not "water" in done:
		return "search the Workshop for the reactants that make H₂O, then brew at the cauldron"
	if f.get("fire", 0) < 1:
		return "throw your water flask at the wall of fire"
	if not "fizz" in done:
		return "brew %s in the Great Hall: it helps you jump" % _makes("fizz")
	if not "heat" in done:
		return "ride the flying books up the Broken Stair to the gallery"
	if f.get("ice", 0) < 1:
		return "melt the wall of ice with a potion that RELEASES heat"
	if not "flare" in done:
		return "brew %s in the Forge" % _makes("flare")
	if not f.has("dark"):
		return "find and light all 5 braziers in the Dark Mine to open its iron gate (%d/5 lit)" % f.get("braziers", 0)
	if not v.has("Frozen Cistern"):
		return "go through the iron gate into the Frozen Cistern"
	if not "frost" in done:
		if f.get("fire", 0) < 2:
			return "brew %s in the Frozen Cistern (one reactant is in the burning storeroom)" % _makes("frost")
		return "brew %s in the Frozen Cistern" % _makes("frost")
	if not v.has("Chalk Quarry"):
		return "freeze the water into ice and slide across"
	if not "stone" in done:
		return "brew %s in the Chalk Quarry" % _makes("stone")
	if not v.has("The Ember Steps") and not v.has("Hall of Elements"):
		return "freeze a path over the flooded quarry, chalk the ROUGH stone under the walkway, then climb"
	if not f.has("crossed"):
		var burning := LevelData.FIRE_STEPS.filter(func(st): return st[1]).size()
		if f.get("embers", 0) < burning:
			return "cross the Ember Steps: put out the burning stones with water (%d/%d), then double jump from stone to stone" \
				% [f.get("embers", 0), burning]
		return "double jump across the Ember Steps to the floor by the basin"
	if not f.has("dam"):
		return "climb to the ice dam (chalk sticks to the ROUGH stone) and melt it"
	if not f.has("steam"):
		return "freeze a path to the island, light the grate's coals, then pour on water"
	if not f.has("riddles"):
		return "ride the steam up to the balcony and the riddle door"
	return "escape into the sunlight!"


func _makes(id: String) -> String:
	return GameState.products_text(GameState.reaction_by_id(id))


func show_potion_tip() -> void:
	var id: String = GameState.selected_potion
	if id == "":
		return
	var p: Dictionary = GameState.POTIONS[id]
	tip_label.text = "%s: %s  (%s)" % [p["name"], p["use"], "tap THROW" if use_touch_text else "press F to throw"]
	tip_label.modulate.a = 1.0
	tip_timer = 6.0


func set_prompt(text: String) -> void:
	if text == "":
		prompt_label.text = ""
	else:
		prompt_label.text = ("Tap USE: " if use_touch_text else "[E] ") + text


func show_room(name: String) -> void:
	room_label.text = name
	room_timer = 3.0


func show_toast(text: String) -> void:
	toast_label.text = text
	toast_panel.visible = true
	toast_timer = 4.0 + text.length() * 0.045


# ================================================================ modal helpers

func _open_modal(locked := false) -> void:
	for c in modal_box.get_children():
		modal_box.remove_child(c)
		c.queue_free()
	modal.visible = true
	dim.visible = true
	modal_scroll.scroll_vertical = 0
	GameState.ui_open = true
	toast_panel.visible = false
	_locked = locked


## Sizes the scroll area to the content, but never taller than the screen.
func _fit_modal() -> void:
	var need := modal_box.get_combined_minimum_size()
	var max_h := root.get_viewport_rect().size.y - 90.0
	var scrolls := need.y > max_h
	var bar := 18.0 if scrolls else 0.0
	modal_scroll.custom_minimum_size = Vector2(need.x + bar, minf(need.y, max_h))


func close_modal() -> void:
	modal.visible = false
	dim.visible = false
	GameState.ui_open = false
	_reaction = {}
	_locked = false


func _title(text: String, size := 34, color := Color(1, 0.85, 0.45)) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	modal_box.add_child(l)
	return l


func _text(text: String, size := 21, color := Color(0.93, 0.9, 0.96)) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(900, 0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	modal_box.add_child(l)
	return l


func _tag(standard: String) -> void:
	_text("Standard: " + standard, 16, Color(0.6, 0.75, 0.9)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _button_row(buttons: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	for b in buttons:
		var btn := Button.new()
		btn.text = b[0]
		btn.custom_minimum_size = Vector2(170, 60)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(b[1])
		row.add_child(btn)
	modal_box.add_child(row)
	return row


func _choices(options: Array, on_pick: Callable) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	for i in options.size():
		var btn := Button.new()
		btn.text = options[i]
		btn.custom_minimum_size = Vector2(880, 54)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func(): on_pick.call(i, btn))
		box.add_child(btn)
	modal_box.add_child(box)
	return box


# ================================================================ intro / win / book

func show_intro() -> void:
	_open_modal(true)
	_title("Chemical Conundrum", 48)
	_text("You are an apprentice alchemist. Your master vanished, and a spell has sealed the castle with fire, ice, darkness and deep water!\n\n"
		+ "Search the chests, cupboards, crates and barrels for ingredients. Each room's cauldron shows the formula of what it makes: work out which ingredients are the reactants, then brew. Every reaction you master becomes a potion in your tool pouch. "
		+ "Throw potions to change the castle around you. A true alchemist knows the first law: atoms are never created or destroyed. They only rearrange into new substances.")
	_text("Move: WASD or arrow keys  •  Look: drag the mouse, or Q / R  •  Jump: Space  •  Use: E  •  Throw: F (it flies the way you face; look up or down to throw farther or nearer)  •  Choose a potion: 1-5\n"
		+ "iPad: left thumb moves, drag on the right side to look, tap a potion in the pouch, and use the JUMP, USE and THROW buttons.", 18, Color(0.7, 0.85, 1.0))
	_button_row([["Begin", _start]])


func _start() -> void:
	close_modal()
	start_requested.emit()


func show_win() -> void:
	_open_modal(true)
	_title("You escaped the castle!", 46)
	_text("Time: %s" % GameState.elapsed_text(), 22, Color(0.7, 0.85, 1.0))
	_text("Potions thrown: %d" % GameState.stats["throws"], 20, Color(0.7, 0.85, 1.0))
	_text("Reactions you mastered:", 23)
	for r in GameState.REACTIONS:
		if r["id"] in GameState.completed:
			_text("• %s:  %s" % [r["title"], equation_text(r, r["answer"])], 22, Color(0.75, 1.0, 0.75))
	_text("In every reaction, the atoms were rearranged into new substances, but none were created or destroyed. "
		+ "Exothermic reactions released thermal energy (and even light), endothermic ones absorbed it, "
		+ "and two liquids made a solid precipitate. Now you think like a chemist!", 20)
	_button_row([["Play again", func():
		close_modal()
		restart_requested.emit()]])


func show_book() -> void:
	if GameState.ui_open:
		return
	_open_modal()
	_title("Spellbook", 36)
	if GameState.completed.is_empty():
		_text("Your spellbook is empty. Brew a reaction at a cauldron to record it here.")
	for r in GameState.REACTIONS:
		if r["id"] in GameState.completed:
			_text("%s  (%s):   %s" % [r["title"], r["type"], equation_text(r, r["answer"])], 22, Color(0.75, 1.0, 0.75))
			_text(r["fact"], 18, Color(0.82, 0.82, 0.88))
			if r.has("potion"):
				var p: Dictionary = GameState.POTIONS[r["potion"]]
				_text("Potion: %s. %s" % [p["name"], p["use"]], 18, Color(1, 0.85, 0.5))
	_text("Alchemist's notes:\n"
		+ "• Choosing reactants: every kind of atom in the products must come from the reactants, and no other kind can go in. Atoms are only rearranged.\n"
		+ "• Subscripts (small numbers) count the atoms in ONE molecule. Never change them!\n"
		+ "• Coefficients (big numbers in front) count how many molecules there are.\n"
		+ "• Signs of a chemical reaction: a gas forms, the color changes, a new solid (a precipitate) forms, light is given off, or the temperature changes.\n"
		+ "• Parentheses group atoms: Ba(OH)₂ has 1 Ba, and TWO of the OH group, so 2 O and 2 H.\n"
		+ "• Exothermic reactions release thermal energy (they get hotter). Endothermic reactions absorb it (they get colder).", 18, Color(0.7, 0.85, 1.0))
	_button_row([["Close", close_modal]])


# ================================================================ alchemy lab

## Opens the cauldron that makes reaction `id`.
func open_lab(id: String) -> void:
	_selected.clear()
	_target = GameState.reaction_by_id(id)
	_show_lab_select()


func _show_lab_select() -> void:
	_open_modal()
	_reaction = {}
	_title("Alchemy Cauldron", 36)
	var products := GameState.products_text(_target)
	_title("Makes:  %s" % products, 30, Color(1, 1, 1))
	if _target["id"] in GameState.completed:
		_text("You've already brewed %s here. %s" % [products,
			"Your potion refills itself, so you never need to brew it again." if _target.has("potion")
			else "Your Fizz Boots are already on your feet."]).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_button_row([["Leave", close_modal]])
		return
	if GameState.inventory.is_empty():
		_text("Your satchel is empty. Search the chests, cupboards, crates and barrels for ingredients!").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_button_row([["Leave", close_modal]])
		return
	_text("Which of your ingredients are the REACTANTS? Atoms are never made or destroyed, only rearranged: every kind of atom in %s has to come from the reactants, and no other kind can go in. Tap them, then press Brew." %
		("the products" if _target["products"].size() > 1 else products))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	modal_box.add_child(flow)
	for key in GameState.inventory:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = key in _selected
		b.text = "%s\n%s" % [GameState.pretty(GameState.item_formula(key)), GameState.item_name(key)]
		b.custom_minimum_size = Vector2(205, 82)
		b.toggled.connect(func(on):
			if on and not key in _selected:
				_selected.append(key)
			elif not on:
				_selected.erase(key))
		flow.add_child(b)
	_feedback = _text("", 20, Color(1, 0.75, 0.5))
	_button_row([["Brew!", _on_mix], ["Leave", close_modal]])


func _on_mix() -> void:
	var why := mix_problem(_target, _selected)
	if why != "":
		_feedback.text = why
		if _selected.size() >= 2:
			GameState.stats["tries"] += 1
		return
	var r := _target
	_reaction = r
	_stages = r["stages"]
	_stage_i = 0
	_next_stage()


## Why `chosen` can't be the reactants of `r` ("" if they are), told with
## conservation of atoms: every kind of atom in the products has to come from
## the reactants, and nothing else can go in.
func mix_problem(r: Dictionary, chosen: Array) -> String:
	if chosen.size() < 2:
		return "Choose at least two ingredients."
	var products := GameState.products_text(r)
	var in_products := GameState.elements_of(r["products"])
	var where := "the products (%s)" % products if r["products"].size() > 1 else products
	for k in chosen:
		var extra := GameState.elements_of([k]).keys().filter(func(el): return not in_products.has(el))
		if not extra.is_empty():
			return "%s has %s atoms, but there %s no %s atoms in %s. Atoms can't disappear in a reaction, so %s can't be one of the reactants." % [
				GameState.pretty(GameState.item_formula(k)), GameState.element_list(extra),
				"are", " or ".join(extra), where, GameState.pretty(GameState.item_formula(k))]
	var have := GameState.elements_of(chosen)
	var missing := in_products.keys().filter(func(el): return not have.has(el))
	if not missing.is_empty():
		return "%s %s %s atoms, but none of your choices has any. Atoms can't appear from nothing: one of the reactants has to bring them." % [
			where.left(1).to_upper() + where.substr(1), "has" if r["products"].size() == 1 else "have",
			GameState.element_list(missing)]
	var want: Array = r["reactants"].duplicate()
	var pick := chosen.duplicate()
	want.sort()
	pick.sort()
	if want != pick:
		return "Those have the right kinds of atoms, but nothing happens. Check that you chose each reactant once and nothing extra."
	return ""


func _next_stage() -> void:
	if _stage_i >= _stages.size():
		_complete_reaction()
		return
	var st: String = _stages[_stage_i]
	_stage_i += 1
	match st:
		"model": _show_model()
		"balance": _show_balance()
		"observe":
			_question_queue = _reaction.get("questions", []).duplicate()
			_next_question()
		"energy": _show_energy()


func _stage_header(step_name: String) -> void:
	_open_modal(true)
	_title("%s: %s" % [_reaction["title"], step_name], 30)
	_text("Step %d of %d" % [_stage_i, _stages.size()], 16, Color(0.6, 0.6, 0.7)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


# ---------------------------------------------------------------- model (MS-PS1-1)

func _show_model() -> void:
	var target: String = _reaction["model_target"]
	var crystal: bool = GameState.SHAPES.get(target, {}).get("crystal", false)
	_stage_header("Model one unit" if crystal else "Model the molecule")
	_text("Build a model of ONE unit of %s (%s). Add the right number of each kind of atom." %
		[GameState.pretty(target), _product_name(target)])
	var need := GameState.parse_formula(target)
	var palette: Array = need.keys()
	for el in ["H", "O", "C"]:      # one distractor atom
		if not el in palette:
			palette.append(el)
			break
	_model_counts = {}
	for el in palette:
		_model_counts[el] = 0
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 30)
	modal_box.add_child(row)
	for el in palette:
		var col := VBoxContainer.new()
		var name_l := Label.new()
		name_l.text = "%s (%s)" % [GameState.ATOMS[el]["name"], el]
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(name_l)
		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		var minus := Button.new()
		minus.text = "−"
		minus.custom_minimum_size = Vector2(56, 50)
		minus.focus_mode = Control.FOCUS_NONE
		var count := Label.new()
		count.text = "0"
		count.custom_minimum_size = Vector2(40, 0)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.add_theme_font_size_override("font_size", 30)
		var plus := Button.new()
		plus.text = "+"
		plus.custom_minimum_size = Vector2(56, 50)
		plus.focus_mode = Control.FOCUS_NONE
		minus.pressed.connect(func():
			_model_counts[el] = max(0, _model_counts[el] - 1)
			count.text = str(_model_counts[el])
			_model_canvas.show_loose(_model_counts))
		plus.pressed.connect(func():
			_model_counts[el] = min(6, _model_counts[el] + 1)
			count.text = str(_model_counts[el])
			_model_canvas.show_loose(_model_counts))
		hb.add_child(minus)
		hb.add_child(count)
		hb.add_child(plus)
		col.add_child(hb)
		row.add_child(col)
	# Your atoms, not joined up yet: the real shape shows once they're right.
	_model_canvas = MoleculeView.new()
	_model_canvas.custom_minimum_size = Vector2(900, 130)
	_model_canvas.empty_text = "(add atoms to build your model)"
	modal_box.add_child(_model_canvas)
	_feedback = _text("", 20, Color(1, 0.75, 0.5))
	_button_row([["Check model", _check_model], ["Back", _show_lab_select]])
	_tag("MS-PS1-1  Develop models of the atomic composition of molecules")


func _check_model() -> void:
	var need := GameState.parse_formula(_reaction["model_target"])
	var ok := true
	var hint := ""
	for el in _model_counts:
		var want := int(need.get(el, 0))
		if _model_counts[el] != want:
			ok = false
			if want == 0:
				hint = "There is no %s in %s. Look at the letters in the formula." % [GameState.ATOMS[el]["name"].to_lower(), GameState.pretty(_reaction["model_target"])]
			elif hint == "":
				hint = "Check the %s atoms. The small number after %s tells you how many (no number means 1)." % [GameState.ATOMS[el]["name"].to_lower(), el]
	if ok:
		GameState.stats["first_try"] += 1
		if GameState.SHAPES.has(_reaction["model_target"]):
			_show_model_shape()
		else:
			_next_stage()
	else:
		GameState.stats["tries"] += 1
		_feedback.text = hint


## The right atoms: now see how they're really arranged, in 3D.
func _show_model_shape() -> void:
	var target: String = _reaction["model_target"]
	var shape: Dictionary = GameState.SHAPES[target]
	_stage_header("Its real shape")
	_text("Right! One %s of %s has %s. Here is how they are really arranged. It turns, so you can see it from every side." %
		["unit" if shape.get("crystal", false) else "molecule", GameState.pretty(target), _composition(target)]
		).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var view := MoleculeView.new()
	view.name = "Shape"
	view.custom_minimum_size = Vector2(900, 230)
	modal_box.add_child(view)
	view.show_shape(shape)
	_text(shape["about"], 18, Color(0.85, 0.95, 1.0))
	_button_row([["Continue", _next_stage]])
	_tag("MS-PS1-1  Develop models of the atomic composition of molecules and extended structures")


## "2 hydrogen atoms and 1 oxygen atom"
func _composition(formula: String) -> String:
	var parts: Array = []
	var counts := GameState.parse_formula(formula)
	for el in counts:
		parts.append("%d %s atom%s" % [counts[el], GameState.ATOMS[el]["name"].to_lower(), "" if counts[el] == 1 else "s"])
	if parts.size() == 1:
		return parts[0]
	return ", ".join(parts.slice(0, -1)) + " and " + parts[-1]


func _product_name(formula: String) -> String:
	for k in GameState.ITEMS:
		if GameState.ITEMS[k]["formula"] == formula:
			return GameState.ITEMS[k]["name"].to_lower()
	return formula


# ---------------------------------------------------------------- balance (MS-PS1-5)

func _species() -> Array:
	return (_reaction["reactants"] + _reaction["products"]).map(func(k): return GameState.species_formula(k))


func _show_balance() -> void:
	_stage_header("Balance the equation")
	_coeffs = []
	for i in _species().size():
		_coeffs.append(1)
	_hints = 0
	_text("Atoms can't be created or destroyed! Use + and − to change the coefficients (the big numbers in front) until every kind of atom has the same count on both sides.", 19)
	var eq := HBoxContainer.new()
	eq.alignment = BoxContainer.ALIGNMENT_CENTER
	eq.add_theme_constant_override("separation", 8)
	modal_box.add_child(eq)
	_coeff_labels.clear()
	var species := _species()
	var n_react: int = _reaction["reactants"].size()
	for i in species.size():
		if i > 0:
			var sep := Label.new()
			sep.text = "→" if i == n_react else "+"
			sep.add_theme_font_size_override("font_size", 32)
			eq.add_child(sep)
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		var plus := Button.new()
		plus.text = "+"
		plus.custom_minimum_size = Vector2(52, 42)
		plus.focus_mode = Control.FOCUS_NONE
		plus.pressed.connect(_change_coeff.bind(i, 1))
		var minus := Button.new()
		minus.text = "−"
		minus.custom_minimum_size = Vector2(52, 42)
		minus.focus_mode = Control.FOCUS_NONE
		minus.pressed.connect(_change_coeff.bind(i, -1))
		var num := Label.new()
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.add_theme_font_size_override("font_size", 32)
		num.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
		col.add_child(plus)
		col.add_child(num)
		col.add_child(minus)
		eq.add_child(col)
		_coeff_labels.append(num)
		var f := Label.new()
		f.text = GameState.pretty(species[i])
		f.add_theme_font_size_override("font_size", 30 if species.size() < 5 else 24)
		eq.add_child(f)
	_atom_grid = GridContainer.new()
	_atom_grid.columns = 4
	_atom_grid.add_theme_constant_override("h_separation", 40)
	var center := CenterContainer.new()
	center.add_child(_atom_grid)
	modal_box.add_child(center)
	_feedback = _text("", 20, Color(1, 0.75, 0.5))
	_button_row([["Check", _check_balance], ["Hint", _on_hint], ["Back", _show_lab_select]])
	_tag("MS-PS1-5  Atoms are conserved, so mass is conserved")
	_refresh_balance()


func _change_coeff(i: int, d: int) -> void:
	_coeffs[i] = clampi(_coeffs[i] + d, 1, 9)
	_feedback.text = ""
	_refresh_balance()


func _sides() -> Array:
	var n_react: int = _reaction["reactants"].size()
	var species := _species()
	return [GameState.side_atoms(species.slice(0, n_react), _coeffs.slice(0, n_react)),
		GameState.side_atoms(species.slice(n_react), _coeffs.slice(n_react))]


func _refresh_balance() -> void:
	for i in _coeff_labels.size():
		_coeff_labels[i].text = str(_coeffs[i])
	for c in _atom_grid.get_children():
		_atom_grid.remove_child(c)
		c.queue_free()
	var sides := _sides()
	for h in ["Atom", "Reactants", "Products", ""]:
		_grid_cell(h, Color(0.7, 0.85, 1.0))
	var elements: Array = sides[0].keys()
	for e in sides[1].keys():
		if not e in elements:
			elements.append(e)
	for e in elements:
		var l := int(sides[0].get(e, 0))
		var r := int(sides[1].get(e, 0))
		var col := Color(0.6, 1.0, 0.6) if l == r else Color(1.0, 0.55, 0.5)
		_grid_cell(e, col)
		_grid_cell(str(l), col)
		_grid_cell(str(r), col)
		_grid_cell("✓" if l == r else "✗", col)


func _grid_cell(t: String, c: Color) -> void:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", c)
	_atom_grid.add_child(l)


func _check_balance() -> void:
	var sides := _sides()
	if sides[0] != sides[1]:
		GameState.stats["tries"] += 1
		_feedback.text = "Not balanced yet. Look for the atoms marked ✗. They would have to appear or vanish, and atoms can't do that!"
		return
	var g := 0
	for c in _coeffs:
		g = _gcd(g, c)
	if g > 1:
		_feedback.text = "It's balanced, but every number can be divided by %d. Use the smallest whole numbers!" % g
		return
	_next_stage()


func _on_hint() -> void:
	_hints += 1
	var hints := [
		"Start with an atom marked ✗. Which substance contains it? Raise that substance's coefficient.",
		"Changing a coefficient multiplies EVERY atom in that substance. Fixing one atom can unbalance another, so keep checking the table!",
	]
	if _hints <= hints.size():
		_feedback.text = hints[_hints - 1]
	else:
		_feedback.text = "The balanced coefficients are: " + ", ".join(_reaction["answer"].map(func(x): return str(x)))


func _gcd(a: int, b: int) -> int:
	while b != 0:
		var t := b
		b = a % b
		a = t
	return a


# ---------------------------------------------------------------- observe (MS-PS1-2 / -5)

func _next_question() -> void:
	if _question_queue.is_empty():
		_next_stage()
		return
	var qid: String = _question_queue.pop_front()
	var q: Dictionary = GameState.QUESTIONS[qid]
	_stage_header("Observe")
	_text(q["q"], 22)
	var order := range(q["choices"].size())
	order.shuffle()
	var options: Array = order.map(func(i): return q["choices"][i])
	_feedback = null
	var fb_holder: Array = []
	_choices(options, func(i, btn):
		var correct: bool = order[i] == 0
		if correct:
			GameState.stats["first_try"] += 1
			fb_holder[0].add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
			fb_holder[0].text = "Correct! " + q["explain"]
			fb_holder[1].visible = true
		else:
			GameState.stats["tries"] += 1
			btn.disabled = true
			fb_holder[0].text = "Not quite. Think about what is NEW after the reaction, and try again.")
	fb_holder.append(_text("", 20, Color(1, 0.75, 0.5)))
	var row := _button_row([["Continue", _next_question]])
	row.visible = false
	fb_holder.append(row)
	_tag(q["standard"] + ("  Analyze properties before and after to find evidence of a reaction" if q["standard"] == "MS-PS1-2" else "  Conservation of mass"))


# ---------------------------------------------------------------- energy (MS-PS1-6)

func _show_energy() -> void:
	_stage_header("Thermal energy")
	var temps: Array = _reaction["temp"]
	_text("You stir the cauldron and watch the thermometer...", 21)
	_thermo_value = temps[0]
	_thermo_canvas = Control.new()
	_thermo_canvas.custom_minimum_size = Vector2(900, 190)
	_thermo_canvas.draw.connect(_draw_thermometer)
	modal_box.add_child(_thermo_canvas)
	var canvas := _thermo_canvas
	var tw := canvas.create_tween()   # stops automatically if the screen is closed
	tw.tween_method(func(v):
		_thermo_value = v
		canvas.queue_redraw(), float(temps[0]), float(temps[1]), 2.0).set_delay(0.4)
	_text("The temperature changed from %d °C to %d °C. What happened to thermal energy?" % temps, 21)
	var exo: bool = temps[1] > temps[0]
	var ui_refs := {}   # filled below; lambdas capture this dictionary by reference
	var opts := ["Thermal energy was RELEASED (exothermic): the surroundings got hotter",
		"Thermal energy was ABSORBED (endothermic): the surroundings got colder"]
	_choices(opts, func(i, btn):
		if (i == 0) == exo:
			GameState.stats["first_try"] += 1
			ui_refs.fb.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
			ui_refs.fb.text = "Correct! " + ("This is an exothermic reaction." if exo else "This is an endothermic reaction.")
			ui_refs.cont.visible = true
		else:
			GameState.stats["tries"] += 1
			btn.disabled = true
			ui_refs.fb.text = "Look at the thermometer again. Did the temperature go up or down?")
	ui_refs.fb = _text("", 20, Color(1, 0.75, 0.5))
	ui_refs.cont = _button_row([["Continue", _next_stage]])
	ui_refs.cont.visible = false
	_tag("MS-PS1-6  Chemical processes release or absorb thermal energy")


func _draw_thermometer() -> void:
	var c := _thermo_canvas
	var temps: Array = _reaction.get("temp", [20, 20])
	var lo := minf(0.0, minf(temps[0], temps[1]) - 10.0)
	var hi := maxf(100.0, temps[1]) if temps[1] < 200 else 3000.0
	var x0 := 250.0
	var x1 := 650.0
	var y := 90.0
	c.draw_rect(Rect2(x0, y - 14, x1 - x0, 28), Color(0.2, 0.2, 0.25))
	var frac := clampf((_thermo_value - lo) / (hi - lo), 0.0, 1.0)
	var col := Color(0.4, 0.6, 1.0).lerp(Color(1.0, 0.3, 0.15), frac)
	c.draw_rect(Rect2(x0, y - 10, (x1 - x0) * frac, 20), col)
	c.draw_circle(Vector2(x0 - 10, y), 30, col)
	var font := ThemeDB.fallback_font
	var t := "%d °C" % roundi(_thermo_value)
	c.draw_string(font, Vector2(x1 + 30, y + 12), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(1, 1, 1))
	c.draw_string(font, Vector2(x0, y + 55), "Start: %d °C" % temps[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.7, 0.7, 0.8))


# ---------------------------------------------------------------- done

func _complete_reaction() -> void:
	for k in _reaction["reactants"]:
		GameState.add_item(k, -1)
	# The decoys found in this room aren't needed any more: leave them here.
	var left := []
	for k in _reaction.get("decoys", []):
		if GameState.has_item(k):
			left.append(GameState.pretty(GameState.item_formula(k)))
			GameState.add_item(k, -GameState.inventory[k])
	GameState.add_potion(_reaction.get("potion", ""))
	if not _reaction["id"] in GameState.completed:
		GameState.completed.append(_reaction["id"])
	if _reaction.has("ability"):
		GameState.unlock(_reaction["ability"])
	refresh_satchel()
	var r := _reaction
	_open_modal(true)
	_reaction = r
	_title("✦ Reaction complete! ✦", 40, Color(0.6, 1.0, 0.6))
	_title(equation_text(r, r["answer"]), 30, Color(1, 1, 1))
	_text(r["fact"])
	if not left.is_empty():
		_text("You leave the %s you didn't need by the cauldron." % " and ".join(left), 18, Color(0.75, 0.75, 0.85))
	if r.has("potion"):
		var p: Dictionary = GameState.POTIONS[r["potion"]]
		var slot: int = GameState.potions.find(r["potion"]) + 1
		_text("You made a %s! It's in your tool pouch (slot %d), and it refills itself.\n%s" % [p["name"], slot, p["use"]], 22, Color(1, 0.85, 0.45))
	_button_row([["Continue", func():
		close_modal()
		show_potion_tip()]])


func equation_text(r: Dictionary, coeffs: Array) -> String:
	var species: Array = (r["reactants"] + r["products"]).map(func(k): return GameState.species_formula(k))
	var n_react: int = r["reactants"].size()
	var s := ""
	for i in species.size():
		if i > 0:
			s += "  →  " if i == n_react else " + "
		var c: int = coeffs[i]
		s += ("" if c == 1 else str(c)) + GameState.pretty(species[i])
	return s


# ================================================================ riddle door (MS-PS1-2)

func open_riddles() -> void:
	_riddles = GameState.CHANGES.duplicate()
	_riddles.shuffle()
	_riddle_right = 0
	_next_riddle()


## Puts up the next riddle in the queue. A wrong answer doesn't count and
## brings a DIFFERENT riddle (so you can't just pick the other button); the
## missed one goes to the back of the queue and only comes round again after
## all the others.
func _next_riddle() -> void:
	_riddle = _riddles.pop_front()
	_show_riddle()


func _show_riddle() -> void:
	if _riddle_right >= GameState.RIDDLE_COUNT:
		_open_modal(true)
		_title("The door rumbles open!", 40, Color(0.6, 1.0, 0.6))
		_text("\"Well done, apprentice. You can tell when a NEW substance forms and when a substance only changes its shape or state. Go, and be free!\"")
		_button_row([["Continue", func():
			close_modal()
			riddles_solved.emit()]])
		return
	var rd := _riddle
	_open_modal()
	_title("The Riddle Door  (riddle %d of %d)" % [_riddle_right + 1, GameState.RIDDLE_COUNT], 32, Color(0.8, 0.65, 1.0))
	_text("\"Is this a CHEMICAL change (a new substance forms) or a PHYSICAL change (same substance, new shape or state)?\"", 19, Color(0.8, 0.8, 0.9))
	_title(rd["text"], 26, Color(1, 1, 1))
	var ui_refs := {}
	ui_refs.choices = _choices(["Chemical change: a new substance forms", "Physical change: still the same substance"], func(i, _btn):
		for b: Button in ui_refs.choices.get_children():
			b.disabled = true
		var kind: String = "a CHEMICAL" if rd["chemical"] else "a PHYSICAL"
		if (i == 0) == rd["chemical"]:
			GameState.stats["first_try"] += 1
			ui_refs.fb.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
			ui_refs.fb.text = "Correct! " + rd["why"]
			ui_refs.next.visible = true
		else:
			GameState.stats["tries"] += 1
			ui_refs.fb.text = "\"Not so, apprentice!\" It is %s change: %s\nThat one doesn't count. Answer a different riddle instead." % [kind, rd["why"]]
			ui_refs.other.visible = true)
	ui_refs.fb = _text("", 20, Color(1, 0.75, 0.5))
	ui_refs.next = _button_row([["Next", func():
		_riddle_right += 1
		if _riddle_right >= GameState.RIDDLE_COUNT:
			_show_riddle()
		else:
			_next_riddle()]])
	ui_refs.next.visible = false
	ui_refs.other = _button_row([["Try a different riddle", func():
		_riddles.push_back(rd)
		_next_riddle()]])
	ui_refs.other.visible = false
	_tag("MS-PS1-2  Use properties to decide whether a chemical reaction happened")


# ================================================================ theme

func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = ThemeDB.fallback_font
	t.default_font_size = 21
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.1, 0.07, 0.13, 0.94)
	panel.border_color = Color(0.75, 0.6, 0.3)
	panel.set_border_width_all(3)
	panel.set_corner_radius_all(12)
	panel.content_margin_left = 14
	panel.content_margin_right = 14
	panel.content_margin_top = 10
	panel.content_margin_bottom = 10
	t.set_stylebox("panel", "PanelContainer", panel)
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color(0.3, 0.18, 0.4)
	btn.border_color = Color(0.85, 0.7, 0.35)
	btn.set_border_width_all(2)
	btn.set_corner_radius_all(10)
	btn.content_margin_left = 12
	btn.content_margin_right = 12
	btn.content_margin_top = 6
	btn.content_margin_bottom = 6
	var hover := btn.duplicate()
	hover.bg_color = Color(0.42, 0.26, 0.55)
	var pressed := btn.duplicate()
	pressed.bg_color = Color(0.2, 0.55, 0.35)
	pressed.border_color = Color(0.6, 1.0, 0.6)
	var disabled := btn.duplicate()
	disabled.bg_color = Color(0.25, 0.12, 0.12)
	disabled.border_color = Color(0.5, 0.3, 0.3)
	t.set_stylebox("normal", "Button", btn)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color(1, 0.95, 0.85))
	t.set_color("font_pressed_color", "Button", Color(1, 1, 1))
	t.set_color("font_hover_pressed_color", "Button", Color(1, 1, 1))
	t.set_color("font_disabled_color", "Button", Color(0.7, 0.55, 0.55))
	return t
