class_name PlayerPanel
extends PanelContainer
## Displays one of the four board seat panels: identity, turn highlight, 4 token status pips, and stats.

var seat_index: int = 0
var _player: PlayerData = null
var _is_active_turn: bool = false

var _swatch: ColorRect
var _name_label: Label
var _role_badge: Label
var _turn_label: Label
var _stats_label: Label
var _token_pips: Array[ColorRect] = []
var _seat_color: Color = Color("#C83E37")


func _ready() -> void:
	_build_ui()
	set_empty_seat(seat_index, "Seat %d" % (seat_index + 1), _seat_color)


func _build_ui() -> void:
	custom_minimum_size = Vector2(220, 108)
	add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style())

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	# Header row: color swatch + name + role badge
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

	# Middle row: 4 token status pips (Hollow = Base, Bright = Active, Gold = Home)
	var pip_row := HBoxContainer.new()
	pip_row.add_theme_constant_override("separation", 6)
	root.add_child(pip_row)

	var tokens_lbl := Label.new()
	tokens_lbl.text = "Tokens:"
	tokens_lbl.add_theme_font_size_override("font_size", 12)
	tokens_lbl.add_theme_color_override("font_color", UIThemeHelper.TEXT_MUTED)
	pip_row.add_child(tokens_lbl)

	_token_pips.clear()
	for i in range(4):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(18, 12)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip_row.add_child(pip)
		_token_pips.append(pip)

	_turn_label = Label.new()
	_turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_turn_label.add_theme_font_size_override("font_size", 12)
	_turn_label.add_theme_color_override("font_color", UIThemeHelper.GOLD_BRIGHT)
	pip_row.add_child(_turn_label)

	# Footer row: stats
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
	_stats_label.text = "Not in match"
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

	_turn_label.text = "ACTIVE TURN" if active else ""
	_stats_label.text = "Home: %d/4   Captures: %d" % [
		_player.get_home_token_count(),
		_player.captures_made
	]

	for i in range(mini(_token_pips.size(), _player.tokens.size())):
		var t := _player.tokens[i]
		if t.is_home():
			_token_pips[i].color = UIThemeHelper.GOLD_BRIGHT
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
