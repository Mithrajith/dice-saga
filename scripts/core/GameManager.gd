class_name GameManager
extends Node
## Central match orchestrator: owns game state, turn order, dice flow, move execution, and victory.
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
signal dice_rolled(die1: int, die2: int, total: int)
signal legal_moves_ready(moves: Array[RuleEngine.MoveOption])
signal no_legal_moves(player: PlayerData, dice_total: int)
signal move_execution_started(result: RuleEngine.MoveResult)
signal move_execution_finished(result: RuleEngine.MoveResult)
signal player_stats_updated(players: Array[PlayerData])
signal status_message_changed(message: String)
signal victory_declared(winner: PlayerData)

var board: BoardDefinition
var rules: GameRulesConfig
var player_configs: Array[PlayerConfig] = []
var players: Array[PlayerData] = []

var state: GameState = GameState.IDLE
var current_player_index: int = 0
var last_die1: int = 0
var last_die2: int = 0
var last_dice_total: int = 0
var current_legal_moves: Array[RuleEngine.MoveOption] = []
var pending_move_result: RuleEngine.MoveResult = null
var winner: PlayerData = null
var is_paused: bool = false
var is_bonus_turn: bool = false
var match_generation: int = 0

## When true (used in deterministic tests), move animations complete synchronously without awaiting visuals.
var instant_mode: bool = false


func start_new_game(
		configs: Array[PlayerConfig],
		board_def: BoardDefinition = null,
		rules_cfg: GameRulesConfig = null,
		p_instant_mode: bool = false
) -> void:
	match_generation += 1
	var configs_copy: Array[PlayerConfig] = configs.duplicate()
	board = board_def if board_def != null else BoardDefinition.create_default_prototype()
	rules = rules_cfg.duplicate_config() if rules_cfg != null else GameRulesConfig.new()
	instant_mode = p_instant_mode

	player_configs.clear()
	players.clear()
	for cfg in configs_copy:
		player_configs.append(cfg)
		players.append(PlayerData.new(cfg, rules.tokens_per_player))

	current_player_index = 0
	last_die1 = 0
	last_die2 = 0
	last_dice_total = 0
	current_legal_moves.clear()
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
	if is_paused:
		return false
	if state != GameState.WAITING_FOR_ROLL:
		return false
	state = GameState.ROLLING_DICE
	status_message_changed.emit("%s is rolling the dice..." % get_current_player().display_name)
	dice_roll_requested.emit()
	return true


func submit_dice_result(die1: int, die2: int) -> bool:
	if state != GameState.ROLLING_DICE and state != GameState.WAITING_FOR_ROLL:
		return false
	if is_paused:
		return false

	var current_player := get_current_player()
	if current_player == null:
		return false

	last_die1 = clampi(die1, 1, rules.dice_sides)
	last_die2 = clampi(die2, 1, rules.dice_sides)
	last_dice_total = last_die1 + last_die2
	current_player.rolls_taken += 1

	dice_rolled.emit(last_die1, last_die2, last_dice_total)
	player_stats_updated.emit(players)

	current_legal_moves = RuleEngine.get_legal_moves(
		current_player, players, last_dice_total, board, rules
	)

	if current_legal_moves.is_empty():
		status_message_changed.emit("%s rolled %d (%d + %d) — No legal moves." % [
			current_player.display_name, last_dice_total, last_die1, last_die2
		])
		no_legal_moves.emit(current_player, last_dice_total)
		_advance_after_no_moves()
		return true

	state = GameState.SELECTING_TOKEN
	status_message_changed.emit("%s rolled %d (%d + %d) — Select a highlighted token." % [
		current_player.display_name, last_dice_total, last_die1, last_die2
	])
	legal_moves_ready.emit(current_legal_moves)
	return true


func get_move_for_token(token_id: String) -> RuleEngine.MoveOption:
	for m in current_legal_moves:
		if m.token != null and m.token.token_id == token_id:
			return m
	return null


func select_token_for_move(token_id: String) -> bool:
	if is_paused or state != GameState.SELECTING_TOKEN:
		return false
	var move := get_move_for_token(token_id)
	if move == null:
		return false
	return execute_move(move)


func execute_move(move: RuleEngine.MoveOption) -> bool:
	if is_paused or state != GameState.SELECTING_TOKEN:
		return false
	if move == null or not current_legal_moves.has(move):
		return false

	var current_player := get_current_player()
	var result := RuleEngine.apply_move(
		move, current_player, players, last_die1, last_die2, board, rules
	)
	if not result.executed:
		return false

	current_legal_moves.clear()
	pending_move_result = result
	state = GameState.ANIMATING_MOVE

	status_message_changed.emit(result.summary_text)
	move_execution_started.emit(result)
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
		status_message_changed.emit("%s wins the match!" % winner.display_name)
		victory_declared.emit(winner)
		return

	current_player_index = RuleEngine.get_next_player_index(
		current_player_index, players.size(), result.grants_bonus_roll
	)
	_begin_turn(result.grants_bonus_roll)


func complete_no_moves_pause() -> void:
	## Called by scene/UI controller after showing the "No legal moves" toast,
	## or synchronously in instant_mode.
	if state != GameState.ROLLING_DICE and state != GameState.WAITING_FOR_ROLL:
		# Allow completing from no-moves state while still belonging to the player who just rolled
		pass
	if state == GameState.GAME_OVER:
		return
	current_player_index = RuleEngine.get_next_player_index(
		current_player_index, players.size(), false
	)
	_begin_turn(false)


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
		status_message_changed.emit("%s's turn — Roll the dice." % current_player.display_name)
	turn_started.emit(current_player, bonus_roll)
