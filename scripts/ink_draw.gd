class_name InkDraw
extends RefCounted
## Comic-ink 2.5D illustrated drawing primitives for BETWEEN BITES.
## Target aesthetic: warm espresso ink outlines (#261812, 3-5px), chunky rounded silhouettes,
## painterly highlights/shadows, and zero plastic/void feel (gl_compatibility-safe CanvasItem drawing).

const INK: Color = Color("261812")
const INK_SOFT: Color = Color("3B251B")
const WOOD_DARK: Color = Color("4A2E20")
const WOOD_MID: Color = Color("6B442E")
const WOOD_WARM: Color = Color("8A5B3E")
const WOOD_LIGHT: Color = Color("B58258")
const BRASS: Color = Color("D4A24C")
const BRASS_HI: Color = Color("F2CE7E")
const BRASS_DARK: Color = Color("8F6224")
const COPPER: Color = Color("C46F3B")
const COPPER_HI: Color = Color("E69A64")
const CREAM: Color = Color("F7ECD8")
const PARCHMENT: Color = Color("EFE0C4")
const PORTAL_TEAL: Color = Color("36F5E8")
const PORTAL_MAG: Color = Color("FF66B3")
const GOLD_GLOW: Color = Color("FFE26A")

static var _glow_cache: Dictionary = {}
static var _add_mat: CanvasItemMaterial


static func get_additive_material() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat


static func create_radial_glow_texture(center_col: Color, size_px: int = 128) -> GradientTexture2D:
	var key: String = "%s_%d" % [center_col.to_html(true), size_px]
	if _glow_cache.has(key):
		return _glow_cache[key] as GradientTexture2D

	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.42, 0.78, 1.0])
	grad.colors = PackedColorArray([
		center_col,
		Color(center_col.r, center_col.g, center_col.b, center_col.a * 0.48),
		Color(center_col.r, center_col.g, center_col.b, center_col.a * 0.12),
		Color(center_col.r, center_col.g, center_col.b, 0.0),
	])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = grad
	tex.width = size_px
	tex.height = size_px
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	_glow_cache[key] = tex
	return tex


static func make_rounded_rect_points(rect: Rect2, radius: float, segs: int = 5) -> PackedVector2Array:
	var r: float = minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
	var pts: PackedVector2Array = PackedVector2Array()
	if r <= 0.5:
		pts.append(rect.position)
		pts.append(Vector2(rect.end.x, rect.position.y))
		pts.append(rect.end)
		pts.append(Vector2(rect.position.x, rect.end.y))
		return pts

	var corners: Array[Vector2] = [
		Vector2(rect.end.x - r, rect.position.y + r),
		Vector2(rect.end.x - r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.position.y + r),
	]
	var start_angles: Array[float] = [-PI * 0.5, 0.0, PI * 0.5, PI]
	for ci: int in range(4):
		var c: Vector2 = corners[ci]
		var a0: float = start_angles[ci]
		for si: int in range(segs + 1):
			var ang: float = a0 + (PI * 0.5) * (float(si) / float(segs))
			pts.append(c + Vector2(cos(ang) * r, sin(ang) * r))
	return pts


static func draw_rrect(ci: CanvasItem, rect: Rect2, radius: float, fill: Color, outline: Color = INK, width: float = 3.5) -> void:
	var pts: PackedVector2Array = make_rounded_rect_points(rect, radius, 4)
	if fill.a > 0.001:
		ci.draw_colored_polygon(pts, fill)
	if width > 0.0 and outline.a > 0.001:
		var loop: PackedVector2Array = pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, outline, width, true)


static func draw_ellipse_filled(ci: CanvasItem, center: Vector2, rx: float, ry: float, fill: Color, outline: Color = Color(0, 0, 0, 0), width: float = 0.0, segs: int = 24) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(segs):
		var ang: float = TAU * (float(i) / float(segs))
		pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	if fill.a > 0.001:
		ci.draw_colored_polygon(pts, fill)
	if width > 0.0 and outline.a > 0.001:
		var loop: PackedVector2Array = pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, outline, width, true)


static func draw_contact_shadow(ci: CanvasItem, center: Vector2, rx: float, ry: float, alpha: float = 0.36) -> void:
	draw_ellipse_filled(ci, center, rx * 1.08, ry * 1.12, Color(0.08, 0.04, 0.05, alpha * 0.45))
	draw_ellipse_filled(ci, center, rx, ry, Color(0.08, 0.04, 0.05, alpha))


static func draw_circle_ink(ci: CanvasItem, center: Vector2, radius: float, fill: Color, outline: Color = INK, width: float = 3.5) -> void:
	ci.draw_circle(center, radius, fill)
	if width > 0.0 and outline.a > 0.001:
		ci.draw_arc(center, radius, 0.0, TAU, 28, outline, width, true)


static func draw_brass_rivets(ci: CanvasItem, points: Array[Vector2], radius: float = 2.6) -> void:
	for p: Vector2 in points:
		ci.draw_circle(p + Vector2(0.0, 1.0), radius + 0.6, INK)
		ci.draw_circle(p, radius, BRASS)
		ci.draw_circle(p - Vector2(0.7, 0.8), radius * 0.45, BRASS_HI)


static func draw_target_halo(ci: CanvasItem, rect: Rect2, radius: float, pulse_t: float, accent: Color = GOLD_GLOW) -> void:
	var grow: float = 4.0 + sin(pulse_t * 6.0) * 2.0
	var outer: Rect2 = rect.grow(grow)
	draw_rrect(ci, outer, radius + 4.0, Color(accent.r, accent.g, accent.b, 0.18), CREAM, 6.0)
	draw_rrect(ci, rect.grow(grow - 2.0), radius + 2.0, Color(0, 0, 0, 0), accent, 3.5)


static func draw_action_pill(ci: CanvasItem, anchor: Vector2, text: String, accent: Color, font: Font) -> void:
	if text.is_empty():
		return
	var f: Font = font if font != null else ThemeDB.fallback_font
	var fsize: int = 14
	var sz: Vector2 = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
	var pw: float = maxf(54.0, sz.x + 20.0)
	var ph: float = 26.0
	var rect: Rect2 = Rect2(anchor.x - pw * 0.5, anchor.y - ph, pw, ph)
	draw_rrect(ci, Rect2(rect.position + Vector2(0.0, 3.0), rect.size), 11.0, Color(0.10, 0.06, 0.05, 0.72), Color(0, 0, 0, 0), 0.0)
	draw_rrect(ci, rect, 11.0, accent, INK, 3.0)
	# Crisp cream top sheen
	draw_rrect(ci, Rect2(rect.position.x + 5.0, rect.position.y + 3.0, rect.size.x - 10.0, 4.0), 2.0, Color(1.0, 0.98, 0.92, 0.34), Color(0, 0, 0, 0), 0.0)
	var tx: float = rect.position.x + (pw - sz.x) * 0.5
	var ty: float = rect.position.y + ph * 0.5 + 5.0
	ci.draw_string_outline(f, Vector2(tx, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 5, INK)
	ci.draw_string(f, Vector2(tx, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, CREAM)


static func draw_beacon_arrow(ci: CanvasItem, anchor: Vector2, bob_t: float) -> void:
	var y_off: float = sin(bob_t * 5.2) * 6.0
	var p: Vector2 = anchor + Vector2(0.0, y_off)
	# Soft golden glow behind arrow
	ci.draw_circle(p + Vector2(0.0, -10.0), 17.0, Color(1.0, 0.88, 0.40, 0.24))
	var pts: PackedVector2Array = PackedVector2Array([
		p + Vector2(0.0, 6.0),
		p + Vector2(-14.0, -10.0),
		p + Vector2(-6.0, -10.0),
		p + Vector2(-6.0, -24.0),
		p + Vector2(6.0, -24.0),
		p + Vector2(6.0, -10.0),
		p + Vector2(14.0, -10.0),
	])
	ci.draw_colored_polygon(pts, GOLD_GLOW)
	var loop: PackedVector2Array = pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, INK, 3.5, true)
	# Inner highlight glint
	ci.draw_line(p + Vector2(-2.0, -20.0), p + Vector2(-2.0, -6.0), Color("FFF9DB"), 2.4, true)


static func draw_food_item(ci: CanvasItem, item: Dictionary, pos: Vector2, scale_f: float = 1.0) -> void:
	if Recipes.is_empty_item(item):
		return
	var kind: String = str(item.get("kind", ""))
	if Recipes.is_pet_item(kind):
		return
	var custom_tex: Texture2D = ArtLoader.get_custom_texture("item_" + kind)
	if custom_tex != null:
		var sz: Vector2 = Vector2(36.0, 36.0) * scale_f
		ci.draw_texture_rect(custom_tex, Rect2(pos - sz * 0.5, sz), false)
		return

	draw_food_kind(ci, kind, pos, scale_f, bool(item.get("maillard", false)), str(item.get("grade", "clean")))

	if kind == Recipes.ITEM_PLATE:
		var extras: Array = item.get("extras", [])
		var y_off: float = -4.0 * scale_f
		for extra: Variant in extras:
			draw_food_kind(ci, str(extra), pos + Vector2(0.0, y_off), scale_f * 0.82, bool(item.get("maillard", false)), str(item.get("grade", "clean")))
			y_off -= 6.5 * scale_f


static func draw_food_kind(ci: CanvasItem, kind: String, pos: Vector2, s: float = 1.0, maillard: bool = false, grade: String = "clean") -> void:
	match kind:
		Recipes.ITEM_PLATE:
			draw_ellipse_filled(ci, pos + Vector2(0.0, 3.0 * s), 19.0 * s, 11.0 * s, Color(0.10, 0.06, 0.05, 0.28))
			draw_ellipse_filled(ci, pos, 19.0 * s, 11.0 * s, Color("F6EFE3"), INK, 3.0 * s)
			draw_ellipse_filled(ci, pos + Vector2(0.0, 0.5 * s), 13.0 * s, 7.0 * s, Color("E3D7C4"), Color("BFB09B"), 1.6 * s)
			ci.draw_arc(pos - Vector2(3.0 * s, 2.0 * s), 7.0 * s, PI * 1.05, PI * 1.65, 8, Color("FFFFFF"), 2.0 * s, true)

		Recipes.ITEM_BUN:
			draw_ellipse_filled(ci, pos + Vector2(0.0, 5.0 * s), 16.0 * s, 8.0 * s, Color("C9853A"), INK, 3.0 * s)
			draw_ellipse_filled(ci, pos - Vector2(0.0, 1.5 * s), 16.5 * s, 11.5 * s, Color("F2B657"), INK, 3.2 * s)
			draw_ellipse_filled(ci, pos - Vector2(2.5 * s, 5.5 * s), 9.0 * s, 4.2 * s, Color("FFE09A"))
			for seed_off: Vector2 in [Vector2(-6.0, -5.0), Vector2(0.0, -7.0), Vector2(6.5, -4.5), Vector2(-2.0, -2.5), Vector2(4.0, -1.8)]:
				draw_ellipse_filled(ci, pos + seed_off * s, 2.0 * s, 1.1 * s, CREAM)

		Recipes.ITEM_PATTY_RAW:
			draw_ellipse_filled(ci, pos + Vector2(0.0, 3.0 * s), 15.5 * s, 9.0 * s, Color("B54A4A"), INK, 3.0 * s)
			draw_ellipse_filled(ci, pos - Vector2(0.0, 1.0 * s), 15.5 * s, 8.8 * s, Color("E87474"), INK, 3.0 * s)
			for fleck: Vector2 in [Vector2(-6.0, -2.0), Vector2(4.0, -3.0), Vector2(0.0, 1.5), Vector2(7.0, 0.5), Vector2(-4.0, 2.0)]:
				ci.draw_circle(pos + fleck * s, 1.7 * s, Color("FFD4CC"))

		Recipes.ITEM_PATTY_COOKED:
			var base_col: Color = Color("6B3420") if grade == "clean" else Color("9E5B45")
			var top_col: Color = Color("8C4828") if grade == "clean" else Color("BA6D54")
			draw_ellipse_filled(ci, pos + Vector2(0.0, 3.0 * s), 15.5 * s, 9.0 * s, base_col, INK, 3.0 * s)
			draw_ellipse_filled(ci, pos - Vector2(0.0, 1.0 * s), 15.5 * s, 8.8 * s, top_col, INK, 3.0 * s)
			# Searing grill marks
			for gx: float in [-7.0, 0.0, 7.0]:
				ci.draw_line(pos + Vector2((gx - 2.5) * s, -4.5 * s), pos + Vector2((gx + 2.5) * s, 2.5 * s), INK, 2.6 * s, true)
			if maillard:
				ci.draw_circle(pos + Vector2(11.0 * s, -7.0 * s), 3.6 * s, GOLD_GLOW)
				ci.draw_circle(pos + Vector2(11.0 * s, -7.0 * s), 1.8 * s, CREAM)

		Recipes.ITEM_LETTUCE_RAW:
			for off: Vector2 in [Vector2(-7.0, 1.0), Vector2(7.0, 1.0), Vector2(-4.0, -5.0), Vector2(4.5, -5.0), Vector2(0.0, 0.0)]:
				draw_circle_ink(ci, pos + off * s, 9.0 * s, Color("5DC756"), INK, 2.8 * s)
			draw_circle_ink(ci, pos - Vector2(1.0 * s, 2.5 * s), 6.5 * s, Color("99E866"), Color("398838"), 1.6 * s)
			ci.draw_line(pos - Vector2(3.0 * s, 3.0 * s), pos + Vector2(2.0 * s, 2.0 * s), Color("D7FFAE"), 2.0 * s, true)

		Recipes.ITEM_LETTUCE_CHOPPED:
			for off: Vector2 in [Vector2(-8.0, 2.0), Vector2(0.0, 3.0), Vector2(8.0, 2.0), Vector2(-5.0, -3.0), Vector2(5.0, -3.0), Vector2(0.0, -4.0)]:
				draw_ellipse_filled(ci, pos + off * s, 6.2 * s, 3.6 * s, Color("6BD65B"), INK, 2.2 * s)
			draw_ellipse_filled(ci, pos - Vector2(0.0, 2.0 * s), 5.0 * s, 2.8 * s, Color("B8F56E"))

		Recipes.ITEM_TOMATO_RAW:
			draw_circle_ink(ci, pos + Vector2(0.0, 1.0 * s), 12.5 * s, Color("E53935"), INK, 3.2 * s)
			draw_ellipse_filled(ci, pos - Vector2(4.2 * s, 3.0 * s), 3.6 * s, 2.2 * s, Color("FF9A8B"))
			# Star green stem calyx
			var stem: PackedVector2Array = PackedVector2Array([
				pos + Vector2(0.0, -12.0 * s),
				pos + Vector2(3.0 * s, -8.0 * s),
				pos + Vector2(7.5 * s, -9.5 * s),
				pos + Vector2(2.0 * s, -5.5 * s),
				pos + Vector2(-2.0 * s, -5.5 * s),
				pos + Vector2(-7.5 * s, -9.5 * s),
				pos + Vector2(-3.0 * s, -8.0 * s),
			])
			ci.draw_colored_polygon(stem, Color("53B847"))
			ci.draw_polyline(stem, INK, 2.0 * s, true)

		Recipes.ITEM_TOMATO_CHOPPED:
			for off: Vector2 in [Vector2(-5.5, 2.0), Vector2(5.5, 2.0), Vector2(0.0, -2.5)]:
				draw_ellipse_filled(ci, pos + off * s, 9.2 * s, 5.6 * s, Color("E53935"), INK, 2.6 * s)
				draw_ellipse_filled(ci, pos + off * s, 6.5 * s, 3.6 * s, Color("FF786B"))
				ci.draw_circle(pos + (off + Vector2(-2.5, 0.0)) * s, 1.2 * s, GOLD_GLOW)
				ci.draw_circle(pos + (off + Vector2(2.5, 0.0)) * s, 1.2 * s, GOLD_GLOW)

		Recipes.ITEM_CARROT_RAW:
			var body: PackedVector2Array = PackedVector2Array([
				pos + Vector2(-13.0 * s, 5.0 * s),
				pos + Vector2(6.0 * s, -7.0 * s),
				pos + Vector2(11.0 * s, -1.0 * s),
				pos + Vector2(-10.0 * s, 9.0 * s),
			])
			ci.draw_colored_polygon(body, Color("F58229"))
			var loop: PackedVector2Array = body.duplicate()
			loop.append(body[0])
			ci.draw_polyline(loop, INK, 3.0 * s, true)
			# Leafy green tuft
			ci.draw_line(pos + Vector2(8.0 * s, -4.0 * s), pos + Vector2(15.0 * s, -10.0 * s), Color("53B847"), 3.2 * s, true)
			ci.draw_line(pos + Vector2(8.0 * s, -4.0 * s), pos + Vector2(15.5 * s, -4.0 * s), Color("7AD656"), 3.0 * s, true)
			ci.draw_line(pos + Vector2(8.0 * s, -4.0 * s), pos + Vector2(10.0 * s, -12.0 * s), Color("53B847"), 3.0 * s, true)

		Recipes.ITEM_CARROT_CHOPPED:
			for off: Vector2 in [Vector2(-6.0, 2.5), Vector2(6.0, 2.5), Vector2(0.0, -2.5)]:
				draw_ellipse_filled(ci, pos + off * s, 6.8 * s, 4.6 * s, Color("F58229"), INK, 2.5 * s)
				draw_ellipse_filled(ci, pos + off * s, 3.2 * s, 2.0 * s, Color("FFB866"))

		Recipes.ITEM_BURNT:
			draw_ellipse_filled(ci, pos + Vector2(0.0, 2.0 * s), 14.0 * s, 9.0 * s, Color("2B2326"), INK, 3.0 * s)
			draw_circle_ink(ci, pos + Vector2(-4.0 * s, -2.0 * s), 6.5 * s, Color("3A3035"), INK, 2.4 * s)
			draw_circle_ink(ci, pos + Vector2(5.0 * s, -1.5 * s), 5.8 * s, Color("332A2E"), INK, 2.4 * s)
			ci.draw_line(pos + Vector2(-4.0 * s, -11.0 * s), pos + Vector2(-2.0 * s, -17.0 * s), Color("7E7078"), 2.2 * s, true)
			ci.draw_line(pos + Vector2(4.0 * s, -10.0 * s), pos + Vector2(6.0 * s, -16.0 * s), Color("7E7078"), 2.2 * s, true)

		Recipes.DISH_ASTRO_BURGER:
			draw_food_kind(ci, Recipes.ITEM_PLATE, pos + Vector2(0.0, 5.0 * s), s * 1.05)
			draw_ellipse_filled(ci, pos + Vector2(0.0, 2.0 * s), 13.5 * s, 6.2 * s, Color("D49242"), INK, 2.6 * s)
			draw_ellipse_filled(ci, pos - Vector2(0.0, 2.0 * s), 14.5 * s, 6.6 * s, Color("7B3D22"), INK, 2.6 * s)
			# Melted cheddar triangle
			var chz: PackedVector2Array = PackedVector2Array([
				pos + Vector2(-12.0 * s, -4.5 * s),
				pos + Vector2(12.0 * s, -4.5 * s),
				pos + Vector2(3.0 * s, 2.0 * s),
			])
			ci.draw_colored_polygon(chz, Color("FFD147"))
			draw_ellipse_filled(ci, pos - Vector2(0.0, 7.5 * s), 14.0 * s, 8.5 * s, Color("F2B657"), INK, 2.8 * s)
			draw_ellipse_filled(ci, pos - Vector2(2.5 * s, 10.5 * s), 7.5 * s, 3.0 * s, Color("FFE4A3"))
			if maillard:
				ci.draw_circle(pos + Vector2(12.0 * s, -12.0 * s), 4.0 * s, GOLD_GLOW)

		Recipes.DISH_VEGGIE_BURGER:
			draw_food_kind(ci, Recipes.ITEM_PLATE, pos + Vector2(0.0, 5.0 * s), s * 1.05)
			draw_ellipse_filled(ci, pos + Vector2(0.0, 2.0 * s), 13.5 * s, 6.0 * s, Color("D49242"), INK, 2.6 * s)
			draw_ellipse_filled(ci, pos - Vector2(0.0, 1.5 * s), 15.0 * s, 6.2 * s, Color("5ED158"), INK, 2.6 * s)
			draw_ellipse_filled(ci, pos - Vector2(0.0, 4.5 * s), 13.0 * s, 5.2 * s, Color("E53935"), INK, 2.4 * s)
			draw_ellipse_filled(ci, pos - Vector2(0.0, 9.0 * s), 14.0 * s, 8.0 * s, Color("F2B657"), INK, 2.8 * s)
			draw_ellipse_filled(ci, pos - Vector2(2.5 * s, 11.5 * s), 7.0 * s, 2.8 * s, Color("FFE4A3"))

		Recipes.DISH_NEBULA_STEW:
			draw_ellipse_filled(ci, pos + Vector2(0.0, 6.0 * s), 17.0 * s, 9.0 * s, Color(0.10, 0.06, 0.05, 0.30))
			draw_ellipse_filled(ci, pos + Vector2(0.0, 2.0 * s), 16.5 * s, 11.0 * s, Color("4A3248"), INK, 3.0 * s)
			draw_ellipse_filled(ci, pos - Vector2(0.0, 3.0 * s), 16.0 * s, 9.2 * s, Color("F4E8D6"), INK, 3.0 * s)
			draw_ellipse_filled(ci, pos - Vector2(0.0, 3.0 * s), 13.0 * s, 7.0 * s, Color("D94A8C"))
			draw_ellipse_filled(ci, pos + Vector2(-4.0 * s, -4.0 * s), 3.4 * s, 2.2 * s, Color("FF9C42"))
			draw_ellipse_filled(ci, pos + Vector2(4.5 * s, -2.5 * s), 3.0 * s, 2.0 * s, Color("FF5C5C"))
			ci.draw_circle(pos + Vector2(1.0 * s, -5.5 * s), 2.0 * s, GOLD_GLOW)
			ci.draw_circle(pos + Vector2(-6.0 * s, -1.0 * s), 1.6 * s, PORTAL_TEAL)

		_:
			draw_circle_ink(ci, pos, 10.0 * s, CREAM, INK, 2.8 * s)
