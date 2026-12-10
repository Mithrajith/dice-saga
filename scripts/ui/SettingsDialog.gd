class_name SettingsDialog
extends Control
## Modal dialog to configure GameRulesConfig options (entry rules, independent dice turn rules) and audio mute state.

signal settings_saved(rules: GameRulesConfig, muted: bool)
signal closed()

var _rules: GameRulesConfig = GameRulesConfig.new()
var _muted: bool = false

var _entry_option: OptionButton
var _outer_lineup_win_cb: CheckBox
var _skip_unusable_cb: CheckBox
var _choose_order_cb: CheckBox
var _capture_bonus_cb: CheckBox
var _exact_home_cb: CheckBox
var _mute_cb: CheckBox


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func open_with(rules: GameRulesConfig, muted: bool) -> void:
	_rules = rules.duplicate_config()
	_muted = muted
	_sync_controls_from_data()
	visible = true


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.05, 0.03, 0.02, 0.78)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 420)
	card.add_theme_stylebox_override(
		"panel",
		UIThemeHelper.make_panel_style(UIThemeHelper.BG_PANEL, UIThemeHelper.GOLD, 3, 16)
	)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "GAME SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UIThemeHelper.GOLD_BRIGHT)
	vbox.add_child(title)

	var entry_row := HBoxContainer.new()
	entry_row.add_theme_constant_override("separation", 12)
	vbox.add_child(entry_row)

	var entry_lbl := Label.new()
	entry_lbl.text = "Coin Entry Rule (Configurable):"
	entry_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry_lbl.add_theme_color_override("font_color", UIThemeHelper.TEXT_LIGHT)
	entry_row.add_child(entry_lbl)

	_entry_option = OptionButton.new()
	_entry_option.add_item("Die 1 or 6 (Standard)", 0)
	_entry_option.add_item("Die 6 Only", 1)
	_entry_option.add_item("Die 4 Only", 2)
	_entry_option.add_item("Die 1 Only", 3)
	_entry_option.add_item("Free Entry (Any Die 1-6)", 4)
	_entry_option.custom_minimum_size = Vector2(250, 36)
	entry_row.add_child(_entry_option)

	_outer_lineup_win_cb = _make_checkbox("Win if All Coins Stand Back-to-Back Outside Gate (No Kill)")
	vbox.add_child(_outer_lineup_win_cb)

	_skip_unusable_cb = _make_checkbox("If One Die Has No Legal Move, Play Remaining Die")
	vbox.add_child(_skip_unusable_cb)

	_choose_order_cb = _make_checkbox("Allow Choosing Which Die to Play First")
	vbox.add_child(_choose_order_cb)

	_capture_bonus_cb = _make_checkbox("Grant Bonus Roll on Opponent Capture")
	vbox.add_child(_capture_bonus_cb)

	_exact_home_cb = _make_checkbox("Require Exact Die Value to Enter HOME (3,3)")
	vbox.add_child(_exact_home_cb)

	_mute_cb = _make_checkbox("Mute Sound Effects")
	vbox.add_child(_mute_cb)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(130, 40)
	UIThemeHelper.apply_button_theme(cancel_btn, false)
	cancel_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	btn_row.add_child(cancel_btn)

	var save_btn := Button.new()
	save_btn.text = "Apply Settings"
	save_btn.custom_minimum_size = Vector2(160, 40)
	UIThemeHelper.apply_button_theme(save_btn, true)
	save_btn.pressed.connect(_on_save)
	btn_row.add_child(save_btn)


func _make_checkbox(text_label: String) -> CheckBox:
	var cb := CheckBox.new()
	cb.text = text_label
	cb.add_theme_color_override("font_color", UIThemeHelper.TEXT_LIGHT)
	cb.add_theme_color_override("font_hover_color", UIThemeHelper.GOLD_BRIGHT)
	return cb


func _sync_controls_from_data() -> void:
	if _rules.entry_rule_mode == GameRulesConfig.EntryRuleMode.FREE_ENTRY:
		_entry_option.selected = 4
	elif _rules.entry_die_values == [6]:
		_entry_option.selected = 1
	elif _rules.entry_die_values == [4]:
		_entry_option.selected = 2
	elif _rules.entry_die_values == [1]:
		_entry_option.selected = 3
	else:
		_entry_option.selected = 0

	_outer_lineup_win_cb.button_pressed = _rules.allow_outer_lineup_win
	_skip_unusable_cb.button_pressed = _rules.skip_unusable_die_and_continue
	_choose_order_cb.button_pressed = _rules.allow_choosing_die_order
	_capture_bonus_cb.button_pressed = _rules.capture_grants_bonus_roll
	_exact_home_cb.button_pressed = _rules.require_exact_home_roll
	_mute_cb.button_pressed = _muted


func _on_save() -> void:
	match _entry_option.selected:
		0:
			_rules.entry_rule_mode = GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES
			_rules.entry_die_values = [1, 6]
		1:
			_rules.entry_rule_mode = GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES
			_rules.entry_die_values = [6]
		2:
			_rules.entry_rule_mode = GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES
			_rules.entry_die_values = [4]
		3:
			_rules.entry_rule_mode = GameRulesConfig.EntryRuleMode.SPECIFIC_VALUES
			_rules.entry_die_values = [1]
		_:
			_rules.entry_rule_mode = GameRulesConfig.EntryRuleMode.FREE_ENTRY
			_rules.entry_die_values = [1, 2, 3, 4, 5, 6]

	_rules.allow_outer_lineup_win = _outer_lineup_win_cb.button_pressed
	_rules.skip_unusable_die_and_continue = _skip_unusable_cb.button_pressed
	_rules.allow_choosing_die_order = _choose_order_cb.button_pressed
	_rules.capture_grants_bonus_roll = _capture_bonus_cb.button_pressed
	_rules.require_exact_home_roll = _exact_home_cb.button_pressed
	_muted = _mute_cb.button_pressed
	visible = false
	settings_saved.emit(_rules.duplicate_config(), _muted)
