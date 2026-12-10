class_name RuleEngine
extends RefCounted
## Stateless, deterministic rule evaluator for AshtaArena.
## Enforces independent two-dice movement, kill-gate for the inner 5x5 zone,
## outer no-stacking, inner dark-green X pairing (moving 1 step per 2 dice points: 2,4,6,8,10,12),
## separation only on X safe squares, capture + bonus roll, and exact HOME entry.


class MoveOption extends RefCounted:
	enum MoveType {
		ENTER,
		ADVANCE_SINGLE,
		MOVE_PAIR,
		SPLIT_AND_MOVE_ONE,
	}

	var move_type: MoveType = MoveType.ADVANCE_SINGLE
	var die_value: int = 0
	var is_combined_dice: bool = false
	var token: TokenState
	var partner_token: TokenState = null
	var forms_pair_with: TokenState = null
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

	func is_pair_action() -> bool:
		return move_type == MoveType.MOVE_PAIR


class MoveResult extends RefCounted:
	var executed: bool = false
	var die_index: int = 0 # 1, 2, or 3 (combined pair move)
	var die_value: int = 0
	var move: MoveOption
	var captured_tokens: Array[TokenState] = []
	var unlocked_inner_ring: bool = false
	var formed_pair: bool = false
	var split_pair: bool = false
	var grants_bonus_roll: bool = false
	var player_won: bool = false
	var won_by_outer_lineup: bool = false
	var summary_text: String = ""


static func _get_own_active_at(
		coord: Vector2i,
		player: PlayerData,
		exclude_ids: Array[String],
		board: BoardDefinition
) -> Array[TokenState]:
	var found: Array[TokenState] = []
	for t in player.tokens:
		if t.is_active() and not exclude_ids.has(t.token_id) and t.get_board_coord(board) == coord:
			found.append(t)
	return found


static func _evaluate_own_landing(
		coord: Vector2i,
		moving_count: int,
		exclude_ids: Array[String],
		player: PlayerData,
		board: BoardDefinition,
		rules: GameRulesConfig
) -> Dictionary:
	# HOME (3,3) accepts all coins
	if coord == board.home_destination:
		return {"allowed": true, "pair_target": null}

	var own_here := _get_own_active_at(coord, player, exclude_ids, board)
	if own_here.is_empty():
		return {"allowed": true, "pair_target": null}

	# Inside the 4 inner dark-green X boxes, 1 unpaired coin + 1 incoming single coin become paired
	if moving_count == 1 and rules.enable_pairing_mechanic and board.is_inner_pairing_box(coord):
		if own_here.size() == 1 and not own_here[0].is_paired():
			return {"allowed": true, "pair_target": own_here[0]}
		return {"allowed": false, "pair_target": null}

	if rules.allow_own_stacking_outside_inner_x:
		return {"allowed": true, "pair_target": null}

	return {"allowed": false, "pair_target": null}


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
	var start_coord: Vector2i = board.get_coord_at_progress(player.seat_index, 0)
	var exclude: Array[String] = [token.token_id]
	var landing := _evaluate_own_landing(start_coord, 1, exclude, player, board, rules)
	return bool(landing["allowed"])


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
	var seen_pairs: Dictionary = {}

	for token in player.tokens:
		if can_token_enter(token, player, die_value, board, rules):
			var enter_move := _build_enter_move(token, player, die_value, all_players, board)
			moves.append(enter_move)
			continue

		if not token.is_active():
			continue

		if token.is_paired():
			var partner := player.get_pair_partner(token)
			if partner == null:
				continue
			var pair_key := _pair_key(token, partner)
			if not seen_pairs.has(pair_key):
				seen_pairs[pair_key] = true
				# 1. Paired move on even single die (2->1, 4->2, 6->3)
				if die_value % 2 == 0:
					var pair_move := _build_pair_move(
						token, partner, player, die_value, false, all_players, board, rules
					)
					if pair_move != null:
						moves.append(pair_move)

			# 2. Separation allowed ONLY when pair sits on an X safe square
			var cur_coord := token.get_board_coord(board)
			if board.is_safe_square(cur_coord):
				var split_move := _build_single_advance_move(
					token, player, die_value, MoveOption.MoveType.SPLIT_AND_MOVE_ONE,
					partner, all_players, board, rules
				)
				if split_move != null:
					moves.append(split_move)
		else:
			var adv := _build_single_advance_move(
				token, player, die_value, MoveOption.MoveType.ADVANCE_SINGLE,
				null, all_players, board, rules
			)
			if adv != null:
				moves.append(adv)

	return moves


static func get_legal_combined_pair_moves(
		player: PlayerData,
		all_players: Array[PlayerData],
		die1_value: int,
		die2_value: int,
		board: BoardDefinition,
		rules: GameRulesConfig
) -> Array[MoveOption]:
	var moves: Array[MoveOption] = []
	if player == null or not rules.enable_pairing_mechanic or not rules.allow_combined_dice_for_pairs:
		return moves
	var sum_val := die1_value + die2_value
	if sum_val <= 0 or sum_val % 2 != 0:
		return moves

	var seen_pairs: Dictionary = {}
	for token in player.tokens:
		if not token.is_active() or not token.is_paired():
			continue
		var partner := player.get_pair_partner(token)
		if partner == null:
			continue
		var pair_key := _pair_key(token, partner)
		if seen_pairs.has(pair_key):
			continue
		seen_pairs[pair_key] = true
		var pair_move := _build_pair_move(
			token, partner, player, sum_val, true, all_players, board, rules
		)
		if pair_move != null:
			moves.append(pair_move)
	return moves


static func _build_enter_move(
		token: TokenState,
		player: PlayerData,
		die_value: int,
		all_players: Array[PlayerData],
		board: BoardDefinition
) -> MoveOption:
	var max_progress := board.get_max_progress(player.seat_index)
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
	return enter_move


static func _build_single_advance_move(
		token: TokenState,
		player: PlayerData,
		die_value: int,
		move_type: MoveOption.MoveType,
		partner_to_leave: TokenState,
		all_players: Array[PlayerData],
		board: BoardDefinition,
		rules: GameRulesConfig
) -> MoveOption:
	var max_progress: int = board.get_max_progress(player.seat_index)
	var target_progress: int = token.progress + die_value

	# Kill gate: coins without a kill cannot cross into inner 5x5 zone (progress >= 24)
	if rules.require_kill_for_inner_ring and not player.inner_ring_unlocked and board.is_inner_zone_progress(target_progress):
		return null

	if rules.require_exact_home_roll and target_progress > max_progress:
		return null
	target_progress = mini(target_progress, max_progress)

	var dest_coord := board.get_coord_at_progress(player.seat_index, target_progress)
	var exclude: Array[String] = [token.token_id]
	if partner_to_leave != null:
		exclude.append(partner_to_leave.token_id)

	var landing := _evaluate_own_landing(dest_coord, 1, exclude, player, board, rules)
	if not bool(landing["allowed"]):
		return null

	var adv := MoveOption.new()
	adv.move_type = move_type
	adv.die_value = die_value
	adv.token = token
	adv.partner_token = partner_to_leave
	adv.forms_pair_with = landing["pair_target"] as TokenState
	adv.from_progress = token.progress
	adv.to_progress = target_progress
	adv.from_coord = token.get_board_coord(board)
	adv.to_coord = dest_coord

	var steps: Array[Vector2i] = []
	for p in range(adv.from_progress + 1, adv.to_progress + 1):
		steps.append(board.get_coord_at_progress(player.seat_index, p))
	adv.step_coords = steps
	adv.reaches_home = (adv.to_progress == max_progress)
	adv.lands_on_safe_square = board.is_safe_square(adv.to_coord)
	adv.will_capture = get_capturable_tokens_at(
		adv.to_coord, player.player_id, all_players, board
	)
	return adv


static func _build_pair_move(
		token: TokenState,
		partner: TokenState,
		player: PlayerData,
		even_value: int,
		is_combined: bool,
		all_players: Array[PlayerData],
		board: BoardDefinition,
		rules: GameRulesConfig
) -> MoveOption:
	if even_value <= 0 or even_value % 2 != 0:
		return null
	var step_count := even_value / 2
	var max_progress := board.get_max_progress(player.seat_index)
	var target_progress := token.progress + step_count

	if rules.require_kill_for_inner_ring and not player.inner_ring_unlocked and board.is_inner_zone_progress(target_progress):
		return null
	if rules.require_exact_home_roll and target_progress > max_progress:
		return null
	target_progress = mini(target_progress, max_progress)

	var dest_coord := board.get_coord_at_progress(player.seat_index, target_progress)
	var exclude: Array[String] = [token.token_id, partner.token_id]
	var landing := _evaluate_own_landing(
		dest_coord, 2, exclude, player, board, rules
	)
	if not bool(landing["allowed"]):
		return null

	var mv := MoveOption.new()
	mv.move_type = MoveOption.MoveType.MOVE_PAIR
	mv.die_value = even_value
	mv.is_combined_dice = is_combined
	mv.token = token
	mv.partner_token = partner
	mv.from_progress = token.progress
	mv.to_progress = target_progress
	mv.from_coord = token.get_board_coord(board)
	mv.to_coord = dest_coord

	var steps: Array[Vector2i] = []
	for p in range(mv.from_progress + 1, mv.to_progress + 1):
		steps.append(board.get_coord_at_progress(player.seat_index, p))
	mv.step_coords = steps
	mv.reaches_home = (mv.to_progress == max_progress)
	mv.lands_on_safe_square = board.is_safe_square(mv.to_coord)
	mv.will_capture = get_capturable_tokens_at(
		mv.to_coord, player.player_id, all_players, board
	)
	return mv


static func apply_move(
		move: MoveOption,
		die_index: int,
		moving_player: PlayerData,
		all_players: Array[PlayerData],
		board: BoardDefinition,
		rules: GameRulesConfig
) -> MoveResult:
	var result := MoveResult.new()
	if move == null or move.token == null or moving_player == null:
		return result
	if move.token.owner_id != moving_player.player_id:
		return result

	var max_progress: int = board.get_max_progress(moving_player.seat_index)
	var token := move.token

	match move.move_type:
		MoveOption.MoveType.ENTER:
			if not can_token_enter(token, moving_player, move.die_value, board, rules):
				return result
			token.state = TokenState.LocationState.ACTIVE
			token.progress = 0
			token.clear_pair()
			moving_player.total_steps_moved += 1

		MoveOption.MoveType.ADVANCE_SINGLE:
			if not token.is_active() or token.is_paired():
				return result
			token.progress = move.to_progress
			moving_player.total_steps_moved += move.get_steps_count()
			if move.to_progress >= max_progress:
				token.state = TokenState.LocationState.HOME
				token.clear_pair()
			elif move.forms_pair_with != null and move.forms_pair_with.is_active():
				token.paired_with_id = move.forms_pair_with.token_id
				move.forms_pair_with.paired_with_id = token.token_id
				result.formed_pair = true

		MoveOption.MoveType.MOVE_PAIR:
			var partner := move.partner_token
			if partner == null or not token.is_active() or not partner.is_active():
				return result
			if token.paired_with_id != partner.token_id:
				return result
			token.progress = move.to_progress
			partner.progress = move.to_progress
			moving_player.total_steps_moved += move.get_steps_count() * 2
			if move.to_progress >= max_progress:
				token.state = TokenState.LocationState.HOME
				partner.state = TokenState.LocationState.HOME
				token.clear_pair()
				partner.clear_pair()

		MoveOption.MoveType.SPLIT_AND_MOVE_ONE:
			var cur_coord := token.get_board_coord(board)
			if not token.is_paired() or not board.is_safe_square(cur_coord):
				return result
			var partner := move.partner_token
			if partner != null:
				partner.clear_pair()
			token.clear_pair()
			result.split_pair = true
			token.progress = move.to_progress
			moving_player.total_steps_moved += move.get_steps_count()
			if move.to_progress >= max_progress:
				token.state = TokenState.LocationState.HOME
			elif move.forms_pair_with != null and move.forms_pair_with.is_active():
				token.paired_with_id = move.forms_pair_with.token_id
				move.forms_pair_with.paired_with_id = token.token_id
				result.formed_pair = true

	var captured := get_capturable_tokens_at(
		move.to_coord, moving_player.player_id, all_players, board
	)
	for cap in captured:
		cap.reset_to_base()
		var victim := _find_player_by_id(all_players, cap.owner_id)
		if victim != null:
			victim.times_captured += 1
	moving_player.captures_made += captured.size()
	if not captured.is_empty() and not moving_player.inner_ring_unlocked:
		moving_player.inner_ring_unlocked = true
		result.unlocked_inner_ring = true
	result.captured_tokens = captured

	var bonus := false
	if not captured.is_empty() and rules.capture_grants_bonus_roll:
		bonus = true
	if move.lands_on_safe_square and rules.safe_squares_grant_bonus_roll:
		bonus = true
	if move.reaches_home and rules.bonus_roll_on_home:
		bonus = true

	result.player_won = check_victory(moving_player, rules)
	result.won_by_outer_lineup = check_outer_lineup_victory(moving_player, rules)
	if result.player_won:
		bonus = false

	if bonus:
		moving_player.bonus_rolls_earned += 1

	result.die_index = die_index
	result.die_value = move.die_value
	result.grants_bonus_roll = bonus
	result.move = move
	result.executed = true
	result.summary_text = _build_summary(moving_player, move, captured, result.formed_pair, result.split_pair, result.unlocked_inner_ring, bonus, result.player_won, result.won_by_outer_lineup)
	return result


static func check_outer_lineup_victory(player: PlayerData, rules: GameRulesConfig) -> bool:
	## If a player has not killed any enemy coin (inner_ring_unlocked == false) and lines up
	## all 4 coins back-to-back in order right outside the inner 5x5 gate (indices 20, 21, 22, 23),
	## they win immediately since no further forward outer moves are possible.
	if player == null or rules == null:
		return false
	if not rules.allow_outer_lineup_win or not rules.require_kill_for_inner_ring:
		return false
	if player.inner_ring_unlocked:
		return false
	if player.tokens.size() < rules.tokens_per_player:
		return false

	var required_start: int = 24 - rules.tokens_per_player # 20 for 4 coins -> {20, 21, 22, 23}
	var occupied: Dictionary = {}
	for t in player.tokens:
		if not t.is_active():
			return false
		if t.progress < required_start or t.progress > 23:
			return false
		occupied[t.progress] = true
	return occupied.size() == rules.tokens_per_player


static func check_victory(player: PlayerData, rules: GameRulesConfig) -> bool:
	if player == null:
		return false
	if player.get_home_token_count() >= rules.tokens_per_player:
		return true
	return check_outer_lineup_victory(player, rules)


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


static func _pair_key(a: TokenState, b: TokenState) -> String:
	return "%s+%s" % [a.token_id, b.token_id] if a.token_index < b.token_index else "%s+%s" % [b.token_id, a.token_id]


static func _find_player_by_id(all_players: Array[PlayerData], pid: int) -> PlayerData:
	for p in all_players:
		if p.player_id == pid:
			return p
	return null


static func _build_summary(
		player: PlayerData,
		move: MoveOption,
		captured: Array[TokenState],
		formed_pair: bool,
		split_pair: bool,
		unlocked_inner: bool,
		bonus: bool,
		won: bool,
		won_by_outer_lineup: bool = false
) -> String:
	var parts: Array[String] = []
	match move.move_type:
		MoveOption.MoveType.ENTER:
			parts.append("%s entered coin #%d (die %d)" % [
				player.display_name, move.token.token_index + 1, move.die_value
			])
		MoveOption.MoveType.MOVE_PAIR:
			parts.append("%s moved pair (#%d+#%d) %d step(s) using %d" % [
				player.display_name,
				move.token.token_index + 1,
				move.partner_token.token_index + 1,
				move.get_steps_count(),
				move.die_value
			])
		MoveOption.MoveType.SPLIT_AND_MOVE_ONE:
			parts.append("%s split pair on X and moved coin #%d by %d" % [
				player.display_name, move.token.token_index + 1, move.get_steps_count()
			])
		_:
			parts.append("%s moved coin #%d by %d" % [
				player.display_name, move.token.token_index + 1, move.get_steps_count()
			])

	if formed_pair:
		parts.append("Coins paired!")
	if not captured.is_empty():
		parts.append("Captured %d enemy coin(s)!" % captured.size())
	if unlocked_inner:
		parts.append("Inner 5×5 ring UNLOCKED!")
	if bonus:
		parts.append("Bonus roll!")
	if won:
		if won_by_outer_lineup:
			parts.append("%s WINS (%d coins lined up outside gate)!" % [player.display_name, player.tokens.size()])
		else:
			parts.append("%s WINS!" % player.display_name)
	return " ".join(parts)
