extends Control

const Save := preload("res://scripts/game_save.gd")

@onready var _start_button: Button = %StartButton
@onready var _continue_button: Button = %ContinueButton
@onready var _status: Label = %Status
@onready var _confirm_restart: ConfirmationDialog = %ConfirmRestart

var _restart := false


func _ready() -> void:
	get_tree().auto_accept_quit = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_confirm_restart.get_cancel_button().text = "Отмена"
	_confirm_restart.confirmed.connect(_load_game.bind(true))
	set_process(false)
	_update_buttons(false)
	var initial_focus := _start_button if _continue_button.disabled else _continue_button
	initial_focus.grab_focus()


func _start_pressed() -> void:
	if FileAccess.file_exists(Save.PATH):
		_confirm_restart.popup_centered()
	else:
		_load_game(true)


func _continue_pressed() -> void:
	if Save.has_saved_game():
		_load_game(false)
	else:
		_show_error("Сохранение недоступно.")


func _quit_pressed() -> void:
	get_tree().quit()


func _load_game(restart: bool) -> void:
	if is_processing():
		return
	_restart = restart
	if GameSession.apartment_scene != null or (not restart and GameSession.has_parked_game()):
		_enter_apartment()
		return
	var result := ResourceLoader.load_threaded_request(GameSession.APARTMENT, "PackedScene")
	if result != OK:
		_show_error("Не удалось загрузить игру.")
		return
	_status.text = "Загрузка…"
	_update_buttons(true)
	set_process(true)


func _process(_delta: float) -> void:
	var status := ResourceLoader.load_threaded_get_status(GameSession.APARTMENT)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	set_process(false)
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		_show_error("Не удалось загрузить игру.")
		return
	var apartment := ResourceLoader.load_threaded_get(GameSession.APARTMENT) as PackedScene
	if apartment == null or not apartment.can_instantiate():
		_show_error("Не удалось открыть квартиру.")
		return
	GameSession.apartment_scene = apartment
	_enter_apartment()


func _enter_apartment() -> void:
	if _restart and Save.start_new_game() != OK:
		_show_error("Не удалось записать сохранение.")
		return
	if GameSession.open_apartment(_restart) != OK:
		_show_error("Не удалось открыть квартиру.")


func _show_error(message: String) -> void:
	_status.text = message
	_update_buttons(false)


func _update_buttons(loading: bool) -> void:
	_start_button.disabled = loading
	_continue_button.disabled = loading or not Save.has_saved_game()
