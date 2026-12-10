class_name UIController
extends Control
## Coordinates all HUD elements on the Game Screen: 4 player panels, turn banner,
## independent two-dice tray, combined-pair button, X-split choice prompt, pause & victory overlays.

signal roll_pressed()
signal die_selected(die_index: int)
signal combined_pair_pressed()
signal pair_choice_selected(move: RuleEngine.MoveOption)
signal pause_pressed()
signal resume_pressed()
signal restart_pressed()
signal main_menu_pressed()
signal rules_pressed()
signal settings_pressed()

var _panels_by_seat: Dictionary = {}
var _turn_banner_panel: PanelContainer
var _turn_swatch: ColorRect
var _turn_title: Label
var _status_label: Label
var _dice_status_label: Label
var _dice_hint_label: Label
var _footer_note: Label
var _roll_button: Button
var _combined_button: Button
var _split_choice_box: HBoxContainer
var _pair_choice_btn: Button
var _split_choice_btn: Button
var _pending_pair_move: RuleEngine.MoveOption = null
var _pending_split_move: RuleEngine.MoveOption = null

var _dice_controller: DiceController
var _board_host: Control

var _pause_overlay: Control
var _victory_overlay: Control
var _victory_title: Label
var _victory_reason: Label
var _victory_swatch: ColorRect
var _victory_stats: Label


func build_game_hud(
		board_ctrl: BoardController,
		token_ctrl: TokenController,
		dice_ctrl: DiceController,
		board_def: BoardDefinition
) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dice_controller = dice_ctrl

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = UIThemeHelper.BG_DEEP
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	margin.add_child(hbox)

	# LEFT COLUMN: Seat 1 (Left), Utility Card, Seat 0 (Bottom)
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(262, 0)
	left_col.add_theme_constant_override("separation", 12)
	hbox.add_child(left_col)

	left_col.add_child(_create_seat_panel(1, board_def))

	var left_spacer := Control.new()
	left_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(left_spacer)

	var util_card := PanelContainer.new()
	util_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.BG_PANEL, UIThemeHelper.BORDER_DARK, 1))
	left_col.add_child(util_card)

	var util_vbox := VBoxContainer.new()
	util_vbox.add_theme_constant_override("separation", 8)
	util_card.add_child(util_vbox)

	var pause_btn := Button.new()
	pause_btn.text = "Pause / Menu"
	UIThemeHelper.apply_button_theme(pause_btn, false)
	pause_btn.pressed.connect(func(): pause_pressed.emit())
	util_vbox.add_child(pause_btn)

	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 8)
	util_vbox.add_child(util_row)

	var rules_btn := Button.new()
	rules_btn.text = "Rules"
	rules_btn.icon = AssetLibrary.get_rules_icon()
	rules_btn.expand_icon = true
	rules_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemeHelper.apply_button_theme(rules_btn, false)
	rules_btn.pressed.connect(func(): rules_pressed.emit())
	util_row.add_child(rules_btn)

	var settings_btn := Button.new()
	settings_btn.text = "Settings"
	settings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIThemeHelper.apply_button_theme(settings_btn, false)
	settings_btn.pressed.connect(func(): settings_pressed.emit())
	util_row.add_child(settings_btn)

	var left_spacer_b := Control.new()
	left_spacer_b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(left_spacer_b)

	left_col.add_child(_create_seat_panel(0, board_def))

	# CENTER COLUMN: Turn banner + 7x7 Board + Footer note
	var center_col := VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.add_theme_constant_override("separation", 8)
	hbox.add_child(center_col)

	_turn_banner_panel = PanelContainer.new()
	_turn_banner_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.BG_PANEL, UIThemeHelper.GOLD, 2, 10))
	center_col.add_child(_turn_banner_panel)

	var banner_row := HBoxContainer.new()
	banner_row.add_theme_constant_override("separation", 10)
	_turn_banner_panel.add_child(banner_row)

	_turn_swatch = ColorRect.new()
	_turn_swatch.custom_minimum_size = Vector2(18, 18)
	_turn_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	banner_row.add_child(_turn_swatch)

	_turn_title = Label.new()
	_turn_title.text = "ASHTAARENA"
	_turn_title.add_theme_font_size_override("font_size", 17)
	_turn_title.add_theme_color_override("font_color", UIThemeHelper.GOLD_BRIGHT)
	banner_row.add_child(_turn_title)

	_status_label = Label.new()
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", UIThemeHelper.TEXT_LIGHT)
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	banner_row.add_child(_status_label)

	_board_host = Control.new()
	_board_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_col.add_child(_board_host)

	board_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	token_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	token_ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
	_board_host.add_child(board_ctrl)
	_board_host.add_child(token_ctrl)

	_footer_note = Label.new()
	_footer_note.text = "%s  •  9 Safe X Squares  •  Kill 1 to Enter Inner 5×5" % board_def.layout_name
	_footer_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_note.add_theme_font_size_override("font_size", 12)
	_footer_note.add_theme_color_override("font_color", UIThemeHelper.TEXT_MUTED)
	center_col.add_child(_footer_note)

	# RIGHT COLUMN: Seat 2 (Top), Independent Dice Tray, Seat 3 (Right)
	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(262, 0)
	right_col.add_theme_constant_override("separation", 10)
	hbox.add_child(right_col)

	right_col.add_child(_create_seat_panel(2, board_def))

	var right_spacer_t := Control.new()
	right_spacer_t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(right_spacer_t)

	var dice_card := PanelContainer.new()
	dice_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.BG_CARD, UIThemeHelper.GOLD, 2, 14))
	right_col.add_child(dice_card)

	var dice_vbox := VBoxContainer.new()
	dice_vbox.add_theme_constant_override("separation", 7)
	dice_card.add_child(dice_vbox)

	var dice_hdr := Label.new()
	dice_hdr.text = "INDEPENDENT DICE"
	dice_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dice_hdr.add_theme_font_size_override("font_size", 13)
	dice_hdr.add_theme_color_override("font_color", UIThemeHelper.TEXT_MUTED)
	dice_vbox.add_child(dice_hdr)

	var dice_center := CenterContainer.new()
	dice_vbox.add_child(dice_center)

	dice_ctrl.add_theme_constant_override("separation", 16)
	var d1 := DiceFace.new()
	d1.custom_minimum_size = Vector2(64, 64)
	var d2 := DiceFace.new()
	d2.custom_minimum_size = Vector2(64, 64)
	dice_ctrl.add_child(d1)
	dice_ctrl.add_child(d2)
	dice_ctrl.setup(d1, d2)
	dice_ctrl.die_selected.connect(func(idx: int): die_selected.emit(idx))
	dice_center.add_child(dice_ctrl)

	_dice_status_label = Label.new()
	_dice_status_label.text = "Roll to begin"
	_dice_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dice_status_label.add_theme_font_size_override("font_size", 14)
	_dice_status_label.add_theme_color_override("font_color", UIThemeHelper.GOLD_BRIGHT)
	dice_vbox.add_child(_dice_status_label)

	_dice_hint_label = Label.new()
	_dice_hint_label.text = "Each die moves separately"
	_dice_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dice_hint_label.add_theme_font_size_override("font_size", 11)
	_dice_hint_label.add_theme_color_override("font_color", UIThemeHelper.TEXT_MUTED)
	dice_vbox.add_child(_dice_hint_label)

	_combined_button = Button.new()
	_combined_button.text = "Use Sum for Pair"
	_combined_button.visible = false
	_combined_button.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.apply_button_theme(_combined_button, false)
	_combined_button.pressed.connect(func(): combined_pair_pressed.emit())
	dice_vbox.add_child(_combined_button)

	# Disambiguation row when a paired coin on an X square can either move together OR split
	_split_choice_box = HBoxContainer.new()
	_split_choice_box.visible = false
	_split_choice_box.add_theme_constant_override("separation", 6)
	dice_vbox.add_child(_split_choice_box)

	_pair_choice_btn = Button.new()
	_pair_choice_btn.text = "Move Pair"
	_pair_choice_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pair_choice_btn.add_theme_font_size_override("font_size", 12)
	UIThemeHelper.apply_button_theme(_pair_choice_btn, true)
	_pair_choice_btn.pressed.connect(func():
		var m := _pending_pair_move
		clear_pair_action_choice()
		if m != null:
			pair_choice_selected.emit(m)
	)
	_split_choice_box.add_child(_pair_choice_btn)

	_split_choice_btn = Button.new()
	_split_choice_btn.text = "Split on X"
	_split_choice_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_split_choice_btn.add_theme_font_size_override("font_size", 12)
	UIThemeHelper.apply_button_theme(_split_choice_btn, false)
	_split_choice_btn.pressed.connect(func():
		var m := _pending_split_move
		clear_pair_action_choice()
		if m != null:
			pair_choice_selected.emit(m)
	)
	_split_choice_box.add_child(_split_choice_btn)

	_roll_button = Button.new()
	_roll_button.text = "ROLL DICE"
	_roll_button.custom_minimum_size = Vector2(0, 44)
	_roll_button.add_theme_font_size_override("font_size", 17)
	UIThemeHelper.apply_button_theme(_roll_button, true)
	_roll_button.pressed.connect(func(): roll_pressed.emit())
	dice_vbox.add_child(_roll_button)

	var right_spacer_b := Control.new()
	right_spacer_b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(right_spacer_b)

	right_col.add_child(_create_seat_panel(3, board_def))

	_build_pause_overlay()
	_build_victory_overlay()


func _create_seat_panel(seat: int, board_def: BoardDefinition) -> PlayerPanel:
	var panel := PlayerPanel.new()
	panel.seat_index = seat
	_panels_by_seat[seat] = panel
	var sname := str(board_def.seat_names.get(seat, "Seat %d" % (seat + 1)))
	var scol: Color = board_def.seat_colors.get(seat, Color.GRAY)
	panel.set_empty_seat(seat, sname, scol)
	return panel


func initialize_players(players: Array[PlayerData], board_def: BoardDefinition, rules: GameRulesConfig) -> void:
	for seat in range(4):
		var panel: PlayerPanel = _panels_by_seat.get(seat, null)
		if panel != null:
			var sname := str(board_def.seat_names.get(seat, "Seat %d" % (seat + 1)))
			var scol: Color = board_def.seat_colors.get(seat, Color.GRAY)
			panel.set_empty_seat(seat, sname, scol)

	for p in players:
		var panel: PlayerPanel = _panels_by_seat.get(p.seat_index, null)
		if panel != null:
			panel.bind_player(p)

	update_footer_note(board_def, rules)
	clear_pair_action_choice()
	hide_overlays()


func update_footer_note(board_def: BoardDefinition, rules: GameRulesConfig) -> void:
	if _footer_note != null and board_def != null and rules != null:
		_footer_note.text = "%s  •  Entry: %s  •  Kill 1 to Enter 5×5  •  Pair on Inner X (2–12 even)" % [
			board_def.layout_name,
			rules.get_entry_rule_label()
		]


func update_players(players: Array[PlayerData], active_player: PlayerData) -> void:
	for p in players:
		var panel: PlayerPanel = _panels_by_seat.get(p.seat_index, null)
		if panel != null:
			panel.update_display(active_player != null and p.player_id == active_player.player_id)


func set_active_turn(player: PlayerData, is_bonus: bool) -> void:
	if player == null:
		return
	clear_pair_action_choice()
	_combined_button.visible = false
	_turn_swatch.color = player.color
	_turn_title.text = "%s%s" % [player.display_name, " (BONUS ROLL)" if is_bonus else ""]
	_dice_controller.set_accent_color(player.color)
	_dice_controller.reset_for_new_turn()
	_dice_status_label.text = "Ready to roll"
	_dice_hint_label.text = "2 independent movement actions"
	_roll_button.disabled = player.is_ai()
	_roll_button.text = "AI THINKING..." if player.is_ai() else "ROLL DICE"


func set_roll_button_enabled(enabled: bool, label_text: String = "ROLL DICE") -> void:
	_roll_button.disabled = not enabled
	_roll_button.text = label_text


func show_pair_action_choice(pair_move: RuleEngine.MoveOption, split_move: RuleEngine.MoveOption) -> void:
	_pending_pair_move = pair_move
	_pending_split_move = split_move
	_pair_choice_btn.text = "Pair (%d→%d)" % [pair_move.die_value, pair_move.get_steps_count()]
	_split_choice_btn.text = "Split 1 (%d)" % split_move.get_steps_count()
	_split_choice_box.visible = true


func clear_pair_action_choice() -> void:
	_pending_pair_move = null
	_pending_split_move = null
	if _split_choice_box != null:
		_split_choice_box.visible = false


func sync_dice_turn(dice_turn: DiceTurnController, rules: GameRulesConfig, is_human_selecting: bool) -> void:
	if dice_turn == null:
		return
	_dice_controller.sync_turn_state(dice_turn, is_human_selecting and rules.allow_choosing_die_order)

	if dice_turn.die1_value == 0:
		_combined_button.visible = false
		return

	var d1_tag := _format_die_tag(1, dice_turn.die1_value, dice_turn.die1_completed, dice_turn.die1_forfeited, dice_turn.active_die_index == 1)
	var d2_tag := _format_die_tag(2, dice_turn.die2_value, dice_turn.die2_completed, dice_turn.die2_forfeited, dice_turn.active_die_index == 2)
	_dice_status_label.text = "%s   |   %s" % [d1_tag, d2_tag]

	var can_combine := is_human_selecting and dice_turn.can_consume_die(3)
	_combined_button.visible = can_combine
	if can_combine:
		var sum_v := dice_turn.die1_value + dice_turn.die2_value
		if dice_turn.active_die_index == 3:
			_combined_button.text = "Combined Active (%d → %d steps)" % [sum_v, sum_v / 2]
			UIThemeHelper.apply_button_theme(_combined_button, true)
		else:
			_combined_button.text = "Use Sum for Pair (%d → %d steps)" % [sum_v, sum_v / 2]
			UIThemeHelper.apply_button_theme(_combined_button, false)

	if dice_turn.turn_completed:
		_dice_hint_label.text = "Bonus roll earned!" if dice_turn.bonus_roll_earned else "Turn actions complete"
		clear_pair_action_choice()
	elif dice_turn.active_die_index == 3:
		var sum_v := dice_turn.die1_value + dice_turn.die2_value
		_dice_hint_label.text = "Moving Paired Coins (%d → %d steps)" % [sum_v, sum_v / 2]
	elif is_human_selecting and rules.allow_choosing_die_order and dice_turn.can_consume_die(1) and dice_turn.can_consume_die(2):
		_dice_hint_label.text = "Playing Die %d (%d) — click other die to swap" % [
			dice_turn.active_die_index, dice_turn.get_active_die_value()
		]
	else:
		_dice_hint_label.text = "Playing Die %d (%d steps)" % [
			dice_turn.active_die_index, dice_turn.get_active_die_value()
		]


func _format_die_tag(idx: int, val: int, completed: bool, forfeited: bool, is_active: bool) -> String:
	if forfeited:
		return "D%d:%d (X)" % [idx, val]
	if completed:
		return "D%d:%d ✓" % [idx, val]
	if is_active:
		return "[D%d:%d]" % [idx, val]
	return "D%d:%d" % [idx, val]


func set_status_message(msg: String) -> void:
	if _status_label != null:
		_status_label.text = msg


func show_pause_overlay(paused: bool) -> void:
	if _pause_overlay != null:
		_pause_overlay.visible = paused


func show_victory_overlay(winner: PlayerData, reason: String = "") -> void:
	if _victory_overlay == null or winner == null:
		return
	clear_pair_action_choice()
	_combined_button.visible = false
	_victory_swatch.color = winner.color
	_victory_title.text = "%s WINS!" % winner.display_name.to_upper()
	_victory_reason.text = reason if not reason.is_empty() else "Match Complete"
	_victory_stats.text = "Coins Home: %d / %d   •   Kills: %d   •   Rolls Taken: %d" % [
		winner.get_home_token_count(),
		winner.tokens.size(),
		winner.captures_made,
		winner.rolls_taken
	]
	_roll_button.disabled = true
	_victory_overlay.visible = true


func hide_overlays() -> void:
	if _pause_overlay != null:
		_pause_overlay.visible = false
	if _victory_overlay != null:
		_victory_overlay.visible = false


func _build_pause_overlay() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.visible = false
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_pause_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.03, 0.02, 0.78)
	_pause_overlay.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 310)
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.BG_PANEL, UIThemeHelper.GOLD, 3, 16))
	cc.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var lbl := Label.new()
	lbl.text = "MATCH PAUSED"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", UIThemeHelper.GOLD_BRIGHT)
	vbox.add_child(lbl)

	var resume_btn := Button.new()
	resume_btn.text = "Resume Match"
	UIThemeHelper.apply_button_theme(resume_btn, true)
	resume_btn.pressed.connect(func(): resume_pressed.emit())
	vbox.add_child(resume_btn)

	var restart_btn := Button.new()
	restart_btn.text = "Restart Match"
	UIThemeHelper.apply_button_theme(restart_btn, false)
	restart_btn.pressed.connect(func(): restart_pressed.emit())
	vbox.add_child(restart_btn)

	var menu_btn := Button.new()
	menu_btn.text = "Main Menu"
	UIThemeHelper.apply_button_theme(menu_btn, false)
	menu_btn.pressed.connect(func(): main_menu_pressed.emit())
	vbox.add_child(menu_btn)


func _build_victory_overlay() -> void:
	_victory_overlay = Control.new()
	_victory_overlay.visible = false
	_victory_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_victory_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.03, 0.02, 0.82)
	_victory_overlay.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(480, 320)
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.BG_PANEL, UIThemeHelper.GOLD_BRIGHT, 3, 18))
	cc.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	card.add_child(vbox)

	var hdr := Label.new()
	hdr.text = "VICTORY"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 16)
	hdr.add_theme_color_override("font_color", UIThemeHelper.TEXT_MUTED)
	vbox.add_child(hdr)

	var winner_row := HBoxContainer.new()
	winner_row.alignment = BoxContainer.ALIGNMENT_CENTER
	winner_row.add_theme_constant_override("separation", 12)
	vbox.add_child(winner_row)

	_victory_swatch = ColorRect.new()
	_victory_swatch.custom_minimum_size = Vector2(28, 28)
	_victory_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	winner_row.add_child(_victory_swatch)

	_victory_title = Label.new()
	_victory_title.text = "PLAYER WINS!"
	_victory_title.add_theme_font_size_override("font_size", 28)
	_victory_title.add_theme_color_override("font_color", UIThemeHelper.GOLD_BRIGHT)
	winner_row.add_child(_victory_title)

	_victory_reason = Label.new()
	_victory_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_reason.add_theme_font_size_override("font_size", 14)
	_victory_reason.add_theme_color_override("font_color", UIThemeHelper.GOLD)
	vbox.add_child(_victory_reason)

	_victory_stats = Label.new()
	_victory_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_stats.add_theme_font_size_override("font_size", 15)
	_victory_stats.add_theme_color_override("font_color", UIThemeHelper.TEXT_LIGHT)
	vbox.add_child(_victory_stats)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	var restart_btn := Button.new()
	restart_btn.text = "Play Again"
	restart_btn.custom_minimum_size = Vector2(160, 46)
	UIThemeHelper.apply_button_theme(restart_btn, true)
	restart_btn.pressed.connect(func(): restart_pressed.emit())
	btn_row.add_child(restart_btn)

	var menu_btn := Button.new()
	menu_btn.text = "Main Menu"
	menu_btn.custom_minimum_size = Vector2(160, 46)
	UIThemeHelper.apply_button_theme(menu_btn, false)
	menu_btn.pressed.connect(func(): main_menu_pressed.emit())
	btn_row.add_child(menu_btn)
