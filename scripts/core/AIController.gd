class_name AIController
extends RefCounted
## Strategic AI decision-maker for AshtaArena supporting independent two-dice actions
## across Easy, Medium, and Hard difficulty levels.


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

	# Fallback to active die if order choice is disabled or candidates empty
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


static func choose_move(
		player: PlayerData,
		legal_moves: Array[RuleEngine.MoveOption],
		all_players: Array[PlayerData],
		board: BoardDefinition,
		difficulty: PlayerConfig.AIDifficulty,
		rng: RandomNumberGenerator = null
) -> RuleEngine.MoveOption:
	if legal_moves.is_empty():
		return null
	if legal_moves.size() == 1:
		return legal_moves[0]

	var local_rng := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		local_rng.randomize()

	if difficulty == PlayerConfig.AIDifficulty.EASY:
		return legal_moves[local_rng.randi_range(0, legal_moves.size() - 1)]

	var best_move: RuleEngine.MoveOption = legal_moves[0]
	var best_score: float = -INF
	for move in legal_moves:
		var score := _score_move(move, player, all_players, board, difficulty)
		score += local_rng.randf_range(0.0, 0.5)
		if score > best_score:
			best_score = score
			best_move = move
	return best_move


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
		score += 150.0

	if not move.will_capture.is_empty():
		score += 115.0 * move.will_capture.size()

	if move.move_type == RuleEngine.MoveOption.MoveType.ENTER:
		score += 65.0

	if move.lands_on_safe_square:
		score += 38.0

	# Bonus for crossing into middle 5x5 ring (idx >= 24) or inner 3x3 ring (idx >= 40)
	if move.from_progress < 24 and move.to_progress >= 24:
		score += 32.0
	if move.from_progress < 40 and move.to_progress >= 40:
		score += 42.0

	var progress_ratio: float = float(move.to_progress) / maxf(1.0, float(max_progress))
	score += progress_ratio * 24.0

	if difficulty == PlayerConfig.AIDifficulty.HARD:
		if move.move_type == RuleEngine.MoveOption.MoveType.ADVANCE:
			var origin_threat := _estimate_capture_risk(move.from_coord, player, all_players, board)
			var dest_threat := 0.0
			if not move.reaches_home and not move.lands_on_safe_square:
				dest_threat = _estimate_capture_risk(move.to_coord, player, all_players, board)

			score += origin_threat * 40.0
			score -= dest_threat * 45.0

			if board.is_safe_square(move.from_coord) and dest_threat > 0.25:
				score -= 22.0

		score += _estimate_hunt_potential(move.to_coord, player, all_players, board) * 18.0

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
					# Single independent die 1..6 (11/36 chance per die pair to show dist)
					risk += 11.0 / 36.0
				elif dist >= 7 and dist <= 12:
					# Requires combined action of both dice on one coin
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
