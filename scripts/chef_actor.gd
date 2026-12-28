class_name ChefActor
extends CharacterBody2D
## Cute expressive 2.5D comic-ink illustrated chef (Y-sorted Node2D).
## P1 warm terracotta/amber apron, P2 teal/sage apron, floppy toque, big blinking eyes,
## bobbing walk cycle, squash-and-stretch on grab/drop/dash, smooth snag-free circle collision,
## soft elliptical contact shadow, Warped Direction stars halo, and prominent carried items.

const MOVE_SPEED: float = 295.0
const DASH_SPEED: float = 640.0
const DASH_DURATION: float = 0.17
const DASH_COOLDOWN: float = 1.55
const BOLD_FONT_PATH: String = "res://assets/fonts/fredoka_bold.ttf"

var peer_id: int = 1
var slot: int = 1
var is_local: bool = false
var showcase_mode: bool = false
var show_coop_badge: bool = false

var held_item: Dictionary = {}
var facing_dir: Vector2 = Vector2(0.0, 1.0)
var is_moving: bool = false

var _dash_timer: float = 0.0
var _dash_cooldown: float = 0.0
var _dash_dir: Vector2 = Vector2(0.0, 1.0)

var _net_target_pos: Vector2 = Vector2.ZERO
var _net_target_dir: Vector2 = Vector2(0.0, 1.0)
var _net_is_moving: bool = false

var _walk_phase: float = 0.0
var _idle_phase: float = 0.0
var _blink_timer: float = 2.6
var _blink_dur: float = 0.0
var _curse_active: bool = false
var _curse_flipped: bool = false
var _curse_angle: float = 0.0
var _squash: Vector2 = Vector2.ONE
var _pop_tween: Tween
var _bold_font: Font


func configure(p_peer_id: int, p_slot: int, p_is_local: bool, p_showcase: bool = false, p_show_badge: bool = false) -> void:
	peer_id = p_peer_id
	slot = p_slot
	is_local = p_is_local
	showcase_mode = p_showcase
	show_coop_badge = p_show_badge
	_idle_phase = float(slot) * 1.9
	_blink_timer = 1.8 + float(slot) * 0.9


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_net_target_pos = global_position
	_bold_font = load(BOLD_FONT_PATH) as Font
	if not showcase_mode:
		_build_collision()
	queue_redraw()


func _build_collision() -> void:
	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = 20.0
	col.shape = shape
	col.position = Vector2(0.0, -4.0)
	add_child(col)


func step_local_movement(delta: float, move_dir: Vector2) -> void:
	if _dash_cooldown > 0.0:
		_dash_cooldown = maxf(0.0, _dash_cooldown - delta)

	var spd: float = MOVE_SPEED
	var dir: Vector2 = move_dir
	if dir.length() > 1.0:
		dir = dir.normalized()

	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		dir = _dash_dir
		spd = DASH_SPEED
	elif dir.length() > 0.08:
		facing_dir = facing_dir.lerp(dir.normalized(), clampf(delta * 16.0, 0.0, 1.0)).normalized()
		if facing_dir.length() < 0.01:
			facing_dir = dir.normalized()

	velocity = dir * spd
	move_and_slide()
	is_moving = velocity.length() > 12.0
	_step_animation(delta, is_moving)


func try_dash(move_dir: Vector2) -> bool:
	if _dash_cooldown > 0.0 or _dash_timer > 0.0:
		return false
	if move_dir.length() > 0.12:
		_dash_dir = move_dir.normalized()
		facing_dir = _dash_dir
	else:
		_dash_dir = facing_dir.normalized() if facing_dir.length() > 0.05 else Vector2(0.0, 1.0)

	_dash_timer = DASH_DURATION
	_dash_cooldown = DASH_COOLDOWN
	play_squash_pop(Vector2(1.22, 0.80))
	return true


func get_dash_cooldown_ratio() -> float:
	if DASH_COOLDOWN <= 0.0:
		return 0.0
	return clampf(_dash_cooldown / DASH_COOLDOWN, 0.0, 1.0)


func apply_network_pose(pos: Vector2, dir: Vector2, moving: bool) -> void:
	_net_target_pos = pos
	if dir.length() > 0.05:
		_net_target_dir = dir.normalized()
	_net_is_moving = moving


func set_warped_curse(active: bool, flipped: bool) -> void:
	_curse_active = active
	_curse_flipped = flipped


func set_held_item(item: Dictionary, play_pop: bool = true) -> void:
	var prev_key: String = str(held_item)
	held_item = item.duplicate(true)
	if str(held_item) != prev_key:
		if play_pop:
			play_squash_pop(Vector2(1.18, 0.84))
		queue_redraw()


func play_squash_pop(peak_scale: Vector2 = Vector2(1.18, 0.84)) -> void:
	if _pop_tween != null and _pop_tween.is_running():
		_pop_tween.kill()
	_squash = peak_scale
	_pop_tween = create_tween()
	_pop_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_tween.tween_property(self, "_squash", Vector2.ONE, 0.22)


func get_carry_world_pos() -> Vector2:
	var side_x: float = 16.0 if facing_dir.x >= -0.05 else -16.0
	var bob_y: float = -absf(sin(_walk_phase)) * 5.0 if is_moving else sin(_idle_phase) * 1.5
	return global_position + Vector2(side_x * 0.55, -52.0 + bob_y)


func _process(delta: float) -> void:
	if _curse_active:
		_curse_angle += delta * (7.2 if _curse_flipped else 3.8)

	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_dur = 0.13
		_blink_timer = randf_range(2.4, 4.6)
	if _blink_dur > 0.0:
		_blink_dur = maxf(0.0, _blink_dur - delta)

	if showcase_mode:
		_idle_phase += delta * 2.6
		facing_dir = Vector2(sin(_idle_phase * 0.35) * 0.45, 1.0).normalized()
		queue_redraw()
		return

	if not is_local:
		global_position = global_position.lerp(_net_target_pos, clampf(delta * 14.0, 0.0, 1.0))
		facing_dir = facing_dir.lerp(_net_target_dir, clampf(delta * 14.0, 0.0, 1.0)).normalized()
		is_moving = _net_is_moving
		_step_animation(delta, is_moving)
	else:
		queue_redraw()


func _step_animation(delta: float, moving: bool) -> void:
	if moving:
		_walk_phase += delta * (18.0 if _dash_timer > 0.0 else 13.0)
	else:
		_idle_phase += delta * 2.8
	queue_redraw()


func _draw() -> void:
	var is_p1: bool = (slot == 1)
	var apron_col: Color = Color("E07A3F") if is_p1 else Color("26A69A")
	var apron_dark: Color = Color("B85A26") if is_p1 else Color("1B7E74")
	var ring_col: Color = Color("FFB347") if is_p1 else Color("44E5D8")
	var coat_col: Color = Color("FAF1E2")
	var skin_col: Color = Color("F8CCA8") if is_p1 else Color("E6B48E")
	var boot_col: Color = Color("3E2922")

	var custom_key: String = "chef_p1" if is_p1 else "chef_p2"
	var custom_tex: Texture2D = ArtLoader.get_custom_texture(custom_key)

	# 1. Soft dark elliptical contact shadow + subtle floor ring
	InkDraw.draw_contact_shadow(self, Vector2(0.0, 2.0), 25.0, 11.0, 0.38)
	if not showcase_mode:
		InkDraw.draw_ellipse_filled(self, Vector2(0.0, 2.0), 26.0, 11.5, Color(0, 0, 0, 0), Color(ring_col.r, ring_col.g, ring_col.b, 0.65), 2.8)

	var flip_x: float = 1.0 if facing_dir.x >= -0.08 else -1.0
	var bob_y: float = -absf(sin(_walk_phase)) * 6.0 if is_moving else sin(_idle_phase) * 1.6
	var tilt: float = sin(_walk_phase) * 0.08 if is_moving else sin(_idle_phase * 0.7) * 0.02
	var stride: float = sin(_walk_phase) * 7.5 if is_moving else 0.0
	var holding: bool = not Recipes.is_empty_item(held_item)

	draw_set_transform(Vector2(0.0, bob_y), tilt, _squash)

	if custom_tex != null:
		var tsize: Vector2 = Vector2(72.0 * flip_x, 86.0)
		draw_texture_rect(custom_tex, Rect2(Vector2(-36.0 * flip_x, -82.0), tsize), false)
	else:
		# Little chunky boots swinging on walk
		InkDraw.draw_ellipse_filled(self, Vector2(-10.0, -5.0 + stride * 0.55), 8.0, 5.5, boot_col, InkDraw.INK, 3.0)
		InkDraw.draw_ellipse_filled(self, Vector2(10.0, -5.0 - stride * 0.55), 8.0, 5.5, boot_col, InkDraw.INK, 3.0)

		# Chubby chef coat torso
		InkDraw.draw_rrect(self, Rect2(-18.0, -40.0, 36.0, 34.0), 14.0, coat_col, InkDraw.INK, 3.6)
		# Apron lower skirt + chest bib + pocket
		InkDraw.draw_rrect(self, Rect2(-16.0, -27.0, 32.0, 21.0), 8.0, apron_col, InkDraw.INK, 3.2)
		InkDraw.draw_rrect(self, Rect2(-10.0, -37.0, 20.0, 14.0), 5.0, apron_col, InkDraw.INK, 2.8)
		# Apron pocket detail
		InkDraw.draw_rrect(self, Rect2(-7.0, -19.0, 14.0, 8.0), 3.0, apron_dark, InkDraw.INK, 2.0)
		# Cozy neckerchief collar
		InkDraw.draw_ellipse_filled(self, Vector2(0.0, -39.0), 13.0, 5.0, apron_col, InkDraw.INK, 2.8)

		# Big expressive head
		var head_c: Vector2 = Vector2(0.0, -56.0)
		InkDraw.draw_ellipse_filled(self, head_c, 20.5, 18.5, skin_col, InkDraw.INK, 3.8)
		# Warm forehead highlight
		InkDraw.draw_ellipse_filled(self, head_c + Vector2(-5.0 * flip_x, -8.0), 7.5, 4.0, Color(1.0, 0.96, 0.88, 0.35))

		# Expressive eyes, shine dots & rosy cheeks
		var look_x: float = clampf(facing_dir.x * 4.5, -4.5, 4.5)
		var look_y: float = clampf(facing_dir.y * 2.2, -2.5, 2.5)
		var facing_away: bool = facing_dir.y < -0.65 and not showcase_mode
		if not facing_away:
			var eye_l: Vector2 = head_c + Vector2(-7.0 + look_x, 0.5 + look_y)
			var eye_r: Vector2 = head_c + Vector2(7.0 + look_x, 0.5 + look_y)
			# Rosy cheeks
			InkDraw.draw_ellipse_filled(self, eye_l + Vector2(-4.0, 5.5), 4.5, 2.8, Color(Color("F4847A"), 0.72))
			InkDraw.draw_ellipse_filled(self, eye_r + Vector2(4.0, 5.5), 4.5, 2.8, Color(Color("F4847A"), 0.72))
			if _blink_dur > 0.0:
				draw_line(eye_l + Vector2(-3.5, 0.0), eye_l + Vector2(3.5, 0.0), InkDraw.INK, 3.0, true)
				draw_line(eye_r + Vector2(-3.5, 0.0), eye_r + Vector2(3.5, 0.0), InkDraw.INK, 3.0, true)
			else:
				draw_circle(eye_l, 4.0, InkDraw.INK)
				draw_circle(eye_r, 4.0, InkDraw.INK)
				draw_circle(eye_l + Vector2(-1.3, -1.4), 1.5, InkDraw.CREAM)
				draw_circle(eye_r + Vector2(-1.3, -1.4), 1.5, InkDraw.CREAM)
			# Cheerful mouth
			var mouth_c: Vector2 = head_c + Vector2(look_x * 0.8, 7.5 + look_y * 0.5)
			if holding:
				draw_arc(mouth_c, 3.4, 0.15, PI - 0.15, 10, InkDraw.INK, 2.5, true)
			else:
				draw_arc(mouth_c, 4.0, 0.2, PI - 0.2, 10, InkDraw.INK, 2.5, true)

		# Floppy puffy chef toque hat (bobs slightly opposite walk tilt!)
		var hat_sway: float = -sin(_walk_phase) * 3.0 if is_moving else sin(_idle_phase * 0.9) * 1.4
		var hat_base: Vector2 = head_c + Vector2(hat_sway * 0.4, -17.0)
		InkDraw.draw_rrect(self, Rect2(hat_base.x - 16.0, hat_base.y - 6.0, 32.0, 12.0), 4.0, Color("FFFDF8"), InkDraw.INK, 3.4)
		InkDraw.draw_circle_ink(self, hat_base + Vector2(-11.0 + hat_sway * 0.5, -13.0), 11.5, Color("FFFDF8"), InkDraw.INK, 3.4)
		InkDraw.draw_circle_ink(self, hat_base + Vector2(11.0 + hat_sway * 0.5, -12.0), 11.0, Color("FFFDF8"), InkDraw.INK, 3.4)
		InkDraw.draw_circle_ink(self, hat_base + Vector2(hat_sway * 0.7, -19.0), 13.5, Color("FFFDF8"), InkDraw.INK, 3.4)
		# Interior cream merge so toque puffs feel cohesive & soft
		draw_circle(hat_base + Vector2(hat_sway * 0.5, -13.0), 12.0, Color("FFFDF8"))
		# Pleat lines on hat band
		draw_line(hat_base + Vector2(-6.0, -5.0), hat_base + Vector2(-6.0, 4.0), Color("D7C8B5"), 2.0, true)
		draw_line(hat_base + Vector2(6.0, -5.0), hat_base + Vector2(6.0, 4.0), Color("D7C8B5"), 2.0, true)

		# Cute little hands
		if holding:
			InkDraw.draw_circle_ink(self, Vector2(-18.0, -34.0), 6.2, skin_col, InkDraw.INK, 2.8)
			InkDraw.draw_circle_ink(self, Vector2(18.0, -34.0), 6.2, skin_col, InkDraw.INK, 2.8)
		else:
			InkDraw.draw_circle_ink(self, Vector2(-20.0, -24.0 - stride * 0.5), 6.0, skin_col, InkDraw.INK, 2.8)
			InkDraw.draw_circle_ink(self, Vector2(20.0, -24.0 + stride * 0.5), 6.0, skin_col, InkDraw.INK, 2.8)

	# Carried food item held prominently in front/above hands (pets render themselves via GuidePet!)
	if holding and not Recipes.is_pet_item(str(held_item.get("kind", ""))):
		InkDraw.draw_food_item(self, held_item, Vector2(flip_x * 4.0, -36.0), 1.15)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Spinning magenta/cyan Warped Direction stars halo above chef head
	if _curse_active:
		var halo_c: Vector2 = Vector2(0.0, -96.0 + bob_y)
		for i: int in range(4):
			var ang: float = _curse_angle + float(i) * PI * 0.5
			var sp: Vector2 = halo_c + Vector2(cos(ang) * 24.0, sin(ang) * 8.0)
			var scol: Color = Color("FF5CE1") if (i % 2 == 0) else Color("3AF2E6")
			var star_pts: PackedVector2Array = PackedVector2Array([
				sp + Vector2(0.0, -6.0),
				sp + Vector2(5.5, 0.0),
				sp + Vector2(0.0, 6.0),
				sp + Vector2(-5.5, 0.0),
			])
			draw_colored_polygon(star_pts, scol)
			var sloop: PackedVector2Array = star_pts.duplicate()
			sloop.append(star_pts[0])
			draw_polyline(sloop, InkDraw.INK, 2.0, true)

	# Tiny P1/P2 pip badge ONLY in Co-op so solo stays 100% uncluttered
	if show_coop_badge and not showcase_mode and _bold_font != null:
		var badge_txt: String = "P1" if is_p1 else "P2"
		InkDraw.draw_action_pill(self, Vector2(0.0, -98.0 + bob_y), badge_txt, apron_col, _bold_font)
