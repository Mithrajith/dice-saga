class_name RulesDialog
extends Control
## Modal overlay explaining authoritative 7x7 Ashta Chamma routes, safe squares, and independent two-dice rules.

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
	card.custom_minimum_size = Vector2(700, 510)
	card.add_theme_stylebox_override(
		"panel",
		UIThemeHelper.make_panel_style(UIThemeHelper.BG_PANEL, UIThemeHelper.GOLD, 3, 16)
	)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "ASHTAARENA — TRADITIONAL 7×7 RULES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 23)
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
	body.text = """[b][color=#F2CB72]1. Board & Safe Squares (X)[/color][/b]
• 7×7 traditional grid with 4 starting squares at the middle of each side: Bottom (6,3), Left (3,0), Top (0,3), and Right (3,6).
• Nine safe squares marked with [b]X[/b] at: (0,3), (1,1), (1,5), (3,0), (3,3), (3,6), (5,1), (5,5), and (6,3).
• Coins occupying any safe square cannot be captured.

[b][color=#F2CB72]2. Traditional Spiral Movement Route[/color][/b]
• Coins enter at their side's middle edge and travel [b]counter-clockwise[/b] around the outer 24 cells.
• At the corner before completing the outer loop, each player steps [b]diagonally[/b] into the 5×5 inner ring and reverses direction to move [b]clockwise[/b].
• After circling the 5×5 and 3×3 inner rings clockwise, enter the central [b]HOME (3,3)[/b] square.

[b][color=#F2CB72]3. Independent Two-Dice Movement[/color][/b]
• Roll two 6-sided dice. [b]Dice values are NOT added together.[/b]
• Each die provides an independent movement action (e.g. rolling 3 and 5 gives one 3-step move and one 5-step move).
• Select an eligible coin for each die separately; click either unused die to choose which to play first.
• Rolling doubles does NOT automatically award extra turns.

[b][color=#F2CB72]4. Captures, Entry & Victory[/color][/b]
• Landing on an opponent's coin on a non-safe square captures it back to its START base and awards [b]one bonus roll[/b].
• Coin entry conditions are configurable in [b]Settings[/b] (default: Die 1 or 6, pending final rule confirmation).
• Exact die value is required to land in central [b]HOME (3,3)[/b]. First player to bring all 4 coins HOME wins!"""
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
