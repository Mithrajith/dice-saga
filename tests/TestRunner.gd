extends SceneTree
## Deterministic automated test suite for AshtaArena covering:
## - Authoritative 7x7 board geometry, 9 safe squares, middle-side starts, and spiral routes
## - Independent two-dice movement actions (DiceTurnController)
## - Configurable entry rules (without assuming combined 4/8)
## - Capture, safe-zone protection, exact home entry, doubles without bonus, turn transitions, victory, restart
## - Full 4-player simulated AI match and Main.tscn UI integration

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	print("=== ASHTAARENA AUTOMATED TEST SUITE ===")
	_run_async_suite()


func _run_async_suite() -> void:
	test_authoritative_board_geometry_and_routes()
	test_01_game_initialization()
	test_02_player_count_selection()
	test_03_four_tokens_per_player()
	test_independent_two_dice_movement_3_and_5()
	test_cannot_consume_same_die_twice()
	test_die_order_selection_and_dynamic_refresh()
	test_unusable_die_configurable_rules()
	test_configurable_entry_rules()
	test_doubles_without_bonus()
	test_capture_safe_squares_return_and_bonus_roll()
	test_exact_home_entry_and_overshoot_prevention()
	test_invalid_movement_prevention()
	test_victory_detection_on_first_die()
	test_turn_transitions_clockwise()
	test_game_restart()
	test_ai_turn_action_preferences()
	test_full_4p_simulated_match_to_victory()
	await test_ui_scene_integration()
	await process_frame
	print("=== RESULTS: %d PASSED, 0 FAILED ===" % _passed if _failed == 0 else "=== RESULTS: %d PASSED, %d FAILED ===" % [_passed, _failed])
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


func _make_manager(player_count: int = 2, entry_mode := GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES, entry_vals: Array[int] = [1, 6]) -> GameManager:
	var board := BoardDefinition.create_traditional_7x7()
	var rules := GameRulesConfig.new()
	rules.entry_rule_mode = entry_mode
	rules.entry_die_values = entry_vals
	var configs := PlayerConfig.create_default_roster(player_count, board)
	var gm := GameManager.new()
	gm.start_new_game(configs, board, rules, true)
	return gm


func test_authoritative_board_geometry_and_routes() -> void:
	var board := BoardDefinition.create_traditional_7x7()
	var errors := board.validate()
	_assert_eq(errors.size(), 0, "Authoritative 7x7 board passes all route & geometry validations")
	_assert_eq(board.home_destination, BoardDefinition.rc(3, 3), "Central destination is (row=3, col=3)")

	# Verify exact 9 safe squares using zero-based (row, col)
	var expected_safe := [
		BoardDefinition.rc(0, 3),
		BoardDefinition.rc(1, 1),
		BoardDefinition.rc(1, 5),
		BoardDefinition.rc(3, 0),
		BoardDefinition.rc(3, 3),
		BoardDefinition.rc(3, 6),
		BoardDefinition.rc(5, 1),
		BoardDefinition.rc(5, 5),
		BoardDefinition.rc(6, 3),
	]
	for es in expected_safe:
		_assert_true(board.is_safe_square(es), "Safe square exists at (row=%d, col=%d)" % [es.y, es.x])

	# Verify Bottom player route milestones: outer CCW -> (6,2)->(5,1) -> middle CW -> (5,2)->(4,2) -> inner CW -> (4,3)->(3,3)
	var p0_path := board.get_path_for_seat(0)
	_assert_eq(p0_path[0], BoardDefinition.rc(6, 3), "Bottom start at (6,3)")
	_assert_eq(p0_path[1], BoardDefinition.rc(6, 4), "Outer ring moves counter-clockwise (6,3)->(6,4)")
	_assert_eq(p0_path[23], BoardDefinition.rc(6, 2), "Outer ring finishes at (6,2)")
	_assert_eq(p0_path[24], BoardDefinition.rc(5, 1), "Diagonal entry into 5x5 middle corner (5,1)")
	_assert_eq(p0_path[28], BoardDefinition.rc(1, 1), "Middle 5x5 ring moves clockwise to (1,1)")
	_assert_eq(p0_path[39], BoardDefinition.rc(5, 2), "Middle ring finishes at (5,2)")
	_assert_eq(p0_path[40], BoardDefinition.rc(4, 2), "Steps inward to 3x3 ring (4,2)")
	_assert_eq(p0_path[47], BoardDefinition.rc(4, 3), "Inner ring finishes at (4,3)")
	_assert_eq(p0_path[48], BoardDefinition.rc(3, 3), "Enters central HOME (3,3)")


func test_01_game_initialization() -> void:
	var gm := _make_manager(2)
	_assert_eq(gm.state, GameManager.GameState.WAITING_FOR_ROLL, "Initial state is WAITING_FOR_ROLL")
	_assert_eq(gm.current_player_index, 0, "Starts at player 0")
	_assert_eq(gm.winner, null, "No winner at start")
	gm.free()


func test_02_player_count_selection() -> void:
	for count in [2, 3, 4]:
		var gm := _make_manager(count)
		_assert_eq(gm.players.size(), count, "Supports %d players" % count)
		gm.free()


func test_03_four_tokens_per_player() -> void:
	var gm := _make_manager(4)
	var all_four := true
	for p in gm.players:
		if p.tokens.size() != 4 or p.get_base_token_count() != 4:
			all_four = false
	_assert_true(all_four, "Each of 4 players starts with 4 coins in staging base")
	gm.free()


func test_independent_two_dice_movement_3_and_5() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 0 # (6,3)
	p0.tokens[1].state = TokenState.LocationState.ACTIVE
	p0.tokens[1].progress = 2 # (6,5)

	# Roll Die 1 = 3, Die 2 = 5 -> MUST NOT add to 8!
	gm.request_dice_roll()
	gm.submit_dice_result(3, 5)
	_assert_eq(gm.dice_turn.die1_value, 3, "Independent Dice: die1 tracked as 3")
	_assert_eq(gm.dice_turn.die2_value, 5, "Independent Dice: die2 tracked as 5")
	_assert_eq(gm.dice_turn.active_die_index, 1, "Independent Dice: first movement action is Die 1 (3)")
	_assert_eq(gm.dice_turn.die1_completed, false, "Die 1 not completed before move")
	_assert_eq(gm.dice_turn.die2_completed, false, "Die 2 not completed before move")

	# Move coin 0 by Die 1 (3 cells: 0 -> 3)
	_assert_true(gm.select_token_for_move("p0_t0"), "Select coin 0 for Die 1 (3 steps)")
	_assert_eq(p0.tokens[0].progress, 3, "Coin 0 moved exactly 3 cells (not 8)")
	_assert_eq(gm.dice_turn.die1_completed, true, "Die 1 marked completed")
	_assert_eq(gm.dice_turn.die2_completed, false, "Die 2 still pending")
	_assert_eq(gm.dice_turn.active_die_index, 2, "Active die switched to Die 2 (5)")
	_assert_eq(gm.state, GameManager.GameState.SELECTING_TOKEN, "Still in SELECTING_TOKEN for Die 2")

	# Move coin 1 by Die 2 (5 cells: 2 -> 7)
	_assert_true(gm.select_token_for_move("p0_t1"), "Select coin 1 for Die 2 (5 steps)")
	_assert_eq(p0.tokens[1].progress, 7, "Coin 1 moved exactly 5 cells")
	_assert_eq(gm.dice_turn.die2_completed, true, "Die 2 marked completed")
	_assert_eq(gm.dice_turn.turn_completed, true, "Turn marked completed after both dice used")
	_assert_eq(gm.current_player_index, 1, "Turn advances to Player 1 after both dice complete")
	gm.free()


func test_cannot_consume_same_die_twice() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 0

	gm.request_dice_roll()
	gm.submit_dice_result(2, 4)
	var first_move := gm.dice_turn.get_move_for_token("p0_t0", 1)
	_assert_true(gm.execute_move(first_move, 1), "Consume Die 1 once")
	_assert_eq(gm.dice_turn.can_consume_die(1), false, "can_consume_die(1) is false after consumption")
	_assert_eq(gm.execute_move(first_move, 1), false, "Attempting to consume Die 1 twice is rejected")
	_assert_eq(gm.select_active_die(1), false, "Cannot switch active_die_index back to consumed Die 1")
	gm.free()


func test_die_order_selection_and_dynamic_refresh() -> void:
	var gm := _make_manager(2, GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES, [6])
	var p0 := gm.players[0] # All 4 coins start in BASE!

	# Roll (2, 6): Die 1 (2) cannot enter from base, Die 2 (6) CAN enter!
	gm.request_dice_roll()
	gm.submit_dice_result(2, 6)
	_assert_eq(gm.dice_turn.die1_forfeited, true, "Die 1 (2) forfeited when all coins in base and entry requires 6")
	_assert_eq(gm.dice_turn.active_die_index, 2, "Auto-selects playable Die 2 (6)")
	_assert_true(gm.select_token_for_move("p0_t0"), "Coin 0 enters on Die 2 (6)")
	_assert_eq(p0.tokens[0].progress, 0, "Coin 0 placed at start square")
	_assert_eq(gm.current_player_index, 1, "Turn ends because Die 1 was already forfeited")

	# Next P0 turn: coin 0 is on board, roll (3, 6): player chooses Die 2 (6) FIRST to advance coin 0, then plays Die 1 (3)
	gm.request_dice_roll()
	gm.submit_dice_result(2, 3) # P1 has no entry on 2 or 3 -> passes back to P0

	gm.request_dice_roll()
	gm.submit_dice_result(3, 6)
	_assert_true(gm.select_active_die(2), "Player switches to play Die 2 (6) before Die 1 (3)")
	_assert_true(gm.select_token_for_move("p0_t1"), "Enter coin 1 with Die 2 (6)")
	# Now Die 1 (3) can move either coin 0 OR newly entered coin 1!
	_assert_eq(gm.dice_turn.legal_moves_die1.size(), 2, "Die 1 legal moves refreshed to include newly entered coin 1")
	_assert_true(gm.select_token_for_move("p0_t1"), "Move newly entered coin 1 by Die 1 (3)")
	_assert_eq(p0.tokens[1].progress, 3, "Coin 1 entered on Die 2 and advanced 3 on Die 1")
	gm.free()


func test_unusable_die_configurable_rules() -> void:
	# Rule: skip_unusable_die_and_continue = false -> unusable first die ends turn immediately
	var gm := _make_manager(2, GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES, [6])
	gm.rules.skip_unusable_die_and_continue = false
	gm.request_dice_roll()
	gm.submit_dice_result(2, 6) # Die 1 (2) unusable -> forfeits Die 2 as well!
	_assert_eq(gm.dice_turn.die1_forfeited, true, "Strict rule: Die 1 forfeited")
	_assert_eq(gm.dice_turn.die2_forfeited, true, "Strict rule: Die 2 also forfeited when skip_unusable_die_and_continue=false")
	_assert_eq(gm.current_player_index, 1, "Strict rule: Turn passes to next player")
	gm.free()


func test_configurable_entry_rules() -> void:
	# Verify earlier combined 4/8 is NOT applied automatically to independent dice
	var gm := _make_manager(2, GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES, [1, 6])
	gm.request_dice_roll()
	gm.submit_dice_result(4, 4) # Independent 4 and 4 should NOT enter when rule is [1, 6]
	_assert_eq(gm.current_player_index, 1, "Combined 4+4=8 / individual 4 does not enter under [1,6] entry rule")
	gm.free()

	# Custom configured entry = [4]
	var gm4 := _make_manager(2, GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES, [4])
	gm4.request_dice_roll()
	gm4.submit_dice_result(4, 2)
	_assert_eq(gm4.state, GameManager.GameState.SELECTING_TOKEN, "Configurable [4] entry allows Die 4 to enter")
	gm4.free()

	# FREE_ENTRY mode (any die 1..6)
	var gm_free := _make_manager(2, GameRulesConfig.EntryRuleMode.FREE_ENTRY, [])
	gm_free.request_dice_roll()
	gm_free.submit_dice_result(2, 5)
	_assert_eq(gm_free.state, GameManager.GameState.SELECTING_TOKEN, "FREE_ENTRY allows any die value to enter")
	gm_free.free()


func test_doubles_without_bonus() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 0

	gm.request_dice_roll()
	gm.submit_dice_result(3, 3) # Doubles (3, 3)
	_assert_eq(gm.dice_turn.bonus_roll_earned, false, "Doubles (3,3) do not grant bonus roll")
	gm.select_token_for_move("p0_t0")
	gm.select_token_for_move("p0_t0")
	_assert_eq(p0.tokens[0].progress, 6, "Both 3-step actions executed")
	_assert_eq(gm.current_player_index, 1, "Turn passes after doubles without extra turn")
	gm.free()


func test_capture_safe_squares_return_and_bonus_roll() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0] # Seat 0 (Bottom)
	var p1 := gm.players[1] # Seat 2 (Top, 12 steps offset on outer ring)

	# Put P1 coin 0 on normal outer square (row=6, col=4) -> Seat 0 progress 1, Seat 2 progress 13
	p1.tokens[0].state = TokenState.LocationState.ACTIVE
	p1.tokens[0].progress = 13
	_assert_eq(p1.tokens[0].get_board_coord(gm.board), BoardDefinition.rc(6, 4), "Setup: P1 coin 0 on normal (6,4)")
	_assert_eq(gm.board.is_safe_square(BoardDefinition.rc(6, 4)), false, "(6,4) is normal non-safe square")

	# Put P1 coin 1 on inner corner safe square (row=1, col=1) -> Seat 0 progress 28, Seat 2 progress 36
	p1.tokens[1].state = TokenState.LocationState.ACTIVE
	p1.tokens[1].progress = 36
	_assert_eq(p1.tokens[1].get_board_coord(gm.board), BoardDefinition.rc(1, 1), "Setup: P1 coin 1 on safe X square (1,1)")
	_assert_eq(gm.board.is_safe_square(BoardDefinition.rc(1, 1)), true, "(1,1) is safe X square")

	# P0 coin 0 at (6,3) progress 0; P0 coin 1 at (3,1) progress 26 (2 steps before (1,1)!)
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 0
	p0.tokens[1].state = TokenState.LocationState.ACTIVE
	p0.tokens[1].progress = 26

	# Roll (1, 2):
	# Die 1 (1): P0 coin 0 moves 0->1 to (6,4) -> CAPTURES P1 coin 0!
	# Die 2 (2): P0 coin 1 moves 26->28 to safe (1,1) -> NO capture on P1 coin 1!
	gm.request_dice_roll()
	gm.submit_dice_result(1, 2)
	gm.select_token_for_move("p0_t0")
	_assert_eq(p1.tokens[0].state, TokenState.LocationState.BASE, "Captured opponent coin returns to BASE")
	_assert_eq(p1.tokens[0].progress, -1, "Captured coin progress reset to -1")
	_assert_eq(p0.captures_made, 1, "Capture counter incremented")
	_assert_eq(gm.dice_turn.bonus_roll_earned, true, "Capture recorded bonus roll")
	# Still must finish Die 2 before bonus roll begins!
	_assert_eq(gm.state, GameManager.GameState.SELECTING_TOKEN, "Player still finishes remaining Die 2 before taking bonus roll")

	gm.select_token_for_move("p0_t1")
	_assert_eq(p1.tokens[1].state, TokenState.LocationState.ACTIVE, "Opponent on safe square (1,1) protected from capture")
	_assert_eq(gm.current_player_index, 0, "Capturing player receives bonus roll after completing turn")
	_assert_eq(gm.is_bonus_turn, true, "Bonus turn flag active")
	gm.free()


func test_exact_home_entry_and_overshoot_prevention() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 46 # (4,4) -> needs exact 2 to reach HOME (48)

	# Roll (3, 2): Die 1 (3) overshoots (46+3=49 > 48) -> forfeited! Die 2 (2) enters HOME exactly!
	gm.request_dice_roll()
	gm.submit_dice_result(3, 2)
	_assert_eq(gm.dice_turn.die1_forfeited, true, "Overshoot die (3 when needing 2) has no legal move")
	_assert_eq(gm.dice_turn.active_die_index, 2, "Exact die (2) remains playable")
	_assert_true(gm.select_token_for_move("p0_t0"), "Exact die 2 enters HOME (3,3)")
	_assert_eq(p0.tokens[0].state, TokenState.LocationState.HOME, "Coin state becomes HOME")
	_assert_eq(p0.tokens[0].get_board_coord(gm.board), BoardDefinition.rc(3, 3), "Coin rests at (3,3)")
	gm.free()


func test_invalid_movement_prevention() -> void:
	var gm := _make_manager(2)
	_assert_eq(gm.select_token_for_move("p0_t0"), false, "Cannot select coin before rolling")
	gm.request_dice_roll()
	gm.submit_dice_result(1, 6)
	_assert_eq(gm.request_dice_roll(), false, "Cannot roll again while selecting coin")
	_assert_eq(gm.select_token_for_move("p1_t0"), false, "Cannot select opponent coin")
	_assert_eq(gm.select_token_for_move("nonexistent"), false, "Cannot select nonexistent coin")
	gm.free()


func test_victory_detection_on_first_die() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	for i in range(3):
		p0.tokens[i].state = TokenState.LocationState.HOME
		p0.tokens[i].progress = 48
	p0.tokens[3].state = TokenState.LocationState.ACTIVE
	p0.tokens[3].progress = 46 # needs 2

	gm.request_dice_roll()
	gm.submit_dice_result(2, 5) # Die 1 (2) wins immediately; Die 2 (5) not needed
	gm.select_token_for_move("p0_t3")

	_assert_eq(gm.state, GameManager.GameState.GAME_OVER, "Game ends immediately when 4th coin reaches HOME on Die 1")
	_assert_eq(gm.winner, p0, "Winner declared as P0")
	_assert_eq(gm.request_dice_roll(), false, "Further rolls blocked after victory")
	gm.free()


func test_turn_transitions_clockwise() -> void:
	var gm := _make_manager(4, GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES, [6])
	_assert_eq(gm.current_player_index, 0, "Starts at seat 0 (Bottom)")
	for expected in [1, 2, 3, 0]:
		gm.request_dice_roll()
		gm.submit_dice_result(2, 3) # No 6 -> passes
		_assert_eq(gm.current_player_index, expected, "Turn advances clockwise to player %d" % expected)
	gm.free()


func test_game_restart() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	for i in range(3):
		p0.tokens[i].state = TokenState.LocationState.HOME
		p0.tokens[i].progress = 48
	p0.tokens[3].state = TokenState.LocationState.ACTIVE
	p0.tokens[3].progress = 47
	gm.request_dice_roll()
	gm.submit_dice_result(1, 3)
	gm.select_token_for_move("p0_t3")
	_assert_eq(gm.state, GameManager.GameState.GAME_OVER, "Precheck: Match ended")

	gm.restart_game()
	_assert_eq(gm.state, GameManager.GameState.WAITING_FOR_ROLL, "Restart resets state")
	_assert_eq(gm.winner, null, "Restart clears winner")
	_assert_eq(gm.players.size(), 2, "Restart keeps 2 players")
	_assert_eq(gm.players[0].get_base_token_count(), 4, "Restart resets all 4 coins to base")
	gm.free()


func test_ai_turn_action_preferences() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 45 # Needs 3 for HOME
	p0.tokens[1].state = TokenState.LocationState.ACTIVE
	p0.tokens[1].progress = 2

	gm.request_dice_roll()
	gm.submit_dice_result(4, 3) # Die 2 (3) reaches HOME directly!
	var choice := AIController.choose_turn_action(
		p0, gm.dice_turn, gm.players, gm.board, gm.rules, PlayerConfig.AIDifficulty.HARD
	)
	_assert_eq(int(choice.get("die_index", 0)), 2, "AI Hard chooses Die 2 (3) first to reach HOME")
	_assert_true(choice.get("move") != null and choice["move"].reaches_home, "AI Hard picks HOME move")
	gm.free()


func test_full_4p_simulated_match_to_victory() -> void:
	var gm := _make_manager(4, GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES, [1, 6])
	for c in gm.player_configs:
		c.control_type = PlayerConfig.ControlType.AI
		c.ai_difficulty = PlayerConfig.AIDifficulty.HARD
	gm.restart_game()

	var rng := RandomNumberGenerator.new()
	rng.seed = 987654
	var rolls := 0
	while gm.state != GameManager.GameState.GAME_OVER and rolls < 3000:
		rolls += 1
		gm.request_dice_roll()
		gm.submit_dice_result(rng.randi_range(1, 6), rng.randi_range(1, 6))
		while gm.state == GameManager.GameState.SELECTING_TOKEN:
			var cp := gm.get_current_player()
			var choice := AIController.choose_turn_action(
				cp, gm.dice_turn, gm.players, gm.board, gm.rules, cp.ai_difficulty, rng
			)
			if choice.is_empty():
				break
			gm.execute_move(choice["move"], int(choice["die_index"]))

	_assert_eq(gm.state, GameManager.GameState.GAME_OVER, "Full 4-player independent-dice AI match finishes cleanly (rolls=%d)" % rolls)
	_assert_true(gm.winner != null and gm.winner.get_home_token_count() == 4, "Winner has all 4 coins at (3,3) HOME")
	gm.free()


func test_ui_scene_integration() -> void:
	var main_packed := load("res://scenes/Main.tscn") as PackedScene
	_assert_true(main_packed != null, "UI Integration: Main.tscn loads cleanly")
	var main_inst := main_packed.instantiate() as Main
	get_root().add_child(main_inst)
	await process_frame

	_assert_true(main_inst.main_menu.visible, "UI Integration: MainMenu visible on launch")
	var configs := PlayerConfig.create_default_roster(4, main_inst.board_def)
	main_inst.main_menu.play_requested.emit(configs)
	await process_frame

	_assert_true(main_inst.game_scene.visible, "UI Integration: GameScene visible after play")
	_assert_eq(main_inst.game_scene.game_manager.players.size(), 4, "UI Integration: 4 players bound")
	main_inst.game_scene._on_pause_pressed()
	_assert_eq(main_inst.game_scene.game_manager.is_paused, true, "UI Integration: Pause engages")
	main_inst.game_scene._on_main_menu_pressed()
	_assert_true(main_inst.main_menu.visible, "UI Integration: Returns cleanly to MainMenu")

	main_inst.queue_free()
	await process_frame
