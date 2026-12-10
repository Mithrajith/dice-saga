class_name PlayerData
extends RefCounted
## Pure gameplay state and statistics for a single player in a match.

var player_id: int = 0
var seat_index: int = 0
var display_name: String = "Player"
var color: Color = Color.WHITE
var accent_color: Color = Color.WHITE
var control_type: PlayerConfig.ControlType = PlayerConfig.ControlType.HUMAN_LOCAL
var ai_difficulty: PlayerConfig.AIDifficulty = PlayerConfig.AIDifficulty.MEDIUM

var tokens: Array[TokenState] = []

# Match statistics
var captures_made: int = 0
var times_captured: int = 0
var rolls_taken: int = 0
var total_steps_moved: int = 0
var bonus_rolls_earned: int = 0


func _init(config: PlayerConfig = null, tokens_per_player: int = 4) -> void:
	if config != null:
		player_id = config.player_id
		seat_index = config.seat_index
		display_name = config.display_name
		color = config.color
		accent_color = config.accent_color
		control_type = config.control_type
		ai_difficulty = config.ai_difficulty

	tokens.clear()
	for i in range(tokens_per_player):
		tokens.append(TokenState.new(player_id, seat_index, i))


func reset_for_new_match(tokens_per_player: int = 4) -> void:
	captures_made = 0
	times_captured = 0
	rolls_taken = 0
	total_steps_moved = 0
	bonus_rolls_earned = 0
	tokens.clear()
	for i in range(tokens_per_player):
		tokens.append(TokenState.new(player_id, seat_index, i))


func get_base_token_count() -> int:
	var count := 0
	for t in tokens:
		if t.is_in_base():
			count += 1
	return count


func get_active_token_count() -> int:
	var count := 0
	for t in tokens:
		if t.is_active():
			count += 1
	return count


func get_home_token_count() -> int:
	var count := 0
	for t in tokens:
		if t.is_home():
			count += 1
	return count


func is_ai() -> bool:
	return control_type == PlayerConfig.ControlType.AI


func get_token_by_id(token_id: String) -> TokenState:
	for t in tokens:
		if t.token_id == token_id:
			return t
	return null
