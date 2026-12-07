extends Node3D

const SOLID_MESHES := [
	"Плита пола",
	"Плита балкона",
	"Стены с оконными и дверными проёмами",
	"Балкон · боковой простенок",
]


func _ready() -> void:
	for child in $Model.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		var part_name := String(part.name)
		if _is_replaced(part_name):
			part.hide()
		elif _is_solid(part_name):
			part.create_trimesh_collision()


func _is_replaced(part_name: String) -> bool:
	return (
		part_name in [
			"Пол · Кухня",
			"Пол · Ванная",
			"Пол · Туалет",
			"Пол · Комната 17,8 м²",
			"Ванна",
		]
		or part_name.begins_with("Кухня · ")
		or part_name.begins_with("Ванна · ")
		or part_name.begins_with("Ванная · ")
		or part_name.begins_with("Туалет · ")
		or part_name.begins_with("Унитаз · ")
	)


func _is_solid(part_name: String) -> bool:
	return (
		part_name in SOLID_MESHES
		or part_name.ends_with(" · полотно")
		or (part_name.contains(" · стекло") and not part_name.contains("конфорки"))
		or (part_name.begins_with("Балкон · ") and part_name.contains("ограждение"))
	)
