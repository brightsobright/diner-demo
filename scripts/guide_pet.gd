class_name GuidePet
extends Node2D
## Expressive 2.5D comic-ink illustrated Pet-Like Kitchen Guides (Y-sorted Node2D).
## - ChefBBT: teal & cream dumpling-bear / egg-sprite with oversized lopsided chef toque + rolling pin
## - J Mini:  floating glowing cyan lantern-puff / eyeball tadpole with tiny stubby ears
## ZERO permanent floating name tags; shows chunky glowing gold/cream outline + ONE contextual
## action pill ONLY when this pet is the closest interactable target in reach.

const PET_CHEFBBT: String = "chefbbt"
const PET_J_MINI: String = "j_mini"

const CHEFBBT_PEDESTAL: Vector2 = Vector2(445.0, 340.0)
const J_MINI_PEDESTAL: Vector2 = Vector2(815.0, 340.0)
const BOLD_FONT_PATH: String = "res://assets/fonts/fredoka_bold.ttf"

var pet_id: String = PET_CHEFBBT
var display_name: String = "ChefBBT"
var pedestal_pos: Vector2 = CHEFBBT_PEDESTAL
var showcase_mode: bool = false

var state: String = "pedestal"  # pedestal, carried, flying, resting, sooty, singed
var mood: String = "ready"      # ready, carried, flying, sooty, singed, happy

var _pedestal_node: Node2D
var _creature_node: Node2D
var _glow_sprite: Sprite2D
var _smoke_fx: CPUParticles2D
var _bold_font: Font

var _bob_time: float = 0.0
var _targeted: bool = false
var _target_action_label: String = "GRAB"
var _is_arcing: bool = false
var _arc_tween: Tween
var _pop_tween: Tween
var _creature_scale: Vector2 = Vector2.ONE
var _creature_rot: float = 0.0
var _target_world_pos: Vector2 = Vector2.ZERO


func configure(p_pet_id: String, p_pedestal_pos: Vector2, p_showcase: bool = false) -> void:
	pet_id = p_pet_id
	pedestal_pos = p_pedestal_pos
	showcase_mode = p_showcase
	display_name = "ChefBBT" if pet_id == PET_CHEFBBT else "J Mini"
	position = pedestal_pos
	_target_world_pos = pedestal_pos


func _ready() -> void:
	_bob_time = 0.0 if pet_id == PET_CHEFBBT else 1.85
	_bold_font = load(BOLD_FONT_PATH) as Font

	_pedestal_node = Node2D.new()
	_pedestal_node.name = "Pedestal"
	_pedestal_node.draw.connect(_draw_pedestal)
	add_child(_pedestal_node)

	_creature_node = Node2D.new()
	_creature_node.name = "Creature"
	_creature_node.z_index = 2
	_creature_node.draw.connect(_draw_creature)
	add_child(_creature_node)

	if pet_id == PET_J_MINI:
		_glow_sprite = Sprite2D.new()
		_glow_sprite.texture = InkDraw.create_radial_glow_texture(Color(0.24, 0.96, 0.92, 0.42), 128)
		_glow_sprite.material = InkDraw.get_additive_material()
		_glow_sprite.position = Vector2(0.0, -34.0)
		_glow_sprite.scale = Vector2(0.85, 0.85)
		_creature_node.add_child(_glow_sprite)

	_smoke_fx = VFXHelper.create_smoke_emitter()
	_smoke_fx.amount = 6
	_smoke_fx.scale_amount_min = 0.35
	_smoke_fx.scale_amount_max = 0.78
	_smoke_fx.position = Vector2(0.0, -40.0)
	_smoke_fx.emitting = false
	_creature_node.add_child(_smoke_fx)

	_apply_mood("ready")


func _process(delta: float) -> void:
	_bob_time += delta

	if _creature_node != null:
		if not _is_arcing:
			var desired_local: Vector2 = _target_world_pos - global_position
			_creature_node.position = _creature_node.position.lerp(desired_local, clampf(delta * 18.0, 0.0, 1.0))
		if _glow_sprite != null:
			var gp: float = 0.82 + sin(_bob_time * 4.2) * 0.10
			_glow_sprite.scale = Vector2(gp, gp)
			_glow_sprite.visible = (mood != "singed")
		_creature_node.queue_redraw()
	if _pedestal_node != null:
		_pedestal_node.queue_redraw()


func get_creature_world_pos() -> Vector2:
	if _creature_node != null:
		return _creature_node.global_position
	return global_position


func set_targeted(enabled: bool, action_label: String = "GRAB") -> void:
	_targeted = enabled
	_target_action_label = action_label
	if _creature_node != null:
		_creature_node.queue_redraw()


func set_carried_by(carry_world_pos: Vector2) -> void:
	state = "carried"
	_is_arcing = false
	_target_world_pos = carry_world_pos
	_creature_rot = 0.0
	_apply_mood("carried")


func sync_world_state(new_state: String, new_mood: String, world_pos: Vector2) -> void:
	var prev_state: String = state
	state = new_state
	_apply_mood(new_mood)
	if state == "pedestal":
		_is_arcing = false
		_creature_rot = 0.0
		_target_world_pos = pedestal_pos
		if prev_state != "pedestal":
			play_pop(Vector2(1.24, 0.78))
	elif state != "flying":
		_target_world_pos = world_pos


func play_arc_throw(from_world: Vector2, to_world: Vector2, peak_height: float = 115.0, duration: float = 0.40) -> void:
	if _creature_node == null:
		return
	if _arc_tween != null and _arc_tween.is_running():
		_arc_tween.kill()
	state = "flying"
	_is_arcing = true
	_apply_mood("flying")

	var start_local: Vector2 = from_world - global_position
	var end_local: Vector2 = to_world - global_position
	var mid_local: Vector2 = (start_local + end_local) * 0.5 + Vector2(0.0, -peak_height)
	_creature_node.position = start_local
	_target_world_pos = to_world

	_arc_tween = create_tween()
	_arc_tween.tween_method(func(t: float) -> void:
		if _creature_node == null:
			return
		var inv: float = 1.0 - t
		var p: Vector2 = inv * inv * start_local + 2.0 * inv * t * mid_local + t * t * end_local
		_creature_node.position = p
		_creature_rot = t * TAU
	, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_arc_tween.tween_callback(func() -> void:
		_is_arcing = false
		_creature_rot = 0.0
		play_pop(Vector2(1.28, 0.72))
	)


func play_pop(peak: Vector2 = Vector2(1.22, 0.80)) -> void:
	if _pop_tween != null and _pop_tween.is_running():
		_pop_tween.kill()
	_creature_scale = peak
	_pop_tween = create_tween()
	_pop_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_tween.tween_property(self, "_creature_scale", Vector2.ONE, 0.22)


func _apply_mood(new_mood: String) -> void:
	mood = new_mood
	if _smoke_fx != null:
		_smoke_fx.emitting = (mood == "sooty" or mood == "singed")


func _draw_pedestal() -> void:
	var accent: Color = Color("26A69A") if pet_id == PET_CHEFBBT else Color("3AF2E6")
	# Soft shadow under pedestal
	InkDraw.draw_contact_shadow(_pedestal_node, Vector2(0.0, 6.0), 30.0, 14.0, 0.34)
	# Wooden pedestal drum body
	InkDraw.draw_ellipse_filled(_pedestal_node, Vector2(0.0, 4.0), 27.0, 13.0, InkDraw.WOOD_DARK, InkDraw.INK, 3.2)
	InkDraw.draw_rrect(_pedestal_node, Rect2(-26.0, -8.0, 52.0, 13.0), 5.0, InkDraw.WOOD_MID, InkDraw.INK, 3.0)
	# Brass rim
	InkDraw.draw_ellipse_filled(_pedestal_node, Vector2(0.0, -8.0), 27.0, 12.5, InkDraw.BRASS, InkDraw.INK, 3.2)
	# Plush velvet cushion top
	InkDraw.draw_ellipse_filled(_pedestal_node, Vector2(0.0, -10.5), 21.0, 9.5, accent.darkened(0.22), InkDraw.INK, 2.6)
	InkDraw.draw_ellipse_filled(_pedestal_node, Vector2(-4.0, -12.5), 9.0, 3.8, Color(1.0, 0.98, 0.94, 0.25))


func _draw_creature() -> void:
	var on_pedestal: bool = (state == "pedestal")
	var base_y: float = -12.0 if on_pedestal else 0.0
	var bob_y: float = 0.0
	var sway_rot: float = _creature_rot

	if pet_id == PET_CHEFBBT:
		bob_y = -absf(sin(_bob_time * 3.0)) * (5.5 if on_pedestal else 2.5)
		sway_rot += sin(_bob_time * 2.2) * (0.07 if mood != "sooty" else 0.13)
	else:
		bob_y = -12.0 + sin(_bob_time * 3.3) * 6.5
		sway_rot += sin(_bob_time * 2.0) * 0.08

	# Target glow halo behind pet ONLY when closest interactable in reach
	if _targeted:
		var halo_rect: Rect2 = Rect2(-30.0, base_y - 62.0, 60.0, 68.0)
		InkDraw.draw_target_halo(_creature_node, halo_rect, 22.0, _bob_time, InkDraw.GOLD_GLOW)

	if not on_pedestal and state != "carried":
		InkDraw.draw_contact_shadow(_creature_node, Vector2(0.0, 4.0), 20.0, 8.5, 0.30)

	_creature_node.draw_set_transform(Vector2(0.0, base_y + bob_y), sway_rot, _creature_scale)

	var custom_tex: Texture2D = ArtLoader.get_custom_texture("pet_" + pet_id)
	if custom_tex != null:
		_creature_node.draw_texture_rect(custom_tex, Rect2(-30.0, -64.0, 60.0, 64.0), false)
	elif pet_id == PET_CHEFBBT:
		_draw_chefbbt()
	else:
		_draw_j_mini()

	_creature_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# ONE contextual action pill ONLY when closest interactable target
	if _targeted and not _target_action_label.is_empty():
		var pill_col: Color = Color("26A69A") if pet_id == PET_CHEFBBT else Color("2EB8C4")
		InkDraw.draw_action_pill(_creature_node, Vector2(0.0, base_y - 72.0 + bob_y), _target_action_label, pill_col, _bold_font)


func _draw_chefbbt() -> void:
	var tint: Color = Color(0.55, 0.50, 0.52, 1.0) if mood == "sooty" else Color.WHITE
	var cream: Color = Color("F7ECD6") * tint
	var teal: Color = Color("26A69A") * tint
	var cheek: Color = Color("F4847A") * tint
	var wood: Color = Color("C47E44") * tint

	# Stubby little teal bear ears
	InkDraw.draw_circle_ink(_creature_node, Vector2(-14.0, -34.0), 7.5, teal, InkDraw.INK, 3.0)
	InkDraw.draw_circle_ink(_creature_node, Vector2(14.0, -34.0), 7.5, teal, InkDraw.INK, 3.0)

	# Plump dumpling-bear egg body
	InkDraw.draw_ellipse_filled(_creature_node, Vector2(0.0, -18.0), 21.0, 19.0, cream, InkDraw.INK, 3.6)
	# Teal belly apron sash
	InkDraw.draw_rrect(_creature_node, Rect2(-18.5, -14.0, 37.0, 11.0), 5.5, teal, InkDraw.INK, 3.0)
	# Rosy cheeks
	InkDraw.draw_ellipse_filled(_creature_node, Vector2(-11.5, -17.0), 4.2, 2.6, cheek)
	InkDraw.draw_ellipse_filled(_creature_node, Vector2(11.5, -17.0), 4.2, 2.6, cheek)

	# Expressive mood face
	_draw_pet_face(Vector2(0.0, -21.0))

	# Oversized lopsided chef toque tilted jauntily!
	var hat_c: Vector2 = Vector2(4.0, -40.0)
	InkDraw.draw_rrect(_creature_node, Rect2(hat_c.x - 14.0, hat_c.y - 4.0, 28.0, 10.0), 4.0, Color("FFFDF8") * tint, InkDraw.INK, 3.0)
	InkDraw.draw_circle_ink(_creature_node, hat_c + Vector2(-9.0, -11.0), 10.0, Color("FFFDF8") * tint, InkDraw.INK, 3.0)
	InkDraw.draw_circle_ink(_creature_node, hat_c + Vector2(10.0, -9.0), 10.5, Color("FFFDF8") * tint, InkDraw.INK, 3.0)
	InkDraw.draw_circle_ink(_creature_node, hat_c + Vector2(1.0, -16.0), 12.0, Color("FFFDF8") * tint, InkDraw.INK, 3.0)
	_creature_node.draw_circle(hat_c + Vector2(1.0, -11.0), 10.5, Color("FFFDF8") * tint)

	# Tiny tapping wooden rolling pin in right paw
	var pin_ang: float = sin(_bob_time * 6.0) * 0.35 if mood == "ready" else -0.4
	var pin_p: Vector2 = Vector2(21.0, -16.0)
	var pin_v: Vector2 = Vector2(cos(pin_ang - 0.8), sin(pin_ang - 0.8)) * 11.0
	_creature_node.draw_line(pin_p - pin_v, pin_p + pin_v, InkDraw.INK, 9.0, true)
	_creature_node.draw_line(pin_p - pin_v * 0.82, pin_p + pin_v * 0.82, wood, 5.2, true)
	_creature_node.draw_circle(pin_p - pin_v * 1.08, 2.8, InkDraw.WOOD_DARK)
	_creature_node.draw_circle(pin_p + pin_v * 1.08, 2.8, InkDraw.WOOD_DARK)

	# Ready sparkle above hat
	if mood == "ready":
		var sp_a: float = 0.5 + 0.5 * sin(_bob_time * 5.0)
		_creature_node.draw_circle(Vector2(-18.0, -48.0), 3.4 * sp_a + 1.2, InkDraw.GOLD_GLOW)


func _draw_j_mini() -> void:
	var tint: Color = Color(0.54, 0.62, 0.68, 1.0) if mood == "singed" else Color.WHITE
	var cyan: Color = Color("3AF2E6") * tint
	var pale: Color = Color("C8FFFB") * tint

	# Tadpole tail wisp curling behind
	var tail_wag: float = sin(_bob_time * 5.5) * 5.0
	var tail_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-12.0, -14.0),
		Vector2(-24.0, -10.0 + tail_wag),
		Vector2(-29.0, -17.0 + tail_wag),
		Vector2(-15.0, -22.0),
	])
	_creature_node.draw_colored_polygon(tail_pts, pale)
	_creature_node.draw_polyline(tail_pts, InkDraw.INK, 2.8, true)

	# Stubby glowing ears
	InkDraw.draw_ellipse_filled(_creature_node, Vector2(-13.0, -35.0), 5.5, 9.0, pale, InkDraw.INK, 3.0)
	InkDraw.draw_ellipse_filled(_creature_node, Vector2(13.0, -35.0), 5.5, 9.0, pale, InkDraw.INK, 3.0)

	# Round glowing lantern-puff body
	InkDraw.draw_ellipse_filled(_creature_node, Vector2(0.0, -20.0), 19.5, 17.5, cyan, InkDraw.INK, 3.6)
	InkDraw.draw_ellipse_filled(_creature_node, Vector2(-4.5, -26.0), 9.0, 5.5, Color(1.0, 1.0, 1.0, 0.42))

	# Tiny brass lantern cap + top ring
	InkDraw.draw_rrect(_creature_node, Rect2(-9.0, -40.0, 18.0, 7.0), 3.0, InkDraw.BRASS * tint, InkDraw.INK, 2.8)
	_creature_node.draw_arc(Vector2(0.0, -43.0), 4.0, 0.0, TAU, 16, InkDraw.INK, 3.2, true)
	_creature_node.draw_arc(Vector2(0.0, -43.0), 4.0, 0.0, TAU, 16, InkDraw.BRASS_HI * tint, 1.6, true)

	# Expressive mood face
	_draw_pet_face(Vector2(0.0, -20.0))

	if mood == "ready":
		var sp_a: float = 0.5 + 0.5 * sin(_bob_time * 5.8)
		_creature_node.draw_circle(Vector2(19.0, -38.0), 3.2 * sp_a + 1.2, Color("FFF9D2"))


func _draw_pet_face(c: Vector2) -> void:
	match mood:
		"carried":
			# Clingy wide-eyed o mouth!
			_creature_node.draw_circle(c + Vector2(-7.0, -1.0), 4.2, InkDraw.INK)
			_creature_node.draw_circle(c + Vector2(7.0, -1.0), 4.2, InkDraw.INK)
			_creature_node.draw_circle(c + Vector2(-8.2, -2.2), 1.6, InkDraw.CREAM)
			_creature_node.draw_circle(c + Vector2(5.8, -2.2), 1.6, InkDraw.CREAM)
			InkDraw.draw_circle_ink(_creature_node, c + Vector2(0.0, 5.5), 3.0, Color("E06363"), InkDraw.INK, 2.0)
		"flying":
			# > ▽ < excited zoom face
			_creature_node.draw_polyline(PackedVector2Array([c + Vector2(-10.0, -4.0), c + Vector2(-5.0, -1.0), c + Vector2(-10.0, 2.0)]), InkDraw.INK, 2.8, true)
			_creature_node.draw_polyline(PackedVector2Array([c + Vector2(10.0, -4.0), c + Vector2(5.0, -1.0), c + Vector2(10.0, 2.0)]), InkDraw.INK, 2.8, true)
			_creature_node.draw_arc(c + Vector2(0.0, 3.5), 4.2, 0.1, PI - 0.1, 10, InkDraw.INK, 2.6, true)
		"sooty", "singed":
			# Dizzy X / spiral eyes + wavy pout
			for sx: float in [-7.0, 7.0]:
				var ec: Vector2 = c + Vector2(sx, -1.0)
				_creature_node.draw_line(ec + Vector2(-3.5, -3.5), ec + Vector2(3.5, 3.5), InkDraw.INK, 2.8, true)
				_creature_node.draw_line(ec + Vector2(3.5, -3.5), ec + Vector2(-3.5, 3.5), InkDraw.INK, 2.8, true)
			_creature_node.draw_arc(c + Vector2(0.0, 8.5), 4.2, PI + 0.3, TAU - 0.3, 10, InkDraw.INK, 2.5, true)
		"happy":
			_creature_node.draw_arc(c + Vector2(-7.0, 0.5), 4.0, PI + 0.25, TAU - 0.25, 10, InkDraw.INK, 2.8, true)
			_creature_node.draw_arc(c + Vector2(7.0, 0.5), 4.0, PI + 0.25, TAU - 0.25, 10, InkDraw.INK, 2.8, true)
			_creature_node.draw_arc(c + Vector2(0.0, 3.5), 4.5, 0.15, PI - 0.15, 10, InkDraw.INK, 2.6, true)
		_:
			# Ready sparkly expressive face
			_creature_node.draw_circle(c + Vector2(-7.0, -1.0), 3.8, InkDraw.INK)
			_creature_node.draw_circle(c + Vector2(7.0, -1.0), 3.8, InkDraw.INK)
			_creature_node.draw_circle(c + Vector2(-8.0, -2.2), 1.5, InkDraw.CREAM)
			_creature_node.draw_circle(c + Vector2(6.0, -2.2), 1.5, InkDraw.CREAM)
			if pet_id == PET_CHEFBBT:
				# Grumpy-cute little brows + smirk
				_creature_node.draw_line(c + Vector2(-10.5, -6.5), c + Vector2(-4.0, -4.5), InkDraw.INK, 2.4, true)
				_creature_node.draw_line(c + Vector2(10.5, -6.5), c + Vector2(4.0, -4.5), InkDraw.INK, 2.4, true)
			_creature_node.draw_arc(c + Vector2(0.0, 3.5), 3.8, 0.2, PI - 0.2, 10, InkDraw.INK, 2.5, true)
