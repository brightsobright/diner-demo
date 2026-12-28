class_name ArtLoader
extends RefCounted
## Modular non-breaking custom art override helper for BETWEEN BITES.
## Checks res://assets/sprites/custom/<key>.png via ResourceLoader.exists() so
## hand-painted backdrops or prop PNGs can drop in cleanly later without rewiring scenes.

const CUSTOM_SPRITES_DIR: String = "res://assets/sprites/custom/"

static var _cache: Dictionary = {}


static func get_custom_texture(key: String) -> Texture2D:
	if key.is_empty():
		return null
	if _cache.has(key):
		var cached: Variant = _cache[key]
		if cached is Texture2D:
			return cached as Texture2D
		return null

	var path: String = "%s%s.png" % [CUSTOM_SPRITES_DIR, key]
	if ResourceLoader.exists(path):
		var tex: Resource = load(path)
		if tex is Texture2D:
			_cache[key] = tex
			return tex as Texture2D

	_cache[key] = null
	return null


static func has_custom_texture(key: String) -> bool:
	return get_custom_texture(key) != null


static func clear_cache() -> void:
	_cache.clear()
