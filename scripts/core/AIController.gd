class_name AIController
extends RefCounted
## Strategic AI decision-maker for AshtaArena supporting Easy, Medium, and Hard difficulties.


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
		# Mostly random with a gentle nudge toward finishing or capturing
		if local_rng.randf() < 0.35:
			for m in legal_moves:
				if m.reaches_home or not m.will_capture.is_empty():
					return m
		return legal_moves[local_rng.randi_range(0, legal_moves.size() - 1)]

	var best_move: RuleEngine.MoveOption = legal_moves[0]
	var best_score: float = -INF

	for move in legal_moves:
		var score := _score_move(move, player, all_players, board, difficulty)
		# Small tie-breaker jitter so AI isn't robotic on equal moves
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

	# 1. Reaching exact home is top priority
	if move.reaches_home:
		score += 140.0

	# 2. Capturing opponent(s) grants bonus roll + sets opponent back
	if not move.will_capture.is_empty():
		score += 110.0 * move.will_capture.size()

	# 3. Entering a new token onto the board increases tactical options
	if move.move_type == RuleEngine.MoveOption.MoveType.ENTER:
		score += 65.0

	# 4. Entering private home lane secures the token from any capture
	var entered_home_lane := board.is_home_lane_cell(move.to_coord) == player.seat_index \
		and board.is_home_lane_cell(move.from_coord) != player.seat_index
	if entered_home_lane:
		score += 75.0

	# 5. Landing on a safe square protects the token
	if move.lands_on_safe_square:
		score += 38.0

	# 6. Progress weight (prefer advancing lead tokens or moving further along)
	var progress_ratio: float = float(move.to_progress) / maxf(1.0, float(max_progress))
	score += progress_ratio * 24.0

	if difficulty == PlayerConfig.AIDifficulty.HARD:
		# Evaluate danger at origin vs danger at destination
		if move.move_type == RuleEngine.MoveOption.MoveType.ADVANCE:
			var origin_threat := _estimate_capture_risk(move.from_coord, player, all_players, board)
			var dest_threat := 0.0
			if not move.reaches_home and not move.lands_on_safe_square \
					and board.is_home_lane_cell(move.to_coord) != player.seat_index:
				dest_threat = _estimate_capture_risk(move.to_coord, player, all_players, board)

			# Leaving a risky square is good; leaving a safe square into danger is penalized
			score += origin_threat * 40.0
			score -= dest_threat * 45.0

			if board.is_safe_square(move.from_coord) and dest_threat > 0.25:
				score -= 22.0

		# Prefer chasing opponents ahead within 2..12 steps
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
	if board.is_home_lane_cell(coord) != -1:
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
				if dist >= 2 and dist <= 12:
					# Probability weight for 2d6 (peak at 7)
					var ways := 6 - absi(7 - dist)
					risk += float(ways) / 36.0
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
				if dist >= 2 and dist <= 12:
					var ways := float(6 - absi(7 - dist)) / 6.0
					best = maxf(best, ways)
	return best
