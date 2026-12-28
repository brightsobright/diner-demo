class_name ChefActor
extends CharacterBody3D
## Stylized 3D chef avatar with walk bob, squash-and-stretch pops, dash, and held item visuals.

const MOVE_SPEED: float = 5.4
const DASH_SPEED: float = 12.2
const DASH_DURATION: float = 0.17
const DASH_COOLDOWN: float = 1.55

var peer_id: int = 1
var slot: int = 1
var is_local: bool = false
var showcase_mode: bool = false

var held_item: Dictionary = {}
var facing_yaw: float = 0.0
var is_moving: bool = false

var _dash_timer: float = 0.0
var _dash_cooldown: float = 0.0
var _dash_dir: Vector3 = Vector3.FORWARD

var _net_target_pos: Vector3 = Vector3.ZERO
var _net_target_yaw: float = 0.0
var _net_is_moving: bool = false
var _walk_phase: float = 0.0
var _idle_phase: float = 0.0

var _visual_root: Node3D
var _body_pivot: Node3D
var _hat_node: Node3D
var _left_hand: MeshInstance3D
var _right_hand: MeshInstance3D
var _left_foot: MeshInstance3D
var _right_foot: MeshInstance3D
var _carry_anchor: Node3D
var _ring_mesh: MeshInstance3D
var _badge_label: Label3D
var _curse_halo: Node3D
var _curse_active: bool = false
var _curse_flipped: bool = false
var _pop_tween: Tween

static var _gltf_cache: Dictionary = {}


func configure(p_peer_id: int, p_slot: int, p_is_local: bool, p_showcase: bool = false) -> void:
	peer_id = p_peer_id
	slot = p_slot
	is_local = p_is_local
	showcase_mode = p_showcase
	_idle_phase = float(slot) * 1.9


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	_net_target_pos = global_position
	_build_collision()
	_build_visuals()
	_refresh_held_visual()


func _build_collision() -> void:
	if showcase_mode:
		return
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.42
	shape.height = 1.4
	col.shape = shape
	col.position.y = 0.7
	add_child(col)


func _build_visuals() -> void:
	var is_p1 := (slot == 1)
	var apron_col := Color("E07A3F") if is_p1 else Color("26A69A")
	var ring_col := Color("FFB347") if is_p1 else Color("44E5D8")
	var coat_col := Color("F5EBD8")
	var skin_col := Color("F7C9A6") if is_p1 else Color("E4B38E")
	var boot_col := Color("3A2824")
	var ink_col := Color("2A1E1C")

	# Soft radial contact shadow
	add_child(VFXHelper.create_contact_shadow(0.64, 0.80))

	# Glowing floor indicator ring (P1 amber / P2 teal)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.46
	torus.outer_radius = 0.56
	torus.rings = 24
	torus.ring_segments = 10
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(ring_col.r, ring_col.g, ring_col.b, 0.82)
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.mesh = torus
	_ring_mesh.material_override = ring_mat
	_ring_mesh.scale = Vector3(1.0, 0.25, 1.0)
	_ring_mesh.position.y = 0.045
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring_mesh)

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_body_pivot = Node3D.new()
	_body_pivot.name = "BodyPivot"
	_visual_root.add_child(_body_pivot)

	var mat_coat := _make_mat(coat_col, 0.68)
	var mat_apron := _make_mat(apron_col, 0.62)
	var mat_skin := _make_mat(skin_col, 0.65)
	var mat_boot := _make_mat(boot_col, 0.72)
	var mat_eye := _make_mat(ink_col, 0.35)
	var mat_cheek := _make_mat(Color("F4847A"), 0.7)
	var mat_hat := _make_mat(Color("FBF4E8"), 0.72)

	# Little boots
	_left_foot = _make_part(SphereMesh.new(), mat_boot, Vector3(-0.16, 0.12, 0.04), Vector3(0.24, 0.20, 0.32))
	_right_foot = _make_part(SphereMesh.new(), mat_boot, Vector3(0.16, 0.12, 0.04), Vector3(0.24, 0.20, 0.32))
	_body_pivot.add_child(_left_foot)
	_body_pivot.add_child(_right_foot)

	# Chubby chef torso (white coat)
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.31
	torso_mesh.height = 0.82
	var torso := _make_part(torso_mesh, mat_coat, Vector3(0.0, 0.56, 0.0), Vector3.ONE)
	_body_pivot.add_child(torso)

	# Colored apron wrapped across front & waist
	var apron_mesh := CylinderMesh.new()
	apron_mesh.top_radius = 0.325
	apron_mesh.bottom_radius = 0.34
	apron_mesh.height = 0.44
	var apron := _make_part(apron_mesh, mat_apron, Vector3(0.0, 0.45, 0.02), Vector3(1.0, 1.0, 0.96))
	_body_pivot.add_child(apron)

	# Apron chest bib
	var bib_mesh := BoxMesh.new()
	bib_mesh.size = Vector3(0.32, 0.26, 0.08)
	var bib := _make_part(bib_mesh, mat_apron, Vector3(0.0, 0.74, 0.29), Vector3.ONE)
	_body_pivot.add_child(bib)

	# Cozy neckerchief
	var scarf_mesh := TorusMesh.new()
	scarf_mesh.inner_radius = 0.14
	scarf_mesh.outer_radius = 0.25
	var scarf := _make_part(scarf_mesh, mat_apron, Vector3(0.0, 0.92, 0.0), Vector3(1.0, 0.7, 1.0))
	_body_pivot.add_child(scarf)

	# Head
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.26
	head_mesh.height = 0.50
	var head := _make_part(head_mesh, mat_skin, Vector3(0.0, 1.15, 0.0), Vector3.ONE)
	_body_pivot.add_child(head)

	# Expressive eyes & rosy cheeks (facing +Z)
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.042
	eye_mesh.height = 0.095
	_body_pivot.add_child(_make_part(eye_mesh, mat_eye, Vector3(-0.095, 1.17, 0.23), Vector3.ONE))
	_body_pivot.add_child(_make_part(eye_mesh, mat_eye, Vector3(0.095, 1.17, 0.23), Vector3.ONE))

	var cheek_mesh := SphereMesh.new()
	cheek_mesh.radius = 0.045
	cheek_mesh.height = 0.06
	_body_pivot.add_child(_make_part(cheek_mesh, mat_cheek, Vector3(-0.165, 1.11, 0.20), Vector3(1.1, 0.7, 0.7)))
	_body_pivot.add_child(_make_part(cheek_mesh, mat_cheek, Vector3(0.165, 1.11, 0.20), Vector3(1.1, 0.7, 0.7)))

	# Tall puffy chef toque hat
	_hat_node = Node3D.new()
	_hat_node.position = Vector3(0.0, 1.36, 0.0)
	_body_pivot.add_child(_hat_node)

	var hat_band := CylinderMesh.new()
	hat_band.top_radius = 0.23
	hat_band.bottom_radius = 0.21
	hat_band.height = 0.18
	_hat_node.add_child(_make_part(hat_band, mat_hat, Vector3(0.0, 0.08, 0.0), Vector3.ONE))

	var puff := SphereMesh.new()
	puff.radius = 0.18
	puff.height = 0.34
	_hat_node.add_child(_make_part(puff, mat_hat, Vector3(0.0, 0.27, 0.0), Vector3(1.1, 1.0, 1.1)))
	_hat_node.add_child(_make_part(puff, mat_hat, Vector3(-0.13, 0.23, 0.05), Vector3(0.85, 0.85, 0.85)))
	_hat_node.add_child(_make_part(puff, mat_hat, Vector3(0.13, 0.23, 0.05), Vector3(0.85, 0.85, 0.85)))
	_hat_node.add_child(_make_part(puff, mat_hat, Vector3(0.0, 0.24, -0.12), Vector3(0.88, 0.88, 0.88)))

	# Hands
	var hand_mesh := SphereMesh.new()
	hand_mesh.radius = 0.11
	hand_mesh.height = 0.22
	_left_hand = _make_part(hand_mesh, mat_skin, Vector3(-0.37, 0.70, 0.12), Vector3.ONE)
	_right_hand = _make_part(hand_mesh, mat_skin, Vector3(0.37, 0.70, 0.12), Vector3.ONE)
	_body_pivot.add_child(_left_hand)
	_body_pivot.add_child(_right_hand)

	# Held item carry anchor in front of chef
	_carry_anchor = Node3D.new()
	_carry_anchor.name = "CarryAnchor"
	_carry_anchor.position = Vector3(0.0, 0.78, 0.56)
	_body_pivot.add_child(_carry_anchor)

	# Floating P1 / P2 badge (hidden in showcase mode)
	if not showcase_mode:
		_badge_label = Label3D.new()
		_badge_label.text = "P1" if is_p1 else "P2"
		_badge_label.font_size = 40
		_badge_label.outline_size = 11
		_badge_label.modulate = ring_col
		_badge_label.outline_modulate = ink_col
		_badge_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_badge_label.no_depth_test = true
		_badge_label.pixel_size = 0.0080
		_badge_label.position = Vector3(0.0, 2.25, 0.0)
		add_child(_badge_label)

	# Spinning magenta/cyan stars halo when Warped Direction curse is active
	_curse_halo = Node3D.new()
	_curse_halo.name = "CurseStarsHalo"
	_curse_halo.position = Vector3(0.0, 1.82, 0.0)
	_curse_halo.visible = false
	add_child(_curse_halo)

	var star_mesh := BoxMesh.new()
	star_mesh.size = Vector3(0.13, 0.13, 0.13)
	var mag_mat := StandardMaterial3D.new()
	mag_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mag_mat.albedo_color = Color("FF5CE1")
	var cyn_mat := StandardMaterial3D.new()
	cyn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyn_mat.albedo_color = Color("3AF2E6")
	for i in range(4):
		var ang := float(i) * PI * 0.5
		var s_mi := MeshInstance3D.new()
		s_mi.mesh = star_mesh
		s_mi.material_override = mag_mat if (i % 2 == 0) else cyn_mat
		s_mi.position = Vector3(cos(ang) * 0.42, 0.0, sin(ang) * 0.42)
		s_mi.rotation_degrees = Vector3(45.0, 45.0, 0.0)
		s_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_curse_halo.add_child(s_mi)


func _make_mat(col: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	return m


func _make_part(mesh: Mesh, mat: Material, pos: Vector3, scl: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	return mi


func step_local_movement(delta: float, move_dir_world: Vector3) -> void:
	if _dash_cooldown > 0.0:
		_dash_cooldown = maxf(0.0, _dash_cooldown - delta)

	var spd := MOVE_SPEED
	var dir := Vector3(move_dir_world.x, 0.0, move_dir_world.z)
	if dir.length() > 1.0:
		dir = dir.normalized()

	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		dir = _dash_dir
		spd = DASH_SPEED
	elif dir.length() > 0.08:
		facing_yaw = lerp_angle(facing_yaw, atan2(dir.x, dir.z), clampf(delta * 15.0, 0.0, 1.0))

	velocity = Vector3(dir.x * spd, 0.0, dir.z * spd)
	move_and_slide()
	# Keep chef strictly grounded on kitchen floor y=0
	global_position.y = 0.0
	is_moving = velocity.length() > 0.25
	_animate_body(delta, is_moving)


func try_dash(move_dir_world: Vector3) -> bool:
	if _dash_cooldown > 0.0 or _dash_timer > 0.0:
		return false
	var dir := Vector3(move_dir_world.x, 0.0, move_dir_world.z)
	if dir.length() > 0.12:
		_dash_dir = dir.normalized()
		facing_yaw = atan2(_dash_dir.x, _dash_dir.z)
	else:
		_dash_dir = Vector3(sin(facing_yaw), 0.0, cos(facing_yaw)).normalized()

	_dash_timer = DASH_DURATION
	_dash_cooldown = DASH_COOLDOWN
	play_squash_pop(Vector3(0.84, 1.18, 1.14))
	return true


func get_dash_cooldown_ratio() -> float:
	if DASH_COOLDOWN <= 0.0:
		return 0.0
	return clampf(_dash_cooldown / DASH_COOLDOWN, 0.0, 1.0)


func apply_network_pose(pos: Vector3, yaw: float, moving: bool) -> void:
	_net_target_pos = Vector3(pos.x, 0.0, pos.z)
	_net_target_yaw = yaw
	_net_is_moving = moving


func set_warped_curse(active: bool, flipped: bool) -> void:
	_curse_active = active
	_curse_flipped = flipped
	if _curse_halo != null:
		_curse_halo.visible = active


func _process(delta: float) -> void:
	if _curse_halo != null and _curse_active:
		_curse_halo.rotation.y += delta * (7.5 if _curse_flipped else 3.6)
		_curse_halo.position.y = 1.82 + sin(float(Time.get_ticks_msec()) * 0.01) * 0.06

	if showcase_mode:
		_idle_phase += delta
		facing_yaw = _net_target_yaw + sin(_idle_phase * 0.75) * 0.28
		_animate_body(delta, false)
		return

	if not is_local:
		global_position = global_position.lerp(_net_target_pos, clampf(delta * 14.0, 0.0, 1.0))
		facing_yaw = lerp_angle(facing_yaw, _net_target_yaw, clampf(delta * 14.0, 0.0, 1.0))
		is_moving = _net_is_moving
		_animate_body(delta, is_moving)


func _animate_body(delta: float, moving: bool) -> void:
	if _visual_root == null or _body_pivot == null:
		return
	_visual_root.rotation.y = facing_yaw
	var holding := not Recipes.is_empty_item(held_item)

	if moving:
		_walk_phase += delta * (18.0 if _dash_timer > 0.0 else 12.5)
		var bob := absf(sin(_walk_phase)) * 0.11
		_body_pivot.position.y = bob
		_body_pivot.rotation.z = sin(_walk_phase) * 0.075
		_hat_node.rotation.z = -sin(_walk_phase) * 0.11
		_left_foot.position.z = 0.04 + sin(_walk_phase) * 0.14
		_right_foot.position.z = 0.04 - sin(_walk_phase) * 0.14
		if holding:
			_left_hand.position = Vector3(-0.30, 0.80, 0.36)
			_right_hand.position = Vector3(0.30, 0.80, 0.36)
		else:
			_left_hand.position = Vector3(-0.37, 0.70, 0.12 - sin(_walk_phase) * 0.16)
			_right_hand.position = Vector3(0.37, 0.70, 0.12 + sin(_walk_phase) * 0.16)
	else:
		_idle_phase += delta * 2.6
		_body_pivot.position.y = sin(_idle_phase) * 0.025
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		_hat_node.rotation.z = sin(_idle_phase * 0.8) * 0.03
		_left_foot.position.z = lerpf(_left_foot.position.z, 0.04, clampf(delta * 10.0, 0.0, 1.0))
		_right_foot.position.z = lerpf(_right_foot.position.z, 0.04, clampf(delta * 10.0, 0.0, 1.0))
		if holding:
			_left_hand.position = _left_hand.position.lerp(Vector3(-0.30, 0.80, 0.36), clampf(delta * 12.0, 0.0, 1.0))
			_right_hand.position = _right_hand.position.lerp(Vector3(0.30, 0.80, 0.36), clampf(delta * 12.0, 0.0, 1.0))
		else:
			_left_hand.position = _left_hand.position.lerp(Vector3(-0.37, 0.70, 0.12), clampf(delta * 12.0, 0.0, 1.0))
			_right_hand.position = _right_hand.position.lerp(Vector3(0.37, 0.70, 0.12), clampf(delta * 12.0, 0.0, 1.0))


func set_held_item(item: Dictionary, play_pop: bool = true) -> void:
	var prev_key := str(held_item)
	held_item = item.duplicate(true)
	if str(held_item) != prev_key:
		_refresh_held_visual()
		if play_pop:
			play_squash_pop(Vector3(1.16, 0.86, 1.16))


func play_squash_pop(peak_scale: Vector3 = Vector3(1.16, 0.85, 1.16)) -> void:
	if _visual_root == null:
		return
	if _pop_tween != null and _pop_tween.is_running():
		_pop_tween.kill()
	_visual_root.scale = peak_scale
	_pop_tween = create_tween()
	_pop_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_tween.tween_property(_visual_root, "scale", Vector3.ONE, 0.20)


func _refresh_held_visual() -> void:
	if _carry_anchor == null:
		return
	for c in _carry_anchor.get_children():
		c.queue_free()

	if Recipes.is_empty_item(held_item):
		return

	var kind := str(held_item.get("kind", ""))
	if Recipes.is_pet_item(kind):
		return
	var mesh_node := _instantiate_item_mesh(kind)
	if mesh_node != null:
		mesh_node.scale = Vector3.ONE * 0.72
		_carry_anchor.add_child(mesh_node)

	# Stack partial ingredients visibly on top of a plate
	if kind == Recipes.ITEM_PLATE:
		var extras: Array = held_item.get("extras", [])
		var y_off := 0.08
		for extra in extras:
			var sub := _instantiate_item_mesh(str(extra))
			if sub != null:
				sub.scale = Vector3.ONE * 0.62
				sub.position.y = y_off
				_carry_anchor.add_child(sub)
				y_off += 0.11


static func _instantiate_item_mesh(item_id: String) -> Node3D:
	var path := Recipes.get_item_mesh_path(item_id)
	if path.is_empty():
		return null
	if not _gltf_cache.has(path):
		if ResourceLoader.exists(path):
			_gltf_cache[path] = load(path)
		else:
			_gltf_cache[path] = null
	var packed := _gltf_cache[path] as PackedScene
	if packed == null:
		return null
	return packed.instantiate() as Node3D
