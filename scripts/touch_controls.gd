class_name TouchControls
extends Control
## iPad / phone controls: a floating joystick on the left half of the screen,
## drag on the right half to look around, and JUMP / USE / THROW buttons.
## Taps on the potion pouch are left alone so they can choose a potion.

var enabled := false
var player: Player
var pouch: Control
var _buttons := []              # [{action, center, radius, label}]
var _button_touch := {}         # touch index -> action
var _stick_touch := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _look_touch := -1
const STICK_RADIUS := 90.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	enabled = DisplayServer.is_touchscreen_available()
	get_viewport().size_changed.connect(_layout)
	GameState.inventory_changed.connect(queue_redraw)
	_layout()


func _screen() -> Vector2:
	return get_viewport_rect().size


func _layout() -> void:
	var s := _screen()
	_buttons = [
		{"action": "jump", "center": Vector2(s.x - 120, s.y - 130), "radius": 85.0, "label": "JUMP"},
		{"action": "interact", "center": Vector2(s.x - 300, s.y - 90), "radius": 62.0, "label": "USE"},
		{"action": "throw", "center": Vector2(s.x - 140, s.y - 320), "radius": 66.0, "label": "THROW"},
	]
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		enabled = true
		if event.pressed:
			if not visible:
				return
			if pouch and pouch.visible and pouch.get_global_rect().grow(8).has_point(event.position):
				return
			var a := _button_at(event.position)
			if a != "":
				_button_touch[event.index] = a
				Input.action_press(a)
			elif event.position.x < _screen().x * 0.45 and event.position.y > 120 and _stick_touch < 0:
				_stick_touch = event.index
				_stick_origin = event.position
				_stick_pos = event.position
			elif event.position.x >= _screen().x * 0.45 and event.position.y > 90 and _look_touch < 0:
				_look_touch = event.index
			queue_redraw()
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		if event.index == _stick_touch:
			var v: Vector2 = event.position - _stick_origin
			if v.length() > STICK_RADIUS:
				v = v.normalized() * STICK_RADIUS
			_stick_pos = _stick_origin + v
			if player:
				player.touch_move = v / STICK_RADIUS
			queue_redraw()
		elif event.index == _look_touch and player and not GameState.ui_open:
			player.rotate_camera(event.relative.x * 0.35, event.relative.y * 0.35)


func _release(index: int) -> void:
	if _button_touch.has(index):
		var a: String = _button_touch[index]
		_button_touch.erase(index)
		if not a in _button_touch.values():
			Input.action_release(a)
	if index == _stick_touch:
		_stick_touch = -1
		if player:
			player.touch_move = Vector2.ZERO
	if index == _look_touch:
		_look_touch = -1
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree():
		_layout()
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		for i in _button_touch.keys():
			_release(i)
		_release(_stick_touch)


func _button_at(pos: Vector2) -> String:
	for b in _buttons:
		if b["action"] == "throw" and GameState.potions.is_empty():
			continue
		if pos.distance_to(b["center"]) <= b["radius"] * 1.15:
			return b["action"]
	return ""


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for b in _buttons:
		if b["action"] == "throw" and GameState.potions.is_empty():
			continue
		var held: bool = b["action"] in _button_touch.values()
		var c: Vector2 = b["center"]
		var r: float = b["radius"]
		draw_circle(c, r, Color(0.3, 0.18, 0.4, 0.6 if held else 0.38))
		draw_arc(c, r, 0, TAU, 48, Color(0.95, 0.8, 0.4, 0.85), 3.0, true)
		var fs := 28
		var w := font.get_string_size(b["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-w / 2.0, fs * 0.35), b["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.85))
	# Joystick: shown where the thumb is, or a hint in the corner.
	var base := _stick_origin if _stick_touch >= 0 else Vector2(170, _screen().y - 170)
	var knob := _stick_pos if _stick_touch >= 0 else base
	draw_circle(base, STICK_RADIUS, Color(0.3, 0.18, 0.4, 0.3))
	draw_arc(base, STICK_RADIUS, 0, TAU, 48, Color(0.95, 0.8, 0.4, 0.6), 3.0, true)
	draw_circle(knob, 40, Color(0.95, 0.85, 0.6, 0.7))
