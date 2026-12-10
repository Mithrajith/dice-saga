class_name RulesDialog
extends Control
## Modal overlay explaining AshtaArena gameplay rules and configurable prototype layout note.

signal closed()


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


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
	card.custom_minimum_size = Vector2(700, 500)
	card.add_theme_stylebox_override(
		"panel",
		UIThemeHelper.make_panel_style(UIThemeHelper.BG_PANEL, UIThemeHelper.GOLD, 3, 16)
	)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "HOW TO PLAY ASHTAARENA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UIThemeHelper.GOLD_BRIGHT)
	vbox.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	var body := RichTextLabel.new()
	body.fit_content = true
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.bbcode_enabled = true
	body.add_theme_color_override("default_color", UIThemeHelper.TEXT_LIGHT)
	body.add_theme_font_size_override("normal_font_size", 15)
	body.text = """[b][color=#F2CB72]1. Setup & Turn Order[/color][/b]
• Supports 2 to 4 players. Each player commands 4 colored tokens starting inside their base.
• Turns proceed clockwise around the 7×7 board.

[b][color=#F2CB72]2. Two-Dice Movement[/color][/b]
• Roll two 6-sided dice. Your movement value is the sum of both dice (2 to 12).
• Rolling doubles does NOT grant an extra roll under default rules.

[b][color=#F2CB72]3. Token Entry[/color][/b]
• A token can enter the board from its base only when the dice total is [b]4[/b] or [b]8[/b] (configurable in Settings).
• Entering places the token on your starting square and consumes the roll.

[b][color=#F2CB72]4. Captures & Safe Zones (X)[/color][/b]
• Landing on an opponent's token on a normal square captures it, returning it to its base and awarding [b]one bonus roll[/b].
• Squares marked with [b]X[/b] are Safe Zones: tokens there cannot be captured, and safe squares do not grant bonus rolls.

[b][color=#F2CB72]5. Home Lane & Victory[/color][/b]
• After circling the outer clockwise track, enter your colored Home Lane toward the central Sanctuary.
• You need the [b]exact[/b] dice total to land in the central Home square.
• The first player to bring all 4 tokens Home wins!

[i][color=#C9B89B]Board Note: AshtaArena uses a data-driven, configurable 7×7 prototype layout inspired by Ashta Chamma rather than an authenticated historical board layout.[/color][/i]"""
	scroll.add_child(body)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(150, 42)
	UIThemeHelper.apply_button_theme(close_btn, true)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	btn_row.add_child(close_btn)
