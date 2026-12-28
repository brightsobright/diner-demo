extends Node
## Live Landscape Title Screen controller for BETWEEN BITES (2.5D Illustrated Hearth).
## Frames the warm-lit live kitchen hearth across the full screen with floating
## BETWEEN BITES logo and SOLO, CO-OP LAN, and CREDITS buttons tucked cleanly on the left.

const SEMIBOLD_FONT_PATH: String = "res://assets/fonts/fredoka_semibold.ttf"

@onready var diner_room: Node2D = $DinerRoom
@onready var title_overlay: Control = $UILayer/UI/TitleOverlay
@onready var logo_box: VBoxContainer = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/LogoBox
@onready var eyebrow_pill: PanelContainer = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/LogoBox/EyebrowPill
@onready var eyebrow_label: Label = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/LogoBox/EyebrowPill/EyebrowLabel
@onready var title_line_1: Label = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/LogoBox/TitleLine1
@onready var title_line_2: Label = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/LogoBox/TitleLine2
@onready var solo_button: Button = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/ButtonStack/SoloButton
@onready var coop_button: Button = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/ButtonStack/CoopButton
@onready var credits_button: Button = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/ButtonStack/CreditsButton
@onready var version_badge: Label = $UILayer/UI/TitleOverlay/VersionBadge

@onready var toast_banner: PanelContainer = $UILayer/UI/ToastBanner
@onready var toast_label: Label = $UILayer/UI/ToastBanner/ToastLabel
@onready var coop_modal: Control = $UILayer/UI/CoopModal
@onready var credits_modal: Control = $UILayer/UI/CreditsModal

var _audio: AudioManager
var _float_time: float = 0.0
var _toast_tween: Tween


func _ready() -> void:
	if diner_room != null and diner_room.has_method("set_gameplay_mode"):
		diner_room.set_gameplay_mode(false)

	_audio = AudioManager.new()
	_audio.name = "TitleAudio"
	add_child(_audio)
	_audio.start_ambience(-17.0)

	_apply_styles()

	solo_button.pressed.connect(_on_solo_pressed)
	coop_button.pressed.connect(_on_coop_pressed)
	credits_button.pressed.connect(_on_credits_pressed)
	credits_modal.closed.connect(_on_modal_closed)
	coop_modal.closed.connect(_on_modal_closed)
	if coop_modal.has_signal("sfx_requested"):
		coop_modal.sfx_requested.connect(func(key: String) -> void: _audio.play_sfx(key))

	var pending_notice: String = Net.consume_notice()
	if not pending_notice.is_empty():
		show_toast(pending_notice)


func _process(delta: float) -> void:
	if title_overlay.visible:
		_float_time += delta
		logo_box.pivot_offset = logo_box.size * 0.5
		var pulse: float = 1.0 + sin(_float_time * 1.6) * 0.014
		logo_box.scale = Vector2(pulse, pulse)
		logo_box.rotation = sin(_float_time * 1.1) * 0.010


func _apply_styles() -> void:
	var semibold: Font = load(SEMIBOLD_FONT_PATH) as Font

	# Eyebrow pill: warm espresso ink with glowing amber-gold accent border
	var pill_box: StyleBoxFlat = StyleBoxFlat.new()
	pill_box.bg_color = Color(0.14, 0.08, 0.07, 0.92)
	pill_box.border_color = Color("FFD166")
	pill_box.set_border_width_all(2)
	pill_box.set_corner_radius_all(12)
	pill_box.content_margin_left = 14.0
	pill_box.content_margin_top = 6.0
	pill_box.content_margin_right = 14.0
	pill_box.content_margin_bottom = 6.0
	eyebrow_pill.add_theme_stylebox_override("panel", pill_box)

	if semibold != null:
		eyebrow_label.add_theme_font_override("font", semibold)
		version_badge.add_theme_font_override("font", semibold)
		toast_label.add_theme_font_override("font", semibold)
	eyebrow_label.add_theme_font_size_override("font_size", 14)
	eyebrow_label.add_theme_color_override("font_color", Color("FFE26A"))

	# Floating two-line display logo
	UIStyle.style_title_label(title_line_1, 66)
	title_line_1.add_theme_color_override("font_color", UIStyle.TEXT_LIGHT)
	title_line_1.add_theme_constant_override("outline_size", 12)
	title_line_1.add_theme_constant_override("shadow_offset_y", 6)

	UIStyle.style_title_label(title_line_2, 82)
	title_line_2.add_theme_color_override("font_color", Color("FFE2A8"))
	title_line_2.add_theme_constant_override("outline_size", 14)
	title_line_2.add_theme_constant_override("shadow_offset_y", 7)

	# Chunky thumb-friendly mobile pill buttons (>= 64px tall)
	UIStyle.style_pill_button(solo_button, UIStyle.AMBER)
	solo_button.add_theme_font_size_override("font_size", 32)
	UIStyle.bind_button_bounce(solo_button)

	UIStyle.style_pill_button(coop_button, UIStyle.TEAL)
	coop_button.add_theme_font_size_override("font_size", 28)
	UIStyle.bind_button_bounce(coop_button)

	UIStyle.style_pill_button(credits_button, Color("7B5568"))
	credits_button.add_theme_font_size_override("font_size", 24)
	UIStyle.bind_button_bounce(credits_button)

	# Corner version badge
	version_badge.add_theme_font_size_override("font_size", 15)
	version_badge.add_theme_color_override("font_color", Color(UIStyle.TEXT_LIGHT.r, UIStyle.TEXT_LIGHT.g, UIStyle.TEXT_LIGHT.b, 0.88))
	version_badge.add_theme_color_override("font_outline_color", UIStyle.INK)
	version_badge.add_theme_constant_override("outline_size", 4)

	# Styled disconnect/error toast banner
	var toast_box: StyleBoxFlat = StyleBoxFlat.new()
	toast_box.bg_color = Color("2A1E2E")
	toast_box.border_color = UIStyle.CHERRY
	toast_box.set_border_width_all(3)
	toast_box.border_width_bottom = 6
	toast_box.set_corner_radius_all(14)
	toast_box.content_margin_left = 20.0
	toast_box.content_margin_top = 12.0
	toast_box.content_margin_right = 20.0
	toast_box.content_margin_bottom = 12.0
	toast_banner.add_theme_stylebox_override("panel", toast_box)
	toast_label.add_theme_font_size_override("font_size", 17)
	toast_label.add_theme_color_override("font_color", UIStyle.TEXT_LIGHT)


func show_toast(message: String, duration: float = 5.2) -> void:
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	toast_label.text = message
	toast_banner.visible = true
	toast_banner.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(toast_banner, "modulate:a", 1.0, 0.2)
	_toast_tween.tween_interval(duration)
	_toast_tween.tween_property(toast_banner, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(func() -> void: toast_banner.visible = false)


func _on_solo_pressed() -> void:
	_audio.play_sfx("ui_confirm")
	solo_button.disabled = true
	coop_button.disabled = true
	credits_button.disabled = true
	Net.start_solo()


func _on_coop_pressed() -> void:
	_audio.play_sfx("ui_click")
	if coop_modal.has_method("open_modal"):
		coop_modal.open_modal()


func _on_credits_pressed() -> void:
	_audio.play_sfx("ui_click")
	if credits_modal.has_method("open_modal"):
		credits_modal.open_modal()


func _on_modal_closed() -> void:
	_audio.play_sfx("ui_back")
