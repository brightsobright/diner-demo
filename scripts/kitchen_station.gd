class_name KitchenStation
extends Node3D
## Interactive 3D kitchen station with reach-highlight ring, dynamic item visuals,
## active cookware meshes, and CPUParticles3D steam/smoke feedback.

const PAN_PATH: String = "res://assets/3d/restaurant/gltf/pan_A.gltf"
const POT_EMPTY_PATH: String = "res://assets/3d/restaurant/gltf/pot_A.gltf"
const POT_STEW_PATH: String = "res://assets/3d/restaurant/gltf/pot_A_stew.gltf"

var station_id: String = ""
var station_type: String = "counter"  # crate, chop, grill, stew, plates, counter, serve, trash
var crate_item: String = ""
var display_title: String = ""
var item_height: float = 1.03

var state: Dictionary = {}

var _highlight_ring: MeshInstance3D
var _highlight_mat: StandardMaterial3D
var _item_anchor: Node3D
var _cookware_anchor: Node3D
var _label_3d: Label3D
var _steam_fx: CPUParticles3D
var _smoke_fx: CPUParticles3D
var _targeted: bool = false
var _pulse_time: float = 0.0
var _last_visual_sig: String = ""

static var _scene_cache: Dictionary = {}


func configure(p_id: String, p_type: String, p_title: String, p_pos: Vector3, p_crate_item: String = "", p_item_height: float = 1.03) -> void:
	station_id = p_id
	station_type = p_type
	display_title = p_title
	position = p_pos
	crate_item = p_crate_item
	item_height = p_item_height


func _ready() -> void:
	_build_highlight_ring()
	_build_label()

	_cookware_anchor = Node3D.new()
	_cookware_anchor.name = "CookwareAnchor"
	_cookware_anchor.position = Vector3(0.0, item_height, 0.08)
	add_child(_cookware_anchor)

	_item_anchor = Node3D.new()
	_item_anchor.name = "ItemAnchor"
	_item_anchor.position = Vector3(0.0, item_height + (0.10 if station_type == "grill" else 0.04), 0.04)
	add_child(_item_anchor)

	if station_type == "grill" or station_type == "stew":
		_steam_fx = VFXHelper.create_steam_emitter()
		_steam_fx.position = Vector3(0.0, item_height + 0.35, 0.0)
		_steam_fx.emitting = false
		add_child(_steam_fx)

		_smoke_fx = VFXHelper.create_smoke_emitter()
		_smoke_fx.position = Vector3(0.0, item_height + 0.38, 0.0)
		_smoke_fx.emitting = false
		add_child(_smoke_fx)

	if station_type == "grill":
		_mount_cookware(PAN_PATH)
	elif station_type == "stew":
		_mount_cookware(POT_EMPTY_PATH)
	elif station_type == "trash":
		_build_trash_accent()
	elif station_type == "serve":
		_build_serve_accent()


func _process(delta: float) -> void:
	if _targeted and _highlight_ring != null:
		_pulse_time += delta * 5.2
		var s := 1.0 + sin(_pulse_time) * 0.07
		_highlight_ring.scale = Vector3(s, 0.35, s)
		if _highlight_mat != null:
			_highlight_mat.albedo_color.a = 0.72 + sin(_pulse_time) * 0.22


func set_targeted(enabled: bool) -> void:
	_targeted = enabled
	if _highlight_ring != null:
		_highlight_ring.visible = enabled


func get_world_ui_anchor() -> Vector3:
	return global_position + Vector3(0.0, item_height + 0.78, 0.0)


func apply_state(new_state: Dictionary) -> void:
	state = new_state.duplicate(true)

	# Update continuous steam / smoke emitters for active stoves
	if _steam_fx != null and _smoke_fx != null:
		var phase := str(state.get("phase", "idle"))
		_steam_fx.emitting = (phase == "cooking" or phase == "ready")
		_smoke_fx.emitting = (phase == "warning" or phase == "burnt")

	# Refresh 3D meshes only when visual signature changes
	var sig := "%s|%s|%s" % [
		str(state.get("item", {})),
		str(state.get("stew_parts", [])),
		str(state.get("phase", "idle")),
	]
	if sig == _last_visual_sig:
		return
	_last_visual_sig = sig

	_refresh_visuals()


func _refresh_visuals() -> void:
	if _item_anchor == null:
		return
	for c in _item_anchor.get_children():
		c.queue_free()

	if station_type == "stew":
		var phase := str(state.get("phase", "idle"))
		var parts: Array = state.get("stew_parts", [])
		if phase in ["cooking", "ready", "warning", "burnt"] or not parts.is_empty():
			_mount_cookware(POT_STEW_PATH)
		else:
			_mount_cookware(POT_EMPTY_PATH)
		if phase == "burnt":
			var burnt_node := _instantiate_gltf(Recipes.get_item_mesh_path(Recipes.ITEM_BURNT))
			if burnt_node != null:
				burnt_node.scale = Vector3.ONE * 0.65
				burnt_node.position.y = 0.30
				_item_anchor.add_child(burnt_node)
		return

	var item: Dictionary = state.get("item", {})
	if Recipes.is_empty_item(item):
		return

	var kind := str(item.get("kind", ""))
	var mesh_node := _instantiate_gltf(Recipes.get_item_mesh_path(kind))
	if mesh_node != null:
		mesh_node.scale = Vector3.ONE * 0.78
		_item_anchor.add_child(mesh_node)

	if kind == Recipes.ITEM_PLATE:
		var extras: Array = item.get("extras", [])
		var y_off := 0.09
		for e in extras:
			var sub := _instantiate_gltf(Recipes.get_item_mesh_path(str(e)))
			if sub != null:
				sub.scale = Vector3.ONE * 0.66
				sub.position.y = y_off
				_item_anchor.add_child(sub)
				y_off += 0.11


func _mount_cookware(path: String) -> void:
	if _cookware_anchor == null:
		return
	for c in _cookware_anchor.get_children():
		c.queue_free()
	var node := _instantiate_gltf(path)
	if node != null:
		node.scale = Vector3.ONE * 0.84
		_cookware_anchor.add_child(node)


func _build_highlight_ring() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.76
	torus.outer_radius = 0.90
	torus.rings = 28
	torus.ring_segments = 10

	_highlight_mat = StandardMaterial3D.new()
	_highlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight_mat.albedo_color = Color(1.0, 0.78, 0.28, 0.86)

	_highlight_ring = MeshInstance3D.new()
	_highlight_ring.name = "ReachRing"
	_highlight_ring.mesh = torus
	_highlight_ring.material_override = _highlight_mat
	_highlight_ring.scale = Vector3(1.0, 0.35, 1.0)
	_highlight_ring.position.y = 0.08
	_highlight_ring.visible = false
	_highlight_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_highlight_ring)


func _build_label() -> void:
	if display_title.is_empty():
		return
	_label_3d = Label3D.new()
	_label_3d.text = display_title
	_label_3d.font_size = 34
	_label_3d.outline_size = 10
	_label_3d.outline_modulate = Color("2A1E1C")
	_label_3d.pixel_size = 0.0068
	_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label_3d.no_depth_test = false
	_label_3d.position = Vector3(0.0, item_height + 0.44, 0.0)

	match station_type:
		"serve":
			_label_3d.modulate = Color("44F2E6")
			_label_3d.position.y = item_height + 0.62
		"trash":
			_label_3d.modulate = Color("FF6B7B")
		"grill", "stew":
			_label_3d.modulate = Color("FFD166")
			_label_3d.position.y = item_height + 0.66
		_:
			_label_3d.modulate = Color("FFF3DC")
	add_child(_label_3d)


func _build_trash_accent() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.46
	torus.outer_radius = 0.56
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("FF4D5E")
	var mi := MeshInstance3D.new()
	mi.mesh = torus
	mi.material_override = mat
	mi.scale = Vector3(1.0, 0.3, 1.0)
	mi.position.y = 0.62
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_serve_accent() -> void:
	var bar := BoxMesh.new()
	bar.size = Vector3(1.65, 0.06, 0.14)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("36F5E8")
	var mi := MeshInstance3D.new()
	mi.mesh = bar
	mi.material_override = mat
	mi.position = Vector3(0.0, 1.04, 0.72)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


static func _instantiate_gltf(path: String) -> Node3D:
	if path.is_empty():
		return null
	if not _scene_cache.has(path):
		if ResourceLoader.exists(path):
			_scene_cache[path] = load(path)
		else:
			_scene_cache[path] = null
	var packed := _scene_cache[path] as PackedScene
	if packed == null:
		return null
	return packed.instantiate() as Node3D
