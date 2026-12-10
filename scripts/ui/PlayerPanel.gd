class_name PlayerPanel
extends PanelContainer
## Displays one of the four board seat panels: identity, inner-ring kill unlock status,
## 4 coin status pips, and match stats using Kenney icons.

var seat_index: int = 0
var _player: PlayerData = null
var _is_active_turn: bool = false

var _swatch: ColorRect
var _name_label: Label
var _role_badge: Label
var _turn_label: Label
var _gate_icon: TextureRect
var _gate_label: Label
var _stats_label: Label
var _token_pips: Array[ColorRect] = []
var _seat_color: Color = Color("#C83E37")


func _ready() -> void:
	_build_ui()
	set_empty_seat(seat_index, "Seat %d" % (seat_index + 1), _seat_color)


func _build_ui() -> void:
	custom_minimum_size = Vector2(220, 118)
	add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style())

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 5)
	add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)

	_swatch = ColorRect.new()
	_swatch.custom_minimum_size = Vector2(16, 16)
	_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_swatch)

	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.add_theme_font_size_override("font_size", 15)
	_name_label.add_theme_color_override("font_color", UIThemeHelper.TEXT_LIGHT)
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(_name_label)

	_role_badge = Label.new()
	_role_badge.add_theme_font_size_override("font_size", 11)
	_role_badge.add_theme_color_override("font_color", UIThemeHelper.TEXT_MUTED)
	header.add_child(_role_badge)

	var pip_row := HBoxContainer.new()
	pip_row.add_theme_constant_override("separation", 6)
	root.add_child(pip_row)

	var tokens_lbl := Label.new()
	tokens_lbl.text = "Coins:"
	tokens_lbl.add_theme_font_size_override("font_size", 12)
	tokens_lbl.add_theme_color_override("font_color", UIThemeHelper.TEXT_MUTED)
	pip_row.add_child(tokens_lbl)

	_token_pips.clear()
	for i in range(6):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(12, 11)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip_row.add_child(pip)
		_token_pips.append(pip)

	_turn_label = Label.new()
	_turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_turn_label.add_theme_font_size_override("font_size", 11)
	_turn_label.add_theme_color_override("font_color", UIThemeHelper.GOLD_BRIGHT)
	pip_row.add_child(_turn_label)

	var gate_row := HBoxContainer.new()
	gate_row.add_theme_constant_override("separation", 6)
	root.add_child(gate_row)

	_gate_icon = TextureRect.new()
	_gate_icon.custom_minimum_size = Vector2(15, 15)
	_gate_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gate_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gate_row.add_child(_gate_icon)

	_gate_label = Label.new()
	_gate_label.add_theme_font_size_override("font_size", 11)
	_gate_label.add_theme_color_override("font_color", UIThemeHelper.TEXT_MUTED)
	gate_row.add_child(_gate_label)

	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 12)
	_stats_label.add_theme_color_override("font_color", UIThemeHelper.TEXT_MUTED)
	root.add_child(_stats_label)


func set_empty_seat(p_seat: int, seat_name: String, seat_col: Color) -> void:
	seat_index = p_seat
	_player = null
	_is_active_turn = false
	_seat_color = seat_col
	if _swatch == null:
		return
	_swatch.color = seat_col.darkened(0.45)
	_name_label.text = seat_name
	_role_badge.text = "OPEN"
	_turn_label.text = ""
	_gate_icon.texture = AssetLibrary.get_lock_icon()
	_gate_icon.modulate = UIThemeHelper.TEXT_MUTED
	_gate_label.text = "Not in match"
	_stats_label.text = ""
	for pip in _token_pips:
		pip.color = Color("#3A2A20")
	add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(Color("#221711"), Color("#3B291E"), 1))
	modulate = Color(1, 1, 1, 0.55)


func bind_player(player: PlayerData) -> void:
	_player = player
	seat_index = player.seat_index
	_seat_color = player.color
	modulate = Color.WHITE
	update_display(_is_active_turn)


func set_active_turn(active: bool) -> void:
	_is_active_turn = active
	update_display(active)


func update_display(active: bool = _is_active_turn) -> void:
	_is_active_turn = active
	if _player == null or _swatch == null:
		return

	_swatch.color = _player.color
	_name_label.text = _player.display_name
	if _player.is_ai():
		var diff_str := "Easy"
		match _player.ai_difficulty:
			PlayerConfig.AIDifficulty.MEDIUM:
				diff_str = "Med"
			PlayerConfig.AIDifficulty.HARD:
				diff_str = "Hard"
		_role_badge.text = "AI (%s)" % diff_str
	else:
		_role_badge.text = "HUMAN"

	_turn_label.text = "ACTIVE" if active else ""

	if _player.inner_ring_unlocked:
		_gate_icon.texture = AssetLibrary.get_sword_icon()
		_gate_icon.modulate = UIThemeHelper.GOLD_BRIGHT
		_gate_label.text = "Inner 5×5: UNLOCKED"
		_gate_label.add_theme_color_override("font_color", UIThemeHelper.GOLD_BRIGHT)
	else:
		_gate_icon.texture = AssetLibrary.get_lock_icon()
		_gate_icon.modulate = UIThemeHelper.TEXT_MUTED
		_gate_label.text = "Inner 5×5: Kill 1 to enter"
		_gate_label.add_theme_color_override("font_color", UIThemeHelper.TEXT_MUTED)

	_stats_label.text = "Home: %d/%d   Kills: %d" % [
		_player.get_home_token_count(),
		_player.tokens.size(),
		_player.captures_made
	]

	for i in range(_token_pips.size()):
		if i >= _player.tokens.size():
			_token_pips[i].visible = false
			continue
		_token_pips[i].visible = true
		var t := _player.tokens[i]
		if t.is_home():
			_token_pips[i].color = UIThemeHelper.GOLD_BRIGHT
		elif t.is_paired():
			_token_pips[i].color = _player.color.lightened(0.28)
		elif t.is_active():
			_token_pips[i].color = _player.color
		else:
			_token_pips[i].color = Color("#4B372B")

	if active:
		add_theme_stylebox_override(
			"panel",
			UIThemeHelper.make_panel_style(Color("#3D291E"), UIThemeHelper.GOLD_BRIGHT, 3)
		)
	else:
		add_theme_stylebox_override(
			"panel",
			UIThemeHelper.make_panel_style(UIThemeHelper.BG_PANEL, _player.color.darkened(0.35), 2)
		)
