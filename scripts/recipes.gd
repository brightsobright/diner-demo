class_name Recipes
extends RefCounted
## Single source of truth for BETWEEN BITES ingredients, recipes, and verified 3D mesh paths.

const RESTAURANT_GLTF_DIR: String = "res://assets/3d/restaurant/gltf/"

const DISH_ASTRO_BURGER: String = "astro_burger"
const DISH_VEGGIE_BURGER: String = "veggie_burger"
const DISH_NEBULA_STEW: String = "nebula_stew"

const ITEM_PLATE: String = "plate"
const ITEM_BUN: String = "bun"
const ITEM_PATTY_RAW: String = "patty_raw"
const ITEM_PATTY_COOKED: String = "patty_cooked"
const ITEM_LETTUCE_RAW: String = "lettuce_raw"
const ITEM_LETTUCE_CHOPPED: String = "lettuce_chopped"
const ITEM_TOMATO_RAW: String = "tomato_raw"
const ITEM_TOMATO_CHOPPED: String = "tomato_chopped"
const ITEM_CARROT_RAW: String = "carrot_raw"
const ITEM_CARROT_CHOPPED: String = "carrot_chopped"
const ITEM_BURNT: String = "burnt"

const ITEM_MESHES: Dictionary = {
	ITEM_PLATE: RESTAURANT_GLTF_DIR + "plate.gltf",
	ITEM_BUN: RESTAURANT_GLTF_DIR + "food_ingredient_bun.gltf",
	ITEM_PATTY_RAW: RESTAURANT_GLTF_DIR + "food_ingredient_burger_uncooked.gltf",
	ITEM_PATTY_COOKED: RESTAURANT_GLTF_DIR + "food_ingredient_burger_cooked.gltf",
	ITEM_LETTUCE_RAW: RESTAURANT_GLTF_DIR + "food_ingredient_lettuce.gltf",
	ITEM_LETTUCE_CHOPPED: RESTAURANT_GLTF_DIR + "food_ingredient_lettuce_chopped.gltf",
	ITEM_TOMATO_RAW: RESTAURANT_GLTF_DIR + "food_ingredient_tomato.gltf",
	ITEM_TOMATO_CHOPPED: RESTAURANT_GLTF_DIR + "food_ingredient_tomato_slices.gltf",
	ITEM_CARROT_RAW: RESTAURANT_GLTF_DIR + "food_ingredient_carrot.gltf",
	ITEM_CARROT_CHOPPED: RESTAURANT_GLTF_DIR + "food_ingredient_carrot_chopped.gltf",
	ITEM_BURNT: RESTAURANT_GLTF_DIR + "food_ingredient_burger_trash.gltf",
	DISH_ASTRO_BURGER: RESTAURANT_GLTF_DIR + "food_burger.gltf",
	DISH_VEGGIE_BURGER: RESTAURANT_GLTF_DIR + "food_vegetableburger.gltf",
	DISH_NEBULA_STEW: RESTAURANT_GLTF_DIR + "food_stew.gltf",
}

const ITEM_LABELS: Dictionary = {
	ITEM_PLATE: "Plate",
	ITEM_BUN: "Bun",
	ITEM_PATTY_RAW: "Raw Patty",
	ITEM_PATTY_COOKED: "Grilled Patty",
	ITEM_LETTUCE_RAW: "Lettuce",
	ITEM_LETTUCE_CHOPPED: "Chopped Lettuce",
	ITEM_TOMATO_RAW: "Tomato",
	ITEM_TOMATO_CHOPPED: "Sliced Tomato",
	ITEM_CARROT_RAW: "Carrot",
	ITEM_CARROT_CHOPPED: "Chopped Carrot",
	ITEM_BURNT: "Burnt Mess",
	DISH_ASTRO_BURGER: "Astro Burger",
	DISH_VEGGIE_BURGER: "Comet Veggie",
	DISH_NEBULA_STEW: "Nebula Stew",
}

const CHOP_RESULTS: Dictionary = {
	ITEM_LETTUCE_RAW: ITEM_LETTUCE_CHOPPED,
	ITEM_TOMATO_RAW: ITEM_TOMATO_CHOPPED,
	ITEM_CARROT_RAW: ITEM_CARROT_CHOPPED,
}

const STEW_REQUIRED: Array = [ITEM_CARROT_CHOPPED, ITEM_TOMATO_CHOPPED]

const RECIPE_DATA: Dictionary = {
	DISH_ASTRO_BURGER: {
		"id": DISH_ASTRO_BURGER,
		"name": "ASTRO BURGER",
		"short": "BURGER",
		"reward": 35,
		"patience": 56.0,
		"accent": Color("E07A3F"),
		"chips": ["BUN", "GRILL PATTY"],
		"plate_ingredients": [ITEM_BUN, ITEM_PATTY_COOKED],
	},
	DISH_VEGGIE_BURGER: {
		"id": DISH_VEGGIE_BURGER,
		"name": "COMET VEGGIE",
		"short": "VEGGIE",
		"reward": 40,
		"patience": 60.0,
		"accent": Color("26A69A"),
		"chips": ["BUN", "CHOP LETTUCE", "SLICE TOMATO"],
		"plate_ingredients": [ITEM_BUN, ITEM_LETTUCE_CHOPPED, ITEM_TOMATO_CHOPPED],
	},
	DISH_NEBULA_STEW: {
		"id": DISH_NEBULA_STEW,
		"name": "NEBULA STEW",
		"short": "STEW",
		"reward": 45,
		"patience": 64.0,
		"accent": Color("D95C97"),
		"chips": ["CHOP CARROT", "SLICE TOMATO", "POT"],
		"plate_ingredients": [],
	},
}


static func get_all_dish_ids() -> Array:
	return [DISH_ASTRO_BURGER, DISH_VEGGIE_BURGER, DISH_NEBULA_STEW]


static func get_recipe(dish_id: String) -> Dictionary:
	return RECIPE_DATA.get(dish_id, {})


static func is_dish(item_id: String) -> bool:
	return RECIPE_DATA.has(item_id)


static func is_choppable(item_id: String) -> bool:
	return CHOP_RESULTS.has(item_id)


static func get_chopped_result(item_id: String) -> String:
	return str(CHOP_RESULTS.get(item_id, ""))


static func is_grillable(item_id: String) -> bool:
	return item_id == ITEM_PATTY_RAW


static func is_stew_ingredient(item_id: String) -> bool:
	return item_id in STEW_REQUIRED


static func get_item_mesh_path(item_id: String) -> String:
	return str(ITEM_MESHES.get(item_id, ""))


static func get_item_label(item_id: String) -> String:
	return str(ITEM_LABELS.get(item_id, item_id))


static func is_plate_ingredient(item_id: String) -> bool:
	return item_id in [ITEM_BUN, ITEM_PATTY_COOKED, ITEM_LETTUCE_CHOPPED, ITEM_TOMATO_CHOPPED]


static func make_item_dict(kind: String, extras: Array = []) -> Dictionary:
	return {
		"kind": kind,
		"extras": extras.duplicate(),
	}


static func is_empty_item(item: Dictionary) -> bool:
	return item.is_empty() or str(item.get("kind", "")) == ""


static func can_add_to_plate(plate_item: Dictionary, ingredient_kind: String) -> bool:
	if str(plate_item.get("kind", "")) != ITEM_PLATE:
		return false
	if not is_plate_ingredient(ingredient_kind):
		return false
	var extras: Array = plate_item.get("extras", [])
	if ingredient_kind in extras:
		return false
	var candidate: Array = extras.duplicate()
	candidate.append(ingredient_kind)
	# Must be a subset of at least one plated recipe.
	for dish_id in [DISH_ASTRO_BURGER, DISH_VEGGIE_BURGER]:
		var req: Array = RECIPE_DATA[dish_id]["plate_ingredients"]
		var all_ok := true
		for c in candidate:
			if not (c in req):
				all_ok = false
				break
		if all_ok:
			return true
	return false


static func combine_with_plate(plate_item: Dictionary, ingredient_kind: String) -> Dictionary:
	if not can_add_to_plate(plate_item, ingredient_kind):
		return {}
	var extras: Array = plate_item.get("extras", []).duplicate()
	extras.append(ingredient_kind)
	for dish_id in [DISH_ASTRO_BURGER, DISH_VEGGIE_BURGER]:
		var req: Array = RECIPE_DATA[dish_id]["plate_ingredients"]
		if extras.size() == req.size():
			var matches := true
			for r in req:
				if not (r in extras):
					matches = false
					break
			if matches:
				return make_item_dict(dish_id, [])
	return make_item_dict(ITEM_PLATE, extras)


static func describe_item(item: Dictionary) -> String:
	if is_empty_item(item):
		return ""
	var kind := str(item.get("kind", ""))
	if kind == ITEM_PLATE:
		var extras: Array = item.get("extras", [])
		if extras.is_empty():
			return "Plate"
		var parts: PackedStringArray = PackedStringArray()
		for e in extras:
			parts.append(get_item_label(str(e)))
		return "Plate (" + " + ".join(parts) + ")"
	return get_item_label(kind)
