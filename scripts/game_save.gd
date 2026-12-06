extends RefCounted

const PATH := "user://money.cfg"
const COLLECTED := "collected"
const CHECKPOINT := "checkpoint"


static func has_saved_game() -> bool:
	var save := ConfigFile.new()
	return save.load(PATH) == OK and (
		save.has_section(COLLECTED) or save.get_value(CHECKPOINT, "started", false) == true
	)


static func start_new_game() -> Error:
	var save := ConfigFile.new()
	save.set_value(CHECKPOINT, "started", true)
	return write(save, PATH)


static func write(save: ConfigFile, path: String) -> Error:
	var temporary_path := "%s.%d.tmp" % [path, OS.get_process_id()]
	var result := save.save(temporary_path)
	if result == OK:
		result = DirAccess.rename_absolute(
			ProjectSettings.globalize_path(temporary_path),
			ProjectSettings.globalize_path(path)
		)
	return result
