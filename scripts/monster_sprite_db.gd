class_name MonsterSpriteDB
extends RefCounted
## Verified SpriteCanvas monster sprite-sheet metadata and cached SpriteFrames builder.
## Exact pixel dimensions, column counts, non-empty frame counts, and pivots were verified from disk.

const MONSTERS_DIR: String = "res://assets/sprites/monsters/"

const SPECS: Dictionary = {
	"slime": {
		"folder": "monster-slime",
		"prefix": "monster-slime",
		"cell_w": 178,
		"cell_h": 164,
		"cols": 8,
		"pivot": Vector2(0.5843, 0.9329),
		"pixel_size": 0.0112,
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
		"pixel_size": 0.0106,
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
		"pixel_size": 0.0094,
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
		"pixel_size": 0.0086,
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
	return SPECS.get(monster_id, SPECS["slime"])


static func get_foot_offset(monster_id: String) -> Vector2:
	var spec := get_spec(monster_id)
	var cw: float = float(spec["cell_w"])
	var ch: float = float(spec["cell_h"])
	var piv: Vector2 = spec["pivot"]
	# AnimatedSprite3D +Y points up; shifting by (pivot_y - 0.5)*ch puts the foot pivot at local y=0.
	return Vector2((0.5 - piv.x) * cw, (piv.y - 0.5) * ch)


static func get_sprite_frames(monster_id: String) -> SpriteFrames:
	if _cache.has(monster_id):
		return _cache[monster_id]

	var spec := get_spec(monster_id)
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	var folder: String = str(spec["folder"])
	var prefix: String = str(spec["prefix"])
	var cw: int = int(spec["cell_w"])
	var ch: int = int(spec["cell_h"])
	var cols: int = int(spec["cols"])
	var anims: Dictionary = spec["anims"]

	for anim_name in anims.keys():
		var info: Dictionary = anims[anim_name]
		var tex_path: String = "%s%s/%s-%s.png" % [MONSTERS_DIR, folder, prefix, anim_name]
		if not ResourceLoader.exists(tex_path):
			continue
		var sheet := load(tex_path) as Texture2D
		if sheet == null:
			continue

		sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, float(info["fps"]))
		sf.set_animation_loop(anim_name, bool(info["loop"]))

		var frame_count: int = int(info["frames"])
		for idx in range(frame_count):
			var col: int = idx % cols
			var row: int = idx / cols
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(col * cw, row * ch, cw, ch)
			atlas.filter_clip = true
			sf.add_frame(anim_name, atlas)

	_cache[monster_id] = sf
	return sf
