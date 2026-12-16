extends RefCounted

const Preset := preload("res://scripts/dacha_preset.gd")
const COMPATIBILITY := "gl_compatibility"
const RETURN_TO_MENU := "--dacha-return-to-menu"


static func needs_opengl(quality: int) -> bool:
	return quality == Preset.Quality.MINIMAL \
			and OS.get_name() == "Windows" and DisplayServer.get_name() != "headless" \
			and RenderingServer.get_current_rendering_method() != COMPATIBILITY \
			and "iris xe" in RenderingServer.get_video_adapter_name().to_lower().replace("(r)", "")


static func open_dacha(scene_path: String) -> bool:
	return _start([
		"--rendering-method", COMPATIBILITY, "--rendering-driver", "opengl3",
		"--scene", scene_path, "--", RETURN_TO_MENU,
	])


static func is_dacha_process() -> bool:
	return RenderingServer.get_current_rendering_method() == COMPATIBILITY \
			and RETURN_TO_MENU in OS.get_cmdline_user_args()


static func open_main_menu() -> bool:
	return _start([])


static func _start(arguments: PackedStringArray) -> bool:
	var command := PackedStringArray()
	if not OS.has_feature("template"):
		command.append_array(["--path", ProjectSettings.globalize_path("res://")])
	command.append_array(arguments)
	return OS.create_instance(command) != -1
