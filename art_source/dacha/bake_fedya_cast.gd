# godot --headless --path . --script res://art_source/dacha/bake_fedya_cast.gd
extends "res://art_source/dacha/bake_player.gd"


func _initialize() -> void:
	for actor in ["funduk", "polj"]:
		for minimal in [true, false]:
			var result := _bake_actor(actor, minimal)
			if result != OK:
				quit(result)
				return
	quit()


func _bake_actor(actor: String, minimal: bool) -> Error:
	var model := (load("res://assets/%s_animated.glb" % actor) as PackedScene).instantiate()
	var body: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh := compact(body.mesh, 31000 if minimal else 72000, "%s_animated_%s" % [actor, actor])
	if mesh == null:
		model.free()
		return ERR_INVALID_DATA
	var material := mesh.surface_get_material(0) as StandardMaterial3D
	if minimal:
		var color := material.albedo_texture.get_image()
		if color.is_compressed():
			color.decompress()
		color.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		color.generate_mipmaps()
		material.albedo_texture = ImageTexture.create_from_image(color)
		material.normal_enabled = false
		material.normal_texture = null
		material.roughness_texture = null
		material.metallic_texture = null
	body.mesh = mesh
	body.skin = body.skin.duplicate()
	var animator: AnimationPlayer = model.get_node("AnimationPlayer")
	for key in animator.get_animation_library_list():
		var original := animator.get_animation_library(key)
		var library := AnimationLibrary.new()
		var clips := [&"Lie", &"Sit", &"RESET"] if actor == "funduk" else [&"Idle", &"RESET"]
		for name in clips:
			if original.has_animation(name):
				var clip := original.get_animation(name).duplicate() as Animation
				if name != &"RESET":
					clip.loop_mode = Animation.LOOP_LINEAR
				library.add_animation(name, clip)
		animator.remove_animation_library(key)
		animator.add_animation_library(key, library)
	model.scene_file_path = ""
	for node in model.find_children("*", "", true, false):
		node.owner = model
	var packed := PackedScene.new()
	var result := packed.pack(model)
	var tier := "low" if minimal else "high"
	var target := "res://assets/dacha/fedya_%s_%s.scn" % [actor, tier]
	if result == OK:
		result = ResourceSaver.save(packed, target, ResourceSaver.FLAG_COMPRESS)
	print(target, " ", mesh.surface_get_array_index_len(0) / 3, " triangles")
	model.free()
	return result
