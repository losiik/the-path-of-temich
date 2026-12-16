# Run after bake_player.gd or a change to dacha_grove.tscn:
# godot --headless --script res://art_source/dacha/bake_minimal.gd
extends "res://art_source/dacha/bake_player.gd"

const Graphics := preload("res://scripts/dacha_graphics.gd")


func _initialize() -> void:
	var player: Node = load(OUT).instantiate()
	var body: MeshInstance3D = player.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh := compact(body.mesh, 40000)
	player.free()
	if not mesh:
		quit(1)
		return
	var mat: StandardMaterial3D = mesh.surface_get_material(0)
	mat.normal_enabled = false
	mat.normal_texture = null
	mat.roughness_texture = null
	mat.metallic_texture = null
	mat.roughness = 0.84
	mat.metallic = 0.0
	var result := ResourceSaver.save(mesh, Graphics.LIGHT_BODY, ResourceSaver.FLAG_COMPRESS)
	if result == OK:
		result = _bake_grove()
	print(error_string(result), " / ", mesh.surface_get_array_index_len(0) / 3, " player triangles")
	quit(result)


func _bake_grove() -> Error:
	var grove: Node = load(Graphics.FULL_GROVE).instantiate()
	grove.scene_file_path = ""
	for tree in grove.get_children():
		# Match the tree trunks used by dacha_collision.gd exactly.
		if not tree.name.ends_with("• крона") or tree.name.begins_with("Куст"):
			tree.free()
			continue
		var key: String = tree.mesh.resource_path.get_file()
		var proxy: String = Graphics.FAR_TREES.get(key, "")
		if key == "pine_sapling_small1.res":
			proxy = "fir_sapling0__far.res"
		if proxy.is_empty():
			push_error("Missing lightweight tree for " + key)
			grove.free()
			return ERR_INVALID_DATA
		tree.mesh = load("res://assets/dacha/grove/" + proxy)
		tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var packed := PackedScene.new()
	var result := packed.pack(grove)
	grove.free()
	if result == OK:
		result = ResourceSaver.save(packed, Graphics.LIGHT_GROVE, ResourceSaver.FLAG_COMPRESS)
	return result
