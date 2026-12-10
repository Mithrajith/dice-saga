class_name DiceFace
extends Control
## Procedural vector 2D die face (1..6 pips) with ivory face, bevel, and gold trim.

var value: int = 1
var is_rolling: bool = false
var accent_color: Color = Color("#C89B3C")

const PIP_POSITIONS := {
	1: [Vector2(0.5, 0.5)],
	2: [Vector2(0.28, 0.28), Vector2(0.72, 0.72)],
	3: [Vector2(0.26, 0.26), Vector2(0.5, 0.5), Vector2(0.74, 0.74)],
	4: [Vector2(0.28, 0.28), Vector2(0.72, 0.28), Vector2(0.28, 0.72), Vector2(0.72, 0.72)],
	5: [Vector2(0.26, 0.26), Vector2(0.74, 0.26), Vector2(0.5, 0.5), Vector2(0.26, 0.74), Vector2(0.74, 0.74)],
	6: [Vector2(0.28, 0.24), Vector2(0.72, 0.24), Vector2(0.28, 0.5), Vector2(0.72, 0.5), Vector2(0.28, 0.76), Vector2(0.72, 0.76)],
}


func _ready() -> void:
	pivot_offset = size * 0.5


func set_value(new_value: int) -> void:
	value = clampi(new_value, 1, 6)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		pivot_offset = size * 0.5
		queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var rect := Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s))

	# Shadow
	var shadow_rect := Rect2(rect.position + Vector2(2, 4), rect.size)
	_draw_rounded_box(shadow_rect, s * 0.18, Color(0, 0, 0, 0.30))

	# Ivory body + gold border
	_draw_rounded_box(rect, s * 0.18, Color("#FBF5E6"))
	_draw_rounded_border(rect, s * 0.18, Color("#3B2518"), 2.4)
	_draw_rounded_border(rect.grow(-3.5), s * 0.15, accent_color, 1.4)

	# Pips (1 uses royal crimson center pip for classic tactile look)
	var pips: Array = PIP_POSITIONS.get(value, PIP_POSITIONS[1])
	var pip_radius := s * (0.115 if value == 1 else 0.088)
	var pip_color := Color("#B8322A") if value == 1 else Color("#2A1B12")
	for p in pips:
		var rel: Vector2 = p
		var pos := rect.position + Vector2(rel.x * rect.size.x, rel.y * rect.size.y)
		draw_circle(pos, pip_radius, pip_color)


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
