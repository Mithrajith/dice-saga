class_name TokenState
extends RefCounted
## Pure gameplay data model for a single board token.

enum LocationState {
	BASE,
	ACTIVE,
	HOME,
}

var token_id: String = ""
var owner_id: int = 0
var seat_index: int = 0
var token_index: int = 0
var state: LocationState = LocationState.BASE
var progress: int = -1 # -1 = in base; 0..max_progress = index on player's path


func _init(p_owner_id: int = 0, p_seat_index: int = 0, p_token_index: int = 0) -> void:
	owner_id = p_owner_id
	seat_index = p_seat_index
	token_index = p_token_index
	token_id = "p%d_t%d" % [p_owner_id, p_token_index]
	reset_to_base()


func reset_to_base() -> void:
	state = LocationState.BASE
	progress = -1


func get_board_coord(board: BoardDefinition) -> Vector2i:
	match state:
		LocationState.BASE:
			return board.get_base_slot_coord(seat_index, token_index)
		LocationState.ACTIVE, LocationState.HOME:
			return board.get_coord_at_progress(seat_index, progress)
	return Vector2i(-1, -1)


func is_in_base() -> bool:
	return state == LocationState.BASE


func is_active() -> bool:
	return state == LocationState.ACTIVE


func is_home() -> bool:
	return state == LocationState.HOME
