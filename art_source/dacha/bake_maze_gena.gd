# godot --headless --script res://art_source/dacha/bake_maze_gena.gd
extends "res://art_source/dacha/bake_player.gd"


func _initialize() -> void:
	var model := (load("res://assets/genchik_animated.glb") as PackedScene).instantiate()
	var body: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh := compact(body.mesh, 58000, "genchik_animated_genchik")
	if mesh == null:
		model.free()
		quit(1)
		return
	body.mesh = mesh
	body.skin = body.skin.duplicate()
	var animator: AnimationPlayer = model.get_node("AnimationPlayer")
	for key in animator.get_animation_library_list():
		var library := animator.get_animation_library(key)
		var clips := AnimationLibrary.new()
		for clip in library.get_animation_list():
			if clip in [&"Idle", &"Walk", &"Run", &"Fight", &"RESET"]:
				clips.add_animation(clip, library.get_animation(clip).duplicate())
		animator.remove_animation_library(key)
		animator.add_animation_library(key, clips)
	print("Gena clips ", animator.get_animation_list())
	model.scene_file_path = ""
	for node in model.find_children("*", "", true, false):
		node.owner = model
	var packed := PackedScene.new()
	var result := packed.pack(model)
	if result == OK:
		result = ResourceSaver.save(packed, "res://assets/dacha/maze_gena.scn", ResourceSaver.FLAG_COMPRESS)
	print("Gena triangles ", mesh.surface_get_array_index_len(0) / 3)
	model.free()
	quit(result)
