# After build_rescue_characters.py, run:
# godot --headless --script res://art_source/dacha/bake_rescue_characters.gd -- <glb directory>
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Expected the directory containing anya.glb and misha.glb.")
		quit(1)
		return
	for name in ["anya", "misha"]:
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var result := document.append_from_file(args[0].path_join(name + ".glb"), state)
		if result != OK:
			quit(result)
			return
		var model := document.generate_scene(state)
		var packed := PackedScene.new()
		result = packed.pack(model)
		if result == OK:
			result = ResourceSaver.save(packed, "res://assets/dacha/rescue/" + name + ".scn",
				ResourceSaver.FLAG_COMPRESS)
		model.free()
		if result != OK:
			quit(result)
			return
		print("Saved ", name)
	quit()
