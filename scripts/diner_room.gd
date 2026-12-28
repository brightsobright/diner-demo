extends Node3D
## Open Landscape Occult-Cozy Diner room controller (GDD Section 3).
## Handles warm weathered-wood & brass material grading, dimmed cosmic sky dome & ringed planet,
## top-edge Freight Portal + Handoff Triangle visual props, crooked checkered floor accent,
## amber hanging lanterns, empty Demon Bar Stool accents, title showcase (chefs, peeking monsters,
## bobbing ChefBBT & J Mini pedestals), and gameplay camera micro-shake.

signal room_entered
signal title_returned

# Title screen frames the wide open bar, peeking bottom-edge monsters, chefs, and pet pedestals cleanly on the right 2/3.
@export var title_camera_pos: Vector3 = Vector3(3.6, 6.2, 13.4)
@export var title_look_target: Vector3 = Vector3(-1.4, 1.15, 0.4)
@export var title_fov: float = 40.0

# Gameplay camera looks straight across the open bar: Top Handoff Triangle -> U-Flanks -> Horizontal Bar -> Bottom Customers.
@export var room_camera_pos: Vector3 = Vector3(0.0, 12.1, 14.3)
@export var room_look_target: Vector3 = Vector3(0.0, 0.35, 0.15)
@export var room_fov: float = 41.0

const PORTAL_WORLD_POS: Vector3 = Vector3(1.5, 0.06, -5.1)
const DIAL_WORLD_POS: Vector3 = Vector3(4.3, 0.0, -5.0)
const HATCH_WORLD_POS: Vector3 = Vector3(-1.4, 0.0, -5.0)
const DEMON_STOOL_POS: Vector3 = Vector3(5.2, 0.0, 3.85)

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
var _base_stove_energy: float = 1.7
var _base_warp_energy: float = 2.1
var _base_outpost_energy: float = 0.85
var _camera_tween: Tween
var _shake_strength: float = 0.0

var _portal_outer_ring: MeshInstance3D
var _portal_inner_ring: MeshInstance3D
var _dial_wheel: Node3D
var _planet_node: Node3D
var _showcase_root: Node3D
var _lantern_pivots: Array[Node3D] = []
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
	_build_occult_cozy_accents()
	_build_ambient_particles()
	_build_title_showcase()


func _process(delta: float) -> void:
	_time += delta

	if stove_glow != null:
		stove_glow.light_energy = _base_stove_energy + sin(_time * 3.4) * 0.11 + sin(_time * 7.8) * 0.04
	if warp_glow != null:
		var pulse := 0.5 + 0.5 * sin(_time * 1.9)
		warp_glow.light_energy = _base_warp_energy + sin(_time * 2.2) * 0.25
		warp_glow.light_color = Color(0.20, 0.94, 0.88).lerp(Color(0.95, 0.42, 0.82), pulse * 0.45)
	if outpost_glow != null:
		outpost_glow.light_energy = _base_outpost_energy + sin(_time * 1.5 + 0.8) * 0.16

	if _portal_outer_ring != null:
		_portal_outer_ring.rotation.y += delta * 0.72
	if _portal_inner_ring != null:
		_portal_inner_ring.rotation.y -= delta * 1.25
	if _dial_wheel != null:
		_dial_wheel.rotation.y += delta * 0.35
	if _planet_node != null:
		_planet_node.rotation.y += delta * 0.032

	for i in range(_lantern_pivots.size()):
		var p: Node3D = _lantern_pivots[i]
		if is_instance_valid(p):
			p.rotation.z = sin(_time * 1.25 + float(i) * 1.4) * 0.045

	if _shake_strength > 0.001:
		_shake_strength = maxf(0.0, _shake_strength - delta * 2.8)

	if camera == null:
		return

	if _is_transitioning:
		camera.position = _current_anchor
		camera.look_at(_current_target, Vector3.UP)
		return

	var shake_offset := Vector3.ZERO
	if _shake_strength > 0.001:
		shake_offset = Vector3(
			sin(_time * 49.0) * _shake_strength,
			cos(_time * 55.0) * _shake_strength * 0.65,
			sin(_time * 41.0) * _shake_strength * 0.45
		)

	if _gameplay_mode or _in_room:
		camera.position = room_camera_pos + shake_offset
		camera.look_at(room_look_target, Vector3.UP)
	else:
		var sway := Vector3(sin(_time * 0.42) * 0.30, sin(_time * 0.65) * 0.12, cos(_time * 0.42) * 0.22)
		camera.position = title_camera_pos + sway
		camera.look_at(title_look_target, Vector3.UP)


func set_gameplay_mode(enabled: bool = true) -> void:
	_gameplay_mode = enabled
	_in_room = enabled
	if _showcase_root != null:
		_showcase_root.visible = not enabled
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


func add_camera_shake(amount: float = 0.20) -> void:
	_shake_strength = clampf(_shake_strength + amount, 0.0, 0.40)


func jolt_portal_dial() -> void:
	if _dial_wheel == null:
		return
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_dial_wheel, "rotation:y", _dial_wheel.rotation.y + 1.4, 0.45)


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
	# Warm weathered-wood / brass-cozy material grading so floors & counters stay rich and never blow out to white.
	_grade_subtree(get_node_or_null("Architecture"), Color(0.70, 0.63, 0.56, 1.0), 0.88)
	_grade_subtree(get_node_or_null("Kitchen"), Color(0.84, 0.76, 0.67, 1.0), 0.76)
	_grade_subtree(get_node_or_null("DiningArea"), Color(0.80, 0.70, 0.60, 1.0), 0.78)
	_grade_subtree(get_node_or_null("PlanetBackdrop"), Color(0.56, 0.60, 0.78, 1.0), 0.88)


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
							graded.metallic = minf(graded.metallic, 0.14)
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

	// Dimmed deep indigo & twilight plum sky so the cozy diner lights pop without blowing out
	vec3 col_bottom = vec3(0.025, 0.020, 0.062);
	vec3 col_horizon = vec3(0.082, 0.058, 0.155);
	vec3 col_mid = vec3(0.045, 0.082, 0.155);
	vec3 col_top = vec3(0.022, 0.018, 0.068);

	vec3 sky = mix(col_bottom, col_horizon, smoothstep(0.15, 0.48, h));
	sky = mix(sky, col_mid, smoothstep(0.45, 0.72, h));
	sky = mix(sky, col_top, smoothstep(0.68, 0.98, h));

	float neb_a = sin(d.x * 3.8 + d.z * 2.4 + d.y * 4.2) * 0.5 + 0.5;
	float neb_b = cos(d.x * 2.3 - d.z * 4.1 + d.y * 2.8) * 0.5 + 0.5;
	float band = pow(neb_a * neb_b, 2.3) * smoothstep(0.28, 0.62, h);
	sky += vec3(0.12, 0.04, 0.17) * band * 0.72;
	sky += vec3(0.03, 0.14, 0.18) * pow(neb_b, 3.0) * smoothstep(0.32, 0.78, h) * 0.45;

	vec2 sph = vec2(atan(d.z, d.x) / 6.28318 + 0.5, asin(clamp(d.y, -1.0, 1.0)) / 3.14159 + 0.5);
	vec2 grid1 = sph * vec2(140.0, 70.0);
	vec2 id1 = floor(grid1);
	vec2 gv1 = fract(grid1) - 0.5;
	float r1 = hash21(id1);
	if (r1 > 0.905) {
		vec2 off = vec2(hash21(id1 + 11.3) - 0.5, hash21(id1 + 27.1) - 0.5) * 0.55;
		float dist = length(gv1 - off);
		float tw = 0.60 + 0.40 * sin(TIME * (1.8 + r1 * 4.5) + r1 * 62.0);
		float star = smoothstep(0.16, 0.02, dist) * tw;
		vec3 star_col = mix(vec3(0.72, 0.86, 0.98), vec3(0.98, 0.84, 0.66), fract(r1 * 17.0));
		sky += star_col * star * 0.92;
	}

	vec2 grid2 = sph * vec2(260.0, 130.0);
	vec2 id2 = floor(grid2);
	vec2 gv2 = fract(grid2) - 0.5;
	float r2 = hash21(id2 + 53.7);
	if (r2 > 0.94) {
		float dist2 = length(gv2);
		float tw2 = 0.55 + 0.45 * sin(TIME * 2.6 + r2 * 40.0);
		sky += vec3(0.78, 0.86, 0.96) * smoothstep(0.14, 0.03, dist2) * tw2 * 0.58;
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
	_planet_node.position = Vector3(-9.5, 4.6, -34.0)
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
	vec3 col_a = vec3(0.74, 0.36, 0.52);
	vec3 col_b = vec3(0.30, 0.20, 0.50);
	vec3 col_c = vec3(0.88, 0.60, 0.42);
	vec3 surf = mix(col_b, col_a, band);
	surf = mix(surf, col_c, pow(band2, 2.2) * 0.44);

	float light_dot = clamp(dot(normalize(v_pos), normalize(vec3(0.45, 0.62, 0.64))), 0.0, 1.0);
	surf *= (0.30 + 0.78 * pow(light_dot, 0.75));
	float rim = pow(1.0 - clamp(abs(v_nrm.z), 0.0, 1.0), 2.5);
	surf += vec3(0.28, 0.78, 0.88) * rim * 0.55;

	ALBEDO = surf;
}
"""
	var body_mat := ShaderMaterial.new()
	body_mat.shader = body_shader

	var planet_mesh := SphereMesh.new()
	planet_mesh.radius = 4.1
	planet_mesh.height = 8.2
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
	vec3 col = mix(vec3(0.92, 0.68, 0.42), vec3(0.32, 0.82, 0.88), smoothstep(0.50, 0.94, r));
	ALBEDO = col * (0.78 + 0.22 * stripes);
	ALPHA = mask * gap * 0.60;
}
"""
	var ring_mat := ShaderMaterial.new()
	ring_mat.shader = ring_shader

	var ring_quad := QuadMesh.new()
	ring_quad.size = Vector2(17.5, 17.5)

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
	ALBEDO = col * 1.12;
	ALPHA = edge * (0.55 + 0.35 * rings);
}
"""
	var disc_mat := ShaderMaterial.new()
	disc_mat.shader = disc_shader

	var disc_quad := QuadMesh.new()
	disc_quad.size = Vector2(2.35, 2.35)
	var disc := MeshInstance3D.new()
	disc.mesh = disc_quad
	disc.material_override = disc_mat
	disc.rotation_degrees.x = -90.0
	disc.position.y = 0.08
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	portal_root.add_child(disc)

	var outer_torus := TorusMesh.new()
	outer_torus.inner_radius = 1.08
	outer_torus.outer_radius = 1.22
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

	var pip_mesh := BoxMesh.new()
	pip_mesh.size = Vector3(0.16, 0.38, 0.16)
	var pip_mat := StandardMaterial3D.new()
	pip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pip_mat.albedo_color = Color("FFB84D")
	for i in range(4):
		var ang := float(i) * PI * 0.5
		var pip := MeshInstance3D.new()
		pip.mesh = pip_mesh
		pip.material_override = pip_mat
		pip.position = Vector3(cos(ang) * 1.15, 0.12, sin(ang) * 1.15)
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_portal_outer_ring.add_child(pip)

	var inner_torus := TorusMesh.new()
	inner_torus.inner_radius = 0.68
	inner_torus.outer_radius = 0.78
	inner_torus.rings = 24
	inner_torus.ring_segments = 8
	var inner_mat := StandardMaterial3D.new()
	inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_mat.albedo_color = Color("FF66B3")
	_portal_inner_ring = MeshInstance3D.new()
	_portal_inner_ring.mesh = inner_torus
	_portal_inner_ring.material_override = inner_mat
	_portal_inner_ring.scale = Vector3(1.0, 0.35, 1.0)
	_portal_inner_ring.position.y = 0.20
	_portal_inner_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	portal_root.add_child(_portal_inner_ring)

	var motes := VFXHelper.create_portal_motes_emitter()
	motes.position = Vector3(0.0, 0.25, 0.0)
	portal_root.add_child(motes)


func _build_occult_cozy_accents() -> void:
	var root := Node3D.new()
	root.name = "OccultCozyAccents"
	add_child(root)

	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color("C89446")
	mat_brass.roughness = 0.48
	mat_brass.metallic = 0.16

	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_color = Color("5C3A28")
	mat_wood.roughness = 0.82

	var mat_dark_tile := StandardMaterial3D.new()
	mat_dark_tile.albedo_color = Color("35273A")
	mat_dark_tile.roughness = 0.88

	var mat_warm_tile := StandardMaterial3D.new()
	mat_warm_tile.albedo_color = Color("8D6C52")
	mat_warm_tile.roughness = 0.86

	# 1. Crooked checkered rift floor accent in the center chef aisle (never blocks walking)
	var checker_root := Node3D.new()
	checker_root.name = "CrookedRiftCheckers"
	checker_root.position = Vector3(0.0, 0.012, -1.1)
	checker_root.rotation.y = 0.055
	root.add_child(checker_root)

	var tile_mesh := BoxMesh.new()
	tile_mesh.size = Vector3(1.18, 0.015, 1.18)
	for gx in range(-3, 4):
		for gz in range(-1, 2):
			var mi := MeshInstance3D.new()
			mi.mesh = tile_mesh
			mi.material_override = mat_dark_tile if ((gx + gz) % 2 == 0) else mat_warm_tile
			mi.position = Vector3(float(gx) * 1.24, 0.0, float(gz) * 1.24)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			checker_root.add_child(mi)

	# 2. Weathered-wood & brass trim lip along the wide horizontal PREPARING & PLATING BAR
	var bar_trim := MeshInstance3D.new()
	var bar_box := BoxMesh.new()
	bar_box.size = Vector3(12.15, 0.09, 0.14)
	bar_trim.mesh = bar_box
	bar_trim.material_override = mat_brass
	bar_trim.position = Vector3(0.0, 0.99, 2.62)
	root.add_child(bar_trim)

	var bar_footrail := MeshInstance3D.new()
	var rail_cyl := CylinderMesh.new()
	rail_cyl.top_radius = 0.045
	rail_cyl.bottom_radius = 0.045
	rail_cyl.height = 11.8
	bar_footrail.mesh = rail_cyl
	bar_footrail.material_override = mat_brass
	bar_footrail.rotation_degrees.z = 90.0
	bar_footrail.position = Vector3(0.0, 0.22, 2.82)
	root.add_child(bar_footrail)

	# Subtle low weathered-wood back curb along z = -5.85 framing the open cosmos behind
	var back_curb := MeshInstance3D.new()
	var curb_box := BoxMesh.new()
	curb_box.size = Vector3(15.6, 0.32, 0.24)
	back_curb.mesh = curb_box
	back_curb.material_override = mat_wood
	back_curb.position = Vector3(0.0, 0.16, -5.88)
	root.add_child(back_curb)

	# 3. Warm Amber Hanging Lanterns suspended high over the bar & flanks
	var lantern_positions := [
		Vector3(-4.2, 4.2, 1.9),
		Vector3(0.0, 4.3, 1.9),
		Vector3(4.2, 4.2, 1.9),
		Vector3(-5.5, 4.1, -2.5),
		Vector3(5.5, 4.1, -2.5),
	]
	var cord_mesh := CylinderMesh.new()
	cord_mesh.top_radius = 0.02
	cord_mesh.bottom_radius = 0.02
	cord_mesh.height = 1.4
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.10
	cap_mesh.bottom_radius = 0.30
	cap_mesh.height = 0.18
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.17
	bulb_mesh.height = 0.32
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulb_mat.albedo_color = Color("FFD480")

	for lp in lantern_positions:
		var pivot := Node3D.new()
		pivot.position = lp + Vector3(0.0, 0.85, 0.0)
		root.add_child(pivot)
		_lantern_pivots.append(pivot)

		var cord := MeshInstance3D.new()
		cord.mesh = cord_mesh
		cord.material_override = mat_wood
		cord.position.y = -0.35
		cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(cord)

		var cap := MeshInstance3D.new()
		cap.mesh = cap_mesh
		cap.material_override = mat_brass
		cap.position.y = -0.92
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(cap)

		var bulb := MeshInstance3D.new()
		bulb.mesh = bulb_mesh
		bulb.material_override = bulb_mat
		bulb.position.y = -1.08
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(bulb)

	# 4. Drop Hatch brass chute ring & warm indicator glow at HATCH_WORLD_POS
	var hatch_torus := TorusMesh.new()
	hatch_torus.inner_radius = 0.56
	hatch_torus.outer_radius = 0.68
	hatch_torus.rings = 24
	hatch_torus.ring_segments = 8
	var hatch_mi := MeshInstance3D.new()
	hatch_mi.mesh = hatch_torus
	hatch_mi.material_override = mat_brass
	hatch_mi.scale = Vector3(1.0, 0.5, 1.0)
	hatch_mi.position = HATCH_WORLD_POS + Vector3(0.0, 0.24, 0.0)
	root.add_child(hatch_mi)

	var hatch_core := MeshInstance3D.new()
	var core_cyl := CylinderMesh.new()
	core_cyl.top_radius = 0.54
	core_cyl.bottom_radius = 0.54
	core_cyl.height = 0.08
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color("E07A3F")
	hatch_core.mesh = core_cyl
	hatch_core.material_override = core_mat
	hatch_core.position = HATCH_WORLD_POS + Vector3(0.0, 0.18, 0.0)
	root.add_child(hatch_core)

	# 5. Portal Dial brass & cyan spinning wheel on DIAL_WORLD_POS
	_dial_wheel = Node3D.new()
	_dial_wheel.name = "PortalDialWheel"
	_dial_wheel.position = DIAL_WORLD_POS + Vector3(0.0, 1.02, 0.0)
	root.add_child(_dial_wheel)

	var dial_ring := TorusMesh.new()
	dial_ring.inner_radius = 0.34
	dial_ring.outer_radius = 0.44
	var dial_mat := StandardMaterial3D.new()
	dial_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dial_mat.albedo_color = Color("36F5E8")
	var dial_mi := MeshInstance3D.new()
	dial_mi.mesh = dial_ring
	dial_mi.material_override = dial_mat
	dial_mi.scale = Vector3(1.0, 0.45, 1.0)
	_dial_wheel.add_child(dial_mi)

	var dial_needle := MeshInstance3D.new()
	var n_box := BoxMesh.new()
	n_box.size = Vector3(0.10, 0.12, 0.42)
	dial_needle.mesh = n_box
	dial_needle.material_override = mat_brass
	dial_needle.position = Vector3(0.0, 0.06, 0.18)
	_dial_wheel.add_child(dial_needle)

	# 6. Empty Demon Bar Stool occult ring & velvet cushion accent on bottom-right
	var demon_ring := TorusMesh.new()
	demon_ring.inner_radius = 0.52
	demon_ring.outer_radius = 0.60
	var demon_mat := StandardMaterial3D.new()
	demon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	demon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	demon_mat.albedo_color = Color(0.95, 0.32, 0.48, 0.65)
	var demon_mi := MeshInstance3D.new()
	demon_mi.mesh = demon_ring
	demon_mi.material_override = demon_mat
	demon_mi.scale = Vector3(1.0, 0.25, 1.0)
	demon_mi.position = DEMON_STOOL_POS + Vector3(0.0, 0.03, 0.0)
	demon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(demon_mi)

	var cushion := MeshInstance3D.new()
	var c_cyl := CylinderMesh.new()
	c_cyl.top_radius = 0.30
	c_cyl.bottom_radius = 0.32
	c_cyl.height = 0.08
	var c_mat := StandardMaterial3D.new()
	c_mat.albedo_color = Color("6B1D36")
	c_mat.roughness = 0.72
	cushion.mesh = c_cyl
	cushion.material_override = c_mat
	cushion.position = DEMON_STOOL_POS + Vector3(0.0, 0.72, 0.0)
	root.add_child(cushion)

	var demon_lbl := Label3D.new()
	demon_lbl.text = "EMPTY STOOL"
	demon_lbl.font_size = 24
	demon_lbl.outline_size = 7
	demon_lbl.modulate = Color(1.0, 0.62, 0.72, 0.80)
	demon_lbl.outline_modulate = Color("2A1E1C")
	demon_lbl.pixel_size = 0.0054
	demon_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	demon_lbl.position = DEMON_STOOL_POS + Vector3(0.0, 1.32, 0.0)
	root.add_child(demon_lbl)


func _build_ambient_particles() -> void:
	var amb_root := Node3D.new()
	amb_root.name = "AmbientParticles"
	add_child(amb_root)

	var steam_grill := VFXHelper.create_steam_emitter()
	steam_grill.name = "GrillSteam"
	steam_grill.position = Vector3(6.85, 1.38, -2.5)
	amb_root.add_child(steam_grill)

	var steam_stew := VFXHelper.create_steam_emitter()
	steam_stew.name = "StewSteam"
	steam_stew.position = Vector3(6.85, 1.48, 1.5)
	amb_root.add_child(steam_stew)

	var dust := VFXHelper.create_dust_motes_emitter()
	dust.name = "KitchenDustMotes"
	dust.position = Vector3(0.0, 1.8, -0.5)
	amb_root.add_child(dust)


func _build_title_showcase() -> void:
	_showcase_root = Node3D.new()
	_showcase_root.name = "TitleShowcase"
	add_child(_showcase_root)

	# Idle chefs behind the wide open preparing & plating bar facing the guests
	var chef1 := ChefActor.new()
	chef1.name = "ShowcaseChef1"
	chef1.configure(1, 1, false, true)
	chef1.position = Vector3(-1.35, 0.0, 0.45)
	chef1.apply_network_pose(chef1.position, 0.15, false)
	_showcase_root.add_child(chef1)
	chef1.set_held_item(Recipes.make_item_dict(Recipes.DISH_ASTRO_BURGER), false)

	var chef2 := ChefActor.new()
	chef2.name = "ShowcaseChef2"
	chef2.configure(2, 2, false, true)
	chef2.position = Vector3(2.15, 0.0, 0.35)
	chef2.apply_network_pose(chef2.position, -0.22, false)
	_showcase_root.add_child(chef2)
	chef2.set_held_item(Recipes.make_item_dict(Recipes.DISH_NEBULA_STEW), false)

	# Expressive pet guides bobbing on their kitchen pedestals!
	var bbt := GuidePet.new()
	bbt.name = "ShowcaseChefBBT"
	bbt.configure(GuidePet.PET_CHEFBBT, GuidePet.CHEFBBT_PEDESTAL, true)
	_showcase_root.add_child(bbt)

	var jmini := GuidePet.new()
	jmini.name = "ShowcaseJMini"
	jmini.configure(GuidePet.PET_J_MINI, GuidePet.J_MINI_PEDESTAL, true)
	_showcase_root.add_child(jmini)

	# Friendly monster guests peeking up across the open bottom bar!
	var slime := CustomerActor.new()
	slime.name = "ShowcaseSlime"
	slime.configure(0, "slime", Recipes.DISH_ASTRO_BURGER, Vector3(-2.8, 0.0, 3.85), Vector3(-2.8, 0.0, 3.85), 100.0, true)
	_showcase_root.add_child(slime)

	var shroom := CustomerActor.new()
	shroom.name = "ShowcaseMushroom"
	shroom.configure(1, "mushroom", Recipes.DISH_NEBULA_STEW, Vector3(0.0, 0.0, 3.85), Vector3(0.0, 0.0, 3.85), 100.0, true)
	_showcase_root.add_child(shroom)

	var golem := CustomerActor.new()
	golem.name = "ShowcaseGolem"
	golem.configure(2, "golem", Recipes.DISH_VEGGIE_BURGER, Vector3(2.8, 0.0, 3.85), Vector3(2.8, 0.0, 3.85), 100.0, true)
	_showcase_root.add_child(golem)
