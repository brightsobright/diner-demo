class_name KitchenStation
extends Node3D
## Interactive 3D kitchen station with reach-highlight ring, live next-step glowing beacon,
## dynamic item visuals, active cookware meshes, and CPUParticles3D steam/smoke/fire feedback.

const PAN_PATH: String = "res://assets/3d/restaurant/gltf/pan_A.gltf"
const POT_EMPTY_PATH: String = "res://assets/3d/restaurant/gltf/pot_A.gltf"
const POT_STEW_PATH: String = "res://assets/3d/restaurant/gltf/pot_A_stew.gltf"

var station_id: String = ""
var station_type: String = "counter"  # crate, chop, grill, stew, plates, counter, serve, trash, portal, dial, hatch, fridge
var crate_item: String = ""
var display_title: String = ""
var item_height: float = 1.03

var state: Dictionary = {}

var _highlight_ring: MeshInstance3D
var _highlight_mat: StandardMaterial3D
var _beacon_root: Node3D
var _beacon_label: Label3D
var _cool_ring: MeshInstance3D
var _item_anchor: Node3D
var _cookware_anchor: Node3D
var _label_3d: Label3D
var _steam_fx: CPUParticles3D
var _smoke_fx: CPUParticles3D
var _fire_fx: CPUParticles3D
var _targeted: bool = false
var _beacon_active: bool = false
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
	_build_beacon()
	_build_label()

	_cookware_anchor = Node3D.new()
	_cookware_anchor.name = "CookwareAnchor"
	_cookware_anchor.position = Vector3(0.0, item_height, 0.0)
	add_child(_cookware_anchor)

	_item_anchor = Node3D.new()
	_item_anchor.name = "ItemAnchor"
	_item_anchor.position = Vector3(0.0, item_height + (0.10 if station_type == "grill" else 0.04), 0.0)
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

		_fire_fx = VFXHelper.create_fire_emitter()
		_fire_fx.position = Vector3(0.0, item_height + 0.25, 0.0)
		_fire_fx.emitting = false
		add_child(_fire_fx)

		_build_cool_ring()

	if station_type == "grill":
		_mount_cookware(PAN_PATH)
	elif station_type == "stew":
		_mount_cookware(POT_EMPTY_PATH)
	elif station_type == "trash":
		_build_trash_accent()
	elif station_type == "serve":
		_build_serve_accent()


func _process(delta: float) -> void:
	_pulse_time += delta * 5.2
	if _targeted and _highlight_ring != null:
		var s := 1.0 + sin(_pulse_time) * 0.07
		_highlight_ring.scale = Vector3(s, 0.35, s)
		if _highlight_mat != null:
			_highlight_mat.albedo_color.a = 0.72 + sin(_pulse_time) * 0.22
	if _beacon_active and _beacon_root != null:
		_beacon_root.position.y = item_height + 1.15 + sin(_pulse_time * 1.15) * 0.14
		_beacon_root.rotation.y += delta * 2.2


func set_targeted(enabled: bool) -> void:
	_targeted = enabled
	if _highlight_ring != null:
		_highlight_ring.visible = enabled


func set_beacon_active(enabled: bool, hint_text: String = "NEXT") -> void:
	_beacon_active = enabled
	if _beacon_root != null:
		_beacon_root.visible = enabled
	if _beacon_label != null and enabled:
		_beacon_label.text = "▼ " + hint_text


func get_world_ui_anchor() -> Vector3:
	return global_position + Vector3(0.0, item_height + 0.80, 0.0)


func apply_state(new_state: Dictionary) -> void:
	state = new_state.duplicate(true)

	var phase := str(state.get("phase", "idle"))
	var burn_paused := float(state.get("burn_paused", 0.0)) > 0.01

	if _steam_fx != null and _smoke_fx != null:
		_steam_fx.emitting = (phase == "cooking" or phase == "ready")
		_smoke_fx.emitting = (phase == "warning" or phase == "burning" or phase == "burnt")
	if _fire_fx != null:
		_fire_fx.emitting = (phase == "burning" or phase == "burnt")
	if _cool_ring != null:
		_cool_ring.visible = burn_paused

	var sig := "%s|%s|%s" % [
		str(state.get("item", {})),
		str(state.get("stew_parts", [])),
		phase,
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
		if phase in ["cooking", "ready", "warning", "burning", "burnt"] or not parts.is_empty():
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
	torus.inner_radius = 0.72
	torus.outer_radius = 0.86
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


func _build_beacon() -> void:
	_beacon_root = Node3D.new()
	_beacon_root.name = "NextStepBeacon"
	_beacon_root.position = Vector3(0.0, item_height + 1.15, 0.0)
	_beacon_root.visible = false
	add_child(_beacon_root)

	# Glowing diamond pointer
	var cone := CylinderMesh.new()
	cone.top_radius = 0.22
	cone.bottom_radius = 0.01
	cone.height = 0.36
	cone.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("FFE26A")
	var mi := MeshInstance3D.new()
	mi.mesh = cone
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_root.add_child(mi)

	_beacon_label = Label3D.new()
	_beacon_label.text = "▼ NEXT"
	_beacon_label.font_size = 34
	_beacon_label.outline_size = 10
	_beacon_label.modulate = Color("FFE26A")
	_beacon_label.outline_modulate = Color("2A1E1C")
	_beacon_label.pixel_size = 0.0068
	_beacon_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_beacon_label.no_depth_test = true
	_beacon_label.position = Vector3(0.0, 0.34, 0.0)
	_beacon_root.add_child(_beacon_label)


func _build_cool_ring() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.48
	torus.outer_radius = 0.60
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("36F5E8")
	_cool_ring = MeshInstance3D.new()
	_cool_ring.mesh = torus
	_cool_ring.material_override = mat
	_cool_ring.scale = Vector3(1.0, 0.35, 1.0)
	_cool_ring.position = Vector3(0.0, item_height + 0.16, 0.0)
	_cool_ring.visible = false
	_cool_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cool_ring)


func _build_label() -> void:
	if display_title.is_empty():
		return
	_label_3d = Label3D.new()
	_label_3d.text = display_title
	_label_3d.font_size = 32
	_label_3d.outline_size = 9
	_label_3d.outline_modulate = Color("2A1E1C")
	_label_3d.pixel_size = 0.0064
	_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label_3d.no_depth_test = false
	_label_3d.position = Vector3(0.0, item_height + 0.56, 0.0)

	match station_type:
		"serve":
			_label_3d.modulate = Color("44F2E6")
			_label_3d.position = Vector3(0.0, item_height + 0.62, 0.36)
		"trash":
			_label_3d.modulate = Color("FF6B7B")
			_label_3d.position = Vector3(0.0, item_height + 0.68, 0.0)
		"grill", "stew":
			_label_3d.modulate = Color("FFD166")
			_label_3d.position = Vector3(0.22, item_height + 0.72, 0.0)
		"portal":
			_label_3d.modulate = Color("6FF9F0")
			_label_3d.position = Vector3(0.0, 1.55, -0.25)
		"dial", "hatch", "fridge":
			_label_3d.modulate = Color("D4BFFF")
			_label_3d.position = Vector3(0.0, item_height + 0.85, -0.15)
		"crate":
			_label_3d.modulate = Color("FFE9C8")
			_label_3d.position = Vector3(-0.22, item_height + 0.62, 0.0)
		"chop", "plates", "counter":
			_label_3d.modulate = Color("FFF3DC")
			_label_3d.position = Vector3(0.0, item_height + 0.54, 0.32)
		_:
			_label_3d.modulate = Color("FFF3DC")
	add_child(_label_3d)


func _build_trash_accent() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.44
	torus.outer_radius = 0.54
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
	bar.size = Vector3(1.62, 0.06, 0.14)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("36F5E8")
	var mi := MeshInstance3D.new()
	mi.mesh = bar
	mi.material_override = mat
	mi.position = Vector3(0.0, 1.04, 0.48)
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
