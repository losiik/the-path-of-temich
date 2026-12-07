extends "res://scripts/living_room_mirror.gd"

const INTERIOR_LAYER := 128
const EXTERIOR_LAYER := 64
const MIRROR_LAYER := 256


func _ready() -> void:
	for node in $FurnishedModel.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.name == mirror_mesh_name:
			mesh.layers = MIRROR_LAYER
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif String(mesh.name).begins_with("BedroomExterior"):
			mesh.layers = EXTERIOR_LAYER
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mesh.layers = INTERIOR_LAYER

	var leaf := $FurnishedModel.find_child("BedroomDoorLeaf", true, false) as MeshInstance3D
	if leaf != null:
		$Door.mount_leaf(leaf)
	else:
		push_error("The bedroom door leaf is missing.")
	super._ready()
