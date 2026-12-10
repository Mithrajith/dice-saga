class_name RuleEngine
extends RefCounted
## Stateless, deterministic rule evaluator for AshtaArena using independent die values.
## Completely independent of UI and rendering.


class MoveOption extends RefCounted:
	enum MoveType {
		ENTER,
		ADVANCE,
	}

	var move_type: MoveType = MoveType.ADVANCE
	var die_value: int = 0
	var token: TokenState
	var from_progress: int = -1
	var to_progress: int = 0
	var from_coord: Vector2i = Vector2i(-1, -1)
	var to_coord: Vector2i = Vector2i(-1, -1)
	var step_coords: Array[Vector2i] = []
	var reaches_home: bool = false
	var lands_on_safe_square: bool = false
	var will_capture: Array[TokenState] = []

	func get_steps_count() -> int:
		if move_type == MoveType.ENTER:
			return 1
		return to_progress - from_progress


class MoveResult extends RefCounted:
	var executed: bool = false
	var die_index: int = 0
	var die_value: int = 0
	var move: MoveOption
	var captured_tokens: Array[TokenState] = []
	var grants_bonus_roll: bool = false
	var player_won: bool = false
	var summary_text: String = ""


static func can_token_enter(
		token: TokenState,
		player: PlayerData,
		die_value: int,
		board: BoardDefinition,
		rules: GameRulesConfig
) -> bool:
	if token == null or not token.is_in_base():
		return false
	if not rules.is_entry_die_value(die_value):
		return false
	if not rules.allow_own_token_stacking:
		var start_coord: Vector2i = board.get_coord_at_progress(player.seat_index, 0)
		for own in player.tokens:
			if own.is_active() and own.get_board_coord(board) == start_coord:
				return false
	return true


static func can_token_move(
		token: TokenState,
		player: PlayerData,
		die_value: int,
		board: BoardDefinition,
		rules: GameRulesConfig
) -> bool:
	if token == null or not token.is_active():
		return false
	if die_value <= 0:
		return false
	var max_progress: int = board.get_max_progress(player.seat_index)
	var target_progress: int = token.progress + die_value
	if rules.require_exact_home_roll and target_progress > max_progress:
		return false
	target_progress = mini(target_progress, max_progress)
	if not rules.allow_own_token_stacking and target_progress < max_progress:
		var dest_coord: Vector2i = board.get_coord_at_progress(player.seat_index, target_progress)
		for own in player.tokens:
			if own != token and own.is_active() and own.get_board_coord(board) == dest_coord:
				return false
	return true


static func get_capturable_tokens_at(
		coord: Vector2i,
		moving_player_id: int,
		all_players: Array[PlayerData],
		board: BoardDefinition
) -> Array[TokenState]:
	var targets: Array[TokenState] = []
	if coord == board.home_destination:
		return targets
	if board.is_safe_square(coord):
		return targets
	for other in all_players:
		if other.player_id == moving_player_id:
			continue
		for t in other.tokens:
			if t.is_active() and t.get_board_coord(board) == coord:
				targets.append(t)
	return targets


static func get_legal_moves_for_die(
		player: PlayerData,
		all_players: Array[PlayerData],
		die_value: int,
		board: BoardDefinition,
		rules: GameRulesConfig
) -> Array[MoveOption]:
	var moves: Array[MoveOption] = []
	if player == null or die_value <= 0:
		return moves

	var max_progress: int = board.get_max_progress(player.seat_index)

	for token in player.tokens:
		if can_token_enter(token, player, die_value, board, rules):
			var enter_move := MoveOption.new()
			enter_move.move_type = MoveOption.MoveType.ENTER
			enter_move.die_value = die_value
			enter_move.token = token
			enter_move.from_progress = -1
			enter_move.to_progress = 0
			enter_move.from_coord = Vector2i(-1, -1)
			enter_move.to_coord = board.get_coord_at_progress(player.seat_index, 0)
			enter_move.step_coords = [enter_move.to_coord]
			enter_move.reaches_home = (0 == max_progress)
			enter_move.lands_on_safe_square = board.is_safe_square(enter_move.to_coord)
			enter_move.will_capture = get_capturable_tokens_at(
				enter_move.to_coord, player.player_id, all_players, board
			)
			moves.append(enter_move)
		elif can_token_move(token, player, die_value, board, rules):
			var adv := MoveOption.new()
			adv.move_type = MoveOption.MoveType.ADVANCE
			adv.die_value = die_value
			adv.token = token
			adv.from_progress = token.progress
			adv.to_progress = mini(token.progress + die_value, max_progress)
			adv.from_coord = token.get_board_coord(board)
			adv.to_coord = board.get_coord_at_progress(player.seat_index, adv.to_progress)
			var steps: Array[Vector2i] = []
			for p in range(adv.from_progress + 1, adv.to_progress + 1):
				steps.append(board.get_coord_at_progress(player.seat_index, p))
			adv.step_coords = steps
			adv.reaches_home = (adv.to_progress == max_progress)
			adv.lands_on_safe_square = board.is_safe_square(adv.to_coord)
			adv.will_capture = get_capturable_tokens_at(
				adv.to_coord, player.player_id, all_players, board
			)
			moves.append(adv)

	return moves


static func validate_move_for_die(
		move: MoveOption,
		player: PlayerData,
		die_value: int,
		board: BoardDefinition,
		rules: GameRulesConfig
) -> bool:
	if move == null or move.token == null or player == null:
		return false
	if move.token.owner_id != player.player_id:
		return false
	if move.die_value != die_value:
		return false
	if move.move_type == MoveOption.MoveType.ENTER:
		return can_token_enter(move.token, player, die_value, board, rules)
	return can_token_move(move.token, player, die_value, board, rules)


static func apply_move(
		move: MoveOption,
		die_index: int,
		moving_player: PlayerData,
		all_players: Array[PlayerData],
		board: BoardDefinition,
		rules: GameRulesConfig
) -> MoveResult:
	var result := MoveResult.new()
	if not validate_move_for_die(move, moving_player, move.die_value, board, rules):
		return result

	var max_progress: int = board.get_max_progress(moving_player.seat_index)
	var token := move.token

	if move.move_type == MoveOption.MoveType.ENTER:
		token.state = TokenState.LocationState.ACTIVE
		token.progress = 0
		moving_player.total_steps_moved += 1
	else:
		var steps_moved := move.to_progress - move.from_progress
		token.progress = move.to_progress
		moving_player.total_steps_moved += steps_moved
		if move.to_progress >= max_progress:
			token.state = TokenState.LocationState.HOME

	var captured := get_capturable_tokens_at(
		move.to_coord, moving_player.player_id, all_players, board
	)
	for cap in captured:
		cap.reset_to_base()
		var victim := _find_player_by_id(all_players, cap.owner_id)
		if victim != null:
			victim.times_captured += 1
	moving_player.captures_made += captured.size()
	result.captured_tokens = captured

	var bonus := false
	if not captured.is_empty() and rules.capture_grants_bonus_roll:
		bonus = true
	if move.lands_on_safe_square and rules.safe_squares_grant_bonus_roll:
		bonus = true
	if move.reaches_home and rules.bonus_roll_on_home:
		bonus = true

	result.player_won = check_victory(moving_player, rules)
	if result.player_won:
		bonus = false

	if bonus:
		moving_player.bonus_rolls_earned += 1

	result.die_index = die_index
	result.die_value = move.die_value
	result.grants_bonus_roll = bonus
	result.move = move
	result.executed = true
	result.summary_text = _build_summary(moving_player, move, captured, bonus, result.player_won)
	return result


static func check_victory(player: PlayerData, rules: GameRulesConfig) -> bool:
	if player == null:
		return false
	return player.get_home_token_count() >= rules.tokens_per_player


static func get_next_player_index(
		current_index: int,
		player_count: int,
		grants_bonus_roll: bool
) -> int:
	if player_count <= 0:
		return 0
	if grants_bonus_roll:
		return current_index
	return (current_index + 1) % player_count


static func _find_player_by_id(all_players: Array[PlayerData], pid: int) -> PlayerData:
	for p in all_players:
		if p.player_id == pid:
			return p
	return null


static func _build_summary(
		player: PlayerData,
		move: MoveOption,
		captured: Array[TokenState],
		bonus: bool,
		won: bool
) -> String:
	var parts: Array[String] = []
	if move.move_type == MoveOption.MoveType.ENTER:
		parts.append("%s entered coin #%d (die %d)" % [
			player.display_name, move.token.token_index + 1, move.die_value
		])
	elif move.reaches_home:
		parts.append("%s brought coin #%d HOME (die %d)!" % [
			player.display_name, move.token.token_index + 1, move.die_value
		])
	else:
		parts.append("%s moved coin #%d by %d" % [
			player.display_name,
			move.token.token_index + 1,
			move.to_progress - move.from_progress
		])

	if not captured.is_empty():
		parts.append("Captured %d opponent coin(s)!" % captured.size())
	if bonus:
		parts.append("Bonus roll earned!")
	if won:
		parts.append("%s WINS!" % player.display_name)
	return " ".join(parts)
