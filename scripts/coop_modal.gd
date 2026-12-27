extends Control
## Warm parchment Co-op LAN modal for hosting or joining a 2-player shift on port 7777.

signal closed
signal sfx_requested(key: String)

const BOLD_FONT_PATH: String = "res://assets/fonts/fredoka_bold.ttf"
const SEMIBOLD_FONT_PATH: String = "res://assets/fonts/fredoka_semibold.ttf"

@onready var backdrop: ColorRect = $Backdrop
@onready var modal_card: PanelContainer = $Center/ModalCard
@onready var title_label: Label = $Center/ModalCard/VBox/HeaderBar/TitleLabel
@onready var port_pill: PanelContainer = $Center/ModalCard/VBox/HeaderBar/PortPill
@onready var port_label: Label = $Center/ModalCard/VBox/HeaderBar/PortPill/PortLabel
@onready var close_button: Button = $Center/ModalCard/VBox/HeaderBar/CloseButton
@onready var hint_label: Label = $Center/ModalCard/VBox/HintLabel

@onready var host_card: PanelContainer = $Center/ModalCard/VBox/Columns/HostCard
@onready var host_heading: Label = $Center/ModalCard/VBox/Columns/HostCard/HostVBox/HostHeading
@onready var ip_box: PanelContainer = $Center/ModalCard/VBox/Columns/HostCard/HostVBox/IpRow/IpBox
@onready var ip_value_label: Label = $Center/ModalCard/VBox/Columns/HostCard/HostVBox/IpRow/IpBox/IpValueLabel
@onready var copy_ip_button: Button = $Center/ModalCard/VBox/Columns/HostCard/HostVBox/IpRow/CopyIpButton
@onready var chef1_pill: PanelContainer = $Center/ModalCard/VBox/Columns/HostCard/HostVBox/SlotsRow/Chef1Pill
@onready var chef1_label: Label = $Center/ModalCard/VBox/Columns/HostCard/HostVBox/SlotsRow/Chef1Pill/Chef1Label
@onready var chef2_pill: PanelContainer = $Center/ModalCard/VBox/Columns/HostCard/HostVBox/SlotsRow/Chef2Pill
@onready var chef2_label: Label = $Center/ModalCard/VBox/Columns/HostCard/HostVBox/SlotsRow/Chef2Pill/Chef2Label
@onready var host_toggle_button: Button = $Center/ModalCard/VBox/Columns/HostCard/HostVBox/HostActionsRow/HostToggleButton
@onready var start_shift_button: Button = $Center/ModalCard/VBox/Columns/HostCard/HostVBox/HostActionsRow/StartShiftButton

@onready var join_card: PanelContainer = $Center/ModalCard/VBox/Columns/JoinCard
@onready var join_heading: Label = $Center/ModalCard/VBox/Columns/JoinCard/JoinVBox/JoinHeading
@onready var ip_input_label: Label = $Center/ModalCard/VBox/Columns/JoinCard/JoinVBox/IpInputLabel
@onready var ip_line_edit: LineEdit = $Center/ModalCard/VBox/Columns/JoinCard/JoinVBox/IpLineEdit
@onready var connect_button: Button = $Center/ModalCard/VBox/Columns/JoinCard/JoinVBox/ConnectButton
@onready var join_status_label: Label = $Center/ModalCard/VBox/Columns/JoinCard/JoinVBox/JoinStatusLabel

var _is_open: bool = false
var _anim_tween: Tween
var _bold_font: Font
var _semibold_font: Font
var _local_ip: String = "127.0.0.1"
var _is_connecting: bool = false


func _ready() -> void:
	visible = false
	_bold_font = load(BOLD_FONT_PATH) as Font
	_semibold_font = load(SEMIBOLD_FONT_PATH) as Font

	_apply_styles()

	close_button.pressed.connect(close_modal)
	backdrop.gui_input.connect(_on_backdrop_gui_input)
	copy_ip_button.pressed.connect(_on_copy_ip_pressed)
	host_toggle_button.pressed.connect(_on_host_toggle_pressed)
	start_shift_button.pressed.connect(_on_start_shift_pressed)
	connect_button.pressed.connect(_on_connect_pressed)
	ip_line_edit.text_submitted.connect(func(_t: String) -> void: _on_connect_pressed())

	Net.lobby_updated.connect(_refresh_lobby_ui)
	Net.connection_succeeded.connect(_on_net_connected)
	Net.connection_failed.connect(_on_net_failed)
	Net.host_disconnected.connect(_on_net_host_disconnected)
	Net.peer_left.connect(_on_net_peer_left)


func _exit_tree() -> void:
	if Net.lobby_updated.is_connected(_refresh_lobby_ui):
		Net.lobby_updated.disconnect(_refresh_lobby_ui)
	if Net.connection_succeeded.is_connected(_on_net_connected):
		Net.connection_succeeded.disconnect(_on_net_connected)
	if Net.connection_failed.is_connected(_on_net_failed):
		Net.connection_failed.disconnect(_on_net_failed)
	if Net.host_disconnected.is_connected(_on_net_host_disconnected):
		Net.host_disconnected.disconnect(_on_net_host_disconnected)
	if Net.peer_left.is_connected(_on_net_peer_left):
		Net.peer_left.disconnect(_on_net_peer_left)


func _unhandled_input(event: InputEvent) -> void:
	if _is_open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_modal()


func _apply_styles() -> void:
	UIStyle.style_title_label(title_label, 38)
	title_label.add_theme_color_override("font_color", UIStyle.AMBER)
	title_label.add_theme_constant_override("outline_size", 7)
	title_label.add_theme_constant_override("shadow_offset_y", 3)

	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = UIStyle.INK
	pill_style.border_color = UIStyle.TEAL
	pill_style.set_border_width_all(2)
	pill_style.set_corner_radius_all(10)
	pill_style.content_margin_left = 14.0
	pill_style.content_margin_top = 8.0
	pill_style.content_margin_right = 14.0
	pill_style.content_margin_bottom = 8.0
	port_pill.add_theme_stylebox_override("panel", pill_style)
	if _semibold_font != null:
		port_label.add_theme_font_override("font", _semibold_font)
	port_label.add_theme_font_size_override("font_size", 15)
	port_label.add_theme_color_override("font_color", UIStyle.LIME)

	hint_label.add_theme_color_override("font_color", UIStyle.TEXT_DARK)
	hint_label.add_theme_font_size_override("font_size", 17)

	# Sub-cards inside modal
	var sub_card := StyleBoxFlat.new()
	sub_card.bg_color = Color("FFF7EB")
	sub_card.border_color = Color(UIStyle.INK.r, UIStyle.INK.g, UIStyle.INK.b, 0.85)
	sub_card.set_border_width_all(3)
	sub_card.border_width_bottom = 6
	sub_card.set_corner_radius_all(14)
	sub_card.content_margin_left = 20.0
	sub_card.content_margin_top = 18.0
	sub_card.content_margin_right = 20.0
	sub_card.content_margin_bottom = 18.0
	host_card.add_theme_stylebox_override("panel", sub_card)
	join_card.add_theme_stylebox_override("panel", sub_card.duplicate())

	# Headings
	for h in [host_heading, join_heading]:
		if _bold_font != null:
			h.add_theme_font_override("font", _bold_font)
		h.add_theme_font_size_override("font_size", 24)
		h.add_theme_color_override("font_color", UIStyle.INK)

	# Host IP display box
	var ip_style := StyleBoxFlat.new()
	ip_style.bg_color = Color("2A1E1C")
	ip_style.border_color = UIStyle.AMBER
	ip_style.set_border_width_all(3)
	ip_style.set_corner_radius_all(12)
	ip_style.content_margin_left = 14.0
	ip_style.content_margin_top = 12.0
	ip_style.content_margin_right = 14.0
	ip_style.content_margin_bottom = 12.0
	ip_box.add_theme_stylebox_override("panel", ip_style)
	if _bold_font != null:
		ip_value_label.add_theme_font_override("font", _bold_font)
	ip_value_label.add_theme_font_size_override("font_size", 26)
	ip_value_label.add_theme_color_override("font_color", Color("FFE2A8"))

	# Join IP LineEdit styling
	var edit_normal := StyleBoxFlat.new()
	edit_normal.bg_color = Color("FFFFFF")
	edit_normal.border_color = UIStyle.INK
	edit_normal.set_border_width_all(3)
	edit_normal.set_corner_radius_all(12)
	edit_normal.content_margin_left = 16.0
	edit_normal.content_margin_top = 12.0
	edit_normal.content_margin_right = 16.0
	edit_normal.content_margin_bottom = 12.0
	var edit_focus := edit_normal.duplicate() as StyleBoxFlat
	edit_focus.border_color = UIStyle.TEAL
	ip_line_edit.add_theme_stylebox_override("normal", edit_normal)
	ip_line_edit.add_theme_stylebox_override("focus", edit_focus)
	if _bold_font != null:
		ip_line_edit.add_theme_font_override("font", _bold_font)
	ip_line_edit.add_theme_font_size_override("font_size", 24)
	ip_line_edit.add_theme_color_override("font_color", UIStyle.INK)
	ip_line_edit.add_theme_color_override("font_placeholder_color", Color("9C867B"))
	ip_line_edit.add_theme_color_override("caret_color", UIStyle.AMBER)

	if _semibold_font != null:
		ip_input_label.add_theme_font_override("font", _semibold_font)
		join_status_label.add_theme_font_override("font", _semibold_font)
		chef1_label.add_theme_font_override("font", _semibold_font)
		chef2_label.add_theme_font_override("font", _semibold_font)
	ip_input_label.add_theme_font_size_override("font_size", 16)
	ip_input_label.add_theme_color_override("font_color", UIStyle.TEXT_DARK)
	join_status_label.add_theme_font_size_override("font_size", 16)
	join_status_label.add_theme_color_override("font_color", UIStyle.TEXT_DARK)

	# Chunky buttons
	UIStyle.style_pill_button(close_button, UIStyle.CHERRY)
	close_button.add_theme_font_size_override("font_size", 22)
	UIStyle.bind_button_bounce(close_button)

	UIStyle.style_pill_button(copy_ip_button, UIStyle.TEAL)
	copy_ip_button.add_theme_font_size_override("font_size", 22)
	UIStyle.bind_button_bounce(copy_ip_button)

	UIStyle.style_pill_button(host_toggle_button, UIStyle.AMBER)
	host_toggle_button.add_theme_font_size_override("font_size", 22)
	UIStyle.bind_button_bounce(host_toggle_button)

	UIStyle.style_pill_button(start_shift_button, Color("3AA76D"))
	start_shift_button.add_theme_font_size_override("font_size", 23)
	UIStyle.bind_button_bounce(start_shift_button)

	UIStyle.style_pill_button(connect_button, UIStyle.TEAL)
	connect_button.add_theme_font_size_override("font_size", 24)
	UIStyle.bind_button_bounce(connect_button)


func open_modal() -> void:
	if _is_open:
		return
	_is_open = true
	_is_connecting = false

	_local_ip = Net.get_local_lan_ip()
	ip_value_label.text = _local_ip
	copy_ip_button.text = "COPY"

	var saved_ip := Net.load_last_ip()
	if not saved_ip.is_empty():
		ip_line_edit.text = saved_ip
	elif ip_line_edit.text.is_empty():
		ip_line_edit.placeholder_text = _local_ip

	join_status_label.text = "Enter the IP shown on the Host device."
	join_status_label.add_theme_color_override("font_color", UIStyle.TEXT_DARK)
	_refresh_lobby_ui()

	if _anim_tween != null and _anim_tween.is_running():
		_anim_tween.kill()
	modulate.a = 0.0
	visible = true

	await get_tree().process_frame
	if not _is_open:
		return
	modal_card.pivot_offset = modal_card.size * 0.5
	modal_card.scale = Vector2(0.92, 0.92)
	_anim_tween = create_tween()
	_anim_tween.set_parallel(true)
	_anim_tween.tween_property(self, "modulate:a", 1.0, 0.16).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(modal_card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close_modal() -> void:
	if not _is_open:
		return
	_is_open = false
	_is_connecting = false
	if Net.mode == Net.Mode.HOST or Net.mode == Net.Mode.CLIENT:
		Net.disconnect_session()

	if _anim_tween != null and _anim_tween.is_running():
		_anim_tween.kill()
	modal_card.pivot_offset = modal_card.size * 0.5
	_anim_tween = create_tween()
	_anim_tween.set_parallel(true)
	_anim_tween.tween_property(self, "modulate:a", 0.0, 0.14).set_ease(Tween.EASE_IN)
	_anim_tween.tween_property(modal_card, "scale", Vector2(0.95, 0.95), 0.14).set_ease(Tween.EASE_IN)
	_anim_tween.chain().tween_callback(func() -> void:
		visible = false
		closed.emit()
	)


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close_modal()


func _on_copy_ip_pressed() -> void:
	sfx_requested.emit("ui_click")
	DisplayServer.clipboard_set(_local_ip)
	copy_ip_button.text = "COPIED!"
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if is_instance_valid(copy_ip_button):
			copy_ip_button.text = "COPY"
	)


func _on_host_toggle_pressed() -> void:
	if Net.mode == Net.Mode.HOST:
		sfx_requested.emit("ui_back")
		Net.disconnect_session()
	else:
		sfx_requested.emit("ui_confirm")
		_is_connecting = false
		var err := Net.host_lan()
		if err == OK:
			_local_ip = Net.get_local_lan_ip()
			ip_value_label.text = _local_ip
	_refresh_lobby_ui()


func _on_start_shift_pressed() -> void:
	if Net.mode != Net.Mode.HOST:
		return
	sfx_requested.emit("ui_confirm")
	start_shift_button.disabled = true
	Net.start_coop_shift()


func _on_connect_pressed() -> void:
	if _is_connecting or Net.mode == Net.Mode.CLIENT:
		sfx_requested.emit("ui_back")
		_is_connecting = false
		Net.disconnect_session()
		join_status_label.text = "Disconnected."
		join_status_label.add_theme_color_override("font_color", UIStyle.TEXT_DARK)
		_refresh_lobby_ui()
		return

	var target_ip := ip_line_edit.text.strip_edges()
	if target_ip.is_empty():
		sfx_requested.emit("ui_error")
		join_status_label.text = "Please type the Host IP address first."
		join_status_label.add_theme_color_override("font_color", UIStyle.CHERRY)
		return

	sfx_requested.emit("ui_confirm")
	_is_connecting = true
	join_status_label.text = "Connecting to %s:%d..." % [target_ip, Net.DEFAULT_PORT]
	join_status_label.add_theme_color_override("font_color", UIStyle.AMBER)
	Net.join_lan(target_ip)
	_refresh_lobby_ui()


func _on_net_connected() -> void:
	_is_connecting = false
	sfx_requested.emit("customer_arrive")
	join_status_label.text = "Connected as Chef 2! Waiting for Host to press START SHIFT..."
	join_status_label.add_theme_color_override("font_color", Color("1B7F6E"))
	_refresh_lobby_ui()


func _on_net_failed(reason: String) -> void:
	_is_connecting = false
	sfx_requested.emit("ui_error")
	join_status_label.text = reason
	join_status_label.add_theme_color_override("font_color", UIStyle.CHERRY)
	_refresh_lobby_ui()


func _on_net_host_disconnected(reason: String) -> void:
	_is_connecting = false
	if _is_open:
		sfx_requested.emit("ui_error")
		join_status_label.text = reason
		join_status_label.add_theme_color_override("font_color", UIStyle.CHERRY)
		_refresh_lobby_ui()


func _on_net_peer_left(_peer_id: int, notice: String) -> void:
	if _is_open:
		sfx_requested.emit("ui_back")
		join_status_label.text = notice
		join_status_label.add_theme_color_override("font_color", UIStyle.AMBER)
		_refresh_lobby_ui()


func _refresh_lobby_ui() -> void:
	if not is_node_ready():
		return

	var hosting := (Net.mode == Net.Mode.HOST)
	var client := (Net.mode == Net.Mode.CLIENT)
	var has_p2 := Net.get_player_count() >= 2

	host_toggle_button.text = "STOP HOST" if hosting else "HOST LOBBY"
	host_toggle_button.disabled = client
	start_shift_button.disabled = not hosting
	start_shift_button.text = "START (2P)" if has_p2 else "START (1P)"

	ip_line_edit.editable = not hosting and not client
	connect_button.disabled = hosting
	connect_button.text = "CANCEL" if (client or _is_connecting) else "CONNECT"

	if hosting or (client and Net.get_player_count() >= 1):
		_style_slot_pill(chef1_pill, chef1_label, "CHEF 1 • READY", UIStyle.AMBER, UIStyle.TEXT_LIGHT)
	else:
		_style_slot_pill(chef1_pill, chef1_label, "CHEF 1 • OFFLINE", Color("DDD0BE"), UIStyle.TEXT_DARK)

	if has_p2:
		_style_slot_pill(chef2_pill, chef2_label, "CHEF 2 • JOINED!", UIStyle.TEAL, UIStyle.TEXT_LIGHT)
	elif hosting:
		_style_slot_pill(chef2_pill, chef2_label, "CHEF 2 • WAITING...", Color("E8D7C3"), UIStyle.TEXT_DARK)
	else:
		_style_slot_pill(chef2_pill, chef2_label, "CHEF 2 • OPEN", Color("DDD0BE"), UIStyle.TEXT_DARK)


func _style_slot_pill(pill: PanelContainer, lbl: Label, text: String, bg: Color, fg: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = UIStyle.INK
	box.set_border_width_all(2)
	box.border_width_bottom = 4
	box.set_corner_radius_all(10)
	box.content_margin_left = 10.0
	box.content_margin_top = 10.0
	box.content_margin_right = 10.0
	box.content_margin_bottom = 10.0
	pill.add_theme_stylebox_override("panel", box)
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", fg)
