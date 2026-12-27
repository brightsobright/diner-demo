extends Node
## Single-path networking autoload for BETWEEN BITES.
## Runs SOLO via OfflineMultiplayerPeer and 2-player LAN CO-OP via ENetMultiplayerPeer (port 7777)
## so all kitchen state stays host-authoritative with zero duplicated gameplay logic.

signal lobby_updated
signal connection_succeeded
signal connection_failed(reason: String)
signal peer_left(peer_id: int, notice: String)
signal host_disconnected(reason: String)

enum Mode { NONE, SOLO, HOST, CLIENT }

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 2
const CONNECT_TIMEOUT_SEC: float = 7.5
const LAN_CFG_PATH: String = "user://lan.cfg"
const TITLE_SCENE_PATH: String = "res://scenes/title/title.tscn"
const GAME_SCENE_PATH: String = "res://scenes/game/game.tscn"

var mode: Mode = Mode.NONE
var players: Dictionary = {}  # peer_id (int) -> {"slot": int, "name": String}
var last_notice: String = ""
var is_in_game: bool = false
var muted: bool = false

var _connect_timer: Timer


func _ready() -> void:
	# Safeguard sensor landscape on mobile devices in addition to project.godot orientation=4.
	if OS.get_name() in ["Android", "iOS"]:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)

	_connect_timer = Timer.new()
	_connect_timer.one_shot = true
	_connect_timer.wait_time = CONNECT_TIMEOUT_SEC
	_connect_timer.timeout.connect(_on_connect_timeout)
	add_child(_connect_timer)

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func is_host() -> bool:
	return multiplayer.has_multiplayer_peer() and multiplayer.is_server()


func is_coop() -> bool:
	return mode == Mode.HOST or mode == Mode.CLIENT


func get_local_peer_id() -> int:
	if multiplayer.has_multiplayer_peer():
		return multiplayer.get_unique_id()
	return 1


func get_local_slot() -> int:
	var pid := get_local_peer_id()
	if players.has(pid):
		return int(players[pid].get("slot", 1))
	return 1 if is_host() else 2


func get_player_count() -> int:
	return players.size()


func consume_notice() -> String:
	var msg := last_notice
	last_notice = ""
	return msg


func start_solo() -> Error:
	_reset_peer_only()
	var offline := OfflineMultiplayerPeer.new()
	multiplayer.multiplayer_peer = offline
	mode = Mode.SOLO
	players = {
		1: {"slot": 1, "name": "Chef 1"},
	}
	is_in_game = true
	last_notice = ""
	lobby_updated.emit()
	return get_tree().change_scene_to_file(GAME_SCENE_PATH)


func host_lan(port: int = DEFAULT_PORT) -> Error:
	_reset_peer_only()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		last_notice = "Could not host on port %d (error %d). Check Wi-Fi permissions." % [port, err]
		connection_failed.emit(last_notice)
		return err

	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	is_in_game = false
	players = {
		1: {"slot": 1, "name": "Chef 1 (Host)"},
	}
	lobby_updated.emit()
	return OK


func join_lan(ip_address: String, port: int = DEFAULT_PORT) -> Error:
	var clean_ip := ip_address.strip_edges()
	if clean_ip.is_empty():
		var msg := "Enter the Host IP address first."
		connection_failed.emit(msg)
		return ERR_INVALID_PARAMETER

	save_last_ip(clean_ip)
	_reset_peer_only()

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(clean_ip, port)
	if err != OK:
		var msg := "Could not connect to %s:%d. Check both phones are on the same Wi-Fi or hotspot." % [clean_ip, port]
		connection_failed.emit(msg)
		return err

	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	is_in_game = false
	players = {}
	_connect_timer.start(CONNECT_TIMEOUT_SEC)
	lobby_updated.emit()
	return OK


func start_coop_shift() -> void:
	if not is_host():
		return
	_rpc_begin_shift.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_begin_shift() -> void:
	_connect_timer.stop()
	is_in_game = true
	get_tree().change_scene_to_file(GAME_SCENE_PATH)


func disconnect_session(notice: String = "") -> void:
	_connect_timer.stop()
	_reset_peer_only()
	mode = Mode.NONE
	players = {}
	is_in_game = false
	if not notice.is_empty():
		last_notice = notice
	lobby_updated.emit()


func leave_to_title(notice: String = "") -> void:
	disconnect_session(notice)
	get_tree().change_scene_to_file(TITLE_SCENE_PATH)


func _reset_peer_only() -> void:
	_connect_timer.stop()
	if multiplayer.has_multiplayer_peer():
		var current := multiplayer.multiplayer_peer
		if current is ENetMultiplayerPeer:
			current.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _on_peer_connected(id: int) -> void:
	if not is_host():
		return
	if players.size() >= MAX_PLAYERS:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	players[id] = {"slot": 2, "name": "Chef 2 (Guest)"}
	_rpc_sync_lobby.rpc(players)


func _on_peer_disconnected(id: int) -> void:
	if not is_host():
		return
	if players.has(id):
		players.erase(id)
	var msg := "Chef 2 disconnected. Check both phones are on the same Wi-Fi or hotspot."
	if is_in_game:
		msg = "Chef 2 left the shift — continuing solo!"
	peer_left.emit(id, msg)
	if mode == Mode.HOST:
		_rpc_sync_lobby.rpc(players)


func _on_connected_to_server() -> void:
	_connect_timer.stop()
	connection_succeeded.emit()
	lobby_updated.emit()


func _on_connection_failed() -> void:
	_connect_timer.stop()
	var msg := "Connection failed. Check both phones are on the same Wi-Fi or hotspot."
	disconnect_session()
	connection_failed.emit(msg)


func _on_connect_timeout() -> void:
	if mode != Mode.CLIENT:
		return
	var msg := "Connection timed out. Check the IP and confirm both phones are on the same Wi-Fi or hotspot."
	disconnect_session()
	connection_failed.emit(msg)


func _on_server_disconnected() -> void:
	_connect_timer.stop()
	var msg := "Host disconnected. Check both phones are on the same Wi-Fi or hotspot."
	var was_in_game := is_in_game
	disconnect_session(msg)
	host_disconnected.emit(msg)
	if was_in_game:
		get_tree().change_scene_to_file(TITLE_SCENE_PATH)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_lobby(synced_players: Dictionary) -> void:
	players = synced_players.duplicate(true)
	lobby_updated.emit()


func get_local_lan_ip() -> String:
	var best_192: String = ""
	var best_10: String = ""
	var best_172: String = ""
	var best_other: String = ""

	for addr in IP.get_local_addresses():
		if not _is_valid_ipv4(addr):
			continue
		if addr.begins_with("127.") or addr.begins_with("169.254.") or addr == "0.0.0.0":
			continue
		if addr.begins_with("192.168."):
			if best_192.is_empty():
				best_192 = addr
		elif addr.begins_with("10."):
			if best_10.is_empty():
				best_10 = addr
		elif _is_private_172(addr):
			if best_172.is_empty():
				best_172 = addr
		elif best_other.is_empty():
			best_other = addr

	if not best_192.is_empty():
		return best_192
	if not best_10.is_empty():
		return best_10
	if not best_172.is_empty():
		return best_172
	if not best_other.is_empty():
		return best_other
	return "127.0.0.1"


func _is_valid_ipv4(addr: String) -> bool:
	if ":" in addr:
		return false
	var parts := addr.split(".")
	if parts.size() != 4:
		return false
	for p in parts:
		if not p.is_valid_int():
			return false
		var v := int(p)
		if v < 0 or v > 255:
			return false
	return true


func _is_private_172(addr: String) -> bool:
	if not addr.begins_with("172."):
		return false
	var parts := addr.split(".")
	if parts.size() != 4:
		return false
	var second := int(parts[1])
	return second >= 16 and second <= 31


func save_last_ip(ip_address: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(LAN_CFG_PATH)
	cfg.set_value("lan", "last_ip", ip_address.strip_edges())
	cfg.save(LAN_CFG_PATH)


func load_last_ip() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(LAN_CFG_PATH) == OK:
		return str(cfg.get_value("lan", "last_ip", "")).strip_edges()
	return ""
