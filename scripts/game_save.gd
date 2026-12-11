extends RefCounted

const Chapters := preload("res://scripts/chapter_catalog.gd")
const LAST_CHAPTER_PATH := "user://last_chapter.cfg"
const COLLECTED := "collected"
const CHECKPOINT := "checkpoint"


static func path_for(chapter: StringName) -> String:
	if chapter == Chapters.LOS_APARTMENT:
		return "user://money.cfg"
	return "user://chapter_%s.cfg" % chapter


static func has_saved_game(chapter: StringName) -> bool:
	if not Chapters.uses_story_save(chapter):
		return false
	var save := ConfigFile.new()
	return save.load(path_for(chapter)) == OK and (
		save.has_section(COLLECTED) or save.get_value(CHECKPOINT, "started", false) == true
	)


static func last_played_chapter() -> StringName:
	var index := ConfigFile.new()
	if index.load(LAST_CHAPTER_PATH) == OK:
		var chapter := StringName(str(index.get_value("game", "chapter", "")))
		if has_saved_game(chapter):
			return chapter
	for chapter: StringName in Chapters.CHAPTERS:
		if has_saved_game(chapter):
			return chapter
	return &""


static func remember_chapter(chapter: StringName) -> Error:
	var index := ConfigFile.new()
	index.set_value("game", "chapter", String(chapter))
	return write(index, LAST_CHAPTER_PATH)


static func start_new_game(chapter: StringName) -> Error:
	var save := ConfigFile.new()
	save.set_value(CHECKPOINT, "started", true)
	return write(save, path_for(chapter))


static func write(save: ConfigFile, path: String) -> Error:
	var temporary_path := "%s.%d.tmp" % [path, OS.get_process_id()]
	var result := save.save(temporary_path)
	if result == OK:
		result = DirAccess.rename_absolute(
			ProjectSettings.globalize_path(temporary_path),
			ProjectSettings.globalize_path(path)
		)
	return result
