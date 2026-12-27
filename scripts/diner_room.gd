extends Node3D
## 2.5D isometric diner room controller.
## Handles gentle idle camera breathing on the title screen, warm lighting
## ambience, and smooth camera transitions into the kitchen when PLAY is pressed.

signal room_entered
signal title_returned

@export var title_camera_pos: Vector3 = Vector3(13.0, 12.6, 13.4)
@export var title_look_target: Vector3 = Vector3(-1.2, 0.5, -1.0)
@export var title_fov: float = 38.0

@export var room_camera_pos: Vector3 = Vector3(8.8, 9.8, 9.6)
@export var room_look_target: Vector3 = Vector3(-0.3, 0.4, -0.3)
@export var room_fov: float = 35.0

@onready var camera: Camera3D = $Camera3D
@onready var kitchen_glow: OmniLight3D = $Lighting/KitchenWarmGlow
@onready var cosmic_beacon: OmniLight3D = $Lighting/CosmicBeaconGlow

var _time: float = 0.0
var _in_room: bool = false
var _is_transitioning: bool = false
var _current_anchor: Vector3 = Vector3.ZERO
var _current_target: Vector3 = Vector3.ZERO
var _base_kitchen_energy: float = 1.75
var _base_beacon_energy: float = 1.55
var _camera_tween: Tween


func _ready() -> void:
	_current_anchor = title_camera_pos
	_current_target = title_look_target
	if camera != null:
		camera.fov = title_fov
		camera.position = _current_anchor
		camera.look_at(_current_target, Vector3.UP)
	if kitchen_glow != null:
		_base_kitchen_energy = kitchen_glow.light_energy
	if cosmic_beacon != null:
		_base_beacon_energy = cosmic_beacon.light_energy


func _process(delta: float) -> void:
	_time += delta

	# Warm stove/pendant subtle flicker and cosmic alien beacon pulse.
	if kitchen_glow != null:
		kitchen_glow.light_energy = _base_kitchen_energy + sin(_time * 3.1) * 0.12 + sin(_time * 7.3) * 0.05
	if cosmic_beacon != null:
		cosmic_beacon.light_energy = _base_beacon_energy + sin(_time * 1.4) * 0.25

	if camera == null:
		return

	if _is_transitioning:
		camera.position = _current_anchor
		camera.look_at(_current_target, Vector3.UP)
		return

	if not _in_room:
		var sway := Vector3(sin(_time * 0.45) * 0.35, sin(_time * 0.7) * 0.14, cos(_time * 0.45) * 0.28)
		camera.position = title_camera_pos + sway
		camera.look_at(title_look_target, Vector3.UP)
	else:
		camera.position = room_camera_pos
		camera.look_at(room_look_target, Vector3.UP)


func enter_room(duration: float = 1.1) -> void:
	if _in_room and not _is_transitioning:
		return
	_in_room = true
	_animate_camera_to(room_camera_pos, room_look_target, room_fov, duration, func() -> void:
		room_entered.emit()
	)


func return_to_title(duration: float = 0.95) -> void:
	if not _in_room and not _is_transitioning:
		return
	_in_room = false
	_animate_camera_to(title_camera_pos, title_look_target, title_fov, duration, func() -> void:
		title_returned.emit()
	)


func _animate_camera_to(dest_pos: Vector3, dest_target: Vector3, dest_fov: float, duration: float, on_done: Callable) -> void:
	if _camera_tween != null and _camera_tween.is_running():
		_camera_tween.kill()
	if camera != null:
		_current_anchor = camera.position
	_is_transitioning = true

	_camera_tween = create_tween()
	_camera_tween.set_parallel(true)
	_camera_tween.set_trans(Tween.TRANS_CUBIC)
	_camera_tween.set_ease(Tween.EASE_IN_OUT)
	_camera_tween.tween_property(self, "_current_anchor", dest_pos, duration)
	_camera_tween.tween_property(self, "_current_target", dest_target, duration)
	if camera != null:
		_camera_tween.tween_property(camera, "fov", dest_fov, duration)

	_camera_tween.chain().tween_callback(func() -> void:
		_is_transitioning = false
		if on_done.is_valid():
			on_done.call()
	)
