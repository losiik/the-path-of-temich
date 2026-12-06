@tool
extends Node3D

## Separate the kitchen surfaces from the apartment's directional light.
func _ready() -> void:
	for node in $FurnishedModel.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		part.layers = 2
