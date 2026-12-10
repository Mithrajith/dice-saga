class_name DiceFace
extends Control
## Renders a 6-sided die face using Kenney board-game dice assets (dice_1..dice_6),
## with active-die selection halo, consumed/forfeited dimming, and click interaction.

signal die_clicked(die_index: int)

var die_index: int = 1
var value: int = 1
var accent_color: Color = Color("#C89B3C")
var is_active_die: bool = false
var is_completed: bool = false
var is_forfeited: bool = false
var can_select_die: bool = false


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

	if is_active_die and not is_completed:
		_draw_rounded_border(rect.grow(4.0), s * 0.22, Color("#F2CB72"), 3.2)

	# Dark pip backing box behind Kenney white-silhouette die texture
	var pip_bg := rect.grow(-6.0)
	_draw_rounded_box(pip_bg, s * 0.12, Color("#2A1B12"))

	var tex := AssetLibrary.get_dice_texture(value)
	if tex != null:
		draw_texture_rect(tex, rect, false, Color("#FBF5E6"))
	else:
		_draw_rounded_box(rect, s * 0.18, Color("#FBF5E6"))

	_draw_rounded_border(rect.grow(-1.0), s * 0.17, accent_color, 1.8)

	if is_forfeited:
		draw_line(rect.position + Vector2(10, 10), rect.end - Vector2(10, 10), Color("#D93025", 0.85), 3.2)
		draw_line(Vector2(rect.end.x - 10, rect.position.y + 10), Vector2(rect.position.x + 10, rect.end.y - 10), Color("#D93025", 0.85), 3.2)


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
