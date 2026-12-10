class_name BoardToken
extends Control
## Visual representation of a single game token with layered enamel polish, selection halo, and click/hover input.

signal clicked(token_id: String)
signal hovered(token_id: String, is_hovering: bool)

var token_id: String = ""
var token_number: int = 1
var base_color: Color = Color("#C83E37")
var accent_color: Color = Color("#F5D0CD")
var is_selectable: bool = false
var is_hovered: bool = false
var _pulse_time: float = 0.0
var _target_scale: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	pivot_offset = size * 0.5


func configure(p_token_id: String, p_number: int, p_color: Color, p_accent: Color) -> void:
	token_id = p_token_id
	token_number = p_number
	base_color = p_color
	accent_color = p_accent
	queue_redraw()


func set_selectable(selectable: bool) -> void:
	is_selectable = selectable
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if selectable else Control.CURSOR_ARROW
	_update_target_scale()
	queue_redraw()


func _process(delta: float) -> void:
	pivot_offset = size * 0.5
	if is_selectable:
		_pulse_time += delta * 5.0
		queue_redraw()
	scale = scale.lerp(Vector2.ONE * _target_scale, minf(1.0, delta * 14.0))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if is_selectable:
				clicked.emit(token_id)
				accept_event()


func _on_mouse_entered() -> void:
	is_hovered = true
	_update_target_scale()
	hovered.emit(token_id, true)
	queue_redraw()


func _on_mouse_exited() -> void:
	is_hovered = false
	_update_target_scale()
	hovered.emit(token_id, false)
	queue_redraw()


func _update_target_scale() -> void:
	if is_selectable and is_hovered:
		_target_scale = 1.18
	elif is_selectable:
		_target_scale = 1.08
	else:
		_target_scale = 1.0


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.42

	# Pulsing gold selection halo when eligible to move
	if is_selectable:
		var pulse := 0.5 + 0.5 * sin(_pulse_time)
		var halo_r := radius * (1.20 + 0.14 * pulse)
		var halo_col := Color("#F4C44E", 0.55 + 0.35 * pulse)
		draw_circle(center, halo_r, Color("#F4C44E", 0.18))
		draw_arc(center, halo_r, 0.0, TAU, 32, halo_col, 2.8, true)

	# Drop shadow
	draw_circle(center + Vector2(0.0, 2.5), radius, Color(0.08, 0.04, 0.02, 0.42))

	# Dark walnut outer rim
	draw_circle(center, radius, Color("#2A1B12"))

	# Rich enamel body
	var body_col := base_color.lightened(0.10) if is_hovered and is_selectable else base_color
	draw_circle(center, radius * 0.86, body_col)

	# Specular top highlight
	draw_circle(center - Vector2(radius * 0.16, radius * 0.18), radius * 0.42, body_col.lightened(0.28))

	# Gold filigree inner ring
	draw_arc(center, radius * 0.62, 0.0, TAU, 28, Color("#F4D47C"), 1.7, true)

	# Center jewel dot
	draw_circle(center, radius * 0.24, accent_color)
	draw_arc(center, radius * 0.24, 0.0, TAU, 20, Color("#2A1B12"), 1.1, true)
