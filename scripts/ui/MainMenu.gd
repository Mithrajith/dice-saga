class_name MainMenu
extends Control
## Main Menu screen for AshtaArena: player count selection, Human/AI slot setup, settings, rules, and play/exit.

signal play_requested(configs: Array[PlayerConfig])
signal settings_requested()
signal rules_requested()
signal exit_requested()

var board_def: BoardDefinition
var _selected_player_count: int = 2
var _seat_rows: Array[Dictionary] = []
var _count_buttons: Dictionary = {}


func initialize(p_board_def: BoardDefinition) -> void:
	board_def = p_board_def
	_build_ui()
	_set_player_count(2)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = UIThemeHelper.BG_DEEP
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(780, 580)
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.BG_PANEL, UIThemeHelper.GOLD, 3, 18))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	# Title Banner
	var title := Label.new()
	title.text = "ASHTAARENA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", UIThemeHelper.GOLD_BRIGHT)
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Modern 7×7 Tactical Board Game Inspired by Ashta Chamma"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", UIThemeHelper.TEXT_MUTED)
	vbox.add_child(subtitle)

	# Player Count Selector Row
	var count_panel := PanelContainer.new()
	count_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.BG_CARD, UIThemeHelper.BORDER_DARK, 1, 12))
	vbox.add_child(count_panel)

	var count_hbox := HBoxContainer.new()
	count_hbox.add_theme_constant_override("separation", 12)
	count_panel.add_child(count_hbox)

	var count_lbl := Label.new()
	count_lbl.text = "Players:"
	count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_lbl.add_theme_font_size_override("font_size", 16)
	count_lbl.add_theme_color_override("font_color", UIThemeHelper.TEXT_LIGHT)
	count_hbox.add_child(count_lbl)

	for n in [2, 3, 4]:
		var btn := Button.new()
		btn.text = "%d Players" % n
		btn.custom_minimum_size = Vector2(125, 40)
		btn.pressed.connect(func(): _set_player_count(n))
		count_hbox.add_child(btn)
		_count_buttons[n] = btn

	# Player Slot Configuration Rows
	var slots_box := VBoxContainer.new()
	slots_box.add_theme_constant_override("separation", 8)
	vbox.add_child(slots_box)

	_seat_rows.clear()
	for i in range(4):
		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.BG_CARD, UIThemeHelper.BORDER_DARK, 1, 10))
		slots_box.add_child(row_panel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row_panel.add_child(row)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(22, 22)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(swatch)

		var name_edit := LineEdit.new()
		name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_edit.custom_minimum_size = Vector2(180, 36)
		name_edit.max_length = 18
		row.add_child(name_edit)

		var control_opt := OptionButton.new()
		control_opt.add_item("Human (Local)", 0)
		control_opt.add_item("AI — Easy", 1)
		control_opt.add_item("AI — Medium", 2)
		control_opt.add_item("AI — Hard", 3)
		control_opt.custom_minimum_size = Vector2(170, 36)
		row.add_child(control_opt)

		var seat_tag := Label.new()
		seat_tag.custom_minimum_size = Vector2(110, 0)
		seat_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		seat_tag.add_theme_font_size_override("font_size", 13)
		seat_tag.add_theme_color_override("font_color", UIThemeHelper.TEXT_MUTED)
		row.add_child(seat_tag)

		_seat_rows.append({
			"panel": row_panel,
			"swatch": swatch,
			"name_edit": name_edit,
			"control_opt": control_opt,
			"seat_tag": seat_tag,
			"seat_index": i,
		})

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	# Primary Action Buttons
	var play_btn := Button.new()
	play_btn.text = "PLAY MATCH"
	play_btn.custom_minimum_size = Vector2(0, 52)
	play_btn.add_theme_font_size_override("font_size", 20)
	UIThemeHelper.apply_button_theme(play_btn, true)
	play_btn.pressed.connect(_on_play_pressed)
	vbox.add_child(play_btn)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 12)
	vbox.add_child(sub_row)

	var rules_btn := Button.new()
	rules_btn.text = "Rules & Instructions"
	rules_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rules_btn.custom_minimum_size = Vector2(0, 42)
	UIThemeHelper.apply_button_theme(rules_btn, false)
	rules_btn.pressed.connect(func(): rules_requested.emit())
	sub_row.add_child(rules_btn)

	var settings_btn := Button.new()
	settings_btn.text = "Game Settings"
	settings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_btn.custom_minimum_size = Vector2(0, 42)
	UIThemeHelper.apply_button_theme(settings_btn, false)
	settings_btn.pressed.connect(func(): settings_requested.emit())
	sub_row.add_child(settings_btn)

	if not OS.has_feature("web"):
		var exit_btn := Button.new()
		exit_btn.text = "Exit"
		exit_btn.custom_minimum_size = Vector2(120, 42)
		UIThemeHelper.apply_button_theme(exit_btn, false)
		exit_btn.pressed.connect(func(): exit_requested.emit())
		sub_row.add_child(exit_btn)


func _set_player_count(count: int) -> void:
	_selected_player_count = clampi(count, 2, 4)
	for n in _count_buttons.keys():
		var btn: Button = _count_buttons[n]
		UIThemeHelper.apply_button_theme(btn, n == _selected_player_count)

	var seats := BoardDefinition.get_active_seats_for_player_count(_selected_player_count)
	var seat_labels := {
		0: "Bottom (6,3)",
		1: "Left (3,0)",
		2: "Top (0,3)",
		3: "Right (3,6)",
	}
	for i in range(4):
		var row: Dictionary = _seat_rows[i]
		var panel: PanelContainer = row["panel"]
		if i < seats.size():
			var seat := seats[i]
			row["seat_index"] = seat
			panel.visible = true
			var swatch: ColorRect = row["swatch"]
			swatch.color = board_def.seat_colors.get(seat, Color.WHITE)
			var name_edit: LineEdit = row["name_edit"]
			name_edit.text = str(board_def.seat_names.get(seat, "Player %d" % (i + 1)))
			var seat_tag: Label = row["seat_tag"]
			seat_tag.text = str(seat_labels.get(seat, ""))
		else:
			panel.visible = false


func _on_play_pressed() -> void:
	var seats := BoardDefinition.get_active_seats_for_player_count(_selected_player_count)
	var configs: Array[PlayerConfig] = []
	for i in range(seats.size()):
		var row: Dictionary = _seat_rows[i]
		var seat := seats[i]
		var cfg := PlayerConfig.new()
		cfg.player_id = i
		cfg.seat_index = seat
		var raw_name: String = (row["name_edit"] as LineEdit).text.strip_edges()
		cfg.display_name = raw_name if not raw_name.is_empty() else str(board_def.seat_names.get(seat, "Player %d" % (i + 1)))
		cfg.color = board_def.seat_colors.get(seat, Color.WHITE)
		cfg.accent_color = board_def.seat_accent_colors.get(seat, Color.WHITE)

		var opt := (row["control_opt"] as OptionButton).selected
		match opt:
			0:
				cfg.control_type = PlayerConfig.ControlType.HUMAN_LOCAL
			1:
				cfg.control_type = PlayerConfig.ControlType.AI
				cfg.ai_difficulty = PlayerConfig.AIDifficulty.EASY
			2:
				cfg.control_type = PlayerConfig.ControlType.AI
				cfg.ai_difficulty = PlayerConfig.AIDifficulty.MEDIUM
			3:
				cfg.control_type = PlayerConfig.ControlType.AI
				cfg.ai_difficulty = PlayerConfig.AIDifficulty.HARD
		configs.append(cfg)

	play_requested.emit(configs)
