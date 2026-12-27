extends Node
## Single-path host-authoritative gameplay controller for BETWEEN BITES.
## Runs identically in SOLO (OfflineMultiplayerPeer) and 2-player LAN CO-OP (ENet port 7777).

const SHIFT_DURATION_SEC: float = 150.0
const INTERACT_RADIUS: float = 1.95
const CHOP_DURATION_SEC: float = 1.8
const CHOP_TAP_BOOST_SEC: float = 0.45
const GRILL_COOK_SEC: float = 3.8
const GRILL_GRACE_SEC: float = 3.4
const GRILL_WARN_SEC: float = 4.6
const STEW_COOK_SEC: float = 4.2
const STEW_GRACE_SEC: float = 4.0
const STEW_WARN_SEC: float = 4.8

const PORTAL_POS: Vector3 = Vector3(3.8, 0.0, -8.4)
const WINDOW_SLOTS: Array = [
	Vector3(2.55, 0.0, -6.55),
	Vector3(3.80, 0.0, -6.55),
	Vector3(5.05, 0.0, -6.55),
]
const SPAWN_POSITIONS: Dictionary = {
	1: Vector3(-2.3, 0.0, 1.8),
	2: Vector3(1.8, 0.0, 1.8),
}

@onready var diner_room: Node3D = $DinerRoom
@onready var stations_root: Node3D = $Stations
@onready var chefs_root: Node3D = $Chefs
@onready var customers_root: Node3D = $Customers
@onready var vfx_root: Node3D = $VFX
@onready var collisions_root: Node3D = $Collisions

var _audio: AudioManager
var _hud: GameHUD
var _stations: Dictionary = {}   # station_id -> KitchenStation
var _chefs: Dictionary = {}      # peer_id -> ChefActor
var _customers: Dictionary = {}  # order_id -> CustomerActor

# Host-authoritative state (replicated to all peers)
var _shift_active: bool = false
var _shift_time: float = SHIFT_DURATION_SEC
var _coins: int = 0
var _combo: int = 0
var _best_combo: int = 0
var _served_count: int = 0
var _missed_count: int = 0
var _station_states: Dictionary = {}  # station_id -> Dictionary
var _chef_hands: Dictionary = {}      # peer_id -> Dictionary (item dict)
var _orders: Array = []               # Array[Dictionary]

# Host-only bookkeeping
var _next_order_id: int = 1
var _spawn_timer: float = 1.2
var _monster_cycle_idx: int = 0
var _dish_cycle_idx: int = 0
var _ready_peers: Dictionary = {}     # peer_id -> true
var _sync_accum: float = 0.0
var _warn_beep_accum: float = 0.0

# Local input & UI bookkeeping
var _pose_send_accum: float = 0.0
var _targeted_station_id: String = ""
var _targeted_teammate_id: int = -1
var _ticket_refresh_accum: float = 0.0
var _last_displayed_coins: int = 0
var _received_initial_sync: bool = false


func _exit_tree() -> void:
	if Net.peer_left.is_connected(_on_net_peer_left):
		Net.peer_left.disconnect(_on_net_peer_left)


func _ready() -> void:
	# Ensure safe multiplayer peer if game.tscn is launched directly in the Godot editor.
	if not multiplayer.has_multiplayer_peer() or Net.mode == Net.Mode.NONE:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		Net.mode = Net.Mode.SOLO
		Net.players = {1: {"slot": 1, "name": "Chef 1"}}
		Net.is_in_game = true

	if diner_room != null and diner_room.has_method("set_gameplay_mode"):
		diner_room.set_gameplay_mode(true)

	_audio = AudioManager.new()
	_audio.name = "GameAudio"
	add_child(_audio)
	_audio.start_ambience(-14.5)

	_hud = GameHUD.new()
	_hud.name = "GameHUD"
	add_child(_hud)
	_hud.interact_pressed.connect(_on_local_interact_pressed)
	_hud.dash_pressed.connect(_on_local_dash_pressed)
	_hud.mute_toggled.connect(_on_mute_toggled)
	_hud.rematch_requested.connect(_on_rematch_requested)
	_hud.leave_requested.connect(_on_leave_requested)
	_hud.update_mute_state(_audio.is_muted())

	Net.peer_left.connect(_on_net_peer_left)

	_build_kitchen_collisions()
	_build_stations()
	_spawn_chefs()

	if Net.is_host():
		_ready_peers[1] = true
		_received_initial_sync = true
		_start_new_shift_host()
	else:
		_rpc_client_scene_ready.rpc_id(1)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _hud.is_modal_open():
			_hud.close_pause_menu()
		else:
			_hud.open_pause_menu()
		return

	if _hud.is_modal_open() or not _shift_active:
		return

	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_on_local_interact_pressed()
	elif event.is_action_pressed("throw_dash"):
		get_viewport().set_input_as_handled()
		_on_local_dash_pressed()


func _physics_process(delta: float) -> void:
	var local_chef := _get_local_chef()
	if local_chef != null:
		var move_dir := Vector3.ZERO
		if _shift_active and not _hud.is_modal_open():
			move_dir = _read_world_move_input()
		local_chef.step_local_movement(delta, move_dir)
		_hud.update_dash_cooldown(local_chef.get_dash_cooldown_ratio())
		_update_local_targeting(local_chef)

		# Throttled ~20 Hz unreliable pose sync for ready LAN peers
		if Net.is_coop() and not multiplayer.get_peers().is_empty():
			_pose_send_accum += delta
			if _pose_send_accum >= 0.05:
				_pose_send_accum = 0.0
				if Net.is_host():
					for pid in multiplayer.get_peers():
						if _ready_peers.has(pid):
							_rpc_chef_pose.rpc_id(pid, local_chef.global_position, local_chef.facing_yaw, local_chef.is_moving)
				elif _received_initial_sync:
					_rpc_chef_pose.rpc_id(1, local_chef.global_position, local_chef.facing_yaw, local_chef.is_moving)

	if Net.is_host() and _shift_active:
		_host_simulate_tick(delta)

	_update_world_hud_overlays()
	_ticket_refresh_accum += delta
	if _ticket_refresh_accum >= 0.12:
		_ticket_refresh_accum = 0.0
		_hud.update_order_tickets(_orders)
		_hud.update_stats(_shift_time, _coins, _combo, false)


func _build_kitchen_collisions() -> void:
	# Wide, collision-safe kitchen lanes inside the 12m x 12m room (x,z in [-5.75, +5.75])
	# Outer perimeter walls
	_add_collider("Wall_North", Vector3(0.0, 1.0, -5.95), Vector3(12.2, 2.0, 0.5))
	_add_collider("Wall_South", Vector3(0.0, 1.0, 5.95), Vector3(12.2, 2.0, 0.5))
	_add_collider("Wall_West", Vector3(-5.95, 1.0, 0.0), Vector3(0.5, 2.0, 12.2))
	_add_collider("Wall_East", Vector3(5.95, 1.0, 0.0), Vector3(0.5, 2.0, 12.2))

	# North counter line (z = -5.75 to -3.85; leaves 2.65m corridor to center island)
	_add_collider("Counters_North", Vector3(0.0, 0.7, -4.80), Vector3(11.6, 1.4, 1.90))

	# West ingredient crates + fridge (x = -5.75 to -4.05; leaves 2.20m corridor to center island)
	_add_collider("Crates_West", Vector3(-4.90, 0.7, 1.05), Vector3(1.70, 1.4, 9.4))

	# Center Prep Island (x in [-1.80, +1.10], z in [-1.15, +0.75])
	_add_collider("CenterIsland", Vector3(-0.35, 0.7, -0.20), Vector3(2.90, 1.4, 1.90))

	# Tucked SE Dining Zone (kept well clear of main cooking loop)
	_add_collider("Dining_SE", Vector3(4.45, 0.7, 4.05), Vector3(2.55, 1.4, 3.25))
	_add_collider("Dining_S", Vector3(1.75, 0.7, 4.95), Vector3(2.15, 1.4, 1.65))


func _add_collider(col_name: String, pos: Vector3, box_size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = col_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	cs.shape = shape
	body.add_child(cs)
	collisions_root.add_child(body)


func _build_stations() -> void:
	var defs: Array = [
		["crate_patties", "crate", "PATTY", Vector3(-4.85, 0.0, -2.75), Recipes.ITEM_PATTY_RAW, 0.65],
		["crate_buns", "crate", "BUNS", Vector3(-4.85, 0.0, -1.15), Recipes.ITEM_BUN, 0.65],
		["crate_tomatoes", "crate", "TOMATO", Vector3(-4.85, 0.0, 0.45), Recipes.ITEM_TOMATO_RAW, 0.65],
		["crate_lettuce", "crate", "LETTUCE", Vector3(-4.85, 0.0, 2.05), Recipes.ITEM_LETTUCE_RAW, 0.65],
		["crate_carrots", "crate", "CARROT", Vector3(-4.85, 0.0, 3.65), Recipes.ITEM_CARROT_RAW, 0.65],
		["counter_nw", "counter", "PREP", Vector3(-4.75, 0.0, -4.75), "", 1.03],
		["stove_grill", "grill", "GRILL", Vector3(-2.75, 0.0, -4.75), "", 1.03],
		["stove_stew", "stew", "STEW POT", Vector3(-0.75, 0.0, -4.75), "", 1.03],
		["plate_stack", "plates", "PLATES", Vector3(1.25, 0.0, -4.75), "", 1.03],
		["serve_pass", "serve", "SERVE", Vector3(3.25, 0.0, -4.75), "", 1.03],
		["trash_bin", "trash", "TRASH", Vector3(5.05, 0.0, -4.75), "", 0.68],
		["chop_1", "chop", "CHOP", Vector3(-1.10, 0.0, -0.20), "", 1.08],
		["chop_2", "chop", "CHOP", Vector3(0.40, 0.0, -0.20), "", 1.08],
	]

	for d in defs:
		var st := KitchenStation.new()
		st.name = str(d[0])
		st.configure(str(d[0]), str(d[1]), str(d[2]), d[3], str(d[4]), float(d[5]))
		stations_root.add_child(st)
		_stations[st.station_id] = st
		_station_states[st.station_id] = _make_default_station_state(st.station_type)


func _make_default_station_state(st_type: String) -> Dictionary:
	return {
		"type": st_type,
		"item": {},
		"phase": "idle",       # idle, chopping, cooking, ready, warning, burnt
		"progress": 0.0,       # 0..1 for active progress ring
		"timer": 0.0,
		"stew_parts": [],      # ["carrot_chopped", "tomato_chopped"]
	}


func _spawn_chefs() -> void:
	for c in chefs_root.get_children():
		c.queue_free()
	_chefs.clear()
	_chef_hands.clear()

	var local_id := Net.get_local_peer_id()
	var player_ids: Array = Net.players.keys()
	player_ids.sort()
	if player_ids.is_empty():
		player_ids = [local_id]

	for pid in player_ids:
		var p_int := int(pid)
		var info: Dictionary = Net.players.get(pid, {"slot": 1})
		var slot := int(info.get("slot", 1))
		var chef := ChefActor.new()
		chef.name = "Chef_%d" % p_int
		chef.configure(p_int, slot, p_int == local_id, false)
		var spawn_pos: Vector3 = SPAWN_POSITIONS.get(slot, Vector3(0.0, 0.0, 2.0))
		chef.position = spawn_pos
		chefs_root.add_child(chef)
		chef.apply_network_pose(spawn_pos, 0.0, false)
		_chefs[p_int] = chef
		_chef_hands[p_int] = {}


func _get_local_chef() -> ChefActor:
	var pid := Net.get_local_peer_id()
	if _chefs.has(pid):
		return _chefs[pid] as ChefActor
	return null


func _read_world_move_input() -> Vector3:
	var raw := Vector2.ZERO
	if _hud != null and _hud.joystick != null and _hud.joystick.output.length() > 0.02:
		raw = _hud.joystick.output
	else:
		raw.x = Input.get_axis("move_left", "move_right")
		raw.y = Input.get_axis("move_up", "move_down")
		if raw.length() > 1.0:
			raw = raw.normalized()

	if raw.length() < 0.05:
		return Vector3.ZERO

	# Project screen-space joystick/WASD onto the kitchen floor aligned with Camera3D
	var cam := _get_camera()
	if cam == null:
		return Vector3(raw.x, 0.0, raw.y)

	var cam_basis := cam.global_transform.basis
	var right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
	var forward := Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()
	return right * raw.x + forward * (-raw.y)


func _get_camera() -> Camera3D:
	if diner_room != null and diner_room.has_node("Camera3D"):
		return diner_room.get_node("Camera3D") as Camera3D
	return get_viewport().get_camera_3d()


# =============================================================================
# HOST AUTHORITATIVE SIMULATION
# =============================================================================

func _start_new_shift_host() -> void:
	_shift_active = true
	_shift_time = SHIFT_DURATION_SEC
	_coins = 0
	_combo = 0
	_best_combo = 0
	_served_count = 0
	_missed_count = 0
	_next_order_id = 1
	_spawn_timer = 1.0
	_orders.clear()

	for sid in _stations.keys():
		var st: KitchenStation = _stations[sid]
		_station_states[sid] = _make_default_station_state(st.station_type)

	for pid in _chefs.keys():
		_chef_hands[int(pid)] = {}
		var chef: ChefActor = _chefs[pid]
		var spawn_pos: Vector3 = SPAWN_POSITIONS.get(chef.slot, Vector3(0.0, 0.0, 2.0))
		chef.global_position = spawn_pos
		chef.apply_network_pose(spawn_pos, 0.0, false)

	_clear_customer_actors()
	_broadcast_full_state()
	_broadcast_feedback("shift_start", Vector3(0.0, 1.5, -2.0), "ORDER UP!", Color("FFE26A"), "shift_start", "")


func _host_simulate_tick(delta: float) -> void:
	_shift_time = maxf(0.0, _shift_time - delta)
	if _shift_time <= 0.0:
		_finish_shift_host()
		return

	var state_dirty := false
	var any_warning := false

	# 1. Advance station timers (chop, grill, stew)
	for sid in _station_states.keys():
		var st_state: Dictionary = _station_states[sid]
		var st_node: KitchenStation = _stations[sid]
		var st_type: String = str(st_state["type"])
		var phase: String = str(st_state["phase"])

		if st_type == "chop" and phase == "chopping":
			if _is_any_chef_near(st_node.global_position, 2.35):
				st_state["timer"] = float(st_state["timer"]) + delta
				st_state["progress"] = clampf(float(st_state["timer"]) / CHOP_DURATION_SEC, 0.0, 1.0)
				if float(st_state["timer"]) >= CHOP_DURATION_SEC:
					var raw_kind := str(st_state["item"].get("kind", ""))
					var result_kind := Recipes.get_chopped_result(raw_kind)
					st_state["item"] = Recipes.make_item_dict(result_kind)
					st_state["phase"] = "idle"
					st_state["progress"] = 0.0
					st_state["timer"] = 0.0
					state_dirty = true
					_broadcast_feedback("chop_done", st_node.global_position + Vector3(0.0, 1.25, 0.0), "CHOPPED!", UIStyle.LIME, "pickup", "chop")

		elif st_type == "grill" and phase in ["cooking", "ready", "warning"]:
			st_state["timer"] = float(st_state["timer"]) + delta
			var t := float(st_state["timer"])
			if phase == "cooking":
				st_state["progress"] = clampf(t / GRILL_COOK_SEC, 0.0, 1.0)
				if t >= GRILL_COOK_SEC:
					st_state["item"] = Recipes.make_item_dict(Recipes.ITEM_PATTY_COOKED)
					st_state["phase"] = "ready"
					st_state["progress"] = 1.0
					st_state["timer"] = 0.0
					state_dirty = true
					_broadcast_feedback("cook_ready", st_node.global_position + Vector3(0.0, 1.35, 0.0), "READY!", UIStyle.LIME, "cook_ready", "sizzle")
			elif phase == "ready":
				if t >= GRILL_GRACE_SEC:
					st_state["phase"] = "warning"
					st_state["timer"] = 0.0
					st_state["progress"] = 0.0
					state_dirty = true
			elif phase == "warning":
				any_warning = true
				st_state["progress"] = clampf(t / GRILL_WARN_SEC, 0.0, 1.0)
				if t >= GRILL_WARN_SEC:
					st_state["item"] = Recipes.make_item_dict(Recipes.ITEM_BURNT)
					st_state["phase"] = "burnt"
					st_state["progress"] = 1.0
					st_state["timer"] = 0.0
					state_dirty = true
					_broadcast_feedback("burnt", st_node.global_position + Vector3(0.0, 1.4, 0.0), "BURNT!", UIStyle.CHERRY, "burnt", "smoke")

		elif st_type == "stew" and phase in ["cooking", "ready", "warning"]:
			st_state["timer"] = float(st_state["timer"]) + delta
			var t := float(st_state["timer"])
			if phase == "cooking":
				st_state["progress"] = clampf(t / STEW_COOK_SEC, 0.0, 1.0)
				if t >= STEW_COOK_SEC:
					st_state["phase"] = "ready"
					st_state["progress"] = 1.0
					st_state["timer"] = 0.0
					state_dirty = true
					_broadcast_feedback("cook_ready", st_node.global_position + Vector3(0.0, 1.4, 0.0), "STEW READY!", UIStyle.LIME, "cook_ready", "sizzle")
			elif phase == "ready":
				if t >= STEW_GRACE_SEC:
					st_state["phase"] = "warning"
					st_state["timer"] = 0.0
					st_state["progress"] = 0.0
					state_dirty = true
			elif phase == "warning":
				any_warning = true
				st_state["progress"] = clampf(t / STEW_WARN_SEC, 0.0, 1.0)
				if t >= STEW_WARN_SEC:
					st_state["phase"] = "burnt"
					st_state["progress"] = 1.0
					st_state["timer"] = 0.0
					state_dirty = true
					_broadcast_feedback("burnt", st_node.global_position + Vector3(0.0, 1.4, 0.0), "BURNT!", UIStyle.CHERRY, "burnt", "smoke")

	if any_warning:
		_warn_beep_accum += delta
		if _warn_beep_accum >= 1.15:
			_warn_beep_accum = 0.0
			_broadcast_feedback("warn_beep", Vector3.ZERO, "", Color.WHITE, "burn_warn", "")
	else:
		_warn_beep_accum = 0.8

	# 2. Spawn monster customers from the glowing warp portal
	_spawn_timer -= delta
	if _orders.is_empty() and _spawn_timer > 1.2:
		_spawn_timer = 1.2
	if _spawn_timer <= 0.0 and _orders.size() < 3:
		_spawn_order_host()
		var base_cd := 11.0 if Net.get_player_count() >= 2 else 14.5
		_spawn_timer = base_cd
		state_dirty = true

	# 3. Countdown customer patience
	for i in range(_orders.size() - 1, -1, -1):
		var ord: Dictionary = _orders[i]
		ord["patience"] = maxf(0.0, float(ord["patience"]) - delta)
		if float(ord["patience"]) <= 0.0:
			var expired_id := int(ord["id"])
			var slot_idx := int(ord["slot_idx"])
			_orders.remove_at(i)
			_missed_count += 1
			_combo = 0
			state_dirty = true
			var wpos: Vector3 = WINDOW_SLOTS[clampi(slot_idx, 0, WINDOW_SLOTS.size() - 1)]
			_broadcast_customer_event("timeout", expired_id, wpos)

	# 4. Sync state (~10 Hz periodic + immediate when dirty)
	_sync_accum += delta
	if state_dirty or _sync_accum >= 0.10:
		_sync_accum = 0.0
		_broadcast_full_state()


func _spawn_order_host() -> void:
	var used_slots: Array = []
	for o in _orders:
		used_slots.append(int(o["slot_idx"]))

	var slot_idx := 0
	for candidate in [1, 0, 2]:
		if not (candidate in used_slots):
			slot_idx = candidate
			break

	var dishes := Recipes.get_all_dish_ids()
	var dish_id: String = str(dishes[_dish_cycle_idx % dishes.size()])
	_dish_cycle_idx += 1
	if _orders.size() > 0 and randf() < 0.45:
		dish_id = str(dishes[randi() % dishes.size()])

	var monsters := MonsterSpriteDB.get_all_monster_ids()
	var monster_id: String = str(monsters[_monster_cycle_idx % monsters.size()])
	_monster_cycle_idx += 1

	var recipe := Recipes.get_recipe(dish_id)
	var pat := float(recipe.get("patience", 58.0))
	var order := {
		"id": _next_order_id,
		"dish_id": dish_id,
		"monster_id": monster_id,
		"slot_idx": slot_idx,
		"patience": pat,
		"max_patience": pat,
	}
	_next_order_id += 1
	_orders.append(order)
	_broadcast_feedback("arrive", PORTAL_POS + Vector3(0.0, 0.9, 0.0), "", Color.WHITE, "customer_arrive", "portal")


func _finish_shift_host() -> void:
	_shift_active = false
	var stars := 1
	if _coins >= 260 or _served_count >= 7:
		stars = 3
	elif _coins >= 140 or _served_count >= 4:
		stars = 2
	elif _served_count == 0 and _coins == 0:
		stars = 1

	var summary := {
		"coins": _coins,
		"served": _served_count,
		"missed": _missed_count,
		"best_combo": _best_combo,
		"stars": stars,
	}
	_broadcast_full_state()
	_rpc_show_summary.rpc(summary)


func _is_any_chef_near(world_pos: Vector3, radius: float) -> bool:
	for pid in _chefs.keys():
		var chef: ChefActor = _chefs[pid]
		if is_instance_valid(chef):
			var d := Vector2(chef.global_position.x - world_pos.x, chef.global_position.z - world_pos.z).length()
			if d <= radius:
				return true
	return false


# =============================================================================
# INTERACTION RESOLUTION (HOST AUTHORITATIVE)
# =============================================================================

@rpc("any_peer", "call_local", "reliable")
func _rpc_request_interact(chef_pos: Vector3, chef_yaw: float) -> void:
	if not Net.is_host() or not _shift_active:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = Net.get_local_peer_id()
	if not _chef_hands.has(sender_id):
		return

	# Update authoritative chef pos snapshot slightly for accurate range checks
	if _chefs.has(sender_id):
		var c: ChefActor = _chefs[sender_id]
		if not c.is_local:
			c.apply_network_pose(chef_pos, chef_yaw, c.is_moving)

	var best_sid := _find_best_station_id(chef_pos, chef_yaw)
	if not best_sid.is_empty():
		var changed := _resolve_station_interact_host(sender_id, best_sid)
		if changed:
			_broadcast_full_state()
		return

	# Direct Chef-to-Chef hand-off in Co-op when no station is in range!
	var held: Dictionary = _chef_hands[sender_id]
	if not Recipes.is_empty_item(held):
		var mate_id := _find_nearby_teammate(sender_id, chef_pos, 1.55)
		if mate_id != -1 and Recipes.is_empty_item(_chef_hands.get(mate_id, {})):
			_chef_hands[mate_id] = held.duplicate(true)
			_chef_hands[sender_id] = {}
			_broadcast_full_state()
			_broadcast_feedback("pass", chef_pos + Vector3(0.0, 1.4, 0.0), "PASS!", UIStyle.TEAL, "pickup", "pickup")


func _resolve_station_interact_host(peer_id: int, sid: String) -> bool:
	var st_node: KitchenStation = _stations[sid]
	var st_state: Dictionary = _station_states[sid]
	var st_type: String = str(st_state["type"])
	var held: Dictionary = _chef_hands.get(peer_id, {})
	var held_kind := str(held.get("kind", ""))
	var st_item: Dictionary = st_state.get("item", {})
	var st_kind := str(st_item.get("kind", ""))
	var pos := st_node.global_position + Vector3(0.0, 1.25, 0.0)

	match st_type:
		"crate":
			if Recipes.is_empty_item(held):
				_chef_hands[peer_id] = Recipes.make_item_dict(st_node.crate_item)
				_broadcast_feedback("pickup", pos, "", Color.WHITE, "pickup", "pickup")
				return true
			return false

		"plates":
			if Recipes.is_empty_item(held):
				_chef_hands[peer_id] = Recipes.make_item_dict(Recipes.ITEM_PLATE, [])
				_broadcast_feedback("pickup", pos, "", Color.WHITE, "plate", "pickup")
				return true
			# Ergonomic shortcut: holding a valid plateable ingredient at the Plate Stack plates it immediately!
			if Recipes.is_plate_ingredient(held_kind):
				var new_plate := Recipes.combine_with_plate(Recipes.make_item_dict(Recipes.ITEM_PLATE, []), held_kind)
				if not new_plate.is_empty():
					_chef_hands[peer_id] = new_plate
					_broadcast_feedback("plate", pos, "PLATED!", UIStyle.TEAL, "plate", "pickup")
					return true
			return false

		"trash":
			if not Recipes.is_empty_item(held):
				_chef_hands[peer_id] = {}
				_broadcast_feedback("trash", pos, "CLEARED", UIStyle.CHERRY, "trash", "smoke")
				return true
			return false

		"serve":
			if Recipes.is_dish(held_kind):
				return _try_serve_dish_host(peer_id, held_kind, pos)
			if not Recipes.is_empty_item(held):
				_broadcast_feedback("err", pos, "PLATE FIRST!", UIStyle.CHERRY, "ui_error", "")
			return false

		"grill":
			var phase := str(st_state["phase"])
			# Place raw patty on empty grill
			if Recipes.is_empty_item(st_item) and Recipes.is_grillable(held_kind):
				st_state["item"] = held.duplicate(true)
				st_state["phase"] = "cooking"
				st_state["timer"] = 0.0
				st_state["progress"] = 0.0
				_chef_hands[peer_id] = {}
				_broadcast_feedback("sizzle", pos, "SIZZLE!", UIStyle.AMBER, "cook_sizzle", "sizzle")
				return true
			# Scoop cooked patty directly onto a held plate!
			if not Recipes.is_empty_item(st_item) and st_kind == Recipes.ITEM_PATTY_COOKED and held_kind == Recipes.ITEM_PLATE:
				var combined := Recipes.combine_with_plate(held, Recipes.ITEM_PATTY_COOKED)
				if not combined.is_empty():
					_chef_hands[peer_id] = combined
					st_state["item"] = {}
					st_state["phase"] = "idle"
					st_state["timer"] = 0.0
					st_state["progress"] = 0.0
					var done_txt := "BURGER!" if Recipes.is_dish(str(combined["kind"])) else "PLATED!"
					_broadcast_feedback("plate", pos, done_txt, UIStyle.LIME, "plate", "sizzle")
					return true
			# Take finished or burnt item with empty hands
			if not Recipes.is_empty_item(st_item) and Recipes.is_empty_item(held) and phase != "cooking":
				_chef_hands[peer_id] = st_item.duplicate(true)
				st_state["item"] = {}
				st_state["phase"] = "idle"
				st_state["timer"] = 0.0
				st_state["progress"] = 0.0
				_broadcast_feedback("pickup", pos, "", Color.WHITE, "pickup", "pickup")
				return true
			return false

		"stew":
			var phase := str(st_state["phase"])
			var parts: Array = st_state["stew_parts"]
			# Add chopped carrot or sliced tomato in either order!
			if phase == "idle" and Recipes.is_stew_ingredient(held_kind) and not (held_kind in parts):
				parts.append(held_kind)
				_chef_hands[peer_id] = {}
				if parts.size() >= Recipes.STEW_REQUIRED.size():
					st_state["phase"] = "cooking"
					st_state["timer"] = 0.0
					st_state["progress"] = 0.0
					_broadcast_feedback("simmer", pos, "SIMMERING!", UIStyle.AMBER, "cook_simmer", "sizzle")
				else:
					_broadcast_feedback("add_stew", pos, "1/2 IN POT", UIStyle.TEAL, "drop", "pickup")
				return true
			# Scoop ready stew with clean empty plate!
			if phase in ["ready", "warning"] and held_kind == Recipes.ITEM_PLATE and (held.get("extras", []) as Array).is_empty():
				_chef_hands[peer_id] = Recipes.make_item_dict(Recipes.DISH_NEBULA_STEW)
				st_state["stew_parts"] = []
				st_state["phase"] = "idle"
				st_state["timer"] = 0.0
				st_state["progress"] = 0.0
				_broadcast_feedback("scoop", pos, "NEBULA STEW!", Color("FF79C6"), "plate", "sizzle")
				return true
			# Clear burnt stew pot
			if phase == "burnt" and Recipes.is_empty_item(held):
				st_state["stew_parts"] = []
				st_state["phase"] = "idle"
				st_state["timer"] = 0.0
				st_state["progress"] = 0.0
				_chef_hands[peer_id] = Recipes.make_item_dict(Recipes.ITEM_BURNT)
				_broadcast_feedback("burnt_take", pos, "TOSS IT!", UIStyle.CHERRY, "trash", "smoke")
				return true
			return false

		"chop", "counter":
			var phase := str(st_state["phase"])
			# Speed-chop boost when tapping INTERACT on an actively chopping board!
			if st_type == "chop" and phase == "chopping":
				st_state["timer"] = float(st_state["timer"]) + CHOP_TAP_BOOST_SEC
				st_state["progress"] = clampf(float(st_state["timer"]) / CHOP_DURATION_SEC, 0.0, 1.0)
				if float(st_state["timer"]) >= CHOP_DURATION_SEC:
					var raw_kind := str(st_item.get("kind", ""))
					st_state["item"] = Recipes.make_item_dict(Recipes.get_chopped_result(raw_kind))
					st_state["phase"] = "idle"
					st_state["timer"] = 0.0
					st_state["progress"] = 0.0
					_broadcast_feedback("chop_done", pos, "CHOPPED!", UIStyle.LIME, "chop", "chop")
				else:
					_broadcast_feedback("chop_hit", pos, "", Color.WHITE, "chop", "chop")
				return true

			# Combine held ingredient onto a plate resting on counter/board
			if not Recipes.is_empty_item(st_item) and st_kind == Recipes.ITEM_PLATE and Recipes.can_add_to_plate(st_item, held_kind):
				var res := Recipes.combine_with_plate(st_item, held_kind)
				st_state["item"] = res
				_chef_hands[peer_id] = {}
				var txt := "READY!" if Recipes.is_dish(str(res["kind"])) else "PLATED!"
				_broadcast_feedback("plate", pos, txt, UIStyle.LIME if Recipes.is_dish(str(res["kind"])) else UIStyle.TEAL, "plate", "pickup")
				return true

			# Combine resting ingredient onto a held plate!
			if not Recipes.is_empty_item(st_item) and held_kind == Recipes.ITEM_PLATE and Recipes.can_add_to_plate(held, st_kind):
				var res := Recipes.combine_with_plate(held, st_kind)
				_chef_hands[peer_id] = res
				st_state["item"] = {}
				var txt := "READY!" if Recipes.is_dish(str(res["kind"])) else "PLATED!"
				_broadcast_feedback("plate", pos, txt, UIStyle.LIME if Recipes.is_dish(str(res["kind"])) else UIStyle.TEAL, "plate", "pickup")
				return true

			# Place item onto empty chop board / counter
			if Recipes.is_empty_item(st_item) and not Recipes.is_empty_item(held):
				st_state["item"] = held.duplicate(true)
				_chef_hands[peer_id] = {}
				if st_type == "chop" and Recipes.is_choppable(held_kind):
					st_state["phase"] = "chopping"
					st_state["timer"] = 0.0
					st_state["progress"] = 0.0
					_broadcast_feedback("chop_start", pos, "CHOP!", UIStyle.AMBER, "chop", "chop")
				else:
					_broadcast_feedback("drop", pos, "", Color.WHITE, "drop", "pickup")
				return true

			# Pick up item from chop board / counter with empty hands
			if not Recipes.is_empty_item(st_item) and Recipes.is_empty_item(held):
				_chef_hands[peer_id] = st_item.duplicate(true)
				st_state["item"] = {}
				st_state["phase"] = "idle"
				st_state["timer"] = 0.0
				st_state["progress"] = 0.0
				_broadcast_feedback("pickup", pos, "", Color.WHITE, "pickup", "pickup")
				return true

	return false


func _try_serve_dish_host(peer_id: int, dish_id: String, pass_pos: Vector3) -> bool:
	# Find the most urgent (lowest remaining patience) matching order
	var match_idx := -1
	var lowest_pat := 99999.0
	for i in range(_orders.size()):
		var ord: Dictionary = _orders[i]
		if str(ord["dish_id"]) == dish_id and float(ord["patience"]) < lowest_pat:
			lowest_pat = float(ord["patience"])
			match_idx = i

	if match_idx == -1:
		_broadcast_feedback("no_order", pass_pos, "NO ORDER!", UIStyle.CHERRY, "ui_error", "")
		return false

	var served_order: Dictionary = _orders[match_idx]
	_orders.remove_at(match_idx)
	_chef_hands[peer_id] = {}

	var recipe := Recipes.get_recipe(dish_id)
	var base_pay := int(recipe.get("reward", 35))
	var pat_ratio := clampf(float(served_order["patience"]) / maxf(1.0, float(served_order["max_patience"])), 0.0, 1.0)
	var fresh_bonus := 10 if pat_ratio >= 0.52 else 0

	_combo += 1
	_best_combo = maxi(_best_combo, _combo)
	_served_count += 1
	var combo_bonus := (_combo - 1) * 5 if _combo >= 2 else 0
	var total_earn := base_pay + fresh_bonus + combo_bonus
	_coins += total_earn

	var slot_idx := int(served_order["slot_idx"])
	var cust_pos: Vector3 = WINDOW_SLOTS[clampi(slot_idx, 0, WINDOW_SLOTS.size() - 1)]
	_broadcast_customer_event("served", int(served_order["id"]), cust_pos)
	_broadcast_feedback("serve_coins", pass_pos + Vector3(0.0, 0.3, 0.0), "+$%d" % total_earn, Color("FFE26A"), "serve_bell", "confetti")
	if fresh_bonus > 0:
		_broadcast_feedback("fresh", pass_pos + Vector3(-0.65, 0.7, 0.0), "FRESH!", UIStyle.LIME, "coin", "")
	if _combo >= 2:
		_broadcast_feedback("combo", pass_pos + Vector3(0.65, 0.9, 0.0), "COMBO x%d!" % _combo, Color("FF79C6"), "perfect", "")
	return true


# =============================================================================
# NETWORK SYNC & FEEDBACK RPCs
# =============================================================================

@rpc("any_peer", "reliable")
func _rpc_client_scene_ready() -> void:
	if not Net.is_host():
		return
	var sid := multiplayer.get_remote_sender_id()
	if sid > 0:
		_ready_peers[sid] = true
		_rpc_sync_state.rpc_id(sid, _pack_state())


func _pack_state() -> Dictionary:
	return {
		"active": _shift_active,
		"time": _shift_time,
		"coins": _coins,
		"combo": _combo,
		"best_combo": _best_combo,
		"served": _served_count,
		"missed": _missed_count,
		"stations": _station_states,
		"hands": _chef_hands,
		"orders": _orders,
	}


func _broadcast_full_state() -> void:
	var payload := _pack_state()
	_apply_synced_state(payload)
	if Net.is_coop():
		for pid in multiplayer.get_peers():
			if _ready_peers.has(pid):
				_rpc_sync_state.rpc_id(pid, payload)


@rpc("authority", "reliable")
func _rpc_sync_state(payload: Dictionary) -> void:
	_apply_synced_state(payload)


func _apply_synced_state(payload: Dictionary) -> void:
	_received_initial_sync = true
	_shift_active = bool(payload.get("active", false))
	_shift_time = float(payload.get("time", SHIFT_DURATION_SEC))
	var new_coins := int(payload.get("coins", 0))
	var coins_gained := new_coins > _last_displayed_coins
	_last_displayed_coins = new_coins
	_coins = new_coins
	_combo = int(payload.get("combo", 0))
	_best_combo = int(payload.get("best_combo", 0))
	_served_count = int(payload.get("served", 0))
	_missed_count = int(payload.get("missed", 0))

	var st_dict: Dictionary = payload.get("stations", {})
	_station_states = st_dict.duplicate(true)
	for sid in _stations.keys():
		if _station_states.has(sid):
			(_stations[sid] as KitchenStation).apply_state(_station_states[sid])

	var raw_hands: Dictionary = payload.get("hands", {})
	_chef_hands.clear()
	for k in raw_hands.keys():
		_chef_hands[int(k)] = (raw_hands[k] as Dictionary).duplicate(true)
	for pid in _chefs.keys():
		var item: Dictionary = _chef_hands.get(int(pid), {})
		(_chefs[pid] as ChefActor).set_held_item(item, true)

	_orders = (payload.get("orders", []) as Array).duplicate(true)
	_sync_customer_actors()

	if _hud != null:
		_hud.update_stats(_shift_time, _coins, _combo, coins_gained)


func _broadcast_feedback(kind: String, world_pos: Vector3, popup_text: String, popup_col: Color, sfx_key: String, vfx_kind: String) -> void:
	_apply_feedback_local(kind, world_pos, popup_text, popup_col, sfx_key, vfx_kind)
	if Net.is_coop():
		for pid in multiplayer.get_peers():
			if _ready_peers.has(pid):
				_rpc_feedback.rpc_id(pid, kind, world_pos, popup_text, popup_col, sfx_key, vfx_kind)


@rpc("authority", "reliable")
func _rpc_feedback(kind: String, world_pos: Vector3, popup_text: String, popup_col: Color, sfx_key: String, vfx_kind: String) -> void:
	_apply_feedback_local(kind, world_pos, popup_text, popup_col, sfx_key, vfx_kind)


func _apply_feedback_local(kind: String, world_pos: Vector3, popup_text: String, popup_col: Color, sfx_key: String, vfx_kind: String) -> void:
	if not sfx_key.is_empty() and _audio != null:
		_audio.play_sfx(sfx_key)
	if not vfx_kind.is_empty():
		VFXHelper.spawn_burst(vfx_root, world_pos, vfx_kind)
	if not popup_text.is_empty():
		var sp := _project_to_screen(world_pos)
		if sp.x >= 0.0:
			_hud.spawn_popup(sp, popup_text, popup_col)
	if kind == "serve_coins" and diner_room != null and diner_room.has_method("add_camera_shake"):
		diner_room.add_camera_shake(0.16)
	elif kind == "burnt" and diner_room != null and diner_room.has_method("add_camera_shake"):
		diner_room.add_camera_shake(0.26)


func _broadcast_customer_event(evt: String, order_id: int, world_pos: Vector3) -> void:
	_apply_customer_event_local(evt, order_id, world_pos)
	if Net.is_coop():
		for pid in multiplayer.get_peers():
			if _ready_peers.has(pid):
				_rpc_customer_event.rpc_id(pid, evt, order_id, world_pos)


@rpc("authority", "reliable")
func _rpc_customer_event(evt: String, order_id: int, world_pos: Vector3) -> void:
	_apply_customer_event_local(evt, order_id, world_pos)


func _apply_customer_event_local(evt: String, order_id: int, world_pos: Vector3) -> void:
	if _customers.has(order_id):
		var actor: CustomerActor = _customers[order_id]
		_customers.erase(order_id)
		if is_instance_valid(actor):
			if evt == "served":
				actor.trigger_served_happy()
				VFXHelper.spawn_burst(vfx_root, world_pos + Vector3(0.0, 1.2, 0.0), "confetti")
				if _audio != null:
					_audio.play_sfx("customer_happy")
			else:
				actor.trigger_timeout_leave()
				if _audio != null:
					_audio.play_sfx("customer_unhappy")
				var sp := _project_to_screen(world_pos + Vector3(0.0, 1.8, 0.0))
				if sp.x >= 0.0:
					_hud.spawn_popup(sp, "LEFT!", UIStyle.CHERRY)


@rpc("any_peer", "unreliable_ordered")
func _rpc_chef_pose(pos: Vector3, yaw: float, moving: bool) -> void:
	var sid := multiplayer.get_remote_sender_id()
	if _chefs.has(sid):
		var chef: ChefActor = _chefs[sid]
		if not chef.is_local:
			chef.apply_network_pose(pos, yaw, moving)


@rpc("any_peer", "reliable")
func _rpc_dash_fx(pos: Vector3) -> void:
	VFXHelper.spawn_burst(vfx_root, pos + Vector3(0.0, 0.25, 0.0), "dash")
	if _audio != null:
		_audio.play_sfx("dash", -6.0)


@rpc("authority", "call_local", "reliable")
func _rpc_show_summary(summary: Dictionary) -> void:
	_shift_active = false
	if _audio != null:
		_audio.play_sfx("shift_end")
	_hud.show_shift_summary(summary, Net.is_host())


@rpc("authority", "call_local", "reliable")
func _rpc_rematch_started() -> void:
	_hud.hide_shift_summary()
	_clear_customer_actors()
	_last_displayed_coins = 0
	for pid in _chefs.keys():
		var chef: ChefActor = _chefs[pid]
		var spawn_pos: Vector3 = SPAWN_POSITIONS.get(chef.slot, Vector3(0.0, 0.0, 2.0))
		chef.global_position = spawn_pos
		chef.apply_network_pose(spawn_pos, 0.0, false)


# =============================================================================
# CUSTOMER ACTORS & LOCAL TARGETING / HUD PROJECTION
# =============================================================================

func _sync_customer_actors() -> void:
	var active_ids: Dictionary = {}
	for ord in _orders:
		var oid := int(ord["id"])
		active_ids[oid] = true
		if not _customers.has(oid):
			var slot_idx := clampi(int(ord["slot_idx"]), 0, WINDOW_SLOTS.size() - 1)
			var actor := CustomerActor.new()
			actor.name = "Customer_%d" % oid
			actor.configure(
				oid,
				str(ord["monster_id"]),
				str(ord["dish_id"]),
				PORTAL_POS,
				WINDOW_SLOTS[slot_idx],
				float(ord["max_patience"]),
				false
			)
			customers_root.add_child(actor)
			_customers[oid] = actor
		var cur: CustomerActor = _customers[oid]
		if is_instance_valid(cur):
			cur.patience = float(ord["patience"])
			cur.max_patience = float(ord["max_patience"])


func _clear_customer_actors() -> void:
	for c in customers_root.get_children():
		c.queue_free()
	_customers.clear()


func _find_best_station_id(chef_pos: Vector3, chef_yaw: float) -> String:
	var facing := Vector2(sin(chef_yaw), cos(chef_yaw))
	var best_id := ""
	var best_score := 999.0

	for sid in _stations.keys():
		var st: KitchenStation = _stations[sid]
		var delta := Vector2(st.global_position.x - chef_pos.x, st.global_position.z - chef_pos.z)
		var dist := delta.length()
		if dist > INTERACT_RADIUS:
			continue
		var dot := facing.dot(delta.normalized()) if dist > 0.01 else 1.0
		var score := dist - 0.35 * clampf(dot, -0.2, 1.0)
		if score < best_score:
			best_score = score
			best_id = sid
	return best_id


func _find_nearby_teammate(self_id: int, pos: Vector3, radius: float) -> int:
	for pid in _chefs.keys():
		if int(pid) == self_id:
			continue
		var mate: ChefActor = _chefs[pid]
		if is_instance_valid(mate):
			var d := Vector2(mate.global_position.x - pos.x, mate.global_position.z - pos.z).length()
			if d <= radius:
				return int(pid)
	return -1


func _update_local_targeting(local_chef: ChefActor) -> void:
	var next_sid := _find_best_station_id(local_chef.global_position, local_chef.facing_yaw)
	if next_sid != _targeted_station_id:
		if _stations.has(_targeted_station_id):
			(_stations[_targeted_station_id] as KitchenStation).set_targeted(false)
		_targeted_station_id = next_sid
		if _stations.has(_targeted_station_id):
			(_stations[_targeted_station_id] as KitchenStation).set_targeted(true)

	_targeted_teammate_id = _find_nearby_teammate(local_chef.peer_id, local_chef.global_position, 1.55) if next_sid.is_empty() else -1

	var ctx := _compute_interact_context(local_chef)
	var held_text := Recipes.describe_item(local_chef.held_item)
	_hud.update_interact_context(str(ctx["label"]), ctx["color"], bool(ctx["enabled"]), held_text)


func _compute_interact_context(chef: ChefActor) -> Dictionary:
	var held: Dictionary = chef.held_item
	var held_kind := str(held.get("kind", ""))

	if _targeted_station_id.is_empty():
		if _targeted_teammate_id != -1 and not Recipes.is_empty_item(held):
			var mate_hands: Dictionary = _chef_hands.get(_targeted_teammate_id, {})
			if Recipes.is_empty_item(mate_hands):
				return {"label": "PASS", "color": UIStyle.TEAL, "enabled": true}
		return {"label": "---", "color": Color("6B5E5A"), "enabled": false}

	var st: KitchenStation = _stations[_targeted_station_id]
	var st_state: Dictionary = _station_states.get(_targeted_station_id, {})
	var st_item: Dictionary = st_state.get("item", {})
	var st_kind := str(st_item.get("kind", ""))
	var phase := str(st_state.get("phase", "idle"))

	match st.station_type:
		"crate":
			if Recipes.is_empty_item(held):
				return {"label": "TAKE", "color": UIStyle.AMBER, "enabled": true}
		"plates":
			if Recipes.is_empty_item(held):
				return {"label": "TAKE", "color": UIStyle.TEAL, "enabled": true}
			if Recipes.is_plate_ingredient(held_kind):
				return {"label": "PLATE", "color": UIStyle.TEAL, "enabled": true}
		"trash":
			if not Recipes.is_empty_item(held):
				return {"label": "TRASH", "color": UIStyle.CHERRY, "enabled": true}
		"serve":
			if Recipes.is_dish(held_kind):
				return {"label": "SERVE", "color": Color("3AA76D"), "enabled": true}
		"grill":
			if Recipes.is_empty_item(st_item) and Recipes.is_grillable(held_kind):
				return {"label": "COOK", "color": UIStyle.AMBER, "enabled": true}
			if st_kind == Recipes.ITEM_PATTY_COOKED and held_kind == Recipes.ITEM_PLATE and Recipes.can_add_to_plate(held, st_kind):
				return {"label": "PLATE", "color": UIStyle.TEAL, "enabled": true}
			if not Recipes.is_empty_item(st_item) and Recipes.is_empty_item(held) and phase != "cooking":
				return {"label": "TAKE", "color": UIStyle.AMBER, "enabled": true}
		"stew":
			var parts: Array = st_state.get("stew_parts", [])
			if phase == "idle" and Recipes.is_stew_ingredient(held_kind) and not (held_kind in parts):
				return {"label": "COOK", "color": UIStyle.AMBER, "enabled": true}
			if phase in ["ready", "warning"] and held_kind == Recipes.ITEM_PLATE and (held.get("extras", []) as Array).is_empty():
				return {"label": "PLATE", "color": Color("D95C97"), "enabled": true}
			if phase == "burnt" and Recipes.is_empty_item(held):
				return {"label": "CLEAR", "color": UIStyle.CHERRY, "enabled": true}
		"chop", "counter":
			if st.station_type == "chop" and phase == "chopping":
				return {"label": "CHOP", "color": UIStyle.AMBER, "enabled": true}
			if st_kind == Recipes.ITEM_PLATE and Recipes.can_add_to_plate(st_item, held_kind):
				return {"label": "PLATE", "color": UIStyle.TEAL, "enabled": true}
			if held_kind == Recipes.ITEM_PLATE and not Recipes.is_empty_item(st_item) and Recipes.can_add_to_plate(held, st_kind):
				return {"label": "PLATE", "color": UIStyle.TEAL, "enabled": true}
			if Recipes.is_empty_item(st_item) and not Recipes.is_empty_item(held):
				if st.station_type == "chop" and Recipes.is_choppable(held_kind):
					return {"label": "CHOP", "color": UIStyle.AMBER, "enabled": true}
				return {"label": "DROP", "color": Color("C98A42"), "enabled": true}
			if not Recipes.is_empty_item(st_item) and Recipes.is_empty_item(held):
				return {"label": "TAKE", "color": UIStyle.AMBER, "enabled": true}

	return {"label": "---", "color": Color("6B5E5A"), "enabled": false}


func _update_world_hud_overlays() -> void:
	var rings: Array = []
	for sid in _stations.keys():
		var st: KitchenStation = _stations[sid]
		var st_state: Dictionary = _station_states.get(sid, {})
		var phase := str(st_state.get("phase", "idle"))
		var tag := ""

		if st.station_type == "stew" and phase == "idle":
			var parts: Array = st_state.get("stew_parts", [])
			if parts.size() == 1:
				var need := "TOMATO" if str(parts[0]) == Recipes.ITEM_CARROT_CHOPPED else "CARROT"
				tag = "ADD %s" % need
		elif phase == "ready":
			tag = "PLATE!" if st.station_type == "stew" else "READY!"
		elif phase == "warning":
			tag = "BURN!"
		elif phase == "burnt":
			tag = "BURNT!"

		if phase != "idle" or not tag.is_empty():
			var sp := _project_to_screen(st.get_world_ui_anchor())
			if sp.x >= 0.0:
				rings.append({
					"pos": sp,
					"progress": float(st_state.get("progress", 0.0)),
					"phase": "tag_only" if phase == "idle" else phase,
					"tag": tag,
				})

	var bubbles: Array = []
	for oid in _customers.keys():
		var actor: CustomerActor = _customers[oid]
		if not is_instance_valid(actor):
			continue
		if actor.state == CustomerActor.State.ARRIVING or actor.state == CustomerActor.State.WAITING:
			var sp := _project_to_screen(actor.get_bubble_anchor())
			if sp.x >= 0.0:
				var rec := Recipes.get_recipe(actor.dish_id)
				bubbles.append({
					"pos": sp,
					"dish_short": str(rec.get("short", "ORDER")),
					"accent": rec.get("accent", UIStyle.AMBER),
					"ratio": clampf(actor.patience / maxf(1.0, actor.max_patience), 0.0, 1.0),
				})

	_hud.set_world_markers(rings, bubbles)


func _project_to_screen(world_pos: Vector3) -> Vector2:
	var cam := _get_camera()
	if cam == null or cam.is_position_behind(world_pos):
		return Vector2(-1000.0, -1000.0)
	return cam.unproject_position(world_pos)


# =============================================================================
# LOCAL BUTTON CALLBACKS
# =============================================================================

func _on_local_interact_pressed() -> void:
	if not _shift_active or _hud.is_modal_open():
		return
	var local_chef := _get_local_chef()
	if local_chef == null:
		return
	_rpc_request_interact.rpc_id(1, local_chef.global_position, local_chef.facing_yaw)


func _on_local_dash_pressed() -> void:
	if not _shift_active or _hud.is_modal_open():
		return
	var local_chef := _get_local_chef()
	if local_chef == null:
		return
	var move_dir := _read_world_move_input()
	if local_chef.try_dash(move_dir):
		VFXHelper.spawn_burst(vfx_root, local_chef.global_position + Vector3(0.0, 0.25, 0.0), "dash")
		if _audio != null:
			_audio.play_sfx("dash", -5.0)
		if Net.is_coop():
			for pid in multiplayer.get_peers():
				if _ready_peers.has(pid):
					_rpc_dash_fx.rpc_id(pid, local_chef.global_position)


func _on_mute_toggled() -> void:
	if _audio == null:
		return
	var now_muted := _audio.toggle_muted()
	_hud.update_mute_state(now_muted)
	if not now_muted:
		_audio.play_sfx("ui_click")


func _on_rematch_requested() -> void:
	if not Net.is_host():
		return
	if _audio != null:
		_audio.play_sfx("ui_confirm")
	_rpc_rematch_started.rpc()
	_start_new_shift_host()


func _on_leave_requested() -> void:
	if _audio != null:
		_audio.play_sfx("ui_back")
	Net.leave_to_title()


func _on_net_peer_left(peer_id: int, notice: String) -> void:
	_ready_peers.erase(peer_id)
	if _chefs.has(peer_id):
		var c: ChefActor = _chefs[peer_id]
		_chefs.erase(peer_id)
		if is_instance_valid(c):
			c.queue_free()
	_chef_hands.erase(peer_id)
	if _hud != null:
		_hud.show_toast(notice)
