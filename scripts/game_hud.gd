class_name GameHUD
extends CanvasLayer
## Touch-first landscape HUD for BETWEEN BITES (2.5D Illustrated Pivot):
## Tappable focusable Order Tickets with ChefBBT stamp badges, Reputation Stars,
## compact ? recipe-strip toggle, Papa Guo comic bark toasts, compact Cooking Mama mini-verb overlay,
## multi-touch DinerJoystick + ACT (tap & hold/release) + THROW + DASH + compact TEST CURSE button.
## ALL non-interactive wrappers/pills strictly use MOUSE_FILTER_IGNORE so touch taps never get swallowed.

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
var _customer_bubbles: Array = [] # [{pos: Vector2, dish_id: String, dish_short: String, accent: Color, ratio: float, stamped: bool}]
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
	var theme_res: Theme = load(THEME_PATH) as Theme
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
		for i: int in range(_popups.size() - 1, -1, -1):
			var p: Dictionary = _popups[i] as Dictionary
			p["age"] = float(p["age"]) + delta
			var cur_pos: Vector2 = p["pos"] as Vector2
			p["pos"] = cur_pos + Vector2(0.0, -52.0 * delta)
			if float(p["age"]) >= float(p["duration"]):
				_popups.remove_at(i)
	if _world_overlay != null:
		_world_overlay.queue_redraw()


func _touch_hits_control(ctrl: Control, touch_pos: Vector2, grow_px: float) -> bool:
	if ctrl == null or not ctrl.visible:
		return false
	var local_pt: Vector2 = ctrl.get_global_transform_with_canvas().affine_inverse() * touch_pos
	return Rect2(Vector2.ZERO, ctrl.size).grow(grow_px).has_point(local_pt)


func _input(event: InputEvent) -> void:
	# Multi-touch right-thumb handler so ACT (tap + hold/release), THROW, and DASH work concurrently with left joystick.
	if not (event is InputEventScreenTouch):
		return
	if _pause_overlay.visible or _summary_overlay.visible:
		return
	var ev: InputEventScreenTouch = event as InputEventScreenTouch
	var now_ms: int = Time.get_ticks_msec()

	if not ev.pressed:
		if ev.index == _interact_touch_idx:
			_interact_touch_idx = -1
			_last_touch_interact_ms = now_ms
			interact_released.emit()
		return

	if _interact_btn != null and not _interact_btn.disabled and _touch_hits_control(_interact_btn, ev.position, 14.0):
		_interact_touch_idx = ev.index
		_last_touch_interact_ms = now_ms
		_pulse_control(_interact_btn)
		interact_pressed.emit()
		return
	if _throw_btn != null and not _throw_btn.disabled and _touch_hits_control(_throw_btn, ev.position, 10.0):
		_last_touch_throw_ms = now_ms
		_pulse_control(_throw_btn)
		throw_pressed.emit()
		return
	if _dash_btn != null and not _dash_btn.disabled and _touch_hits_control(_dash_btn, ev.position, 10.0):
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
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 14)
	_root.add_child(margin)

	var top_row: HBoxContainer = HBoxContainer.new()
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
	var right_row: HBoxContainer = HBoxContainer.new()
	right_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right_row.add_theme_constant_override("separation", 8)
	top_row.add_child(right_row)

	_combo_pill = _make_hud_pill(Color("FF66B3"), UIStyle.INK)
	_combo_pill.visible = false
	_combo_label = _make_hud_label("x2", 19, UIStyle.TEXT_LIGHT, true)
	_combo_pill.add_child(_combo_label)
	right_row.add_child(_combo_pill)

	_stars_pill = _make_hud_pill(Color("2A1E2E"), Color("FFD166"))
	_stars_label = _make_hud_label("★★★★★", 18, Color("FFD166"), false)
	_stars_pill.add_child(_stars_label)
	right_row.add_child(_stars_pill)

	_coins_pill = _make_hud_pill(Color("2A1E2E"), UIStyle.AMBER)
	_coins_label = _make_hud_label("$0", 22, Color("FFE26A"), true)
	_coins_pill.add_child(_coins_label)
	right_row.add_child(_coins_pill)

	_timer_pill = _make_hud_pill(UIStyle.PARCHMENT, UIStyle.INK)
	_timer_label = _make_hud_label("4:00", 23, UIStyle.INK, true)
	_timer_pill.add_child(_timer_label)
	right_row.add_child(_timer_pill)

	# Compact ? Recipe-Strip toggle button (>= 64px height)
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
	_menu_button.custom_minimum_size = Vector2(86, 64)
	UIStyle.style_pill_button(_menu_button, UIStyle.TEAL)
	_menu_button.add_theme_font_size_override("font_size", 18)
	UIStyle.bind_button_bounce(_menu_button)
	_menu_button.pressed.connect(open_pause_menu)
	right_row.add_child(_menu_button)


func _build_recipe_strip() -> void:
	_recipe_strip = _make_hud_pill(Color(0.11, 0.08, 0.16, 0.92), Color("FFE2A8"))
	_recipe_strip.anchor_left = 1.0
	_recipe_strip.anchor_top = 0.0
	_recipe_strip.anchor_right = 1.0
	_recipe_strip.anchor_bottom = 0.0
	_recipe_strip.offset_left = -520.0
	_recipe_strip.offset_top = 84.0
	_recipe_strip.offset_right = -16.0
	_recipe_strip.offset_bottom = 224.0
	_recipe_strip.visible = false
	_recipe_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_recipe_strip)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_recipe_strip.add_child(vbox)

	var hdr: Label = _make_hud_label("QUICK RECIPES  •  STAMP PASS WITH ChefBBT FOR CLEAN ★", 13, Color("FFE26A"), false)
	vbox.add_child(hdr)

	for dish_id: Variant in Recipes.get_all_dish_ids():
		var rec: Dictionary = Recipes.get_recipe(str(dish_id))
		var line: Label = _make_hud_label("• %s:  %s" % [str(rec.get("short", "")), str(rec.get("chain", ""))], 13, UIStyle.TEXT_LIGHT, false)
		vbox.add_child(line)

	var pet_tip: Label = _make_hud_label("• PETS:  ChefBBT = Stamp Pass / THROW on pan (5s lid-slam)   |   J Mini = Extinguish fire / Cure Curse", 12, Color("7AF9FF"), false)
	vbox.add_child(pet_tip)


func _toggle_recipe_strip() -> void:
	if _recipe_strip != null:
		_recipe_strip.visible = not _recipe_strip.visible


func _build_touch_controls() -> void:
	# Left thumb virtual joystick zone (compact bottom-left corner so left baskets stay 100% clear)
	joystick = DinerJoystick.new()
	joystick.name = "DinerJoystick"
	joystick.anchor_left = 0.0
	joystick.anchor_top = 1.0
	joystick.anchor_right = 0.0
	joystick.anchor_bottom = 1.0
	joystick.offset_left = 12.0
	joystick.offset_top = -212.0
	joystick.offset_right = 216.0
	joystick.offset_bottom = -10.0
	_root.add_child(joystick)

	# Compact TEST CURSE button tucked neatly on left edge above joystick (>= 64px height)
	_test_curse_btn = Button.new()
	_test_curse_btn.name = "TestCurseButton"
	_test_curse_btn.text = "TEST CURSE"
	_test_curse_btn.anchor_left = 0.0
	_test_curse_btn.anchor_top = 1.0
	_test_curse_btn.anchor_right = 0.0
	_test_curse_btn.anchor_bottom = 1.0
	_test_curse_btn.offset_left = 14.0
	_test_curse_btn.offset_top = -284.0
	_test_curse_btn.offset_right = 158.0
	_test_curse_btn.offset_bottom = -220.0
	_test_curse_btn.custom_minimum_size = Vector2(144, 64)
	UIStyle.style_pill_button(_test_curse_btn, Color("8B3A9C"))
	_test_curse_btn.add_theme_font_size_override("font_size", 16)
	UIStyle.bind_button_bounce(_test_curse_btn)
	_test_curse_btn.pressed.connect(func() -> void: test_curse_pressed.emit())
	_root.add_child(_test_curse_btn)

	# Right thumb controls container (ACT + THROW + DASH)
	var right_pad: Control = Control.new()
	right_pad.name = "RightThumbPad"
	right_pad.anchor_left = 1.0
	right_pad.anchor_top = 1.0
	right_pad.anchor_right = 1.0
	right_pad.anchor_bottom = 1.0
	right_pad.offset_left = -296.0
	right_pad.offset_top = -246.0
	right_pad.offset_right = -14.0
	right_pad.offset_bottom = -12.0
	right_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(right_pad)

	_held_pill = _make_hud_pill(Color(0.14, 0.10, 0.18, 0.92), Color("FFE2A8"))
	_held_pill.anchor_left = 0.0
	_held_pill.anchor_right = 1.0
	_held_pill.offset_top = 0.0
	_held_pill.offset_bottom = 40.0
	_held_pill.visible = false
	_held_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held_label = _make_hud_label("", 15, UIStyle.TEXT_LIGHT, false)
	_held_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_held_pill.add_child(_held_label)
	right_pad.add_child(_held_pill)

	# Chunky THROW button (>= 64px height)
	_throw_btn = Button.new()
	_throw_btn.name = "ThrowButton"
	_throw_btn.text = "THROW"
	_throw_btn.position = Vector2(12.0, 52.0)
	_throw_btn.size = Vector2(114.0, 72.0)
	_throw_btn.custom_minimum_size = Vector2(114.0, 72.0)
	UIStyle.style_pill_button(_throw_btn, Color("6B5E5A"))
	_throw_btn.add_theme_font_size_override("font_size", 19)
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
	_dash_btn.position = Vector2(12.0, 138.0)
	_dash_btn.size = Vector2(114.0, 80.0)
	_dash_btn.custom_minimum_size = Vector2(114.0, 80.0)
	_dash_btn.clip_contents = true
	UIStyle.style_pill_button(_dash_btn, UIStyle.TEAL)
	_dash_btn.add_theme_font_size_override("font_size", 20)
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
	_interact_btn.position = Vector2(138.0, 86.0)
	_interact_btn.size = Vector2(140.0, 132.0)
	_interact_btn.custom_minimum_size = Vector2(140.0, 132.0)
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
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.anchor_left = 0.5
	_hint_label.anchor_top = 1.0
	_hint_label.anchor_right = 0.5
	_hint_label.anchor_bottom = 1.0
	_hint_label.offset_left = -350.0
	_hint_label.offset_top = -26.0
	_hint_label.offset_right = 350.0
	_hint_label.offset_bottom = -4.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _semibold_font != null:
		_hint_label.add_theme_font_override("font", _semibold_font)
	_hint_label.add_theme_font_size_override("font_size", 12)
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
	_bark_banner = _make_hud_pill(UIStyle.PARCHMENT, UIStyle.INK)
	_bark_banner.anchor_left = 0.5
	_bark_banner.anchor_top = 0.0
	_bark_banner.anchor_right = 0.5
	_bark_banner.anchor_bottom = 0.0
	_bark_banner.offset_left = -290.0
	_bark_banner.offset_top = 92.0
	_bark_banner.offset_right = 290.0
	_bark_banner.offset_bottom = 156.0
	_bark_banner.visible = false
	_bark_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bark_banner)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bark_banner.add_child(hbox)

	var badge: PanelContainer = _make_mini_chip("PAPA GUO", UIStyle.AMBER, UIStyle.TEXT_LIGHT)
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
	_toast_banner.offset_top = 162.0
	_toast_banner.offset_right = 260.0
	_toast_banner.offset_bottom = 212.0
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

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.07, 0.05, 0.12, 0.72)
	_pause_overlay.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 0)
	center.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	card.add_child(vbox)

	var heading: Label = Label.new()
	heading.text = "SHIFT MENU"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.style_title_label(heading, 42)
	heading.add_theme_color_override("font_color", UIStyle.AMBER)
	heading.add_theme_constant_override("outline_size", 8)
	vbox.add_child(heading)

	var resume_btn: Button = Button.new()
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

	var leave_btn: Button = Button.new()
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

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.06, 0.04, 0.12, 0.78)
	_summary_overlay.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_summary_overlay.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	center.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var heading: Label = Label.new()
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

	var stats_panel: PanelContainer = PanelContainer.new()
	var sp_style: StyleBoxFlat = StyleBoxFlat.new()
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

	var btn_row: HBoxContainer = HBoxContainer.new()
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

	var title_btn: Button = Button.new()
	title_btn.text = "TITLE"
	title_btn.custom_minimum_size = Vector2(0, 70)
	title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_pill_button(title_btn, UIStyle.AMBER)
	UIStyle.bind_button_bounce(title_btn)
	title_btn.pressed.connect(func() -> void: leave_requested.emit())
	btn_row.add_child(title_btn)


func _make_hud_pill(bg: Color, border: Color) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(3)
	box.border_width_bottom = 6
	box.set_corner_radius_all(12)
	box.content_margin_left = 12.0
	box.content_margin_top = 6.0
	box.content_margin_right = 12.0
	box.content_margin_bottom = 6.0
	p.add_theme_stylebox_override("panel", box)
	return p


func _make_hud_label(txt: String, font_size: int, col: Color, display: bool) -> Label:
	var lbl: Label = Label.new()
	lbl.text = txt
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	var secs: int = maxi(0, int(ceil(time_left)))
	var mm: int = secs / 60
	var ss: int = secs % 60
	_timer_label.text = "%d:%02d" % [mm, ss]
	_timer_label.add_theme_color_override("font_color", UIStyle.CHERRY if secs <= 20 else UIStyle.INK)

	_coins_label.text = "$%d" % coins
	if coins_changed:
		_pulse_control(_coins_pill)

	var star_txt: String = ""
	for i: int in range(5):
		star_txt += "★" if i < rep_stars else "☆"
	_stars_label.text = star_txt
	_stars_label.add_theme_color_override("font_color", Color("FFD166") if rep_stars >= 3 else UIStyle.CHERRY)

	if combo >= 2:
		_combo_pill.visible = true
		var mult: String = "1.5x" if combo >= 4 else ("1.3x" if combo == 3 else "1.15x")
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
	for order_v: Variant in orders:
		var order: Dictionary = order_v as Dictionary
		sig_parts.append("%d:%s:%d" % [
			int(order.get("id", -1)),
			"1" if bool(order.get("stamped", false)) else "0",
			1 if int(order.get("id", -1)) == focused_id else 0,
		])
	var new_sig: String = ",".join(sig_parts)

	if new_sig == _ticket_sig:
		for order_v: Variant in orders:
			var order: Dictionary = order_v as Dictionary
			var oid: int = int(order.get("id", -1))
			if _ticket_bars.has(oid):
				var bar_fill: ColorRect = _ticket_bars[oid] as ColorRect
				if is_instance_valid(bar_fill):
					var pat: float = float(order.get("patience", 50.0))
					var max_pat: float = maxf(1.0, float(order.get("max_patience", 100.0)))
					var ratio: float = clampf(pat / max_pat, 0.0, 1.0)
					bar_fill.anchor_right = ratio
					bar_fill.color = UIStyle.LIME if ratio > 0.5 else (UIStyle.AMBER if ratio > 0.25 else UIStyle.CHERRY)
		return

	_ticket_sig = new_sig
	_ticket_bars.clear()
	for c: Node in _tickets_row.get_children():
		c.queue_free()

	if orders.is_empty():
		var empty_pill: PanelContainer = _make_hud_pill(Color(0.14, 0.10, 0.20, 0.82), Color("3AF2E6"))
		var lbl: Label = _make_hud_label("Opening the bar — first guest arriving...", 15, UIStyle.TEXT_LIGHT, false)
		empty_pill.add_child(lbl)
		_tickets_row.add_child(empty_pill)
		return

	for order_v: Variant in orders:
		var order: Dictionary = order_v as Dictionary
		var oid: int = int(order.get("id", -1))
		var dish_id: String = str(order.get("dish_id", Recipes.DISH_ASTRO_BURGER))
		var monster_id: String = str(order.get("monster_id", "slime"))
		var stamped: bool = bool(order.get("stamped", false))
		var is_focused: bool = (oid == focused_id)
		var patience: float = float(order.get("patience", 60.0))
		var max_pat: float = maxf(1.0, float(order.get("max_patience", 100.0)))
		var ratio: float = clampf(patience / max_pat, 0.0, 1.0)

		var recipe: Dictionary = Recipes.get_recipe(dish_id)
		var m_spec: Dictionary = MonsterSpriteDB.get_spec(monster_id)
		var accent: Color = recipe.get("accent", UIStyle.AMBER) as Color

		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(194, 0)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		var box: StyleBoxFlat = StyleBoxFlat.new()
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

		var captured_oid: int = oid
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
				ticket_focused.emit(captured_oid)
		)

		var v: VBoxContainer = VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(v)

		var hdr: HBoxContainer = HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 4)
		hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(hdr)

		var title: Label = _make_hud_label(str(recipe.get("short", "DISH")), 15, UIStyle.INK, false)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr.add_child(title)

		var stamp_chip: PanelContainer = _make_mini_chip("★BBT" if stamped else "☐BBT", Color("26A69A") if stamped else Color("D8C5AE"), UIStyle.TEXT_LIGHT if stamped else UIStyle.TEXT_DARK)
		hdr.add_child(stamp_chip)

		var pay: Label = _make_hud_label("$%d" % int(recipe.get("reward", 35)), 14, accent.darkened(0.18), false)
		hdr.add_child(pay)

		var chips_row: HBoxContainer = HBoxContainer.new()
		chips_row.add_theme_constant_override("separation", 4)
		chips_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(chips_row)

		var m_accent: Color = m_spec.get("accent", UIStyle.TEAL) as Color
		var m_badge: PanelContainer = _make_mini_chip(str(m_spec.get("display_name", "Guest")), m_accent)
		chips_row.add_child(m_badge)

		var chips_arr: Array = recipe.get("chips", []) as Array
		for chip: Variant in chips_arr:
			chips_row.add_child(_make_mini_chip(str(chip), Color("E8D5BD"), UIStyle.TEXT_DARK))

		var bar_bg: ColorRect = ColorRect.new()
		bar_bg.custom_minimum_size = Vector2(0, 8)
		bar_bg.color = Color("3B2A26")
		bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(bar_bg)

		var bar_fill: ColorRect = ColorRect.new()
		bar_fill.anchor_right = ratio
		bar_fill.anchor_bottom = 1.0
		bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_fill.color = UIStyle.LIME if ratio > 0.5 else (UIStyle.AMBER if ratio > 0.25 else UIStyle.CHERRY)
		bar_bg.add_child(bar_fill)
		_ticket_bars[oid] = bar_fill

		_tickets_row.add_child(card)


func _make_mini_chip(txt: String, bg: Color, fg: Color = UIStyle.INK) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(6)
	s.content_margin_left = 5.0
	s.content_margin_top = 2.0
	s.content_margin_right = 5.0
	s.content_margin_bottom = 2.0
	p.add_theme_stylebox_override("panel", s)
	var lbl: Label = Label.new()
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

	var coins: int = int(summary.get("coins", 0))
	var served: int = int(summary.get("served", 0))
	var missed: int = int(summary.get("missed", 0))
	var best_combo: int = int(summary.get("best_combo", 0))
	var stars: int = int(summary.get("stars", 5))
	var grounded: bool = bool(summary.get("grounded", false))

	var star_str: String = ""
	for i: int in range(5):
		star_str += "★ " if i < stars else "☆ "
	_summary_stars_label.text = star_str.strip_edges()

	var extra: String = "\nGROUNDED IN THE PANTRY! (0 Stars)" if grounded else ""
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
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2(1.12, 1.12), 0.09)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.14)


func _draw_world_overlay() -> void:
	var font: Font = _bold_font if _bold_font != null else ThemeDB.fallback_font
	var display_f: Font = _display_font if _display_font != null else font

	# 1. Station active cooking/chopping/warning progress rings
	for r_v: Variant in _station_rings:
		var r: Dictionary = r_v as Dictionary
		var pos: Vector2 = r["pos"] as Vector2
		var prog: float = clampf(float(r.get("progress", 0.0)), 0.0, 1.0)
		var phase: String = str(r.get("phase", ""))
		var tag: String = str(r.get("tag", ""))

		if phase != "tag_only":
			var radius: float = 20.0
			_world_overlay.draw_circle(pos, radius + 4.0, Color(0.12, 0.08, 0.12, 0.86))
			_world_overlay.draw_arc(pos, radius, 0.0, TAU, 28, Color(0.30, 0.22, 0.24, 0.9), 5.0, true)

			var ring_col: Color = UIStyle.AMBER
			if phase == "ready":
				ring_col = UIStyle.LIME
			elif phase == "warning" or phase == "burning" or phase == "burnt":
				var flash: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.018)
				ring_col = UIStyle.CHERRY.lerp(Color("FFE26A"), flash * 0.45)

			var sweep: float = TAU * (1.0 if phase == "ready" else prog)
			if sweep > 0.02:
				_world_overlay.draw_arc(pos, radius, -PI * 0.5, -PI * 0.5 + sweep, 28, ring_col, 6.0, true)

		if not tag.is_empty():
			var tw: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var rect: Rect2 = Rect2(pos.x - tw * 0.5 - 7.0, pos.y - 42.0, tw + 14.0, 20.0)
			InkDraw.draw_rrect(_world_overlay, rect, 7.0, Color(0.14, 0.09, 0.11, 0.92), Color("FFE2A8"), 2.0)
			_world_overlay.draw_string(font, Vector2(rect.position.x + 7.0, rect.position.y + 14.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("FFF7EB"))

	# 2. Compact visual Order Bubbles above monsters perched on bottom bar stools
	for b_v: Variant in _customer_bubbles:
		var b: Dictionary = b_v as Dictionary
		var pos: Vector2 = b["pos"] as Vector2
		var dish_id: String = str(b.get("dish_id", Recipes.DISH_ASTRO_BURGER))
		var accent: Color = b.get("accent", UIStyle.AMBER) as Color
		var ratio: float = clampf(float(b.get("ratio", 1.0)), 0.0, 1.0)
		var stamped: bool = bool(b.get("stamped", false))

		var bw: float = 68.0
		var bh: float = 52.0
		var rect: Rect2 = Rect2(pos.x - bw * 0.5, pos.y - bh, bw, bh)
		InkDraw.draw_rrect(_world_overlay, rect, 12.0, UIStyle.PARCHMENT, Color("26A69A") if stamped else UIStyle.INK, 3.2)
		# Illustrated dish silhouette right inside the thought bubble!
		InkDraw.draw_food_kind(_world_overlay, dish_id, Vector2(pos.x, pos.y - 30.0), 0.85, stamped)
		if stamped:
			InkDraw.draw_circle_ink(_world_overlay, Vector2(rect.end.x - 4.0, rect.position.y + 4.0), 9.0, Color("26A69A"), UIStyle.INK, 2.2)
			_world_overlay.draw_string(font, Vector2(rect.end.x - 9.0, rect.position.y + 8.0), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("FFE26A"))

		var bar_rect: Rect2 = Rect2(rect.position.x + 8.0, rect.position.y + bh - 11.0, bw - 16.0, 6.0)
		_world_overlay.draw_rect(bar_rect, Color("3A2824"), true)
		var fill_col: Color = UIStyle.LIME if ratio > 0.5 else (accent if ratio > 0.25 else UIStyle.CHERRY)
		_world_overlay.draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x * ratio, bar_rect.size.y)), fill_col, true)

	# 3. Floating popups
	for p_v: Variant in _popups:
		var p: Dictionary = p_v as Dictionary
		var pos: Vector2 = p["pos"] as Vector2
		var txt: String = str(p["text"])
		var col: Color = p["color"] as Color
		var age: float = float(p["age"])
		var dur: float = float(p["duration"])
		var alpha: float = clampf(1.0 - maxf(0.0, (age - dur * 0.55) / (dur * 0.45)), 0.0, 1.0)
		var fsize: int = 27 if age < 0.14 else 24
		var draw_col: Color = Color(col.r, col.g, col.b, alpha)
		var out_col: Color = Color(UIStyle.INK.r, UIStyle.INK.g, UIStyle.INK.b, alpha)
		var sz: Vector2 = display_f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
		var origin: Vector2 = Vector2(pos.x - sz.x * 0.5, pos.y)
		_world_overlay.draw_string_outline(display_f, origin, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 8, out_col)
		_world_overlay.draw_string(display_f, origin, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, draw_col)
