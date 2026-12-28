class_name CustomerActor
extends Node2D
## Crisp 2D AnimatedSprite2D monster customer reusing verified MonsterSpriteDB sheets.
## Perches/bobs on wobbling floating bar stools along the bottom edge facing UP into the bar.

enum State { ARRIVING, WAITING, HAPPY, LEAVING }

var order_id: int = -1
var monster_id: String = "slime"
var dish_id: String = Recipes.DISH_ASTRO_BURGER
var state: State = State.ARRIVING
var patience: float = 100.0
var max_patience: float = 100.0
var showcase_mode: bool = false

var _entry_pos: Vector2 = Vector2(-110.0, 645.0)
var _slot_pos: Vector2 = Vector2(628.0, 626.0)
var _move_speed: float = 320.0
var _bob_time: float = 0.0
var _happy_timer: float = 0.0
var _jump_tween: Tween

var _sprite: AnimatedSprite2D


func configure(p_order_id: int, p_monster_id: String, p_dish_id: String, p_entry_pos: Vector2, p_slot_pos: Vector2, p_max_patience: float, p_showcase: bool = false) -> void:
	order_id = p_order_id
	monster_id = p_monster_id
	dish_id = p_dish_id
	_entry_pos = p_entry_pos
	_slot_pos = p_slot_pos
	max_patience = maxf(1.0, p_max_patience)
	patience = max_patience
	showcase_mode = p_showcase


func _ready() -> void:
	_bob_time = float(absi(order_id)) * 1.15
	var s2d: float = MonsterSpriteDB.get_scale_2d(monster_id)
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "MonsterSprite"
	_sprite.sprite_frames = MonsterSpriteDB.get_sprite_frames(monster_id)
	_sprite.centered = true
	_sprite.offset = MonsterSpriteDB.get_foot_offset_2d(monster_id)
	_sprite.scale = Vector2(s2d, s2d)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_sprite)

	if showcase_mode:
		state = State.WAITING
		position = _slot_pos
		_play_anim("idle")
	else:
		state = State.ARRIVING
		position = _entry_pos
		scale = Vector2(0.35, 0.35)
		_play_anim("walk")
		var tw: Tween = create_tween()
		tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "scale", Vector2.ONE, 0.34)
	queue_redraw()


func _process(delta: float) -> void:
	_bob_time += delta
	if showcase_mode:
		_sprite.position.y = -18.0 - absf(sin(_bob_time * 2.2)) * 5.0
		_sprite.rotation = sin(_bob_time * 1.5) * 0.04
		return

	match state:
		State.ARRIVING:
			var to_slot: Vector2 = _slot_pos - position
			var dist: float = to_slot.length()
			if dist <= 6.0:
				position = _slot_pos
				state = State.WAITING
				_play_anim("idle")
			else:
				var step_v: Vector2 = to_slot.normalized() * minf(dist, _move_speed * delta)
				position += step_v
				_sprite.flip_h = step_v.x < -0.1
				_sprite.position.y = -16.0 - absf(sin(_bob_time * 9.5)) * 8.0
		State.WAITING:
			var ratio: float = clampf(patience / max_patience, 0.0, 1.0)
			if ratio < 0.28:
				var pulse: float = 0.5 + 0.5 * sin(_bob_time * 12.0)
				_sprite.modulate = Color(1.0, lerpf(0.60, 1.0, pulse), lerpf(0.60, 1.0, pulse), 1.0)
				_sprite.position.x = sin(_bob_time * 24.0) * 3.5
			else:
				_sprite.modulate = Color.WHITE
				_sprite.position.x = 0.0
			_sprite.flip_h = false
			_sprite.position.y = -18.0 - absf(sin(_bob_time * 2.5)) * 4.5
			_sprite.rotation = sin(_bob_time * 1.8) * 0.035
		State.HAPPY:
			_happy_timer -= delta
			if _happy_timer <= 0.0:
				_walk_out(delta)
		State.LEAVING:
			_walk_out(delta)


func _walk_out(delta: float) -> void:
	var to_exit: Vector2 = _entry_pos - position
	var dist: float = to_exit.length()
	if dist <= 16.0:
		var tw: Tween = create_tween()
		tw.tween_property(self, "scale", Vector2(0.08, 0.08), 0.22)
		tw.tween_callback(queue_free)
		set_process(false)
	else:
		if _sprite.animation != "walk":
			_play_anim("walk")
		var step_v: Vector2 = to_exit.normalized() * minf(dist, _move_speed * 1.2 * delta)
		position += step_v
		_sprite.flip_h = step_v.x < -0.1
		_sprite.position.y = -14.0 - absf(sin(_bob_time * 10.5)) * 7.5


func trigger_served_happy() -> void:
	if state == State.HAPPY or state == State.LEAVING:
		return
	state = State.HAPPY
	_happy_timer = 0.72
	_sprite.modulate = Color(1.0, 1.0, 0.90, 1.0)
	_sprite.position.x = 0.0
	_play_anim("attack")

	if _jump_tween != null and _jump_tween.is_running():
		_jump_tween.kill()
	_jump_tween = create_tween()
	_jump_tween.tween_property(_sprite, "position:y", -52.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_jump_tween.tween_property(_sprite, "position:y", -18.0, 0.24).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func trigger_timeout_leave() -> void:
	if state == State.LEAVING or state == State.HAPPY:
		return
	state = State.LEAVING
	_sprite.modulate = Color(0.84, 0.62, 0.68, 1.0)
	_sprite.position.x = 0.0
	_play_anim("hurt")


func get_bubble_anchor() -> Vector2:
	return global_position + Vector2(0.0, -108.0)


func _draw() -> void:
	# Soft contact shadow beneath perched monster
	InkDraw.draw_contact_shadow(self, Vector2(0.0, -10.0), 30.0, 11.0, 0.34)


func _play_anim(anim_name: String) -> void:
	if _sprite != null and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(anim_name):
		_sprite.play(anim_name)
