class_name AudioManager
extends Node
## Pooled SFX and looping kitchen ambience player using verified assets/audio paths.

const AMBIENCE_PATH: String = "res://assets/audio/ambience/tea_ambient_kitchen_morning_loop_01.ogg"
const AMBIENCE_FALLBACK_PATH: String = "res://assets/audio/ambience/cafe_ambience_kitchen.wav"

const SFX_PATHS: Dictionary = {
	"ui_click": "res://assets/audio/sfx/cafe_ui_click.wav",
	"ui_confirm": "res://assets/audio/sfx/cafe_ui_confirm.wav",
	"ui_back": "res://assets/audio/sfx/cafe_ui_back.wav",
	"ui_error": "res://assets/audio/sfx/cafe_ui_error.wav",
	"pickup": "res://assets/audio/sfx/tea_ui_soft_pop_01.wav",
	"drop": "res://assets/audio/sfx/kitchen_plate_set_down.wav",
	"plate": "res://assets/audio/sfx/cafe_plate_place.wav",
	"chop": "res://assets/audio/sfx/kitchen_chop_vegetable_fast.wav",
	"cook_sizzle": "res://assets/audio/sfx/cafe_sizzle.wav",
	"cook_simmer": "res://assets/audio/sfx/tea_cooking_pot_simmer_01.wav",
	"cook_ready": "res://assets/audio/sfx/tea_ui_order_ready_bell_01.wav",
	"burn_warn": "res://assets/audio/sfx/cafe_oven_timer.wav",
	"burnt": "res://assets/audio/sfx/cafe_customer_unhappy.wav",
	"serve_bell": "res://assets/audio/sfx/cafe_serve_dish.wav",
	"coin": "res://assets/audio/sfx/cafe_coins.wav",
	"perfect": "res://assets/audio/sfx/cafe_jingle_perfect_order.wav",
	"dash": "res://assets/audio/sfx/cafe_milk_steam.wav",
	"customer_arrive": "res://assets/audio/sfx/tea_ui_door_bell_chime_01.wav",
	"customer_happy": "res://assets/audio/sfx/cafe_customer_happy.wav",
	"customer_unhappy": "res://assets/audio/sfx/cafe_customer_unhappy.wav",
	"shift_start": "res://assets/audio/sfx/cafe_jingle_cafe_open.wav",
	"shift_end": "res://assets/audio/sfx/cafe_jingle_day_earnings.wav",
	"trash": "res://assets/audio/sfx/tea_coffee_marshmallow_drop_01.wav",
	"chop_crisp": "res://assets/audio/sfx/cafe_chop_knife.wav",
	"stamp": "res://assets/audio/sfx/cafe_receipt_print.wav",
	"pet_throw": "res://assets/audio/sfx/tea_ui_soft_click_01.wav",
	"extinguish": "res://assets/audio/sfx/cafe_milk_steam.wav",
	"curse_glitch": "res://assets/audio/sfx/cafe_kettle_whistle.wav",
	"cure": "res://assets/audio/sfx/cafe_recipe_unlocked.wav",
	"dial_yank": "res://assets/audio/sfx/cafe_door_bell.wav",
}

const POOL_SIZE: int = 8

var _sfx_cache: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_cursor: int = 0
var _ambience_player: AudioStreamPlayer
var _ambience_active: bool = false


func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxVoice_%d" % i
		add_child(p)
		_pool.append(p)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.name = "AmbiencePlayer"
	_ambience_player.volume_db = -14.0
	_ambience_player.finished.connect(_on_ambience_finished)
	add_child(_ambience_player)

	if has_node("/root/Net"):
		set_muted(get_node("/root/Net").muted)


func start_ambience(volume_db: float = -14.0) -> void:
	_ambience_active = true
	var stream := _load_stream(AMBIENCE_PATH)
	if stream == null:
		stream = _load_stream(AMBIENCE_FALLBACK_PATH)
	if stream == null:
		return
	_ambience_player.volume_db = volume_db
	if _ambience_player.stream != stream or not _ambience_player.playing:
		_ambience_player.stream = stream
		_ambience_player.play()


func stop_ambience() -> void:
	_ambience_active = false
	if _ambience_player != null:
		_ambience_player.stop()


func _on_ambience_finished() -> void:
	if _ambience_active and _ambience_player != null and _ambience_player.stream != null:
		_ambience_player.play()


func play_sfx(key: String, volume_db: float = -2.0, pitch_jitter: float = 0.06) -> void:
	if _pool.is_empty():
		return
	var path := str(SFX_PATHS.get(key, ""))
	if path.is_empty():
		return
	var stream := _load_stream(path)
	if stream == null:
		return

	var player: AudioStreamPlayer = _pool[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % _pool.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	player.play()


func set_muted(muted: bool) -> void:
	AudioServer.set_bus_mute(0, muted)
	if has_node("/root/Net"):
		get_node("/root/Net").muted = muted


func toggle_muted() -> bool:
	var next_muted := not AudioServer.is_bus_mute(0)
	set_muted(next_muted)
	return next_muted


func is_muted() -> bool:
	return AudioServer.is_bus_mute(0)


func _load_stream(path: String) -> AudioStream:
	if _sfx_cache.has(path):
		return _sfx_cache[path] as AudioStream
	if not ResourceLoader.exists(path):
		_sfx_cache[path] = null
		return null
	var stream := load(path) as AudioStream
	_sfx_cache[path] = stream
	return stream
