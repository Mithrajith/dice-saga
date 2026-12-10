class_name SettingsDialog
extends Control
## Modal dialog to configure GameRulesConfig options and audio mute state.

signal settings_saved(rules: GameRulesConfig, muted: bool)
signal closed()

var _rules: GameRulesConfig = GameRulesConfig.new()
var _muted: bool = false

var _entry_option: OptionButton
var _capture_bonus_cb: CheckBox
var _doubles_bonus_cb: CheckBox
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
	card.custom_minimum_size = Vector2(520, 380)
	card.add_theme_stylebox_override(
		"panel",
		UIThemeHelper.make_panel_style(UIThemeHelper.BG_PANEL, UIThemeHelper.GOLD, 3, 16)
	)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "GAME SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UIThemeHelper.GOLD_BRIGHT)
	vbox.add_child(title)

	# Entry total rule selector
	var entry_row := HBoxContainer.new()
	entry_row.add_theme_constant_override("separation", 12)
	vbox.add_child(entry_row)

	var entry_lbl := Label.new()
	entry_lbl.text = "Token Entry Dice Totals:"
	entry_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry_lbl.add_theme_color_override("font_color", UIThemeHelper.TEXT_LIGHT)
	entry_row.add_child(entry_lbl)

	_entry_option = OptionButton.new()
	_entry_option.add_item("Classic (4 or 8)", 0)
	_entry_option.add_item("Fast (4, 8, or 12)", 1)
	_entry_option.add_item("Open (2, 4, 6, 8, 10, 12)", 2)
	_entry_option.custom_minimum_size = Vector2(210, 36)
	entry_row.add_child(_entry_option)

	_capture_bonus_cb = _make_checkbox("Grant Bonus Roll on Capture")
	vbox.add_child(_capture_bonus_cb)

	_doubles_bonus_cb = _make_checkbox("Grant Bonus Roll on Doubles (House Rule)")
	vbox.add_child(_doubles_bonus_cb)

	_exact_home_cb = _make_checkbox("Require Exact Roll for Central Home")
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
	if _rules.entry_totals == [4, 8]:
		_entry_option.selected = 0
	elif _rules.entry_totals == [4, 8, 12]:
		_entry_option.selected = 1
	else:
		_entry_option.selected = 2

	_capture_bonus_cb.button_pressed = _rules.capture_grants_bonus_roll
	_doubles_bonus_cb.button_pressed = _rules.doubles_grant_bonus_roll
	_exact_home_cb.button_pressed = _rules.require_exact_home_roll
	_mute_cb.button_pressed = _muted


func _on_save() -> void:
	match _entry_option.selected:
		0:
			_rules.entry_totals = [4, 8]
		1:
			_rules.entry_totals = [4, 8, 12]
		_:
			_rules.entry_totals = [2, 4, 6, 8, 10, 12]
	_rules.capture_grants_bonus_roll = _capture_bonus_cb.button_pressed
	_rules.doubles_grant_bonus_roll = _doubles_bonus_cb.button_pressed
	_rules.require_exact_home_roll = _exact_home_cb.button_pressed
	_muted = _mute_cb.button_pressed
	visible = false
	settings_saved.emit(_rules.duplicate_config(), _muted)
