extends Control

signal back_pressed

const Controls := preload("res://scripts/roach_controls.gd")
const Preset := preload("res://scripts/dacha_preset.gd")

@export var show_dacha_graphics := false
var _preset: Preset

@onready var _keyboard: Button = %Keyboard
@onready var _gamepads: Button = %Gamepads
@onready var _status: Label = %Status


func _ready() -> void:
	if show_dacha_graphics:
		%Graphics.show()
		_preset = Preset.new()
		_preset.name = "Preset"
		%Graphics.add_child(_preset)
		%Graphics.move_child(_preset, 1)
		_preset.quality_changed.connect(_graphics_hint)
		_preset.save_failed.connect(func(): %Graphics.get_node("Hint").text = "Не удалось сохранить настройки.")
	_keyboard.pressed.connect(_choose.bind(Controls.KEYBOARD))
	_gamepads.pressed.connect(_choose.bind(Controls.GAMEPADS))
	%Back.pressed.connect(back_pressed.emit)
	Input.joy_connection_changed.connect(_refresh_devices)


func open() -> void:
	show()
	_refresh()
	if _preset:
		_preset.select(Preset.read_quality())
		_graphics_hint(_preset.selected)
		_preset.grab_focus()
		return
	var selected := _gamepads if _gamepads.button_pressed else _keyboard
	selected.grab_focus()


func _graphics_hint(index: int) -> void:
	%Graphics.get_node("Hint").text = ("До 60 кадров/с, без теней и объёмной травы"
			if index == Preset.Quality.MINIMAL else "Применится при входе в главу")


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
