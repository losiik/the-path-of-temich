extends Node

const Chapters := preload("res://scripts/chapter_catalog.gd")
const MAIN_MENU := "res://scenes/main_menu.tscn"

var active_chapter: StringName = Chapters.FIRST_CHAPTER
var _parked_scene: Node
var _parked_chapter: StringName


func has_parked_chapter(chapter: StringName) -> bool:
	return is_instance_valid(_parked_scene) and _parked_chapter == chapter


func open_chapter(chapter: StringName, scene: PackedScene, restart: bool) -> Error:
	var tree := get_tree()
	if not restart and has_parked_chapter(chapter):
		var menu := tree.current_scene
		menu.queue_free()
		tree.current_scene = null
		tree.root.remove_child(menu)
		active_chapter = chapter
		tree.root.add_child(_parked_scene)
		tree.current_scene = _parked_scene
		_parked_scene.get_node("PauseMenu").resume_game()
		_parked_scene = null
		return OK
	if scene == null:
		return ERR_CANT_OPEN
	var result := tree.change_scene_to_packed(scene)
	if result == OK:
		active_chapter = chapter
		_free_parked_scene()
	return result


func park_chapter(level: Node) -> Error:
	var menu_scene := load(MAIN_MENU) as PackedScene
	if menu_scene == null:
		return ERR_CANT_OPEN
	var menu := menu_scene.instantiate()
	if menu == null:
		return ERR_CANT_CREATE

	var tree := get_tree()
	tree.current_scene = null
	tree.root.remove_child(level)
	_parked_scene = level
	_parked_chapter = active_chapter
	tree.root.add_child(menu)
	tree.current_scene = menu
	tree.paused = false
	return OK


func _free_parked_scene() -> void:
	if is_instance_valid(_parked_scene):
		_parked_scene.free()
		_parked_scene = null


func _exit_tree() -> void:
	_free_parked_scene()
