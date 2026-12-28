class_name Recipes
extends RefCounted
## Single source of truth for BETWEEN BITES ingredients, recipes, overlapping starter guest pools,
## Papa Guo's 5 event barks (GDD Section 1), and verified 3D mesh paths.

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
const ITEM_PET_CHEFBBT: String = "pet_chefbbt"
const ITEM_PET_J_MINI: String = "pet_j_mini"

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
	ITEM_PATTY_COOKED: "Seared Patty",
	ITEM_LETTUCE_RAW: "Lettuce",
	ITEM_LETTUCE_CHOPPED: "Chopped Lettuce",
	ITEM_TOMATO_RAW: "Tomato",
	ITEM_TOMATO_CHOPPED: "Sliced Tomato",
	ITEM_CARROT_RAW: "Carrot",
	ITEM_CARROT_CHOPPED: "Chopped Carrot",
	ITEM_BURNT: "Burnt Mess",
	ITEM_PET_CHEFBBT: "ChefBBT",
	ITEM_PET_J_MINI: "J Mini",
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

# GDD Section 8: Overlapping starter dish pools across 3 guest archetypes (faces NEVER guarantee the dish!)
const STARTER_GUEST_IDS: Array = ["slime", "golem", "mushroom"]

const GUEST_DISH_POOLS: Dictionary = {
	"slime": [DISH_ASTRO_BURGER, DISH_VEGGIE_BURGER],
	"golem": [DISH_ASTRO_BURGER, DISH_NEBULA_STEW],
	"mushroom": [DISH_VEGGIE_BURGER, DISH_NEBULA_STEW],
	"goblin": [DISH_ASTRO_BURGER, DISH_VEGGIE_BURGER, DISH_NEBULA_STEW],
}

# GDD Section 1: Papa Guo's 5 Event Barks
const PAPA_GUO_BARKS: Dictionary = {
	"burnt": "It's fine. I'll eat it. Watch me eat it.",
	"walkout": "They left hungry. From OUR house.",
	"dazed": "Sleeping at work? Five more minutes. No. Up.",
	"great_serve": "Not bad. Your cousin did it faster. Have a dumpling.",
	"dial_yank": "Stop playing with the door!",
}

const RECIPE_DATA: Dictionary = {
	DISH_ASTRO_BURGER: {
		"id": DISH_ASTRO_BURGER,
		"name": "ASTRO BURGER",
		"short": "BURGER",
		"reward": 35,
		"patience": 98.0,
		"accent": Color("E07A3F"),
		"chips": ["BUN", "SEAR PATTY"],
		"chain": "PATTY → GRILL (Hold & Release) + BUN → PLATE → SERVE",
		"plate_ingredients": [ITEM_BUN, ITEM_PATTY_COOKED],
	},
	DISH_VEGGIE_BURGER: {
		"id": DISH_VEGGIE_BURGER,
		"name": "COMET VEGGIE",
		"short": "VEGGIE",
		"reward": 40,
		"patience": 102.0,
		"accent": Color("26A69A"),
		"chips": ["BUN", "CHOP LETTUCE", "SLICE TOMATO"],
		"chain": "LETTUCE → CHOP + TOMATO → CHOP + BUN → PLATE → SERVE",
		"plate_ingredients": [ITEM_BUN, ITEM_LETTUCE_CHOPPED, ITEM_TOMATO_CHOPPED],
	},
	DISH_NEBULA_STEW: {
		"id": DISH_NEBULA_STEW,
		"name": "NEBULA STEW",
		"short": "STEW",
		"reward": 45,
		"patience": 106.0,
		"accent": Color("D95C97"),
		"chips": ["CHOP CARROT", "SLICE TOMATO", "STEW"],
		"chain": "CARROT → CHOP + TOMATO → CHOP → STEW POT → PLATE → SERVE",
		"plate_ingredients": [],
	},
}


static func get_all_dish_ids() -> Array:
	return [DISH_ASTRO_BURGER, DISH_VEGGIE_BURGER, DISH_NEBULA_STEW]


static func get_recipe(dish_id: String) -> Dictionary:
	return RECIPE_DATA.get(dish_id, {})


static func get_papa_guo_bark(event_key: String) -> String:
	return str(PAPA_GUO_BARKS.get(event_key, ""))


static func pick_overlapping_order(cycle_idx: int) -> Dictionary:
	var guest_id: String = str(STARTER_GUEST_IDS[cycle_idx % STARTER_GUEST_IDS.size()])
	var pool: Array = GUEST_DISH_POOLS.get(guest_id, get_all_dish_ids())
	# Alternate between the 2 dishes in each guest's overlapping pool, with slight shuffle after first 3
	var dish_idx := (cycle_idx / STARTER_GUEST_IDS.size()) % pool.size()
	if cycle_idx >= 3 and randf() < 0.45:
		dish_idx = randi() % pool.size()
	return {
		"monster_id": guest_id,
		"dish_id": str(pool[dish_idx]),
	}


static func is_dish(item_id: String) -> bool:
	return RECIPE_DATA.has(item_id)


static func is_pet_item(item_id: String) -> bool:
	return item_id == ITEM_PET_CHEFBBT or item_id == ITEM_PET_J_MINI


static func get_pet_id_from_item(item_id: String) -> String:
	if item_id == ITEM_PET_CHEFBBT:
		return GuidePet.PET_CHEFBBT
	if item_id == ITEM_PET_J_MINI:
		return GuidePet.PET_J_MINI
	return ""


static func make_pet_item_dict(pet_id: String) -> Dictionary:
	var kind := ITEM_PET_CHEFBBT if pet_id == GuidePet.PET_CHEFBBT else ITEM_PET_J_MINI
	return make_item_dict(kind)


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


static func make_item_dict(kind: String, extras: Array = [], grade: String = "clean", maillard_bonus: bool = false) -> Dictionary:
	return {
		"kind": kind,
		"extras": extras.duplicate(),
		"grade": grade,
		"maillard": maillard_bonus,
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


static func combine_with_plate(plate_item: Dictionary, ingredient_kind: String, ing_grade: String = "clean", ing_maillard: bool = false) -> Dictionary:
	if not can_add_to_plate(plate_item, ingredient_kind):
		return {}
	var extras: Array = plate_item.get("extras", []).duplicate()
	extras.append(ingredient_kind)
	var prev_grade := str(plate_item.get("grade", "clean"))
	var next_grade := "passable" if (prev_grade == "passable" or ing_grade == "passable") else "clean"
	var next_maillard := bool(plate_item.get("maillard", false)) or ing_maillard

	for dish_id in [DISH_ASTRO_BURGER, DISH_VEGGIE_BURGER]:
		var req: Array = RECIPE_DATA[dish_id]["plate_ingredients"]
		if extras.size() == req.size():
			var matches := true
			for r in req:
				if not (r in extras):
					matches = false
					break
			if matches:
				return make_item_dict(dish_id, [], next_grade, next_maillard)
	return make_item_dict(ITEM_PLATE, extras, next_grade, next_maillard)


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
	var base := get_item_label(kind)
	if str(item.get("grade", "clean")) == "passable" and (kind == ITEM_PATTY_COOKED or is_dish(kind)):
		return base + " (Undercooked)"
	if bool(item.get("maillard", false)) and (kind == ITEM_PATTY_COOKED or is_dish(kind)):
		return base + " ★"
	return base
