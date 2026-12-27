class_name CustomerActor
extends Node3D
## 2.5D billboarded AnimatedSprite3D monster customer arriving from the warp portal.

enum State { ARRIVING, WAITING, HAPPY, LEAVING }

var order_id: int = -1
var monster_id: String = "slime"
var dish_id: String = Recipes.DISH_ASTRO_BURGER
var state: State = State.ARRIVING
var patience: float = 55.0
var max_patience: float = 55.0
var showcase_mode: bool = false

var _portal_pos: Vector3 = Vector3(3.8, 0.0, -8.4)
var _slot_pos: Vector3 = Vector3(3.8, 0.0, -6.55)
var _move_speed: float = 3.2
var _bob_time: float = 0.0
var _happy_timer: float = 0.0
var _jump_tween: Tween

var _sprite: AnimatedSprite3D
var _shadow: MeshInstance3D


func configure(p_order_id: int, p_monster_id: String, p_dish_id: String, p_portal_pos: Vector3, p_slot_pos: Vector3, p_max_patience: float, p_showcase: bool = false) -> void:
	order_id = p_order_id
	monster_id = p_monster_id
	dish_id = p_dish_id
	_portal_pos = p_portal_pos
	_slot_pos = p_slot_pos
	max_patience = maxf(1.0, p_max_patience)
	patience = max_patience
	showcase_mode = p_showcase


func _ready() -> void:
	_shadow = VFXHelper.create_contact_shadow(0.68, 0.72)
	add_child(_shadow)

	var spec := MonsterSpriteDB.get_spec(monster_id)
	_sprite = AnimatedSprite3D.new()
	_sprite.name = "MonsterSprite"
	_sprite.sprite_frames = MonsterSpriteDB.get_sprite_frames(monster_id)
	_sprite.pixel_size = float(spec["pixel_size"])
	_sprite.centered = true
	_sprite.offset = MonsterSpriteDB.get_foot_offset(monster_id)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.alpha_scissor_threshold = 0.25
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_sprite.shaded = false
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sprite)

	if showcase_mode:
		state = State.WAITING
		global_position = _slot_pos
		_play_anim("idle")
	else:
		state = State.ARRIVING
		global_position = _portal_pos
		scale = Vector3(0.25, 0.25, 0.25)
		_play_anim("walk")
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "scale", Vector3.ONE, 0.35)


func _process(delta: float) -> void:
	_bob_time += delta
	if showcase_mode:
		_sprite.position.y = absf(sin(_bob_time * 2.1)) * 0.08
		return

	match state:
		State.ARRIVING:
			var to_slot := _slot_pos - global_position
			to_slot.y = 0.0
			var dist := to_slot.length()
			if dist <= 0.08:
				global_position = _slot_pos
				state = State.WAITING
				_play_anim("idle")
			else:
				global_position += to_slot.normalized() * minf(dist, _move_speed * delta)
				_sprite.position.y = absf(sin(_bob_time * 9.0)) * 0.09
		State.WAITING:
			var ratio := clampf(patience / max_patience, 0.0, 1.0)
			if ratio < 0.28:
				var pulse := 0.5 + 0.5 * sin(_bob_time * 12.0)
				_sprite.modulate = Color(1.0, lerpf(0.62, 1.0, pulse), lerpf(0.62, 1.0, pulse), 1.0)
				_sprite.position.x = sin(_bob_time * 24.0) * 0.05
			else:
				_sprite.modulate = Color.WHITE
				_sprite.position.x = 0.0
			_sprite.position.y = absf(sin(_bob_time * 2.4)) * 0.05
		State.HAPPY:
			_happy_timer -= delta
			if _happy_timer <= 0.0:
				_walk_back_to_portal(delta)
		State.LEAVING:
			_walk_back_to_portal(delta)


func _walk_back_to_portal(delta: float) -> void:
	var to_portal := _portal_pos - global_position
	to_portal.y = 0.0
	var dist := to_portal.length()
	if dist <= 0.18:
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector3(0.05, 0.05, 0.05), 0.24)
		tw.tween_callback(queue_free)
		set_process(false)
	else:
		if _sprite.animation != "walk":
			_play_anim("walk")
		global_position += to_portal.normalized() * minf(dist, (_move_speed * 1.15) * delta)
		_sprite.position.y = absf(sin(_bob_time * 10.0)) * 0.08


func trigger_served_happy() -> void:
	if state == State.HAPPY or state == State.LEAVING:
		return
	state = State.HAPPY
	_happy_timer = 0.72
	_sprite.modulate = Color(1.0, 1.0, 0.92, 1.0)
	_sprite.position.x = 0.0
	_play_anim("attack")

	if _jump_tween != null and _jump_tween.is_running():
		_jump_tween.kill()
	_jump_tween = create_tween()
	_jump_tween.tween_property(_sprite, "position:y", 0.52, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_jump_tween.tween_property(_sprite, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func trigger_timeout_leave() -> void:
	if state == State.LEAVING or state == State.HAPPY:
		return
	state = State.LEAVING
	_sprite.modulate = Color(0.86, 0.66, 0.72, 1.0)
	_sprite.position.x = 0.0
	_play_anim("hurt")


func get_bubble_anchor() -> Vector3:
	return global_position + Vector3(0.0, 1.95, 0.0)


func _play_anim(anim_name: String) -> void:
	if _sprite != null and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(anim_name):
		_sprite.play(anim_name)
