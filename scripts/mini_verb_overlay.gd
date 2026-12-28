class_name MiniVerbOverlay
extends Control
## Compact, translucent Cooking Mama-style active mini-verb widget (NEVER fullscreen).
## Anchored near the active station / right-thumb zone so players keep full visibility of
## the kitchen, fires, teammates, and guests.
## Supports:
##   - "chop"    : Rhythm Chop closing ring (tap ACT or ring near sweet zone; forgiving floor)
##   - "skillet" : Hold & Release Sweet-Spot sear gauge (release in golden amber band for Maillard bonus)

signal chop_tapped(is_sweet: bool)
signal sear_hold_changed(holding: bool)
signal sear_released(heat_ratio: float)

const BOLD_FONT_PATH: String = "res://assets/fonts/fredoka_bold.ttf"
const DISPLAY_FONT_PATH: String = "res://assets/fonts/lilitaone_regular.ttf"

const CHOP_BEAT_PERIOD: float = 0.88
const CHOP_SWEET_MIN: float = 0.62
const CHOP_SWEET_MAX: float = 0.90

const SEAR_PASSABLE_MIN: float = 0.44
const SEAR_SWEET_MIN: float = 0.66
const SEAR_SWEET_MAX: float = 0.88

var mode: String = ""  # "", "chop", "skillet"
var station_id: String = ""
var item_name: String = ""
var progress: float = 0.0
var is_holding: bool = false

var _beat_t: float = 0.0
var _flash_text: String = ""
var _flash_color: Color = Color("FFE26A")
var _flash_timer: float = 0.0
var _touch_index: int = -1
var _bold_font: Font
var _display_font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(228.0, 158.0)
	visible = false
	_bold_font = load(BOLD_FONT_PATH) as Font
	_display_font = load(DISPLAY_FONT_PATH) as Font


func is_active() -> bool:
	return visible and not mode.is_empty()


func open_chop(p_station_id: String, p_item_name: String, p_progress: float) -> void:
	if mode != "chop" or station_id != p_station_id:
		_beat_t = 0.15
		_flash_timer = 0.0
	mode = "chop"
	station_id = p_station_id
	item_name = p_item_name
	progress = clampf(p_progress, 0.0, 1.0)
	is_holding = false
	visible = true
	queue_redraw()


func open_skillet(p_station_id: String, p_item_name: String, p_heat: float, p_holding: bool) -> void:
	if mode != "skillet" or station_id != p_station_id:
		_flash_timer = 0.0
	mode = "skillet"
	station_id = p_station_id
	item_name = p_item_name
	progress = clampf(p_heat, 0.0, 1.0)
	is_holding = p_holding
	visible = true
	queue_redraw()


func close_overlay() -> void:
	if is_holding and mode == "skillet":
		is_holding = false
		sear_hold_changed.emit(false)
	mode = ""
	station_id = ""
	_touch_index = -1
	visible = false


func set_anchor_near(screen_pos: Vector2, viewport_size: Vector2) -> void:
	if not visible:
		return
	# Anchor near the active station, biased slightly toward right thumb & clamped out of top bar / joystick
	var target := screen_pos + Vector2(-size.x * 0.5, -size.y - 24.0)
	if target.y < 104.0:
		target.y = screen_pos.y + 26.0
	var max_x := maxf(24.0, viewport_size.x - size.x - 18.0)
	var max_y := maxf(108.0, viewport_size.y - size.y - 230.0)
	target.x = clampf(target.x, 304.0, max_x)
	target.y = clampf(target.y, 106.0, max_y)
	position = position.lerp(target, 0.35) if position.length() > 1.0 else target


func trigger_chop_tap() -> void:
	if mode != "chop":
		return
	var sweet := _beat_t >= CHOP_SWEET_MIN and _beat_t <= CHOP_SWEET_MAX
	if sweet:
		_show_flash("CRISP! ★", UIStyle.LIME)
		_beat_t = 0.0
	else:
		_show_flash("CHOP", UIStyle.PARCHMENT)
	chop_tapped.emit(sweet)
	queue_redraw()


func set_external_sear_hold(holding: bool) -> void:
	if mode != "skillet":
		return
	if is_holding and not holding:
		is_holding = false
		var heat := progress
		if heat >= SEAR_SWEET_MIN and heat <= SEAR_SWEET_MAX:
			_show_flash("MAILLARD ★", Color("FFE26A"))
		elif heat >= SEAR_PASSABLE_MIN and heat < SEAR_SWEET_MIN:
			_show_flash("EARLY", UIStyle.AMBER)
		sear_hold_changed.emit(false)
		sear_released.emit(heat)
	elif not is_holding and holding:
		is_holding = true
		sear_hold_changed.emit(true)
	queue_redraw()


func _show_flash(txt: String, col: Color) -> void:
	_flash_text = txt
	_flash_color = col
	_flash_timer = 0.45


func _process(delta: float) -> void:
	if not visible:
		return
	if mode == "chop":
		_beat_t = fmod(_beat_t + delta / CHOP_BEAT_PERIOD, 1.0)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		var inside := get_global_rect().grow(10.0).has_point(ev.position)
		if ev.pressed and inside:
			if mode == "chop":
				trigger_chop_tap()
			elif mode == "skillet" and _touch_index == -1:
				_touch_index = ev.index
				set_external_sear_hold(true)
		elif not ev.pressed and ev.index == _touch_index:
			_touch_index = -1
			if mode == "skillet":
				set_external_sear_hold(false)


func _gui_input(event: InputEvent) -> void:
	if not visible or _touch_index != -1:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if mode == "chop":
					trigger_chop_tap()
				elif mode == "skillet":
					set_external_sear_hold(true)
				accept_event()
			elif mode == "skillet" and is_holding:
				set_external_sear_hold(false)
				accept_event()


func _draw() -> void:
	if not visible:
		return
	var font := _bold_font if _bold_font != null else ThemeDB.fallback_font
	var disp := _display_font if _display_font != null else font

	# Translucent compact card so player still sees kitchen right behind it
	var card_rect := Rect2(Vector2.ZERO, size)
	draw_rect(card_rect, Color(0.11, 0.08, 0.17, 0.78), true)
	var border_col := UIStyle.LIME if mode == "chop" else Color("FFB84D")
	draw_rect(card_rect, border_col, false, 3.0)

	# Title strip
	var hdr := "RHYTHM CHOP" if mode == "chop" else "SEAR & RELEASE"
	draw_string(disp, Vector2(12.0, 24.0), hdr, HORIZONTAL_ALIGNMENT_LEFT, size.x - 24.0, 18, Color("FFE4A3"))
	draw_string(font, Vector2(12.0, 40.0), item_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 24.0, 12, Color(0.95, 0.90, 0.84, 0.85))

	if mode == "chop":
		_draw_rhythm_chop(font, disp)
	elif mode == "skillet":
		_draw_skillet_sear(font, disp)

	# Quick feedback flash
	if _flash_timer > 0.0 and not _flash_text.is_empty():
		var a := clampf(_flash_timer / 0.35, 0.0, 1.0)
		var col := Color(_flash_color.r, _flash_color.g, _flash_color.b, a)
		draw_string(disp, Vector2(0.0, size.y - 10.0), _flash_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 19, col)


func _draw_rhythm_chop(font: Font, _disp: Font) -> void:
	var center := Vector2(size.x * 0.5, 92.0)
	var sweet_r := 26.0
	var in_sweet := _beat_t >= CHOP_SWEET_MIN and _beat_t <= CHOP_SWEET_MAX

	# Target sweet band (golden-lime)
	draw_circle(center, sweet_r + 6.0, Color(0.72, 0.90, 0.18, 0.24 if in_sweet else 0.12))
	draw_arc(center, sweet_r, 0.0, TAU, 32, UIStyle.LIME if in_sweet else Color("FFD166"), 5.0, true)

	# Closing rhythm beat ring
	var cur_r := lerpf(50.0, 12.0, _beat_t)
	var ring_col := Color("FFF7EB") if not in_sweet else Color("FFE26A")
	draw_arc(center, cur_r, 0.0, TAU, 32, ring_col, 4.5, true)

	# Center tap prompt
	draw_string(font, Vector2(center.x - 36.0, center.y + 5.0), "TAP!", HORIZONTAL_ALIGNMENT_CENTER, 72.0, 15, Color("FFF7EB"))

	# Bottom progress bar
	var bar_bg := Rect2(16.0, size.y - 26.0, size.x - 32.0, 10.0)
	draw_rect(bar_bg, Color(0.22, 0.16, 0.24, 0.9), true)
	draw_rect(Rect2(bar_bg.position, Vector2(bar_bg.size.x * clampf(progress, 0.0, 1.0), bar_bg.size.y)), UIStyle.LIME, true)
	draw_rect(bar_bg, UIStyle.INK, false, 2.0)


func _draw_skillet_sear(font: Font, _disp: Font) -> void:
	var bar := Rect2(16.0, 68.0, size.x - 32.0, 26.0)
	draw_rect(bar, Color(0.20, 0.16, 0.24, 0.92), true)

	# Under/Passable band
	var pass_x := bar.position.x + bar.size.x * SEAR_PASSABLE_MIN
	var sweet_x := bar.position.x + bar.size.x * SEAR_SWEET_MIN
	var hot_x := bar.position.x + bar.size.x * SEAR_SWEET_MAX
	draw_rect(Rect2(pass_x, bar.position.y, sweet_x - pass_x, bar.size.y), Color(0.95, 0.78, 0.42, 0.48), true)

	# Golden Maillard sweet-spot band
	var in_sweet := progress >= SEAR_SWEET_MIN and progress <= SEAR_SWEET_MAX
	var gold_col := Color(1.0, 0.84, 0.22, 0.95 if in_sweet else 0.72)
	draw_rect(Rect2(sweet_x, bar.position.y, hot_x - sweet_x, bar.size.y), gold_col, true)

	# Burn danger zone
	draw_rect(Rect2(hot_x, bar.position.y, bar.position.x + bar.size.x - hot_x, bar.size.y), Color(1.0, 0.30, 0.37, 0.72), true)
	draw_rect(bar, Color("FFF7EB"), false, 2.0)

	# Live heat needle
	var nx := bar.position.x + bar.size.x * clampf(progress, 0.0, 1.0)
	draw_line(Vector2(nx, bar.position.y - 6.0), Vector2(nx, bar.position.y + bar.size.y + 6.0), Color("FFF7EB"), 4.0)
	draw_circle(Vector2(nx, bar.position.y - 7.0), 5.0, Color("FFE26A") if in_sweet else Color("FFF7EB"))

	# Star indicator above sweet band
	var star_x := (sweet_x + hot_x) * 0.5
	draw_string(font, Vector2(star_x - 24.0, bar.position.y - 10.0), "★ GOLD", HORIZONTAL_ALIGNMENT_CENTER, 48.0, 11, Color("FFE26A"))

	# Hold / Release instruction
	var prompt := "RELEASE NOW!" if (is_holding and in_sweet) else ("HOLDING — SEARING..." if is_holding else "HOLD ACT / HERE")
	var pcol := Color("FFE26A") if (is_holding and in_sweet) else Color("FFF7EB")
	draw_string(font, Vector2(12.0, 122.0), prompt, HORIZONTAL_ALIGNMENT_CENTER, size.x - 24.0, 14, pcol)
