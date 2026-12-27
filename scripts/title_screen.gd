extends Node
## Live Title Screen controller for BETWEEN BITES.
## Renders the live 2.5D isometric diner room behind floating logo & tactile
## buttons, wires PLAY to pan smoothly into the diner, and opens CreditsModal.

const SFX_CLICK_PATH: String = "res://assets/audio/sfx/cafe_ui_click.wav"
const SFX_CONFIRM_PATH: String = "res://assets/audio/sfx/cafe_ui_confirm.wav"
const SFX_BACK_PATH: String = "res://assets/audio/sfx/cafe_ui_back.wav"
const SEMIBOLD_FONT_PATH: String = "res://assets/fonts/fredoka_semibold.ttf"

@onready var diner_room: Node3D = $DinerRoom
@onready var title_overlay: Control = $UILayer/UI/TitleOverlay
@onready var logo_box: VBoxContainer = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/LogoBox
@onready var eyebrow_pill: PanelContainer = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/LogoBox/EyebrowPill
@onready var eyebrow_label: Label = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/LogoBox/EyebrowPill/EyebrowLabel
@onready var title_line_1: Label = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/LogoBox/TitleLine1
@onready var title_line_2: Label = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/LogoBox/TitleLine2
@onready var play_button: Button = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/ButtonStack/PlayButton
@onready var credits_button: Button = $UILayer/UI/TitleOverlay/SafeMargin/ContentColumn/ButtonStack/CreditsButton
@onready var version_badge: Label = $UILayer/UI/TitleOverlay/VersionBadge

@onready var room_preview_hud: MarginContainer = $UILayer/UI/RoomPreviewHUD
@onready var back_to_title_button: Button = $UILayer/UI/RoomPreviewHUD/TopBar/BackToTitleButton
@onready var status_pill: PanelContainer = $UILayer/UI/RoomPreviewHUD/TopBar/StatusPill
@onready var status_label: Label = $UILayer/UI/RoomPreviewHUD/TopBar/StatusPill/StatusLabel

@onready var credits_modal: Control = $UILayer/UI/CreditsModal
@onready var sfx_player: AudioStreamPlayer = $UISfxPlayer

var _sfx_click: AudioStream
var _sfx_confirm: AudioStream
var _sfx_back: AudioStream
var _float_time: float = 0.0
var _ui_tween: Tween


func _ready() -> void:
	_sfx_click = load(SFX_CLICK_PATH) as AudioStream
	_sfx_confirm = load(SFX_CONFIRM_PATH) as AudioStream
	_sfx_back = load(SFX_BACK_PATH) as AudioStream

	_apply_styles()

	play_button.pressed.connect(_on_play_pressed)
	credits_button.pressed.connect(_on_credits_pressed)
	back_to_title_button.pressed.connect(_on_back_to_title_pressed)
	credits_modal.closed.connect(_on_credits_closed)

	room_preview_hud.visible = false
	room_preview_hud.modulate.a = 0.0


func _process(delta: float) -> void:
	if title_overlay.visible:
		_float_time += delta
		logo_box.pivot_offset = logo_box.size * 0.5
		var pulse := 1.0 + sin(_float_time * 1.6) * 0.015
		logo_box.scale = Vector2(pulse, pulse)
		logo_box.rotation = sin(_float_time * 1.1) * 0.012


func _apply_styles() -> void:
	var semibold := load(SEMIBOLD_FONT_PATH) as Font

	# Eyebrow pill: dark ink with warm amber rim
	var pill_box := StyleBoxFlat.new()
	pill_box.bg_color = Color(UIStyle.INK.r, UIStyle.INK.g, UIStyle.INK.b, 0.88)
	pill_box.border_color = UIStyle.AMBER
	pill_box.set_border_width_all(2)
	pill_box.set_corner_radius_all(12)
	pill_box.content_margin_left = 14.0
	pill_box.content_margin_top = 6.0
	pill_box.content_margin_right = 14.0
	pill_box.content_margin_bottom = 6.0
	eyebrow_pill.add_theme_stylebox_override("panel", pill_box)

	if semibold != null:
		eyebrow_label.add_theme_font_override("font", semibold)
		status_label.add_theme_font_override("font", semibold)
		version_badge.add_theme_font_override("font", semibold)
	eyebrow_label.add_theme_font_size_override("font_size", 15)
	eyebrow_label.add_theme_color_override("font_color", UIStyle.LIME)

	# Floating two-line display logo
	UIStyle.style_title_label(title_line_1, 74)
	title_line_1.add_theme_color_override("font_color", UIStyle.TEXT_LIGHT)
	title_line_1.add_theme_constant_override("outline_size", 12)
	title_line_1.add_theme_constant_override("shadow_offset_y", 6)

	UIStyle.style_title_label(title_line_2, 88)
	title_line_2.add_theme_color_override("font_color", Color("FFE2A8"))
	title_line_2.add_theme_constant_override("outline_size", 14)
	title_line_2.add_theme_constant_override("shadow_offset_y", 7)

	# Chunky mobile-friendly pill buttons (>= 64px height)
	UIStyle.style_pill_button(play_button, UIStyle.AMBER)
	play_button.add_theme_font_size_override("font_size", 34)
	UIStyle.bind_button_bounce(play_button)

	UIStyle.style_pill_button(credits_button, UIStyle.TEAL)
	credits_button.add_theme_font_size_override("font_size", 26)
	UIStyle.bind_button_bounce(credits_button)

	UIStyle.style_pill_button(back_to_title_button, UIStyle.TEAL)
	back_to_title_button.add_theme_font_size_override("font_size", 24)
	UIStyle.bind_button_bounce(back_to_title_button)

	# Subtle corner version label
	version_badge.add_theme_font_size_override("font_size", 15)
	version_badge.add_theme_color_override("font_color", Color(UIStyle.TEXT_LIGHT.r, UIStyle.TEXT_LIGHT.g, UIStyle.TEXT_LIGHT.b, 0.85))
	version_badge.add_theme_color_override("font_outline_color", UIStyle.INK)
	version_badge.add_theme_constant_override("outline_size", 4)

	# Compact parchment status pill for room preview HUD
	var status_box := StyleBoxFlat.new()
	status_box.bg_color = UIStyle.PARCHMENT
	status_box.border_color = UIStyle.INK
	status_box.set_border_width_all(3)
	status_box.border_width_bottom = 6
	status_box.set_corner_radius_all(12)
	status_box.content_margin_left = 18.0
	status_box.content_margin_top = 10.0
	status_box.content_margin_right = 18.0
	status_box.content_margin_bottom = 10.0
	status_pill.add_theme_stylebox_override("panel", status_box)

	status_label.add_theme_font_size_override("font_size", 18)
	status_label.add_theme_color_override("font_color", UIStyle.TEXT_DARK)


func _on_play_pressed() -> void:
	_play_sfx(_sfx_confirm)
	play_button.disabled = true
	credits_button.disabled = true

	if diner_room.has_method("enter_room"):
		diner_room.enter_room(1.05)

	if _ui_tween != null and _ui_tween.is_running():
		_ui_tween.kill()

	_ui_tween = create_tween()
	_ui_tween.tween_property(title_overlay, "modulate:a", 0.0, 0.35).set_ease(Tween.EASE_OUT)
	_ui_tween.tween_callback(func() -> void:
		title_overlay.visible = false
		room_preview_hud.visible = true
	)
	_ui_tween.tween_property(room_preview_hud, "modulate:a", 1.0, 0.35).set_delay(0.35).set_ease(Tween.EASE_OUT)


func _on_back_to_title_pressed() -> void:
	_play_sfx(_sfx_back)
	if diner_room.has_method("return_to_title"):
		diner_room.return_to_title(0.95)

	if _ui_tween != null and _ui_tween.is_running():
		_ui_tween.kill()

	_ui_tween = create_tween()
	_ui_tween.tween_property(room_preview_hud, "modulate:a", 0.0, 0.25).set_ease(Tween.EASE_IN)
	_ui_tween.tween_callback(func() -> void:
		room_preview_hud.visible = false
		title_overlay.visible = true
		play_button.disabled = false
		credits_button.disabled = false
	)
	_ui_tween.tween_property(title_overlay, "modulate:a", 1.0, 0.35).set_delay(0.25).set_ease(Tween.EASE_OUT)


func _on_credits_pressed() -> void:
	_play_sfx(_sfx_click)
	if credits_modal.has_method("open_modal"):
		credits_modal.open_modal()


func _on_credits_closed() -> void:
	_play_sfx(_sfx_back)


func _play_sfx(stream: AudioStream) -> void:
	if sfx_player != null and stream != null:
		sfx_player.stream = stream
		sfx_player.play()
