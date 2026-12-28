class_name MonsterSpriteDB
extends RefCounted
## Verified SpriteCanvas monster sprite-sheet metadata and cached SpriteFrames builder.
## Exact pixel dimensions, column counts, non-empty frame counts, and pivots verified from disk.

const MONSTERS_DIR: String = "res://assets/sprites/monsters/"

const SPECS: Dictionary = {
	"slime": {
		"folder": "monster-slime",
		"prefix": "monster-slime",
		"cell_w": 178,
		"cell_h": 164,
		"cols": 8,
		"pivot": Vector2(0.5843, 0.9329),
		"scale_2d": 0.68,
		"display_name": "Slime",
		"accent": Color("6BE88A"),
		"anims": {
			"idle": {"frames": 35, "fps": 8.0, "loop": true},
			"walk": {"frames": 12, "fps": 12.0, "loop": true},
			"attack": {"frames": 21, "fps": 16.0, "loop": false},
			"hurt": {"frames": 8, "fps": 14.0, "loop": false},
		},
	},
	"mushroom": {
		"folder": "monster-mushroom",
		"prefix": "monster-mushroom",
		"cell_w": 221,
		"cell_h": 156,
		"cols": 8,
		"pivot": Vector2(0.4615, 0.9167),
		"scale_2d": 0.72,
		"display_name": "Shroom",
		"accent": Color("FF7E67"),
		"anims": {
			"idle": {"frames": 21, "fps": 5.0, "loop": true},
			"walk": {"frames": 12, "fps": 12.0, "loop": true},
			"attack": {"frames": 19, "fps": 16.0, "loop": false},
			"hurt": {"frames": 11, "fps": 16.0, "loop": false},
		},
	},
	"goblin": {
		"folder": "monster-goblin",
		"prefix": "monster-goblin",
		"cell_w": 298,
		"cell_h": 291,
		"cols": 8,
		"pivot": Vector2(0.4966, 0.8797),
		"scale_2d": 0.44,
		"display_name": "Goblin",
		"accent": Color("B8E62E"),
		"anims": {
			"idle": {"frames": 21, "fps": 5.0, "loop": true},
			"walk": {"frames": 20, "fps": 12.0, "loop": true},
			"attack": {"frames": 26, "fps": 16.0, "loop": false},
			"hurt": {"frames": 10, "fps": 16.0, "loop": false},
		},
	},
	"golem": {
		"folder": "monster-golem",
		"prefix": "monster-golem",
		"cell_w": 288,
		"cell_h": 301,
		"cols": 8,
		"pivot": Vector2(0.5174, 0.9003),
		"scale_2d": 0.44,
		"display_name": "Golem",
		"accent": Color("7CC4FA"),
		"anims": {
			"idle": {"frames": 21, "fps": 5.0, "loop": true},
			"walk": {"frames": 20, "fps": 10.0, "loop": true},
			"attack": {"frames": 28, "fps": 15.0, "loop": false},
			"hurt": {"frames": 8, "fps": 15.0, "loop": false},
		},
	},
}

static var _cache: Dictionary = {}


static func get_all_monster_ids() -> Array:
	return ["slime", "mushroom", "goblin", "golem"]


static func get_spec(monster_id: String) -> Dictionary:
	return SPECS.get(monster_id, SPECS["slime"]) as Dictionary


static func get_scale_2d(monster_id: String) -> float:
	var spec: Dictionary = get_spec(monster_id)
	return float(spec.get("scale_2d", 0.55))


static func get_foot_offset_2d(monster_id: String) -> Vector2:
	var spec: Dictionary = get_spec(monster_id)
	var cw: float = float(spec["cell_w"])
	var ch: float = float(spec["cell_h"])
	var piv: Vector2 = spec["pivot"] as Vector2
	# AnimatedSprite2D +Y points down; shifting by (0.5 - piv.y) * ch puts the foot pivot at local y=0.
	return Vector2((0.5 - piv.x) * cw, (0.5 - piv.y) * ch)


static func get_sprite_frames(monster_id: String) -> SpriteFrames:
	if _cache.has(monster_id):
		return _cache[monster_id] as SpriteFrames

	var spec: Dictionary = get_spec(monster_id)
	var sf: SpriteFrames = SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	var folder: String = str(spec["folder"])
	var prefix: String = str(spec["prefix"])
	var cw: int = int(spec["cell_w"])
	var ch: int = int(spec["cell_h"])
	var cols: int = int(spec["cols"])
	var anims: Dictionary = spec["anims"] as Dictionary

	for anim_name: Variant in anims.keys():
		var anim_key: String = str(anim_name)
		var info: Dictionary = anims[anim_key] as Dictionary
		var tex_path: String = "%s%s/%s-%s.png" % [MONSTERS_DIR, folder, prefix, anim_key]
		if not ResourceLoader.exists(tex_path):
			continue
		var sheet: Texture2D = load(tex_path) as Texture2D
		if sheet == null:
			continue

		sf.add_animation(anim_key)
		sf.set_animation_speed(anim_key, float(info["fps"]))
		sf.set_animation_loop(anim_key, bool(info["loop"]))

		var frame_count: int = int(info["frames"])
		for idx: int in range(frame_count):
			var col: int = idx % cols
			var row: int = idx / cols
			var atlas: AtlasTexture = AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(col * cw, row * ch, cw, ch)
			atlas.filter_clip = true
			sf.add_frame(anim_key, atlas)

	_cache[monster_id] = sf
	return sf
