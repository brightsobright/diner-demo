extends Node3D
## 2.5D Intergalactic Cozy Diner room controller.
## Handles non-destructive warm/cool material grading, procedural cosmic sky dome,
## glowing ringed planet, rotating warp portal pad, neon diner accent & string lights,
## ambient CPUParticles3D, title showcase NPCs, and gameplay camera micro-shake.

signal room_entered
signal title_returned

@export var title_camera_pos: Vector3 = Vector3(12.2, 8.2, 15.6)
@export var title_look_target: Vector3 = Vector3(-4.2, 1.4, -1.6)
@export var title_fov: float = 40.0

@export var room_camera_pos: Vector3 = Vector3(5.2, 13.8, 14.4)
@export var room_look_target: Vector3 = Vector3(-0.3, 0.2, -1.4)
@export var room_fov: float = 38.0

const PORTAL_WORLD_POS: Vector3 = Vector3(3.8, 0.06, -8.4)

@onready var camera: Camera3D = $Camera3D
@onready var stove_glow: OmniLight3D = $Lighting/StoveAmberGlow
@onready var island_glow: OmniLight3D = $Lighting/IslandWarmGlow
@onready var pass_glow: OmniLight3D = $Lighting/PassWindowGlow
@onready var warp_glow: OmniLight3D = $Lighting/WarpPortalGlow
@onready var outpost_glow: OmniLight3D = $Lighting/OutpostBeaconGlow
@onready var grill_pan_title: Node3D = $Kitchen/Props/GrillPan_Title
@onready var stew_pot_title: Node3D = $Kitchen/Props/StewPot_Title

var _time: float = 0.0
var _in_room: bool = false
var _gameplay_mode: bool = false
var _is_transitioning: bool = false
var _current_anchor: Vector3 = Vector3.ZERO
var _current_target: Vector3 = Vector3.ZERO
var _base_stove_energy: float = 1.65
var _base_warp_energy: float = 2.05
var _base_outpost_energy: float = 1.35
var _camera_tween: Tween
var _shake_strength: float = 0.0

var _portal_outer_ring: MeshInstance3D
var _portal_inner_ring: MeshInstance3D
var _planet_node: Node3D
var _showcase_root: Node3D
var _bulb_mats: Array[StandardMaterial3D] = []
var _material_cache: Dictionary = {}


func _ready() -> void:
	_current_anchor = title_camera_pos
	_current_target = title_look_target
	if camera != null:
		camera.fov = title_fov
		camera.position = _current_anchor
		camera.look_at(_current_target, Vector3.UP)

	if stove_glow != null:
		_base_stove_energy = stove_glow.light_energy
	if warp_glow != null:
		_base_warp_energy = warp_glow.light_energy
	if outpost_glow != null:
		_base_outpost_energy = outpost_glow.light_energy

	_soften_materials()
	_build_cosmic_sky_dome()
	_build_ringed_planet()
	_build_warp_portal()
	_build_neon_sign_and_lights()
	_build_ambient_particles()
	_build_title_showcase()


func _process(delta: float) -> void:
	_time += delta

	# Warm stove flicker + cosmic portal cyan-to-magenta pulse + outpost beacon breath
	if stove_glow != null:
		stove_glow.light_energy = _base_stove_energy + sin(_time * 3.4) * 0.10 + sin(_time * 7.8) * 0.04
	if warp_glow != null:
		var pulse := 0.5 + 0.5 * sin(_time * 1.9)
		warp_glow.light_energy = _base_warp_energy + sin(_time * 2.2) * 0.28
		warp_glow.light_color = Color(0.20, 0.94, 0.88).lerp(Color(0.95, 0.45, 0.82), pulse * 0.45)
	if outpost_glow != null:
		outpost_glow.light_energy = _base_outpost_energy + sin(_time * 1.3 + 1.1) * 0.22

	if _portal_outer_ring != null:
		_portal_outer_ring.rotation.y += delta * 0.72
	if _portal_inner_ring != null:
		_portal_inner_ring.rotation.y -= delta * 1.25
	if _planet_node != null:
		_planet_node.rotation.y += delta * 0.035

	if _shake_strength > 0.001:
		_shake_strength = maxf(0.0, _shake_strength - delta * 2.6)

	if camera == null:
		return

	if _is_transitioning:
		camera.position = _current_anchor
		camera.look_at(_current_target, Vector3.UP)
		return

	var shake_offset := Vector3.ZERO
	if _shake_strength > 0.001:
		shake_offset = Vector3(
			sin(_time * 47.0) * _shake_strength,
			cos(_time * 53.0) * _shake_strength * 0.65,
			sin(_time * 39.0) * _shake_strength * 0.5
		)

	if _gameplay_mode or _in_room:
		camera.position = room_camera_pos + shake_offset
		camera.look_at(room_look_target, Vector3.UP)
	else:
		var sway := Vector3(sin(_time * 0.42) * 0.34, sin(_time * 0.65) * 0.14, cos(_time * 0.42) * 0.26)
		camera.position = title_camera_pos + sway
		camera.look_at(title_look_target, Vector3.UP)


func set_gameplay_mode(enabled: bool = true) -> void:
	_gameplay_mode = enabled
	_in_room = enabled
	if _showcase_root != null:
		_showcase_root.visible = not enabled
	# Hide static decorative cookware & idle stove steam in gameplay so KitchenStation controls active steam/smoke
	if grill_pan_title != null:
		grill_pan_title.visible = not enabled
	if stew_pot_title != null:
		stew_pot_title.visible = not enabled
	var amb := get_node_or_null("AmbientParticles")
	if amb != null:
		var gs := amb.get_node_or_null("GrillSteam") as CPUParticles3D
		if gs != null:
			gs.emitting = not enabled
		var ss := amb.get_node_or_null("StewSteam") as CPUParticles3D
		if ss != null:
			ss.emitting = not enabled
	if enabled and camera != null:
		camera.fov = room_fov
		camera.position = room_camera_pos
		camera.look_at(room_look_target, Vector3.UP)


func add_camera_shake(amount: float = 0.22) -> void:
	_shake_strength = clampf(_shake_strength + amount, 0.0, 0.42)


func enter_room(duration: float = 1.0) -> void:
	if _in_room and not _is_transitioning:
		return
	_in_room = true
	_animate_camera_to(room_camera_pos, room_look_target, room_fov, duration, func() -> void:
		room_entered.emit()
	)


func return_to_title(duration: float = 0.9) -> void:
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


func _soften_materials() -> void:
	# Non-destructive albedo & roughness grading so white tiles, walls, and vent hoods never clip.
	_grade_subtree(get_node_or_null("Architecture"), Color(0.74, 0.69, 0.65, 1.0), 0.84)
	_grade_subtree(get_node_or_null("Kitchen"), Color(0.83, 0.78, 0.73, 1.0), 0.74)
	_grade_subtree(get_node_or_null("DiningArea"), Color(0.82, 0.76, 0.70, 1.0), 0.76)
	_grade_subtree(get_node_or_null("PlanetBackdrop"), Color(0.66, 0.72, 0.90, 1.0), 0.86)


func _grade_subtree(root: Node, tint: Color, roughness: float) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var surf_count := mi.mesh.get_surface_count()
				for s in range(surf_count):
					var base_mat := mi.get_active_material(s)
					if base_mat is StandardMaterial3D:
						var cache_key := "%d_%s_%.2f" % [base_mat.get_instance_id(), tint.to_html(false), roughness]
						var graded: StandardMaterial3D
						if _material_cache.has(cache_key):
							graded = _material_cache[cache_key]
						else:
							graded = base_mat.duplicate() as StandardMaterial3D
							graded.albedo_color = graded.albedo_color * tint
							graded.roughness = maxf(graded.roughness, roughness)
							graded.metallic = minf(graded.metallic, 0.15)
							_material_cache[cache_key] = graded
						mi.set_surface_override_material(s, graded)
		for child in cur.get_children():
			stack.append(child)


func _build_cosmic_sky_dome() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never;

varying vec3 v_dir;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_dir = normalize(VERTEX);
}

void fragment() {
	vec3 d = normalize(v_dir);
	float h = clamp(d.y * 0.5 + 0.5, 0.0, 1.0);

	// Deep indigo zenith -> plum-violet mid -> teal-cosmos horizon
	vec3 col_bottom = vec3(0.035, 0.030, 0.085);
	vec3 col_horizon = vec3(0.115, 0.085, 0.220);
	vec3 col_mid = vec3(0.065, 0.115, 0.215);
	vec3 col_top = vec3(0.032, 0.028, 0.095);

	vec3 sky = mix(col_bottom, col_horizon, smoothstep(0.15, 0.48, h));
	sky = mix(sky, col_mid, smoothstep(0.45, 0.72, h));
	sky = mix(sky, col_top, smoothstep(0.68, 0.98, h));

	// Soft diagonal cosmic nebula ribbons
	float neb_a = sin(d.x * 3.8 + d.z * 2.4 + d.y * 4.2) * 0.5 + 0.5;
	float neb_b = cos(d.x * 2.3 - d.z * 4.1 + d.y * 2.8) * 0.5 + 0.5;
	float band = pow(neb_a * neb_b, 2.2) * smoothstep(0.28, 0.62, h);
	sky += vec3(0.16, 0.05, 0.22) * band * 0.85;
	sky += vec3(0.04, 0.20, 0.24) * pow(neb_b, 3.0) * smoothstep(0.32, 0.78, h) * 0.55;

	// Crisp twinkling starfield in spherical UV cells
	vec2 sph = vec2(atan(d.z, d.x) / 6.28318 + 0.5, asin(clamp(d.y, -1.0, 1.0)) / 3.14159 + 0.5);
	vec2 grid1 = sph * vec2(140.0, 70.0);
	vec2 id1 = floor(grid1);
	vec2 gv1 = fract(grid1) - 0.5;
	float r1 = hash21(id1);
	if (r1 > 0.905) {
		vec2 off = vec2(hash21(id1 + 11.3) - 0.5, hash21(id1 + 27.1) - 0.5) * 0.55;
		float dist = length(gv1 - off);
		float tw = 0.62 + 0.38 * sin(TIME * (1.8 + r1 * 4.5) + r1 * 62.0);
		float star = smoothstep(0.16, 0.02, dist) * tw;
		vec3 star_col = mix(vec3(0.78, 0.90, 1.0), vec3(1.0, 0.88, 0.72), fract(r1 * 17.0));
		sky += star_col * star * 1.15;
	}

	// Second finer star layer
	vec2 grid2 = sph * vec2(260.0, 130.0);
	vec2 id2 = floor(grid2);
	vec2 gv2 = fract(grid2) - 0.5;
	float r2 = hash21(id2 + 53.7);
	if (r2 > 0.94) {
		float dist2 = length(gv2);
		float tw2 = 0.55 + 0.45 * sin(TIME * 2.6 + r2 * 40.0);
		sky += vec3(0.85, 0.92, 1.0) * smoothstep(0.14, 0.03, dist2) * tw2 * 0.75;
	}

	ALBEDO = sky;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader

	var sphere := SphereMesh.new()
	sphere.radius = 95.0
	sphere.height = 190.0
	sphere.radial_segments = 28
	sphere.rings = 16

	var dome := MeshInstance3D.new()
	dome.name = "CosmicSkyDome"
	dome.mesh = sphere
	dome.material_override = mat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)


func _build_ringed_planet() -> void:
	_planet_node = Node3D.new()
	_planet_node.name = "RingedPlanet"
	_planet_node.position = Vector3(-11.5, 3.8, -34.0)
	add_child(_planet_node)

	var body_shader := Shader.new()
	body_shader.code = """
shader_type spatial;
render_mode unshaded;

varying vec3 v_pos;
varying vec3 v_nrm;

void vertex() {
	v_pos = normalize(VERTEX);
	v_nrm = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float y = v_pos.y;
	float band = sin(y * 14.0 + sin(v_pos.x * 4.0) * 0.45) * 0.5 + 0.5;
	float band2 = cos(y * 8.0 - v_pos.z * 2.0) * 0.5 + 0.5;
	vec3 col_a = vec3(0.82, 0.42, 0.58);
	vec3 col_b = vec3(0.36, 0.24, 0.58);
	vec3 col_c = vec3(0.95, 0.68, 0.48);
	vec3 surf = mix(col_b, col_a, band);
	surf = mix(surf, col_c, pow(band2, 2.2) * 0.48);

	// Soft twilight crescent lighting + cyan atmospheric rim
	float light_dot = clamp(dot(normalize(v_pos), normalize(vec3(0.45, 0.62, 0.64))), 0.0, 1.0);
	surf *= (0.34 + 0.85 * pow(light_dot, 0.75));
	float rim = pow(1.0 - clamp(abs(v_nrm.z), 0.0, 1.0), 2.5);
	surf += vec3(0.32, 0.86, 0.96) * rim * 0.65;

	ALBEDO = surf;
}
"""
	var body_mat := ShaderMaterial.new()
	body_mat.shader = body_shader

	var planet_mesh := SphereMesh.new()
	planet_mesh.radius = 4.3
	planet_mesh.height = 8.6
	planet_mesh.radial_segments = 28
	planet_mesh.rings = 16

	var body := MeshInstance3D.new()
	body.mesh = planet_mesh
	body.material_override = body_mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_planet_node.add_child(body)

	var ring_shader := Shader.new()
	ring_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float mask = smoothstep(0.46, 0.52, r) * (1.0 - smoothstep(0.92, 0.99, r));
	float stripes = 0.65 + 0.35 * sin(r * 46.0);
	float gap = 1.0 - 0.55 * exp(-pow((r - 0.74) * 26.0, 2.0));
	vec3 col = mix(vec3(0.98, 0.74, 0.48), vec3(0.38, 0.90, 0.95), smoothstep(0.50, 0.94, r));
	ALBEDO = col * (0.85 + 0.25 * stripes);
	ALPHA = mask * gap * 0.68;
}
"""
	var ring_mat := ShaderMaterial.new()
	ring_mat.shader = ring_shader

	var ring_quad := QuadMesh.new()
	ring_quad.size = Vector2(18.5, 18.5)

	var ring := MeshInstance3D.new()
	ring.mesh = ring_quad
	ring.material_override = ring_mat
	ring.rotation_degrees = Vector3(-68.0, 14.0, 22.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_planet_node.add_child(ring)


func _build_warp_portal() -> void:
	var portal_root := Node3D.new()
	portal_root.name = "WarpPortalFX"
	portal_root.position = PORTAL_WORLD_POS
	add_child(portal_root)

	# Glowing swirling energy disc
	var disc_shader := Shader.new()
	disc_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float swirl = sin(ang * 5.0 - TIME * 2.4 + r * 8.0) * 0.5 + 0.5;
	float rings = sin(r * 18.0 - TIME * 3.8) * 0.5 + 0.5;
	float edge = smoothstep(1.0, 0.72, r);
	float rim = smoothstep(0.62, 0.88, r) * edge;

	vec3 col_cyan = vec3(0.16, 0.95, 0.90);
	vec3 col_mag = vec3(0.95, 0.36, 0.78);
	vec3 col_gold = vec3(1.0, 0.74, 0.32);

	vec3 col = mix(col_cyan, col_mag, swirl * 0.65);
	col = mix(col, col_gold, rim * 0.55 + rings * 0.22);
	ALBEDO = col * 1.15;
	ALPHA = edge * (0.52 + 0.35 * rings);
}
"""
	var disc_mat := ShaderMaterial.new()
	disc_mat.shader = disc_shader

	var disc_quad := QuadMesh.new()
	disc_quad.size = Vector2(2.65, 2.65)
	var disc := MeshInstance3D.new()
	disc.mesh = disc_quad
	disc.material_override = disc_mat
	disc.rotation_degrees.x = -90.0
	disc.position.y = 0.08
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	portal_root.add_child(disc)

	# Outer rotating cyan-amber rune ring
	var outer_torus := TorusMesh.new()
	outer_torus.inner_radius = 1.24
	outer_torus.outer_radius = 1.38
	outer_torus.rings = 32
	outer_torus.ring_segments = 10
	var outer_mat := StandardMaterial3D.new()
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.albedo_color = Color("36F5E8")
	_portal_outer_ring = MeshInstance3D.new()
	_portal_outer_ring.mesh = outer_torus
	_portal_outer_ring.material_override = outer_mat
	_portal_outer_ring.scale = Vector3(1.0, 0.35, 1.0)
	_portal_outer_ring.position.y = 0.14
	_portal_outer_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	portal_root.add_child(_portal_outer_ring)

	# Four orbiting golden rune pips attached to outer ring
	var pip_mesh := BoxMesh.new()
	pip_mesh.size = Vector3(0.18, 0.42, 0.18)
	var pip_mat := StandardMaterial3D.new()
	pip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pip_mat.albedo_color = Color("FFB84D")
	for i in range(4):
		var ang := float(i) * PI * 0.5
		var pip := MeshInstance3D.new()
		pip.mesh = pip_mesh
		pip.material_override = pip_mat
		pip.position = Vector3(cos(ang) * 1.31, 0.12, sin(ang) * 1.31)
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_portal_outer_ring.add_child(pip)

	# Counter-rotating inner magenta ring
	var inner_torus := TorusMesh.new()
	inner_torus.inner_radius = 0.78
	inner_torus.outer_radius = 0.88
	inner_torus.rings = 24
	inner_torus.ring_segments = 8
	var inner_mat := StandardMaterial3D.new()
	inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_mat.albedo_color = Color("FF66B3")
	_portal_inner_ring = MeshInstance3D.new()
	_portal_inner_ring.mesh = inner_torus
	_portal_inner_ring.material_override = inner_mat
	_portal_inner_ring.scale = Vector3(1.0, 0.35, 1.0)
	_portal_inner_ring.position.y = 0.22
	_portal_inner_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	portal_root.add_child(_portal_inner_ring)

	# Gentle rising cyan-magenta portal sparkles
	var motes := VFXHelper.create_portal_motes_emitter()
	motes.position = Vector3(0.0, 0.25, 0.0)
	portal_root.add_child(motes)


func _build_neon_sign_and_lights() -> void:
	var trim_root := Node3D.new()
	trim_root.name = "NeonAndStringLights"
	add_child(trim_root)

	# Hanging neon diner sign above the North order window
	var sign_root := Node3D.new()
	sign_root.position = Vector3(3.65, 4.38, -5.85)
	trim_root.add_child(sign_root)

	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(3.4, 0.86, 0.16)
	var board_mat := StandardMaterial3D.new()
	board_mat.albedo_color = Color("24182E")
	board_mat.roughness = 0.65
	var board := MeshInstance3D.new()
	board.mesh = board_mesh
	board.material_override = board_mat
	sign_root.add_child(board)

	var neon_amber := StandardMaterial3D.new()
	neon_amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	neon_amber.albedo_color = Color("FF9F45")

	var neon_cyan := StandardMaterial3D.new()
	neon_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	neon_cyan.albedo_color = Color("3AF2E6")

	var bar_top := MeshInstance3D.new()
	var bar_h := BoxMesh.new()
	bar_h.size = Vector3(3.48, 0.07, 0.20)
	bar_top.mesh = bar_h
	bar_top.material_override = neon_cyan
	bar_top.position.y = 0.44
	sign_root.add_child(bar_top)

	var bar_bot := MeshInstance3D.new()
	bar_bot.mesh = bar_h
	bar_bot.material_override = neon_amber
	bar_bot.position.y = -0.44
	sign_root.add_child(bar_bot)

	var neon_label := Label3D.new()
	neon_label.text = "OPEN  •  COSMIC DINER"
	neon_label.font_size = 54
	neon_label.outline_size = 10
	neon_label.modulate = Color("FFE4A3")
	neon_label.outline_modulate = Color("B84B24")
	neon_label.pixel_size = 0.0052
	neon_label.position = Vector3(0.0, 0.0, 0.11)
	sign_root.add_child(neon_label)

	# Warm glowing string-light bulbs along North & West roof trim
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.11
	bulb_mesh.height = 0.22
	bulb_mesh.radial_segments = 8
	bulb_mesh.rings = 6

	var warm_bulb := StandardMaterial3D.new()
	warm_bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	warm_bulb.albedo_color = Color("FFD480")
	var coral_bulb := StandardMaterial3D.new()
	coral_bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	coral_bulb.albedo_color = Color("FF8C69")
	var cyan_bulb := StandardMaterial3D.new()
	cyan_bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyan_bulb.albedo_color = Color("4CEBE0")
	_bulb_mats = [warm_bulb, coral_bulb, cyan_bulb]

	# North trim bulbs (x = -5.4 to +5.4)
	for i in range(11):
		var t := float(i) / 10.0
		var x := lerpf(-5.4, 5.4, t)
		var sag := sin(t * PI * 3.0) * 0.12
		var b := MeshInstance3D.new()
		b.mesh = bulb_mesh
		b.material_override = _bulb_mats[i % 2]
		b.position = Vector3(x, 3.92 - absf(sag), -5.68)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trim_root.add_child(b)

	# West trim bulbs (z = -5.2 to +5.2)
	for i in range(10):
		var t := float(i) / 9.0
		var z := lerpf(-5.2, 5.2, t)
		var sag := sin(t * PI * 3.0) * 0.12
		var b := MeshInstance3D.new()
		b.mesh = bulb_mesh
		b.material_override = _bulb_mats[(i + 1) % 3]
		b.position = Vector3(-5.68, 3.92 - absf(sag), z)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trim_root.add_child(b)


func _build_ambient_particles() -> void:
	var amb_root := Node3D.new()
	amb_root.name = "AmbientParticles"
	add_child(amb_root)

	# Gentle steam wisps above grill & stew stove
	var steam_grill := VFXHelper.create_steam_emitter()
	steam_grill.name = "GrillSteam"
	steam_grill.position = Vector3(-2.75, 1.35, -4.6)
	amb_root.add_child(steam_grill)

	var steam_stew := VFXHelper.create_steam_emitter()
	steam_stew.name = "StewSteam"
	steam_stew.position = Vector3(-0.75, 1.48, -4.65)
	amb_root.add_child(steam_stew)

	# Warm drifting dust motes through kitchen light pools
	var dust := VFXHelper.create_dust_motes_emitter()
	dust.name = "KitchenDustMotes"
	dust.position = Vector3(0.0, 1.9, -0.5)
	amb_root.add_child(dust)


func _build_title_showcase() -> void:
	_showcase_root = Node3D.new()
	_showcase_root.name = "TitleShowcase"
	add_child(_showcase_root)

	# Chef 1 idling happily by the stove holding an Astro Burger
	var chef1 := ChefActor.new()
	chef1.name = "ShowcaseChef1"
	chef1.configure(1, 1, false, true)
	chef1.position = Vector3(-1.85, 0.0, -2.55)
	chef1.apply_network_pose(chef1.position, 0.55, false)
	_showcase_root.add_child(chef1)
	chef1.set_held_item(Recipes.make_item_dict(Recipes.DISH_ASTRO_BURGER), false)

	# Chef 2 idling near the pass window holding a Nebula Stew
	var chef2 := ChefActor.new()
	chef2.name = "ShowcaseChef2"
	chef2.configure(2, 2, false, true)
	chef2.position = Vector3(1.85, 0.0, -2.55)
	chef2.apply_network_pose(chef2.position, -0.45, false)
	_showcase_root.add_child(chef2)
	chef2.set_held_item(Recipes.make_item_dict(Recipes.DISH_NEBULA_STEW), false)

	# Friendly monster customers peeking in by the pass window & warp portal
	var slime := CustomerActor.new()
	slime.name = "ShowcaseSlime"
	slime.configure(0, "slime", Recipes.DISH_ASTRO_BURGER, PORTAL_WORLD_POS, Vector3(3.65, 0.0, -6.55), 60.0, true)
	_showcase_root.add_child(slime)

	var shroom := CustomerActor.new()
	shroom.name = "ShowcaseMushroom"
	shroom.configure(1, "mushroom", Recipes.DISH_NEBULA_STEW, PORTAL_WORLD_POS, Vector3(4.95, 0.0, -7.25), 60.0, true)
	_showcase_root.add_child(shroom)
