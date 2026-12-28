extends Node
## Single-path host-authoritative gameplay controller for BETWEEN BITES (Sprint 5A).
## Runs identically in SOLO (OfflineMultiplayerPeer) and 2-player LAN CO-OP (ENet port 7777).
## Implements open landscape bar layout, 2-plate Pass cap, compact Cooking Mama mini-verbs
## (Rhythm Chop + Skillet Hold & Release), expressive throwable pet guides (ChefBBT & J Mini),
## probabilistic Warped Direction test, calm ~100s pacing, overlapping dish pools,
## live next-step beacon, 3-Tier Grading Lite, Reputation Stars, and Papa Guo's 5 event barks.

const SHIFT_DURATION_SEC: float = 240.0
const INTERACT_RADIUS: float = 2.05
const PET_PICKUP_RADIUS: float = 1.95
const PASS_CAP: int = 2

const CHOP_PASSIVE_RATE: float = 0.12
const CHOP_SWEET_GAIN: float = 0.36
const CHOP_OFFBEAT_GAIN: float = 0.18

const SKILLET_PASSIVE_RATE: float = 0.15
const SKILLET_HOLD_RATE: float = 0.34
const SKILLET_GRACE_SEC: float = 4.5
const SKILLET_WARN_SEC: float = 4.2
const SKILLET_FIRE_SEC: float = 4.5

const STEW_COOK_SEC: float = 4.4
const STEW_GRACE_SEC: float = 4.5
const STEW_WARN_SEC: float = 4.5
const STEW_FIRE_SEC: float = 4.5

const PET_RESPAWN_SEC: float = 5.0
const LID_SLAM_PAUSE_SEC: float = 5.0
const CURSE_DURATION_SEC: float = 10.0
const CURSE_IMMUNITY_SEC: float = 3.0
const WARP_FLIP_CHANCE: float = 0.40
const STAR_LOSS_COOLDOWN_SEC: float = 20.0

# Bottom-edge open customer slots facing UP into the waist-high preparing & plating bar
const CUSTOMER_ENTRY_LEFT: Vector3 = Vector3(-8.8, 0.0, 4.95)
const CUSTOMER_ENTRY_RIGHT: Vector3 = Vector3(8.8, 0.0, 4.95)
const CUSTOMER_SLOTS: Array = [
	Vector3(-2.8, 0.0, 3.85),
	Vector3(0.0, 0.0, 3.85),
	Vector3(2.8, 0.0, 3.85),
]
const SPAWN_POSITIONS: Dictionary = {
	1: Vector3(-1.3, 0.0, -0.25),
	2: Vector3(1.3, 0.0, -0.25),
}

@onready var diner_room: Node3D = $DinerRoom
@onready var stations_root: Node3D = $Stations
@onready var pets_root: Node3D = $Pets
@onready var chefs_root: Node3D = $Chefs
@onready var customers_root: Node3D = $Customers
@onready var vfx_root: Node3D = $VFX
@onready var collisions_root: Node3D = $Collisions

var _audio: AudioManager
var _hud: GameHUD
var _stations: Dictionary = {}   # station_id -> KitchenStation
var _pets: Dictionary = {}       # pet_id -> GuidePet
var _chefs: Dictionary = {}      # peer_id -> ChefActor
var _customers: Dictionary = {}  # order_id -> CustomerActor

# Host-authoritative state (replicated to all peers)
var _shift_active: bool = false
var _shift_time: float = SHIFT_DURATION_SEC
var _coins: int = 0
var _rep_stars: int = 5
var _combo: int = 0
var _best_combo: int = 0
var _served_count: int = 0
var _missed_count: int = 0
var _station_states: Dictionary = {}  # station_id -> Dictionary
var _chef_hands: Dictionary = {}      # peer_id -> Dictionary
var _chef_status: Dictionary = {}     # peer_id -> {curse_timer, immunity, pulse_timer, flipped}
var _pet_states: Dictionary = {}      # pet_id -> {state, mood, holder, pos, respawn_timer}
var _orders: Array = []               # Array[Dictionary]

# Host-only bookkeeping
var _next_order_id: int = 1
var _spawn_timer: float = 1.2
var _order_cycle_idx: int = 0
var _star_loss_cd: float = 0.0
var _ready_peers: Dictionary = {}
var _sync_accum: float = 0.0
var _warn_beep_accum: float = 0.0
var _skillet_holders: Dictionary = {} # station_id -> peer_id actively holding sear

# Local input, targeting & mini-verb bookkeeping
var _pose_send_accum: float = 0.0
var _targeted_station_id: String = ""
var _targeted_pet_id: String = ""
var _targeted_teammate_id: int = -1
var _focused_order_id: int = -1
var _active_beacon_sid: String = ""
var _holding_skillet_sid: String = ""
var _last_raw_move_sign: Vector2 = Vector2.ZERO
var _ticket_refresh_accum: float = 0.0
var _last_displayed_coins: int = 0
var _received_initial_sync: bool = false


func _exit_tree() -> void:
	if Net.peer_left.is_connected(_on_net_peer_left):
		Net.peer_left.disconnect(_on_net_peer_left)


func _ready() -> void:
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
	_hud.interact_released.connect(_on_local_interact_released)
	_hud.throw_pressed.connect(_on_local_throw_pressed)
	_hud.dash_pressed.connect(_on_local_dash_pressed)
	_hud.test_curse_pressed.connect(_on_local_test_curse_pressed)
	_hud.ticket_focused.connect(_on_local_ticket_focused)
	_hud.mute_toggled.connect(_on_mute_toggled)
	_hud.rematch_requested.connect(_on_rematch_requested)
	_hud.leave_requested.connect(_on_leave_requested)
	_hud.update_mute_state(_audio.is_muted())

	if _hud.mini_verb != null:
		_hud.mini_verb.chop_tapped.connect(_on_mini_verb_chop_tapped)
		_hud.mini_verb.sear_hold_changed.connect(_on_mini_verb_sear_hold_changed)
		_hud.mini_verb.sear_released.connect(_on_mini_verb_sear_released)

	Net.peer_left.connect(_on_net_peer_left)

	_build_kitchen_collisions()
	_build_stations()
	_build_pets()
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
	elif event.is_action_released("interact"):
		get_viewport().set_input_as_handled()
		_on_local_interact_released()
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_Q):
			var local_chef := _get_local_chef()
			if local_chef != null and Recipes.is_pet_item(str(local_chef.held_item.get("kind", ""))):
				get_viewport().set_input_as_handled()
				_on_local_throw_pressed()
				return
			elif ke.physical_keycode == KEY_Q:
				get_viewport().set_input_as_handled()
				_on_local_dash_pressed()
				return
	if event.is_action_pressed("throw_dash"):
		get_viewport().set_input_as_handled()
		var local_chef := _get_local_chef()
		if event is InputEventMouseButton and local_chef != null and Recipes.is_pet_item(str(local_chef.held_item.get("kind", ""))):
			_on_local_throw_pressed()
		else:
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
		_update_local_mini_verb(local_chef)
		_update_local_curse_visuals()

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

	_update_carried_pet_transforms()
	_update_next_step_beacon()
	_update_world_hud_overlays()

	_ticket_refresh_accum += delta
	if _ticket_refresh_accum >= 0.12:
		_ticket_refresh_accum = 0.0
		_ensure_valid_focused_order()
		_hud.update_order_tickets(_orders, _focused_order_id)
		_hud.update_stats(_shift_time, _coins, _combo, _rep_stars, false)


func _build_kitchen_collisions() -> void:
	# Wide unobstructed chef floor aisle (x in [-5.8, +5.8], z in [-3.8, +1.1]) — ZERO snagging!
	# Top/Back edge Handoff Triangle boundary
	_add_collider("Back_Handoff_Edge", Vector3(0.0, 0.7, -5.20), Vector3(15.6, 1.4, 1.50))
	# Left Flank (Sink + Temp 5A Ingredient Crates)
	_add_collider("Left_Flank_Crates", Vector3(-7.35, 0.7, -0.85), Vector3(1.50, 1.4, 8.80))
	# Right Flank (Trash + Skillets + Stew Pot)
	_add_collider("Right_Flank_Stoves", Vector3(7.15, 0.7, -0.75), Vector3(1.50, 1.4, 8.60))
	# Wide waist-high horizontal Preparing & Plating Bar (open kitchen facing bottom customers!)
	_add_collider("Horizontal_Bar", Vector3(0.0, 0.7, 2.15), Vector3(12.30, 1.4, 1.25))
	# Soft outer side guards between bar ends & flanks so chefs never walk off into the customer edge
	_add_collider("Corner_Guard_SW", Vector3(-6.75, 0.7, 2.45), Vector3(1.6, 1.4, 1.2))
	_add_collider("Corner_Guard_SE", Vector3(6.75, 0.7, 2.45), Vector3(1.6, 1.4, 1.2))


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
		# TOP / BACK EDGE — THE HANDOFF TRIANGLE
		["mini_fridge", "fridge", "FRIDGE", Vector3(-4.0, 0.0, -5.0), "", 1.25],
		["drop_hatch", "hatch", "HATCH", Vector3(-1.4, 0.0, -5.0), "", 0.65],
		["freight_portal", "portal", "PORTAL", Vector3(1.5, 0.0, -5.1), "", 0.45],
		["portal_dial", "dial", "DIAL", Vector3(4.3, 0.0, -5.0), "", 1.00],
		# LEFT FLANK — PREP + TEMP 5A INGREDIENT CRATES
		["prep_sink", "counter", "PREP", Vector3(-6.55, 0.0, -4.45), "", 1.03],
		["crate_patties", "crate", "PATTY", Vector3(-7.15, 0.0, -3.05), Recipes.ITEM_PATTY_RAW, 0.65],
		["crate_buns", "crate", "BUNS", Vector3(-7.25, 0.0, -1.80), Recipes.ITEM_BUN, 0.65],
		["crate_tomatoes", "crate", "TOMATO", Vector3(-7.25, 0.0, -0.55), Recipes.ITEM_TOMATO_RAW, 0.65],
		["crate_lettuce", "crate", "LETTUCE", Vector3(-7.25, 0.0, 0.70), Recipes.ITEM_LETTUCE_RAW, 0.65],
		["crate_carrots", "crate", "CARROT", Vector3(-7.05, 0.0, 1.90), Recipes.ITEM_CARROT_RAW, 0.65],
		# CENTER HORIZONTAL BAR — PREPARING & PLATING + 2-PLATE PASS CAP
		["chop_1", "chop", "CHOP", Vector3(-5.0, 0.0, 2.1), "", 1.06],
		["chop_2", "chop", "CHOP", Vector3(-3.0, 0.0, 2.1), "", 1.06],
		["prep_plate_1", "counter", "PLATING", Vector3(-1.0, 0.0, 2.1), "", 1.03],
		["pass_slot_1", "serve", "SERVE", Vector3(1.0, 0.0, 2.1), "", 1.03],
		["pass_slot_2", "serve", "SERVE", Vector3(3.0, 0.0, 2.1), "", 1.03],
		["plate_stack", "plates", "PLATES", Vector3(5.0, 0.0, 2.1), "", 1.03],
		# RIGHT FLANK — SKILLETS, STEW POT, TRASH
		["trash_bin", "trash", "TRASH", Vector3(6.75, 0.0, -4.45), "", 0.68],
		["stove_grill", "grill", "GRILL", Vector3(7.0, 0.0, -2.5), "", 1.03],
		["stove_grill_2", "grill", "GRILL", Vector3(7.0, 0.0, -0.5), "", 1.03],
		["stove_stew", "stew", "STEW", Vector3(7.0, 0.0, 1.5), "", 1.03],
	]

	for d in defs:
		var st := KitchenStation.new()
		st.name = str(d[0])
		st.configure(str(d[0]), str(d[1]), str(d[2]), d[3], str(d[4]), float(d[5]))
		stations_root.add_child(st)
		_stations[st.station_id] = st
		_station_states[st.station_id] = _make_default_station_state(st.station_type)


func _build_pets() -> void:
	for c in pets_root.get_children():
		c.queue_free()
	_pets.clear()
	_pet_states.clear()

	var pet_defs := [
		[GuidePet.PET_CHEFBBT, GuidePet.CHEFBBT_PEDESTAL],
		[GuidePet.PET_J_MINI, GuidePet.J_MINI_PEDESTAL],
	]
	for pd in pet_defs:
		var pid: String = str(pd[0])
		var ppos: Vector3 = pd[1]
		var pet := GuidePet.new()
		pet.name = "Pet_%s" % pid
		pet.configure(pid, ppos, false)
		pets_root.add_child(pet)
		_pets[pid] = pet
		_pet_states[pid] = _make_default_pet_state(ppos)


func _make_default_station_state(st_type: String) -> Dictionary:
	return {
		"type": st_type,
		"item": {},
		"phase": "idle",       # idle, chopping, cooking, ready, warning, burning, burnt
		"progress": 0.0,
		"timer": 0.0,
		"burn_paused": 0.0,
		"stew_parts": [],
	}


func _make_default_pet_state(pedestal_pos: Vector3) -> Dictionary:
	return {
		"state": "pedestal",
		"mood": "ready",
		"holder": -1,
		"pos": pedestal_pos + Vector3(0.0, 0.34, 0.0),
		"respawn_timer": 0.0,
	}


func _make_default_chef_status() -> Dictionary:
	return {
		"curse_timer": 0.0,
		"immunity": 0.0,
		"pulse_timer": 0.0,
		"flipped": false,
	}


func _spawn_chefs() -> void:
	for c in chefs_root.get_children():
		c.queue_free()
	_chefs.clear()
	_chef_hands.clear()
	_chef_status.clear()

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
		var spawn_pos: Vector3 = SPAWN_POSITIONS.get(slot, Vector3(0.0, 0.0, 0.0))
		chef.position = spawn_pos
		chefs_root.add_child(chef)
		chef.apply_network_pose(spawn_pos, 0.0, false)
		_chefs[p_int] = chef
		_chef_hands[p_int] = {}
		_chef_status[p_int] = _make_default_chef_status()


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
		_last_raw_move_sign = Vector2.ZERO
		return Vector3.ZERO

	# Probabilistic Warped Direction check (GDD Section 9):
	# Re-rolls 40% flip on sharp direction shift while cursed + applies live flip!
	var local_id := Net.get_local_peer_id()
	var st: Dictionary = _chef_status.get(local_id, {})
	if float(st.get("curse_timer", 0.0)) > 0.0:
		var cur_sign := Vector2(signf(raw.x), signf(raw.y))
		if _last_raw_move_sign != Vector2.ZERO and cur_sign.dot(_last_raw_move_sign) < -0.2:
			_rpc_curse_direction_shift.rpc_id(1)
		_last_raw_move_sign = cur_sign
		if bool(st.get("flipped", false)):
			raw = -raw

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
	_rep_stars = 5
	_combo = 0
	_best_combo = 0
	_served_count = 0
	_missed_count = 0
	_next_order_id = 1
	_order_cycle_idx = 0
	_spawn_timer = 1.2
	_star_loss_cd = 0.0
	_orders.clear()
	_skillet_holders.clear()

	for sid in _stations.keys():
		var st: KitchenStation = _stations[sid]
		_station_states[sid] = _make_default_station_state(st.station_type)

	for pid in _pets.keys():
		var pet: GuidePet = _pets[pid]
		_pet_states[pid] = _make_default_pet_state(pet.pedestal_pos)

	for pid in _chefs.keys():
		var p_int := int(pid)
		_chef_hands[p_int] = {}
		_chef_status[p_int] = _make_default_chef_status()
		var chef: ChefActor = _chefs[pid]
		var spawn_pos: Vector3 = SPAWN_POSITIONS.get(chef.slot, Vector3(0.0, 0.0, 0.0))
		chef.global_position = spawn_pos
		chef.apply_network_pose(spawn_pos, 0.0, false)

	_clear_customer_actors()
	_broadcast_full_state()
	_broadcast_feedback("shift_start", Vector3(0.0, 1.5, 0.5), "BAR OPEN!", Color("FFE26A"), "shift_start", "")


func _host_simulate_tick(delta: float) -> void:
	_shift_time = maxf(0.0, _shift_time - delta)
	if _star_loss_cd > 0.0:
		_star_loss_cd = maxf(0.0, _star_loss_cd - delta)

	if _shift_time <= 0.0:
		_finish_shift_host(false)
		return

	var state_dirty := false
	var any_warning := false

	# 1. Advance station timers (chop, skillet hold/sear, stew, ChefBBT burn pause)
	for sid in _station_states.keys():
		var st_state: Dictionary = _station_states[sid]
		var st_node: KitchenStation = _stations[sid]
		var st_type: String = str(st_state["type"])
		var phase: String = str(st_state["phase"])

		if float(st_state.get("burn_paused", 0.0)) > 0.0:
			st_state["burn_paused"] = maxf(0.0, float(st_state["burn_paused"]) - delta)

		var is_paused := float(st_state.get("burn_paused", 0.0)) > 0.01

		if st_type == "chop" and phase == "chopping":
			if _is_any_chef_near(st_node.global_position, 2.35):
				st_state["progress"] = clampf(float(st_state["progress"]) + CHOP_PASSIVE_RATE * delta, 0.0, 1.0)
				if float(st_state["progress"]) >= 1.0:
					_complete_chop_host(sid)
					state_dirty = true

		elif st_type == "grill" and phase in ["cooking", "ready", "warning", "burning"]:
			if phase == "cooking":
				var rate := SKILLET_HOLD_RATE if _skillet_holders.has(sid) else SKILLET_PASSIVE_RATE
				if is_paused:
					rate *= 0.2
				st_state["progress"] = clampf(float(st_state["progress"]) + rate * delta, 0.0, 1.0)
				if float(st_state["progress"]) >= 1.0:
					st_state["item"] = Recipes.make_item_dict(Recipes.ITEM_PATTY_COOKED, [], "clean", false)
					st_state["phase"] = "ready"
					st_state["progress"] = 1.0
					st_state["timer"] = 0.0
					_skillet_holders.erase(sid)
					state_dirty = true
					_broadcast_feedback("cook_ready", st_node.global_position + Vector3(0.0, 1.35, 0.0), "READY!", UIStyle.LIME, "cook_ready", "sizzle")
			elif not is_paused:
				st_state["timer"] = float(st_state["timer"]) + delta
				var t := float(st_state["timer"])
				if phase == "ready":
					if t >= SKILLET_GRACE_SEC:
						st_state["phase"] = "warning"
						st_state["timer"] = 0.0
						st_state["progress"] = 0.0
						state_dirty = true
				elif phase == "warning":
					any_warning = true
					st_state["progress"] = clampf(t / SKILLET_WARN_SEC, 0.0, 1.0)
					if t >= SKILLET_WARN_SEC:
						st_state["phase"] = "burning"
						st_state["timer"] = 0.0
						st_state["progress"] = 0.0
						state_dirty = true
						_broadcast_feedback("fire", st_node.global_position + Vector3(0.0, 1.4, 0.0), "FIRE! THROW PET!", UIStyle.CHERRY, "burn_warn", "smoke")
				elif phase == "burning":
					any_warning = true
					st_state["progress"] = clampf(t / SKILLET_FIRE_SEC, 0.0, 1.0)
					if t >= SKILLET_FIRE_SEC:
						st_state["item"] = Recipes.make_item_dict(Recipes.ITEM_BURNT)
						st_state["phase"] = "burnt"
						st_state["progress"] = 1.0
						st_state["timer"] = 0.0
						state_dirty = true
						_broadcast_feedback("burnt", st_node.global_position + Vector3(0.0, 1.4, 0.0), "BURNT!", UIStyle.CHERRY, "burnt", "smoke")
						_broadcast_papa_guo_bark("burnt")

		elif st_type == "stew" and phase in ["cooking", "ready", "warning", "burning"]:
			if phase == "cooking":
				st_state["timer"] = float(st_state["timer"]) + delta
				var t := float(st_state["timer"])
				st_state["progress"] = clampf(t / STEW_COOK_SEC, 0.0, 1.0)
				if t >= STEW_COOK_SEC:
					st_state["phase"] = "ready"
					st_state["progress"] = 1.0
					st_state["timer"] = 0.0
					state_dirty = true
					_broadcast_feedback("cook_ready", st_node.global_position + Vector3(0.0, 1.4, 0.0), "STEW READY!", UIStyle.LIME, "cook_ready", "sizzle")
			elif not is_paused:
				st_state["timer"] = float(st_state["timer"]) + delta
				var t := float(st_state["timer"])
				if phase == "ready":
					if t >= STEW_GRACE_SEC:
						st_state["phase"] = "warning"
						st_state["timer"] = 0.0
						st_state["progress"] = 0.0
						state_dirty = true
				elif phase == "warning":
					any_warning = true
					st_state["progress"] = clampf(t / STEW_WARN_SEC, 0.0, 1.0)
					if t >= STEW_WARN_SEC:
						st_state["phase"] = "burning"
						st_state["timer"] = 0.0
						st_state["progress"] = 0.0
						state_dirty = true
						_broadcast_feedback("fire", st_node.global_position + Vector3(0.0, 1.4, 0.0), "POT FIRE!", UIStyle.CHERRY, "burn_warn", "smoke")
				elif phase == "burning":
					any_warning = true
					st_state["progress"] = clampf(t / STEW_FIRE_SEC, 0.0, 1.0)
					if t >= STEW_FIRE_SEC:
						st_state["phase"] = "burnt"
						st_state["progress"] = 1.0
						st_state["timer"] = 0.0
						state_dirty = true
						_broadcast_feedback("burnt", st_node.global_position + Vector3(0.0, 1.4, 0.0), "BURNT!", UIStyle.CHERRY, "burnt", "smoke")
						_broadcast_papa_guo_bark("burnt")

	if any_warning:
		_warn_beep_accum += delta
		if _warn_beep_accum >= 1.25:
			_warn_beep_accum = 0.0
			_broadcast_feedback("warn_beep", Vector3.ZERO, "", Color.WHITE, "burn_warn", "")
	else:
		_warn_beep_accum = 0.8

	# 2. Advance Pet Guide 5s auto-respawn timers
	for pid in _pet_states.keys():
		var ps: Dictionary = _pet_states[pid]
		if str(ps["state"]) in ["resting", "sooty", "singed"]:
			ps["respawn_timer"] = maxf(0.0, float(ps["respawn_timer"]) - delta)
			if float(ps["respawn_timer"]) <= 0.0:
				var pet_node: GuidePet = _pets[pid]
				_pet_states[pid] = _make_default_pet_state(pet_node.pedestal_pos)
				state_dirty = true
				_broadcast_feedback("pet_return", pet_node.pedestal_pos + Vector3(0.0, 1.0, 0.0), "%s READY!" % pet_node.display_name, Color("7AF9FF"), "pickup", "stamp")

	# 3. Advance Chef Warped Direction curse & immunity timers (auto-expires in 10s!)
	for peer_id in _chef_status.keys():
		var cs: Dictionary = _chef_status[peer_id]
		if float(cs["immunity"]) > 0.0:
			cs["immunity"] = maxf(0.0, float(cs["immunity"]) - delta)
		if float(cs["curse_timer"]) > 0.0:
			cs["curse_timer"] = maxf(0.0, float(cs["curse_timer"]) - delta)
			if float(cs["curse_timer"]) <= 0.0:
				cs["flipped"] = false
				cs["pulse_timer"] = 0.0
				state_dirty = true
				if _chefs.has(peer_id):
					var cpos: Vector3 = (_chefs[peer_id] as ChefActor).global_position
					_broadcast_feedback("curse_end", cpos + Vector3(0.0, 1.7, 0.0), "CURSE FADED", Color("7AF9FF"), "pickup", "")
			else:
				cs["pulse_timer"] = float(cs["pulse_timer"]) - delta
				if float(cs["pulse_timer"]) <= 0.0:
					cs["pulse_timer"] = randf_range(2.0, 3.0)
					var next_flip := randf() < WARP_FLIP_CHANCE
					if next_flip != bool(cs["flipped"]):
						cs["flipped"] = next_flip
						state_dirty = true
						if next_flip and _chefs.has(peer_id):
							var cpos: Vector3 = (_chefs[peer_id] as ChefActor).global_position
							_broadcast_feedback("warp_flip", cpos + Vector3(0.0, 1.8, 0.0), "WARPED!", Color("FF5CE1"), "curse_glitch", "")

	# 4. Calm pacing ticket spawns: start with 1 ticket, next ~25s later (or ~4s after serving), max 3!
	_spawn_timer -= delta
	if _orders.is_empty() and _spawn_timer > 4.0:
		_spawn_timer = 4.0
	if _spawn_timer <= 0.0 and _orders.size() < 3:
		_spawn_order_host()
		_spawn_timer = 25.0
		state_dirty = true

	# 5. Countdown customer patience
	for i in range(_orders.size() - 1, -1, -1):
		var ord: Dictionary = _orders[i]
		ord["patience"] = maxf(0.0, float(ord["patience"]) - delta)
		if float(ord["patience"]) <= 0.0:
			var expired_id := int(ord["id"])
			var slot_idx := int(ord["slot_idx"])
			_orders.remove_at(i)
			_missed_count += 1
			_combo = 0
			_apply_star_loss_host()
			state_dirty = true
			var wpos: Vector3 = CUSTOMER_SLOTS[clampi(slot_idx, 0, CUSTOMER_SLOTS.size() - 1)]
			_broadcast_customer_event("timeout", expired_id, wpos)
			_broadcast_papa_guo_bark("walkout")
			if _rep_stars <= 0:
				_finish_shift_host(true)
				return

	# 6. Sync state (~10 Hz periodic + immediate when dirty)
	_sync_accum += delta
	if state_dirty or _sync_accum >= 0.10:
		_sync_accum = 0.0
		_broadcast_full_state()


func _apply_star_loss_host() -> void:
	# GDD Section 2: cap max 1 Star lost per 20s to prevent unfair walk-out cascades
	if _star_loss_cd > 0.0:
		return
	_rep_stars = maxi(0, _rep_stars - 1)
	_star_loss_cd = STAR_LOSS_COOLDOWN_SEC


func _spawn_order_host() -> void:
	var used_slots: Array = []
	for o in _orders:
		used_slots.append(int(o["slot_idx"]))

	var slot_idx := 1
	for candidate in [1, 0, 2]:
		if not (candidate in used_slots):
			slot_idx = candidate
			break

	var picked := Recipes.pick_overlapping_order(_order_cycle_idx)
	_order_cycle_idx += 1
	var dish_id: String = str(picked["dish_id"])
	var monster_id: String = str(picked["monster_id"])

	var recipe := Recipes.get_recipe(dish_id)
	var pat := float(recipe.get("patience", 100.0))
	var order := {
		"id": _next_order_id,
		"dish_id": dish_id,
		"monster_id": monster_id,
		"slot_idx": slot_idx,
		"patience": pat,
		"max_patience": pat,
		"stamped": false,
	}
	_next_order_id += 1
	_orders.append(order)
	var arrive_pos: Vector3 = CUSTOMER_SLOTS[slot_idx]
	_broadcast_feedback("arrive", arrive_pos + Vector3(0.0, 0.9, 0.0), "", Color.WHITE, "customer_arrive", "")


func _finish_shift_host(grounded: bool) -> void:
	_shift_active = false
	var summary := {
		"coins": _coins,
		"served": _served_count,
		"missed": _missed_count,
		"best_combo": _best_combo,
		"stars": _rep_stars,
		"grounded": grounded,
	}
	_broadcast_full_state()
	_rpc_show_summary.rpc(summary)


func _complete_chop_host(sid: String) -> void:
	var st_state: Dictionary = _station_states[sid]
	var st_node: KitchenStation = _stations[sid]
	var raw_kind := str(st_state["item"].get("kind", ""))
	var result_kind := Recipes.get_chopped_result(raw_kind)
	st_state["item"] = Recipes.make_item_dict(result_kind, [], "clean", false)
	st_state["phase"] = "idle"
	st_state["progress"] = 0.0
	st_state["timer"] = 0.0
	_broadcast_feedback("chop_done", st_node.global_position + Vector3(0.0, 1.25, 0.0), "CHOPPED!", UIStyle.LIME, "pickup", "chop")


func _is_any_chef_near(world_pos: Vector3, radius: float) -> bool:
	for pid in _chefs.keys():
		var chef: ChefActor = _chefs[pid]
		if is_instance_valid(chef):
			var d := Vector2(chef.global_position.x - world_pos.x, chef.global_position.z - world_pos.z).length()
			if d <= radius:
				return true
	return false


# =============================================================================
# INTERACTION, MINI-VERBS, PET THROWS & WARPED CURSE RPCs (HOST AUTHORITATIVE)
# =============================================================================

@rpc("any_peer", "call_local", "reliable")
func _rpc_request_interact(chef_pos: Vector3, chef_yaw: float, focused_oid: int = -1) -> void:
	if not Net.is_host() or not _shift_active:
		return
	var sender_id := _get_sender_id()
	if not _chef_hands.has(sender_id):
		return

	_update_remote_chef_snapshot(sender_id, chef_pos, chef_yaw)
	var held: Dictionary = _chef_hands[sender_id]
	var held_kind := str(held.get("kind", ""))

	# 1. If holding J Mini and self is cursed -> instant self-bonk cure for solo & co-op!
	if held_kind == Recipes.ITEM_PET_J_MINI:
		var my_status: Dictionary = _chef_status.get(sender_id, {})
		if float(my_status.get("curse_timer", 0.0)) > 0.0:
			_cure_chef_curse_host(sender_id, chef_pos)
			_broadcast_full_state()
			return
		var cursed_mate := _find_cursed_teammate(sender_id, chef_pos, 2.2)
		if cursed_mate != -1:
			_cure_chef_curse_host(cursed_mate, (_chefs[cursed_mate] as ChefActor).global_position)
			_broadcast_full_state()
			return

	# 2. Pick up an unheld pet guide when hands are empty!
	if Recipes.is_empty_item(held):
		var best_pet := _find_best_pet_id(chef_pos, chef_yaw)
		if not best_pet.is_empty():
			var ps: Dictionary = _pet_states[best_pet]
			ps["state"] = "carried"
			ps["mood"] = "carried"
			ps["holder"] = sender_id
			ps["respawn_timer"] = 0.0
			_chef_hands[sender_id] = Recipes.make_pet_item_dict(best_pet)
			var pet_node: GuidePet = _pets[best_pet]
			_broadcast_feedback("pet_pickup", pet_node.get_creature_world_pos() + Vector3(0.0, 0.8, 0.0), pet_node.display_name.to_upper(), Color("7AF9FF"), "pickup", "pickup")
			_broadcast_full_state()
			return

	# 3. Station interaction
	var best_sid := _find_best_station_id(chef_pos, chef_yaw)
	if not best_sid.is_empty():
		var changed := _resolve_station_interact_host(sender_id, best_sid, focused_oid)
		if changed:
			_broadcast_full_state()
		return

	# 4. Direct Chef-to-Chef hand-off in Co-op when no station is in range
	if not Recipes.is_empty_item(held) and not Recipes.is_pet_item(held_kind):
		var mate_id := _find_nearby_teammate(sender_id, chef_pos, 1.6)
		if mate_id != -1 and Recipes.is_empty_item(_chef_hands.get(mate_id, {})):
			_chef_hands[mate_id] = held.duplicate(true)
			_chef_hands[sender_id] = {}
			_broadcast_full_state()
			_broadcast_feedback("pass", chef_pos + Vector3(0.0, 1.4, 0.0), "PASS!", UIStyle.TEAL, "pickup", "pickup")


@rpc("any_peer", "call_local", "reliable")
func _rpc_chop_beat(sid: String, is_sweet: bool) -> void:
	if not Net.is_host() or not _shift_active:
		return
	if not _station_states.has(sid):
		return
	var st_state: Dictionary = _station_states[sid]
	if str(st_state["type"]) != "chop" or str(st_state["phase"]) != "chopping":
		return
	var st_node: KitchenStation = _stations[sid]
	var gain := CHOP_SWEET_GAIN if is_sweet else CHOP_OFFBEAT_GAIN
	st_state["progress"] = clampf(float(st_state["progress"]) + gain, 0.0, 1.0)
	var pos := st_node.global_position + Vector3(0.0, 1.25, 0.0)
	if float(st_state["progress"]) >= 1.0:
		_complete_chop_host(sid)
	else:
		_broadcast_feedback(
			"chop_sweet" if is_sweet else "chop_hit",
			pos,
			"CRISP!" if is_sweet else "",
			UIStyle.LIME,
			"chop_crisp" if is_sweet else "chop",
			"chop"
		)
	_broadcast_full_state()


@rpc("any_peer", "call_local", "reliable")
func _rpc_set_skillet_hold(sid: String, holding: bool) -> void:
	if not Net.is_host() or not _shift_active:
		return
	var sender_id := _get_sender_id()
	if holding:
		if _station_states.has(sid) and str(_station_states[sid]["phase"]) == "cooking":
			_skillet_holders[sid] = sender_id
	else:
		if _skillet_holders.get(sid, -1) == sender_id:
			_skillet_holders.erase(sid)


@rpc("any_peer", "call_local", "reliable")
func _rpc_release_skillet(sid: String) -> void:
	if not Net.is_host() or not _shift_active:
		return
	var sender_id := _get_sender_id()
	if _skillet_holders.get(sid, -1) == sender_id:
		_skillet_holders.erase(sid)
	if not _station_states.has(sid):
		return
	var st_state: Dictionary = _station_states[sid]
	if str(st_state["type"]) != "grill" or str(st_state["phase"]) != "cooking":
		return
	var heat := float(st_state.get("progress", 0.0))
	var st_node: KitchenStation = _stations[sid]
	var pos := st_node.global_position + Vector3(0.0, 1.35, 0.0)

	if heat >= MiniVerbOverlay.SEAR_SWEET_MIN and heat <= MiniVerbOverlay.SEAR_SWEET_MAX:
		st_state["item"] = Recipes.make_item_dict(Recipes.ITEM_PATTY_COOKED, [], "clean", true)
		st_state["phase"] = "ready"
		st_state["progress"] = 1.0
		st_state["timer"] = 0.0
		_broadcast_feedback("maillard", pos, "MAILLARD! ★", Color("FFE26A"), "cook_ready", "sizzle")
		_broadcast_full_state()
	elif heat >= MiniVerbOverlay.SEAR_PASSABLE_MIN and heat < MiniVerbOverlay.SEAR_SWEET_MIN:
		st_state["item"] = Recipes.make_item_dict(Recipes.ITEM_PATTY_COOKED, [], "passable", false)
		st_state["phase"] = "ready"
		st_state["progress"] = 1.0
		st_state["timer"] = 0.0
		_broadcast_feedback("undercooked", pos, "UNDERCOOKED", UIStyle.AMBER, "drop", "sizzle")
		_broadcast_full_state()


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_throw(chef_pos: Vector3, chef_yaw: float) -> void:
	if not Net.is_host() or not _shift_active:
		return
	var sender_id := _get_sender_id()
	var held: Dictionary = _chef_hands.get(sender_id, {})
	var held_kind := str(held.get("kind", ""))
	if not Recipes.is_pet_item(held_kind):
		return

	var pet_id := Recipes.get_pet_id_from_item(held_kind)
	if not _pet_states.has(pet_id):
		return

	_chef_hands[sender_id] = {}
	var start_pos := chef_pos + Vector3(sin(chef_yaw), 0.0, cos(chef_yaw)) * 0.5 + Vector3(0.0, 1.05, 0.0)
	var fwd := Vector3(sin(chef_yaw), 0.0, cos(chef_yaw)).normalized()

	var target_pos := chef_pos + fwd * 4.4
	target_pos.x = clampf(target_pos.x, -5.6, 5.6)
	target_pos.z = clampf(target_pos.z, -3.7, 1.0)
	target_pos.y = 0.28

	var target_kind := "floor"
	var target_sid := ""
	var target_peer := -1

	if pet_id == GuidePet.PET_CHEFBBT:
		# Soft auto-aim toward burning / warning / cooking skillet!
		var best_skillet := _find_throw_stove_target(chef_pos, fwd, true)
		if not best_skillet.is_empty():
			target_kind = "lid_slam"
			target_sid = best_skillet
			var st: KitchenStation = _stations[best_skillet]
			target_pos = st.global_position + Vector3(-0.35, st.item_height + 0.18, 0.0)
	elif pet_id == GuidePet.PET_J_MINI:
		# Soft auto-aim toward burning fire first, else cursed teammate, else self-bonk if cursed!
		var fire_stove := _find_throw_stove_target(chef_pos, fwd, false)
		if not fire_stove.is_empty():
			target_kind = "extinguish"
			target_sid = fire_stove
			var st: KitchenStation = _stations[fire_stove]
			target_pos = st.global_position + Vector3(-0.35, st.item_height + 0.24, 0.0)
		else:
			var cursed_mate := _find_cursed_teammate(sender_id, chef_pos, 7.5)
			if cursed_mate != -1:
				target_kind = "cure_chef"
				target_peer = cursed_mate
				target_pos = (_chefs[cursed_mate] as ChefActor).global_position + Vector3(0.0, 0.9, 0.0)
			elif float(_chef_status.get(sender_id, {}).get("curse_timer", 0.0)) > 0.0:
				target_kind = "cure_chef"
				target_peer = sender_id
				target_pos = chef_pos + Vector3(0.0, 1.1, 0.0)

	# Broadcast tweened arc visual to all peers immediately
	var ps: Dictionary = _pet_states[pet_id]
	ps["state"] = "flying"
	ps["mood"] = "flying"
	ps["holder"] = -1
	ps["pos"] = target_pos
	_broadcast_pet_arc(pet_id, start_pos, target_pos, 2.25 if target_peer != sender_id else 1.45, 0.40)
	_broadcast_feedback("pet_throw", start_pos, "YEET!", Color("FF79C6"), "pet_throw", "")
	_broadcast_full_state()

	# Resolve landing impact on host after the crisp 0.40s tweened arc
	get_tree().create_timer(0.40).timeout.connect(func() -> void:
		if not _shift_active:
			return
		_resolve_pet_landing_host(pet_id, target_kind, target_sid, target_peer, target_pos)
	)


func _resolve_pet_landing_host(pet_id: String, target_kind: String, target_sid: String, target_peer: int, land_pos: Vector3) -> void:
	var ps: Dictionary = _pet_states.get(pet_id, {})
	if ps.is_empty():
		return

	if target_kind == "lid_slam" and _station_states.has(target_sid):
		var st_state: Dictionary = _station_states[target_sid]
		st_state["burn_paused"] = LID_SLAM_PAUSE_SEC
		if str(st_state["phase"]) in ["warning", "burning"]:
			st_state["phase"] = "ready"
			st_state["timer"] = 0.0
			st_state["progress"] = 1.0
		ps["state"] = "sooty"
		ps["mood"] = "sooty"
		ps["pos"] = land_pos
		ps["respawn_timer"] = PET_RESPAWN_SEC
		_broadcast_feedback("lid_slam", land_pos + Vector3(0.0, 0.5, 0.0), "LID SLAM! 5s PAUSE", Color("36F5E8"), "drop", "smoke")

	elif target_kind == "extinguish" and _station_states.has(target_sid):
		var st_state: Dictionary = _station_states[target_sid]
		var ph := str(st_state["phase"])
		if ph in ["warning", "burning"]:
			st_state["phase"] = "ready"
			st_state["timer"] = 0.0
			st_state["progress"] = 1.0
			st_state["burn_paused"] = 3.5
		elif ph == "burnt":
			st_state["phase"] = "idle"
			st_state["item"] = {}
			st_state["stew_parts"] = []
			st_state["timer"] = 0.0
			st_state["progress"] = 0.0
		ps["state"] = "singed"
		ps["mood"] = "singed"
		ps["pos"] = land_pos
		ps["respawn_timer"] = PET_RESPAWN_SEC
		_broadcast_feedback("extinguish", land_pos + Vector3(0.0, 0.5, 0.0), "FIRE OUT! *cough*", Color("7AF9FF"), "extinguish", "extinguish")

	elif target_kind == "cure_chef" and _chef_status.has(target_peer):
		var cpos: Vector3 = (_chefs[target_peer] as ChefActor).global_position if _chefs.has(target_peer) else land_pos
		_cure_chef_curse_host(target_peer, cpos)
		ps["state"] = "resting"
		ps["mood"] = "happy"
		ps["pos"] = Vector3(clampf(cpos.x, -5.5, 5.5), 0.30, clampf(cpos.z, -3.5, 0.9))
		ps["respawn_timer"] = PET_RESPAWN_SEC

	else:
		ps["state"] = "resting"
		ps["mood"] = "ready"
		ps["pos"] = land_pos
		ps["respawn_timer"] = PET_RESPAWN_SEC
		_broadcast_feedback("pet_bounce", land_pos + Vector3(0.0, 0.4, 0.0), "BOING!", UIStyle.PARCHMENT, "pickup", "pickup")

	_broadcast_full_state()


func _cure_chef_curse_host(peer_id: int, world_pos: Vector3) -> void:
	if not _chef_status.has(peer_id):
		return
	var cs: Dictionary = _chef_status[peer_id]
	cs["curse_timer"] = 0.0
	cs["flipped"] = false
	cs["pulse_timer"] = 0.0
	cs["immunity"] = CURSE_IMMUNITY_SEC
	_broadcast_feedback("cure", world_pos + Vector3(0.0, 1.55, 0.0), "BONK! CURED +3s!", Color("3AF2E6"), "cure", "cure")


@rpc("any_peer", "call_local", "reliable")
func _rpc_trigger_test_curse() -> void:
	if not Net.is_host() or not _shift_active:
		return
	var sender_id := _get_sender_id()
	if not _chef_status.has(sender_id):
		return
	var cs: Dictionary = _chef_status[sender_id]
	var cpos: Vector3 = (_chefs[sender_id] as ChefActor).global_position if _chefs.has(sender_id) else Vector3.ZERO
	if float(cs["immunity"]) > 0.0:
		_broadcast_feedback("immune", cpos + Vector3(0.0, 1.7, 0.0), "IMMUNE!", Color("3AF2E6"), "pickup", "")
		return
	cs["curse_timer"] = CURSE_DURATION_SEC
	cs["pulse_timer"] = randf_range(2.0, 2.8)
	cs["flipped"] = true  # Start first pulse flipped so tester immediately feels it, then probabilistic 40% pulses
	_broadcast_feedback("curse_start", cpos + Vector3(0.0, 1.8, 0.0), "WARPED! GRAB J MINI!", Color("FF5CE1"), "curse_glitch", "portal")
	_broadcast_papa_guo_bark("dazed")
	_broadcast_full_state()


@rpc("any_peer", "call_local", "reliable")
func _rpc_curse_direction_shift() -> void:
	if not Net.is_host() or not _shift_active:
		return
	var sender_id := _get_sender_id()
	if not _chef_status.has(sender_id):
		return
	var cs: Dictionary = _chef_status[sender_id]
	if float(cs["curse_timer"]) <= 0.0:
		return
	var next_flip := randf() < WARP_FLIP_CHANCE
	if next_flip != bool(cs["flipped"]):
		cs["flipped"] = next_flip
		_broadcast_full_state()


func _resolve_station_interact_host(peer_id: int, sid: String, focused_oid: int = -1) -> bool:
	var st_node: KitchenStation = _stations[sid]
	var st_state: Dictionary = _station_states[sid]
	var st_type: String = str(st_state["type"])
	var held: Dictionary = _chef_hands.get(peer_id, {})
	var held_kind := str(held.get("kind", ""))
	var st_item: Dictionary = st_state.get("item", {})
	var st_kind := str(st_item.get("kind", ""))
	var pos := st_node.global_position + Vector3(0.0, 1.25, 0.0)

	# Handoff Triangle Sprint 5B placeholder stations (clean visual + Dial yank bark!)
	if st_type == "dial":
		_broadcast_feedback("dial_yank", pos, "DIAL LOCKED (5B)", Color("36F5E8"), "dial_yank", "portal")
		_broadcast_papa_guo_bark("dial_yank")
		return false
	if st_type == "fridge":
		_broadcast_feedback("fridge_info", pos, "MINI-FRIDGE (5B)", Color("D4BFFF"), "ui_click", "")
		return false
	if st_type == "hatch":
		_broadcast_feedback("hatch_info", pos, "DROP HATCH (5B)", Color("FFB84D"), "ui_click", "")
		return false
	if st_type == "portal":
		_broadcast_feedback("portal_info", pos, "HUNT PORTAL (5B)", Color("36F5E8"), "ui_click", "portal")
		return false

	# Carrying ChefBBT near Pass / Plating stamps the focused active ticket!
	if held_kind == Recipes.ITEM_PET_CHEFBBT:
		if st_type in ["serve", "counter", "plates"]:
			return _try_stamp_ticket_host(pos, focused_oid)
		# Put ChefBBT gently back on a counter or trigger lid-slam on skillet!
		if st_type == "grill" and str(st_state["phase"]) in ["cooking", "ready", "warning", "burning"]:
			_chef_hands[peer_id] = {}
			_resolve_pet_landing_host(GuidePet.PET_CHEFBBT, "lid_slam", sid, -1, st_node.global_position + Vector3(-0.35, st_node.item_height + 0.18, 0.0))
			return true
		return false

	# Carrying J Mini near a burning/warning stove extinguishes it directly!
	if held_kind == Recipes.ITEM_PET_J_MINI:
		if st_type in ["grill", "stew"] and str(st_state["phase"]) in ["warning", "burning", "burnt"]:
			_chef_hands[peer_id] = {}
			_resolve_pet_landing_host(GuidePet.PET_J_MINI, "extinguish", sid, -1, st_node.global_position + Vector3(-0.35, st_node.item_height + 0.24, 0.0))
			return true
		return false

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
			if Recipes.is_plate_ingredient(held_kind):
				var new_plate := Recipes.combine_with_plate(
					Recipes.make_item_dict(Recipes.ITEM_PLATE, []),
					held_kind,
					str(held.get("grade", "clean")),
					bool(held.get("maillard", false))
				)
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
			# 2-Plate Pass Cap + Instant Serve when matching guest is waiting
			if Recipes.is_dish(held_kind):
				if _has_matching_order(held_kind):
					return _try_serve_dish_host(peer_id, held, pos)
				# Store on this Pass slot if open (max 2 plates across pass_slot_1 & pass_slot_2!)
				if Recipes.is_empty_item(st_item):
					if _count_pass_plates() >= PASS_CAP:
						_broadcast_feedback("pass_full", pos, "PASS FULL (2/2)", UIStyle.AMBER, "ui_error", "")
						return false
					st_state["item"] = held.duplicate(true)
					_chef_hands[peer_id] = {}
					_broadcast_feedback("pass_hold", pos, "ON PASS (%d/2)" % _count_pass_plates(), Color("36F5E8"), "plate", "pickup")
					return true
				_broadcast_feedback("pass_busy", pos, "SLOT FULL", UIStyle.AMBER, "ui_error", "")
				return false
			# Serving burnt/raw mess triggers Unacceptable grading!
			if held_kind == Recipes.ITEM_BURNT or (not Recipes.is_empty_item(held) and not Recipes.is_dish(held_kind) and held_kind != Recipes.ITEM_PLATE):
				_chef_hands[peer_id] = {}
				_combo = 0
				_apply_star_loss_host()
				_broadcast_feedback("unacceptable", pos, "UNACCEPTABLE! -1★", UIStyle.CHERRY, "burnt", "smoke")
				_broadcast_papa_guo_bark("burnt")
				if _rep_stars <= 0:
					_finish_shift_host(true)
				return true
			# Empty hands on a waiting Pass dish: serve immediately if a guest wants it, else pick up!
			if Recipes.is_empty_item(held) and not Recipes.is_empty_item(st_item):
				if Recipes.is_dish(st_kind) and _has_matching_order(st_kind):
					var dish_dict := st_item.duplicate(true)
					st_state["item"] = {}
					return _try_serve_dish_host(peer_id, dish_dict, pos, false)
				_chef_hands[peer_id] = st_item.duplicate(true)
				st_state["item"] = {}
				_broadcast_feedback("pickup", pos, "", Color.WHITE, "pickup", "pickup")
				return true
			return false

		"grill":
			var phase := str(st_state["phase"])
			if Recipes.is_empty_item(st_item) and Recipes.is_grillable(held_kind):
				st_state["item"] = held.duplicate(true)
				st_state["phase"] = "cooking"
				st_state["timer"] = 0.0
				st_state["progress"] = 0.0
				st_state["burn_paused"] = 0.0
				_chef_hands[peer_id] = {}
				_broadcast_feedback("sizzle", pos, "HOLD TO SEAR!", UIStyle.AMBER, "cook_sizzle", "sizzle")
				return true
			if not Recipes.is_empty_item(st_item) and st_kind == Recipes.ITEM_PATTY_COOKED and held_kind == Recipes.ITEM_PLATE:
				var combined := Recipes.combine_with_plate(
					held,
					Recipes.ITEM_PATTY_COOKED,
					str(st_item.get("grade", "clean")),
					bool(st_item.get("maillard", false))
				)
				if not combined.is_empty():
					_chef_hands[peer_id] = combined
					st_state["item"] = {}
					st_state["phase"] = "idle"
					st_state["timer"] = 0.0
					st_state["progress"] = 0.0
					st_state["burn_paused"] = 0.0
					var done_txt := "BURGER!" if Recipes.is_dish(str(combined["kind"])) else "PLATED!"
					_broadcast_feedback("plate", pos, done_txt, UIStyle.LIME, "plate", "sizzle")
					return true
			if not Recipes.is_empty_item(st_item) and Recipes.is_empty_item(held) and phase != "cooking":
				_chef_hands[peer_id] = st_item.duplicate(true)
				st_state["item"] = {}
				st_state["phase"] = "idle"
				st_state["timer"] = 0.0
				st_state["progress"] = 0.0
				st_state["burn_paused"] = 0.0
				_broadcast_feedback("pickup", pos, "", Color.WHITE, "pickup", "pickup")
				return true
			return false

		"stew":
			var phase := str(st_state["phase"])
			var parts: Array = st_state["stew_parts"]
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
			if phase in ["ready", "warning"] and held_kind == Recipes.ITEM_PLATE and (held.get("extras", []) as Array).is_empty():
				_chef_hands[peer_id] = Recipes.make_item_dict(Recipes.DISH_NEBULA_STEW, [], "clean", false)
				st_state["stew_parts"] = []
				st_state["phase"] = "idle"
				st_state["timer"] = 0.0
				st_state["progress"] = 0.0
				st_state["burn_paused"] = 0.0
				_broadcast_feedback("scoop", pos, "NEBULA STEW!", Color("FF79C6"), "plate", "sizzle")
				return true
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
			if st_type == "chop" and phase == "chopping":
				# Fallback tap when not going through MiniVerbOverlay sweet-spot
				st_state["progress"] = clampf(float(st_state["progress"]) + CHOP_OFFBEAT_GAIN, 0.0, 1.0)
				if float(st_state["progress"]) >= 1.0:
					_complete_chop_host(sid)
				else:
					_broadcast_feedback("chop_hit", pos, "", Color.WHITE, "chop", "chop")
				return true

			if not Recipes.is_empty_item(st_item) and st_kind == Recipes.ITEM_PLATE and Recipes.can_add_to_plate(st_item, held_kind):
				var res := Recipes.combine_with_plate(st_item, held_kind, str(held.get("grade", "clean")), bool(held.get("maillard", false)))
				st_state["item"] = res
				_chef_hands[peer_id] = {}
				var txt := "READY!" if Recipes.is_dish(str(res["kind"])) else "PLATED!"
				_broadcast_feedback("plate", pos, txt, UIStyle.LIME if Recipes.is_dish(str(res["kind"])) else UIStyle.TEAL, "plate", "pickup")
				return true

			if not Recipes.is_empty_item(st_item) and held_kind == Recipes.ITEM_PLATE and Recipes.can_add_to_plate(held, st_kind):
				var res := Recipes.combine_with_plate(held, st_kind, str(st_item.get("grade", "clean")), bool(st_item.get("maillard", false)))
				_chef_hands[peer_id] = res
				st_state["item"] = {}
				var txt := "READY!" if Recipes.is_dish(str(res["kind"])) else "PLATED!"
				_broadcast_feedback("plate", pos, txt, UIStyle.LIME if Recipes.is_dish(str(res["kind"])) else UIStyle.TEAL, "plate", "pickup")
				return true

			if Recipes.is_empty_item(st_item) and not Recipes.is_empty_item(held):
				st_state["item"] = held.duplicate(true)
				_chef_hands[peer_id] = {}
				if st_type == "chop" and Recipes.is_choppable(held_kind):
					st_state["phase"] = "chopping"
					st_state["timer"] = 0.0
					st_state["progress"] = 0.0
					_broadcast_feedback("chop_start", pos, "TAP ON BEAT!", UIStyle.AMBER, "chop", "chop")
				else:
					_broadcast_feedback("drop", pos, "", Color.WHITE, "drop", "pickup")
				return true

			if not Recipes.is_empty_item(st_item) and Recipes.is_empty_item(held):
				_chef_hands[peer_id] = st_item.duplicate(true)
				st_state["item"] = {}
				st_state["phase"] = "idle"
				st_state["timer"] = 0.0
				st_state["progress"] = 0.0
				_broadcast_feedback("pickup", pos, "", Color.WHITE, "pickup", "pickup")
				return true

	return false


func _try_stamp_ticket_host(pos: Vector3, focused_oid: int = -1) -> bool:
	# Stamp the first unstamped order (prefers caller's focused order if valid!)
	var prefer_id := focused_oid if focused_oid > 0 else _focused_order_id
	var target_idx := -1
	for i in range(_orders.size()):
		if int(_orders[i]["id"]) == prefer_id and not bool(_orders[i].get("stamped", false)):
			target_idx = i
			break
	if target_idx == -1:
		for i in range(_orders.size()):
			if not bool(_orders[i].get("stamped", false)):
				target_idx = i
				break
	if target_idx == -1:
		_broadcast_feedback("all_stamped", pos, "ALL STAMPED!", Color("36F5E8"), "ui_click", "")
		return false

	_orders[target_idx]["stamped"] = true
	_broadcast_feedback("stamp", pos + Vector3(0.0, 0.3, 0.0), "STAMPED! ★", Color("36F5E8"), "stamp", "stamp")
	return true


func _has_matching_order(dish_id: String) -> bool:
	for ord in _orders:
		if str(ord["dish_id"]) == dish_id:
			return true
	return false


func _count_pass_plates() -> int:
	var count := 0
	for sid in ["pass_slot_1", "pass_slot_2"]:
		if _station_states.has(sid) and not Recipes.is_empty_item(_station_states[sid].get("item", {})):
			count += 1
	return count


func _try_serve_dish_host(peer_id: int, dish_item: Dictionary, pass_pos: Vector3, clear_hands: bool = true) -> bool:
	var dish_id := str(dish_item.get("kind", ""))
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
	if clear_hands:
		_chef_hands[peer_id] = {}

	var recipe := Recipes.get_recipe(dish_id)
	var base_pay := int(recipe.get("reward", 35))
	var item_grade := str(dish_item.get("grade", "clean"))
	var has_maillard := bool(dish_item.get("maillard", false))
	var is_stamped := bool(served_order.get("stamped", false))

	# 3-Tier Worst-Row-Wins Grading Lite (GDD Section 8)
	# Passable: undercooked patty OR missing ChefBBT stamp -> streak FROZEN (not reset!), reduced pay, Star kept.
	# Clean: crisp sear/cook + ChefBBT stamped -> full pay + streak multiplier advances!
	var final_grade := "clean" if (item_grade == "clean" and is_stamped) else "passable"

	var pat_ratio := clampf(float(served_order["patience"]) / maxf(1.0, float(served_order["max_patience"])), 0.0, 1.0)
	var fresh_bonus := 8 if pat_ratio >= 0.50 else 0
	var maillard_bonus := 6 if has_maillard else 0

	var total_earn := base_pay
	if final_grade == "clean":
		_combo += 1
		_best_combo = maxi(_best_combo, _combo)
		var mult := 1.5 if _combo >= 4 else (1.3 if _combo == 3 else (1.15 if _combo == 2 else 1.0))
		total_earn = int(round(float(base_pay + fresh_bonus + maillard_bonus) * mult))
	else:
		# Passable: streak frozen (unchanged!), 75% pay
		total_earn = int(round(float(base_pay) * 0.75)) + maillard_bonus

	_served_count += 1
	_coins += total_earn

	# Calm pacing: queue next ticket ~4s after serving when below 2 active tickets
	if _orders.size() < 2 and _spawn_timer > 4.0:
		_spawn_timer = 4.0

	var slot_idx := int(served_order["slot_idx"])
	var cust_pos: Vector3 = CUSTOMER_SLOTS[clampi(slot_idx, 0, CUSTOMER_SLOTS.size() - 1)]
	_broadcast_customer_event("served", int(served_order["id"]), cust_pos)
	_broadcast_feedback("serve_coins", pass_pos + Vector3(0.0, 0.35, 0.0), "+$%d" % total_earn, Color("FFE26A"), "serve_bell", "confetti")

	if final_grade == "clean":
		_broadcast_feedback("grade_clean", pass_pos + Vector3(-0.7, 0.8, 0.0), "CLEAN! ★", UIStyle.LIME, "perfect", "")
		if _served_count == 1 or _combo >= 2 or has_maillard:
			_broadcast_papa_guo_bark("great_serve")
	else:
		var reason := "PASSABLE (NO STAMP)" if not is_stamped else "PASSABLE (UNDER)"
		_broadcast_feedback("grade_pass", pass_pos + Vector3(-0.6, 0.8, 0.0), reason, UIStyle.AMBER, "coin", "")

	return true


# =============================================================================
# NETWORK SYNC & FEEDBACK RPCs
# =============================================================================

func _get_sender_id() -> int:
	var sid := multiplayer.get_remote_sender_id()
	return Net.get_local_peer_id() if sid == 0 else sid


func _update_remote_chef_snapshot(sender_id: int, chef_pos: Vector3, chef_yaw: float) -> void:
	if _chefs.has(sender_id):
		var c: ChefActor = _chefs[sender_id]
		if not c.is_local:
			c.apply_network_pose(chef_pos, chef_yaw, c.is_moving)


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
		"stars": _rep_stars,
		"combo": _combo,
		"best_combo": _best_combo,
		"served": _served_count,
		"missed": _missed_count,
		"stations": _station_states,
		"hands": _chef_hands,
		"status": _chef_status,
		"pets": _pet_states,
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
	_rep_stars = int(payload.get("stars", 5))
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

	var raw_status: Dictionary = payload.get("status", {})
	_chef_status.clear()
	for k in raw_status.keys():
		_chef_status[int(k)] = (raw_status[k] as Dictionary).duplicate(true)
	for pid in _chefs.keys():
		var cs: Dictionary = _chef_status.get(int(pid), {})
		(_chefs[pid] as ChefActor).set_warped_curse(float(cs.get("curse_timer", 0.0)) > 0.0, bool(cs.get("flipped", false)))

	var raw_pets: Dictionary = payload.get("pets", {})
	_pet_states = raw_pets.duplicate(true)
	for pet_id in _pets.keys():
		if _pet_states.has(pet_id):
			var ps: Dictionary = _pet_states[pet_id]
			var p_node: GuidePet = _pets[pet_id]
			if str(ps.get("state", "pedestal")) != "carried":
				p_node.sync_world_state(str(ps.get("state", "pedestal")), str(ps.get("mood", "ready")), ps.get("pos", p_node.pedestal_pos))

	_orders = (payload.get("orders", []) as Array).duplicate(true)
	_ensure_valid_focused_order()
	_sync_customer_actors()

	if _hud != null:
		_hud.update_stats(_shift_time, _coins, _combo, _rep_stars, coins_gained)


func _broadcast_pet_arc(pet_id: String, from_pos: Vector3, to_pos: Vector3, peak_h: float, dur: float) -> void:
	_apply_pet_arc_local(pet_id, from_pos, to_pos, peak_h, dur)
	if Net.is_coop():
		for pid in multiplayer.get_peers():
			if _ready_peers.has(pid):
				_rpc_pet_arc.rpc_id(pid, pet_id, from_pos, to_pos, peak_h, dur)


@rpc("authority", "reliable")
func _rpc_pet_arc(pet_id: String, from_pos: Vector3, to_pos: Vector3, peak_h: float, dur: float) -> void:
	_apply_pet_arc_local(pet_id, from_pos, to_pos, peak_h, dur)


func _apply_pet_arc_local(pet_id: String, from_pos: Vector3, to_pos: Vector3, peak_h: float, dur: float) -> void:
	if _pets.has(pet_id):
		(_pets[pet_id] as GuidePet).play_arc_throw(from_pos, to_pos, peak_h, dur)


func _broadcast_papa_guo_bark(event_key: String) -> void:
	var txt := Recipes.get_papa_guo_bark(event_key)
	if txt.is_empty():
		return
	_apply_papa_guo_bark_local(txt)
	if Net.is_coop():
		for pid in multiplayer.get_peers():
			if _ready_peers.has(pid):
				_rpc_papa_guo_bark.rpc_id(pid, txt)


@rpc("authority", "reliable")
func _rpc_papa_guo_bark(bark_text: String) -> void:
	_apply_papa_guo_bark_local(bark_text)


func _apply_papa_guo_bark_local(bark_text: String) -> void:
	if _hud != null:
		_hud.show_papa_guo_bark(bark_text)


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
	if diner_room != null:
		if kind == "dial_yank" and diner_room.has_method("jolt_portal_dial"):
			diner_room.jolt_portal_dial()
		if diner_room.has_method("add_camera_shake"):
			if kind == "chop_sweet":
				diner_room.add_camera_shake(0.08)
			elif kind == "serve_coins" or kind == "lid_slam":
				diner_room.add_camera_shake(0.16)
			elif kind == "burnt" or kind == "unacceptable":
				diner_room.add_camera_shake(0.24)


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
					_hud.spawn_popup(sp, "WALK-OUT! -1★", UIStyle.CHERRY)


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
	if _hud.mini_verb != null:
		_hud.mini_verb.close_overlay()
	if _audio != null:
		_audio.play_sfx("shift_end")
	_hud.show_shift_summary(summary, Net.is_host())


@rpc("authority", "call_local", "reliable")
func _rpc_rematch_started() -> void:
	_hud.hide_shift_summary()
	if _hud.mini_verb != null:
		_hud.mini_verb.close_overlay()
	_clear_customer_actors()
	_last_displayed_coins = 0
	for pid in _chefs.keys():
		var chef: ChefActor = _chefs[pid]
		var spawn_pos: Vector3 = SPAWN_POSITIONS.get(chef.slot, Vector3(0.0, 0.0, 0.0))
		chef.global_position = spawn_pos
		chef.apply_network_pose(spawn_pos, 0.0, false)


# =============================================================================
# CUSTOMERS, PET VISUALS, NEXT-STEP BEACON, TARGETING & MINI-VERBS
# =============================================================================

func _sync_customer_actors() -> void:
	for ord in _orders:
		var oid := int(ord["id"])
		if not _customers.has(oid):
			var slot_idx := clampi(int(ord["slot_idx"]), 0, CUSTOMER_SLOTS.size() - 1)
			var entry_pos := CUSTOMER_ENTRY_LEFT if slot_idx == 0 else CUSTOMER_ENTRY_RIGHT
			var actor := CustomerActor.new()
			actor.name = "Customer_%d" % oid
			actor.configure(
				oid,
				str(ord["monster_id"]),
				str(ord["dish_id"]),
				entry_pos,
				CUSTOMER_SLOTS[slot_idx],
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


func _update_carried_pet_transforms() -> void:
	for pet_id in _pet_states.keys():
		var ps: Dictionary = _pet_states[pet_id]
		if str(ps.get("state", "")) == "carried":
			var holder_id := int(ps.get("holder", -1))
			if _chefs.has(holder_id) and _pets.has(pet_id):
				var chef: ChefActor = _chefs[holder_id]
				(_pets[pet_id] as GuidePet).set_carried_by(chef.global_position, chef.facing_yaw)


func _update_local_curse_visuals() -> void:
	if _hud == null or _hud.joystick == null:
		return
	var cs: Dictionary = _chef_status.get(Net.get_local_peer_id(), {})
	var cursed := float(cs.get("curse_timer", 0.0)) > 0.0
	var flipped := bool(cs.get("flipped", false))
	_hud.joystick.set_warped_visual(cursed, flipped)


func _ensure_valid_focused_order() -> void:
	for o in _orders:
		if int(o["id"]) == _focused_order_id:
			return
	_focused_order_id = int(_orders[0]["id"]) if not _orders.is_empty() else -1


func _update_next_step_beacon() -> void:
	var desired_sid := ""
	var hint_txt := "NEXT"
	var focused_order := _get_focused_order()
	var local_chef := _get_local_chef()

	if not focused_order.is_empty() and local_chef != null:
		var res := _compute_next_step_for_order(focused_order, local_chef.held_item)
		desired_sid = str(res["sid"])
		hint_txt = str(res["hint"])

	if desired_sid != _active_beacon_sid:
		if _stations.has(_active_beacon_sid):
			(_stations[_active_beacon_sid] as KitchenStation).set_beacon_active(false)
		_active_beacon_sid = desired_sid
	if _stations.has(_active_beacon_sid):
		(_stations[_active_beacon_sid] as KitchenStation).set_beacon_active(true, hint_txt)


func _get_focused_order() -> Dictionary:
	for o in _orders:
		if int(o["id"]) == _focused_order_id:
			return o
	return {}


func _compute_next_step_for_order(order: Dictionary, held: Dictionary) -> Dictionary:
	var dish_id := str(order.get("dish_id", Recipes.DISH_ASTRO_BURGER))
	var held_kind := str(held.get("kind", ""))

	# 1. Holding ChefBBT & ticket unstamped -> point to Pass bar to stamp!
	if held_kind == Recipes.ITEM_PET_CHEFBBT and not bool(order.get("stamped", false)):
		return {"sid": "pass_slot_1", "hint": "STAMP!"}

	# 2. Holding finished matching dish -> SERVE!
	if held_kind == dish_id:
		return {"sid": "pass_slot_1", "hint": "SERVE!"}

	# 3. Holding raw choppable -> CHOP!
	if Recipes.is_choppable(held_kind):
		return {"sid": "chop_1", "hint": "CHOP!"}

	# 4. Holding raw patty -> GRILL!
	if held_kind == Recipes.ITEM_PATTY_RAW:
		return {"sid": "stove_grill", "hint": "SEAR!"}

	# 5. Dish-specific progression
	if dish_id == Recipes.DISH_ASTRO_BURGER:
		if held_kind == Recipes.ITEM_PATTY_COOKED or held_kind == Recipes.ITEM_BUN:
			return {"sid": "plate_stack", "hint": "PLATE!"}
		if held_kind == Recipes.ITEM_PLATE:
			var extras: Array = held.get("extras", [])
			if not (Recipes.ITEM_PATTY_COOKED in extras):
				if _station_has_kind("stove_grill", Recipes.ITEM_PATTY_COOKED):
					return {"sid": "stove_grill", "hint": "SCOOP!"}
				if _station_has_kind("stove_grill_2", Recipes.ITEM_PATTY_COOKED):
					return {"sid": "stove_grill_2", "hint": "SCOOP!"}
				return {"sid": "prep_plate_1", "hint": "DROP"}
			return {"sid": "crate_buns", "hint": "BUN"}
		# Check if grill is actively cooking/ready
		if str(_station_states.get("stove_grill", {}).get("phase", "idle")) in ["cooking", "ready", "warning"]:
			return {"sid": "stove_grill", "hint": "SEAR!"}
		return {"sid": "crate_patties", "hint": "PATTY"}

	elif dish_id == Recipes.DISH_VEGGIE_BURGER:
		if held_kind in [Recipes.ITEM_LETTUCE_CHOPPED, Recipes.ITEM_TOMATO_CHOPPED, Recipes.ITEM_BUN]:
			return {"sid": "plate_stack", "hint": "PLATE!"}
		for csid in ["chop_1", "chop_2"]:
			var ph := str(_station_states.get(csid, {}).get("phase", "idle"))
			if ph == "chopping":
				return {"sid": csid, "hint": "CHOP!"}
		return {"sid": "crate_lettuce", "hint": "LETTUCE"}

	else: # NEBULA STEW
		var stew_st: Dictionary = _station_states.get("stove_stew", {})
		var stew_ph := str(stew_st.get("phase", "idle"))
		var parts: Array = stew_st.get("stew_parts", [])
		if stew_ph in ["ready", "warning"]:
			if held_kind == Recipes.ITEM_PLATE:
				return {"sid": "stove_stew", "hint": "SCOOP!"}
			return {"sid": "plate_stack", "hint": "PLATE!"}
		if held_kind in Recipes.STEW_REQUIRED and not (held_kind in parts):
			return {"sid": "stove_stew", "hint": "IN POT!"}
		for csid in ["chop_1", "chop_2"]:
			if str(_station_states.get(csid, {}).get("phase", "idle")) == "chopping":
				return {"sid": csid, "hint": "CHOP!"}
		if not (Recipes.ITEM_CARROT_CHOPPED in parts):
			return {"sid": "crate_carrots", "hint": "CARROT"}
		if not (Recipes.ITEM_TOMATO_CHOPPED in parts):
			return {"sid": "crate_tomatoes", "hint": "TOMATO"}
		return {"sid": "stove_stew", "hint": "STEW"}


func _station_has_kind(sid: String, kind: String) -> bool:
	if not _station_states.has(sid):
		return false
	return str(_station_states[sid].get("item", {}).get("kind", "")) == kind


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


func _find_best_pet_id(chef_pos: Vector3, chef_yaw: float) -> String:
	var facing := Vector2(sin(chef_yaw), cos(chef_yaw))
	var best_id := ""
	var best_score := 999.0

	for pet_id in _pets.keys():
		var ps: Dictionary = _pet_states.get(pet_id, {})
		if not (str(ps.get("state", "")) in ["pedestal", "resting", "sooty", "singed"]):
			continue
		var ppos: Vector3 = (_pets[pet_id] as GuidePet).get_creature_world_pos()
		var delta := Vector2(ppos.x - chef_pos.x, ppos.z - chef_pos.z)
		var dist := delta.length()
		if dist > PET_PICKUP_RADIUS:
			continue
		var dot := facing.dot(delta.normalized()) if dist > 0.01 else 1.0
		var score := dist - 0.30 * clampf(dot, -0.2, 1.0)
		if score < best_score:
			best_score = score
			best_id = pet_id
	return best_id


func _find_throw_stove_target(chef_pos: Vector3, fwd: Vector3, skillet_only: bool) -> String:
	var best_sid := ""
	var best_priority := -1.0
	var fwd_2d := Vector2(fwd.x, fwd.z).normalized()

	for sid in _stations.keys():
		var st_state: Dictionary = _station_states[sid]
		var st_type := str(st_state["type"])
		if skillet_only and st_type != "grill":
			continue
		if not skillet_only and not (st_type in ["grill", "stew"]):
			continue
		var ph := str(st_state["phase"])
		if skillet_only and not (ph in ["burning", "warning", "cooking", "ready"]):
			continue
		if not skillet_only and not (ph in ["burning", "warning", "burnt"]):
			continue

		var st_node: KitchenStation = _stations[sid]
		var delta := Vector2(st_node.global_position.x - chef_pos.x, st_node.global_position.z - chef_pos.z)
		var dist := delta.length()
		if dist > 11.5:
			continue
		var dot := fwd_2d.dot(delta.normalized()) if dist > 0.01 else 1.0
		# Generous soft auto-aim cone (~65 deg -> dot >= 0.35), or anywhere close when pan is on fire!
		if dot < 0.25 and not (ph in ["burning", "warning"]):
			continue
		var prio := (10.0 if ph == "burning" else (7.0 if ph == "warning" else 3.0)) + dot * 2.5 - dist * 0.2
		if prio > best_priority:
			best_priority = prio
			best_sid = sid
	return best_sid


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


func _find_cursed_teammate(self_id: int, pos: Vector3, radius: float) -> int:
	for pid in _chefs.keys():
		if int(pid) == self_id:
			continue
		if float(_chef_status.get(int(pid), {}).get("curse_timer", 0.0)) <= 0.0:
			continue
		var mate: ChefActor = _chefs[pid]
		if is_instance_valid(mate):
			var d := Vector2(mate.global_position.x - pos.x, mate.global_position.z - pos.z).length()
			if d <= radius:
				return int(pid)
	return -1


func _update_local_targeting(local_chef: ChefActor) -> void:
	var held_empty := Recipes.is_empty_item(local_chef.held_item)
	var next_pet := _find_best_pet_id(local_chef.global_position, local_chef.facing_yaw) if held_empty else ""
	if next_pet != _targeted_pet_id:
		if _pets.has(_targeted_pet_id):
			(_pets[_targeted_pet_id] as GuidePet).set_targeted(false)
		_targeted_pet_id = next_pet
		if _pets.has(_targeted_pet_id):
			(_pets[_targeted_pet_id] as GuidePet).set_targeted(true)

	var next_sid := _find_best_station_id(local_chef.global_position, local_chef.facing_yaw) if _targeted_pet_id.is_empty() else ""
	if next_sid != _targeted_station_id:
		if _stations.has(_targeted_station_id):
			(_stations[_targeted_station_id] as KitchenStation).set_targeted(false)
		_targeted_station_id = next_sid
		if _stations.has(_targeted_station_id):
			(_stations[_targeted_station_id] as KitchenStation).set_targeted(true)

	_targeted_teammate_id = _find_nearby_teammate(local_chef.peer_id, local_chef.global_position, 1.6) if (next_sid.is_empty() and _targeted_pet_id.is_empty()) else -1

	var ctx := _compute_interact_context(local_chef)
	var held_kind := str(local_chef.held_item.get("kind", ""))
	var can_throw := Recipes.is_pet_item(held_kind)
	var throw_lbl := "SLAM!" if held_kind == Recipes.ITEM_PET_CHEFBBT else ("THROW" if can_throw else "THROW")
	var held_text := Recipes.describe_item(local_chef.held_item)
	_hud.update_interact_context(str(ctx["label"]), ctx["color"], bool(ctx["enabled"]), held_text, can_throw, throw_lbl)


func _update_local_mini_verb(local_chef: ChefActor) -> void:
	if _hud == null or _hud.mini_verb == null:
		return
	if not _shift_active or _hud.is_modal_open():
		if _hud.mini_verb.is_active():
			_hud.mini_verb.close_overlay()
		return

	var mv := _hud.mini_verb
	var holding_pet := Recipes.is_pet_item(str(local_chef.held_item.get("kind", "")))
	if not holding_pet and not _targeted_station_id.is_empty() and _station_states.has(_targeted_station_id):
		var st_state: Dictionary = _station_states[_targeted_station_id]
		var st_type := str(st_state.get("type", ""))
		var phase := str(st_state.get("phase", "idle"))
		var st_node: KitchenStation = _stations[_targeted_station_id]
		var sp := _project_to_screen(st_node.get_world_ui_anchor())
		var vp_size := get_viewport().get_visible_rect().size

		if st_type == "chop" and phase == "chopping":
			var iname := Recipes.get_item_label(str(st_state.get("item", {}).get("kind", "")))
			mv.open_chop(_targeted_station_id, iname, float(st_state.get("progress", 0.0)))
			mv.set_anchor_near(sp, vp_size)
			return
		elif st_type == "grill" and phase == "cooking":
			var is_hold := (_holding_skillet_sid == _targeted_station_id)
			mv.open_skillet(_targeted_station_id, "Patty Sear", float(st_state.get("progress", 0.0)), is_hold)
			mv.set_anchor_near(sp, vp_size)
			return

	if not _holding_skillet_sid.is_empty():
		_rpc_set_skillet_hold.rpc_id(1, _holding_skillet_sid, false)
		_holding_skillet_sid = ""
	if mv.is_active():
		mv.close_overlay()


func _compute_interact_context(chef: ChefActor) -> Dictionary:
	var held: Dictionary = chef.held_item
	var held_kind := str(held.get("kind", ""))

	if held_kind == Recipes.ITEM_PET_J_MINI:
		if float(_chef_status.get(chef.peer_id, {}).get("curse_timer", 0.0)) > 0.0:
			return {"label": "CURE!", "color": Color("3AF2E6"), "enabled": true}
		if _find_cursed_teammate(chef.peer_id, chef.global_position, 2.2) != -1:
			return {"label": "CURE!", "color": Color("3AF2E6"), "enabled": true}

	if not _targeted_pet_id.is_empty():
		var pname: String = (_pets[_targeted_pet_id] as GuidePet).display_name.to_upper()
		return {"label": "GRAB", "color": Color("36F5E8") if pname == "CHEFBBT" else Color("4CEBE0"), "enabled": true}

	if _targeted_station_id.is_empty():
		if _targeted_teammate_id != -1 and not Recipes.is_empty_item(held) and not Recipes.is_pet_item(held_kind):
			var mate_hands: Dictionary = _chef_hands.get(_targeted_teammate_id, {})
			if Recipes.is_empty_item(mate_hands):
				return {"label": "PASS", "color": UIStyle.TEAL, "enabled": true}
		return {"label": "---", "color": Color("6B5E5A"), "enabled": false}

	var st: KitchenStation = _stations[_targeted_station_id]
	var st_state: Dictionary = _station_states.get(_targeted_station_id, {})
	var st_item: Dictionary = st_state.get("item", {})
	var st_kind := str(st_item.get("kind", ""))
	var phase := str(st_state.get("phase", "idle"))

	if held_kind == Recipes.ITEM_PET_CHEFBBT:
		if st.station_type in ["serve", "counter", "plates"]:
			return {"label": "STAMP", "color": Color("26A69A"), "enabled": true}
		if st.station_type == "grill" and phase in ["cooking", "ready", "warning", "burning"]:
			return {"label": "LID!", "color": Color("36F5E8"), "enabled": true}
		return {"label": "---", "color": Color("6B5E5A"), "enabled": false}

	if held_kind == Recipes.ITEM_PET_J_MINI:
		if st.station_type in ["grill", "stew"] and phase in ["warning", "burning", "burnt"]:
			return {"label": "SNUFF", "color": Color("3AF2E6"), "enabled": true}
		return {"label": "---", "color": Color("6B5E5A"), "enabled": false}

	match st.station_type:
		"dial":
			return {"label": "DIAL", "color": Color("36F5E8"), "enabled": true}
		"fridge", "hatch", "portal":
			return {"label": "INFO", "color": Color("7B5568"), "enabled": true}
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
				return {"label": "SERVE" if _has_matching_order(held_kind) else "PASS", "color": Color("3AA76D"), "enabled": true}
			if Recipes.is_empty_item(held) and not Recipes.is_empty_item(st_item):
				return {"label": "SERVE" if _has_matching_order(st_kind) else "TAKE", "color": Color("3AA76D"), "enabled": true}
			if not Recipes.is_empty_item(held) and held_kind != Recipes.ITEM_PLATE:
				return {"label": "SERVE", "color": UIStyle.CHERRY, "enabled": true}
		"grill":
			if phase == "cooking":
				return {"label": "SEAR!", "color": Color("FFB84D"), "enabled": true}
			if Recipes.is_empty_item(st_item) and Recipes.is_grillable(held_kind):
				return {"label": "COOK", "color": UIStyle.AMBER, "enabled": true}
			if st_kind == Recipes.ITEM_PATTY_COOKED and held_kind == Recipes.ITEM_PLATE and Recipes.can_add_to_plate(held, st_kind):
				return {"label": "PLATE", "color": UIStyle.TEAL, "enabled": true}
			if not Recipes.is_empty_item(st_item) and Recipes.is_empty_item(held):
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
				return {"label": "CHOP!", "color": UIStyle.LIME, "enabled": true}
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
		var burn_paused := float(st_state.get("burn_paused", 0.0))
		var tag := ""

		if burn_paused > 0.05:
			tag = "LID %.0fs" % ceil(burn_paused)
		elif st.station_type == "stew" and phase == "idle":
			var parts: Array = st_state.get("stew_parts", [])
			if parts.size() == 1:
				var need := "TOMATO" if str(parts[0]) == Recipes.ITEM_CARROT_CHOPPED else "CARROT"
				tag = "ADD %s" % need
		elif phase == "ready":
			tag = "PLATE!" if st.station_type == "stew" else "READY!"
		elif phase == "warning":
			tag = "SMOKING!"
		elif phase == "burning":
			tag = "FIRE!"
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
				var is_stamped := false
				for o in _orders:
					if int(o["id"]) == int(oid):
						is_stamped = bool(o.get("stamped", false))
						break
				bubbles.append({
					"pos": sp,
					"dish_short": str(rec.get("short", "ORDER")),
					"accent": rec.get("accent", UIStyle.AMBER),
					"ratio": clampf(actor.patience / maxf(1.0, actor.max_patience), 0.0, 1.0),
					"stamped": is_stamped,
				})

	_hud.set_world_markers(rings, bubbles)


func _project_to_screen(world_pos: Vector3) -> Vector2:
	var cam := _get_camera()
	if cam == null or cam.is_position_behind(world_pos):
		return Vector2(-1000.0, -1000.0)
	return cam.unproject_position(world_pos)


# =============================================================================
# LOCAL BUTTON & MINI-VERB CALLBACKS
# =============================================================================

func _on_local_interact_pressed() -> void:
	if not _shift_active or _hud.is_modal_open():
		return
	var local_chef := _get_local_chef()
	if local_chef == null:
		return

	# Route directly to active Cooking Mama mini-verb when standing at a chopping board or cooking skillet!
	if _hud.mini_verb != null and _hud.mini_verb.is_active():
		if _hud.mini_verb.mode == "chop":
			_hud.mini_verb.trigger_chop_tap()
			return
		elif _hud.mini_verb.mode == "skillet":
			_hud.mini_verb.set_external_sear_hold(true)
			return

	_rpc_request_interact.rpc_id(1, local_chef.global_position, local_chef.facing_yaw, _focused_order_id)


func _on_local_interact_released() -> void:
	if _hud.mini_verb != null and _hud.mini_verb.is_active() and _hud.mini_verb.mode == "skillet":
		_hud.mini_verb.set_external_sear_hold(false)


func _on_mini_verb_chop_tapped(is_sweet: bool) -> void:
	if _hud.mini_verb == null or _hud.mini_verb.station_id.is_empty():
		return
	_rpc_chop_beat.rpc_id(1, _hud.mini_verb.station_id, is_sweet)


func _on_mini_verb_sear_hold_changed(holding: bool) -> void:
	if _hud.mini_verb == null or _hud.mini_verb.station_id.is_empty():
		return
	var sid := _hud.mini_verb.station_id
	_holding_skillet_sid = sid if holding else ""
	_rpc_set_skillet_hold.rpc_id(1, sid, holding)


func _on_mini_verb_sear_released(_heat_ratio: float) -> void:
	if _hud.mini_verb == null or _hud.mini_verb.station_id.is_empty():
		return
	var sid := _hud.mini_verb.station_id
	_holding_skillet_sid = ""
	_rpc_release_skillet.rpc_id(1, sid)


func _on_local_throw_pressed() -> void:
	if not _shift_active or _hud.is_modal_open():
		return
	var local_chef := _get_local_chef()
	if local_chef == null:
		return
	_rpc_request_throw.rpc_id(1, local_chef.global_position, local_chef.facing_yaw)


func _on_local_test_curse_pressed() -> void:
	if not _shift_active or _hud.is_modal_open():
		return
	_rpc_trigger_test_curse.rpc_id(1)


func _on_local_ticket_focused(order_id: int) -> void:
	_focused_order_id = order_id
	if _audio != null:
		_audio.play_sfx("ui_click", -5.0)
	_hud.update_order_tickets(_orders, _focused_order_id)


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
	# Return any held pet guide cleanly to resting/pedestal if guest disconnected!
	for pet_id in _pet_states.keys():
		if int(_pet_states[pet_id].get("holder", -1)) == peer_id:
			var pnode: GuidePet = _pets[pet_id]
			_pet_states[pet_id] = _make_default_pet_state(pnode.pedestal_pos)
	if _chefs.has(peer_id):
		var c: ChefActor = _chefs[peer_id]
		_chefs.erase(peer_id)
		if is_instance_valid(c):
			c.queue_free()
	_chef_hands.erase(peer_id)
	_chef_status.erase(peer_id)
	if _hud != null:
		_hud.show_toast(notice)
