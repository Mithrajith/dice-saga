class_name GameManager
extends Node
## Central match orchestrator using independent two-dice movement via DiceTurnController.
## Decoupled from visual nodes via typed signals and pure RuleEngine evaluation.

enum GameState {
	IDLE,
	WAITING_FOR_ROLL,
	ROLLING_DICE,
	SELECTING_TOKEN,
	ANIMATING_MOVE,
	GAME_OVER,
}

signal game_initialized(players: Array[PlayerData], board: BoardDefinition, rules: GameRulesConfig)
signal turn_started(player: PlayerData, is_bonus_roll: bool)
signal dice_roll_requested()
signal dice_rolled(die1: int, die2: int)
signal dice_turn_updated(dice_turn: DiceTurnController)
signal legal_moves_ready(moves: Array[RuleEngine.MoveOption], active_die_index: int)
signal no_legal_moves(player: PlayerData, die1: int, die2: int)
signal move_execution_started(result: RuleEngine.MoveResult)
signal move_execution_finished(result: RuleEngine.MoveResult)
signal player_stats_updated(players: Array[PlayerData])
signal status_message_changed(message: String)
signal victory_declared(winner: PlayerData, reason: String)

var board: BoardDefinition
var rules: GameRulesConfig
var player_configs: Array[PlayerConfig] = []
var players: Array[PlayerData] = []
var dice_turn: DiceTurnController = DiceTurnController.new()

var state: GameState = GameState.IDLE
var current_player_index: int = 0
var pending_move_result: RuleEngine.MoveResult = null
var winner: PlayerData = null
var is_paused: bool = false
var is_bonus_turn: bool = false
var match_generation: int = 0

## When true (used in deterministic tests), move animations complete synchronously.
var instant_mode: bool = false


func start_new_game(
		configs: Array[PlayerConfig],
		board_def: BoardDefinition = null,
		rules_cfg: GameRulesConfig = null,
		p_instant_mode: bool = false
) -> void:
	match_generation += 1
	var configs_copy: Array[PlayerConfig] = configs.duplicate()
	board = board_def if board_def != null else BoardDefinition.create_traditional_7x7()
	rules = rules_cfg.duplicate_config() if rules_cfg != null else GameRulesConfig.new()
	instant_mode = p_instant_mode

	player_configs.clear()
	players.clear()
	for cfg in configs_copy:
		player_configs.append(cfg)
		players.append(PlayerData.new(cfg, rules.tokens_per_player))

	dice_turn.reset()
	current_player_index = 0
	pending_move_result = null
	winner = null
	is_paused = false
	is_bonus_turn = false

	game_initialized.emit(players, board, rules)
	player_stats_updated.emit(players)
	_begin_turn(false)


func restart_game() -> void:
	if player_configs.is_empty():
		return
	start_new_game(player_configs, board, rules, instant_mode)


func get_current_player() -> PlayerData:
	if current_player_index >= 0 and current_player_index < players.size():
		return players[current_player_index]
	return null


func set_paused(paused: bool) -> void:
	is_paused = paused


func request_dice_roll() -> bool:
	if is_paused or state != GameState.WAITING_FOR_ROLL:
		return false
	state = GameState.ROLLING_DICE
	status_message_changed.emit("%s is rolling the dice..." % get_current_player().display_name)
	dice_roll_requested.emit()
	return true


func submit_dice_result(die1: int, die2: int) -> bool:
	if is_paused:
		return false
	if state != GameState.ROLLING_DICE and state != GameState.WAITING_FOR_ROLL:
		return false

	var current_player := get_current_player()
	if current_player == null:
		return false

	current_player.rolls_taken += 1
	dice_turn.begin_roll_turn(die1, die2, current_player, players, board, rules)

	dice_rolled.emit(dice_turn.die1_value, dice_turn.die2_value)
	dice_turn_updated.emit(dice_turn)
	player_stats_updated.emit(players)

	if dice_turn.turn_completed:
		status_message_changed.emit("%s rolled %d & %d — No legal moves." % [
			current_player.display_name, dice_turn.die1_value, dice_turn.die2_value
		])
		no_legal_moves.emit(current_player, dice_turn.die1_value, dice_turn.die2_value)
		_advance_after_no_moves()
		return true

	state = GameState.SELECTING_TOKEN
	_emit_selection_prompt(current_player)
	return true


func select_active_die(die_index: int) -> bool:
	if is_paused or state != GameState.SELECTING_TOKEN:
		return false
	if not dice_turn.select_active_die(die_index, rules):
		return false
	dice_turn_updated.emit(dice_turn)
	_emit_selection_prompt(get_current_player())
	return true


func get_moves_for_token(token_id: String) -> Array[RuleEngine.MoveOption]:
	if state != GameState.SELECTING_TOKEN:
		return []
	return dice_turn.get_moves_for_token(token_id)


func get_move_for_token(token_id: String) -> RuleEngine.MoveOption:
	if state != GameState.SELECTING_TOKEN:
		return null
	return dice_turn.get_move_for_token(token_id)


func select_token_for_move(token_id: String) -> bool:
	if is_paused or state != GameState.SELECTING_TOKEN:
		return false
	var move := get_move_for_token(token_id)
	if move == null:
		return false
	return execute_move(move)


func execute_move(move: RuleEngine.MoveOption, die_index: int = 0) -> bool:
	if is_paused or state != GameState.SELECTING_TOKEN:
		return false

	var target_die := die_index if die_index in [1, 2, 3] else dice_turn.active_die_index
	var current_player := get_current_player()
	var result := dice_turn.consume_die(
		target_die, move, current_player, players, board, rules
	)
	if not result.executed:
		return false

	pending_move_result = result
	state = GameState.ANIMATING_MOVE

	status_message_changed.emit(result.summary_text)
	move_execution_started.emit(result)
	dice_turn_updated.emit(dice_turn)
	player_stats_updated.emit(players)

	if instant_mode:
		complete_move_animation()

	return true


func complete_move_animation() -> void:
	if state != GameState.ANIMATING_MOVE or pending_move_result == null:
		return

	var result := pending_move_result
	pending_move_result = null
	move_execution_finished.emit(result)

	if result.player_won:
		state = GameState.GAME_OVER
		winner = get_current_player()
		var n_coins := rules.tokens_per_player
		var reason := "%d coins lined up back-to-back outside inner 5×5 gate!" % n_coins if result.won_by_outer_lineup else "All %d coins reached central HOME (3,3)!" % n_coins
		status_message_changed.emit("%s wins — %s" % [winner.display_name, reason])
		victory_declared.emit(winner, reason)
		return

	if not dice_turn.turn_completed:
		state = GameState.SELECTING_TOKEN
		dice_turn_updated.emit(dice_turn)
		_emit_selection_prompt(get_current_player())
		return

	current_player_index = RuleEngine.get_next_player_index(
		current_player_index, players.size(), dice_turn.bonus_roll_earned
	)
	_begin_turn(dice_turn.bonus_roll_earned)


func complete_no_moves_pause() -> void:
	if state == GameState.GAME_OVER:
		return
	current_player_index = RuleEngine.get_next_player_index(
		current_player_index, players.size(), false
	)
	_begin_turn(false)


func _emit_selection_prompt(player: PlayerData) -> void:
	var active_val := dice_turn.get_active_die_value()
	var moves := dice_turn.get_active_legal_moves()
	var has_enter := false
	var has_advance := false
	for m in moves:
		if m.move_type == RuleEngine.MoveOption.MoveType.ENTER:
			has_enter = true
		else:
			has_advance = true

	var die_label := "Combined (%d → %d steps)" % [active_val, active_val / 2] if dice_turn.active_die_index == 3 else "Die %d (%d)" % [dice_turn.active_die_index, active_val]
	var action_hint := "Choose coin to Get or Move" if (has_enter and has_advance) else ("Choose coin to Get" if has_enter else "Choose coin to Move")
	var skip_note := ""
	if dice_turn.die1_forfeited:
		skip_note = " (Die 1 had no moves)"
	elif dice_turn.die2_forfeited:
		skip_note = " (Die 2 had no moves)"

	status_message_changed.emit("%s — %s for %s%s" % [
		player.display_name, action_hint, die_label, skip_note
	])
	legal_moves_ready.emit(moves, dice_turn.active_die_index)


func _advance_after_no_moves() -> void:
	if instant_mode:
		complete_no_moves_pause()


func _begin_turn(bonus_roll: bool) -> void:
	is_bonus_turn = bonus_roll
	state = GameState.WAITING_FOR_ROLL
	var current_player := get_current_player()
	if current_player == null:
		return
	if bonus_roll:
		status_message_changed.emit("%s gets a bonus roll!" % current_player.display_name)
	else:
		status_message_changed.emit("%s's turn — Roll both dice." % current_player.display_name)
	turn_started.emit(current_player, bonus_roll)
