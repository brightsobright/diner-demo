extends Control
## Smoke-test stub for v0.0 title screen. Replaced in Prompt 2.

@onready var heading: Label = $Center/Card/VBox/Heading
@onready var subtitle: Label = $Center/Card/VBox/Subtitle
@onready var play_button: Button = $Center/Card/VBox/PlayButton


func _ready() -> void:
	UIStyle.style_title_label(heading, 58)
	subtitle.add_theme_color_override("font_color", UIStyle.TEXT_DARK)
	UIStyle.style_pill_button(play_button, UIStyle.AMBER)
	UIStyle.bind_button_bounce(play_button)
	play_button.pressed.connect(_on_play_pressed)


func _on_play_pressed() -> void:
	print("Scaffold OK")
