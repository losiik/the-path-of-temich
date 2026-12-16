extends CanvasLayer

const DachaLaunch := preload("res://scripts/dacha_launch.gd")

@export var standalone := false

@onready var _player := $"../Player"
@onready var _wallet := get_node_or_null("../Money")
@onready var _overlay: Control = $Overlay
@onready var _resume_button: Button = %ResumeButton
@onready var _status: Label = %Status

var input_blocked := false


func _ready() -> void:
	get_tree().auto_accept_quit = false
	if _wallet != null:
		_player.restore_checkpoint(_wallet.load_checkpoint())


func _input(event: InputEvent) -> void:
	if not input_blocked and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		if _overlay.visible:
			resume_game()
		else:
			_open_pause()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		if _wallet != null:
			_wallet.save_checkpoint(_player.make_checkpoint())
		get_tree().quit()


func _open_pause() -> void:
	get_tree().paused = true
	_status.hide()
	_overlay.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume_button.grab_focus()


func resume_game() -> void:
	get_tree().auto_accept_quit = false
	_overlay.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = false


func _main_menu_pressed() -> void:
	if standalone:
		var tree := get_tree()
		if DachaLaunch.is_dacha_process():
			if DachaLaunch.open_main_menu():
				tree.quit()
			else:
				_show_error("Не удалось перезапустить главное меню.")
			return
		if tree.change_scene_to_file(GameSession.MAIN_MENU) == OK:
			tree.paused = false
		else:
			_show_error("Не удалось открыть главное меню.")
		return
	if _wallet != null and _wallet.save_checkpoint(_player.make_checkpoint()) != OK:
		_show_error("Не удалось сохранить игру.")
		return
	if GameSession.park_chapter(get_parent()) != OK:
		_show_error("Не удалось открыть главное меню.")


func _show_error(message: String) -> void:
	_status.text = message
	_status.show()
