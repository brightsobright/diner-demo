class_name GuidePet
extends Node3D
## Expressive pet-like kitchen guide built with lightweight gl_compatibility-safe 3D meshes
## and animated billboard mood faces (ZERO external binary assets required).
## Supports ChefBBT (teal/cream dumpling-bear with lopsided toque & rolling pin)
## and J Mini (floating glowing cyan lantern-puff / eyeball tadpole with stubby ears).

const PET_CHEFBBT: String = "chefbbt"
const PET_J_MINI: String = "j_mini"

const CHEFBBT_PEDESTAL: Vector3 = Vector3(-2.6, 0.0, -1.5)
const J_MINI_PEDESTAL: Vector3 = Vector3(2.6, 0.0, -1.5)

var pet_id: String = PET_CHEFBBT
var display_name: String = "ChefBBT"
var pedestal_pos: Vector3 = CHEFBBT_PEDESTAL
var showcase_mode: bool = false

var state: String = "pedestal"  # pedestal, carried, flying, resting, sooty, singed
var mood: String = "ready"      # ready, carried, flying, sooty, singed, happy
var respawn_ratio: float = 0.0  # 0..1 when returning to pedestal

var _pedestal_root: Node3D
var _creature_root: Node3D
var _body_pivot: Node3D
var _face_label: Label3D
var _name_label: Label3D
var _reach_ring: MeshInstance3D
var _reach_mat: StandardMaterial3D
var _body_meshes: Array[MeshInstance3D] = []
var _base_colors: Array[Color] = []
var _rolling_pin: Node3D
var _lantern_halo: MeshInstance3D
var _smoke_fx: CPUParticles3D

var _bob_time: float = 0.0
var _targeted: bool = false
var _is_arcing: bool = false
var _arc_tween: Tween
var _pop_tween: Tween
var _target_world_pos: Vector3 = Vector3.ZERO
var _last_mood_applied: String = ""


func configure(p_pet_id: String, p_pedestal_pos: Vector3, p_showcase: bool = false) -> void:
	pet_id = p_pet_id
	pedestal_pos = p_pedestal_pos
	showcase_mode = p_showcase
	display_name = "ChefBBT" if pet_id == PET_CHEFBBT else "J Mini"
	position = pedestal_pos
	_target_world_pos = pedestal_pos + Vector3(0.0, 0.34, 0.0)


func _ready() -> void:
	_bob_time = 0.0 if pet_id == PET_CHEFBBT else 1.85
	_build_pedestal()
	_build_creature()
	_apply_mood("ready")
	if _creature_root != null:
		_creature_root.position = Vector3(0.0, 0.34, 0.0)


func _process(delta: float) -> void:
	_bob_time += delta

	if _targeted and _reach_ring != null:
		var s := 1.0 + sin(_bob_time * 6.0) * 0.08
		_reach_ring.scale = Vector3(s, 0.3, s)
		if _reach_mat != null:
			_reach_mat.albedo_color.a = 0.72 + sin(_bob_time * 6.0) * 0.22

	if _creature_root == null or _body_pivot == null:
		return

	if not _is_arcing:
		var desired_local := _target_world_pos - global_position
		_creature_root.position = _creature_root.position.lerp(desired_local, clampf(delta * 16.0, 0.0, 1.0))

	# Alive idle bobbing / fidget animations
	if pet_id == PET_CHEFBBT:
		var hop := absf(sin(_bob_time * 2.8)) * (0.06 if state == "pedestal" else 0.03)
		_body_pivot.position.y = hop
		_body_pivot.rotation.z = sin(_bob_time * 2.2) * (0.06 if mood != "sooty" else 0.11)
		if _rolling_pin != null:
			# Taps tiny rolling pin rhythmically when ready
			_rolling_pin.rotation.x = sin(_bob_time * 5.6) * 0.32 if mood == "ready" else -0.45
	else:
		# J Mini floats & bobs gently like a lantern-puff tadpole
		_body_pivot.position.y = 0.16 + sin(_bob_time * 3.2) * 0.09
		_body_pivot.rotation.z = sin(_bob_time * 2.1) * 0.08
		if _lantern_halo != null:
			var pulse := 1.0 + sin(_bob_time * 4.4) * 0.10
			_lantern_halo.scale = Vector3.ONE * pulse


func get_creature_world_pos() -> Vector3:
	if _creature_root != null:
		return _creature_root.global_position
	return global_position + Vector3(0.0, 0.34, 0.0)


func set_targeted(enabled: bool) -> void:
	_targeted = enabled
	if _reach_ring != null:
		_reach_ring.visible = enabled
		if enabled and _creature_root != null:
			_reach_ring.position = Vector3(_creature_root.position.x, 0.06, _creature_root.position.z)


func set_carried_by(chef_pos: Vector3, chef_yaw: float) -> void:
	state = "carried"
	_is_arcing = false
	var fwd := Vector3(sin(chef_yaw), 0.0, cos(chef_yaw))
	_target_world_pos = chef_pos + fwd * 0.62 + Vector3(0.0, 0.96, 0.0)
	if _body_pivot != null:
		_body_pivot.rotation.y = chef_yaw
	_apply_mood("carried")


func sync_world_state(new_state: String, new_mood: String, world_pos: Vector3) -> void:
	var prev_state := state
	state = new_state
	_apply_mood(new_mood)
	if state == "pedestal":
		_is_arcing = false
		_target_world_pos = pedestal_pos + Vector3(0.0, 0.34, 0.0)
		if _body_pivot != null:
			_body_pivot.rotation.y = 0.0
		if prev_state != "pedestal":
			play_pop(Vector3(1.22, 0.80, 1.22))
	elif state != "flying":
		_target_world_pos = world_pos


func play_arc_throw(from_world: Vector3, to_world: Vector3, peak_height: float = 2.35, duration: float = 0.42) -> void:
	if _creature_root == null:
		return
	if _arc_tween != null and _arc_tween.is_running():
		_arc_tween.kill()
	state = "flying"
	_is_arcing = true
	_apply_mood("flying")

	var start_local := from_world - global_position
	var end_local := to_world - global_position
	var mid_local := (start_local + end_local) * 0.5 + Vector3(0.0, peak_height, 0.0)
	_creature_root.position = start_local
	_target_world_pos = to_world

	_arc_tween = create_tween()
	_arc_tween.tween_method(func(t: float) -> void:
		if _creature_root == null:
			return
		var inv := 1.0 - t
		var p := inv * inv * start_local + 2.0 * inv * t * mid_local + t * t * end_local
		_creature_root.position = p
		if _body_pivot != null:
			_body_pivot.rotation.x = t * TAU
	, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_arc_tween.tween_callback(func() -> void:
		_is_arcing = false
		if _body_pivot != null:
			_body_pivot.rotation.x = 0.0
		play_pop(Vector3(1.28, 0.72, 1.28))
	)


func play_pop(peak: Vector3 = Vector3(1.22, 0.80, 1.22)) -> void:
	if _body_pivot == null:
		return
	if _pop_tween != null and _pop_tween.is_running():
		_pop_tween.kill()
	_body_pivot.scale = peak
	_pop_tween = create_tween()
	_pop_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_tween.tween_property(_body_pivot, "scale", Vector3.ONE, 0.24)


func _build_pedestal() -> void:
	_pedestal_root = Node3D.new()
	_pedestal_root.name = "Pedestal"
	add_child(_pedestal_root)

	var accent := Color("26A69A") if pet_id == PET_CHEFBBT else Color("3AF2E6")

	# Soft floor shadow
	_pedestal_root.add_child(VFXHelper.create_contact_shadow(0.56, 0.72))

	# Weathered brass-rimmed wood pedestal base
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.44
	base_mesh.bottom_radius = 0.50
	base_mesh.height = 0.22
	base_mesh.radial_segments = 16
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color("5C3D2E")
	base_mat.roughness = 0.78
	var base_mi := MeshInstance3D.new()
	base_mi.mesh = base_mesh
	base_mi.material_override = base_mat
	base_mi.position.y = 0.11
	_pedestal_root.add_child(base_mi)

	# Glowing brass trim ring
	var trim_mesh := TorusMesh.new()
	trim_mesh.inner_radius = 0.41
	trim_mesh.outer_radius = 0.47
	trim_mesh.rings = 24
	trim_mesh.ring_segments = 8
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color("D4A24C")
	trim_mat.roughness = 0.45
	trim_mat.metallic = 0.15
	var trim_mi := MeshInstance3D.new()
	trim_mi.mesh = trim_mesh
	trim_mi.material_override = trim_mat
	trim_mi.scale = Vector3(1.0, 0.45, 1.0)
	trim_mi.position.y = 0.21
	_pedestal_root.add_child(trim_mi)

	# Plush cushion top
	var cush_mesh := CylinderMesh.new()
	cush_mesh.top_radius = 0.36
	cush_mesh.bottom_radius = 0.38
	cush_mesh.height = 0.10
	cush_mesh.radial_segments = 16
	var cush_mat := StandardMaterial3D.new()
	cush_mat.albedo_color = accent.darkened(0.28)
	cush_mat.roughness = 0.85
	var cush_mi := MeshInstance3D.new()
	cush_mi.mesh = cush_mesh
	cush_mi.material_override = cush_mat
	cush_mi.position.y = 0.26
	_pedestal_root.add_child(cush_mi)

	# Pedestal floating name tag (hidden in showcase mode)
	if not showcase_mode:
		_name_label = Label3D.new()
		_name_label.text = display_name.to_upper()
		_name_label.font_size = 30
		_name_label.outline_size = 9
		_name_label.modulate = Color("8CF5E8") if pet_id == PET_CHEFBBT else Color("7AF9FF")
		_name_label.outline_modulate = Color("2A1E1C")
		_name_label.pixel_size = 0.0062
		_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_name_label.position = Vector3(0.0, 1.48, 0.0)
		add_child(_name_label)

	# Reach highlight ring
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.56
	ring_mesh.outer_radius = 0.68
	ring_mesh.rings = 24
	ring_mesh.ring_segments = 8
	_reach_mat = StandardMaterial3D.new()
	_reach_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reach_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_reach_mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.86)
	_reach_ring = MeshInstance3D.new()
	_reach_ring.mesh = ring_mesh
	_reach_ring.material_override = _reach_mat
	_reach_ring.scale = Vector3(1.0, 0.3, 1.0)
	_reach_ring.position.y = 0.06
	_reach_ring.visible = false
	_reach_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_reach_ring)


func _build_creature() -> void:
	_creature_root = Node3D.new()
	_creature_root.name = "CreatureRoot"
	add_child(_creature_root)

	_body_pivot = Node3D.new()
	_body_pivot.name = "BodyPivot"
	_creature_root.add_child(_body_pivot)

	if pet_id == PET_CHEFBBT:
		_build_chefbbt_meshes()
	else:
		_build_j_mini_meshes()

	# Expressive billboard mood face right on front-top of creature
	_face_label = Label3D.new()
	_face_label.text = "^ ◡ ^"
	_face_label.font_size = 42
	_face_label.outline_size = 10
	_face_label.modulate = Color("2A1E1C") if pet_id == PET_CHEFBBT else Color("0C2636")
	_face_label.outline_modulate = Color("FFF7EB")
	_face_label.pixel_size = 0.0052
	_face_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_face_label.no_depth_test = true
	_face_label.position = Vector3(0.0, 0.34 if pet_id == PET_CHEFBBT else 0.30, 0.28)
	_body_pivot.add_child(_face_label)

	# Smoke/soot puff emitter when sooty or singed
	_smoke_fx = VFXHelper.create_smoke_emitter()
	_smoke_fx.amount = 6
	_smoke_fx.scale_amount_min = 0.45
	_smoke_fx.scale_amount_max = 0.95
	_smoke_fx.position = Vector3(0.0, 0.55, 0.0)
	_smoke_fx.emitting = false
	_creature_root.add_child(_smoke_fx)


func _build_chefbbt_meshes() -> void:
	# Teal/cream round dumpling-bear / egg-sprite with oversized lopsided chef toque & rolling pin
	var cream := Color("F5E8D3")
	var teal := Color("26A69A")
	var cheek := Color("F4847A")
	var wood := Color("B67642")

	var body := SphereMesh.new()
	body.radius = 0.30
	body.height = 0.56
	_add_tintable_part(body, cream, 0.65, Vector3(0.0, 0.28, 0.0), Vector3(1.06, 0.95, 1.0))

	# Teal belly apron sash
	var belly := CylinderMesh.new()
	belly.top_radius = 0.295
	belly.bottom_radius = 0.315
	belly.height = 0.20
	_add_tintable_part(belly, teal, 0.62, Vector3(0.0, 0.16, 0.0), Vector3(1.04, 1.0, 1.0))

	# Stubby little dumpling-bear ears
	var ear := SphereMesh.new()
	ear.radius = 0.095
	ear.height = 0.16
	_add_tintable_part(ear, teal, 0.65, Vector3(-0.22, 0.50, -0.02), Vector3(1.0, 0.9, 0.8))
	_add_tintable_part(ear, teal, 0.65, Vector3(0.22, 0.50, -0.02), Vector3(1.0, 0.9, 0.8))

	# Rosy cheeks
	var ck := SphereMesh.new()
	ck.radius = 0.055
	ck.height = 0.07
	_add_tintable_part(ck, cheek, 0.70, Vector3(-0.19, 0.28, 0.24), Vector3(1.1, 0.7, 0.6))
	_add_tintable_part(ck, cheek, 0.70, Vector3(0.19, 0.28, 0.24), Vector3(1.1, 0.7, 0.6))

	# Oversized lopsided chef toque tilted ~18 deg!
	var hat_root := Node3D.new()
	hat_root.position = Vector3(0.04, 0.54, 0.0)
	hat_root.rotation_degrees = Vector3(-4.0, 0.0, -18.0)
	_body_pivot.add_child(hat_root)

	var hat_band := CylinderMesh.new()
	hat_band.top_radius = 0.23
	hat_band.bottom_radius = 0.20
	hat_band.height = 0.16
	_add_tintable_part(hat_band, Color("FFFDF8"), 0.72, Vector3(0.0, 0.06, 0.0), Vector3.ONE, hat_root)

	var hat_puff := SphereMesh.new()
	hat_puff.radius = 0.20
	hat_puff.height = 0.34
	_add_tintable_part(hat_puff, Color("FFFDF8"), 0.72, Vector3(0.0, 0.24, 0.0), Vector3(1.22, 1.05, 1.15), hat_root)
	_add_tintable_part(hat_puff, Color("FFFDF8"), 0.72, Vector3(-0.13, 0.20, 0.04), Vector3(0.82, 0.82, 0.82), hat_root)
	_add_tintable_part(hat_puff, Color("FFFDF8"), 0.72, Vector3(0.14, 0.21, -0.02), Vector3(0.84, 0.84, 0.84), hat_root)

	# Tiny rolling pin held in right paw
	_rolling_pin = Node3D.new()
	_rolling_pin.position = Vector3(0.32, 0.26, 0.14)
	_body_pivot.add_child(_rolling_pin)
	var pin_cyl := CylinderMesh.new()
	pin_cyl.top_radius = 0.042
	pin_cyl.bottom_radius = 0.042
	pin_cyl.height = 0.34
	var pin_mi := _add_tintable_part(pin_cyl, wood, 0.65, Vector3(0.0, 0.06, 0.08), Vector3.ONE, _rolling_pin)
	pin_mi.rotation_degrees = Vector3(45.0, 0.0, 22.0)


func _build_j_mini_meshes() -> void:
	# Floating glowing cyan lantern-puff / eyeball tadpole with tiny stubby ears
	var cyan := Color("3AF2E6")
	var pale_cyan := Color("C2FFFB")
	var brass := Color("D4A24C")

	var body := SphereMesh.new()
	body.radius = 0.28
	body.height = 0.50
	var b_mi := _add_tintable_part(body, cyan, 0.35, Vector3(0.0, 0.28, 0.0), Vector3(1.08, 0.94, 1.02))
	var b_mat := b_mi.material_override as StandardMaterial3D
	b_mat.emission_enabled = true
	b_mat.emission = Color("28E2D8")
	b_mat.emission_energy_multiplier = 0.45

	# Soft unshaded inner lantern glow halo
	var halo_mesh := SphereMesh.new()
	halo_mesh.radius = 0.36
	halo_mesh.height = 0.68
	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	halo_mat.albedo_color = Color(0.24, 0.96, 0.92, 0.22)
	_lantern_halo = MeshInstance3D.new()
	_lantern_halo.mesh = halo_mesh
	_lantern_halo.material_override = halo_mat
	_lantern_halo.position = Vector3(0.0, 0.28, 0.0)
	_lantern_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_pivot.add_child(_lantern_halo)

	# Tiny stubby ears
	var ear := CapsuleMesh.new()
	ear.radius = 0.055
	ear.height = 0.18
	var ear_l := _add_tintable_part(ear, pale_cyan, 0.45, Vector3(-0.20, 0.50, 0.0), Vector3.ONE)
	ear_l.rotation_degrees.z = 24.0
	var ear_r := _add_tintable_part(ear, pale_cyan, 0.45, Vector3(0.20, 0.50, 0.0), Vector3.ONE)
	ear_r.rotation_degrees.z = -24.0

	# Tiny brass lantern cap on top
	var cap := CylinderMesh.new()
	cap.top_radius = 0.08
	cap.bottom_radius = 0.14
	cap.height = 0.09
	_add_tintable_part(cap, brass, 0.45, Vector3(0.0, 0.53, 0.0), Vector3.ONE)

	# Tadpole tail wisp behind
	var tail := CapsuleMesh.new()
	tail.radius = 0.075
	tail.height = 0.30
	var tail_mi := _add_tintable_part(tail, pale_cyan, 0.40, Vector3(0.0, 0.20, -0.32), Vector3(0.85, 0.85, 1.1))
	tail_mi.rotation_degrees.x = 72.0


func _add_tintable_part(mesh: Mesh, col: Color, rough: float, pos: Vector3, scl: Vector3, parent_node: Node3D = null) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	if parent_node != null:
		parent_node.add_child(mi)
	else:
		_body_pivot.add_child(mi)
	_body_meshes.append(mi)
	_base_colors.append(col)
	return mi


func _apply_mood(new_mood: String) -> void:
	mood = new_mood
	if mood == _last_mood_applied:
		return
	_last_mood_applied = mood

	var tint := Color.WHITE
	var face_txt := "^ ◡ ^" if pet_id == PET_CHEFBBT else "◉ ‿ ◉"
	var show_smoke := false

	match mood:
		"ready":
			face_txt = "^ ◡ ^" if pet_id == PET_CHEFBBT else "◉ ‿ ◉"
		"carried":
			face_txt = "• o •" if pet_id == PET_CHEFBBT else "◎ o ◎"
		"flying":
			face_txt = "> ▽ <" if pet_id == PET_CHEFBBT else "✦ ▽ ✦"
		"happy":
			face_txt = "★ ◡ ★"
		"sooty":
			tint = Color(0.42, 0.38, 0.40, 1.0)
			face_txt = "> ︿ <"
			show_smoke = true
		"singed":
			tint = Color(0.48, 0.56, 0.62, 1.0)
			face_txt = "x _ x"
			show_smoke = true

	if _face_label != null:
		_face_label.text = face_txt
	if _smoke_fx != null:
		_smoke_fx.emitting = show_smoke
	if _lantern_halo != null:
		_lantern_halo.visible = (mood != "singed")

	for i in range(_body_meshes.size()):
		var mat := _body_meshes[i].material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color = _base_colors[i] * tint
