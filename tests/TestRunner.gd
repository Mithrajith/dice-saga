extends SceneTree
## Deterministic automated test suite for AshtaArena covering:
## - Kenney Board Game Icons integration in Asserts/
## - Authoritative 7x7 board geometry, 9 safe squares, middle-side starts, and spiral routes
## - Independent two-dice movement actions (DiceTurnController)
## - Kill-required inner 5x5 ring gate (team-wide unlock)
## - Outer no-same-color stacking & inner dark-green X pairing (2,4,6,8,10,12 -> /2 steps)
## - Separation allowed ONLY on X safe squares
## - Capture, safe-zone protection, exact home entry, victory, restart, full AI match, and UI scene flow

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	print("=== ASHTAARENA AUTOMATED TEST SUITE ===")
	_run_async_suite()


func _run_async_suite() -> void:
	test_kenney_asserts_load()
	test_authoritative_board_geometry_and_routes()
	test_01_game_initialization()
	test_02_player_count_selection()
	test_03_four_tokens_per_player()
	test_independent_two_dice_movement_3_and_5()
	test_cannot_consume_same_die_twice()
	test_die_order_selection_and_dynamic_refresh()
	test_unusable_die_configurable_rules()
	test_entry_rules_1_or_6_and_outer_no_stacking()
	test_kill_gate_required_for_inner_5x5_ring()
	test_outer_back_to_back_lineup_victory()
	test_pairing_in_dark_green_x_and_even_movement_2_to_12()
	test_separation_only_on_x_safe_square()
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


func _make_manager(player_count: int = 2, entry_mode := GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES, entry_vals: Array[int] = [1, 6]) -> GameManager:
	var board := BoardDefinition.create_traditional_7x7()
	var rules := GameRulesConfig.new()
	rules.entry_rule_mode = entry_mode
	rules.entry_die_values = entry_vals
	var configs := PlayerConfig.create_default_roster(player_count, board)
	var gm := GameManager.new()
	gm.start_new_game(configs, board, rules, true)
	return gm


func test_kenney_asserts_load() -> void:
	for i in range(1, 7):
		_assert_true(AssetLibrary.get_dice_texture(i) != null, "Kenney dice_%d.png loads" % i)
	_assert_true(AssetLibrary.get_single_coin_icon() != null, "Kenney pawn.png loads")
	_assert_true(AssetLibrary.get_paired_coin_icon() != null, "Kenney pawns.png loads")
	_assert_true(AssetLibrary.get_crown_icon() != null, "Kenney crown_a.png loads")
	_assert_true(AssetLibrary.get_sword_icon() != null, "Kenney sword.png loads")
	_assert_true(AssetLibrary.get_lock_icon() != null, "Kenney lock_closed.png loads")


func test_authoritative_board_geometry_and_routes() -> void:
	var board := BoardDefinition.create_traditional_7x7()
	var errors := board.validate()
	_assert_eq(errors.size(), 0, "Authoritative 7x7 board passes all route & geometry validations")
	_assert_eq(board.home_destination, BoardDefinition.rc(3, 3), "Central destination is (row=3, col=3)")

	var expected_safe := [
		BoardDefinition.rc(0, 3), BoardDefinition.rc(1, 1), BoardDefinition.rc(1, 5),
		BoardDefinition.rc(3, 0), BoardDefinition.rc(3, 3), BoardDefinition.rc(3, 6),
		BoardDefinition.rc(5, 1), BoardDefinition.rc(5, 5), BoardDefinition.rc(6, 3),
	]
	for es in expected_safe:
		_assert_true(board.is_safe_square(es), "Safe square exists at (row=%d, col=%d)" % [es.y, es.x])


func test_01_game_initialization() -> void:
	var gm := _make_manager(2)
	_assert_eq(gm.state, GameManager.GameState.WAITING_FOR_ROLL, "Initial state is WAITING_FOR_ROLL")
	_assert_eq(gm.players[0].inner_ring_unlocked, false, "Players start with inner 5x5 ring locked")
	gm.free()


func test_02_player_count_selection() -> void:
	for count in [2, 3, 4]:
		var gm := _make_manager(count)
		_assert_eq(gm.players.size(), count, "Supports %d players" % count)
		gm.free()


func test_03_four_tokens_per_player() -> void:
	var gm := _make_manager(4)
	var all_six := true
	for p in gm.players:
		if p.tokens.size() != 6 or p.get_base_token_count() != 6:
			all_six = false
	_assert_true(all_six, "Each of 4 players starts with 6 coins in staging base")
	gm.free()


func test_independent_two_dice_movement_3_and_5() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 0
	p0.tokens[1].state = TokenState.LocationState.ACTIVE
	p0.tokens[1].progress = 2

	gm.request_dice_roll()
	gm.submit_dice_result(3, 5)
	_assert_eq(gm.dice_turn.die1_value, 3, "Independent Dice: die1 tracked as 3")
	_assert_eq(gm.dice_turn.die2_value, 5, "Independent Dice: die2 tracked as 5")

	_assert_true(gm.select_token_for_move("p0_t0"), "Select coin 0 for Die 1 (3 steps)")
	_assert_eq(p0.tokens[0].progress, 3, "Coin 0 moved 3 cells (not 8)")
	_assert_eq(gm.dice_turn.die1_completed, true, "Die 1 marked completed")
	_assert_eq(gm.dice_turn.active_die_index, 2, "Active die switched to Die 2 (5)")

	_assert_true(gm.select_token_for_move("p0_t1"), "Select coin 1 for Die 2 (5 steps)")
	_assert_eq(p0.tokens[1].progress, 7, "Coin 1 moved 5 cells")
	_assert_eq(gm.dice_turn.die2_completed, true, "Die 2 marked completed")
	_assert_eq(gm.dice_turn.turn_completed, true, "Turn marked completed after both dice used")
	_assert_eq(gm.current_player_index, 1, "Turn advances to Player 1")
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
	_assert_eq(gm.dice_turn.can_consume_die(1), false, "can_consume_die(1) false after use")
	_assert_eq(gm.execute_move(first_move, 1), false, "Consuming Die 1 twice rejected")
	gm.free()


func test_die_order_selection_and_dynamic_refresh() -> void:
	var gm := _make_manager(2, GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES, [6])
	var p0 := gm.players[0]
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 2 # out on (6,5) so start (6,3) is free!

	gm.request_dice_roll()
	gm.submit_dice_result(3, 6)
	_assert_true(gm.select_active_die(2), "Player chooses Die 2 (6) first")
	_assert_true(gm.select_token_for_move("p0_t1"), "Coin 1 enters on Die 2 (6)")
	_assert_eq(gm.dice_turn.legal_moves_die1.size(), 2, "Die 1 refreshes to include newly entered coin 1")
	_assert_true(gm.select_token_for_move("p0_t1"), "Newly entered coin 1 advances 3 on Die 1")
	_assert_eq(p0.tokens[1].progress, 3, "Coin 1 moved to progress 3")
	gm.free()


func test_unusable_die_configurable_rules() -> void:
	var gm := _make_manager(2, GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES, [6])
	gm.rules.skip_unusable_die_and_continue = false
	gm.request_dice_roll()
	gm.submit_dice_result(2, 6)
	_assert_eq(gm.dice_turn.die1_forfeited, true, "Strict rule: Die 1 forfeited")
	_assert_eq(gm.dice_turn.die2_forfeited, true, "Strict rule: Die 2 forfeited")
	_assert_eq(gm.current_player_index, 1, "Strict rule: Turn passes")
	gm.free()


func test_entry_rules_1_or_6_and_outer_no_stacking() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]

	# Roll (1, 6): Die 1 (1) enters coin 0 onto (6,3); now Die 2 (6) CANNOT enter coin 1 onto (6,3) because same-color coins cannot share outer box!
	gm.request_dice_roll()
	gm.submit_dice_result(1, 6)
	_assert_true(gm.select_token_for_move("p0_t0"), "Coin 0 enters on Die 1 (1)")
	_assert_eq(p0.tokens[0].progress, 0, "Coin 0 at start square (6,3)")
	# Coin 1 cannot enter onto occupied (6,3), so Die 2 (6) can only move Coin 0!
	var d2_enters := 0
	for m in gm.dice_turn.legal_moves_die2:
		if m.move_type == RuleEngine.MoveOption.MoveType.ENTER:
			d2_enters += 1
	_assert_eq(d2_enters, 0, "Cannot enter second same-color coin onto occupied outer start (6,3)")

	# Move Coin 0 off start by 6 -> progress 6; then put Coin 1 at progress 2 -> Coin 1 cannot land on Coin 0 at progress 6
	gm.select_token_for_move("p0_t0")
	_assert_eq(p0.tokens[0].progress, 6, "Coin 0 moved off start to progress 6")
	p0.tokens[1].state = TokenState.LocationState.ACTIVE
	p0.tokens[1].progress = 2
	var m_collide := RuleEngine.get_legal_moves_for_die(p0, gm.players, 4, gm.board, gm.rules)
	var hit_own_outer := false
	for m in m_collide:
		if m.token == p0.tokens[1] and m.to_progress == 6:
			hit_own_outer = true
	_assert_eq(hit_own_outer, false, "Same-color coins cannot share a box outside inner dark-green X boxes")

	# User choice on 1 or 6: when start (6,3) is free and player has base coins AND active coins, BOTH Get (Enter) and Move are legal!
	p0.tokens[0].progress = 4
	p0.tokens[1].reset_to_base()
	var choice_moves := RuleEngine.get_legal_moves_for_die(p0, gm.players, 6, gm.board, gm.rules)
	var has_enter_opt := false
	var has_move_opt := false
	for cm in choice_moves:
		if cm.move_type == RuleEngine.MoveOption.MoveType.ENTER:
			has_enter_opt = true
		elif cm.move_type == RuleEngine.MoveOption.MoveType.ADVANCE_SINGLE and cm.token == p0.tokens[0]:
			has_move_opt = true
	_assert_true(has_enter_opt and has_move_opt, "On 1 or 6, user can decide between Get (Enter) and Move")
	gm.free()


func test_kill_gate_required_for_inner_5x5_ring() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	var p1 := gm.players[1]

	# Put P0 coin 0 at progress 22 ((6,1), 1 cell before outer end 23) with NO kill yet!
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 22
	_assert_eq(p0.inner_ring_unlocked, false, "Inner 5x5 locked before any kill")

	# Roll (1, 2): Die 1 (1) can step 22 -> 23 (still outer ring, stands outside dark green (5,1)!).
	# Die 2 (2) would step 23 -> 25 (inside 5x5) -> MUST BE BLOCKED!
	gm.request_dice_roll()
	gm.submit_dice_result(1, 2)
	_assert_true(gm.select_token_for_move("p0_t0"), "Can advance 22->23 standing outside dark green")
	_assert_eq(p0.tokens[0].progress, 23, "Coin stands at outer cell 23 (6,2)")
	_assert_eq(gm.dice_turn.die2_forfeited, true, "Cannot enter inner 5x5 ring without killing an enemy coin")
	_assert_eq(gm.current_player_index, 1, "Turn ends while coin waits at gate 23")

	# Now set up P0 coin 1 to kill P1 coin 0 on normal outer square (6,4) = P0 progress 1
	p1.tokens[0].state = TokenState.LocationState.ACTIVE
	p1.tokens[0].progress = 13 # (6,4)
	p0.tokens[1].state = TokenState.LocationState.ACTIVE
	p0.tokens[1].progress = 0  # (6,3)

	gm.request_dice_roll()
	gm.submit_dice_result(2, 3) # P1 passes (no 1 or 6, P1 coin 0 moves? wait move P1 coin 0 off or skip)
	# Actually P1 coin 0 is active so P1 moves coin 0! Put P1 coin 1 at (6,4) and keep P1 coin 0 on (1,5) or just pass via RuleEngine test
	gm.free()

	var gm2 := _make_manager(2)
	var q0 := gm2.players[0]
	var q1 := gm2.players[1]
	q0.tokens[0].state = TokenState.LocationState.ACTIVE
	q0.tokens[0].progress = 23 # waiting at gate (6,2)
	q0.tokens[1].state = TokenState.LocationState.ACTIVE
	q0.tokens[1].progress = 0  # at (6,3)
	q1.tokens[0].state = TokenState.LocationState.ACTIVE
	q1.tokens[0].progress = 13 # at (6,4) = Q0 progress 1

	# Q0 rolls (1, 2): Die 1 (1) kills Q1 coin 0 at (6,4) -> UNLOCKS inner ring! Then Die 2 (2) lets Q0 coin 0 cross 23 -> 25!
	gm2.request_dice_roll()
	gm2.submit_dice_result(1, 2)
	gm2.select_token_for_move("p0_t1")
	_assert_eq(q0.inner_ring_unlocked, true, "Killing an enemy coin unlocks inner 5x5 ring for entire team")
	_assert_eq(gm2.dice_turn.active_die_index, 2, "Die 2 (2) now unlocks crossing gate for waiting coin 0")
	_assert_true(gm2.select_token_for_move("p0_t0"), "Waiting coin 0 crosses gate 23 -> 25 after kill!")
	_assert_eq(q0.tokens[0].progress, 25, "Coin 0 entered inner 5x5 ring at progress 25")
	gm2.free()


func test_outer_back_to_back_lineup_victory() -> void:
	# Case 1: All 6 coins lined up back-to-back outside inner gate (18,19,20,21,22,23) WITHOUT a kill -> WIN!
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	p0.inner_ring_unlocked = false
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 23
	p0.tokens[1].state = TokenState.LocationState.ACTIVE
	p0.tokens[1].progress = 22
	p0.tokens[2].state = TokenState.LocationState.ACTIVE
	p0.tokens[2].progress = 21
	p0.tokens[3].state = TokenState.LocationState.ACTIVE
	p0.tokens[3].progress = 20
	p0.tokens[4].state = TokenState.LocationState.ACTIVE
	p0.tokens[4].progress = 19
	p0.tokens[5].state = TokenState.LocationState.ACTIVE
	p0.tokens[5].progress = 16 # Needs 2 to reach 18 (back-to-back {18,19,20,21,22,23})

	_assert_eq(RuleEngine.check_outer_lineup_victory(p0, gm.rules), false, "Non-consecutive {16,19,20,21,22,23} is not a win")

	gm.request_dice_roll()
	gm.submit_dice_result(2, 5) # Die 1 (2) moves coin 5 from 16 -> 18
	_assert_true(gm.select_token_for_move("p0_t5"), "Coin 5 moves to 18 completing {18..23}")
	_assert_eq(RuleEngine.check_outer_lineup_victory(p0, gm.rules), true, "Back-to-back {18..23} with no kill triggers outer lineup victory")
	_assert_eq(gm.state, GameManager.GameState.GAME_OVER, "Game transitions to GAME_OVER on outer lineup victory")
	_assert_eq(gm.winner, p0, "Winner declared as P0")
	gm.free()

	# Case 2: Same {18..23} positions when inner_ring_unlocked == true -> NOT a win (must enter 5x5 & reach HOME)
	var gm_unlocked := _make_manager(2)
	var u0 := gm_unlocked.players[0]
	u0.inner_ring_unlocked = true
	for i in range(6):
		u0.tokens[i].state = TokenState.LocationState.ACTIVE
		u0.tokens[i].progress = 18 + i
	_assert_eq(RuleEngine.check_outer_lineup_victory(u0, gm_unlocked.rules), false, "With kill unlocked, {18..23} does not auto-win")
	_assert_eq(RuleEngine.check_victory(u0, gm_unlocked.rules), false, "Must reach HOME (3,3) once inner ring is unlocked")
	gm_unlocked.free()


func test_pairing_in_dark_green_x_and_even_movement_2_to_12() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	p0.inner_ring_unlocked = true

	# Place coin 0 at inner dark-green X (5,1) = progress 24; coin 1 at (6,2) = progress 23
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 24
	p0.tokens[1].state = TokenState.LocationState.ACTIVE
	p0.tokens[1].progress = 22

	# Roll (2, 4): Die 1 (2) moves coin 1 from 22 -> 24 ((5,1)) -> PAIRS with coin 0!
	# Then Die 2 (4) moves the PAIR by 4/2 = 2 steps (24 -> 26, landing at (3,1) non-X)!
	gm.request_dice_roll()
	gm.submit_dice_result(2, 4)
	gm.select_token_for_move("p0_t1")
	_assert_eq(p0.tokens[0].paired_with_id, "p0_t1", "Coin 0 paired with Coin 1 inside dark-green X (5,1)")
	_assert_eq(p0.tokens[1].paired_with_id, "p0_t0", "Coin 1 paired with Coin 0 inside dark-green X (5,1)")

	_assert_true(gm.select_token_for_move("p0_t0"), "Die 2 (4) moves paired duo by 2 steps")
	_assert_eq(p0.tokens[0].progress, 26, "Pair coin 0 at progress 26 (3,1)")
	_assert_eq(p0.tokens[1].progress, 26, "Pair coin 1 at progress 26 (3,1)")

	# Verify Coin 2 cannot land on non-X (3,1) or even on another inner dark-green X that already has a pair!
	p0.tokens[2].state = TokenState.LocationState.ACTIVE
	p0.tokens[2].progress = 25
	var m_block := RuleEngine.get_legal_moves_for_die(p0, gm.players, 1, gm.board, gm.rules)
	var can_join_pair := false
	for m in m_block:
		if m.token == p0.tokens[2] and m.to_progress == 26:
			can_join_pair = true
	_assert_eq(can_join_pair, false, "3rd same-color coin cannot share box with an existing pair")

	# Test combined even dice (3 + 5 = 8 -> 4 steps; 6 + 6 = 12 -> 6 steps; 5 + 5 = 10 -> 5 steps)
	p0.tokens[2].reset_to_base()
	gm.current_player_index = 0
	gm.state = GameManager.GameState.WAITING_FOR_ROLL
	gm.request_dice_roll()
	gm.submit_dice_result(3, 5) # Sum 8 -> 4 steps (26 -> 30)!
	_assert_eq(gm.dice_turn.active_die_index, 3, "Auto-selects Combined Pair (8 -> 4 steps) when only paired coin exists on non-X")
	_assert_true(gm.select_token_for_move("p0_t0"), "Combined 8 moves pair 4 steps (26 -> 30)")
	_assert_eq(p0.tokens[0].progress, 30, "Pair moved 4 steps to progress 30")
	_assert_eq(p0.tokens[1].progress, 30, "Partner moved 4 steps to progress 30")
	_assert_eq(gm.dice_turn.die1_completed and gm.dice_turn.die2_completed, true, "Combined move consumes both dice")

	# Test 12 (6+6 -> 6 steps) and 10 (5+5 -> 5 steps)
	gm.current_player_index = 0
	gm.state = GameManager.GameState.WAITING_FOR_ROLL
	gm.request_dice_roll()
	gm.submit_dice_result(6, 6)
	gm.select_active_die(3)
	gm.select_token_for_move("p0_t0")
	_assert_eq(p0.tokens[0].progress, 36, "Combined 12 moves pair 6 steps (30 -> 36)")

	gm.current_player_index = 0
	gm.state = GameManager.GameState.WAITING_FOR_ROLL
	gm.request_dice_roll()
	gm.submit_dice_result(5, 5)
	gm.select_token_for_move("p0_t0")
	_assert_eq(p0.tokens[0].progress, 41, "Combined 10 moves pair 5 steps (36 -> 41)")
	gm.free()


func test_separation_only_on_x_safe_square() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	p0.inner_ring_unlocked = true

	# Pair at NON-X square (4,1) = progress 25
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 25
	p0.tokens[0].paired_with_id = "p0_t1"
	p0.tokens[1].state = TokenState.LocationState.ACTIVE
	p0.tokens[1].progress = 25
	p0.tokens[1].paired_with_id = "p0_t0"

	# Roll (3, 4): On non-X (4,1), Die 1 (3) has NO split move; only Die 2 (4 -> 2 steps) moves pair!
	gm.request_dice_roll()
	gm.submit_dice_result(3, 4)
	_assert_eq(gm.dice_turn.die1_forfeited, true, "Cannot split pair on non-X square with odd die 3")
	_assert_eq(gm.dice_turn.active_die_index, 2, "Only even die 4 moves pair together")

	# Move pair to X square (1,1) = progress 28
	p0.tokens[0].progress = 28
	p0.tokens[1].progress = 28
	_assert_eq(gm.board.is_safe_square(p0.tokens[0].get_board_coord(gm.board)), true, "Setup: Pair on X square (1,1)")

	gm.current_player_index = 0
	gm.state = GameManager.GameState.WAITING_FOR_ROLL
	gm.request_dice_roll()
	gm.submit_dice_result(3, 5)
	# On X square (1,1), Die 1 (3) CAN split & move one coin 3 steps (28 -> 31), leaving partner behind at (1,1)!
	_assert_eq(gm.dice_turn.active_die_index, 1, "On X square, odd Die 1 (3) allows splitting pair")
	_assert_true(gm.select_token_for_move("p0_t0"), "Split pair and move Coin 0 by 3")
	_assert_eq(p0.tokens[0].is_paired(), false, "Coin 0 unpaired after splitting on X")
	_assert_eq(p0.tokens[1].is_paired(), false, "Coin 1 unpaired after splitting on X")
	_assert_eq(p0.tokens[0].progress, 31, "Coin 0 moved 3 steps to 31")
	_assert_eq(p0.tokens[1].progress, 28, "Coin 1 remained on X square (1,1)")
	# Now Coin 1 can move 5 steps on Die 2!
	_assert_true(gm.select_token_for_move("p0_t1"), "Coin 1 moves 5 steps independently on Die 2")
	_assert_eq(p0.tokens[1].progress, 33, "Coin 1 advanced to 33")
	gm.free()


func test_doubles_without_bonus() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 0

	gm.request_dice_roll()
	gm.submit_dice_result(3, 3)
	_assert_eq(gm.dice_turn.bonus_roll_earned, false, "Doubles (3,3) do not grant bonus roll")
	gm.select_token_for_move("p0_t0")
	gm.select_token_for_move("p0_t0")
	_assert_eq(p0.tokens[0].progress, 6, "Both 3-step actions executed")
	_assert_eq(gm.current_player_index, 1, "Turn passes after doubles without extra turn")
	gm.free()


func test_capture_safe_squares_return_and_bonus_roll() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	var p1 := gm.players[1]
	p0.inner_ring_unlocked = true

	p1.tokens[0].state = TokenState.LocationState.ACTIVE
	p1.tokens[0].progress = 13 # (6,4) normal
	p1.tokens[1].state = TokenState.LocationState.ACTIVE
	p1.tokens[1].progress = 36 # (1,1) safe X
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 0  # (6,3)
	p0.tokens[1].state = TokenState.LocationState.ACTIVE
	p0.tokens[1].progress = 26 # (3,1)

	gm.request_dice_roll()
	gm.submit_dice_result(1, 2)
	gm.select_token_for_move("p0_t0")
	_assert_eq(p1.tokens[0].state, TokenState.LocationState.BASE, "Captured opponent coin returns to BASE")
	_assert_eq(p0.captures_made, 1, "Capture counter incremented")
	_assert_eq(gm.dice_turn.bonus_roll_earned, true, "Capture recorded bonus roll")

	gm.select_token_for_move("p0_t1")
	_assert_eq(p1.tokens[1].state, TokenState.LocationState.ACTIVE, "Opponent on safe square (1,1) protected")
	_assert_eq(gm.current_player_index, 0, "Capturing player receives bonus roll after turn completes")
	_assert_eq(gm.is_bonus_turn, true, "Bonus turn flag active")
	gm.free()


func test_exact_home_entry_and_overshoot_prevention() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	p0.inner_ring_unlocked = true
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 46

	gm.request_dice_roll()
	gm.submit_dice_result(3, 2)
	_assert_eq(gm.dice_turn.die1_forfeited, true, "Overshoot die 3 forfeited")
	_assert_true(gm.select_token_for_move("p0_t0"), "Exact die 2 enters HOME (3,3)")
	_assert_eq(p0.tokens[0].state, TokenState.LocationState.HOME, "Coin state becomes HOME")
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
	p0.inner_ring_unlocked = true
	for i in range(5):
		p0.tokens[i].state = TokenState.LocationState.HOME
		p0.tokens[i].progress = 48
	p0.tokens[5].state = TokenState.LocationState.ACTIVE
	p0.tokens[5].progress = 46

	gm.request_dice_roll()
	gm.submit_dice_result(2, 5)
	gm.select_token_for_move("p0_t5")

	_assert_eq(gm.state, GameManager.GameState.GAME_OVER, "Game ends immediately when 6th coin reaches HOME")
	_assert_eq(gm.winner, p0, "Winner declared as P0")
	_assert_eq(gm.request_dice_roll(), false, "Further rolls blocked after victory")
	gm.free()


func test_turn_transitions_clockwise() -> void:
	var gm := _make_manager(4, GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES, [6])
	_assert_eq(gm.current_player_index, 0, "Starts at seat 0 (Bottom)")
	for expected in [1, 2, 3, 0]:
		gm.request_dice_roll()
		gm.submit_dice_result(2, 3)
		_assert_eq(gm.current_player_index, expected, "Turn advances clockwise to player %d" % expected)
	gm.free()


func test_game_restart() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	p0.inner_ring_unlocked = true
	for i in range(5):
		p0.tokens[i].state = TokenState.LocationState.HOME
		p0.tokens[i].progress = 48
	p0.tokens[5].state = TokenState.LocationState.ACTIVE
	p0.tokens[5].progress = 47
	gm.request_dice_roll()
	gm.submit_dice_result(1, 3)
	gm.select_token_for_move("p0_t5")

	gm.restart_game()
	_assert_eq(gm.state, GameManager.GameState.WAITING_FOR_ROLL, "Restart resets state")
	_assert_eq(gm.winner, null, "Restart clears winner")
	_assert_eq(gm.players[0].inner_ring_unlocked, false, "Restart re-locks inner 5x5 ring")
	_assert_eq(gm.players[0].get_base_token_count(), 6, "Restart resets all 6 coins to base")
	gm.free()


func test_ai_turn_action_preferences() -> void:
	var gm := _make_manager(2)
	var p0 := gm.players[0]
	p0.inner_ring_unlocked = true
	p0.tokens[0].state = TokenState.LocationState.ACTIVE
	p0.tokens[0].progress = 45
	p0.tokens[1].state = TokenState.LocationState.ACTIVE
	p0.tokens[1].progress = 2

	gm.request_dice_roll()
	gm.submit_dice_result(4, 3)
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
	rng.seed = 20261210
	var rolls := 0
	while gm.state != GameManager.GameState.GAME_OVER and rolls < 5000:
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

	_assert_eq(gm.state, GameManager.GameState.GAME_OVER, "Full 4-player 6-coin match with kill-gate & pairing finishes cleanly (rolls=%d)" % rolls)
	_assert_true(gm.winner != null and RuleEngine.check_victory(gm.winner, gm.rules), "Winner satisfies valid victory condition (6 HOME or 6 back-to-back outer gate)")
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
