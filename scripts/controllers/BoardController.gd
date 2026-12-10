class_name BoardController
extends Control
## Renders the 7x7 AshtaArena board from a BoardDefinition and maps grid coordinates to screen positions.
## Keeps rendering purely visual; contains no rule or turn-management logic.

@export var board_padding: float = 18.0

var board_def: BoardDefinition
var highlighted_dest: Vector2i = Vector2i(-1, -1)
var highlighted_is_capture: bool = false
var highlighted_path: Array[Vector2i] = []
var active_seat_highlight: int = -1

const BG_WOOD := Color("#2B1C14")
const GOLD_TRIM := Color("#C89B3C")
const GOLD_LIGHT := Color("#E8CA7A")
const PARCHMENT_A := Color("#F7EED9")
const PARCHMENT_B := Color("#EFE3C8")
const SAFE_BG := Color("#EBD8AD")
const SAFE_INK := Color("#8B5E1A")
const GRID_LINE := Color("#4A3326")
const CHEVRON_INK := Color("#B8A17A")


func set_board_definition(def: BoardDefinition) -> void:
	board_def = def
	queue_redraw()


func set_active_seat(seat: int) -> void:
	active_seat_highlight = seat
	queue_redraw()


func set_move_preview(dest: Vector2i, path: Array[Vector2i], is_capture: bool) -> void:
	highlighted_dest = dest
	highlighted_path = path
	highlighted_is_capture = is_capture
	queue_redraw()


func clear_move_preview() -> void:
	if highlighted_dest == Vector2i(-1, -1) and highlighted_path.is_empty():
		return
	highlighted_dest = Vector2i(-1, -1)
	highlighted_path.clear()
	highlighted_is_capture = false
	queue_redraw()


func get_board_rect() -> Rect2:
	var min_dim: float = minf(size.x, size.y) - board_padding * 2.0
	min_dim = maxf(min_dim, 140.0)
	var origin := (size - Vector2(min_dim, min_dim)) * 0.5
	return Rect2(origin, Vector2(min_dim, min_dim))


func get_cell_size() -> float:
	var n: int = board_def.grid_size if board_def != null else 7
	return get_board_rect().size.x / float(n)


func get_cell_rect(coord: Vector2i) -> Rect2:
	var rect := get_board_rect()
	var cs := get_cell_size()
	return Rect2(rect.position + Vector2(coord.x * cs, coord.y * cs), Vector2(cs, cs))


func grid_to_local_center(coord: Vector2i) -> Vector2:
	return get_cell_rect(coord).get_center()


func grid_to_global_center(coord: Vector2i) -> Vector2:
	return global_position + grid_to_local_center(coord)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if board_def == null:
		return

	var rect := get_board_rect()
	var cs := get_cell_size()

	# Outer rosewood frame + double gold inlay
	var frame_rect := rect.grow(12.0)
	draw_rect(frame_rect, BG_WOOD, true)
	draw_rect(frame_rect, GOLD_TRIM, false, 3.0)
	draw_rect(rect.grow(5.0), GOLD_LIGHT, false, 1.5)

	# Draw each of the 7x7 cells
	for coord in board_def.cell_coordinates:
		var cell_rect := get_cell_rect(coord)
		_draw_cell(coord, cell_rect, cs)

	# Draw 2x2 base enclosure borders for clean grouping
	_draw_base_enclosures(cs)

	# Draw clockwise route chevrons on the outer track
	_draw_clockwise_route_guides(cs)

	# Draw move preview path & destination ring if hovering/selecting
	_draw_move_preview(cs)

	# Crisp outer grid border
	draw_rect(rect, GRID_LINE, false, 2.5)


func _draw_cell(coord: Vector2i, cell_rect: Rect2, cs: float) -> void:
	var center := cell_rect.get_center()
	var bg := PARCHMENT_A if (coord.x + coord.y) % 2 == 0 else PARCHMENT_B

	var home_lane_seat := board_def.is_home_lane_cell(coord)
	var base_seat := board_def.is_base_cell(coord)
	var start_seat := board_def.get_start_seat_at(coord)
	var is_safe := board_def.is_safe_square(coord)
	var is_home := (coord == board_def.home_destination)

	if is_home:
		_draw_central_home(cell_rect, cs)
		draw_rect(cell_rect, GRID_LINE, false, 1.5)
		return

	if home_lane_seat != -1:
		var accent: Color = board_def.seat_accent_colors.get(home_lane_seat, PARCHMENT_A)
		bg = accent.lerp(Color.WHITE, 0.25)
	elif base_seat != -1:
		var base_accent: Color = board_def.seat_accent_colors.get(base_seat, PARCHMENT_A)
		bg = base_accent.lerp(PARCHMENT_A, 0.35)
	elif start_seat != -1:
		var start_accent: Color = board_def.seat_accent_colors.get(start_seat, SAFE_BG)
		bg = start_accent.lerp(SAFE_BG, 0.35)
	elif is_safe:
		bg = SAFE_BG

	draw_rect(cell_rect, bg, true)
	draw_rect(cell_rect, GRID_LINE, false, 1.25)

	# Base resting pad circle
	if base_seat != -1:
		var seat_col: Color = board_def.seat_colors.get(base_seat, GOLD_TRIM)
		draw_circle(center, cs * 0.29, seat_col.lerp(Color.WHITE, 0.72))
		draw_arc(center, cs * 0.29, 0.0, TAU, 32, seat_col, 2.0, true)

	# Home lane directional chevron pointing into (3,3)
	if home_lane_seat != -1:
		var lane_col: Color = board_def.seat_colors.get(home_lane_seat, GOLD_TRIM)
		var dir := Vector2(board_def.home_destination - coord).normalized()
		_draw_chevron(center, dir, cs * 0.20, lane_col.darkened(0.1), 2.5)

	# Safe square X mark
	if is_safe:
		_draw_safe_x(center, cs * 0.26, SAFE_INK if start_seat == -1 else Color("#5E3D12"))

	# Starting square badge ring
	if start_seat != -1:
		var s_col: Color = board_def.seat_colors.get(start_seat, GOLD_TRIM)
		draw_arc(center, cs * 0.39, 0.0, TAU, 32, s_col, 2.4, true)
		# Small entry triangle indicator from base toward start square
		var slots: Array = board_def.base_slots.get(start_seat, [])
		if not slots.is_empty():
			var from_dir := Vector2(coord - (slots[0] as Vector2i)).normalized()
			var edge_pt := center - from_dir * (cs * 0.42)
			draw_circle(edge_pt, cs * 0.065, s_col)


func _draw_central_home(cell_rect: Rect2, cs: float) -> void:
	draw_rect(cell_rect, Color("#FFF7E2"), true)
	var c := cell_rect.get_center()
	var tl := cell_rect.position
	var tr := Vector2(cell_rect.end.x, cell_rect.position.y)
	var br := cell_rect.end
	var bl := Vector2(cell_rect.position.x, cell_rect.end.y)

	# 4 colored triangles matching each seat's home lane entry direction:
	# Seat 0 enters from bottom, Seat 1 from left, Seat 2 from top, Seat 3 from right
	var c0: Color = board_def.seat_colors.get(0, Color.RED).lerp(Color.WHITE, 0.28)
	var c1: Color = board_def.seat_colors.get(1, Color.TEAL).lerp(Color.WHITE, 0.28)
	var c2: Color = board_def.seat_colors.get(2, Color.ORANGE).lerp(Color.WHITE, 0.28)
	var c3: Color = board_def.seat_colors.get(3, Color.BLUE).lerp(Color.WHITE, 0.28)

	draw_colored_polygon(PackedVector2Array([bl, br, c]), c0)
	draw_colored_polygon(PackedVector2Array([tl, bl, c]), c1)
	draw_colored_polygon(PackedVector2Array([tl, tr, c]), c2)
	draw_colored_polygon(PackedVector2Array([tr, br, c]), c3)

	# Diagonal dividers & golden sanctuary lotus diamond
	draw_line(tl, br, GRID_LINE, 1.5)
	draw_line(tr, bl, GRID_LINE, 1.5)
	var r := cs * 0.22
	var diamond := PackedVector2Array([
		c + Vector2(0, -r),
		c + Vector2(r, 0),
		c + Vector2(0, r),
		c + Vector2(-r, 0),
	])
	draw_colored_polygon(diamond, GOLD_LIGHT)
	draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), GRID_LINE, 1.8)
	draw_circle(c, cs * 0.08, GOLD_TRIM)


func _draw_base_enclosures(cs: float) -> void:
	for seat in range(4):
		var slots: Array = board_def.base_slots.get(seat, [])
		if slots.size() < 4:
			continue
		var min_x := 99
		var min_y := 99
		var max_x := -99
		var max_y := -99
		for s in slots:
			var v := s as Vector2i
			min_x = mini(min_x, v.x)
			min_y = mini(min_y, v.y)
			max_x = maxi(max_x, v.x)
			max_y = maxi(max_y, v.y)
		var tl := get_cell_rect(Vector2i(min_x, min_y)).position
		var br := get_cell_rect(Vector2i(max_x, max_y)).end
		var box := Rect2(tl, br - tl)
		var seat_col: Color = board_def.seat_colors.get(seat, GOLD_TRIM)
		var border_w := 4.0 if seat == active_seat_highlight else 2.5
		draw_rect(box.grow(-2.0), seat_col, false, border_w)
		if seat == active_seat_highlight:
			draw_rect(box.grow(-5.5), GOLD_LIGHT, false, 1.6)
		# Subtle corner diamond accent in center of 2x2 base
		var bc := box.get_center()
		var d := cs * 0.11
		var mark := PackedVector2Array([
			bc + Vector2(0, -d), bc + Vector2(d, 0), bc + Vector2(0, d), bc + Vector2(-d, 0)
		])
		draw_colored_polygon(mark, seat_col.lerp(Color.WHITE, 0.35))


func _draw_clockwise_route_guides(cs: float) -> void:
	var path0 := board_def.get_path_for_seat(0)
	if path0.size() < 24:
		return
	# Draw tiny directional chevrons on the 24 outer ring edges
	for i in range(24):
		var a := path0[i]
		var b := path0[(i + 1) % 24]
		var pa := grid_to_local_center(a)
		var pb := grid_to_local_center(b)
		var mid := (pa + pb) * 0.5
		var dir := (pb - pa).normalized()
		_draw_chevron(mid, dir, cs * 0.08, CHEVRON_INK, 1.8)


func _draw_move_preview(cs: float) -> void:
	if not highlighted_path.is_empty():
		var pts := PackedVector2Array()
		for c in highlighted_path:
			pts.append(grid_to_local_center(c))
		if pts.size() >= 2:
			draw_polyline(pts, GOLD_TRIM, 3.2, true)
		for i in range(pts.size()):
			draw_circle(pts[i], cs * 0.08, GOLD_LIGHT)

	if highlighted_dest != Vector2i(-1, -1):
		var c := grid_to_local_center(highlighted_dest)
		var ring_col := Color("#D93025") if highlighted_is_capture else Color("#D49B27")
		draw_circle(c, cs * 0.34, Color(ring_col.r, ring_col.g, ring_col.b, 0.18))
		draw_arc(c, cs * 0.34, 0.0, TAU, 36, ring_col, 3.2, true)


func _draw_safe_x(center: Vector2, radius: float, color: Color) -> void:
	var d := Vector2(radius, radius)
	var d2 := Vector2(radius, -radius)
	draw_line(center - d, center + d, color, 2.8, true)
	draw_line(center - d2, center + d2, color, 2.8, true)
	draw_circle(center, radius * 0.18, color)


func _draw_chevron(center: Vector2, dir: Vector2, size_len: float, color: Color, width: float) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var tip := center + dir * (size_len * 0.55)
	var left := center - dir * (size_len * 0.45) + perp * (size_len * 0.65)
	var right := center - dir * (size_len * 0.45) - perp * (size_len * 0.65)
	draw_polyline(PackedVector2Array([left, tip, right]), color, width, true)
