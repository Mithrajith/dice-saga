class_name BoardController
extends Control
## Renders the traditional 7x7 Ashta Chamma board (cream/parchment grid, 9 X safe squares,
## subtle inner-ring tinting, route directional arrows, and 4 external START staging bases).
## Contains zero gameplay or rule logic.

@export var outer_margin: float = 12.0

var board_def: BoardDefinition
var highlighted_dest: Vector2i = Vector2i(-1, -1)
var highlighted_is_capture: bool = false
var highlighted_path: Array[Vector2i] = []
var active_seat_highlight: int = -1

const BG_WOOD := Color("#2B1C14")
const GOLD_TRIM := Color("#C89B3C")
const GOLD_LIGHT := Color("#E8CA7A")
const PARCHMENT_OUTER := Color("#F7F0CE")
const GREEN_RING_TINT := Color("#E2F2D5")
const SAFE_CELL_BG := Color("#B8CE93")
const DARK_GREEN_X_BG := Color("#7FA858")
const HOME_CELL_BG := Color("#C8E39A")
const GRID_LINE := Color("#1E1712")
const SAFE_X_INK := Color("#1E1712")
const ARROW_INK := Color("#B94832")
const ARROW_FAINT := Color(0.72, 0.28, 0.20, 0.55)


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
	# Reserve ~1.15 cell widths around all 4 sides for the external 6-coin START staging tabs
	var min_dim: float = minf(size.x, size.y) - outer_margin * 2.0
	min_dim = maxf(min_dim, 200.0)
	var grid_dim: float = min_dim * (7.0 / 9.35)
	var origin := (size - Vector2(grid_dim, grid_dim)) * 0.5
	return Rect2(origin, Vector2(grid_dim, grid_dim))


func get_cell_size() -> float:
	var n: int = board_def.grid_size if board_def != null else 7
	return get_board_rect().size.x / float(n)


func get_cell_rect(coord: Vector2i) -> Rect2:
	var rect := get_board_rect()
	var cs := get_cell_size()
	return Rect2(rect.position + Vector2(coord.x * cs, coord.y * cs), Vector2(cs, cs))


func grid_to_local_center(coord: Vector2i) -> Vector2:
	return get_cell_rect(coord).get_center()


func get_staging_tab_rect(seat: int) -> Rect2:
	var cs := get_cell_size()
	var tab_len := cs * 1.06
	var tab_breadth := cs * 1.62
	match seat:
		0: # Bottom below (row=6, col=3)
			var cell := get_cell_rect(BoardDefinition.rc(6, 3))
			return Rect2(cell.get_center().x - tab_breadth * 0.5, cell.end.y + 4.0, tab_breadth, tab_len)
		1: # Left beside (row=3, col=0)
			var cell := get_cell_rect(BoardDefinition.rc(3, 0))
			return Rect2(cell.position.x - tab_len - 4.0, cell.get_center().y - tab_breadth * 0.5, tab_len, tab_breadth)
		2: # Top above (row=0, col=3)
			var cell := get_cell_rect(BoardDefinition.rc(0, 3))
			return Rect2(cell.get_center().x - tab_breadth * 0.5, cell.position.y - tab_len - 4.0, tab_breadth, tab_len)
		_: # Right beside (row=3, col=6)
			var cell := get_cell_rect(BoardDefinition.rc(3, 6))
			return Rect2(cell.end.x + 4.0, cell.get_center().y - tab_breadth * 0.5, tab_len, tab_breadth)


func get_base_slot_local_center(seat: int, token_index: int) -> Vector2:
	var tab := get_staging_tab_rect(seat)
	# Horizontal 3x2 grid for Top/Bottom tabs; Vertical 2x3 grid for Left/Right tabs (6 coins)
	var fx: float
	var fy: float
	if seat == 0 or seat == 2:
		var col := token_index % 3
		var row := token_index / 3
		fx = [0.22, 0.50, 0.78][col]
		fy = 0.30 if row == 0 else 0.70
	else:
		var col := token_index % 2
		var row := token_index / 2
		fx = 0.30 if col == 0 else 0.70
		fy = [0.22, 0.50, 0.78][row]
	return Vector2(tab.position.x + tab.size.x * fx, tab.position.y + tab.size.y * fy)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if board_def == null:
		return

	var rect := get_board_rect()
	var cs := get_cell_size()

	# Traditional parchment frame around the 7x7 board + staging areas
	var outer_frame := rect.grow(cs * 1.12)
	draw_rect(outer_frame, BG_WOOD, true)
	draw_rect(outer_frame, GOLD_TRIM, false, 3.0)
	draw_rect(rect.grow(8.0), Color("#EFE6B8"), true)
	draw_rect(rect.grow(8.0), GRID_LINE, false, 2.0)

	# Draw 4 external START staging bases
	for seat in range(4):
		_draw_staging_tab(seat, cs)

	# Draw all 49 cells of the 7x7 board
	for coord in board_def.cell_coordinates:
		_draw_cell(coord, get_cell_rect(coord), cs)

	# Draw directional route arrows matching the authoritative reference diagram
	_draw_route_arrows(cs)

	# Draw hover move preview path & destination highlight
	_draw_move_preview(cs)

	# Bold outer grid border
	draw_rect(rect, GRID_LINE, false, 3.0)


func _draw_staging_tab(seat: int, cs: float) -> void:
	var tab := get_staging_tab_rect(seat)
	var seat_col: Color = board_def.seat_colors.get(seat, GOLD_TRIM)
	var accent: Color = board_def.seat_accent_colors.get(seat, PARCHMENT_OUTER)
	var fill := accent.lerp(PARCHMENT_OUTER, 0.35)

	draw_rect(tab, fill, true)
	var border_w := 3.5 if seat == active_seat_highlight else 2.2
	var border_col := GOLD_LIGHT if seat == active_seat_highlight else seat_col
	draw_rect(tab, border_col, false, border_w)

	# 6 resting pads for coins in base
	for i in range(6):
		var slot_c := get_base_slot_local_center(seat, i)
		draw_circle(slot_c, cs * 0.14, seat_col.lerp(Color.WHITE, 0.72))
		draw_arc(slot_c, cs * 0.14, 0.0, TAU, 24, seat_col, 1.4, true)

	# Entry arrow from staging tab into player's start square
	var start_coord: Vector2i = board_def.player_starts.get(seat, Vector2i(3, 6))
	var start_c := grid_to_local_center(start_coord)
	var tab_c := tab.get_center()
	var dir := (start_c - tab_c).normalized()
	var arrow_pt := (tab_c + start_c) * 0.5 + dir * (cs * 0.08)
	_draw_arrow(arrow_pt - dir * (cs * 0.16), arrow_pt + dir * (cs * 0.12), seat_col, 2.4, cs * 0.11)


func _draw_cell(coord: Vector2i, cell_rect: Rect2, cs: float) -> void:
	var center := cell_rect.get_center()
	var is_safe := board_def.is_safe_square(coord)
	var is_inner_pair_box := board_def.is_inner_pairing_box(coord)
	var is_home := (coord == board_def.home_destination)
	var start_seat := board_def.get_start_seat_at(coord)
	var in_inner := board_def.is_middle_ring_cell(coord) or board_def.is_inner_ring_cell(coord)

	var bg := PARCHMENT_OUTER
	if is_home:
		bg = HOME_CELL_BG
	elif is_inner_pair_box:
		bg = DARK_GREEN_X_BG
	elif is_safe:
		bg = SAFE_CELL_BG
	elif in_inner:
		bg = GREEN_RING_TINT

	draw_rect(cell_rect, bg, true)
	draw_rect(cell_rect, GRID_LINE, false, 1.8)

	# Subtle colored tint ring on the 4 starting squares so each player's entry point is unmistakable
	if start_seat != -1:
		var s_col: Color = board_def.seat_colors.get(start_seat, GOLD_TRIM)
		draw_rect(cell_rect.grow(-3.0), Color(s_col.r, s_col.g, s_col.b, 0.45), false, 3.0)

	# Bold traditional X on all 9 safe squares: (0,3),(1,1),(1,5),(3,0),(3,3),(3,6),(5,1),(5,5),(6,3)
	if is_safe:
		var inset := cs * 0.04
		var tl := cell_rect.position + Vector2(inset, inset)
		var br := cell_rect.end - Vector2(inset, inset)
		var tr := Vector2(br.x, tl.y)
		var bl := Vector2(tl.x, br.y)
		draw_line(tl, br, SAFE_X_INK, 2.2, true)
		draw_line(tr, bl, SAFE_X_INK, 2.2, true)

	if is_home:
		var r := cs * 0.28
		var diamond := PackedVector2Array([
			center + Vector2(0, -r),
			center + Vector2(r, 0),
			center + Vector2(0, r),
			center + Vector2(-r, 0),
		])
		draw_colored_polygon(diamond, Color("#FFF7D6", 0.92))
		draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), GRID_LINE, 1.6)
		var crown := AssetLibrary.get_crown_icon()
		if crown != null:
			var icon_sz := Vector2(cs * 0.36, cs * 0.36)
			draw_texture_rect(crown, Rect2(center - icon_sz * 0.5, icon_sz), false, Color("#8A5A12"))
		else:
			var font := ThemeDB.fallback_font
			var font_size := maxi(10, int(cs * 0.19))
			var text_size := font.get_string_size("HOME", HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
			draw_string(font, center + Vector2(-text_size.x * 0.5, font_size * 0.35), "HOME", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, GRID_LINE)


func _draw_route_arrows(cs: float) -> void:
	# 1. Outer counter-clockwise guide arrows at representative mid-segments
	var outer_segments := [
		[BoardDefinition.rc(6, 4), BoardDefinition.rc(6, 5)],
		[BoardDefinition.rc(2, 6), BoardDefinition.rc(1, 6)],
		[BoardDefinition.rc(0, 2), BoardDefinition.rc(0, 1)],
		[BoardDefinition.rc(4, 0), BoardDefinition.rc(5, 0)],
	]
	for seg in outer_segments:
		_draw_cell_arrow(seg[0], seg[1], ARROW_FAINT, cs, 1.8)

	# 2. Diagonal transitions from outer ring into 5x5 middle corners
	for seat in range(4):
		var pair: Array = board_def.diagonal_transitions.get(seat, [])
		if pair.size() == 2:
			_draw_cell_arrow(pair[0], pair[1], ARROW_INK, cs, 2.2)

	# 3. 5x5 middle clockwise arrows
	var mid_segments := [
		[BoardDefinition.rc(4, 1), BoardDefinition.rc(3, 1)],
		[BoardDefinition.rc(1, 2), BoardDefinition.rc(1, 3)],
		[BoardDefinition.rc(2, 5), BoardDefinition.rc(3, 5)],
		[BoardDefinition.rc(5, 4), BoardDefinition.rc(5, 3)],
	]
	for seg in mid_segments:
		_draw_cell_arrow(seg[0], seg[1], ARROW_FAINT, cs, 1.8)

	# 4. 3x3 inner clockwise arrows & final HOME entries
	var inner_segments := [
		[BoardDefinition.rc(4, 2), BoardDefinition.rc(3, 2)],
		[BoardDefinition.rc(2, 2), BoardDefinition.rc(2, 3)],
		[BoardDefinition.rc(2, 4), BoardDefinition.rc(3, 4)],
		[BoardDefinition.rc(4, 4), BoardDefinition.rc(4, 3)],
	]
	for seg in inner_segments:
		_draw_cell_arrow(seg[0], seg[1], ARROW_FAINT, cs, 1.8)

	for seat in range(4):
		var entry_cell: Vector2i = board_def.home_entry_cells.get(seat, Vector2i(-1, -1))
		if entry_cell != Vector2i(-1, -1):
			_draw_cell_arrow(entry_cell, board_def.home_destination, ARROW_INK, cs, 2.2)


func _draw_cell_arrow(from_c: Vector2i, to_c: Vector2i, color: Color, cs: float, width: float) -> void:
	var a := grid_to_local_center(from_c)
	var b := grid_to_local_center(to_c)
	var dir := (b - a).normalized()
	var mid := (a + b) * 0.5
	_draw_arrow(mid - dir * (cs * 0.22), mid + dir * (cs * 0.22), color, width, cs * 0.11)


func _draw_arrow(from_pt: Vector2, to_pt: Vector2, color: Color, width: float, head_len: float) -> void:
	draw_line(from_pt, to_pt, color, width, true)
	var dir := (to_pt - from_pt).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var left := to_pt - dir * head_len + perp * (head_len * 0.6)
	var right := to_pt - dir * head_len - perp * (head_len * 0.6)
	draw_polyline(PackedVector2Array([left, to_pt, right]), color, width, true)


func _draw_move_preview(cs: float) -> void:
	if not highlighted_path.is_empty():
		var pts := PackedVector2Array()
		for c in highlighted_path:
			pts.append(grid_to_local_center(c))
		if pts.size() >= 2:
			draw_polyline(pts, GOLD_TRIM, 3.2, true)
		for p in pts:
			draw_circle(p, cs * 0.08, GOLD_LIGHT)

	if highlighted_dest != Vector2i(-1, -1):
		var c := grid_to_local_center(highlighted_dest)
		var ring_col := Color("#D93025") if highlighted_is_capture else Color("#D49B27")
		draw_circle(c, cs * 0.34, Color(ring_col.r, ring_col.g, ring_col.b, 0.20))
		draw_arc(c, cs * 0.34, 0.0, TAU, 36, ring_col, 3.2, true)
