extends Node2D
## Stylized 2.5D Comic-Ink Illustrated Occult-Cozy Diner Room (GDD Section 3).
## Full-viewport warm timber hearth extending well past 1280x720 for ultrawide Android screens.
## Features crooked timber walls, brass patches, copper exhaust pipes, hanging herb/garlic braids,
## chalk menu slate, swaying warm amber lanterns with lightweight additive radial glow pools,
## warm wooden floorboards, crooked inlaid checkered rift rug, wobbling floating bottom stools,
## permanently empty crimson-velvet Demon Bar Stool, and live Title Showcase.

const VIEWPORT_CENTER: Vector2 = Vector2(640.0, 360.0)
const TITLE_CAMERA_CENTER: Vector2 = Vector2(548.0, 358.0)

const CUSTOMER_STOOL_POSITIONS: Array[Vector2] = [
	Vector2(480.0, 626.0),
	Vector2(628.0, 626.0),
	Vector2(776.0, 626.0),
]
const DEMON_STOOL_POS: Vector2 = Vector2(914.0, 626.0)

@onready var camera: Camera2D = $Camera2D

var _time: float = 0.0
var _gameplay_mode: bool = false
var _shake_strength: float = 0.0

var _backdrop_node: Node2D
var _stools_node: Node2D
var _showcase_root: Node2D
var _lantern_layer: Node2D
var _lantern_glows: Array[Sprite2D] = []
var _lantern_anchors: Array[Vector2] = [
	Vector2(345.0, 122.0),
	Vector2(640.0, 114.0),
	Vector2(935.0, 122.0),
	Vector2(215.0, 265.0),
	Vector2(1065.0, 265.0),
]
var _demon_glow: Sprite2D
var _dust_motes: CPUParticles2D


func _ready() -> void:
	_build_backdrop()
	_build_stools_layer()
	_build_title_showcase()
	_build_lantern_and_atmosphere()
	set_gameplay_mode(_gameplay_mode)


func set_gameplay_mode(enabled: bool = true) -> void:
	_gameplay_mode = enabled
	if _showcase_root != null:
		_showcase_root.visible = not enabled
	if camera != null:
		if enabled:
			camera.position = VIEWPORT_CENTER
			camera.zoom = Vector2.ONE
		else:
			camera.position = TITLE_CAMERA_CENTER
			camera.zoom = Vector2(1.06, 1.06)


func add_camera_shake(amount: float = 8.0) -> void:
	_shake_strength = clampf(_shake_strength + amount, 0.0, 16.0)


func _process(delta: float) -> void:
	_time += delta

	if _shake_strength > 0.05:
		_shake_strength = maxf(0.0, _shake_strength - delta * 42.0)

	if _stools_node != null:
		_stools_node.queue_redraw()
	if _lantern_layer != null:
		_lantern_layer.queue_redraw()

	for i: int in range(_lantern_glows.size()):
		var spr: Sprite2D = _lantern_glows[i]
		if is_instance_valid(spr):
			var sway: float = sin(_time * 1.35 + float(i) * 1.45) * 9.0
			var pulse: float = 0.94 + sin(_time * 3.1 + float(i) * 2.0) * 0.06
			spr.position = _lantern_anchors[i] + Vector2(sway, 130.0)
			spr.scale = Vector2(2.6 * pulse, 2.2 * pulse)

	if _demon_glow != null:
		var dp: float = 0.85 + 0.15 * sin(_time * 2.2)
		_demon_glow.scale = Vector2(1.15 * dp, 0.72 * dp)

	if camera != null:
		if _gameplay_mode:
			var shake_off: Vector2 = Vector2.ZERO
			if _shake_strength > 0.05:
				shake_off = Vector2(sin(_time * 52.0) * _shake_strength, cos(_time * 58.0) * _shake_strength * 0.75)
			camera.position = VIEWPORT_CENTER + shake_off
			camera.zoom = Vector2.ONE
		else:
			var drift: Vector2 = Vector2(sin(_time * 0.42) * 10.0, cos(_time * 0.56) * 5.0)
			camera.position = TITLE_CAMERA_CENTER + drift
			camera.zoom = Vector2(1.06, 1.06)


func _build_backdrop() -> void:
	_backdrop_node = Node2D.new()
	_backdrop_node.name = "HearthBackdrop"
	_backdrop_node.z_index = -10
	_backdrop_node.draw.connect(_draw_hearth_backdrop)
	add_child(_backdrop_node)


func _build_stools_layer() -> void:
	_stools_node = Node2D.new()
	_stools_node.name = "BottomStools"
	_stools_node.z_index = -2
	_stools_node.draw.connect(_draw_floating_stools)
	add_child(_stools_node)

	# Subtle crimson occult candle glow beneath permanently empty Demon Bar Stool
	_demon_glow = Sprite2D.new()
	_demon_glow.texture = InkDraw.create_radial_glow_texture(Color(0.95, 0.24, 0.44, 0.36), 128)
	_demon_glow.material = InkDraw.get_additive_material()
	_demon_glow.position = DEMON_STOOL_POS + Vector2(0.0, 12.0)
	_demon_glow.scale = Vector2(1.15, 0.72)
	_stools_node.add_child(_demon_glow)


func _build_lantern_and_atmosphere() -> void:
	_lantern_layer = Node2D.new()
	_lantern_layer.name = "LanternOverlay"
	_lantern_layer.z_index = 20
	_lantern_layer.draw.connect(_draw_lanterns_and_vignette)
	add_child(_lantern_layer)

	var warm_tex: GradientTexture2D = InkDraw.create_radial_glow_texture(Color(1.0, 0.72, 0.32, 0.24), 128)
	for i: int in range(_lantern_anchors.size()):
		var glow: Sprite2D = Sprite2D.new()
		glow.texture = warm_tex
		glow.material = InkDraw.get_additive_material()
		glow.position = _lantern_anchors[i] + Vector2(0.0, 130.0)
		glow.scale = Vector2(2.6, 2.2)
		_lantern_layer.add_child(glow)
		_lantern_glows.append(glow)

	_dust_motes = VFXHelper.create_dust_motes_emitter()
	_dust_motes.name = "HearthDustMotes"
	_dust_motes.position = Vector2(640.0, 360.0)
	_lantern_layer.add_child(_dust_motes)


func _build_title_showcase() -> void:
	_showcase_root = Node2D.new()
	_showcase_root.name = "TitleShowcase"
	_showcase_root.y_sort_enabled = true
	add_child(_showcase_root)

	# Populate live illustrated stations for the Title Screen cozy hearth view!
	var defs: Array = [
		["mini_fridge", "fridge", "", Vector2(360.0, 204.0), ""],
		["drop_hatch", "hatch", "", Vector2(515.0, 206.0), ""],
		["freight_portal", "portal", "", Vector2(680.0, 198.0), ""],
		["portal_dial", "dial", "", Vector2(855.0, 206.0), ""],
		["prep_sink", "counter", "", Vector2(266.0, 232.0), ""],
		["chop_1", "chop", "", Vector2(246.0, 294.0), ""],
		["crate_patties", "crate", "", Vector2(244.0, 352.0), Recipes.ITEM_PATTY_RAW],
		["crate_buns", "crate", "", Vector2(244.0, 404.0), Recipes.ITEM_BUN],
		["crate_tomatoes", "crate", "", Vector2(244.0, 456.0), Recipes.ITEM_TOMATO_RAW],
		["crate_lettuce", "crate", "", Vector2(296.0, 502.0), Recipes.ITEM_LETTUCE_RAW],
		["crate_carrots", "crate", "", Vector2(358.0, 508.0), Recipes.ITEM_CARROT_RAW],
		["chop_2", "chop", "", Vector2(444.0, 516.0), ""],
		["prep_plate_1", "counter", "", Vector2(544.0, 516.0), ""],
		["pass_slot_1", "serve", "", Vector2(648.0, 516.0), ""],
		["pass_slot_2", "serve", "", Vector2(754.0, 516.0), ""],
		["plate_stack", "plates", "", Vector2(864.0, 516.0), ""],
		["trash_bin", "trash", "", Vector2(984.0, 240.0), ""],
		["stove_grill", "grill", "", Vector2(1008.0, 314.0), ""],
		["stove_grill_2", "grill", "", Vector2(1008.0, 386.0), ""],
		["stove_stew", "stew", "", Vector2(998.0, 458.0), ""],
	]
	for d: Variant in defs:
		var row: Array = d as Array
		var st: KitchenStation = KitchenStation.new()
		st.name = "Showcase_" + str(row[0])
		st.configure(str(row[0]), str(row[1]), str(row[2]), row[3] as Vector2, str(row[4]))
		_showcase_root.add_child(st)
		if str(row[0]) == "stove_stew":
			st.apply_state({"phase": "cooking", "stew_parts": [Recipes.ITEM_CARROT_CHOPPED, Recipes.ITEM_TOMATO_CHOPPED]})

	# Idle chefs behind the bar holding dishes!
	var chef1: ChefActor = ChefActor.new()
	chef1.name = "ShowcaseChef1"
	chef1.configure(1, 1, false, true, false)
	chef1.position = Vector2(582.0, 424.0)
	_showcase_root.add_child(chef1)
	chef1.set_held_item(Recipes.make_item_dict(Recipes.DISH_ASTRO_BURGER, [], "clean", true), false)

	var chef2: ChefActor = ChefActor.new()
	chef2.name = "ShowcaseChef2"
	chef2.configure(2, 2, false, true, false)
	chef2.position = Vector2(738.0, 418.0)
	_showcase_root.add_child(chef2)
	chef2.set_held_item(Recipes.make_item_dict(Recipes.DISH_NEBULA_STEW), false)

	# Bobbing ChefBBT & J Mini on pedestals
	var bbt: GuidePet = GuidePet.new()
	bbt.name = "ShowcaseChefBBT"
	bbt.configure(GuidePet.PET_CHEFBBT, GuidePet.CHEFBBT_PEDESTAL, true)
	_showcase_root.add_child(bbt)

	var jmini: GuidePet = GuidePet.new()
	jmini.name = "ShowcaseJMini"
	jmini.configure(GuidePet.PET_J_MINI, GuidePet.J_MINI_PEDESTAL, true)
	_showcase_root.add_child(jmini)

	# Peeking monster guests perched on bottom bar stools!
	var slime: CustomerActor = CustomerActor.new()
	slime.name = "ShowcaseSlime"
	slime.configure(0, "slime", Recipes.DISH_ASTRO_BURGER, CUSTOMER_STOOL_POSITIONS[0], CUSTOMER_STOOL_POSITIONS[0], 100.0, true)
	_showcase_root.add_child(slime)

	var shroom: CustomerActor = CustomerActor.new()
	shroom.name = "ShowcaseShroom"
	shroom.configure(1, "mushroom", Recipes.DISH_NEBULA_STEW, CUSTOMER_STOOL_POSITIONS[1], CUSTOMER_STOOL_POSITIONS[1], 100.0, true)
	_showcase_root.add_child(shroom)

	var golem: CustomerActor = CustomerActor.new()
	golem.name = "ShowcaseGolem"
	golem.configure(2, "golem", Recipes.DISH_VEGGIE_BURGER, CUSTOMER_STOOL_POSITIONS[2], CUSTOMER_STOOL_POSITIONS[2], 100.0, true)
	_showcase_root.add_child(golem)


func _draw_hearth_backdrop() -> void:
	# Optional hand-painted backdrop override slot
	var custom_bg: Texture2D = ArtLoader.get_custom_texture("diner_backdrop")
	if custom_bg != null:
		_backdrop_node.draw_texture_rect(custom_bg, Rect2(-560.0, -260.0, 2400.0, 1240.0), false)
		return

	# 1. FULL-VIEWPORT WARM TIMBER BACK WALL (extends far past 1280x720 for ultrawide Android!)
	_backdrop_node.draw_rect(Rect2(-560.0, -260.0, 2400.0, 475.0), Color("4A2E20"), true)
	var board_cols: Array[Color] = [Color("523424"), Color("472C1E"), Color("5A3A28"), Color("4D3122")]
	var bx: float = -540.0
	var b_idx: int = 0
	while bx < 1840.0:
		var bw: float = 78.0 + float((b_idx * 17) % 24)
		var tilt_off: float = float((b_idx % 3) - 1) * 3.0
		var poly: PackedVector2Array = PackedVector2Array([
			Vector2(bx + tilt_off, -260.0),
			Vector2(bx + bw + tilt_off, -260.0),
			Vector2(bx + bw - tilt_off, 214.0),
			Vector2(bx - tilt_off, 214.0),
		])
		_backdrop_node.draw_colored_polygon(poly, board_cols[b_idx % board_cols.size()])
		_backdrop_node.draw_line(Vector2(bx + tilt_off, -260.0), Vector2(bx - tilt_off, 214.0), InkDraw.INK, 3.0, true)
		bx += bw
		b_idx += 1

	# Heavy timber upper beam + chunky baseboard wainscoting strip
	InkDraw.draw_rrect(_backdrop_node, Rect2(-560.0, 56.0, 2400.0, 24.0), 3.0, Color("3A2217"), InkDraw.INK, 3.8)
	InkDraw.draw_rrect(_backdrop_node, Rect2(-560.0, 198.0, 2400.0, 20.0), 3.0, Color("3A2217"), InkDraw.INK, 3.8)

	# Brass corner patch plates with rivets on back wall
	for patch_pos: Vector2 in [Vector2(215.0, 92.0), Vector2(965.0, 96.0), Vector2(62.0, 145.0), Vector2(1155.0, 148.0)]:
		InkDraw.draw_rrect(_backdrop_node, Rect2(patch_pos.x, patch_pos.y, 44.0, 26.0), 4.0, InkDraw.BRASS_DARK, InkDraw.INK, 2.8)
		InkDraw.draw_brass_rivets(_backdrop_node, [
			patch_pos + Vector2(8.0, 7.0),
			patch_pos + Vector2(36.0, 7.0),
			patch_pos + Vector2(8.0, 19.0),
			patch_pos + Vector2(36.0, 19.0),
		], 2.2)

	# Duct-taped copper exhaust pipes running across right ceiling toward stove hood!
	InkDraw.draw_rrect(_backdrop_node, Rect2(910.0, 108.0, 175.0, 22.0), 8.0, InkDraw.COPPER, InkDraw.INK, 3.6)
	InkDraw.draw_rrect(_backdrop_node, Rect2(920.0, 112.0, 155.0, 6.0), 3.0, InkDraw.COPPER_HI, Color(0, 0, 0, 0), 0.0)
	InkDraw.draw_rrect(_backdrop_node, Rect2(1044.0, 108.0, 26.0, 128.0), 8.0, InkDraw.COPPER, InkDraw.INK, 3.6)
	# Duct tape wrap patches on copper pipe
	InkDraw.draw_rrect(_backdrop_node, Rect2(982.0, 105.0, 18.0, 28.0), 2.0, Color("B5B0A8"), InkDraw.INK, 2.4)
	InkDraw.draw_rrect(_backdrop_node, Rect2(1041.0, 168.0, 32.0, 14.0), 2.0, Color("B5B0A8"), InkDraw.INK, 2.4)

	# Framed chalk menu slate on upper-left wall (illustrated icon doodles, zero text clutter!)
	var slate_rect: Rect2 = Rect2(118.0, 92.0, 84.0, 62.0)
	InkDraw.draw_rrect(_backdrop_node, slate_rect.grow(5.0), 6.0, InkDraw.WOOD_WARM, InkDraw.INK, 3.4)
	InkDraw.draw_rrect(_backdrop_node, slate_rect, 4.0, Color("242A2B"), InkDraw.INK, 2.4)
	# Tiny chalk squiggle menu strokes
	_backdrop_node.draw_line(Vector2(130.0, 108.0), Vector2(188.0, 108.0), Color(Color("EFE0C4"), 0.72), 2.4, true)
	_backdrop_node.draw_line(Vector2(130.0, 122.0), Vector2(174.0, 122.0), Color(Color("FFE26A"), 0.70), 2.2, true)
	_backdrop_node.draw_line(Vector2(130.0, 136.0), Vector2(182.0, 136.0), Color(Color("8CF5E8"), 0.68), 2.2, true)

	# Papa Guo's cozy taped family photo frame on back wall
	var photo_r: Rect2 = Rect2(578.0, 96.0, 44.0, 52.0)
	InkDraw.draw_rrect(_backdrop_node, photo_r, 4.0, InkDraw.WOOD_LIGHT, InkDraw.INK, 3.0)
	InkDraw.draw_rrect(_backdrop_node, photo_r.grow(-6.0), 2.0, Color("E8D5B5"), InkDraw.INK, 1.8)
	_backdrop_node.draw_circle(Vector2(600.0, 118.0), 7.0, Color("6B442E"))
	# Corner piece of masking tape
	InkDraw.draw_rrect(_backdrop_node, Rect2(606.0, 92.0, 18.0, 9.0), 2.0, Color("F2E3B8"), InkDraw.INK, 1.8)

	# Hanging dried herb & garlic braids tucked under top beam
	for hx: float in [284.0, 434.0, 778.0, 1118.0]:
		_backdrop_node.draw_line(Vector2(hx, 78.0), Vector2(hx, 100.0), InkDraw.INK, 2.8, true)
		if int(hx) % 4 == 0:
			# Dried herb bundle
			for ang: float in [-0.32, 0.0, 0.32]:
				var tip: Vector2 = Vector2(hx + sin(ang) * 14.0, 128.0)
				_backdrop_node.draw_line(Vector2(hx, 98.0), tip, Color("567A42"), 5.5, true)
				_backdrop_node.draw_line(Vector2(hx, 98.0), tip, InkDraw.INK, 1.8, true)
			InkDraw.draw_rrect(_backdrop_node, Rect2(hx - 6.0, 96.0, 12.0, 5.0), 2.0, Color("C97A42"), InkDraw.INK, 1.8)
		else:
			# Braided garlic bulbs
			for gy: float in [104.0, 116.0, 128.0]:
				InkDraw.draw_circle_ink(_backdrop_node, Vector2(hx, gy), 6.2, Color("EFE3CC"), InkDraw.INK, 2.2)

	# 2. FULL-VIEWPORT WARM WOODEN PLANK FLOOR (extends far past edges for ultrawide!)
	_backdrop_node.draw_rect(Rect2(-560.0, 214.0, 2400.0, 780.0), Color("7A5036"), true)
	var plank_cols: Array[Color] = [Color("7D5338"), Color("734B32"), Color("84593D"), Color("6E462E")]
	var py: float = 214.0
	var p_idx: int = 0
	while py < 990.0:
		var ph: float = 34.0
		_backdrop_node.draw_rect(Rect2(-560.0, py, 2400.0, ph), plank_cols[p_idx % plank_cols.size()], true)
		_backdrop_node.draw_line(Vector2(-560.0, py), Vector2(1840.0, py), Color("3A2318"), 2.4, true)
		# Staggered vertical plank butt-joints + subtle wood grain dashes
		var jx: float = -480.0 + float((p_idx * 137) % 210)
		while jx < 1820.0:
			_backdrop_node.draw_line(Vector2(jx, py), Vector2(jx, py + ph), Color("3A2318"), 2.2, true)
			_backdrop_node.draw_circle(Vector2(jx + 7.0, py + 9.0), 1.6, Color("3A2318"))
			_backdrop_node.draw_circle(Vector2(jx + 7.0, py + ph - 9.0), 1.6, Color("3A2318"))
			jx += 220.0
		py += ph
		p_idx += 1

	# Cozy darkened timber side wainscot borders outside the kitchen flanks (gives hearth framing!)
	_backdrop_node.draw_rect(Rect2(-560.0, 214.0, 725.0, 780.0), Color(0.16, 0.09, 0.08, 0.34), true)
	_backdrop_node.draw_rect(Rect2(1115.0, 214.0, 725.0, 780.0), Color(0.16, 0.09, 0.08, 0.34), true)
	# Darker warm customer lounge floor strip south of the horizontal bar
	_backdrop_node.draw_rect(Rect2(-560.0, 548.0, 2400.0, 446.0), Color(0.15, 0.08, 0.11, 0.24), true)

	# 3. CROOKED INLAID CHECKERED RIFT RUG / TILE RUNNER IN CHEF AISLE
	var rug_center: Vector2 = Vector2(630.0, 362.0)
	_backdrop_node.draw_set_transform(rug_center, -0.036, Vector2.ONE)
	var cols: int = 10
	var rows: int = 4
	var tile_w: float = 54.0
	var tile_h: float = 42.0
	var rug_w: float = float(cols) * tile_w
	var rug_h: float = float(rows) * tile_h
	var rug_rect: Rect2 = Rect2(-rug_w * 0.5, -rug_h * 0.5, rug_w, rug_h)
	InkDraw.draw_rrect(_backdrop_node, rug_rect.grow(9.0), 10.0, InkDraw.WOOD_DARK, InkDraw.INK, 4.0)
	for gy: int in range(rows):
		for gx: int in range(cols):
			var tx: float = rug_rect.position.x + float(gx) * tile_w
			var ty: float = rug_rect.position.y + float(gy) * tile_h
			var tcol: Color = Color("3E2C42") if ((gx + gy) % 2 == 0) else Color("A67E5C")
			_backdrop_node.draw_rect(Rect2(tx, ty, tile_w, tile_h), tcol, true)
			_backdrop_node.draw_rect(Rect2(tx, ty, tile_w, tile_h), Color(Color("261812"), 0.55), false, 1.6)
	InkDraw.draw_rrect(_backdrop_node, rug_rect, 4.0, Color(0, 0, 0, 0), InkDraw.BRASS, 3.0)
	InkDraw.draw_brass_rivets(_backdrop_node, [
		rug_rect.position + Vector2(-4.0, -4.0),
		Vector2(rug_rect.end.x + 4.0, rug_rect.position.y - 4.0),
		Vector2(rug_rect.position.x - 4.0, rug_rect.end.y + 4.0),
		rug_rect.end + Vector2(4.0, 4.0),
	], 3.2)
	_backdrop_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. BRASS FOOTRAIL RUNNING ALONG CUSTOMER FRONT OF HORIZONTAL PREPARING & PLATING BAR
	InkDraw.draw_rrect(_backdrop_node, Rect2(396.0, 538.0, 514.0, 10.0), 4.0, InkDraw.BRASS, InkDraw.INK, 2.8)
	for br_x: float in [430.0, 580.0, 730.0, 880.0]:
		InkDraw.draw_rrect(_backdrop_node, Rect2(br_x - 4.0, 530.0, 8.0, 16.0), 2.0, InkDraw.BRASS_DARK, InkDraw.INK, 2.0)


func _draw_floating_stools() -> void:
	# 3 Wobbling floating customer bar stools facing UP into the bar
	for i: int in range(CUSTOMER_STOOL_POSITIONS.size()):
		var base_p: Vector2 = CUSTOMER_STOOL_POSITIONS[i]
		var bob: float = sin(_time * 2.4 + float(i) * 1.55) * 4.5
		var tilt: float = sin(_time * 1.7 + float(i) * 1.9) * 0.055
		InkDraw.draw_contact_shadow(_stools_node, base_p + Vector2(0.0, 26.0), 30.0, 10.0, 0.32)
		_stools_node.draw_set_transform(base_p + Vector2(0.0, bob), tilt, Vector2.ONE)
		# Floating brass stabilizer ring + wooden pedestal leg
		InkDraw.draw_ellipse_filled(_stools_node, Vector2(0.0, 14.0), 17.0, 6.5, Color(0, 0, 0, 0), InkDraw.BRASS, 3.0)
		InkDraw.draw_rrect(_stools_node, Rect2(-5.5, -4.0, 11.0, 18.0), 3.0, InkDraw.WOOD_DARK, InkDraw.INK, 2.6)
		# Chunky round wooden seat with warm teal/amber trim
		InkDraw.draw_ellipse_filled(_stools_node, Vector2(0.0, -4.0), 28.0, 13.5, InkDraw.WOOD_MID, InkDraw.INK, 3.4)
		InkDraw.draw_ellipse_filled(_stools_node, Vector2(0.0, -7.5), 24.0, 10.5, Color("A46D46"), InkDraw.INK, 2.4)
		InkDraw.draw_ellipse_filled(_stools_node, Vector2(-6.0, -9.5), 9.0, 3.6, Color(1.0, 0.94, 0.84, 0.25))
		_stools_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Permanently Empty Crimson-Velvet Demon Bar Stool on bottom-right (ZERO floating text label!)
	var dp: Vector2 = DEMON_STOOL_POS
	var dbob: float = sin(_time * 1.9 + 0.7) * 5.0
	var dtilt: float = sin(_time * 1.35 + 2.1) * 0.045
	# Subtle glowing occult chalk ring beneath stool
	InkDraw.draw_ellipse_filled(_stools_node, dp + Vector2(0.0, 26.0), 40.0, 15.0, Color(0.75, 0.14, 0.34, 0.18), Color(0.95, 0.32, 0.48, 0.65), 2.8)
	InkDraw.draw_contact_shadow(_stools_node, dp + Vector2(0.0, 26.0), 28.0, 10.0, 0.36)
	_stools_node.draw_set_transform(dp + Vector2(0.0, dbob), dtilt, Vector2.ONE)
	# Ornate brass pedestal + curved claws
	InkDraw.draw_ellipse_filled(_stools_node, Vector2(0.0, 15.0), 19.0, 7.0, InkDraw.BRASS_DARK, InkDraw.INK, 2.8)
	InkDraw.draw_rrect(_stools_node, Rect2(-6.0, -5.0, 12.0, 20.0), 3.0, InkDraw.BRASS, InkDraw.INK, 2.8)
	# Plush crimson-velvet cushion + brass upholstery studs!
	InkDraw.draw_ellipse_filled(_stools_node, Vector2(0.0, -5.0), 31.0, 15.0, InkDraw.BRASS, InkDraw.INK, 3.6)
	InkDraw.draw_ellipse_filled(_stools_node, Vector2(0.0, -9.5), 27.5, 13.0, Color("8B1B3B"), InkDraw.INK, 3.0)
	InkDraw.draw_ellipse_filled(_stools_node, Vector2(-5.0, -12.0), 12.0, 4.8, Color(Color("C9385D"), 0.60))
	# Little neatly folded parchment napkin hint beside/on rim (foreshadows Demon deals)
	InkDraw.draw_brass_rivets(_stools_node, [
		Vector2(-22.0, -5.0), Vector2(-11.0, 1.0), Vector2(0.0, 3.0), Vector2(11.0, 1.0), Vector2(22.0, -5.0)
	], 2.2)
	_stools_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_lanterns_and_vignette() -> void:
	# Swaying warm amber hanging lanterns along upper rafters
	for i: int in range(_lantern_anchors.size()):
		var anchor: Vector2 = _lantern_anchors[i]
		var sway_ang: float = sin(_time * 1.35 + float(i) * 1.45) * 0.09
		var cord_top: Vector2 = Vector2(anchor.x, anchor.y - 84.0)
		var lamp_c: Vector2 = cord_top + Vector2(sin(sway_ang) * 76.0, cos(sway_ang) * 76.0)
		_lantern_layer.draw_line(cord_top, lamp_c - Vector2(0.0, 16.0), InkDraw.INK, 3.6, true)
		# Brass lantern cap
		var cap_pts: PackedVector2Array = PackedVector2Array([
			lamp_c + Vector2(0.0, -22.0),
			lamp_c + Vector2(18.0, -9.0),
			lamp_c + Vector2(-18.0, -9.0),
		])
		_lantern_layer.draw_colored_polygon(cap_pts, InkDraw.BRASS)
		var cloop: PackedVector2Array = cap_pts.duplicate()
		cloop.append(cap_pts[0])
		_lantern_layer.draw_polyline(cloop, InkDraw.INK, 3.0, true)
		# Warm glowing amber glass lantern bulb
		InkDraw.draw_rrect(_lantern_layer, Rect2(lamp_c.x - 11.0, lamp_c.y - 9.0, 22.0, 22.0), 8.0, Color("FFD478"), InkDraw.INK, 3.0)
		_lantern_layer.draw_circle(lamp_c + Vector2(0.0, 2.0), 6.0, Color("FFF8DC"))

	# Subtle warm cozy top & bottom edge frame gradient bars (no fullscreen shaders!)
	_lantern_layer.draw_rect(Rect2(-560.0, -260.0, 2400.0, 260.0), Color(0.09, 0.04, 0.05, 0.42), true)
	_lantern_layer.draw_rect(Rect2(-560.0, 706.0, 2400.0, 280.0), Color(0.09, 0.04, 0.05, 0.48), true)
