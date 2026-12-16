extends Control

const Chapters := preload("res://scripts/chapter_catalog.gd")
const Save := preload("res://scripts/game_save.gd")
const DachaPreset := preload("res://scripts/dacha_preset.gd")
const DachaLaunch := preload("res://scripts/dacha_launch.gd")

@onready var _start_button: Button = %StartButton
@onready var _continue_button: Button = %ContinueButton
@onready var _chapters_button: Button = %ChaptersButton
@onready var _settings_button: Button = %SettingsButton
@onready var _status: Label = %Status
@onready var _confirm_restart: ConfirmationDialog = %ConfirmRestart
@onready var _chapter_picker := $ChapterPicker
@onready var _controls_menu := $RoachControls

var _pending_chapter: StringName
var _pending_path: String
var _parallel_scenes: Array[String] = []
var _restart := false


func _ready() -> void:
	get_tree().auto_accept_quit = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_confirm_restart.get_cancel_button().text = "Отмена"
	_confirm_restart.confirmed.connect(_load_chapter.bind(Chapters.FIRST_CHAPTER, true))
	_confirm_restart.canceled.connect(_start_button.grab_focus)
	_chapter_picker.chapter_selected.connect(_load_chapter.bind(false))
	_chapter_picker.back_pressed.connect(_close_chapter_picker)
	_controls_menu.back_pressed.connect(_close_settings)
	set_process(false)
	_update_buttons(false)
	var initial_focus := _start_button if _continue_button.disabled else _continue_button
	initial_focus.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if is_processing() or not event.is_action_pressed(&"ui_cancel"):
		return
	if _controls_menu.visible:
		_close_settings()
		get_viewport().set_input_as_handled()
	elif _chapter_picker.visible:
		_close_chapter_picker()
		get_viewport().set_input_as_handled()


func _start_pressed() -> void:
	if FileAccess.file_exists(Save.path_for(Chapters.FIRST_CHAPTER)):
		_confirm_restart.popup_centered()
		_confirm_restart.get_cancel_button().grab_focus()
	else:
		_load_chapter(Chapters.FIRST_CHAPTER, true)


func _continue_pressed() -> void:
	var chapter := Save.last_played_chapter()
	if chapter != &"":
		_load_chapter(chapter, false)
	else:
		_show_error("Сохранение недоступно.")


func _chapters_pressed() -> void:
	_status.text = ""
	$MenuLayout.hide()
	_chapter_picker.show()
	_chapter_picker.focus_first_card()


func _close_chapter_picker() -> void:
	_chapter_picker.hide()
	_chapter_picker.set_status("")
	$MenuLayout.show()
	_chapters_button.grab_focus()


func _open_settings() -> void:
	$MenuLayout.hide()
	_controls_menu.open()


func _close_settings() -> void:
	_controls_menu.hide()
	$MenuLayout.show()
	_settings_button.grab_focus()


func _quit_pressed() -> void:
	get_tree().quit()


func _load_chapter(chapter: StringName, restart: bool) -> void:
	if is_processing():
		return
	_pending_chapter = chapter
	_pending_path = Chapters.CHAPTERS[chapter]["scene_path"]
	if chapter == Chapters.DACHA and DachaLaunch.needs_opengl(DachaPreset.read_quality()):
		_set_status("Запуск «Дачи» через OpenGL…")
		_update_buttons(true)
		if DachaLaunch.open_dacha(_pending_path):
			get_tree().quit()
		else:
			_show_error("Не удалось запустить «Дачу» через OpenGL.")
		return
	_restart = restart
	if Chapters.uses_story_save(chapter) and not restart and GameSession.has_parked_chapter(chapter):
		_enter_chapter(null)
		return
	# Avoid concurrent uploads of the yard, grove and player on shared GPU memory.
	if chapter != Chapters.DACHA or DachaPreset.read_quality() != DachaPreset.Quality.MINIMAL:
		for path: String in Chapters.CHAPTERS[chapter].get("parallel_scenes", []):
			if ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
				_parallel_scenes.append(path)
	var result := ResourceLoader.load_threaded_request(_pending_path, "PackedScene")
	if result != OK:
		_finish_parallel_loads()
		_show_error("Не удалось загрузить главу.")
		return
	_set_status("Загрузка…")
	_update_buttons(true)
	set_process(true)


func _process(_delta: float) -> void:
	var status := ResourceLoader.load_threaded_get_status(_pending_path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	set_process(false)
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		_finish_parallel_loads()
		_show_error("Не удалось загрузить главу.")
		return
	var chapter_scene := ResourceLoader.load_threaded_get(_pending_path) as PackedScene
	if chapter_scene == null or not chapter_scene.can_instantiate():
		_finish_parallel_loads()
		_show_error("Не удалось открыть главу.")
		return
	_enter_chapter(chapter_scene)
	_finish_parallel_loads()


func _finish_parallel_loads() -> void:
	# Match every accepted request with a get so it cannot pin the chapter in memory.
	for path in _parallel_scenes:
		ResourceLoader.load_threaded_get(path)
	_parallel_scenes.clear()


func _enter_chapter(chapter_scene: PackedScene) -> void:
	if not Chapters.uses_story_save(_pending_chapter):
		if get_tree().change_scene_to_packed(chapter_scene) != OK:
			_show_error("Не удалось открыть главу.")
		return
	if _restart or not Save.has_saved_game(_pending_chapter):
		if Save.start_new_game(_pending_chapter) != OK:
			_show_error("Не удалось записать сохранение.")
			return
	if GameSession.open_chapter(_pending_chapter, chapter_scene, _restart) != OK:
		_show_error("Не удалось открыть главу.")
	elif Save.remember_chapter(_pending_chapter) != OK:
		push_warning("Could not remember the last played chapter.")


func _set_status(message: String) -> void:
	if _chapter_picker.visible:
		_chapter_picker.set_status(message)
	else:
		_status.text = message


func _show_error(message: String) -> void:
	_set_status(message)
	_update_buttons(false)
	if _chapter_picker.visible:
		_chapter_picker.focus_first_card()
	else:
		_start_button.grab_focus()


func _update_buttons(loading: bool) -> void:
	_start_button.disabled = loading
	_continue_button.disabled = loading or Save.last_played_chapter() == &""
	_chapters_button.disabled = loading
	_settings_button.disabled = loading
	_chapter_picker.set_loading(loading)
