class_name KitchenStation
extends Node2D
## Stylized 2.5D comic-ink illustrated interactive kitchen station (Y-sorted Node2D).
## ZERO permanent hovering text labels! Stations communicate purely through chunky silhouettes,
## drawn food baskets, glowing stove fireboxes, bubbling stew pots, and recessed Pass pads.
## Shows a glowing gold/cream outline + ONE contextual action pill ONLY when closest in reach.

const BOLD_FONT_PATH: String = "res://assets/fonts/fredoka_bold.ttf"

var station_id: String = ""
var station_type: String = "counter"  # crate, chop, grill, stew, plates, counter, serve, trash, portal, dial, hatch, fridge
var crate_item: String = ""
var display_title: String = ""

var state: Dictionary = {}

var _steam_fx: CPUParticles2D
var _smoke_fx: CPUParticles2D
var _fire_fx: CPUParticles2D
var _glow_sprite: Sprite2D
var _bold_font: Font

var _targeted: bool = false
var _target_action_label: String = ""
var _target_action_color: Color = InkDraw.GOLD_GLOW
var _beacon_active: bool = false
var _anim_t: float = 0.0
var _dial_angle: float = 0.3


func configure(p_id: String, p_type: String, p_title: String, p_pos: Vector2, p_crate_item: String = "") -> void:
	station_id = p_id
	station_type = p_type
	display_title = p_title
	position = p_pos
	crate_item = p_crate_item


func _ready() -> void:
	_bold_font = load(BOLD_FONT_PATH) as Font
	_anim_t = randf() * TAU

	if station_type == "grill" or station_type == "stew":
		_glow_sprite = Sprite2D.new()
		_glow_sprite.texture = InkDraw.create_radial_glow_texture(Color(1.0, 0.48, 0.14, 0.42), 128)
		_glow_sprite.material = InkDraw.get_additive_material()
		_glow_sprite.position = Vector2(0.0, 4.0)
		_glow_sprite.scale = Vector2(0.95, 0.65)
		add_child(_glow_sprite)

		_steam_fx = VFXHelper.create_steam_emitter()
		_steam_fx.position = Vector2(0.0, -32.0)
		_steam_fx.emitting = (station_type == "stew")
		add_child(_steam_fx)

		_smoke_fx = VFXHelper.create_smoke_emitter()
		_smoke_fx.position = Vector2(0.0, -36.0)
		_smoke_fx.emitting = false
		add_child(_smoke_fx)

		_fire_fx = VFXHelper.create_fire_emitter()
		_fire_fx.position = Vector2(0.0, -24.0)
		_fire_fx.emitting = false
		add_child(_fire_fx)

	elif station_type == "portal":
		_glow_sprite = Sprite2D.new()
		_glow_sprite.texture = InkDraw.create_radial_glow_texture(Color(0.24, 0.94, 0.90, 0.46), 128)
		_glow_sprite.material = InkDraw.get_additive_material()
		_glow_sprite.position = Vector2(0.0, -48.0)
		_glow_sprite.scale = Vector2(1.45, 1.35)
		add_child(_glow_sprite)

		var motes: CPUParticles2D = VFXHelper.create_portal_motes_emitter()
		motes.position = Vector2(0.0, -44.0)
		add_child(motes)

	queue_redraw()


func _process(delta: float) -> void:
	_anim_t += delta
	if station_type == "dial":
		_dial_angle += delta * 0.42
	if _glow_sprite != null:
		if station_type == "portal":
			var p: float = 0.5 + 0.5 * sin(_anim_t * 2.1)
			_glow_sprite.modulate = Color(0.24, 0.95, 0.90, 0.85).lerp(Color(1.0, 0.42, 0.80, 0.85), p * 0.45)
		else:
			var flicker: float = 0.88 + sin(_anim_t * 7.4) * 0.10
			_glow_sprite.scale = Vector2(0.95 * flicker, 0.65 * flicker)

	if _targeted or _beacon_active or station_type in ["portal", "dial", "grill", "stew"]:
		queue_redraw()


func jolt_dial() -> void:
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_dial_angle", _dial_angle + 2.2, 0.55)


func set_targeted(enabled: bool, action_label: String = "", action_color: Color = InkDraw.GOLD_GLOW) -> void:
	_targeted = enabled
	_target_action_label = action_label
	_target_action_color = action_color
	queue_redraw()


func set_beacon_active(enabled: bool) -> void:
	if _beacon_active != enabled:
		_beacon_active = enabled
		queue_redraw()


func get_world_ui_anchor() -> Vector2:
	if station_type == "portal" or station_type == "fridge":
		return global_position + Vector2(0.0, -96.0)
	return global_position + Vector2(0.0, -64.0)


func apply_state(new_state: Dictionary) -> void:
	state = new_state.duplicate(true)
	var phase: String = str(state.get("phase", "idle"))

	if _steam_fx != null and _smoke_fx != null:
		_steam_fx.emitting = (phase == "cooking" or phase == "ready" or (station_type == "stew" and phase == "idle"))
		_smoke_fx.emitting = (phase == "warning" or phase == "burning" or phase == "burnt")
	if _fire_fx != null:
		_fire_fx.emitting = (phase == "burning" or phase == "burnt")
	queue_redraw()


func _get_halo_rect() -> Rect2:
	match station_type:
		"fridge":
			return Rect2(-40.0, -96.0, 80.0, 108.0)
		"portal":
			return Rect2(-56.0, -104.0, 112.0, 112.0)
		"hatch":
			return Rect2(-38.0, -68.0, 76.0, 80.0)
		"dial":
			return Rect2(-36.0, -78.0, 72.0, 90.0)
		"crate":
			return Rect2(-32.0, -34.0, 64.0, 50.0)
		"trash":
			return Rect2(-30.0, -48.0, 60.0, 64.0)
		"grill", "stew":
			return Rect2(-38.0, -44.0, 76.0, 66.0)
		_:
			return Rect2(-46.0, -44.0, 92.0, 66.0)


func _draw() -> void:
	# 1. Target outline glow behind station ONLY when closest in reach
	if _targeted:
		InkDraw.draw_target_halo(self, _get_halo_rect(), 14.0, _anim_t, InkDraw.GOLD_GLOW)

	var custom_tex: Texture2D = ArtLoader.get_custom_texture("station_" + station_id)
	if custom_tex == null:
		custom_tex = ArtLoader.get_custom_texture("station_" + station_type)

	if custom_tex != null:
		var hr: Rect2 = _get_halo_rect()
		draw_texture_rect(custom_tex, hr, false)
	else:
		match station_type:
			"fridge":
				_draw_mini_fridge()
			"hatch":
				_draw_drop_hatch()
			"portal":
				_draw_freight_portal()
			"dial":
				_draw_portal_dial()
			"crate":
				_draw_ingredient_basket()
			"chop":
				_draw_chop_station()
			"counter":
				if station_id == "prep_sink":
					_draw_sink_station()
				else:
					_draw_plating_station()
			"serve":
				_draw_pass_slot()
			"plates":
				_draw_plate_stack_station()
			"grill":
				_draw_skillet_stove()
			"stew":
				_draw_stew_stove()
			"trash":
				_draw_trash_barrel()

	# 2. Render dynamic item sitting on station
	_draw_station_item()

	# 3. ChefBBT lid-slam cool cyan shield ring when burn_paused > 0
	var burn_paused: float = float(state.get("burn_paused", 0.0))
	if burn_paused > 0.05:
		InkDraw.draw_ellipse_filled(self, Vector2(0.0, -24.0), 26.0, 15.0, Color(0.22, 0.96, 0.91, 0.28), InkDraw.PORTAL_TEAL, 3.6)

	# 4. Next-step bobbing golden arrow beacon (no text clutter!)
	if _beacon_active:
		var beacon_y: float = -102.0 if station_type in ["portal", "fridge"] else -66.0
		InkDraw.draw_beacon_arrow(self, Vector2(0.0, beacon_y), _anim_t)

	# 5. ONE tiny contextual action pill ONLY on the single closest target in reach
	if _targeted and not _target_action_label.is_empty():
		var pill_y: float = -104.0 if station_type in ["portal", "fridge"] else -56.0
		InkDraw.draw_action_pill(self, Vector2(0.0, pill_y), _target_action_label, _target_action_color, _bold_font)


func _draw_station_item() -> void:
	if station_type == "stew":
		var phase: String = str(state.get("phase", "idle"))
		if phase == "burnt":
			InkDraw.draw_food_kind(self, Recipes.ITEM_BURNT, Vector2(0.0, -28.0), 1.0)
		return
	var item: Dictionary = state.get("item", {})
	if Recipes.is_empty_item(item):
		return
	var y_off: float = -24.0 if station_type == "grill" else -26.0
	InkDraw.draw_food_item(self, item, Vector2(0.0, y_off), 1.08)


func _draw_mini_fridge() -> void:
	InkDraw.draw_contact_shadow(self, Vector2(0.0, 10.0), 38.0, 12.0, 0.36)
	# Retro rounded mint-cream fridge body
	InkDraw.draw_rrect(self, Rect2(-36.0, -92.0, 72.0, 98.0), 16.0, Color("BCE3CE"), InkDraw.INK, 4.0)
	# Top warm bevel sheen
	InkDraw.draw_rrect(self, Rect2(-31.0, -87.0, 62.0, 14.0), 8.0, Color("E3F7EC"), Color(0, 0, 0, 0), 0.0)
	# Freezer / fridge door split seam
	draw_line(Vector2(-34.0, -52.0), Vector2(34.0, -52.0), InkDraw.INK, 3.2, true)
	# Chunky chrome/brass handles
	InkDraw.draw_rrect(self, Rect2(18.0, -78.0, 8.0, 18.0), 3.0, InkDraw.BRASS_HI, InkDraw.INK, 2.5)
	InkDraw.draw_rrect(self, Rect2(18.0, -40.0, 8.0, 26.0), 3.0, InkDraw.BRASS_HI, InkDraw.INK, 2.5)
	# Tiny colorful sticky notes taped on the door!
	InkDraw.draw_rrect(self, Rect2(-24.0, -40.0, 15.0, 14.0), 2.0, Color("FFE26A"), InkDraw.INK, 2.0)
	InkDraw.draw_rrect(self, Rect2(-4.0, -34.0, 14.0, 13.0), 2.0, Color("FF8FB1"), InkDraw.INK, 2.0)
	InkDraw.draw_rrect(self, Rect2(-20.0, -76.0, 14.0, 12.0), 2.0, Color("8AE8E0"), InkDraw.INK, 2.0)
	# Little snowflake emblem on freezer
	draw_circle(Vector2(-2.0, -70.0), 3.5, Color("66A896"))


func _draw_drop_hatch() -> void:
	InkDraw.draw_contact_shadow(self, Vector2(0.0, 10.0), 34.0, 11.0, 0.34)
	# Copper pneumatic chute pipe going into back wall
	InkDraw.draw_rrect(self, Rect2(-22.0, -96.0, 44.0, 56.0), 6.0, InkDraw.COPPER, InkDraw.INK, 3.8)
	InkDraw.draw_rrect(self, Rect2(-14.0, -94.0, 10.0, 50.0), 4.0, InkDraw.COPPER_HI, Color(0, 0, 0, 0), 0.0)
	# Duct tape patch wrap
	InkDraw.draw_rrect(self, Rect2(-24.0, -76.0, 48.0, 11.0), 2.0, Color("B5B0A8"), InkDraw.INK, 2.4)
	# Receiving chute hopper + brass collar
	InkDraw.draw_rrect(self, Rect2(-34.0, -44.0, 68.0, 52.0), 10.0, Color("8C4C2B"), InkDraw.INK, 3.8)
	InkDraw.draw_rrect(self, Rect2(-26.0, -36.0, 52.0, 28.0), 8.0, Color("291815"), InkDraw.INK, 3.0)
	# Glowing amber indicator lamp on rim
	InkDraw.draw_circle_ink(self, Vector2(0.0, -45.0), 6.0, Color("FFB84D"), InkDraw.INK, 2.4)
	InkDraw.draw_brass_rivets(self, [Vector2(-26.0, 0.0), Vector2(26.0, 0.0)], 2.6)


func _draw_freight_portal() -> void:
	InkDraw.draw_contact_shadow(self, Vector2(0.0, 10.0), 54.0, 14.0, 0.38)
	var center: Vector2 = Vector2(0.0, -46.0)
	# Heavy brass-bolted weathered wooden arch frame
	InkDraw.draw_circle_ink(self, center, 52.0, InkDraw.WOOD_DARK, InkDraw.INK, 4.4)
	InkDraw.draw_circle_ink(self, center, 44.0, InkDraw.BRASS_DARK, InkDraw.INK, 3.2)
	# Deep cosmic vortex core
	InkDraw.draw_circle_ink(self, center, 38.0, Color("1A1230"), InkDraw.INK, 3.0)
	# Animated concentric teal & magenta swirling vortex arcs
	for i: int in range(3):
		var r: float = 32.0 - float(i) * 9.0
		var a0: float = _anim_t * (1.5 if i % 2 == 0 else -2.2) + float(i) * 1.4
		var col: Color = InkDraw.PORTAL_TEAL if i % 2 == 0 else InkDraw.PORTAL_MAG
		draw_arc(center, r, a0, a0 + PI * 1.35, 22, col, 4.5 - float(i) * 0.6, true)
		draw_arc(center, r, a0 + PI * 1.55, a0 + PI * 1.85, 8, InkDraw.GOLD_GLOW, 3.0, true)
	draw_circle(center, 8.5, Color(0.55, 0.98, 0.95, 0.72))
	# Brass frame bolts around rim
	var bolts: Array[Vector2] = []
	for b: int in range(8):
		var ang: float = float(b) * (TAU / 8.0)
		bolts.append(center + Vector2(cos(ang) * 47.0, sin(ang) * 47.0))
	InkDraw.draw_brass_rivets(self, bolts, 3.0)
	# Timber threshold step
	InkDraw.draw_rrect(self, Rect2(-52.0, -4.0, 104.0, 16.0), 6.0, InkDraw.WOOD_MID, InkDraw.INK, 3.6)


func _draw_portal_dial() -> void:
	InkDraw.draw_contact_shadow(self, Vector2(0.0, 10.0), 30.0, 11.0, 0.34)
	# Chunky timber & brass pedestal
	InkDraw.draw_rrect(self, Rect2(-24.0, -44.0, 48.0, 52.0), 8.0, InkDraw.WOOD_MID, InkDraw.INK, 3.6)
	InkDraw.draw_brass_rivets(self, [Vector2(-16.0, -34.0), Vector2(16.0, -34.0), Vector2(-16.0, 0.0), Vector2(16.0, 0.0)], 2.4)
	# Painted brass wheel with 4 biome wedges
	var wc: Vector2 = Vector2(0.0, -56.0)
	InkDraw.draw_circle_ink(self, wc, 27.0, InkDraw.BRASS, InkDraw.INK, 3.8)
	var wedge_cols: Array[Color] = [Color("648E48"), Color("49B6C4"), Color("D8743A"), Color("6D488E")]
	for wi: int in range(4):
		var a0: float = _dial_angle + float(wi) * PI * 0.5
		var pts: PackedVector2Array = PackedVector2Array([wc])
		for s: int in range(7):
			var a: float = a0 + (PI * 0.5) * (float(s) / 6.0)
			pts.append(wc + Vector2(cos(a) * 21.0, sin(a) * 21.0))
		draw_colored_polygon(pts, wedge_cols[wi])
	draw_arc(wc, 21.0, 0.0, TAU, 24, InkDraw.INK, 2.4, true)
	# Brass pointer needle & center knob
	var tip: Vector2 = wc + Vector2(cos(_dial_angle - PI * 0.5), sin(_dial_angle - PI * 0.5)) * 20.0
	draw_line(wc, tip, InkDraw.INK, 6.0, true)
	draw_line(wc, tip, InkDraw.CREAM, 3.0, true)
	InkDraw.draw_circle_ink(self, wc, 6.0, InkDraw.BRASS_HI, InkDraw.INK, 2.5)


func _draw_ingredient_basket() -> void:
	InkDraw.draw_contact_shadow(self, Vector2(0.0, 12.0), 30.0, 11.0, 0.34)
	# Weathered woven/slatted wooden crate basket with visible 3/4 vertical front face
	InkDraw.draw_rrect(self, Rect2(-28.0, -20.0, 56.0, 32.0), 7.0, Color("99643D"), InkDraw.INK, 3.6)
	# Front wood plank seams
	draw_line(Vector2(-26.0, -4.0), Vector2(26.0, -4.0), InkDraw.INK, 2.4, true)
	draw_line(Vector2(-26.0, 4.0), Vector2(26.0, 4.0), InkDraw.INK, 2.2, true)
	# Warm wooden lip rim
	InkDraw.draw_rrect(self, Rect2(-30.0, -28.0, 60.0, 18.0), 6.0, Color("7B4D2E"), InkDraw.INK, 3.4)
	InkDraw.draw_rrect(self, Rect2(-25.0, -25.0, 50.0, 12.0), 4.0, Color("422719"), Color(0, 0, 0, 0), 0.0)
	# Overflowing unmistakable bright drawn food silhouettes inside basket!
	if not crate_item.is_empty():
		InkDraw.draw_food_kind(self, crate_item, Vector2(-10.0, -20.0), 0.78)
		InkDraw.draw_food_kind(self, crate_item, Vector2(10.0, -20.0), 0.78)
		InkDraw.draw_food_kind(self, crate_item, Vector2(0.0, -26.0), 0.92)


func _draw_counter_base(w: float, top_col: Color, front_col: Color, brass_lip: bool = true) -> void:
	var hw: float = w * 0.5
	InkDraw.draw_contact_shadow(self, Vector2(0.0, 16.0), hw + 4.0, 12.0, 0.32)
	# Vertical chunky 3/4 front face
	InkDraw.draw_rrect(self, Rect2(-hw, -16.0, w, 34.0), 7.0, front_col, InkDraw.INK, 3.6)
	# Recessed wood cabinet panel + brass drawer pull
	InkDraw.draw_rrect(self, Rect2(-hw + 8.0, -8.0, w - 16.0, 20.0), 4.0, front_col.darkened(0.14), InkDraw.INK, 2.2)
	InkDraw.draw_rrect(self, Rect2(-10.0, -2.0, 20.0, 5.5), 2.5, InkDraw.BRASS, InkDraw.INK, 1.8)
	# Tabletop surface
	InkDraw.draw_rrect(self, Rect2(-hw - 2.0, -38.0, w + 4.0, 26.0), 7.0, top_col, InkDraw.INK, 3.6)
	# Warm top edge highlight
	draw_line(Vector2(-hw + 6.0, -34.0), Vector2(hw - 6.0, -34.0), Color(1.0, 0.96, 0.88, 0.32), 2.5, true)
	if brass_lip:
		InkDraw.draw_rrect(self, Rect2(-hw - 2.0, -16.0, w + 4.0, 6.0), 2.0, InkDraw.BRASS, InkDraw.INK, 2.2)


func _draw_sink_station() -> void:
	_draw_counter_base(76.0, Color("B5865E"), Color("6D442B"), false)
	# Deep porcelain/stone basin
	InkDraw.draw_rrect(self, Rect2(-24.0, -34.0, 48.0, 18.0), 5.0, Color("6B9AA8"), InkDraw.INK, 3.0)
	InkDraw.draw_rrect(self, Rect2(-20.0, -31.0, 40.0, 12.0), 4.0, Color("9AD0DB"), Color(0, 0, 0, 0), 0.0)
	# Curved brass gooseneck faucet
	draw_arc(Vector2(0.0, -36.0), 10.0, PI, TAU, 12, InkDraw.INK, 6.5, true)
	draw_arc(Vector2(0.0, -36.0), 10.0, PI, TAU, 12, InkDraw.BRASS_HI, 3.2, true)


func _draw_chop_station() -> void:
	var w: float = 78.0 if station_id == "chop_1" else 90.0
	_draw_counter_base(w, Color("B8885C"), Color("6E452C"), station_id != "chop_1")
	# Chunky butcher-block cutting board
	InkDraw.draw_rrect(self, Rect2(-26.0, -34.0, 52.0, 18.0), 4.0, Color("E5BE8A"), InkDraw.INK, 3.0)
	draw_line(Vector2(-16.0, -32.0), Vector2(-16.0, -18.0), Color("C69A66"), 2.0, true)
	draw_line(Vector2(0.0, -32.0), Vector2(0.0, -18.0), Color("C69A66"), 2.0, true)
	draw_line(Vector2(14.0, -32.0), Vector2(14.0, -18.0), Color("C69A66"), 2.0, true)
	# Little chef knife / cleaver resting on right side of board
	InkDraw.draw_rrect(self, Rect2(14.0, -31.0, 11.0, 8.0), 2.0, Color("CFD8DE"), InkDraw.INK, 2.2)
	InkDraw.draw_rrect(self, Rect2(24.0, -29.0, 8.0, 4.5), 1.5, InkDraw.WOOD_DARK, InkDraw.INK, 2.0)


func _draw_plating_station() -> void:
	_draw_counter_base(96.0, Color("C29264"), Color("6E452C"), true)
	# Cozy ketchup & mustard bottles tucked on front corner
	InkDraw.draw_rrect(self, Rect2(-36.0, -44.0, 9.0, 16.0), 3.0, Color("E53935"), InkDraw.INK, 2.2)
	InkDraw.draw_rrect(self, Rect2(-24.0, -42.0, 9.0, 14.0), 3.0, Color("F2B63D"), InkDraw.INK, 2.2)


func _draw_pass_slot() -> void:
	_draw_counter_base(100.0, Color("C7986A"), Color("6E452C"), true)
	# Warm recessed brass-rimmed Pass plate pad (2-plate Pass cap visual!)
	InkDraw.draw_ellipse_filled(self, Vector2(0.0, -26.0), 26.0, 12.0, Color("5A3826"), InkDraw.BRASS, 3.0)
	InkDraw.draw_ellipse_filled(self, Vector2(0.0, -26.0), 20.0, 9.0, Color("3F251A"), InkDraw.INK, 1.8)
	# Subtle teal/amber ready light pip on front brass lip
	var has_item: bool = not Recipes.is_empty_item(state.get("item", {}))
	InkDraw.draw_circle_ink(self, Vector2(0.0, -13.0), 4.2, InkDraw.PORTAL_TEAL if has_item else InkDraw.GOLD_GLOW, InkDraw.INK, 1.8)


func _draw_plate_stack_station() -> void:
	_draw_counter_base(92.0, Color("BE8F62"), Color("6E452C"), true)
	# Tall tidy stack of glossy ceramic plates!
	for i: int in range(4):
		var py: float = -22.0 - float(i) * 5.0
		InkDraw.draw_ellipse_filled(self, Vector2(0.0, py), 21.0, 10.5, Color("F6EFE3"), InkDraw.INK, 2.8)
		InkDraw.draw_ellipse_filled(self, Vector2(0.0, py), 14.0, 6.5, Color("E3D6C3"))


func _draw_skillet_stove() -> void:
	InkDraw.draw_contact_shadow(self, Vector2(0.0, 16.0), 38.0, 12.0, 0.36)
	# Cast-iron & brass hearth stove body with glowing firebox grate underneath!
	InkDraw.draw_rrect(self, Rect2(-34.0, -16.0, 68.0, 34.0), 7.0, Color("43353A"), InkDraw.INK, 3.8)
	# Glowing coal firebox window
	var ember_pulse: float = 0.5 + 0.5 * sin(_anim_t * 6.5)
	var coal_col: Color = Color("FF5A24").lerp(Color("FFD147"), ember_pulse * 0.45)
	InkDraw.draw_rrect(self, Rect2(-22.0, -6.0, 44.0, 16.0), 4.0, coal_col, InkDraw.INK, 2.8)
	# Cast-iron grate bars across glowing coals
	for gx: float in [-12.0, -4.0, 4.0, 12.0]:
		draw_line(Vector2(gx, -6.0), Vector2(gx, 10.0), InkDraw.INK, 2.8, true)
	# Brass stove trim + top hearth surface
	InkDraw.draw_rrect(self, Rect2(-36.0, -38.0, 72.0, 24.0), 7.0, Color("56464C"), InkDraw.INK, 3.6)
	InkDraw.draw_rrect(self, Rect2(-36.0, -16.0, 72.0, 5.0), 2.0, InkDraw.BRASS, InkDraw.INK, 2.0)
	# Heavy cast-iron skillet + brass handle
	draw_line(Vector2(-20.0, -26.0), Vector2(-36.0, -24.0), InkDraw.INK, 9.0, true)
	draw_line(Vector2(-20.0, -26.0), Vector2(-35.0, -24.0), InkDraw.BRASS, 4.5, true)
	InkDraw.draw_ellipse_filled(self, Vector2(4.0, -26.0), 23.0, 13.0, Color("2B2428"), InkDraw.INK, 3.6)
	InkDraw.draw_ellipse_filled(self, Vector2(4.0, -27.0), 17.5, 9.5, Color("3C3238"), Color("63545C"), 1.6)


func _draw_stew_stove() -> void:
	InkDraw.draw_contact_shadow(self, Vector2(0.0, 16.0), 38.0, 12.0, 0.36)
	# Stove hearth base + glowing embers
	InkDraw.draw_rrect(self, Rect2(-34.0, -16.0, 68.0, 34.0), 7.0, Color("43353A"), InkDraw.INK, 3.8)
	var ember_pulse: float = 0.5 + 0.5 * sin(_anim_t * 5.8 + 1.2)
	InkDraw.draw_rrect(self, Rect2(-20.0, -6.0, 40.0, 15.0), 4.0, Color("FF6B2B").lerp(Color("FFD147"), ember_pulse * 0.4), InkDraw.INK, 2.6)
	InkDraw.draw_rrect(self, Rect2(-36.0, -36.0, 72.0, 22.0), 7.0, Color("56464C"), InkDraw.INK, 3.6)

	# Big chunky copper/iron bubbling stew pot!
	var phase: String = str(state.get("phase", "idle"))
	var parts: Array = state.get("stew_parts", [])
	var has_stew: bool = (phase in ["cooking", "ready", "warning", "burning", "burnt"]) or not parts.is_empty()
	InkDraw.draw_rrect(self, Rect2(-24.0, -48.0, 48.0, 26.0), 10.0, Color("54434B"), InkDraw.INK, 3.6)
	# Brass side handles
	draw_arc(Vector2(-25.0, -37.0), 6.0, PI * 0.5, PI * 1.5, 10, InkDraw.INK, 5.5, true)
	draw_arc(Vector2(-25.0, -37.0), 6.0, PI * 0.5, PI * 1.5, 10, InkDraw.BRASS, 2.5, true)
	draw_arc(Vector2(25.0, -37.0), 6.0, -PI * 0.5, PI * 0.5, 10, InkDraw.INK, 5.5, true)
	draw_arc(Vector2(25.0, -37.0), 6.0, -PI * 0.5, PI * 0.5, 10, InkDraw.BRASS, 2.5, true)
	# Pot rim + broth surface
	var broth_col: Color = Color("362834")
	if phase == "burnt":
		broth_col = Color("1E181C")
	elif has_stew:
		broth_col = Color("D94A8C")
	InkDraw.draw_ellipse_filled(self, Vector2(0.0, -46.0), 23.0, 10.5, InkDraw.BRASS, InkDraw.INK, 3.2)
	InkDraw.draw_ellipse_filled(self, Vector2(0.0, -46.0), 18.5, 8.0, broth_col, InkDraw.INK, 2.0)
	# Bubbling highlights!
	if has_stew and phase != "burnt":
		var b1: float = 2.0 + absf(sin(_anim_t * 4.5)) * 2.5
		var b2: float = 2.0 + absf(cos(_anim_t * 5.2)) * 2.2
		draw_circle(Vector2(-6.0, -46.5), b1, Color("FF96C5"))
		draw_circle(Vector2(6.5, -45.0), b2, Color("FFD166"))


func _draw_trash_barrel() -> void:
	InkDraw.draw_contact_shadow(self, Vector2(0.0, 12.0), 26.0, 10.0, 0.36)
	# Weathered oak trash barrel with iron hoops & red rim accent
	InkDraw.draw_rrect(self, Rect2(-24.0, -36.0, 48.0, 48.0), 12.0, Color("6B442E"), InkDraw.INK, 3.8)
	# Iron bands
	InkDraw.draw_rrect(self, Rect2(-25.0, -24.0, 50.0, 7.0), 2.0, Color("4A4246"), InkDraw.INK, 2.4)
	InkDraw.draw_rrect(self, Rect2(-25.0, -6.0, 50.0, 7.0), 2.0, Color("4A4246"), InkDraw.INK, 2.4)
	# Dark open top with crimson rim so players spot trash instantaneously
	InkDraw.draw_ellipse_filled(self, Vector2(0.0, -34.0), 24.0, 11.0, Color("C94452"), InkDraw.INK, 3.4)
	InkDraw.draw_ellipse_filled(self, Vector2(0.0, -34.0), 17.5, 7.5, Color("231718"), InkDraw.INK, 2.0)
