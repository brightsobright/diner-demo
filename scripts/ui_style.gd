class_name UIStyle
extends RefCounted
## Shared palette constants and tactile UI styling helpers for BETWEEN BITES.

const INK: Color = Color("2A1E1C")
const PARCHMENT: Color = Color("F5E8D3")
const AMBER: Color = Color("E07A3F")
const TEAL: Color = Color("26A69A")
const CHERRY: Color = Color("FF4D5E")
const LIME: Color = Color("B8E62E")
const TEXT_DARK: Color = Color("4A3531")
const TEXT_LIGHT: Color = Color("FFF7EB")

const MIN_BUTTON_HEIGHT: float = 64.0
const DISPLAY_FONT_PATH: String = "res://assets/fonts/lilitaone_regular.ttf"
const BODY_FONT_PATH: String = "res://assets/fonts/fredoka_regular.ttf"


static func _make_box(bg: Color, border_bottom: int, margin_top: float, margin_bottom: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = INK
	box.border_width_left = 3
	box.border_width_top = 3
	box.border_width_right = 3
	box.border_width_bottom = border_bottom
	box.corner_radius_top_left = 14
	box.corner_radius_top_right = 14
	box.corner_radius_bottom_right = 14
	box.corner_radius_bottom_left = 14
	box.content_margin_left = 24.0
	box.content_margin_top = margin_top
	box.content_margin_right = 24.0
	box.content_margin_bottom = margin_bottom
	return box


static func bind_button_bounce(btn: BaseButton) -> void:
	var update_pivot := func() -> void:
		btn.pivot_offset = btn.size * 0.5
	update_pivot.call()
	btn.resized.connect(update_pivot)

	btn.button_down.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(btn, "scale", Vector2(0.94, 0.90), 0.06)
	)
	btn.button_up.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_property(btn, "scale", Vector2(1.06, 1.06), 0.09)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.12)
	)
	btn.mouse_entered.connect(func() -> void:
		if btn.disabled:
			return
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_property(btn, "scale", Vector2(1.04, 1.04), 0.1)
	)
	btn.mouse_exited.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.1)
	)


static func style_title_label(label: Label, font_size: int = 56) -> void:
	var font := load(DISPLAY_FONT_PATH) as Font
	if font != null:
		label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT_LIGHT)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 10)
	label.add_theme_color_override("font_shadow_color", INK)
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 5)


static func style_pill_button(btn: Button, bg: Color) -> void:
	var font := load(DISPLAY_FONT_PATH) as Font
	if font != null:
		btn.add_theme_font_override("font", font)
	btn.custom_minimum_size.y = maxf(btn.custom_minimum_size.y, MIN_BUTTON_HEIGHT)
	btn.add_theme_font_size_override("font_size", 28)
	btn.add_theme_color_override("font_color", TEXT_LIGHT)
	btn.add_theme_color_override("font_hover_color", TEXT_LIGHT)
	btn.add_theme_color_override("font_pressed_color", TEXT_LIGHT)
	btn.add_theme_color_override("font_focus_color", TEXT_LIGHT)
	btn.add_theme_color_override("font_outline_color", INK)
	btn.add_theme_constant_override("outline_size", 5)

	var normal := _make_box(bg, 8, 12.0, 12.0)
	var hover := _make_box(bg.lightened(0.12), 8, 12.0, 12.0)
	var pressed := _make_box(bg.darkened(0.18), 3, 16.0, 8.0)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
