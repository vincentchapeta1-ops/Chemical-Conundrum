class_name PotionPouch
extends Control
## The tool pouch: one slot for every potion you have brewed. Tap a slot (or
## press 1-5) to choose the potion you will throw.

signal picked(id: String)

const SLOT := 84.0
const GAP := 10.0
const SHORT := {"water": "Water", "heat": "Heat", "flare": "Flare", "frost": "Frost", "stone": "Chalk"}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	GameState.inventory_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var n := GameState.potions.size()
	visible = n > 0
	var w := n * SLOT + maxf(n - 1, 0) * GAP
	offset_left = -w / 2.0
	offset_right = w / 2.0
	offset_top = -SLOT - 40.0
	offset_bottom = -16.0
	queue_redraw()


func slot_rect(i: int) -> Rect2:
	return Rect2(i * (SLOT + GAP), 0, SLOT, SLOT)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for i in GameState.potions.size():
		var id: String = GameState.potions[i]
		var r := slot_rect(i)
		var sel := id == GameState.selected_potion
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.3, 0.18, 0.4, 0.85) if sel else Color(0.1, 0.07, 0.13, 0.75)
		bg.border_color = Color(1.0, 0.85, 0.4) if sel else Color(0.6, 0.5, 0.3, 0.8)
		bg.set_border_width_all(4 if sel else 2)
		bg.set_corner_radius_all(12)
		draw_style_box(bg, r)
		var color: Color = GameState.POTIONS[id]["color"]
		var c := r.get_center() + Vector2(0, 6)
		draw_circle(c, 20, color)
		draw_circle(c + Vector2(-7, -6), 6, Color(1, 1, 1, 0.45))
		draw_rect(Rect2(c.x - 7, c.y - 36, 14, 18), color)
		draw_rect(Rect2(c.x - 8, c.y - 42, 16, 8), Color(0.6, 0.42, 0.25))
		draw_string(font, r.position + Vector2(8, 22), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.95, 0.8))
		var label: String = SHORT.get(id, id)
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string(font, Vector2(r.get_center().x - w / 2.0, r.end.y + 20), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17,
			Color(1, 0.9, 0.55) if sel else Color(0.9, 0.9, 0.95))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in GameState.potions.size():
			if slot_rect(i).grow(GAP / 2.0).has_point(event.position):
				GameState.select_potion(GameState.potions[i])
				picked.emit(GameState.potions[i])
				accept_event()
				return
