class_name BoardDefinition
extends Resource
## Authoritative 7x7 Ashta Chamma board geometry and route definition.
##
## Coordinate convention:
## - Grid has 7 rows (0..6, top to bottom) and 7 columns (0..6, left to right).
## - Logic stores Vector2i(col, row) for Godot 2D compatibility; helper rc(row, col)
##   converts zero-based (row, col) coordinates directly to Vector2i(col, row).
## - Base staging areas sit adjacent outside the 4 middle edge starting squares
##   (modeled with negative/7 coordinates for renderer mapping, never used as route cells).

@export var layout_name: String = "Ashta Chamma Traditional 7x7"
@export var is_authenticated_traditional_board: bool = true
@export var grid_size: int = 7
@export var cell_coordinates: Array[Vector2i] = []
@export var home_destination: Vector2i = Vector2i(3, 3) # (row=3, col=3)
@export var safe_squares: Array[Vector2i] = []

## Keyed by seat index (0..3, clockwise around the board):
## 0 = Bottom (row 6, col 3), 1 = Left (row 3, col 0),
## 2 = Top (row 0, col 3),    3 = Right (row 3, col 6)
@export var player_starts: Dictionary = {}
@export var player_paths: Dictionary = {}
@export var home_entry_cells: Dictionary = {}
@export var diagonal_transitions: Dictionary = {}
@export var inner_pairing_boxes: Array[Vector2i] = []
@export var seat_names: Dictionary = {}
@export var seat_colors: Dictionary = {}
@export var seat_accent_colors: Dictionary = {}


static func rc(row: int, col: int) -> Vector2i:
	## Converts zero-based (row, col) board coordinates to Vector2i(col, row).
	return Vector2i(col, row)


static func to_row_col(coord: Vector2i) -> Vector2i:
	## Returns Vector2i(row, col) for human-readable logging/assertions.
	return Vector2i(coord.y, coord.x)


static func create_traditional_7x7() -> BoardDefinition:
	var board := BoardDefinition.new()
	board.layout_name = "Ashta Chamma Traditional 7x7"
	board.is_authenticated_traditional_board = true
	board.grid_size = 7
	board.home_destination = rc(3, 3)

	board.cell_coordinates.clear()
	for r in range(board.grid_size):
		for c in range(board.grid_size):
			board.cell_coordinates.append(rc(r, c))

	# 9 X-marked safe squares using zero-based (row, col):
	# (0,3), (1,1), (1,5), (3,0), (3,3), (3,6), (5,1), (5,5), (6,3)
	board.safe_squares = [
		rc(0, 3),
		rc(1, 1),
		rc(1, 5),
		rc(3, 0),
		rc(3, 3),
		rc(3, 6),
		rc(5, 1),
		rc(5, 5),
		rc(6, 3),
	]

	# The 4 inner dark-green X boxes where same-color coins can share a box and become paired
	board.inner_pairing_boxes = [
		rc(1, 1),
		rc(1, 5),
		rc(5, 1),
		rc(5, 5),
	]

	# Four starting squares at the middle of each side
	board.player_starts = {
		0: rc(6, 3), # Bottom
		1: rc(3, 0), # Left
		2: rc(0, 3), # Top
		3: rc(3, 6), # Right
	}

	# Outer perimeter (24 cells) moving COUNTER-CLOCKWISE from (6,3)
	var outer_ccw: Array[Vector2i] = [
		rc(6, 3), rc(6, 4), rc(6, 5), rc(6, 6),
		rc(5, 6), rc(4, 6), rc(3, 6), rc(2, 6), rc(1, 6), rc(0, 6),
		rc(0, 5), rc(0, 4), rc(0, 3), rc(0, 2), rc(0, 1), rc(0, 0),
		rc(1, 0), rc(2, 0), rc(3, 0), rc(4, 0), rc(5, 0), rc(6, 0),
		rc(6, 1), rc(6, 2),
	]

	# Middle 5x5 ring (16 cells) moving CLOCKWISE from (5,1)
	var middle_cw: Array[Vector2i] = [
		rc(5, 1), rc(4, 1), rc(3, 1), rc(2, 1), rc(1, 1),
		rc(1, 2), rc(1, 3), rc(1, 4), rc(1, 5),
		rc(2, 5), rc(3, 5), rc(4, 5), rc(5, 5),
		rc(5, 4), rc(5, 3), rc(5, 2),
	]

	# Inner 3x3 ring (8 cells) moving CLOCKWISE from (4,2)
	var inner_cw: Array[Vector2i] = [
		rc(4, 2), rc(3, 2), rc(2, 2), rc(2, 3),
		rc(2, 4), rc(3, 4), rc(4, 4), rc(4, 3),
	]

	# Entry points into middle & inner rings per seat
	var middle_entry_by_seat := {
		0: rc(5, 1), # Bottom transitions diagonally (6,2) -> (5,1)
		1: rc(1, 1), # Left transitions diagonally (2,0) -> (1,1)
		2: rc(1, 5), # Top transitions diagonally (0,4) -> (1,5)
		3: rc(5, 5), # Right transitions diagonally (4,6) -> (5,5)
	}
	var inner_entry_by_seat := {
		0: rc(4, 2), # Bottom steps orthogonally (5,2) -> (4,2)
		1: rc(2, 2), # Left steps orthogonally (2,1) -> (2,2)
		2: rc(2, 4), # Top steps orthogonally (1,4) -> (2,4)
		3: rc(4, 4), # Right steps orthogonally (4,5) -> (4,4)
	}

	board.diagonal_transitions = {
		0: [rc(6, 2), rc(5, 1)],
		1: [rc(2, 0), rc(1, 1)],
		2: [rc(0, 4), rc(1, 5)],
		3: [rc(4, 6), rc(5, 5)],
	}

	board.home_entry_cells = {
		0: rc(4, 3), # Enters HOME upward
		1: rc(3, 2), # Enters HOME rightward
		2: rc(2, 3), # Enters HOME downward
		3: rc(3, 4), # Enters HOME leftward
	}

	for seat in range(4):
		var path: Array[Vector2i] = []

		# 1. Outer 24 cells (counter-clockwise) starting at seat's middle edge
		var o_start: int = outer_ccw.find(board.player_starts[seat])
		for i in range(outer_ccw.size()):
			path.append(outer_ccw[(o_start + i) % outer_ccw.size()])

		# 2. Middle 16 cells (clockwise) starting from diagonal corner X
		var m_start: int = middle_cw.find(middle_entry_by_seat[seat])
		for i in range(middle_cw.size()):
			path.append(middle_cw[(m_start + i) % middle_cw.size()])

		# 3. Inner 8 cells (clockwise) ending directly adjacent to HOME
		var i_start: int = inner_cw.find(inner_entry_by_seat[seat])
		for i in range(inner_cw.size()):
			path.append(inner_cw[(i_start + i) % inner_cw.size()])

		# 4. Central HOME destination (3, 3)
		path.append(board.home_destination)
		board.player_paths[seat] = path

	board.seat_names = {
		0: "Crimson",
		1: "Peacock",
		2: "Saffron",
		3: "Indigo",
	}

	board.seat_colors = {
		0: Color("#C83E37"),
		1: Color("#1E7E7A"),
		2: Color("#D98A1C"),
		3: Color("#4E48A3"),
	}

	board.seat_accent_colors = {
		0: Color("#F5D0CD"),
		1: Color("#C8EAE8"),
		2: Color("#FAE4BD"),
		3: Color("#D6D4F2"),
	}

	return board


static func create_default_prototype() -> BoardDefinition:
	return create_traditional_7x7()


static func get_active_seats_for_player_count(player_count: int) -> Array[int]:
	match clampi(player_count, 2, 4):
		2:
			return [0, 2] # Opposite sides (Bottom vs Top)
		3:
			return [0, 1, 2] # Clockwise
		_:
			return [0, 1, 2, 3] # Clockwise


func is_safe_square(coord: Vector2i) -> bool:
	return safe_squares.has(coord)


func is_inner_pairing_box(coord: Vector2i) -> bool:
	return inner_pairing_boxes.has(coord)


func is_inner_zone_progress(progress: int) -> bool:
	return progress >= 24


func get_path_for_seat(seat: int) -> Array[Vector2i]:
	if player_paths.has(seat):
		var raw: Array = player_paths[seat]
		var typed: Array[Vector2i] = []
		for item in raw:
			typed.append(item as Vector2i)
		return typed
	return []


func get_max_progress(seat: int) -> int:
	return get_path_for_seat(seat).size() - 1


func get_coord_at_progress(seat: int, progress: int) -> Vector2i:
	var path := get_path_for_seat(seat)
	if progress >= 0 and progress < path.size():
		return path[progress]
	return Vector2i(-1, -1)


func get_start_seat_at(coord: Vector2i) -> int:
	for seat in player_starts.keys():
		if player_starts[seat] == coord:
			return int(seat)
	return -1


func is_middle_ring_cell(coord: Vector2i) -> bool:
	var c := coord.x
	var r := coord.y
	if r < 1 or r > 5 or c < 1 or c > 5:
		return false
	return r == 1 or r == 5 or c == 1 or c == 5


func is_inner_ring_cell(coord: Vector2i) -> bool:
	var c := coord.x
	var r := coord.y
	if r < 2 or r > 4 or c < 2 or c > 4:
		return false
	return coord != home_destination


func validate() -> Array[String]:
	var errors: Array[String] = []
	if cell_coordinates.size() != 49:
		errors.append("Expected 49 cells, got %d" % cell_coordinates.size())
	if safe_squares.size() != 9:
		errors.append("Expected 9 safe squares, got %d" % safe_squares.size())

	var expected_safe := [
		rc(0, 3), rc(1, 1), rc(1, 5),
		rc(3, 0), rc(3, 3), rc(3, 6),
		rc(5, 1), rc(5, 5), rc(6, 3),
	]
	for es in expected_safe:
		if not safe_squares.has(es):
			errors.append("Missing safe square at (row=%d, col=%d)" % [es.y, es.x])

	for seat in range(4):
		var path := get_path_for_seat(seat)
		if path.size() != 49:
			errors.append("Seat %d expected 49-cell route, got %d" % [seat, path.size()])
			continue
		if path[0] != player_starts.get(seat, Vector2i(-1, -1)):
			errors.append("Seat %d path does not begin at start square" % seat)
		if path[path.size() - 1] != home_destination:
			errors.append("Seat %d path does not end at (3,3) HOME" % seat)

		# Verify all 49 cells appear exactly once in each player's route
		var unique: Dictionary = {}
		for cell in path:
			unique[cell] = true
		if unique.size() != 49:
			errors.append("Seat %d route does not visit all 49 unique cells" % seat)

		# Verify step adjacency: 1 diagonal transition at step 23->24, orthogonal everywhere else
		for i in range(path.size() - 1):
			var delta := path[i + 1] - path[i]
			var manhattan := absi(delta.x) + absi(delta.y)
			if i == 23:
				if absi(delta.x) != 1 or absi(delta.y) != 1:
					errors.append("Seat %d step 23->24 must be diagonal transition" % seat)
			else:
				if manhattan != 1:
					errors.append("Seat %d non-orthogonal step %d->%d from %s to %s" % [
						seat, i, i + 1, path[i], path[i + 1]
					])

	return errors
