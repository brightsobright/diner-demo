extends Control
## Styled, scrollable Credits modal populated dynamically from res://data/credits.json.

signal closed

const CREDITS_JSON_PATH: String = "res://data/credits.json"
const BOLD_FONT_PATH: String = "res://assets/fonts/fredoka_bold.ttf"
const SEMIBOLD_FONT_PATH: String = "res://assets/fonts/fredoka_semibold.ttf"

@onready var backdrop: ColorRect = $Backdrop
@onready var modal_card: PanelContainer = $Center/ModalCard
@onready var title_label: Label = $Center/ModalCard/VBox/HeaderBar/TitleLabel
@onready var subtitle_label: Label = $Center/ModalCard/VBox/SubtitleLabel
@onready var close_button: Button = $Center/ModalCard/VBox/HeaderBar/CloseButton
@onready var scroll_container: ScrollContainer = $Center/ModalCard/VBox/ScrollContainer
@onready var entries_list: VBoxContainer = $Center/ModalCard/VBox/ScrollContainer/EntriesList

var _is_open: bool = false
var _anim_tween: Tween
var _bold_font: Font
var _semibold_font: Font


func _ready() -> void:
	visible = false
	_bold_font = load(BOLD_FONT_PATH) as Font
	_semibold_font = load(SEMIBOLD_FONT_PATH) as Font

	UIStyle.style_title_label(title_label, 38)
	title_label.add_theme_color_override("font_color", UIStyle.AMBER)
	title_label.add_theme_constant_override("outline_size", 7)
	title_label.add_theme_constant_override("shadow_offset_y", 3)

	subtitle_label.add_theme_color_override("font_color", UIStyle.TEXT_DARK)

	UIStyle.style_pill_button(close_button, UIStyle.CHERRY)
	UIStyle.bind_button_bounce(close_button)
	close_button.pressed.connect(close_modal)
	backdrop.gui_input.connect(_on_backdrop_gui_input)

	_populate_credits()


func _unhandled_input(event: InputEvent) -> void:
	if _is_open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_modal()


func open_modal() -> void:
	if _is_open:
		return
	_is_open = true
	if _anim_tween != null and _anim_tween.is_running():
		_anim_tween.kill()

	modulate.a = 0.0
	visible = true
	scroll_container.scroll_vertical = 0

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


func _populate_credits() -> void:
	for child in entries_list.get_children():
		child.queue_free()

	if not FileAccess.file_exists(CREDITS_JSON_PATH):
		_add_error_notice("Credits file not found: %s" % CREDITS_JSON_PATH)
		return

	var raw := FileAccess.get_file_as_string(CREDITS_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("entries"):
		_add_error_notice("Unable to parse credits data.")
		return

	var entries: Array = parsed["entries"]
	for item in entries:
		if typeof(item) == TYPE_DICTIONARY:
			entries_list.add_child(_build_entry_card(item))


func _build_entry_card(entry: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color("FFF7EB")
	card_style.border_color = Color(UIStyle.INK.r, UIStyle.INK.g, UIStyle.INK.b, 0.85)
	card_style.set_border_width_all(2)
	card_style.border_width_bottom = 4
	card_style.set_corner_radius_all(12)
	card_style.content_margin_left = 18.0
	card_style.content_margin_top = 14.0
	card_style.content_margin_right = 18.0
	card_style.content_margin_bottom = 14.0
	card.add_theme_stylebox_override("panel", card_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	# Header row: pack name + category/status badge
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	vbox.add_child(top_row)

	var name_label := Label.new()
	name_label.text = str(entry.get("name", "Unknown Asset"))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _bold_font != null:
		name_label.add_theme_font_override("font", _bold_font)
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.add_theme_color_override("font_color", UIStyle.INK)
	top_row.add_child(name_label)

	var category_text := str(entry.get("category", ""))
	if not category_text.is_empty():
		top_row.add_child(_make_badge(category_text, Color("6B514B")))

	var status_text := str(entry.get("status", "Active"))
	top_row.add_child(_make_badge(status_text, _badge_color_for_status(status_text)))

	# Creator & License
	var creator := str(entry.get("creator", "[TODO: confirm source & license]"))
	var license_str := str(entry.get("license", "[TODO: confirm source & license]"))
	var meta_label := Label.new()
	meta_label.text = "Creator: %s   •   License: %s" % [creator, license_str]
	meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _semibold_font != null:
		meta_label.add_theme_font_override("font", _semibold_font)
	meta_label.add_theme_font_size_override("font_size", 16)
	meta_label.add_theme_color_override("font_color", UIStyle.TEXT_DARK)
	vbox.add_child(meta_label)

	# Local path & notes
	var local_path := str(entry.get("local_path", ""))
	var notes := str(entry.get("notes", ""))
	var details := ""
	if not local_path.is_empty():
		details = local_path
	if not notes.is_empty():
		details = notes if details.is_empty() else "%s — %s" % [details, notes]
	if not details.is_empty():
		var notes_label := Label.new()
		notes_label.text = details
		notes_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		notes_label.add_theme_font_size_override("font_size", 15)
		notes_label.add_theme_color_override("font_color", Color("6B514B"))
		vbox.add_child(notes_label)

	# Clickable & selectable Source URL
	var url_label := RichTextLabel.new()
	url_label.bbcode_enabled = true
	url_label.fit_content = true
	url_label.scroll_active = false
	url_label.selection_enabled = true
	url_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	url_label.add_theme_font_size_override("normal_font_size", 16)
	url_label.add_theme_color_override("default_color", UIStyle.TEXT_DARK)

	var source_url := str(entry.get("source_url", "")).strip_edges()
	if source_url.begins_with("http://") or source_url.begins_with("https://"):
		url_label.text = "Source: [color=#1A7F75][url=%s][u]%s[/u][/url][/color]" % [source_url, source_url]
		url_label.meta_clicked.connect(_on_url_clicked)
	else:
		url_label.text = "Source: [color=#C23545][TODO: confirm source & license][/color]"
	vbox.add_child(url_label)

	return card


func _make_badge(text: String, bg: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = UIStyle.INK
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10.0
	style.content_margin_top = 4.0
	style.content_margin_right = 10.0
	style.content_margin_bottom = 4.0
	pill.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.text = text
	if _semibold_font != null:
		lbl.add_theme_font_override("font", _semibold_font)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", UIStyle.TEXT_LIGHT)
	pill.add_child(lbl)
	return pill


func _badge_color_for_status(status_text: String) -> Color:
	var lower := status_text.to_lower()
	if "todo" in lower or "unverified" in lower:
		return UIStyle.CHERRY
	if "unused" in lower or "ignored" in lower:
		return Color("8B7366")
	return UIStyle.TEAL


func _on_url_clicked(meta: Variant) -> void:
	var url := str(meta).strip_edges()
	if url.begins_with("http://") or url.begins_with("https://"):
		OS.shell_open(url)


func _add_error_notice(msg: String) -> void:
	var lbl := Label.new()
	lbl.text = msg
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_color_override("font_color", UIStyle.CHERRY)
	entries_list.add_child(lbl)
