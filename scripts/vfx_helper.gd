class_name VFXHelper
extends RefCounted
## Lightweight gl_compatibility-safe VFX helpers: radial contact shadows and CPUParticles3D effects.

static var _shadow_texture: ImageTexture
static var _particle_mesh_sphere: SphereMesh
static var _particle_mesh_box: BoxMesh


static func get_radial_shadow_texture() -> ImageTexture:
	if _shadow_texture != null:
		return _shadow_texture

	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(float(size - 1) * 0.5, float(size - 1) * 0.5)
	var max_r := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(float(x), float(y)).distance_to(center) / max_r
			var a := clampf(1.0 - d * d, 0.0, 1.0)
			a = a * a * 0.72
			img.set_pixel(x, y, Color(0.06, 0.04, 0.10, a))
	_shadow_texture = ImageTexture.create_from_image(img)
	return _shadow_texture


static func create_contact_shadow(radius: float = 0.65, alpha: float = 0.75) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = get_radial_shadow_texture()
	mat.albedo_color = Color(1.0, 1.0, 1.0, alpha)

	var mi := MeshInstance3D.new()
	mi.name = "ContactShadow"
	mi.mesh = quad
	mi.material_override = mat
	mi.rotation_degrees.x = -90.0
	mi.position.y = 0.025
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _get_particle_sphere() -> SphereMesh:
	if _particle_mesh_sphere == null:
		var m := SphereMesh.new()
		m.radius = 0.08
		m.height = 0.16
		m.radial_segments = 6
		m.rings = 4
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		m.material = mat
		_particle_mesh_sphere = m
	return _particle_mesh_sphere


static func _get_particle_box() -> BoxMesh:
	if _particle_mesh_box == null:
		var m := BoxMesh.new()
		m.size = Vector3(0.10, 0.10, 0.10)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		m.material = mat
		_particle_mesh_box = m
	return _particle_mesh_box


static func _make_fade_gradient(start_col: Color, end_col: Color) -> Gradient:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	grad.colors = PackedColorArray([start_col, start_col.lerp(end_col, 0.55), Color(end_col.r, end_col.g, end_col.b, 0.0)])
	return grad


static func create_steam_emitter() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _get_particle_sphere()
	p.amount = 10
	p.lifetime = 1.65
	p.preprocess = 0.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.22
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 18.0
	p.gravity = Vector3(0.0, 0.35, 0.0)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.72
	p.scale_amount_min = 0.65
	p.scale_amount_max = 1.45
	p.color_ramp = _make_fade_gradient(Color(1.0, 0.94, 0.84, 0.55), Color(0.95, 0.92, 1.0, 0.0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func create_smoke_emitter() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _get_particle_sphere()
	p.amount = 12
	p.lifetime = 1.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.24
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 26.0
	p.gravity = Vector3(0.0, 0.5, 0.0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.0
	p.scale_amount_min = 0.9
	p.scale_amount_max = 1.8
	p.color_ramp = _make_fade_gradient(Color(0.24, 0.16, 0.20, 0.85), Color(0.12, 0.10, 0.14, 0.0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func create_fire_emitter() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _get_particle_sphere()
	p.amount = 14
	p.lifetime = 0.65
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.26
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 24.0
	p.gravity = Vector3(0.0, 1.4, 0.0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.6
	p.scale_amount_min = 0.85
	p.scale_amount_max = 1.65
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.90, 0.30, 0.95),
		Color(1.0, 0.36, 0.16, 0.85),
		Color(0.85, 0.12, 0.22, 0.0),
	])
	p.color_ramp = grad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func create_dust_motes_emitter() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _get_particle_sphere()
	p.amount = 22
	p.lifetime = 4.6
	p.preprocess = 2.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(4.8, 1.6, 4.4)
	p.direction = Vector3(0.2, 1.0, -0.1)
	p.spread = 45.0
	p.gravity = Vector3(0.0, 0.04, 0.0)
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.22
	p.scale_amount_min = 0.22
	p.scale_amount_max = 0.48
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.86, 0.56, 0.0),
		Color(1.0, 0.86, 0.56, 0.58),
		Color(1.0, 0.78, 0.45, 0.45),
		Color(1.0, 0.78, 0.45, 0.0),
	])
	p.color_ramp = grad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func create_portal_motes_emitter() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _get_particle_sphere()
	p.amount = 18
	p.lifetime = 2.0
	p.preprocess = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.15
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 22.0
	p.gravity = Vector3(0.0, 0.3, 0.0)
	p.initial_velocity_min = 0.45
	p.initial_velocity_max = 1.15
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.75
	p.color_ramp = _make_fade_gradient(Color(0.25, 0.96, 0.92, 0.9), Color(1.0, 0.45, 0.78, 0.0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func spawn_burst(parent: Node3D, world_pos: Vector3, kind: String) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.88
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	match kind:
		"chop":
			p.mesh = _get_particle_box()
			p.amount = 10
			p.lifetime = 0.45
			p.direction = Vector3(0.0, 1.0, 0.0)
			p.spread = 70.0
			p.gravity = Vector3(0.0, -7.5, 0.0)
			p.initial_velocity_min = 1.6
			p.initial_velocity_max = 3.0
			p.scale_amount_min = 0.45
			p.scale_amount_max = 0.85
			p.color_ramp = _make_fade_gradient(Color("B8E62E"), Color("FF9A4D"))
		"sizzle":
			p.mesh = _get_particle_sphere()
			p.amount = 12
			p.lifetime = 0.55
			p.direction = Vector3(0.0, 1.0, 0.0)
			p.spread = 50.0
			p.gravity = Vector3(0.0, 1.2, 0.0)
			p.initial_velocity_min = 1.0
			p.initial_velocity_max = 2.2
			p.scale_amount_min = 0.4
			p.scale_amount_max = 0.85
			p.color_ramp = _make_fade_gradient(Color("FFD166"), Color("FF6B35"))
		"smoke":
			p.mesh = _get_particle_sphere()
			p.amount = 14
			p.lifetime = 0.9
			p.direction = Vector3(0.0, 1.0, 0.0)
			p.spread = 45.0
			p.gravity = Vector3(0.0, 0.8, 0.0)
			p.initial_velocity_min = 0.8
			p.initial_velocity_max = 1.8
			p.scale_amount_min = 0.8
			p.scale_amount_max = 1.6
			p.color_ramp = _make_fade_gradient(Color(0.28, 0.18, 0.22, 0.9), Color(0.10, 0.08, 0.12, 0.0))
		"dash":
			p.mesh = _get_particle_sphere()
			p.amount = 10
			p.lifetime = 0.42
			p.direction = Vector3(0.0, 0.5, 0.0)
			p.spread = 80.0
			p.gravity = Vector3(0.0, -0.5, 0.0)
			p.initial_velocity_min = 1.0
			p.initial_velocity_max = 2.2
			p.scale_amount_min = 0.55
			p.scale_amount_max = 1.05
			p.color_ramp = _make_fade_gradient(Color(1.0, 0.92, 0.78, 0.85), Color(0.92, 0.84, 0.72, 0.0))
		"portal":
			p.mesh = _get_particle_sphere()
			p.amount = 18
			p.lifetime = 0.85
			p.direction = Vector3(0.0, 1.0, 0.0)
			p.spread = 65.0
			p.gravity = Vector3(0.0, 0.5, 0.0)
			p.initial_velocity_min = 1.4
			p.initial_velocity_max = 3.2
			p.scale_amount_min = 0.45
			p.scale_amount_max = 0.95
			p.color_ramp = _make_fade_gradient(Color("3DF5E6"), Color("FF66B3"))
		"confetti":
			p.mesh = _get_particle_box()
			p.amount = 22
			p.lifetime = 1.05
			p.direction = Vector3(0.0, 1.0, 0.0)
			p.spread = 75.0
			p.gravity = Vector3(0.0, -5.2, 0.0)
			p.initial_velocity_min = 2.6
			p.initial_velocity_max = 5.0
			p.scale_amount_min = 0.55
			p.scale_amount_max = 1.1
			p.color_ramp = _make_fade_gradient(Color("FFE26A"), Color("26A69A"))
		"stamp":
			p.mesh = _get_particle_box()
			p.amount = 14
			p.lifetime = 0.65
			p.direction = Vector3(0.0, 1.0, 0.0)
			p.spread = 65.0
			p.gravity = Vector3(0.0, -3.2, 0.0)
			p.initial_velocity_min = 1.8
			p.initial_velocity_max = 3.4
			p.scale_amount_min = 0.45
			p.scale_amount_max = 0.90
			p.color_ramp = _make_fade_gradient(Color("36F5E8"), Color("FFE26A"))
		"cure":
			p.mesh = _get_particle_sphere()
			p.amount = 18
			p.lifetime = 0.75
			p.direction = Vector3(0.0, 1.0, 0.0)
			p.spread = 75.0
			p.gravity = Vector3(0.0, 0.6, 0.0)
			p.initial_velocity_min = 1.6
			p.initial_velocity_max = 3.4
			p.scale_amount_min = 0.45
			p.scale_amount_max = 0.95
			p.color_ramp = _make_fade_gradient(Color("3AF2E6"), Color("FFF7EB"))
		"extinguish":
			p.mesh = _get_particle_sphere()
			p.amount = 16
			p.lifetime = 0.85
			p.direction = Vector3(0.0, 1.0, 0.0)
			p.spread = 58.0
			p.gravity = Vector3(0.0, 0.9, 0.0)
			p.initial_velocity_min = 1.2
			p.initial_velocity_max = 2.4
			p.scale_amount_min = 0.70
			p.scale_amount_max = 1.45
			p.color_ramp = _make_fade_gradient(Color(0.55, 0.95, 0.96, 0.85), Color(0.85, 0.92, 0.96, 0.0))
		_:
			p.mesh = _get_particle_sphere()
			p.amount = 8
			p.lifetime = 0.35
			p.direction = Vector3(0.0, 1.0, 0.0)
			p.spread = 75.0
			p.gravity = Vector3(0.0, -3.5, 0.0)
			p.initial_velocity_min = 1.2
			p.initial_velocity_max = 2.4
			p.scale_amount_min = 0.4
			p.scale_amount_max = 0.75
			p.color_ramp = _make_fade_gradient(Color("FFF3D6"), Color("E07A3F"))

	parent.add_child(p)
	p.global_position = world_pos
	p.emitting = true

	var clean_time := p.lifetime + 0.35
	parent.get_tree().create_timer(clean_time).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)
