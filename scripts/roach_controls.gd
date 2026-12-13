extends RefCounted

const KEYBOARD := "keyboard"
const GAMEPADS := "gamepads"
const PATH := "user://roach_controls.cfg"
const Save := preload("res://scripts/game_save.gd")


static func read_mode() -> String:
	var config := ConfigFile.new()
	if config.load(PATH) == OK and config.get_value("controls", "mode", KEYBOARD) == GAMEPADS:
		return GAMEPADS
	return KEYBOARD


static func save_mode(mode: String) -> Error:
	var config := ConfigFile.new()
	config.set_value("controls", "mode", mode)
	return Save.write(config, PATH)
