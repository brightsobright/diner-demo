class_name VFXHelper
extends RefCounted
## Lightweight gl_compatibility-safe 2D VFX helpers using CPUParticles2D ONLY.
## Strictly mobile-safe with zero GPU particle nodes or shadow occluders.

static var _dot_tex: ImageTexture


static func get_soft_dot_texture() -> ImageTexture:
	if _dot_tex != null:
		return _dot_tex
	var sz: int = 24
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center: Vector2 = Vector2(float(sz - 1) * 0.5, float(sz - 1) * 0.5)
	var max_r: float = float(sz) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var d: float = Vector2(float(x), float(y)).distance_to(center) / max_r
			var a: float = clampf(1.0 - d * d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	_dot_tex = ImageTexture.create_from_image(img)
	return _dot_tex


static func _make_fade_gradient(start_col: Color, end_col: Color) -> Gradient:
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	grad.colors = PackedColorArray([
		start_col,
		start_col.lerp(end_col, 0.55),
		Color(end_col.r, end_col.g, end_col.b, 0.0),
	])
	return grad


static func create_steam_emitter() -> CPUParticles2D:
	var p: CPUParticles2D = CPUParticles2D.new()
	p.texture = get_soft_dot_texture()
	p.amount = 10
	p.lifetime = 1.45
	p.preprocess = 0.6
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 12.0
	p.direction = Vector2(0.0, -1.0)
	p.spread = 22.0
	p.gravity = Vector2(0.0, -24.0)
	p.initial_velocity_min = 18.0
	p.initial_velocity_max = 38.0
	p.scale_amount_min = 0.45
	p.scale_amount_max = 1.05
	p.color_ramp = _make_fade_gradient(Color(1.0, 0.95, 0.86, 0.58), Color(0.95, 0.90, 1.0, 0.0))
	return p


static func create_smoke_emitter() -> CPUParticles2D:
	var p: CPUParticles2D = CPUParticles2D.new()
	p.texture = get_soft_dot_texture()
	p.amount = 12
	p.lifetime = 1.2
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 14.0
	p.direction = Vector2(0.0, -1.0)
	p.spread = 28.0
	p.gravity = Vector2(0.0, -32.0)
	p.initial_velocity_min = 24.0
	p.initial_velocity_max = 52.0
	p.scale_amount_min = 0.65
	p.scale_amount_max = 1.35
	p.color_ramp = _make_fade_gradient(Color(0.24, 0.16, 0.20, 0.86), Color(0.10, 0.08, 0.12, 0.0))
	return p


static func create_fire_emitter() -> CPUParticles2D:
	var p: CPUParticles2D = CPUParticles2D.new()
	p.texture = get_soft_dot_texture()
	p.amount = 14
	p.lifetime = 0.62
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 14.0
	p.direction = Vector2(0.0, -1.0)
	p.spread = 26.0
	p.gravity = Vector2(0.0, -68.0)
	p.initial_velocity_min = 36.0
	p.initial_velocity_max = 76.0
	p.scale_amount_min = 0.65
	p.scale_amount_max = 1.25
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.92, 0.34, 0.95),
		Color(1.0, 0.40, 0.14, 0.88),
		Color(0.86, 0.12, 0.20, 0.0),
	])
	p.color_ramp = grad
	return p


static func create_dust_motes_emitter() -> CPUParticles2D:
	var p: CPUParticles2D = CPUParticles2D.new()
	p.texture = get_soft_dot_texture()
	p.amount = 18
	p.lifetime = 4.6
	p.preprocess = 2.4
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(460.0, 220.0)
	p.direction = Vector2(0.2, -1.0)
	p.spread = 45.0
	p.gravity = Vector2(0.0, -3.5)
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 12.0
	p.scale_amount_min = 0.18
	p.scale_amount_max = 0.42
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.88, 0.56, 0.0),
		Color(1.0, 0.88, 0.56, 0.55),
		Color(1.0, 0.78, 0.44, 0.42),
		Color(1.0, 0.78, 0.44, 0.0),
	])
	p.color_ramp = grad
	return p


static func create_portal_motes_emitter() -> CPUParticles2D:
	var p: CPUParticles2D = CPUParticles2D.new()
	p.texture = get_soft_dot_texture()
	p.amount = 16
	p.lifetime = 1.9
	p.preprocess = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 44.0
	p.direction = Vector2(0.0, -1.0)
	p.spread = 35.0
	p.gravity = Vector2(0.0, -16.0)
	p.initial_velocity_min = 14.0
	p.initial_velocity_max = 38.0
	p.scale_amount_min = 0.22
	p.scale_amount_max = 0.55
	p.color_ramp = _make_fade_gradient(Color(0.24, 0.96, 0.92, 0.90), Color(1.0, 0.45, 0.78, 0.0))
	return p


static func spawn_burst(parent: Node2D, world_pos: Vector2, kind: String) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var p: CPUParticles2D = CPUParticles2D.new()
	p.texture = get_soft_dot_texture()
	p.one_shot = true
	p.explosiveness = 0.88

	match kind:
		"chop":
			p.amount = 10
			p.lifetime = 0.42
			p.direction = Vector2(0.0, -1.0)
			p.spread = 85.0
			p.gravity = Vector2(0.0, 290.0)
			p.initial_velocity_min = 75.0
			p.initial_velocity_max = 155.0
			p.scale_amount_min = 0.28
			p.scale_amount_max = 0.55
			p.color_ramp = _make_fade_gradient(Color("B8E62E"), Color("FF9A4D"))
		"sizzle":
			p.amount = 12
			p.lifetime = 0.50
			p.direction = Vector2(0.0, -1.0)
			p.spread = 65.0
			p.gravity = Vector2(0.0, -45.0)
			p.initial_velocity_min = 45.0
			p.initial_velocity_max = 110.0
			p.scale_amount_min = 0.28
			p.scale_amount_max = 0.62
			p.color_ramp = _make_fade_gradient(Color("FFD166"), Color("FF6B35"))
		"smoke":
			p.amount = 14
			p.lifetime = 0.85
			p.direction = Vector2(0.0, -1.0)
			p.spread = 55.0
			p.gravity = Vector2(0.0, -48.0)
			p.initial_velocity_min = 38.0
			p.initial_velocity_max = 88.0
			p.scale_amount_min = 0.55
			p.scale_amount_max = 1.25
			p.color_ramp = _make_fade_gradient(Color(0.28, 0.18, 0.22, 0.90), Color(0.10, 0.08, 0.12, 0.0))
		"dash":
			p.amount = 10
			p.lifetime = 0.38
			p.direction = Vector2(0.0, -0.4)
			p.spread = 110.0
			p.gravity = Vector2(0.0, 20.0)
			p.initial_velocity_min = 45.0
			p.initial_velocity_max = 105.0
			p.scale_amount_min = 0.38
			p.scale_amount_max = 0.78
			p.color_ramp = _make_fade_gradient(Color(1.0, 0.92, 0.78, 0.85), Color(0.92, 0.84, 0.72, 0.0))
		"portal":
			p.amount = 16
			p.lifetime = 0.78
			p.direction = Vector2(0.0, -1.0)
			p.spread = 140.0
			p.gravity = Vector2(0.0, -25.0)
			p.initial_velocity_min = 60.0
			p.initial_velocity_max = 145.0
			p.scale_amount_min = 0.32
			p.scale_amount_max = 0.72
			p.color_ramp = _make_fade_gradient(Color("3DF5E6"), Color("FF66B3"))
		"confetti":
			p.amount = 22
			p.lifetime = 0.95
			p.direction = Vector2(0.0, -1.0)
			p.spread = 95.0
			p.gravity = Vector2(0.0, 240.0)
			p.initial_velocity_min = 120.0
			p.initial_velocity_max = 240.0
			p.scale_amount_min = 0.36
			p.scale_amount_max = 0.78
			p.color_ramp = _make_fade_gradient(Color("FFE26A"), Color("26A69A"))
		"stamp":
			p.amount = 14
			p.lifetime = 0.60
			p.direction = Vector2(0.0, -1.0)
			p.spread = 90.0
			p.gravity = Vector2(0.0, 150.0)
			p.initial_velocity_min = 85.0
			p.initial_velocity_max = 165.0
			p.scale_amount_min = 0.32
			p.scale_amount_max = 0.68
			p.color_ramp = _make_fade_gradient(Color("36F5E8"), Color("FFE26A"))
		"cure":
			p.amount = 18
			p.lifetime = 0.70
			p.direction = Vector2(0.0, -1.0)
			p.spread = 140.0
			p.gravity = Vector2(0.0, -35.0)
			p.initial_velocity_min = 75.0
			p.initial_velocity_max = 165.0
			p.scale_amount_min = 0.32
			p.scale_amount_max = 0.72
			p.color_ramp = _make_fade_gradient(Color("3AF2E6"), Color("FFF7EB"))
		"extinguish":
			p.amount = 16
			p.lifetime = 0.78
			p.direction = Vector2(0.0, -1.0)
			p.spread = 70.0
			p.gravity = Vector2(0.0, -52.0)
			p.initial_velocity_min = 52.0
			p.initial_velocity_max = 115.0
			p.scale_amount_min = 0.50
			p.scale_amount_max = 1.05
			p.color_ramp = _make_fade_gradient(Color(0.55, 0.95, 0.96, 0.85), Color(0.85, 0.92, 0.96, 0.0))
		_:
			p.amount = 8
			p.lifetime = 0.34
			p.direction = Vector2(0.0, -1.0)
			p.spread = 95.0
			p.gravity = Vector2(0.0, 160.0)
			p.initial_velocity_min = 55.0
			p.initial_velocity_max = 115.0
			p.scale_amount_min = 0.28
			p.scale_amount_max = 0.56
			p.color_ramp = _make_fade_gradient(Color("FFF3D6"), Color("E07A3F"))

	parent.add_child(p)
	p.global_position = world_pos
	p.emitting = true

	var clean_time: float = p.lifetime + 0.35
	parent.get_tree().create_timer(clean_time).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)
