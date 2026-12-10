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

[b][color=#F2CB72]4. Kill Gate, Pairing ("Jodi") & Victory[/color][/b]
• [b]6 Coins Per Player & Entry:[/b] Each player has [b]6 coins[/b]. On an individual [b]1[/b] or [b]6[/b], the player decides whether to [b]get (enter)[/b] a new coin onto the board OR [b]move[/b] an active coin 1 or 6 steps!
• [b]Kill to Enter Inner 5×5:[/b] Your coins must stay on the outer perimeter until your team captures at least [b]1 enemy coin[/b]. Without a kill, coins wait outside the dark-green inner ring!
• [b]No-Kill Outer Lineup Win:[/b] If you cannot kill any enemy and line up all 6 of your coins [b]back-to-back in order[/b] right outside the inner dark-green gate, you win immediately!
• [b]Same-Color Boxes & Pairing:[/b] Outside the 4 dark-green inner X boxes (1,1), (1,5), (5,1), (5,5), two same-color coins [b]cannot[/b] share a box. Landing two same-color coins inside one of those 4 dark-green X boxes [b]pairs[/b] them together!
• [b]Moving & Separating Pairs:[/b] A paired duo moves together by [b]half[/b] of an even roll ([b]2→1, 4→2, 6→3, 8→4, 10→5, 12→6[/b] steps, using one even die or both dice combined). Paired coins can separate [b]only[/b] when standing on an [b]X[/b] safe square!
• Exact roll is required to land in central [b]HOME (3,3)[/b]. First player to bring all 6 coins HOME wins!"""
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
