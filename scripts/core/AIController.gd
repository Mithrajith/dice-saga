class_name AIController
extends RefCounted
## Strategic AI decision-maker supporting independent two-dice actions,
## combined pair moves (2,4,6,8,10,12 -> /2), kill-gate unlocking, and X-square splits.


static func choose_turn_action(
		player: PlayerData,
		dice_turn: DiceTurnController,
		all_players: Array[PlayerData],
		board: BoardDefinition,
		rules: GameRulesConfig,
		difficulty: PlayerConfig.AIDifficulty,
		rng: RandomNumberGenerator = null
) -> Dictionary:
	var local_rng := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		local_rng.randomize()

	var candidates: Array[Dictionary] = []
	if dice_turn.can_consume_die(1):
		for m in dice_turn.legal_moves_die1:
			candidates.append({"die_index": 1, "move": m})
	if rules.allow_choosing_die_order and dice_turn.can_consume_die(2):
		for m in dice_turn.legal_moves_die2:
			candidates.append({"die_index": 2, "move": m})
	if dice_turn.can_consume_die(3):
		for m in dice_turn.legal_moves_combined:
			candidates.append({"die_index": 3, "move": m})

	if candidates.is_empty():
		var active_moves := dice_turn.get_active_legal_moves()
		if active_moves.is_empty():
			return {}
		for m in active_moves:
			candidates.append({"die_index": dice_turn.active_die_index, "move": m})

	if difficulty == PlayerConfig.AIDifficulty.EASY:
		if local_rng.randf() < 0.35:
			for c in candidates:
				var m: RuleEngine.MoveOption = c["move"]
				if m.reaches_home or not m.will_capture.is_empty():
					return c
		return candidates[local_rng.randi_range(0, candidates.size() - 1)]

	var best_choice: Dictionary = candidates[0]
	var best_score: float = -INF
	for c in candidates:
		var m: RuleEngine.MoveOption = c["move"]
		var score := _score_move(m, player, all_players, board, difficulty)
		score += local_rng.randf_range(0.0, 0.5)
		if score > best_score:
			best_score = score
			best_choice = c

	return best_choice


static func _score_move(
		move: RuleEngine.MoveOption,
		player: PlayerData,
		all_players: Array[PlayerData],
		board: BoardDefinition,
		difficulty: PlayerConfig.AIDifficulty
) -> float:
	var score: float = 0.0
	var max_progress: int = board.get_max_progress(player.seat_index)

	if move.reaches_home:
		score += 180.0 if move.move_type == RuleEngine.MoveOption.MoveType.MOVE_PAIR else 150.0

	if not move.will_capture.is_empty():
		# First capture unlocks inner 5x5 ring for entire team — massive priority!
		var unlock_bonus := 95.0 if not player.inner_ring_unlocked else 0.0
		score += 115.0 * move.will_capture.size() + unlock_bonus

	var required_start := 24 - player.tokens.size()
	# When locked out of inner ring, reward lining coins back-to-back at 18..23 (and winning!)
	if not player.inner_ring_unlocked and move.will_capture.is_empty() and move.to_progress >= required_start and move.to_progress <= 23:
		score += 30.0
		var others_at_gate := 0
		for t in player.tokens:
			if t != move.token and t.is_active() and t.progress >= required_start and t.progress <= 23:
				others_at_gate += 1
		if others_at_gate == player.tokens.size() - 1:
			score += 170.0 # Completes back-to-back outer lineup win!

	if move.move_type == RuleEngine.MoveOption.MoveType.ENTER:
		score += 65.0

	if move.forms_pair_with != null:
		score += 48.0

	if move.move_type == RuleEngine.MoveOption.MoveType.MOVE_PAIR:
		# Moving 2 coins forward simultaneously is strong, though consumes combined dice if is_combined_dice
		score += 24.0 if not move.is_combined_dice else 14.0
	elif move.move_type == RuleEngine.MoveOption.MoveType.SPLIT_AND_MOVE_ONE:
		# Only split if it captures, reaches HOME, or lands safely
		if move.will_capture.is_empty() and not move.reaches_home:
			score -= 10.0

	if move.lands_on_safe_square:
		score += 38.0

	if move.from_progress < 24 and move.to_progress >= 24:
		score += 36.0
	if move.from_progress < 40 and move.to_progress >= 40:
		score += 44.0

	var progress_ratio: float = float(move.to_progress) / maxf(1.0, float(max_progress))
	score += progress_ratio * 24.0

	if difficulty == PlayerConfig.AIDifficulty.HARD:
		if move.move_type != RuleEngine.MoveOption.MoveType.ENTER:
			var origin_threat := _estimate_capture_risk(move.from_coord, player, all_players, board)
			var dest_threat := 0.0
			if not move.reaches_home and not move.lands_on_safe_square:
				dest_threat = _estimate_capture_risk(move.to_coord, player, all_players, board)

			score += origin_threat * 40.0
			score -= dest_threat * 45.0

			if board.is_safe_square(move.from_coord) and dest_threat > 0.25:
				score -= 22.0

		score += _estimate_hunt_potential(move.to_coord, player, all_players, board) * 20.0

	return score


static func _estimate_capture_risk(
		coord: Vector2i,
		player: PlayerData,
		all_players: Array[PlayerData],
		board: BoardDefinition
) -> float:
	if board.is_safe_square(coord) or coord == board.home_destination:
		return 0.0

	var risk: float = 0.0
	for other in all_players:
		if other.player_id == player.player_id:
			continue
		var opp_path := board.get_path_for_seat(other.seat_index)
		var coord_idx := opp_path.find(coord)
		if coord_idx <= 0:
			continue
		for t in other.tokens:
			if t.is_active():
				var dist := coord_idx - t.progress
				if dist >= 1 and dist <= 6:
					risk += 11.0 / 36.0
				elif dist >= 7 and dist <= 12:
					var ways := 6 - absi(7 - dist)
					risk += float(ways) / 72.0
	return clampf(risk, 0.0, 1.5)


static func _estimate_hunt_potential(
		coord: Vector2i,
		player: PlayerData,
		all_players: Array[PlayerData],
		board: BoardDefinition
) -> float:
	var own_path := board.get_path_for_seat(player.seat_index)
	var own_idx := own_path.find(coord)
	if own_idx < 0:
		return 0.0

	var best := 0.0
	for other in all_players:
		if other.player_id == player.player_id:
			continue
		for t in other.tokens:
			if not t.is_active():
				continue
			var opp_coord := t.get_board_coord(board)
			if board.is_safe_square(opp_coord):
				continue
			var opp_idx_in_own := own_path.find(opp_coord)
			if opp_idx_in_own > own_idx:
				var dist := opp_idx_in_own - own_idx
				if dist >= 1 and dist <= 6:
					best = maxf(best, 1.0)
	return best
