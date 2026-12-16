# Rebuild with godot --headless --script res://art_source/dacha/bake_player.gd
# after importing a new temych_animated.glb or changing the player scene.
extends SceneTree

const OUT := "res://assets/dacha/player.scn"
const TARGET_FACES := 160000


func _initialize() -> void:
	var player: Node = load("res://scenes/player.tscn").instantiate()
	var model := player.get_node("Visual/Model")
	var body: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh := compact(body.mesh)
	if not mesh:
		player.free()
		quit(1)
		return
	body.mesh = mesh
	body.skin = body.skin.duplicate()
	# Embed the small rig and clips. Keeping a subresource reference to the GLB
	# would pull all 2.55 million skinned vertices back into memory at load time.
	var animator: AnimationPlayer = model.get_node("AnimationPlayer")
	for key in animator.get_animation_library_list():
		var library := animator.get_animation_library(key)
		var clips := AnimationLibrary.new()
		for clip in library.get_animation_list():
			clips.add_animation(clip, library.get_animation(clip).duplicate())
		animator.remove_animation_library(key)
		animator.add_animation_library(key, clips)
	player.scene_file_path = ""
	model.scene_file_path = ""
	for node in model.find_children("*", "", true, false):
		node.owner = player
	var packed := PackedScene.new()
	var result := packed.pack(player)
	if result == OK:
		result = ResourceSaver.save(packed, OUT, ResourceSaver.FLAG_COMPRESS)
	player.free()
	print(error_string(result), " ", mesh.surface_get_array_len(0), " vertices / ",
			mesh.surface_get_array_index_len(0) / 3, " triangles")
	for dep in ResourceLoader.get_dependencies(OUT):
		if "temych_animated.glb" in dep:
			push_error("Full-resolution scene still referenced")
			result = ERR_INVALID_DATA
	quit(result)


func compact(source: ArrayMesh, target_faces: int = TARGET_FACES, texture_prefix := "temych_animated_temych") -> ArrayMesh:
	# Use the engine's simplified topology. Import-time LODs are index buffers
	# only, so the vertex / skin streams must also be compacted for animation.
	if source.get_surface_count() != 1 or source.get_blend_shape_count() != 0:
		push_error("Expected a single skinned mesh")
		return null
	var surface: Dictionary = source._surfaces[0]
	var lods: Array = surface.get("lods", [])
	var start := 1
	while start < lods.size() and lods[start].size() > target_faces * 12:
		start += 2
	if start >= lods.size() or surface.vertex_count <= 65535:
		push_error("Reimport with generated LODs and 32-bit indices")
		return null
	var remap := PackedInt32Array()
	remap.resize(surface.vertex_count)
	remap.fill(-1)
	var used := PackedInt32Array()
	var simplified := {}
	var indices: PackedInt32Array
	for i in range(start, lods.size(), 2):
		var elements: PackedInt32Array = lods[i].to_int32_array()
		for j in elements.size():
			var old := elements[j]
			if remap[old] == -1:
				remap[old] = used.size()
				used.append(old)
			elements[j] = remap[old]
		if i == start:
			indices = elements
		else:
			simplified[lods[i-1]] = elements
	var arrays := source.surface_get_arrays(0)
	arrays[Mesh.ARRAY_INDEX] = indices
	for channel in Mesh.ARRAY_INDEX:
		var data: Variant = arrays[channel]
		if data == null:
			continue
		var stride: int = data.size() / surface.vertex_count
		var stream: Variant = data.slice(0, used.size() * stride)
		for j in used.size():
			for k in stride:
				stream[j * stride + k] = data[used[j] * stride + k]
		arrays[channel] = stream
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], simplified,
			source.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	# The two embedded ImageTextures also exist as project textures.
	var finish: StandardMaterial3D = source.surface_get_material(0).duplicate()
	finish.albedo_texture = load("res://assets/" + texture_prefix + "_basecolor.jpg")
	finish.normal_texture = load("res://assets/" + texture_prefix + "_normal.png")
	finish.roughness_texture = load("res://assets/" + texture_prefix + "_rm.jpg")
	finish.metallic_texture = finish.roughness_texture
	mesh.surface_set_material(0, finish)
	return mesh
