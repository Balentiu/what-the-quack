extends CanvasLayer

@onready var continue_button: Button = $PauseBox/ContinueButton
@onready var settings_button: Button = $PauseBox/SettingsButton
@onready var exit_button: Button = $PauseBox/ExitButton
@onready var settings_panel: PanelContainer = $SettingsPanel
@onready var fullscreen_toggle: CheckBox = $SettingsPanel/VBoxContainer/FullScreenToggle
@onready var close_settings_button: Button = $SettingsPanel/VBoxContainer/CloseSettingsButton

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	settings_panel.hide()

	fullscreen_toggle.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN

	continue_button.pressed.connect(_on_continue_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)
	close_settings_button.pressed.connect(_on_close_settings_pressed)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		# Nu deschide pauza dacă jocul este deja în Game Over
		if get_tree().paused and not visible:
			return

		if visible:
			_on_continue_pressed()
		else:
			_open_pause()

		get_viewport().set_input_as_handled()

func _open_pause() -> void:
	settings_panel.hide()
	fullscreen_toggle.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	show()
	get_tree().paused = true

func _on_continue_pressed() -> void:
	settings_panel.hide()
	hide()
	get_tree().paused = false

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
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
