class_name DiceTurnController
extends RefCounted
## Manages two independent six-sided dice movement actions per turn,
## plus optional combined even-sum moves (2,4,6,8,10,12 -> /2 steps) for paired coins.

var die1_value: int = 0
var die2_value: int = 0

var die1_completed: bool = false
var die2_completed: bool = false
var die1_forfeited: bool = false
var die2_forfeited: bool = false

var legal_moves_die1: Array[RuleEngine.MoveOption] = []
var legal_moves_die2: Array[RuleEngine.MoveOption] = []
var legal_moves_combined: Array[RuleEngine.MoveOption] = []

## Currently selected action mode:
## 1 = Die 1, 2 = Die 2, 3 = Combined Dice (for paired coins on 2,4,6,8,10,12), 0 = Done/Idle
var active_die_index: int = 0
var current_move_selection: RuleEngine.MoveOption = null
var turn_completed: bool = false
var bonus_roll_earned: bool = false


func reset() -> void:
	die1_value = 0
	die2_value = 0
	die1_completed = false
	die2_completed = false
	die1_forfeited = false
	die2_forfeited = false
	legal_moves_die1.clear()
	legal_moves_die2.clear()
	legal_moves_combined.clear()
	active_die_index = 0
	current_move_selection = null
	turn_completed = false
	bonus_roll_earned = false


func begin_roll_turn(
		d1: int,
		d2: int,
		player: PlayerData,
		all_players: Array[PlayerData],
		board: BoardDefinition,
		rules: GameRulesConfig
) -> void:
	reset()
	die1_value = clampi(d1, 1, rules.dice_sides)
	die2_value = clampi(d2, 1, rules.dice_sides)
	if die1_value == die2_value and rules.doubles_grant_bonus_roll:
		bonus_roll_earned = true

	active_die_index = 1
	refresh_legal_moves(player, all_players, board, rules)


func refresh_legal_moves(
		player: PlayerData,
		all_players: Array[PlayerData],
		board: BoardDefinition,
		rules: GameRulesConfig
) -> void:
	current_move_selection = null

	if not die1_completed:
		legal_moves_die1 = RuleEngine.get_legal_moves_for_die(
			player, all_players, die1_value, board, rules
		)
	else:
		legal_moves_die1.clear()

	if not die2_completed:
		legal_moves_die2 = RuleEngine.get_legal_moves_for_die(
			player, all_players, die2_value, board, rules
		)
	else:
		legal_moves_die2.clear()

	if not die1_completed and not die2_completed:
		legal_moves_combined = RuleEngine.get_legal_combined_pair_moves(
			player, all_players, die1_value, die2_value, board, rules
		)
	else:
		legal_moves_combined.clear()

	var has_combined := not legal_moves_combined.is_empty()

	# Only forfeit an individual die if it has no single moves AND cannot contribute to a combined pair move
	if not die1_completed and legal_moves_die1.is_empty() and not has_combined:
		die1_completed = true
		die1_forfeited = true
		if not rules.skip_unusable_die_and_continue and active_die_index == 1:
			die2_completed = true
			die2_forfeited = true
			legal_moves_die2.clear()

	if not die2_completed and legal_moves_die2.is_empty() and not has_combined:
		die2_completed = true
		die2_forfeited = true
		if not rules.skip_unusable_die_and_continue and active_die_index == 2:
			die1_completed = true
			die1_forfeited = true
			legal_moves_die1.clear()

	# Select active action index (1, 2, or 3)
	if can_consume_die(active_die_index):
		turn_completed = false
	elif can_consume_die(1):
		active_die_index = 1
		turn_completed = false
	elif can_consume_die(2):
		active_die_index = 2
		turn_completed = false
	elif can_consume_die(3):
		active_die_index = 3
		turn_completed = false
	else:
		# Neither individual die nor combined pair move is available
		if not die1_completed:
			die1_completed = true
			die1_forfeited = true
		if not die2_completed:
			die2_completed = true
			die2_forfeited = true
		active_die_index = 0
		turn_completed = true


func can_consume_die(die_index: int) -> bool:
	if turn_completed:
		return false
	match die_index:
		1:
			return not die1_completed and not legal_moves_die1.is_empty()
		2:
			return not die2_completed and not legal_moves_die2.is_empty()
		3:
			return not die1_completed and not die2_completed and not legal_moves_combined.is_empty()
	return false


func select_active_die(die_index: int, rules: GameRulesConfig) -> bool:
	if die_index in [1, 2] and not rules.allow_choosing_die_order:
		return false
	if not can_consume_die(die_index):
		return false
	active_die_index = die_index
	return true


func get_active_die_value() -> int:
	match active_die_index:
		1:
			return die1_value
		2:
			return die2_value
		3:
			return die1_value + die2_value
	return 0


func get_moves_for_die(die_index: int) -> Array[RuleEngine.MoveOption]:
	match die_index:
		1:
			return legal_moves_die1
		2:
			return legal_moves_die2
		3:
			return legal_moves_combined
	return []


func get_active_legal_moves() -> Array[RuleEngine.MoveOption]:
	return get_moves_for_die(active_die_index)


func get_moves_for_token(token_id: String, die_index: int = 0) -> Array[RuleEngine.MoveOption]:
	var idx := die_index if die_index in [1, 2, 3] else active_die_index
	var matching: Array[RuleEngine.MoveOption] = []
	for m in get_moves_for_die(idx):
		if m.token != null and m.token.token_id == token_id:
			matching.append(m)
		elif m.partner_token != null and m.partner_token.token_id == token_id and m.move_type == RuleEngine.MoveOption.MoveType.MOVE_PAIR:
			# Clicking either coin of a pair triggers the pair move
			matching.append(m)
	return matching


func get_move_for_token(token_id: String, die_index: int = 0) -> RuleEngine.MoveOption:
	var matches := get_moves_for_token(token_id, die_index)
	return matches[0] if not matches.is_empty() else null


func consume_active_die(
		move: RuleEngine.MoveOption,
		player: PlayerData,
		all_players: Array[PlayerData],
		board: BoardDefinition,
		rules: GameRulesConfig
) -> RuleEngine.MoveResult:
	return consume_die(active_die_index, move, player, all_players, board, rules)


func consume_die(
		die_index: int,
		move: RuleEngine.MoveOption,
		player: PlayerData,
		all_players: Array[PlayerData],
		board: BoardDefinition,
		rules: GameRulesConfig
) -> RuleEngine.MoveResult:
	var empty := RuleEngine.MoveResult.new()
	if not can_consume_die(die_index):
		return empty
	var valid_moves := get_moves_for_die(die_index)
	if move == null or not valid_moves.has(move):
		return empty

	current_move_selection = move
	var result := RuleEngine.apply_move(move, die_index, player, all_players, board, rules)
	if not result.executed:
		return empty

	# Lock consumed die(s) immediately so none can ever be consumed twice
	match die_index:
		1:
			die1_completed = true
			legal_moves_die1.clear()
			legal_moves_combined.clear()
		2:
			die2_completed = true
			legal_moves_die2.clear()
			legal_moves_combined.clear()
		3:
			die1_completed = true
			die2_completed = true
			legal_moves_die1.clear()
			legal_moves_die2.clear()
			legal_moves_combined.clear()

	if result.grants_bonus_roll:
		bonus_roll_earned = true

	if result.player_won:
		die1_completed = true
		die2_completed = true
		legal_moves_die1.clear()
		legal_moves_die2.clear()
		legal_moves_combined.clear()
		active_die_index = 0
		turn_completed = true
		return result

	refresh_legal_moves(player, all_players, board, rules)
	return result
