extends Node

const MAIN_MENU := "res://scenes/main_menu.tscn"
const APARTMENT := "res://scenes/apartment_73_3.tscn"

var apartment_scene: PackedScene
var _parked_apartment: Node


func has_parked_game() -> bool:
	return is_instance_valid(_parked_apartment)


func open_apartment(restart: bool) -> Error:
	var tree := get_tree()
	if not restart and has_parked_game():
		var menu := tree.current_scene
		menu.queue_free()
		tree.current_scene = null
		tree.root.remove_child(menu)
		tree.root.add_child(_parked_apartment)
		tree.current_scene = _parked_apartment
		_parked_apartment.get_node("PauseMenu").resume_game()
		_parked_apartment = null
		return OK
	if apartment_scene == null:
		return ERR_CANT_OPEN
	if has_parked_game():
		_parked_apartment.free()
		_parked_apartment = null
	return tree.change_scene_to_packed(apartment_scene)


func park_apartment(apartment: Node) -> Error:
	var menu_scene := load(MAIN_MENU) as PackedScene
	if menu_scene == null:
		return ERR_CANT_OPEN
	var menu := menu_scene.instantiate()
	if menu == null:
		return ERR_CANT_CREATE

	var tree := get_tree()
	tree.current_scene = null
	tree.root.remove_child(apartment)
	_parked_apartment = apartment
	tree.root.add_child(menu)
	tree.current_scene = menu
	tree.paused = false
	return OK


func _exit_tree() -> void:
	if has_parked_game():
		_parked_apartment.free()
