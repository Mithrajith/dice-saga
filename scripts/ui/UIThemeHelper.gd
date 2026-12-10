class_name UIThemeHelper
extends RefCounted
## Shared visual theme helpers (StyleBoxFlat builders and palette) for AshtaArena.

const BG_DEEP := Color("#1B120D")
const BG_PANEL := Color("#2B1D15")
const BG_CARD := Color("#36251B")
const PARCHMENT := Color("#F7EED9")
const GOLD := Color("#D4A544")
const GOLD_BRIGHT := Color("#F2CB72")
const TEXT_LIGHT := Color("#FBF4E4")
const TEXT_MUTED := Color("#C9B89B")
const TEXT_DARK := Color("#2A1B12")
const BORDER_DARK := Color("#4D3526")


static func make_panel_style(
		bg: Color = BG_PANEL,
		border: Color = BORDER_DARK,
		border_width: int = 2,
		radius: int = 12
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func make_button_style(
		bg: Color,
		border: Color = GOLD,
		radius: int = 10
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func apply_button_theme(
		btn: Button,
		primary: bool = false,
		custom_bg: Color = Color.TRANSPARENT
) -> void:
	var base_bg := custom_bg if custom_bg != Color.TRANSPARENT else (Color("#B87E24") if primary else BG_CARD)
	var hover_bg := base_bg.lightened(0.14)
	var press_bg := base_bg.darkened(0.14)
	var disabled_bg := Color("#261B15")

	btn.add_theme_stylebox_override("normal", make_button_style(base_bg, GOLD if primary else BORDER_DARK))
	btn.add_theme_stylebox_override("hover", make_button_style(hover_bg, GOLD_BRIGHT))
	btn.add_theme_stylebox_override("pressed", make_button_style(press_bg, GOLD_BRIGHT))
	btn.add_theme_stylebox_override("disabled", make_button_style(disabled_bg, Color("#3B2B22")))
	btn.add_theme_stylebox_override("focus", make_button_style(hover_bg, GOLD_BRIGHT))

	btn.add_theme_color_override("font_color", TEXT_LIGHT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", TEXT_LIGHT)
	btn.add_theme_color_override("font_disabled_color", Color("#7C6C5A"))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
