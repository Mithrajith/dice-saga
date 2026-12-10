class_name DiceFace
extends Control
## Procedural vector 2D die face (1..6 pips) with active-die selection halo,
## consumed/forfeited dimming, and click interaction for choosing die order.

signal die_clicked(die_index: int)

var die_index: int = 1
var value: int = 1
var accent_color: Color = Color("#C89B3C")
var is_active_die: bool = false
var is_completed: bool = false
var is_forfeited: bool = false
var can_select_die: bool = false

const PIP_POSITIONS := {
	1: [Vector2(0.5, 0.5)],
	2: [Vector2(0.28, 0.28), Vector2(0.72, 0.72)],
	3: [Vector2(0.26, 0.26), Vector2(0.5, 0.5), Vector2(0.74, 0.74)],
	4: [Vector2(0.28, 0.28), Vector2(0.72, 0.28), Vector2(0.28, 0.72), Vector2(0.72, 0.72)],
	5: [Vector2(0.26, 0.26), Vector2(0.74, 0.26), Vector2(0.5, 0.5), Vector2(0.26, 0.74), Vector2(0.74, 0.74)],
	6: [Vector2(0.28, 0.24), Vector2(0.72, 0.24), Vector2(0.28, 0.5), Vector2(0.72, 0.5), Vector2(0.28, 0.76), Vector2(0.72, 0.76)],
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	pivot_offset = size * 0.5


func set_value(new_value: int) -> void:
	value = clampi(new_value, 1, 6)
	queue_redraw()


func set_turn_visual_state(p_active: bool, p_completed: bool, p_forfeited: bool, p_clickable: bool) -> void:
	is_active_die = p_active
	is_completed = p_completed
	is_forfeited = p_forfeited
	can_select_die = p_clickable
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if p_clickable else Control.CURSOR_ARROW
	modulate = Color(0.58, 0.55, 0.50, 0.65) if p_completed else Color.WHITE
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and can_select_die:
			die_clicked.emit(die_index)
			accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		pivot_offset = size * 0.5
		queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var rect := Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s))

	# Active die highlight halo
	if is_active_die and not is_completed:
		_draw_rounded_border(rect.grow(4.0), s * 0.22, Color("#F2CB72"), 3.2)

	# Shadow
	var shadow_rect := Rect2(rect.position + Vector2(2, 4), rect.size)
	_draw_rounded_box(shadow_rect, s * 0.18, Color(0, 0, 0, 0.30))

	# Ivory body + border
	_draw_rounded_box(rect, s * 0.18, Color("#FBF5E6"))
	_draw_rounded_border(rect, s * 0.18, Color("#3B2518"), 2.4)
	_draw_rounded_border(rect.grow(-3.5), s * 0.15, accent_color, 1.5)

	var pips: Array = PIP_POSITIONS.get(value, PIP_POSITIONS[1])
	var pip_radius := s * (0.115 if value == 1 else 0.088)
	var pip_color := Color("#B8322A") if value == 1 else Color("#2A1B12")
	for p in pips:
		var rel: Vector2 = p
		var pos := rect.position + Vector2(rel.x * rect.size.x, rel.y * rect.size.y)
		draw_circle(pos, pip_radius, pip_color)

	# Subtle cross overlay if forfeited due to no legal moves
	if is_forfeited:
		draw_line(rect.position + Vector2(8, 8), rect.end - Vector2(8, 8), Color("#B8322A", 0.75), 3.0)
		draw_line(Vector2(rect.end.x - 8, rect.position.y + 8), Vector2(rect.position.x + 8, rect.end.y - 8), Color("#B8322A", 0.75), 3.0)


func _draw_rounded_box(rect: Rect2, radius: float, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(radius))
	draw_style_box(sb, rect)


func _draw_rounded_border(rect: Rect2, radius: float, color: Color, width: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = color
	sb.set_border_width_all(int(ceilf(width)))
	sb.set_corner_radius_all(int(radius))
	draw_style_box(sb, rect)
