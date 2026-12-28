class_name GameHUD
extends CanvasLayer
## Touch-first landscape HUD for BETWEEN BITES (Sprint 5A):
## Tappable focusable Order Tickets with ChefBBT stamp badges, Reputation Stars,
## compact ? recipe-strip toggle, Papa Guo comic bark toasts, compact Cooking Mama mini-verb overlay,
## multi-touch DinerJoystick + ACT (tap & hold/release) + THROW + DASH + prototype TEST CURSE button.

signal interact_pressed
signal interact_released
signal throw_pressed
signal dash_pressed
signal test_curse_pressed
signal ticket_focused(order_id: int)
signal mute_toggled
signal rematch_requested
signal leave_requested

const THEME_PATH: String = "res://data/ui_theme.tres"
const BOLD_FONT_PATH: String = "res://assets/fonts/fredoka_bold.ttf"
const SEMIBOLD_FONT_PATH: String = "res://assets/fonts/fredoka_semibold.ttf"
const DISPLAY_FONT_PATH: String = "res://assets/fonts/lilitaone_regular.ttf"

var joystick: DinerJoystick
var mini_verb: MiniVerbOverlay

var _root: Control
var _world_overlay: Control
var _tickets_row: HBoxContainer
var _stars_pill: PanelContainer
var _stars_label: Label
var _timer_pill: PanelContainer
var _timer_label: Label
var _coins_pill: PanelContainer
var _coins_label: Label
var _combo_pill: PanelContainer
var _combo_label: Label
var _recipe_help_btn: Button
var _recipe_strip: PanelContainer
var _mute_button: Button
var _menu_button: Button

var _held_pill: PanelContainer
var _held_label: Label
var _interact_btn: Button
var _throw_btn: Button
var _dash_btn: Button
var _dash_cooldown_bar: ColorRect
var _test_curse_btn: Button
var _hint_label: Label

var _bark_banner: PanelContainer
var _bark_speaker_label: Label
var _bark_text_label: Label
var _bark_tween: Tween

var _toast_banner: PanelContainer
var _toast_label: Label
var _toast_tween: Tween

var _pause_overlay: Control
var _pause_mute_btn: Button
var _summary_overlay: Control
var _summary_stars_label: Label
var _summary_stats_label: Label
var _summary_rematch_btn: Button
var _summary_wait_label: Label

var _bold_font: Font
var _semibold_font: Font
var _display_font: Font

# Projected world overlays refreshed every frame by GameController
var _station_rings: Array = []    # [{pos: Vector2, progress: float, phase: String, tag: String}]
var _customer_bubbles: Array = [] # [{pos: Vector2, dish_short: String, accent: Color, ratio: float, stamped: bool}]
var _popups: Array = []           # [{pos: Vector2, text: String, color: Color, age: float, duration: float}]

var _interact_touch_idx: int = -1
var _last_touch_interact_ms: int = 0
var _last_touch_throw_ms: int = 0
var _last_touch_dash_ms: int = 0
var _last_interact_label: String = ""
var _last_throw_enabled: bool = false
var _focused_order_id: int = -1
var _ticket_sig: String = "__init__"
var _ticket_bars: Dictionary = {}  # order_id -> ColorRect


func _ready() -> void:
	layer = 5
	_bold_font = load(BOLD_FONT_PATH) as Font
	_semibold_font = load(SEMIBOLD_FONT_PATH) as Font
	_display_font = load(DISPLAY_FONT_PATH) as Font

	_root = Control.new()
	_root.name = "HUDRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme_res := load(THEME_PATH) as Theme
	if theme_res != null:
		_root.theme = theme_res
	add_child(_root)

	_build_world_overlay()
	_build_top_bar()
	_build_recipe_strip()
	_build_touch_controls()
	_build_mini_verb_overlay()
	_build_papa_guo_bark_banner()
	_build_toast_banner()
	_build_pause_overlay()
	_build_summary_overlay()


func _process(delta: float) -> void:
	if not _popups.is_empty():
		for i in range(_popups.size() - 1, -1, -1):
			var p: Dictionary = _popups[i]
			p["age"] = float(p["age"]) + delta
			p["pos"] = (p["pos"] as Vector2) + Vector2(0.0, -52.0 * delta)
			if float(p["age"]) >= float(p["duration"]):
				_popups.remove_at(i)
	if _world_overlay != null:
		_world_overlay.queue_redraw()


func _input(event: InputEvent) -> void:
	# Multi-touch right-thumb handler so ACT (tap + hold/release), THROW, and DASH work concurrently with left joystick.
	if not (event is InputEventScreenTouch):
		return
	if _pause_overlay.visible or _summary_overlay.visible:
		return
	var ev := event as InputEventScreenTouch
	var now_ms := Time.get_ticks_msec()

	if not ev.pressed:
		if ev.index == _interact_touch_idx:
			_interact_touch_idx = -1
			_last_touch_interact_ms = now_ms
			interact_released.emit()
		return

	if _interact_btn != null and _interact_btn.visible and not _interact_btn.disabled:
		if _interact_btn.get_global_rect().grow(12.0).has_point(ev.position):
			_interact_touch_idx = ev.index
			_last_touch_interact_ms = now_ms
			_pulse_control(_interact_btn)
			interact_pressed.emit()
			return
	if _throw_btn != null and _throw_btn.visible and not _throw_btn.disabled:
		if _throw_btn.get_global_rect().grow(10.0).has_point(ev.position):
			_last_touch_throw_ms = now_ms
			_pulse_control(_throw_btn)
			throw_pressed.emit()
			return
	if _dash_btn != null and _dash_btn.visible and not _dash_btn.disabled:
		if _dash_btn.get_global_rect().grow(10.0).has_point(ev.position):
			_last_touch_dash_ms = now_ms
			_pulse_control(_dash_btn)
			dash_pressed.emit()


func _build_world_overlay() -> void:
	_world_overlay = Control.new()
	_world_overlay.name = "WorldOverlay"
	_world_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_world_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_overlay.draw.connect(_draw_world_overlay)
	_root.add_child(_world_overlay)


func _build_top_bar() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 16)
	_root.add_child(margin)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 10)
	margin.add_child(top_row)

	# Left: focusable sticky-note Order Tickets strip
	_tickets_row = HBoxContainer.new()
	_tickets_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tickets_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tickets_row.add_theme_constant_override("separation", 8)
	top_row.add_child(_tickets_row)

	# Right: reputation stars + streak + coins + timer + utility buttons
	var right_row := HBoxContainer.new()
	right_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right_row.add_theme_constant_override("separation", 8)
	top_row.add_child(right_row)

	_combo_pill = _make_hud_pill(Color("FF66B3"), UIStyle.INK)
	_combo_pill.visible = false
	_combo_label = _make_hud_label("x2", 20, UIStyle.TEXT_LIGHT, true)
	_combo_pill.add_child(_combo_label)
	right_row.add_child(_combo_pill)

	_stars_pill = _make_hud_pill(Color("2A1E2E"), Color("FFD166"))
	_stars_label = _make_hud_label("★★★★★", 19, Color("FFD166"), false)
	_stars_pill.add_child(_stars_label)
	right_row.add_child(_stars_pill)

	_coins_pill = _make_hud_pill(Color("2A1E2E"), UIStyle.AMBER)
	_coins_label = _make_hud_label("$0", 23, Color("FFE26A"), true)
	_coins_pill.add_child(_coins_label)
	right_row.add_child(_coins_pill)

	_timer_pill = _make_hud_pill(UIStyle.PARCHMENT, UIStyle.INK)
	_timer_label = _make_hud_label("4:00", 24, UIStyle.INK, true)
	_timer_pill.add_child(_timer_label)
	right_row.add_child(_timer_pill)

	# Compact ? Recipe-Strip toggle button (64px min height)
	_recipe_help_btn = Button.new()
	_recipe_help_btn.text = "?"
	_recipe_help_btn.custom_minimum_size = Vector2(64, 64)
	UIStyle.style_pill_button(_recipe_help_btn, Color("C98A42"))
	_recipe_help_btn.add_theme_font_size_override("font_size", 26)
	UIStyle.bind_button_bounce(_recipe_help_btn)
	_recipe_help_btn.pressed.connect(_toggle_recipe_strip)
	right_row.add_child(_recipe_help_btn)

	_mute_button = Button.new()
	_mute_button.text = "SFX"
	_mute_button.custom_minimum_size = Vector2(72, 64)
	UIStyle.style_pill_button(_mute_button, Color("56425E"))
	_mute_button.add_theme_font_size_override("font_size", 18)
	UIStyle.bind_button_bounce(_mute_button)
	_mute_button.pressed.connect(func() -> void: mute_toggled.emit())
	right_row.add_child(_mute_button)

	_menu_button = Button.new()
	_menu_button.text = "MENU"
	_menu_button.custom_minimum_size = Vector2(88, 64)
	UIStyle.style_pill_button(_menu_button, UIStyle.TEAL)
	_menu_button.add_theme_font_size_override("font_size", 18)
	UIStyle.bind_button_bounce(_menu_button)
	_menu_button.pressed.connect(open_pause_menu)
	right_row.add_child(_menu_button)


func _build_recipe_strip() -> void:
	# Compact non-blocking translucent recipe icon-chain strip toggled by "?"
	_recipe_strip = _make_hud_pill(Color(0.11, 0.08, 0.18, 0.90), Color("FFE2A8"))
	_recipe_strip.anchor_left = 1.0
	_recipe_strip.anchor_top = 0.0
	_recipe_strip.anchor_right = 1.0
	_recipe_strip.anchor_bottom = 0.0
	_recipe_strip.offset_left = -520.0
	_recipe_strip.offset_top = 86.0
	_recipe_strip.offset_right = -16.0
	_recipe_strip.offset_bottom = 228.0
	_recipe_strip.visible = false
	_recipe_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_recipe_strip)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_recipe_strip.add_child(vbox)

	var hdr := _make_hud_label("QUICK RECIPES  •  STAMP PASS WITH ChefBBT FOR CLEAN ★", 13, Color("FFE26A"), false)
	vbox.add_child(hdr)

	for dish_id in Recipes.get_all_dish_ids():
		var rec := Recipes.get_recipe(str(dish_id))
		var line := _make_hud_label("• %s:  %s" % [str(rec.get("short", "")), str(rec.get("chain", ""))], 13, UIStyle.TEXT_LIGHT, false)
		vbox.add_child(line)

	var pet_tip := _make_hud_label("• PETS:  ChefBBT = Stamp Pass / THROW on pan (5s lid-slam)   |   J Mini = Extinguish fire / Cure Curse", 12, Color("7AF9FF"), false)
	vbox.add_child(pet_tip)


func _toggle_recipe_strip() -> void:
	if _recipe_strip != null:
		_recipe_strip.visible = not _recipe_strip.visible


func _build_touch_controls() -> void:
	# Left thumb virtual joystick zone
	joystick = DinerJoystick.new()
	joystick.name = "DinerJoystick"
	joystick.anchor_left = 0.0
	joystick.anchor_top = 1.0
	joystick.anchor_right = 0.0
	joystick.anchor_bottom = 1.0
	joystick.offset_left = 16.0
	joystick.offset_top = -238.0
	joystick.offset_right = 286.0
	joystick.offset_bottom = -14.0
	_root.add_child(joystick)

	# Prototype TEST CURSE button tucked neatly above left joystick (64px tall)
	_test_curse_btn = Button.new()
	_test_curse_btn.name = "TestCurseButton"
	_test_curse_btn.text = "TEST CURSE"
	_test_curse_btn.anchor_left = 0.0
	_test_curse_btn.anchor_top = 1.0
	_test_curse_btn.anchor_right = 0.0
	_test_curse_btn.anchor_bottom = 1.0
	_test_curse_btn.offset_left = 18.0
	_test_curse_btn.offset_top = -310.0
	_test_curse_btn.offset_right = 178.0
	_test_curse_btn.offset_bottom = -246.0
	_test_curse_btn.custom_minimum_size = Vector2(160, 64)
	UIStyle.style_pill_button(_test_curse_btn, Color("8B3A9C"))
	_test_curse_btn.add_theme_font_size_override("font_size", 17)
	UIStyle.bind_button_bounce(_test_curse_btn)
	_test_curse_btn.pressed.connect(func() -> void: test_curse_pressed.emit())
	_root.add_child(_test_curse_btn)

	# Right thumb controls container (ACT + THROW + DASH)
	var right_pad := Control.new()
	right_pad.name = "RightThumbPad"
	right_pad.anchor_left = 1.0
	right_pad.anchor_top = 1.0
	right_pad.anchor_right = 1.0
	right_pad.anchor_bottom = 1.0
	right_pad.offset_left = -334.0
	right_pad.offset_top = -256.0
	right_pad.offset_right = -16.0
	right_pad.offset_bottom = -14.0
	right_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(right_pad)

	_held_pill = _make_hud_pill(Color(0.14, 0.10, 0.20, 0.92), Color("FFE2A8"))
	_held_pill.anchor_left = 0.0
	_held_pill.anchor_right = 1.0
	_held_pill.offset_top = 0.0
	_held_pill.offset_bottom = 42.0
	_held_pill.visible = false
	_held_label = _make_hud_label("", 16, UIStyle.TEXT_LIGHT, false)
	_held_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_held_pill.add_child(_held_label)
	right_pad.add_child(_held_pill)

	# Chunky THROW button (tucked neatly above DASH beside ACT; >= 64px height!)
	_throw_btn = Button.new()
	_throw_btn.name = "ThrowButton"
	_throw_btn.text = "THROW"
	_throw_btn.position = Vector2(44.0, 56.0)
	_throw_btn.size = Vector2(114.0, 74.0)
	_throw_btn.custom_minimum_size = Vector2(114.0, 74.0)
	UIStyle.style_pill_button(_throw_btn, Color("6B5E5A"))
	_throw_btn.add_theme_font_size_override("font_size", 20)
	UIStyle.bind_button_bounce(_throw_btn)
	_throw_btn.disabled = true
	_throw_btn.pressed.connect(func() -> void:
		if Time.get_ticks_msec() - _last_touch_throw_ms > 180:
			throw_pressed.emit()
	)
	right_pad.add_child(_throw_btn)

	# DASH button (>= 64px height)
	_dash_btn = Button.new()
	_dash_btn.name = "DashButton"
	_dash_btn.text = "DASH"
	_dash_btn.position = Vector2(44.0, 144.0)
	_dash_btn.size = Vector2(114.0, 82.0)
	_dash_btn.custom_minimum_size = Vector2(114.0, 82.0)
	_dash_btn.clip_contents = true
	UIStyle.style_pill_button(_dash_btn, UIStyle.TEAL)
	_dash_btn.add_theme_font_size_override("font_size", 21)
	UIStyle.bind_button_bounce(_dash_btn)
	_dash_btn.pressed.connect(func() -> void:
		if Time.get_ticks_msec() - _last_touch_dash_ms > 180:
			dash_pressed.emit()
	)
	right_pad.add_child(_dash_btn)

	_dash_cooldown_bar = ColorRect.new()
	_dash_cooldown_bar.color = Color(0.08, 0.05, 0.12, 0.56)
	_dash_cooldown_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dash_cooldown_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dash_cooldown_bar.visible = false
	_dash_btn.add_child(_dash_cooldown_bar)

	# Chunky context-aware ACT button (supports tap AND hold/release for skillet sear!)
	_interact_btn = Button.new()
	_interact_btn.name = "ActButton"
	_interact_btn.text = "ACT"
	_interact_btn.position = Vector2(170.0, 92.0)
	_interact_btn.size = Vector2(142.0, 134.0)
	_interact_btn.custom_minimum_size = Vector2(142.0, 134.0)
	UIStyle.style_pill_button(_interact_btn, UIStyle.AMBER)
	_interact_btn.add_theme_font_size_override("font_size", 26)
	UIStyle.bind_button_bounce(_interact_btn)
	_interact_btn.button_down.connect(func() -> void:
		if Time.get_ticks_msec() - _last_touch_interact_ms > 180:
			interact_pressed.emit()
	)
	_interact_btn.button_up.connect(func() -> void:
		if Time.get_ticks_msec() - _last_touch_interact_ms > 180:
			interact_released.emit()
	)
	right_pad.add_child(_interact_btn)

	# Desktop keyboard hint at bottom-center
	_hint_label = Label.new()
	_hint_label.text = "WASD: Move  •  E/Space: Act/Hold Sear  •  Q/F: Throw Pet  •  Shift: Dash  •  Tap Ticket: Focus"
	_hint_label.anchor_left = 0.5
	_hint_label.anchor_top = 1.0
	_hint_label.anchor_right = 0.5
	_hint_label.anchor_bottom = 1.0
	_hint_label.offset_left = -350.0
	_hint_label.offset_top = -32.0
	_hint_label.offset_right = 350.0
	_hint_label.offset_bottom = -8.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _semibold_font != null:
		_hint_label.add_theme_font_override("font", _semibold_font)
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.90, 0.72))
	_hint_label.add_theme_color_override("font_outline_color", UIStyle.INK)
	_hint_label.add_theme_constant_override("outline_size", 4)
	_hint_label.visible = not (OS.get_name() in ["Android", "iOS"])
	_root.add_child(_hint_label)


func _build_mini_verb_overlay() -> void:
	mini_verb = MiniVerbOverlay.new()
	mini_verb.name = "MiniVerbOverlay"
	_root.add_child(mini_verb)


func _build_papa_guo_bark_banner() -> void:
	# Snappy comic-toast speech bubble for Papa Guo's 5 event barks
	_bark_banner = _make_hud_pill(UIStyle.PARCHMENT, UIStyle.INK)
	_bark_banner.anchor_left = 0.5
	_bark_banner.anchor_top = 0.0
	_bark_banner.anchor_right = 0.5
	_bark_banner.anchor_bottom = 0.0
	_bark_banner.offset_left = -290.0
	_bark_banner.offset_top = 96.0
	_bark_banner.offset_right = 290.0
	_bark_banner.offset_bottom = 160.0
	_bark_banner.visible = false
	_bark_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bark_banner)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bark_banner.add_child(hbox)

	var badge := _make_mini_chip("PAPA GUO", UIStyle.AMBER, UIStyle.TEXT_LIGHT)
	hbox.add_child(badge)

	_bark_speaker_label = badge.get_child(0) as Label
	_bark_text_label = _make_hud_label("", 17, UIStyle.INK, false)
	_bark_text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bark_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hbox.add_child(_bark_text_label)


func _build_toast_banner() -> void:
	_toast_banner = _make_hud_pill(Color("2A1E2E"), UIStyle.CHERRY)
	_toast_banner.anchor_left = 0.5
	_toast_banner.anchor_right = 0.5
	_toast_banner.offset_left = -260.0
	_toast_banner.offset_top = 166.0
	_toast_banner.offset_right = 260.0
	_toast_banner.offset_bottom = 216.0
	_toast_banner.visible = false
	_toast_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label = _make_hud_label("", 16, UIStyle.TEXT_LIGHT, false)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_banner.add_child(_toast_label)
	_root.add_child(_toast_banner)


func _build_pause_overlay() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	_root.add_child(_pause_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.07, 0.05, 0.12, 0.72)
	_pause_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 0)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	card.add_child(vbox)

	var heading := Label.new()
	heading.text = "SHIFT MENU"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.style_title_label(heading, 42)
	heading.add_theme_color_override("font_color", UIStyle.AMBER)
	heading.add_theme_constant_override("outline_size", 8)
	vbox.add_child(heading)

	var resume_btn := Button.new()
	resume_btn.text = "RESUME SHIFT"
	resume_btn.custom_minimum_size = Vector2(0, 68)
	UIStyle.style_pill_button(resume_btn, UIStyle.AMBER)
	UIStyle.bind_button_bounce(resume_btn)
	resume_btn.pressed.connect(close_pause_menu)
	vbox.add_child(resume_btn)

	_pause_mute_btn = Button.new()
	_pause_mute_btn.text = "MUTE AUDIO"
	_pause_mute_btn.custom_minimum_size = Vector2(0, 64)
	UIStyle.style_pill_button(_pause_mute_btn, UIStyle.TEAL)
	UIStyle.bind_button_bounce(_pause_mute_btn)
	_pause_mute_btn.pressed.connect(func() -> void: mute_toggled.emit())
	vbox.add_child(_pause_mute_btn)

	var leave_btn := Button.new()
	leave_btn.text = "LEAVE TO TITLE"
	leave_btn.custom_minimum_size = Vector2(0, 64)
	UIStyle.style_pill_button(leave_btn, UIStyle.CHERRY)
	UIStyle.bind_button_bounce(leave_btn)
	leave_btn.pressed.connect(func() -> void: leave_requested.emit())
	vbox.add_child(leave_btn)


func _build_summary_overlay() -> void:
	_summary_overlay = Control.new()
	_summary_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_summary_overlay.visible = false
	_root.add_child(_summary_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.06, 0.04, 0.12, 0.78)
	_summary_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_summary_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var heading := Label.new()
	heading.text = "SHIFT COMPLETE!"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.style_title_label(heading, 44)
	heading.add_theme_color_override("font_color", UIStyle.AMBER)
	heading.add_theme_constant_override("outline_size", 8)
	vbox.add_child(heading)

	_summary_stars_label = Label.new()
	_summary_stars_label.text = "★★★★★"
	_summary_stars_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.style_title_label(_summary_stars_label, 48)
	_summary_stars_label.add_theme_color_override("font_color", Color("FFD166"))
	_summary_stars_label.add_theme_constant_override("outline_size", 8)
	vbox.add_child(_summary_stars_label)

	var stats_panel := PanelContainer.new()
	var sp_style := StyleBoxFlat.new()
	sp_style.bg_color = Color("FFF7EB")
	sp_style.border_color = UIStyle.INK
	sp_style.set_border_width_all(3)
	sp_style.set_corner_radius_all(12)
	sp_style.content_margin_left = 20.0
	sp_style.content_margin_top = 14.0
	sp_style.content_margin_right = 20.0
	sp_style.content_margin_bottom = 14.0
	stats_panel.add_theme_stylebox_override("panel", sp_style)
	vbox.add_child(stats_panel)

	_summary_stats_label = Label.new()
	_summary_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _bold_font != null:
		_summary_stats_label.add_theme_font_override("font", _bold_font)
	_summary_stats_label.add_theme_font_size_override("font_size", 21)
	_summary_stats_label.add_theme_color_override("font_color", UIStyle.INK)
	stats_panel.add_child(_summary_stats_label)

	_summary_wait_label = Label.new()
	_summary_wait_label.text = "Waiting for Host to start a Rematch..."
	_summary_wait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _semibold_font != null:
		_summary_wait_label.add_theme_font_override("font", _semibold_font)
	_summary_wait_label.add_theme_font_size_override("font_size", 17)
	_summary_wait_label.add_theme_color_override("font_color", UIStyle.TEXT_DARK)
	_summary_wait_label.visible = false
	vbox.add_child(_summary_wait_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)
	vbox.add_child(btn_row)

	_summary_rematch_btn = Button.new()
	_summary_rematch_btn.text = "REMATCH"
	_summary_rematch_btn.custom_minimum_size = Vector2(0, 70)
	_summary_rematch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_pill_button(_summary_rematch_btn, Color("3AA76D"))
	UIStyle.bind_button_bounce(_summary_rematch_btn)
	_summary_rematch_btn.pressed.connect(func() -> void: rematch_requested.emit())
	btn_row.add_child(_summary_rematch_btn)

	var title_btn := Button.new()
	title_btn.text = "TITLE"
	title_btn.custom_minimum_size = Vector2(0, 70)
	title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_pill_button(title_btn, UIStyle.AMBER)
	UIStyle.bind_button_bounce(title_btn)
	title_btn.pressed.connect(func() -> void: leave_requested.emit())
	btn_row.add_child(title_btn)


func _make_hud_pill(bg: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(3)
	box.border_width_bottom = 6
	box.set_corner_radius_all(12)
	box.content_margin_left = 12.0
	box.content_margin_top = 7.0
	box.content_margin_right = 12.0
	box.content_margin_bottom = 7.0
	p.add_theme_stylebox_override("panel", box)
	return p


func _make_hud_label(txt: String, font_size: int, col: Color, display: bool) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	if display and _display_font != null:
		lbl.add_theme_font_override("font", _display_font)
	elif _bold_font != null:
		lbl.add_theme_font_override("font", _bold_font)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	if display:
		lbl.add_theme_color_override("font_outline_color", UIStyle.INK)
		lbl.add_theme_constant_override("outline_size", 4)
	return lbl


func open_pause_menu() -> void:
	if _summary_overlay.visible:
		return
	_pause_overlay.visible = true
	if joystick != null:
		joystick.reset_to_center()


func close_pause_menu() -> void:
	_pause_overlay.visible = false


func is_modal_open() -> bool:
	return _pause_overlay.visible or _summary_overlay.visible


func update_stats(time_left: float, coins: int, combo: int, rep_stars: int = 5, coins_changed: bool = false) -> void:
	var secs := maxi(0, int(ceil(time_left)))
	var mm := secs / 60
	var ss := secs % 60
	_timer_label.text = "%d:%02d" % [mm, ss]
	_timer_label.add_theme_color_override("font_color", UIStyle.CHERRY if secs <= 20 else UIStyle.INK)

	_coins_label.text = "$%d" % coins
	if coins_changed:
		_pulse_control(_coins_pill)

	var star_txt := ""
	for i in range(5):
		star_txt += "★" if i < rep_stars else "☆"
	_stars_label.text = star_txt
	_stars_label.add_theme_color_override("font_color", Color("FFD166") if rep_stars >= 3 else UIStyle.CHERRY)

	if combo >= 2:
		_combo_pill.visible = true
		var mult := "1.5x" if combo >= 4 else ("1.3x" if combo == 3 else "1.15x")
		_combo_label.text = "STREAK x%d (%s)" % [combo, mult]
	else:
		_combo_pill.visible = false


func update_mute_state(muted: bool) -> void:
	_mute_button.text = "MUTED" if muted else "SFX"
	if _pause_mute_btn != null:
		_pause_mute_btn.text = "UNMUTE AUDIO" if muted else "MUTE AUDIO"


func update_interact_context(label: String, accent: Color, enabled: bool, held_text: String, can_throw: bool = false, throw_label: String = "THROW") -> void:
	if label != _last_interact_label:
		_last_interact_label = label
		_interact_btn.text = label
		UIStyle.style_pill_button(_interact_btn, accent if enabled else Color("6B5E5A"))
		_interact_btn.add_theme_font_size_override("font_size", 22 if label.length() > 5 else 26)
	_interact_btn.disabled = not enabled

	if can_throw != _last_throw_enabled or _throw_btn.text != throw_label:
		_last_throw_enabled = can_throw
		_throw_btn.text = throw_label
		UIStyle.style_pill_button(_throw_btn, Color("FF5A8A") if can_throw else Color("6B5E5A"))
		_throw_btn.add_theme_font_size_override("font_size", 19)
	_throw_btn.disabled = not can_throw

	if held_text.is_empty():
		_held_pill.visible = false
	else:
		_held_pill.visible = true
		_held_label.text = "Holding: %s" % held_text


func update_dash_cooldown(ratio: float) -> void:
	if _dash_cooldown_bar == null:
		return
	if ratio <= 0.01:
		_dash_cooldown_bar.visible = false
	else:
		_dash_cooldown_bar.visible = true
		_dash_cooldown_bar.offset_top = -_dash_btn.size.y * clampf(ratio, 0.0, 1.0)


func update_order_tickets(orders: Array, focused_id: int = -1) -> void:
	_focused_order_id = focused_id
	var sig_parts: PackedStringArray = PackedStringArray()
	for order in orders:
		sig_parts.append("%d:%s:%d" % [
			int(order.get("id", -1)),
			"1" if bool(order.get("stamped", false)) else "0",
			1 if int(order.get("id", -1)) == focused_id else 0,
		])
	var new_sig := ",".join(sig_parts)

	if new_sig == _ticket_sig:
		for order in orders:
			var oid := int(order.get("id", -1))
			if _ticket_bars.has(oid):
				var bar_fill: ColorRect = _ticket_bars[oid]
				if is_instance_valid(bar_fill):
					var pat := float(order.get("patience", 50.0))
					var max_pat := maxf(1.0, float(order.get("max_patience", 100.0)))
					var ratio := clampf(pat / max_pat, 0.0, 1.0)
					bar_fill.anchor_right = ratio
					bar_fill.color = UIStyle.LIME if ratio > 0.5 else (UIStyle.AMBER if ratio > 0.25 else UIStyle.CHERRY)
		return

	_ticket_sig = new_sig
	_ticket_bars.clear()
	for c in _tickets_row.get_children():
		c.queue_free()

	if orders.is_empty():
		var empty_pill := _make_hud_pill(Color(0.14, 0.10, 0.22, 0.80), Color("3AF2E6"))
		var lbl := _make_hud_label("Opening the bar — first guest arriving...", 15, UIStyle.TEXT_LIGHT, false)
		empty_pill.add_child(lbl)
		_tickets_row.add_child(empty_pill)
		return

	for order in orders:
		var oid := int(order.get("id", -1))
		var dish_id := str(order.get("dish_id", Recipes.DISH_ASTRO_BURGER))
		var monster_id := str(order.get("monster_id", "slime"))
		var stamped := bool(order.get("stamped", false))
		var is_focused := (oid == focused_id)
		var patience := float(order.get("patience", 60.0))
		var max_pat := maxf(1.0, float(order.get("max_patience", 100.0)))
		var ratio := clampf(patience / max_pat, 0.0, 1.0)

		var recipe := Recipes.get_recipe(dish_id)
		var m_spec := MonsterSpriteDB.get_spec(monster_id)
		var accent: Color = recipe.get("accent", UIStyle.AMBER)

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(198, 0)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		var box := StyleBoxFlat.new()
		box.bg_color = Color("FFF8EC") if is_focused else UIStyle.PARCHMENT
		box.border_color = Color("36F5E8") if is_focused else UIStyle.INK
		box.set_border_width_all(4 if is_focused else 3)
		box.border_width_bottom = 6
		box.set_corner_radius_all(12)
		box.content_margin_left = 9.0
		box.content_margin_top = 5.0
		box.content_margin_right = 9.0
		box.content_margin_bottom = 7.0
		card.add_theme_stylebox_override("panel", box)

		# Tap any ticket to focus its next-step glowing beacon!
		var captured_oid := oid
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
				ticket_focused.emit(captured_oid)
		)

		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(v)

		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 4)
		hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(hdr)

		var title := _make_hud_label(str(recipe.get("short", "DISH")), 15, UIStyle.INK, false)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr.add_child(title)

		# ChefBBT stamp box badge
		var stamp_chip := _make_mini_chip("★BBT" if stamped else "☐BBT", Color("26A69A") if stamped else Color("D8C5AE"), UIStyle.TEXT_LIGHT if stamped else UIStyle.TEXT_DARK)
		hdr.add_child(stamp_chip)

		var pay := _make_hud_label("$%d" % int(recipe.get("reward", 35)), 14, accent.darkened(0.18), false)
		hdr.add_child(pay)

		var chips_row := HBoxContainer.new()
		chips_row.add_theme_constant_override("separation", 4)
		chips_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(chips_row)

		var m_badge := _make_mini_chip(str(m_spec.get("display_name", "Guest")), m_spec.get("accent", UIStyle.TEAL))
		chips_row.add_child(m_badge)

		for chip in recipe.get("chips", []):
			chips_row.add_child(_make_mini_chip(str(chip), Color("E8D5BD"), UIStyle.TEXT_DARK))

		var bar_bg := ColorRect.new()
		bar_bg.custom_minimum_size = Vector2(0, 8)
		bar_bg.color = Color("3B2A26")
		bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(bar_bg)

		var bar_fill := ColorRect.new()
		bar_fill.anchor_right = ratio
		bar_fill.anchor_bottom = 1.0
		bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_fill.color = UIStyle.LIME if ratio > 0.5 else (UIStyle.AMBER if ratio > 0.25 else UIStyle.CHERRY)
		bar_bg.add_child(bar_fill)
		_ticket_bars[oid] = bar_fill

		_tickets_row.add_child(card)


func _make_mini_chip(txt: String, bg: Color, fg: Color = UIStyle.INK) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(6)
	s.content_margin_left = 5.0
	s.content_margin_top = 2.0
	s.content_margin_right = 5.0
	s.content_margin_bottom = 2.0
	p.add_theme_stylebox_override("panel", s)
	var lbl := Label.new()
	lbl.text = txt
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _semibold_font != null:
		lbl.add_theme_font_override("font", _semibold_font)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", fg)
	p.add_child(lbl)
	return p


func set_world_markers(station_rings: Array, customer_bubbles: Array) -> void:
	_station_rings = station_rings
	_customer_bubbles = customer_bubbles


func spawn_popup(screen_pos: Vector2, text: String, color: Color = Color("FFE26A")) -> void:
	_popups.append({
		"pos": screen_pos,
		"text": text,
		"color": color,
		"age": 0.0,
		"duration": 1.15,
	})


func show_papa_guo_bark(bark_text: String, duration: float = 3.5) -> void:
	if bark_text.is_empty():
		return
	if _bark_tween != null and _bark_tween.is_running():
		_bark_tween.kill()
	_bark_text_label.text = "\"%s\"" % bark_text
	_bark_banner.visible = true
	_bark_banner.modulate.a = 0.0
	_bark_banner.pivot_offset = _bark_banner.size * 0.5
	_bark_banner.scale = Vector2(0.88, 0.88)

	_bark_tween = create_tween()
	_bark_tween.set_parallel(true)
	_bark_tween.tween_property(_bark_banner, "modulate:a", 1.0, 0.16)
	_bark_tween.tween_property(_bark_banner, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bark_tween.chain().tween_interval(duration)
	_bark_tween.tween_property(_bark_banner, "modulate:a", 0.0, 0.30)
	_bark_tween.tween_callback(func() -> void: _bark_banner.visible = false)


func show_toast(message: String, duration: float = 4.0) -> void:
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	_toast_label.text = message
	_toast_banner.visible = true
	_toast_banner.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_banner, "modulate:a", 1.0, 0.18)
	_toast_tween.tween_interval(duration)
	_toast_tween.tween_property(_toast_banner, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(func() -> void: _toast_banner.visible = false)


func show_shift_summary(summary: Dictionary, is_host: bool) -> void:
	_pause_overlay.visible = false
	_summary_overlay.visible = true
	if joystick != null:
		joystick.reset_to_center()

	var coins := int(summary.get("coins", 0))
	var served := int(summary.get("served", 0))
	var missed := int(summary.get("missed", 0))
	var best_combo := int(summary.get("best_combo", 0))
	var stars := int(summary.get("stars", 5))
	var grounded := bool(summary.get("grounded", false))

	var star_str := ""
	for i in range(5):
		star_str += "★ " if i < stars else "☆ "
	_summary_stars_label.text = star_str.strip_edges()

	var extra := "\nGROUNDED IN THE PANTRY! (0 Stars)" if grounded else ""
	_summary_stats_label.text = "Coins Earned: $%d\nOrders Served: %d    •    Missed: %d\nBest Clean Streak: x%d%s" % [
		coins, served, missed, maxi(1, best_combo), extra
	]

	_summary_rematch_btn.visible = is_host
	_summary_wait_label.visible = not is_host


func hide_shift_summary() -> void:
	_summary_overlay.visible = false


func _pulse_control(ctrl: Control) -> void:
	if ctrl == null:
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2(1.12, 1.12), 0.09)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.14)


func _draw_world_overlay() -> void:
	var font := _bold_font if _bold_font != null else ThemeDB.fallback_font
	var display_f := _display_font if _display_font != null else font

	# 1. Station world-space progress rings
	for r in _station_rings:
		var pos: Vector2 = r["pos"]
		var prog: float = clampf(float(r.get("progress", 0.0)), 0.0, 1.0)
		var phase: String = str(r.get("phase", ""))
		var tag: String = str(r.get("tag", ""))

		if phase != "tag_only":
			var radius := 22.0
			_world_overlay.draw_circle(pos, radius + 4.0, Color(0.12, 0.08, 0.16, 0.84))
			_world_overlay.draw_arc(pos, radius, 0.0, TAU, 28, Color(0.28, 0.22, 0.30, 0.9), 5.0, true)

			var ring_col := UIStyle.AMBER
			if phase == "ready":
				ring_col = UIStyle.LIME
			elif phase == "warning" or phase == "burning" or phase == "burnt":
				var flash := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.018)
				ring_col = UIStyle.CHERRY.lerp(Color("FFE26A"), flash * 0.45)

			var sweep := TAU * (1.0 if phase == "ready" else prog)
			if sweep > 0.02:
				_world_overlay.draw_arc(pos, radius, -PI * 0.5, -PI * 0.5 + sweep, 28, ring_col, 6.5, true)

		if not tag.is_empty():
			var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			var rect := Rect2(pos.x - tw * 0.5 - 7.0, pos.y - 44.0, tw + 14.0, 21.0)
			_world_overlay.draw_rect(rect, Color(0.14, 0.10, 0.18, 0.90), true)
			_world_overlay.draw_rect(rect, Color("FFE2A8"), false, 2.0)
			_world_overlay.draw_string(font, Vector2(rect.position.x + 7.0, rect.position.y + 15.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("FFF7EB"))

	# 2. Unobstructed Customer Order Bubbles above monsters across bottom bar
	for b in _customer_bubbles:
		var pos: Vector2 = b["pos"]
		var dish_short: String = str(b.get("dish_short", "ORDER"))
		var accent: Color = b.get("accent", UIStyle.AMBER)
		var ratio: float = clampf(float(b.get("ratio", 1.0)), 0.0, 1.0)
		var stamped: bool = bool(b.get("stamped", false))

		var bw := 104.0
		var bh := 42.0
		var rect := Rect2(pos.x - bw * 0.5, pos.y - bh, bw, bh)
		_world_overlay.draw_rect(rect, UIStyle.PARCHMENT, true)
		_world_overlay.draw_rect(Rect2(rect.position.x, rect.position.y, bw, 6.0), accent, true)
		_world_overlay.draw_rect(rect, Color("26A69A") if stamped else UIStyle.INK, false, 3.0)
		var label_txt := ("★ " + dish_short) if stamped else dish_short
		_world_overlay.draw_string(font, Vector2(rect.position.x + 6.0, rect.position.y + 24.0), label_txt, HORIZONTAL_ALIGNMENT_CENTER, bw - 12.0, 14, UIStyle.INK)

		var bar_rect := Rect2(rect.position.x + 8.0, rect.position.y + 30.0, bw - 16.0, 6.0)
		_world_overlay.draw_rect(bar_rect, Color("3A2824"), true)
		var fill_col := UIStyle.LIME if ratio > 0.5 else (UIStyle.AMBER if ratio > 0.25 else UIStyle.CHERRY)
		_world_overlay.draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x * ratio, bar_rect.size.y)), fill_col, true)

	# 3. Floating popups
	for p in _popups:
		var pos: Vector2 = p["pos"]
		var txt: String = str(p["text"])
		var col: Color = p["color"]
		var age: float = float(p["age"])
		var dur: float = float(p["duration"])
		var alpha := clampf(1.0 - maxf(0.0, (age - dur * 0.55) / (dur * 0.45)), 0.0, 1.0)
		var fsize := 27 if age < 0.14 else 24
		var draw_col := Color(col.r, col.g, col.b, alpha)
		var out_col := Color(UIStyle.INK.r, UIStyle.INK.g, UIStyle.INK.b, alpha)
		var sz := display_f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
		var origin := Vector2(pos.x - sz.x * 0.5, pos.y)
		_world_overlay.draw_string_outline(display_f, origin, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 8, out_col)
		_world_overlay.draw_string(display_f, origin, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, draw_col)
