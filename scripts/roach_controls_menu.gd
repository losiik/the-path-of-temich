extends Control

signal back_pressed

const Controls := preload("res://scripts/roach_controls.gd")

@onready var _keyboard: Button = %Keyboard
@onready var _gamepads: Button = %Gamepads
@onready var _status: Label = %Status


func _ready() -> void:
	_keyboard.pressed.connect(_choose.bind(Controls.KEYBOARD))
	_gamepads.pressed.connect(_choose.bind(Controls.GAMEPADS))
	%Back.pressed.connect(back_pressed.emit)
	Input.joy_connection_changed.connect(_refresh_devices)


func open() -> void:
	show()
	_refresh()
	var selected := _gamepads if _gamepads.button_pressed else _keyboard
	selected.grab_focus()


func _choose(mode: String) -> void:
	if Controls.save_mode(mode) == OK:
		_refresh()
	else:
		_refresh()
		_status.text = "Не удалось сохранить настройки."


func _refresh_devices(_device: int, _connected: bool) -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	var gamepads := Controls.read_mode() == Controls.GAMEPADS
	_keyboard.set_pressed_no_signal(not gamepads)
	_gamepads.set_pressed_no_signal(gamepads)
	if gamepads:
		_status.text = "Подключено геймпадов: %d / 2" % mini(2, Input.get_connected_joypads().size())
	else:
		_status.text = "Тёмыч: WASD и пробел   ·   Лёха: стрелки и Enter"