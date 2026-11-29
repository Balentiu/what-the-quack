extends Control

@onready var start_button: Button = $MenuBox/StartButton
@onready var settings_button: Button = $MenuBox/SettingsButton
@onready var exit_button: Button = $MenuBox/ExitButton
@onready var settings_panel: PanelContainer = $SettingsPanel
@onready var fullscreen_toggle: CheckBox = $SettingsPanel/VBoxContainer/FullScreenToggle
@onready var close_settings_button: Button = $SettingsPanel/VBoxContainer/CloseSettingsButton

func _ready() -> void:
	settings_panel.hide()
	var is_fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen_toggle.button_pressed = is_fullscreen

	start_button.pressed.connect(_on_start_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)
	close_settings_button.pressed.connect(_on_close_settings_pressed)

func _on_start_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/pond_arena.tscn")

func _on_settings_pressed() -> void:
	settings_panel.show()

func _on_close_settings_pressed() -> void:
	settings_panel.hide()

func _on_fullscreen_toggled(pressed: bool) -> void:
	if pressed:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func _on_exit_pressed() -> void:
	get_tree().quit()
