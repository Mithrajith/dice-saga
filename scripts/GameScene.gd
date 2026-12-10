class_name GameScene
extends Control
## Playable match scene connecting GameManager, BoardController, TokenController, DiceController, UIController, and AI.

signal return_to_menu_requested()
signal open_rules_requested()
signal open_settings_requested()

var game_manager: GameManager
var board_controller: BoardController
var token_controller: TokenController
var dice_controller: DiceController
var ui_controller: UIController
var sound_manager: SoundManager

var _board_def: BoardDefinition
var _rules_cfg: GameRulesConfig
var _ai_rng := RandomNumberGenerator.new()
var _is_built: bool = false


func setup(
		p_board_def: BoardDefinition,
		p_rules_cfg: GameRulesConfig,
		p_sound_manager: SoundManager
) -> void:
	_board_def = p_board_def
	_rules_cfg = p_rules_cfg
	sound_manager = p_sound_manager
	_ai_rng.randomize()

	if not _is_built:
		_build_scene_graph()
		_connect_signals()
		_is_built = true


func start_match(configs: Array[PlayerConfig], rules_cfg: GameRulesConfig) -> void:
	_rules_cfg = rules_cfg.duplicate_config()
	game_manager.start_new_game(configs, _board_def, _rules_cfg, false)


func apply_updated_rules(rules_cfg: GameRulesConfig) -> void:
	_rules_cfg = rules_cfg.duplicate_config()
	if game_manager != null and game_manager.rules != null:
		game_manager.rules = _rules_cfg
	if ui_controller != null:
		ui_controller.update_footer_note(_board_def, _rules_cfg)


func _build_scene_graph() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	game_manager = GameManager.new()
	add_child(game_manager)

	board_controller = BoardController.new()
	board_controller.set_board_definition(_board_def)

	token_controller = TokenController.new()
	var token_scene := load("res://scenes/components/BoardToken.tscn") as PackedScene
	token_controller.setup(board_controller, token_scene, sound_manager)

	dice_controller = DiceController.new()
	dice_controller.sound_manager = sound_manager

	ui_controller = UIController.new()
	add_child(ui_controller)
	ui_controller.build_game_hud(board_controller, token_controller, dice_controller, _board_def)


func _connect_signals() -> void:
	ui_controller.roll_pressed.connect(_on_roll_pressed)
	ui_controller.die_selected.connect(_on_die_selected)
	ui_controller.combined_pair_pressed.connect(_on_combined_pair_pressed)
	ui_controller.pair_choice_selected.connect(_on_pair_choice_selected)
	ui_controller.pause_pressed.connect(_on_pause_pressed)
	ui_controller.resume_pressed.connect(_on_resume_pressed)
	ui_controller.restart_pressed.connect(_on_restart_pressed)
	ui_controller.main_menu_pressed.connect(_on_main_menu_pressed)
	ui_controller.rules_pressed.connect(func(): open_rules_requested.emit())
	ui_controller.settings_pressed.connect(func(): open_settings_requested.emit())

	token_controller.token_selected.connect(_on_token_selected)
	token_controller.token_hovered.connect(_on_token_hovered)
	token_controller.move_animation_completed.connect(_on_move_animation_completed)

	dice_controller.roll_completed.connect(_on_dice_roll_completed)

	game_manager.game_initialized.connect(_on_game_initialized)
	game_manager.turn_started.connect(_on_turn_started)
	game_manager.dice_roll_requested.connect(_on_dice_roll_requested)
	game_manager.dice_turn_updated.connect(_on_dice_turn_updated)
	game_manager.legal_moves_ready.connect(_on_legal_moves_ready)
	game_manager.no_legal_moves.connect(_on_no_legal_moves)
	game_manager.move_execution_started.connect(_on_move_execution_started)
	game_manager.player_stats_updated.connect(_on_player_stats_updated)
	game_manager.status_message_changed.connect(_on_status_message_changed)
	game_manager.victory_declared.connect(_on_victory_declared)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_accept") and game_manager != null:
		var cp := game_manager.get_current_player()
		if cp != null and not cp.is_ai() and game_manager.state == GameManager.GameState.WAITING_FOR_ROLL:
			_on_roll_pressed()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and game_manager != null:
		if game_manager.state != GameManager.GameState.GAME_OVER:
			if game_manager.is_paused:
				_on_resume_pressed()
			else:
				_on_pause_pressed()
			get_viewport().set_input_as_handled()


func _on_roll_pressed() -> void:
	if dice_controller.is_rolling():
		return
	if sound_manager != null:
		sound_manager.play_ui_click()
	game_manager.request_dice_roll()


func _on_die_selected(die_index: int) -> void:
	var cp := game_manager.get_current_player()
	if cp == null or cp.is_ai():
		return
	ui_controller.clear_pair_action_choice()
	if game_manager.select_active_die(die_index) and sound_manager != null:
		sound_manager.play_ui_click()


func _on_combined_pair_pressed() -> void:
	var cp := game_manager.get_current_player()
	if cp == null or cp.is_ai():
		return
	ui_controller.clear_pair_action_choice()
	var next_idx := 1 if game_manager.dice_turn.active_die_index == 3 else 3
	if game_manager.select_active_die(next_idx) and sound_manager != null:
		sound_manager.play_ui_click()


func _on_pair_choice_selected(move: RuleEngine.MoveOption) -> void:
	var cp := game_manager.get_current_player()
	if cp == null or cp.is_ai() or move == null:
		return
	board_controller.clear_move_preview()
	game_manager.execute_move(move)


func _on_dice_roll_requested() -> void:
	ui_controller.set_roll_button_enabled(false, "ROLLING...")
	dice_controller.roll_dice()


func _on_dice_roll_completed(die1: int, die2: int) -> void:
	game_manager.submit_dice_result(die1, die2)


func _on_game_initialized(players: Array[PlayerData], board_def: BoardDefinition, rules: GameRulesConfig) -> void:
	board_controller.set_board_definition(board_def)
	token_controller.initialize_tokens(players, board_def)
	ui_controller.initialize_players(players, board_def, rules)
	board_controller.clear_move_preview()


func _on_turn_started(player: PlayerData, is_bonus_roll: bool) -> void:
	board_controller.set_active_seat(player.seat_index)
	board_controller.clear_move_preview()
	token_controller.clear_selectable()
	ui_controller.set_active_turn(player, is_bonus_roll)
	ui_controller.update_players(game_manager.players, player)

	if player.is_ai():
		_run_ai_turn()


func _on_dice_turn_updated(dice_turn: DiceTurnController) -> void:
	var cp := game_manager.get_current_player()
	var is_human_selecting := (
		cp != null and not cp.is_ai()
		and game_manager.state == GameManager.GameState.SELECTING_TOKEN
	)
	ui_controller.sync_dice_turn(dice_turn, game_manager.rules, is_human_selecting)


func _on_legal_moves_ready(moves: Array[RuleEngine.MoveOption], _active_die_index: int) -> void:
	var cp := game_manager.get_current_player()
	if cp != null and cp.is_ai():
		ui_controller.set_roll_button_enabled(false, "AI MOVING...")
		_run_ai_select_move(cp, moves)
	else:
		ui_controller.set_roll_button_enabled(false, "PICK COIN")
		token_controller.set_selectable_moves(moves)


func _on_no_legal_moves(_player: PlayerData, _d1: int, _d2: int) -> void:
	var gen := game_manager.match_generation
	ui_controller.set_roll_button_enabled(false, "NO MOVES")
	await get_tree().create_timer(0.85).timeout
	if is_instance_valid(game_manager) and visible and game_manager.match_generation == gen:
		game_manager.complete_no_moves_pause()


func _on_token_selected(token_id: String) -> void:
	var cp := game_manager.get_current_player()
	if cp == null or cp.is_ai():
		return
	var moves := game_manager.get_moves_for_token(token_id)
	if moves.is_empty():
		return
	if moves.size() == 2:
		var pair_mv: RuleEngine.MoveOption = null
		var split_mv: RuleEngine.MoveOption = null
		for m in moves:
			if m.move_type == RuleEngine.MoveOption.MoveType.MOVE_PAIR:
				pair_mv = m
			elif m.move_type == RuleEngine.MoveOption.MoveType.SPLIT_AND_MOVE_ONE:
				split_mv = m
		if pair_mv != null and split_mv != null:
			ui_controller.show_pair_action_choice(pair_mv, split_mv)
			return

	ui_controller.clear_pair_action_choice()
	board_controller.clear_move_preview()
	game_manager.execute_move(moves[0])


func _on_token_hovered(token_id: String, is_hovering: bool) -> void:
	if not is_hovering:
		board_controller.clear_move_preview()
		return
	var move := game_manager.get_move_for_token(token_id)
	if move != null:
		board_controller.set_move_preview(
			move.to_coord,
			move.step_coords,
			not move.will_capture.is_empty()
		)


func _on_move_execution_started(result: RuleEngine.MoveResult) -> void:
	ui_controller.set_roll_button_enabled(false, "MOVING...")
	board_controller.clear_move_preview()
	token_controller.animate_move_result(result)


func _on_move_animation_completed() -> void:
	game_manager.complete_move_animation()


func _on_player_stats_updated(players: Array[PlayerData]) -> void:
	ui_controller.update_players(players, game_manager.get_current_player())


func _on_status_message_changed(message: String) -> void:
	ui_controller.set_status_message(message)


func _on_victory_declared(winner: PlayerData, reason: String = "") -> void:
	if sound_manager != null:
		sound_manager.play_victory()
	board_controller.clear_move_preview()
	token_controller.clear_selectable()
	ui_controller.show_victory_overlay(winner, reason)


func _on_pause_pressed() -> void:
	if game_manager.state == GameManager.GameState.GAME_OVER:
		return
	game_manager.set_paused(true)
	ui_controller.show_pause_overlay(true)


func _on_resume_pressed() -> void:
	game_manager.set_paused(false)
	ui_controller.show_pause_overlay(false)


func _on_restart_pressed() -> void:
	ui_controller.hide_overlays()
	game_manager.restart_game()


func _on_main_menu_pressed() -> void:
	game_manager.set_paused(false)
	ui_controller.hide_overlays()
	return_to_menu_requested.emit()


func _run_ai_turn() -> void:
	var gen := game_manager.match_generation
	await get_tree().create_timer(0.45).timeout
	if not is_instance_valid(game_manager) or not visible or game_manager.match_generation != gen:
		return
	while game_manager.is_paused:
		await get_tree().create_timer(0.1).timeout
		if not is_instance_valid(game_manager) or not visible or game_manager.match_generation != gen:
			return
	var cp := game_manager.get_current_player()
	if cp != null and cp.is_ai() and game_manager.state == GameManager.GameState.WAITING_FOR_ROLL:
		game_manager.request_dice_roll()


func _run_ai_select_move(player: PlayerData, _moves: Array[RuleEngine.MoveOption]) -> void:
	var gen := game_manager.match_generation
	await get_tree().create_timer(0.50).timeout
	if not is_instance_valid(game_manager) or not visible or game_manager.match_generation != gen:
		return
	while game_manager.is_paused:
		await get_tree().create_timer(0.1).timeout
		if not is_instance_valid(game_manager) or not visible or game_manager.match_generation != gen:
			return
	if game_manager.state != GameManager.GameState.SELECTING_TOKEN:
		return

	var choice := AIController.choose_turn_action(
		player, game_manager.dice_turn, game_manager.players, _board_def, game_manager.rules, player.ai_difficulty, _ai_rng
	)
	if choice.get("move", null) != null:
		game_manager.execute_move(choice["move"], int(choice.get("die_index", 0)))
