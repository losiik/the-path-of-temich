@tool
extends Node3D

const INTERIOR_LAYER := 32
const EXTERIOR_LAYER := 64


func _ready() -> void:
	for node in $FurnishedModel.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if String(part.name).begins_with("LosExterior"):
			part.layers = EXTERIOR_LAYER
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			part.layers = INTERIOR_LAYER

	if Engine.is_editor_hint():
		return
	var leaf := $FurnishedModel.find_child("LosRoomDoorLeaf", true, false) as MeshInstance3D
	if leaf == null:
		push_error("Missing mesh for Los's room door.")
		return
	$Door.mount_leaf(leaf)
