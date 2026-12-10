class_name DiceTurnController
extends RefCounted
## Manages two independent six-sided dice movement actions per turn.
## Tracks both die values, individual completion/forfeiture states, legal moves per die,
## active die selection, bonus rolls (e.g. from captures; never automatically from doubles),
## and turn completion. Prevents consuming any die twice.

var die1_value: int = 0
var die2_value: int = 0

var die1_completed: bool = false
var die2_completed: bool = false
var die1_forfeited: bool = false
var die2_forfeited: bool = false

var legal_moves_die1: Array[RuleEngine.MoveOption] = []
var legal_moves_die2: Array[RuleEngine.MoveOption] = []

## Currently selected die action: 1, 2, or 0 (when turn is completed/idle)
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
	# Note: doubles_grant_bonus_roll defaults to false per game rules; never automatically award doubles.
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

	if not die1_completed and legal_moves_die1.is_empty():
		die1_completed = true
		die1_forfeited = true
		if not rules.skip_unusable_die_and_continue and active_die_index == 1:
			die2_completed = true
			die2_forfeited = true
			legal_moves_die2.clear()

	if not die2_completed and legal_moves_die2.is_empty():
		die2_completed = true
		die2_forfeited = true
		if not rules.skip_unusable_die_and_continue and active_die_index == 2:
			die1_completed = true
			die1_forfeited = true
			legal_moves_die1.clear()

	# Choose valid active die (preserve current selection if still playable, else default 1 -> 2)
	if active_die_index == 1 and not die1_completed and not legal_moves_die1.is_empty():
		turn_completed = false
	elif active_die_index == 2 and not die2_completed and not legal_moves_die2.is_empty():
		turn_completed = false
	elif not die1_completed and not legal_moves_die1.is_empty():
		active_die_index = 1
		turn_completed = false
	elif not die2_completed and not legal_moves_die2.is_empty():
		active_die_index = 2
		turn_completed = false
	else:
		active_die_index = 0
		turn_completed = true


func can_consume_die(die_index: int) -> bool:
	if turn_completed:
		return false
	if die_index == 1:
		return not die1_completed and not legal_moves_die1.is_empty()
	if die_index == 2:
		return not die2_completed and not legal_moves_die2.is_empty()
	return false


func select_active_die(die_index: int, rules: GameRulesConfig) -> bool:
	if not rules.allow_choosing_die_order:
		return false
	if not can_consume_die(die_index):
		return false
	active_die_index = die_index
	return true


func get_active_die_value() -> int:
	if active_die_index == 1:
		return die1_value
	if active_die_index == 2:
		return die2_value
	return 0


func get_moves_for_die(die_index: int) -> Array[RuleEngine.MoveOption]:
	if die_index == 1:
		return legal_moves_die1
	if die_index == 2:
		return legal_moves_die2
	return []


func get_active_legal_moves() -> Array[RuleEngine.MoveOption]:
	return get_moves_for_die(active_die_index)


func get_move_for_token(token_id: String, die_index: int = 0) -> RuleEngine.MoveOption:
	var idx := die_index if die_index in [1, 2] else active_die_index
	for m in get_moves_for_die(idx):
		if m.token != null and m.token.token_id == token_id:
			return m
	return null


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

	# Lock the consumed die immediately so it can never be consumed twice
	if die_index == 1:
		die1_completed = true
		legal_moves_die1.clear()
	else:
		die2_completed = true
		legal_moves_die2.clear()

	if result.grants_bonus_roll:
		bonus_roll_earned = true

	if result.player_won:
		die1_completed = true
		die2_completed = true
		legal_moves_die1.clear()
		legal_moves_die2.clear()
		active_die_index = 0
		turn_completed = true
		return result

	refresh_legal_moves(player, all_players, board, rules)
	return result


func get_remaining_playable_dice_count() -> int:
	var count := 0
	if not die1_completed:
		count += 1
	if not die2_completed:
		count += 1
	return count
