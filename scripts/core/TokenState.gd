class_name TokenState
extends RefCounted
## Pure gameplay data model for a single board token/coin, including pairing state.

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
var progress: int = -1 # -1 = in staging base; 0..48 = index along player's route
var paired_with_id: String = ""


func _init(p_owner_id: int = 0, p_seat_index: int = 0, p_token_index: int = 0) -> void:
	owner_id = p_owner_id
	seat_index = p_seat_index
	token_index = p_token_index
	token_id = "p%d_t%d" % [p_owner_id, p_token_index]
	reset_to_base()


func reset_to_base() -> void:
	state = LocationState.BASE
	progress = -1
	paired_with_id = ""


func is_paired() -> bool:
	return not paired_with_id.is_empty()


func clear_pair() -> void:
	paired_with_id = ""


func get_board_coord(board: BoardDefinition) -> Vector2i:
	if state == LocationState.BASE:
		return Vector2i(-1, -1)
	return board.get_coord_at_progress(seat_index, progress)


func is_in_base() -> bool:
	return state == LocationState.BASE


func is_active() -> bool:
	return state == LocationState.ACTIVE


func is_home() -> bool:
	return state == LocationState.HOME
