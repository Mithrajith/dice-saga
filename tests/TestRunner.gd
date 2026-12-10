extends SceneTree
## Deterministic automated test suite for AshtaArena covering all 16 required rule/engine tests
## plus board geometry validation, configurable rules, AI evaluation, full AI match simulation, and UI integration.

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	print("=== ASHTAARENA AUTOMATED TEST SUITE ===")
	_run_async_suite()


func _run_async_suite() -> void:
	test_board_definition_valid()
	test_01_game_initialization()
	test_02_player_count_selection()
	test_03_four_tokens_per_player()
	test_04_valid_entry_4_and_8()
	test_05_invalid_entry_values()
	test_06_normal_token_movement()
	test_07_doubles_without_bonus()
	test_08_09_10_11_capture_safe_return_and_bonus_roll()
	test_12_exact_home_entry_and_overshoot_prevention()
	test_13_invalid_movement_prevention()
	test_14_victory_detection()
	test_15_turn_transitions()
	test_16_game_restart()
	test_configurable_entry_rules()
	test_ai_controller_preferences()
	test_full_4p_simulated_match_to_victory()
	await test_ui_scene_integration()
	await process_frame
	print("=== RESULTS: %d PASSED, %d FAILED ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)


func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		_passed += 1
		print("[PASS] %s (got %s)" % [label, str(actual)])
	else:
		_failed += 1
		push_error("[FAIL] %s (expected %s, got %s)" % [label, str(expected), str(actual)])


func _make_manager(player_count: int = 2) -> GameManager:
	var board := BoardDefinition.create_default_prototype()
	var rules := GameRulesConfig.new()
	var configs := PlayerConfig.create_default_roster(player_count, board)
	var gm := GameManager.new()
	gm.start_new_game(configs, board, rules, true)
	return gm


func test_board_definition_valid() -> void:
	var board := BoardDefinition.create_default_prototype()
	var errors := board.validate()
	_assert_eq(errors.size(), 0, "BoardDefinition prototype passes geometric & orthogonal validation")
	_assert_eq(board.is_authenticated_traditional_board, false, "Prototype board explicitly marked non-traditional")


func test_01_game_initialization() -> void:
	var gm := _make_manager(2)
	_assert_eq(gm.state, GameManager.GameState.WAITING_FOR_ROLL, "Test 1: Initial state is WAITING_FOR_ROLL")
	_assert_eq(gm.current_player_index, 0, "Test 1: Starts at player 0")
	_assert_eq(gm.winner, null, "Test 1: No winner at start")
	gm.free()


func test_02_player_count_selection() -> void:
	for count in [2, 3, 4]:
		var gm := _make_manager(count)
		_assert_eq(gm.players.size(), count, "Test 2: Supports %d players" % count)
		gm.free()


func test_03_four_tokens_per_player() -> void:
	var gm := _make_manager(4)
	var all_four := true
	for p in gm.players:
		if p.tokens.size() != 4 or p.get_base_token_count() != 4:
			all_four = false
	_assert_true(all_four, "Test 3: Each of 4 players starts with 4 tokens in base")
	gm.free()


func test_04_valid_entry_4_and_8() -> void:
	var gm := _make_manager(2)
	gm.request_dice_roll()
	gm.submit_dice_result(2, 2)
	_assert_eq(gm.state, GameManager.GameState.SELECTING_TOKEN, "Test 4: Roll 4 allows token entry selection")
	_assert_eq(gm.current_legal_moves.size(), 4, "Test 4: All 4 base tokens eligible on roll 4")
	gm.select_token_for_move("p0_t0")
	var p0 := gm.players[0]
	_assert_eq(p0.tokens[0].state, TokenState.LocationState.ACTIVE, "Test 4: Token 0 is ACTIVE after entering on 4")
	_assert_eq(p0.tokens[0].progress, 0, "Test 4: Token 0 at start progress 0")
	_assert_eq(p0.tokens[0].get_board_coord(gm.board), gm.board.player_starts[0], "Test 4: Token 0 placed on start square")

	gm.request_dice_roll()
	gm.submit_dice_result(3, 5)
	_assert_eq(gm.state, GameManager.GameState.SELECTING_TOKEN, "Test 4: Roll 8 allows token entry selection")
	gm.select_token_for_move("p1_t0")
	var p1 := gm.players[1]
	_assert_eq(p1.tokens[0].state, TokenState.LocationState.ACTIVE, "Test 4: Player 1 token entered on roll 8")
	gm.free()


func test_05_invalid_entry_values() -> void:
	var invalid_pairs := [
		[1, 1], [1, 2], [2, 3], [2, 4], [3, 4], [4, 5], [4, 6], [5, 6], [6, 6]
	]
	var all_blocked := true
	for pair in invalid_pairs:
		var gm := _make_manager(2)
		var p0 := gm.players[0]
		var moves := RuleEngine.get_legal_moves(p0, gm.players, pair[0] + pair[1], gm.board, gm.rules)
		if not moves.is_empty():
			all_blocked = false
		gm.free()
	_assert_true(all_blocked, "Test 5: All non-4/8 dice totals reject base entry")


func test_06_normal_token_movement() -> void:
	var gm := _make_manager(2)
	gm.request_dice_roll()
	gm.submit_dice_result(2, 2) # Enter on 4
	gm.select_token_for_move("p0_t0")
	gm.request_dice_roll()
	gm.submit_dice_result(2, 3) # P1 rolls 5 -> passes
	gm.request_dice_roll()
	gm.submit_dice_result(3, 4) # P0 rolls 7
	gm.select_token_for_move("p0_t0")
	var p0 := gm.players[0]
	_assert_eq(p0.tokens[0].progress, 7, "Test 6: Token advanced 7 steps along route")
	_assert_eq(p0.tokens[0].get_board_coord(gm.board), gm.board.get_coord_at_progress(0, 7), "Test 6: Token coordinate matches route coordinate")
	gm.free()


func test_07_doubles_without_bonus() -> void:
	var gm := _make_manager(2)
	gm.request_dice_roll()
	gm.submit_dice_result(2, 2)
	gm.select_token_for_move("p0_t0")
	_assert_eq(gm.current_player_index, 1, "Test 7: Doubles (2+2) do not grant bonus roll")

	gm.request_dice_roll()
	gm.submit_dice_result(4, 4)
	gm.select_token_for_move("p1_t0")
	_assert_eq(gm.current_player_index, 0, "Test 7: Doubles (4+4) do not grant bonus roll")

	gm.request_dice_roll()
	gm.submit_dice_result(3, 3)
	gm.select_token_for_move("p0_t0")
	_assert_eq(gm.current_player_index, 1, "Test 7: Doubles (3+3) advance and pass turn without bonus")
	gm.free()


func test_08_09_10_11_capture_safe_return_and_bonus_roll() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	var p1 := gm.players[1]

	p1.tokens[0].state = TokenState.LocationState.ACTIVE
	p1.tokens[0].progress = 16 # (0,4) = P0 progress 4 (normal non-safe)
	p1.tokens[1].state = TokenState.LocationState.ACTIVE
	p1.tokens[1].progress = 14 # (0,6) = P0 progress 2 (safe square)
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 0 # (2,6)

	_assert_eq(gm.board.is_safe_square(Vector2i(0, 6)), true, "Test 9: Verify (0,6) is safe square")
	_assert_eq(gm.board.is_safe_square(Vector2i(0, 4)), false, "Verify (0,4) is normal square")

	# Safe-square landing: P0 moves 2 to (0,6)
	gm.request_dice_roll()
	gm.submit_dice_result(1, 1)
	gm.select_token_for_move("p0_t0")
	_assert_eq(p1.tokens[1].state, TokenState.LocationState.ACTIVE, "Test 9: Opponent on safe square is NOT captured")
	_assert_eq(gm.current_player_index, 1, "Test 9: Landing on safe square grants NO bonus roll")

	# P1 moves token 1 by 3 off safe square
	gm.request_dice_roll()
	gm.submit_dice_result(1, 2)
	gm.select_token_for_move("p1_t1")
	_assert_eq(gm.current_player_index, 0, "Turn returned to P0")

	# P0 moves 2 from progress 2 to progress 4 (0,4) -> CAPTURES P1 token 0
	gm.request_dice_roll()
	gm.submit_dice_result(1, 1)
	gm.select_token_for_move("p0_t0")
	_assert_eq(p1.tokens[0].state, TokenState.LocationState.BASE, "Test 8 & 10: Captured opponent returns to BASE")
	_assert_eq(p1.tokens[0].progress, -1, "Test 10: Captured token progress reset to -1")
	_assert_eq(p0.captures_made, 1, "Test 8: Capturing player captures_made incremented")
	_assert_eq(gm.current_player_index, 0, "Test 11: Capturing player receives additional bonus roll")
	_assert_eq(gm.is_bonus_turn, true, "Test 11: Bonus turn flag active")
	gm.free()


func test_12_exact_home_entry_and_overshoot_prevention() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	var max_p := gm.board.get_max_progress(0)
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = max_p - 4

	gm.request_dice_roll()
	gm.submit_dice_result(2, 3) # 5 -> overshoot
	_assert_eq(gm.current_player_index, 1, "Test 12: Overshoot roll has no legal moves and passes turn")
	_assert_eq(p0.tokens[0].progress, max_p - 4, "Test 12: Token did not overshoot home")

	gm.request_dice_roll()
	gm.submit_dice_result(1, 2) # P1 passes

	gm.request_dice_roll()
	gm.submit_dice_result(1, 3) # exact 4
	_assert_true(gm.select_token_for_move("p0_t0"), "Test 12: Exact roll 4 allows home entry")
	_assert_eq(p0.tokens[0].state, TokenState.LocationState.HOME, "Test 12: Token state is HOME")
	_assert_eq(p0.tokens[0].get_board_coord(gm.board), gm.board.home_destination, "Test 12: Token reached (3,3)")
	gm.free()


func test_13_invalid_movement_prevention() -> void:
	var gm := _make_manager(2)
	_assert_eq(gm.select_token_for_move("p0_t0"), false, "Test 13: Cannot select token while WAITING_FOR_ROLL")
	gm.request_dice_roll()
	gm.submit_dice_result(2, 2)
	_assert_eq(gm.request_dice_roll(), false, "Test 13: Cannot roll again during SELECTING_TOKEN")
	_assert_eq(gm.select_token_for_move("p1_t0"), false, "Test 13: Cannot select opponent token")
	_assert_eq(gm.select_token_for_move("invalid_id"), false, "Test 13: Cannot select nonexistent token")
	gm.free()


func test_14_victory_detection() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	var max_p := gm.board.get_max_progress(0)
	for i in range(3):
		p0.tokens[i].state = TokenState.LocationState.HOME
		p0.tokens[i].progress = max_p
	p0.tokens[3].state = TokenState.LocationState.ACTIVE
	p0.tokens[3].progress = max_p - 3

	gm.request_dice_roll()
	gm.submit_dice_result(1, 2)
	gm.select_token_for_move("p0_t3")

	_assert_eq(gm.state, GameManager.GameState.GAME_OVER, "Test 14: Game state transitions to GAME_OVER")
	_assert_eq(gm.winner, p0, "Test 14: Winner declared as P0")
	_assert_eq(gm.request_dice_roll(), false, "Test 14: Normal gameplay stopped after victory")
	gm.free()


func test_15_turn_transitions() -> void:
	var gm := _make_manager(3)
	_assert_eq(gm.current_player_index, 0, "Test 15: Turn starts at 0")
	gm.request_dice_roll()
	gm.submit_dice_result(1, 2)
	_assert_eq(gm.current_player_index, 1, "Test 15: Advances 0 -> 1")
	gm.request_dice_roll()
	gm.submit_dice_result(2, 3)
	_assert_eq(gm.current_player_index, 2, "Test 15: Advances 1 -> 2")
	gm.request_dice_roll()
	gm.submit_dice_result(4, 5)
	_assert_eq(gm.current_player_index, 0, "Test 15: Wraps clockwise 2 -> 0")
	gm.free()


func test_16_game_restart() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	var max_p := gm.board.get_max_progress(0)
	for i in range(3):
		p0.tokens[i].state = TokenState.LocationState.HOME
		p0.tokens[i].progress = max_p
	p0.tokens[3].state = TokenState.LocationState.ACTIVE
	p0.tokens[3].progress = max_p - 2
	gm.request_dice_roll()
	gm.submit_dice_result(1, 1)
	gm.select_token_for_move("p0_t3")
	_assert_eq(gm.state, GameManager.GameState.GAME_OVER, "Test 16 precheck: Match ended")

	gm.restart_game()
	_assert_eq(gm.state, GameManager.GameState.WAITING_FOR_ROLL, "Test 16: Restart resets state to WAITING_FOR_ROLL")
	_assert_eq(gm.winner, null, "Test 16: Restart clears winner")
	_assert_eq(gm.players.size(), 2, "Test 16: Restart preserves player count")
	_assert_eq(gm.players[0].get_base_token_count(), 4, "Test 16: Restart returns all tokens to base")
	_assert_eq(gm.players[0].rolls_taken, 0, "Test 16: Restart clears player stats")
	gm.free()


func test_configurable_entry_rules() -> void:
	var board := BoardDefinition.create_default_prototype()
	var rules := GameRulesConfig.new()
	rules.entry_totals = [4, 8, 12]
	var configs := PlayerConfig.create_default_roster(2, board)
	var gm := GameManager.new()
	gm.start_new_game(configs, board, rules, true)

	gm.request_dice_roll()
	gm.submit_dice_result(6, 6)
	_assert_eq(gm.state, GameManager.GameState.SELECTING_TOKEN, "Configurable entry: 12 allowed when configured")
	gm.free()


func test_ai_controller_preferences() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	var p1 := gm.players[1]
	var max_p := gm.board.get_max_progress(0)

	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = max_p - 4
	p0.tokens[1].state = TokenState.LocationState.ACTIVE
	p0.tokens[1].progress = 2
	p1.tokens[0].state = TokenState.LocationState.ACTIVE
	p1.tokens[0].progress = 10

	var moves := RuleEngine.get_legal_moves(p0, gm.players, 4, gm.board, gm.rules)
	var chosen := AIController.choose_move(p0, moves, gm.players, gm.board, PlayerConfig.AIDifficulty.HARD)
	_assert_true(chosen != null and chosen.reaches_home, "AI Hard prioritizes exact home finish")
	gm.free()


func test_full_4p_simulated_match_to_victory() -> void:
	var board := BoardDefinition.create_default_prototype()
	var rules := GameRulesConfig.new()
	var configs := PlayerConfig.create_default_roster(4, board)
	for c in configs:
		c.control_type = PlayerConfig.ControlType.AI
		c.ai_difficulty = PlayerConfig.AIDifficulty.HARD

	var gm := GameManager.new()
	gm.start_new_game(configs, board, rules, true)

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261210
	var turns := 0
	while gm.state != GameManager.GameState.GAME_OVER and turns < 2000:
		turns += 1
		gm.request_dice_roll()
		gm.submit_dice_result(rng.randi_range(1, 6), rng.randi_range(1, 6))
		if gm.state == GameManager.GameState.SELECTING_TOKEN:
			var cp := gm.get_current_player()
			var chosen := AIController.choose_move(
				cp, gm.current_legal_moves, gm.players, board, cp.ai_difficulty, rng
			)
			gm.execute_move(chosen)

	_assert_eq(gm.state, GameManager.GameState.GAME_OVER, "Full 4-player simulated match completes cleanly (turns=%d)" % turns)
	_assert_true(gm.winner != null and gm.winner.get_home_token_count() == 4, "Full 4-player simulated match declares valid 4-token winner")
	gm.free()


func test_ui_scene_integration() -> void:
	var main_packed := load("res://scenes/Main.tscn") as PackedScene
	_assert_true(main_packed != null, "UI Integration: Main.tscn loads cleanly")
	var main_inst := main_packed.instantiate() as Main
	get_root().add_child(main_inst)
	await process_frame

	_assert_true(main_inst.main_menu.visible, "UI Integration: MainMenu visible on launch")
	_assert_true(not main_inst.game_scene.visible, "UI Integration: GameScene hidden on launch")

	var configs := PlayerConfig.create_default_roster(4, main_inst.board_def)
	main_inst.main_menu.play_requested.emit(configs)
	await process_frame
	_assert_true(not main_inst.main_menu.visible, "UI Integration: MainMenu hides when match starts")
	_assert_true(main_inst.game_scene.visible, "UI Integration: GameScene becomes visible when match starts")
	_assert_eq(main_inst.game_scene.game_manager.players.size(), 4, "UI Integration: 4 players initialized in GameScene")

	main_inst.game_scene._on_pause_pressed()
	_assert_eq(main_inst.game_scene.game_manager.is_paused, true, "UI Integration: Pause state engages")
	main_inst.game_scene._on_restart_pressed()
	_assert_eq(main_inst.game_scene.game_manager.is_paused, false, "UI Integration: Restart unpauses cleanly")
	_assert_eq(main_inst.game_scene.game_manager.players.size(), 4, "UI Integration: Restart keeps 4 players")
	main_inst.game_scene._on_main_menu_pressed()
	_assert_true(main_inst.main_menu.visible, "UI Integration: Returns cleanly to MainMenu")

	main_inst.queue_free()
	await process_frame
