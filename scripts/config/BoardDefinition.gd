class_name BoardDefinition
extends Resource
## Data-driven, renderer-independent board geometry for AshtaArena.
##
## IMPORTANT: This default 7x7 layout is a clearly labelled configurable
## prototype layout inspired by Ashta Chamma mechanics, NOT an authenticated
## historical/traditional board layout. All coordinates and routes are stored
## as data and can be swapped without modifying gameplay or rendering code.

@export var layout_name: String = "AshtaArena Configurable Prototype (7x7)"
@export var is_authenticated_traditional_board: bool = false
@export var grid_size: int = 7
@export var cell_coordinates: Array[Vector2i] = []
@export var home_destination: Vector2i = Vector2i(3, 3)
@export var safe_squares: Array[Vector2i] = []

## Keyed by seat index (0..3):
## 0 = Bottom-Left, 1 = Top-Left, 2 = Top-Right, 3 = Bottom-Right (clockwise)
@export var player_starts: Dictionary = {}
@export var player_paths: Dictionary = {}
@export var home_lanes: Dictionary = {}
@export var base_slots: Dictionary = {}
@export var seat_names: Dictionary = {}
@export var seat_colors: Dictionary = {}
@export var seat_accent_colors: Dictionary = {}


static func create_default_prototype() -> BoardDefinition:
	var board := BoardDefinition.new()
	board.layout_name = "AshtaArena Configurable Prototype (7x7)"
	board.is_authenticated_traditional_board = false
	board.grid_size = 7
	board.home_destination = Vector2i(3, 3)

	board.cell_coordinates.clear()
	for y in range(board.grid_size):
		for x in range(board.grid_size):
			board.cell_coordinates.append(Vector2i(x, y))

	# 24-cell clockwise perimeter ring starting at (0,0)
	var outer_ring: Array[Vector2i] = []
	for x in range(7):
		outer_ring.append(Vector2i(x, 0))
	for y in range(1, 7):
		outer_ring.append(Vector2i(6, y))
	for x in range(5, -1, -1):
		outer_ring.append(Vector2i(x, 6))
	for y in range(5, 0, -1):
		outer_ring.append(Vector2i(0, y))

	# Four starting squares (clockwise around perimeter)
	board.player_starts = {
		0: Vector2i(2, 6),
		1: Vector2i(0, 2),
		2: Vector2i(4, 0),
		3: Vector2i(6, 4),
	}

	# Player-specific orthogonal home lanes leading into (3, 3)
	var lane_0: Array[Vector2i] = [Vector2i(3, 5), Vector2i(3, 4)]
	var lane_1: Array[Vector2i] = [Vector2i(1, 3), Vector2i(2, 3)]
	var lane_2: Array[Vector2i] = [Vector2i(3, 1), Vector2i(3, 2)]
	var lane_3: Array[Vector2i] = [Vector2i(5, 3), Vector2i(4, 3)]
	board.home_lanes = {
		0: lane_0,
		1: lane_1,
		2: lane_2,
		3: lane_3,
	}

	# 2x2 inner quadrants serve as each player's 4-token base
	var base_0: Array[Vector2i] = [Vector2i(1, 4), Vector2i(2, 4), Vector2i(1, 5), Vector2i(2, 5)]
	var base_1: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]
	var base_2: Array[Vector2i] = [Vector2i(4, 1), Vector2i(5, 1), Vector2i(4, 2), Vector2i(5, 2)]
	var base_3: Array[Vector2i] = [Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5), Vector2i(5, 5)]
	board.base_slots = {
		0: base_0,
		1: base_1,
		2: base_2,
		3: base_3,
	}

	# Build each seat's full clockwise route: 24 outer cells + 2 home lane cells + home (3,3)
	for seat in range(4):
		var start_coord: Vector2i = board.player_starts[seat]
		var start_idx: int = outer_ring.find(start_coord)
		var path: Array[Vector2i] = []
		for offset in range(outer_ring.size()):
			path.append(outer_ring[(start_idx + offset) % outer_ring.size()])
		var lane: Array[Vector2i] = board.home_lanes[seat]
		for cell in lane:
			path.append(cell)
		path.append(board.home_destination)
		board.player_paths[seat] = path

	# 8 symmetrical safe squares marked with X: the 4 start squares + 4 outer corners
	board.safe_squares = [
		Vector2i(2, 6),
		Vector2i(0, 2),
		Vector2i(4, 0),
		Vector2i(6, 4),
		Vector2i(0, 6),
		Vector2i(0, 0),
		Vector2i(6, 0),
		Vector2i(6, 6),
	]

	board.seat_names = {
		0: "Crimson",
		1: "Peacock",
		2: "Saffron",
		3: "Indigo",
	}

	board.seat_colors = {
		0: Color("#C83E37"), # Rich Vermilion
		1: Color("#1E7E7A"), # Peacock Teal
		2: Color("#D98A1C"), # Saffron Gold
		3: Color("#4E48A3"), # Royal Indigo
	}

	board.seat_accent_colors = {
		0: Color("#F5D0CD"),
		1: Color("#C8EAE8"),
		2: Color("#FAE4BD"),
		3: Color("#D6D4F2"),
	}

	return board


static func get_active_seats_for_player_count(player_count: int) -> Array[int]:
	match clampi(player_count, 2, 4):
		2:
			# Diagonally opposite seats for balanced 2-player symmetry
			return [0, 2]
		3:
			# Clockwise order around the board
			return [0, 1, 2]
		_:
			return [0, 1, 2, 3]


func is_safe_square(coord: Vector2i) -> bool:
	return safe_squares.has(coord)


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


func get_base_slot_coord(seat: int, token_index: int) -> Vector2i:
	if base_slots.has(seat):
		var slots: Array = base_slots[seat]
		if token_index >= 0 and token_index < slots.size():
			return slots[token_index] as Vector2i
	return Vector2i(-1, -1)


func is_home_lane_cell(coord: Vector2i) -> int:
	for seat in home_lanes.keys():
		var lane: Array = home_lanes[seat]
		if lane.has(coord):
			return int(seat)
	return -1


func is_base_cell(coord: Vector2i) -> int:
	for seat in base_slots.keys():
		var slots: Array = base_slots[seat]
		if slots.has(coord):
			return int(seat)
	return -1


func get_start_seat_at(coord: Vector2i) -> int:
	for seat in player_starts.keys():
		if player_starts[seat] == coord:
			return int(seat)
	return -1


func validate() -> Array[String]:
	var errors: Array[String] = []
	if cell_coordinates.size() != grid_size * grid_size:
		errors.append("Expected %d cells, got %d" % [grid_size * grid_size, cell_coordinates.size()])

	for seat in range(4):
		var path := get_path_for_seat(seat)
		if path.is_empty():
			errors.append("Missing path for seat %d" % seat)
			continue
		if path[0] != player_starts.get(seat, Vector2i(-1, -1)):
			errors.append("Seat %d path does not begin at start square" % seat)
		if path[path.size() - 1] != home_destination:
			errors.append("Seat %d path does not end at home_destination" % seat)
		for i in range(path.size() - 1):
			var delta := path[i + 1] - path[i]
			if absi(delta.x) + absi(delta.y) != 1:
				errors.append("Seat %d non-orthogonal step from %s to %s" % [seat, path[i], path[i + 1]])
		var slots: Array = base_slots.get(seat, [])
		if slots.size() != 4:
			errors.append("Seat %d must have 4 base slots" % seat)

	return errors
