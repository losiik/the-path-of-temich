extends Node3D

const ApartmentDoor := preload("res://scripts/sanitary_door.gd")
const DOOR_REACH := 1.2
const SOLID_MESHES := [
	"Плита пола",
	"Плита балкона",
	"Стены с оконными и дверными проёмами",
	"Балкон · боковой простенок",
]

@onready var player := get_node_or_null("Player") as CharacterBody3D


func _ready() -> void:
	for child in $Model.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		var part_name := String(part.name)
		if _is_replaced(part_name):
			part.hide()
		elif _is_solid(part_name):
			part.create_trimesh_collision()


func _unhandled_input(event: InputEvent) -> void:
	if player == null or not event.is_action_pressed(&"interact"):
		return

	var closest: ApartmentDoor
	var best_distance := DOOR_REACH * DOOR_REACH
	for node in get_tree().get_nodes_in_group(ApartmentDoor.INTERACTION_GROUP):
		var door := node as ApartmentDoor
		var offset := door.doorway_center - player.global_position
		var distance := Vector2(offset.x, offset.z).length_squared()
		if distance < best_distance:
			best_distance = distance
			closest = door

	if closest != null:
		closest.toggle()
		get_viewport().set_input_as_handled()


func _is_replaced(part_name: String) -> bool:
	return (
		part_name in [
			"Пол · Кухня",
			"Пол · прихожая и коридор",
			"Пол · Ванная",
			"Пол · Туалет",
			"Пол · Комната 17,8 м²",
			"Пол · Комната 14 м² · верхняя",
			"Пол · Комната 14 м² · нижняя",
			"Ванна",
		]
		or part_name.begins_with("Кухня · ")
		or part_name.begins_with("Входная · ")
		or part_name.begins_with("Большая комната · коробка ")
		or part_name.begins_with("Большая комната · полотно")
		or part_name.begins_with("Большая комната · ручка")
		or part_name.begins_with("Большая комната · основание ручки")
		or part_name.begins_with("Ванна · ")
		or part_name.begins_with("Ванная · ")
		or part_name.begins_with("Туалет · ")
		or part_name.begins_with("Унитаз · ")
		or part_name.begins_with("Верхняя комната · ")
		or part_name.begins_with("Нижняя комната · ")
	)


func _is_solid(part_name: String) -> bool:
	return (
		part_name in SOLID_MESHES
		or part_name.ends_with(" · полотно")
		or (part_name.contains(" · стекло") and not part_name.contains("конфорки"))
		or (part_name.begins_with("Балкон · ") and part_name.contains("ограждение"))
	)
