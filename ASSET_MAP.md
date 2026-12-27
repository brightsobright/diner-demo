# ASSET_MAP.md

Verified on-disk paths under `res://assets/` (exact lowercase/uppercase casing for Android).
Do NOT re-scan `res://assets/` recursively — consult this map first.

## Summary & Missing/Empty Categories
- `res://assets/3d/restaurant/` — present (144 `.gltf` + 144 `.bin` + `restaurantbits_texture.png` both inside `gltf/` and sibling `textures/`).
- `res://assets/3d/planet/` — present (57 `.gltf` + 57 `.bin` + `spacebits_texture.png` both inside `gltf/` and sibling `textures/`).
- `res://assets/3d/food/` — **MISSING** (food meshes live in `res://assets/3d/restaurant/gltf/`).
- `res://assets/sprites/monsters/` — present (4 creature folders, 5 anims each, PNG + JSON).
- `res://assets/sprites/icons/` — present (32 PNGs).
- `res://assets/ui/kenney/` — present (6 folders, `Default/` + `Double/`, 868 PNGs total).
- `res://assets/fonts/` — present (28 `.ttf` files: Fredoka + Lilita One).
- `res://assets/audio/sfx/` — present (77 files; **`goo_` prefix MISSING**).
- `res://assets/audio/ambience/` — present (5 files; **`goo_` prefix MISSING**).
- `res://assets/vfx/pvfx/` — present (1 single effect layout under `strict/grid` & `strict/packed` + Godot 4 importer).

---

## 3D Assets

### `res://assets/3d/restaurant/`
Sibling folder `textures/` (lowercase!) exists beside `gltf/` and contains `restaurantbits_texture.png`. A copy of `restaurantbits_texture.png` also sits inside `gltf/`.

**Floors, Walls, Doors, Pillars** (`res://assets/3d/restaurant/gltf/`):
`floor_kitchen.gltf`, `floor_kitchen_small.gltf`, `wall.gltf`, `wall_decorated.gltf`, `wall_doorway.gltf`, `wall_half.gltf`, `wall_orderwindow.gltf`, `wall_orderwindow_decorated.gltf`, `wall_window_closed.gltf`, `wall_window_open.gltf`, `door_A.gltf`, `door_B.gltf`, `pillar_A.gltf`, `pillar_B.gltf`

**Counters, Cabinets, Stations & Appliances** (`res://assets/3d/restaurant/gltf/`):
- Counters: `kitchencounter_innercorner.gltf`, `kitchencounter_innercorner_backsplash.gltf`, `kitchencounter_outercorner.gltf`, `kitchencounter_outercorner_backsplash.gltf`, `kitchencounter_sink.gltf`, `kitchencounter_sink_backsplash.gltf`, `kitchencounter_straight_A.gltf`, `kitchencounter_straight_A_backsplash.gltf`, `kitchencounter_straight_A_decorated.gltf`, `kitchencounter_straight_B.gltf`, `kitchencounter_straight_B_backsplash.gltf`, `kitchencounter_straight_decorated.gltf`
- Cabinets: `kitchencabinet.gltf`, `kitchencabinet_corner.gltf`, `kitchencabinet_corner_half.gltf`, `kitchencabinet_half.gltf`
- Kitchen tables: `kitchentable_A.gltf`, `kitchentable_A_large.gltf`, `kitchentable_A_large_decorated.gltf`, `kitchentable_B.gltf`, `kitchentable_B_large.gltf`, `kitchentable_sink.gltf`, `kitchentable_sink_large.gltf`, `kitchentable_sink_large_decorated.gltf`
- Appliances: `stove_single.gltf`, `stove_single_countertop.gltf`, `stove_multi.gltf`, `stove_multi_countertop.gltf`, `stove_multi_decorated.gltf`, `oven.gltf`, `extractorhood.gltf`, `fridge_A.gltf`, `fridge_A_decorated.gltf`, `fridge_B.gltf`

**Tables & Seating** (`res://assets/3d/restaurant/gltf/`):
`table_round_A.gltf`, `table_round_A_decorated.gltf`, `table_round_A_small.gltf`, `table_round_A_small_decorated.gltf`, `table_round_B.gltf`, `chair_A.gltf`, `chair_B.gltf`, `chair_stool.gltf`

**Food, Ingredients & Crates** (`res://assets/3d/restaurant/gltf/`):
- Dishes: `food_burger.gltf`, `food_dinner.gltf`, `food_stew.gltf`, `food_vegetableburger.gltf`
- Ingredients: `food_ingredient_bun{,_bottom,_top}.gltf`, `food_ingredient_burger_{cooked,trash,uncooked}.gltf`, `food_ingredient_carrot{,_chopped,_pieces}.gltf`, `food_ingredient_cheese{,_chopped,_slice}.gltf`, `food_ingredient_ham{,_cooked,_trash}.gltf`, `food_ingredient_lettuce{,_chopped,_slice}.gltf`, `food_ingredient_onion{,_chopped,_rings}.gltf`, `food_ingredient_potato{,_chopped,_mashed}.gltf`, `food_ingredient_steak{,_pieces}.gltf`, `food_ingredient_tomato{,_slice,_slices}.gltf`, `food_ingredient_vegetableburger_{cooked,uncooked}.gltf`
- Crates: `crate.gltf`, `crate_lid.gltf`, `crate_buns.gltf`, `crate_carrots.gltf`, `crate_cheese.gltf`, `crate_ham.gltf`, `crate_lettuce.gltf`, `crate_onions.gltf`, `crate_potatoes.gltf`, `crate_steak.gltf`, `crate_tomatoes.gltf`

**Props & Utensils** (`res://assets/3d/restaurant/gltf/`):
`bowl.gltf`, `bowl_dirty.gltf`, `bowl_small.gltf`, `cuttingboard.gltf`, `dishrack.gltf`, `dishrack_plates.gltf`, `jar_{A,B,C,D}_{large,medium,small}.gltf`, `ketchup.gltf`, `mustard.gltf`, `knife.gltf`, `lid_A.gltf`, `lid_B.gltf`, `lid_large.gltf`, `menu.gltf`, `pan_006.gltf`, `pan_A.gltf`, `pan_B.gltf`, `papertowel.gltf`, `plate.gltf`, `plate_dirty.gltf`, `plate_small.gltf`, `pot_A.gltf`, `pot_A_stew.gltf`, `pot_B.gltf`, `pot_B_stew.gltf`, `pot_large.gltf`, `shelf_papertowel.gltf`, `shelf_papertowel_decorated.gltf`, `stew_bowl.gltf`, `stew_pot.gltf`, `towelrail.gltf`

### `res://assets/3d/planet/`
Sibling folder `textures/` (lowercase!) exists beside `gltf/` and contains `spacebits_texture.png`. A copy of `spacebits_texture.png` also sits inside `gltf/`.

- **Terrain & Rocks**: `terrain_low.gltf`, `terrain_low_curved.gltf`, `terrain_mining.gltf`, `terrain_slope.gltf`, `terrain_slope_inner_corner.gltf`, `terrain_slope_outer_corner.gltf`, `terrain_tall.gltf`, `terrain_tall_curved.gltf`, `rock_A.gltf`, `rock_B.gltf`, `rocks_A.gltf`, `rocks_B.gltf`
- **Base Modules, Roofs & Tunnels**: `basemodule_{A,B,C,D,E,garage}.gltf`, `roofmodule_base.gltf`, `roofmodule_cargo_{A,B,C}.gltf`, `roofmodule_solarpanels.gltf`, `tunnel_diagonal_{long,short}_{A,B}.gltf`, `tunnel_straight_{A,B}.gltf`, `structure_low.gltf`, `structure_tall.gltf`
- **Landers, Pads & Vehicles**: `lander_A.gltf`, `lander_B.gltf`, `lander_base.gltf`, `landingpad_large.gltf`, `landingpad_small.gltf`, `spacetruck.gltf`, `spacetruck_large.gltf`, `spacetruck_trailer.gltf`
- **Cargo, Power & Props**: `cargo_{A,B}{,_packed,_stacked}.gltf`, `cargodepot_{A,B,C}.gltf`, `containers_{A,B,C,D}.gltf`, `drill_structure.gltf`, `lights.gltf`, `solarpanel.gltf`, `windturbine_low.gltf`, `windturbine_tall.gltf`

---

## 2D Sprites

### `res://assets/sprites/monsters/`
Root contains `README.txt`. Each subfolder contains `LICENSE.txt`, `README.txt`, and 5 PNG + JSON pairs (`attack`, `death`, `hurt`, `idle`, `walk`):
- `monster-goblin/` — `monster-goblin-{attack,death,hurt,idle,walk}.{png,json}`
- `monster-golem/` — `monster-golem-{attack,death,hurt,idle,walk}.{png,json}`
- `monster-mushroom/` — `monster-mushroom-{attack,death,hurt,idle,walk}.{png,json}`
- `monster-slime/` — `monster-slime-{attack,death,hurt,idle,walk}.{png,json}`

### `res://assets/sprites/icons/` (32 PNGs)
`icon_01_space_rations_02.png`, `icon_01_space_rations_16.png`, `icon_02_meal_pouches_01.png`, `icon_02_meal_pouches_08.png`, `icon_03_canned_food_01.png`, `icon_04_frozen_meals_04.png`, `icon_05_convenience_food_01.png`, `icon_05_convenience_food_03.png`, `icon_06_vacuum_packs_01.png`, `icon_07_alt_protein_packs_04.png`, `icon_08_seafood_packs_02.png`, `icon_09_produce_packs_01.png`, `icon_09_produce_packs_16.png`, `icon_10_dairy_packs_01.png`, `icon_11_staples_packs_05.png`, `icon_12_bakery_breakfast_01.png`, `icon_13_condiments_packs_04.png`, `icon_14_nutrient_tubes_01.png`, `icon_15_printer_cartridges_01.png`, `icon_16_pills_supplements_03.png`, `icon_17_snacks_packs_01.png`, `icon_18_sweets_packs_01.png`, `icon_18_sweets_packs_09.png`, `icon_19_water_packs_01.png`, `icon_20_soft_drinks_01.png`, `icon_20_soft_drinks_02.png`, `icon_21_hot_drinks_01.png`, `icon_22_alcohol_drinks_01.png`, `icon_22_alcohol_drinks_03.png`, `icon_23_luxury_imports_01.png`, `icon_24_boost_consumables_01.png`, `icon_24_boost_consumables_03.png`

---

## UI (`res://assets/ui/kenney/`)
Each color folder contains `Default/` (1x) and `Double/` (2x) PNGs.
- `Blue/`, `Green/`, `Grey/`, `Red/`, `Yellow/` (82 PNGs per res, 164 per color): `arrow_*` (16), `button_*` (30: rectangle/round/square × border/depth/flat/gloss/gradient/line), `check_*` (12), `icon_*` (8), `slide_*` (13), `star*` (3).
- `Extra/` (24 PNGs per res, 48 total): `button_*` (6), `divider*` (2), `icon_*` (12), `input_*` (4).

---

## Fonts (`res://assets/fonts/`)
- **Lilita One**: `lilitaone_regular.ttf`, `lilitaone_regular_2.ttf`
- **Fredoka (Standard)**: `fredoka_light.ttf`, `fredoka_regular.ttf`, `fredoka_medium.ttf`, `fredoka_semibold.ttf`, `fredoka_bold.ttf`, `fredoka_variablefont_wdth_wght.ttf`
- **Fredoka (Width Variants)**: `fredoka_{condensed,expanded,semicondensed,semiexpanded}_{light,regular,medium,semibold,bold}.ttf`

---

## Audio

### `res://assets/audio/ambience/` (5 files)
- `cafe_`: `cafe_ambience_coffee_bar.wav`, `cafe_ambience_kitchen.wav`, `cafe_ambience_rainy_cafe.wav`
- `kitchen_`: `kitchen_pan_sizzle_loop.wav`
- `tea_`: `tea_ambient_kitchen_morning_loop_01.ogg`
- `goo_`: **MISSING** (none present)

### `res://assets/audio/sfx/` (77 files)
- `cafe_` (43 `.wav`): `cafe_cash_register`, `cafe_chop_knife`, `cafe_coffee_grinder`, `cafe_coins`, `cafe_cup_clink`, `cafe_cup_place`, `cafe_customer_happy`, `cafe_customer_unhappy`, `cafe_door_bell`, `cafe_egg_crack`, `cafe_espresso_pour`, `cafe_ice_cubes`, `cafe_jingle_cafe_close`, `cafe_jingle_cafe_open`, `cafe_jingle_day_earnings`, `cafe_jingle_perfect_order`, `cafe_kettle_whistle`, `cafe_knead_dough`, `cafe_menu_close`, `cafe_menu_open`, `cafe_milk_steam`, `cafe_new_order`, `cafe_order_ready`, `cafe_oven_close`, `cafe_oven_open`, `cafe_oven_timer`, `cafe_plate_place`, `cafe_pour_coffee`, `cafe_pour_tea`, `cafe_receipt_print`, `cafe_recipe_unlocked`, `cafe_rolling_pin`, `cafe_serve_dish`, `cafe_sizzle`, `cafe_spoon_stir`, `cafe_sugar_spoon`, `cafe_tip_jar`, `cafe_ui_back`, `cafe_ui_click`, `cafe_ui_confirm`, `cafe_ui_error`, `cafe_ui_hover`, `cafe_whisk`
- `kitchen_` (5 `.wav`): `kitchen_chop_vegetable_fast`, `kitchen_kettle_whistle`, `kitchen_kitchen_timer_ding`, `kitchen_plate_set_down`, `kitchen_water_boil_rolling`
- `tea_` (29 `.wav`): `tea_baking_bread_slice_01`, `tea_baking_cookie_bite_01`, `tea_baking_egg_crack_01`, `tea_baking_oven_door_01`, `tea_baking_oven_timer_ding_01`, `tea_baking_whisk_bowl_01`, `tea_coffee_marshmallow_drop_01`, `tea_coffee_mug_set_down_01`, `tea_cooking_chop_vegetables_01`, `tea_cooking_jar_open_01`, `tea_cooking_pan_sizzle_01`, `tea_cooking_pepper_grinder_01`, `tea_cooking_pot_simmer_01`, `tea_cooking_toaster_pop_01`, `tea_dishes_glass_clink_01`, `tea_tea_cup_on_saucer_01`, `tea_tea_kettle_fill_01`, `tea_tea_kettle_whistle_01`, `tea_tea_pour_tea_01`, `tea_tea_spoon_clink_01`, `tea_tea_spoon_stir_teacup_01`, `tea_ui_cash_register_01`, `tea_ui_coin_tip_jar_01`, `tea_ui_door_bell_chime_01`, `tea_ui_ingredient_add_01`, `tea_ui_order_ready_bell_01`, `tea_ui_recipe_complete_01`, `tea_ui_soft_click_01`, `tea_ui_soft_pop_01`
- `goo_`: **MISSING** (none present)

---

## VFX (`res://assets/vfx/pvfx/`)
- Docs/Catalog: `CATALOG.html`, `IMPORTING.md`
- Importer script: `res://assets/vfx/pvfx/godot4_importer/pvfx_import.gd`
- Effect sheets (strict tier only; no `effects/` multi-effect tree or `lit/` tier):
  - `res://assets/vfx/pvfx/strict/grid/` — `manifest.json`, `recipe.json`, `sprite-sheet.png`
  - `res://assets/vfx/pvfx/strict/packed/` — `manifest.json`, `recipe.json`, `sprite-sheet.png`
- `IMPORTING.md` summary: Grid sheets use 8 row-major columns with `source_size` cell dimensions, nearest-neighbor filtering, and clamp wrapping; packed sheets trim frames and require `manifest.json` pivots/bounds. Run `pvfx_import.gd` in the Godot Script Editor (`TARGET_PATH` set to the effect folder) to generate a `SpriteFrames` `.tres` beside each `manifest.json`.
