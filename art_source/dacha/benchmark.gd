# From the project root, after importing assets:
# godot --windowed --resolution 1920x1080 --disable-vsync --script res://art_source/dacha/benchmark.gd
# Use the game settings, or override via -- -1 (minimal), 0 (low), 1 (medium), 2 (high), 3 (ultra).
extends SceneTree

const VIEWS := {
	"Garden": [Vector3(0.48, 1.98, -24.28), Vector3(0.55, 1.1, -13), 68.0],
	"Porch": [Vector3(1.13, 1.64, 2.77), Vector3(0.47, 1.7, -3.3), 72.0],
	"Stairs": [Vector3(1.28, 1.96, -3.83), Vector3(-0.6, 2.04, -4.43), 74.0],
	"Attic": [Vector3(1.32, 4.48, -5.43), Vector3(1.32, 4.08, -8.14), 74.0],
	"Grove": [Vector3(2.6, 1.6, -9.6), Vector3(-3.1, 1.8, -19.5), 72.0],
}


func _initialize() -> void:
	call_deferred("_benchmark")


func _benchmark() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("A GPU viewport is required for the Dacha benchmark.")
		quit(1)
		return
	if change_scene_to_file("res://scenes/dacha.tscn") != OK:
		quit(1)
		return
	await scene_changed
	var args := OS.get_cmdline_user_args()
	var graphics := current_scene.get_node("Graphics")
	if not args.is_empty():
		graphics.apply_quality(int(args[0]) + graphics.Quality.LOW)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	current_scene.get_node("Controls").hide()
	var player := current_scene.get_node("Player") as CharacterBody3D
	var camera := Camera3D.new()
	camera.near = 0.04
	current_scene.add_child(camera)
	camera.make_current()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await _warm_up(48)
	print(RenderingServer.get_video_adapter_name(), " ", root.size, " preset ", graphics.quality - graphics.Quality.LOW)
	for key in VIEWS:
		var view: Array = VIEWS[key]
		player.visible = key == "Garden"
		camera.global_position = view[0]
		camera.look_at(view[1])
		camera.fov = view[2]
		await _measure(key, 2550)

	player.visible = true
	player.get_node("CameraYaw/CameraArm/Camera3D").make_current()
	await _warm_up(16)
	Input.action_press("run")
	Input.action_press("move_forward")
	await _measure("Running", 2100)
	Input.action_release("move_forward")
	Input.action_release("run")
	await _warm_up(18)

	# Stress the skinned mesh and shadow passes at short camera distances.
	camera.make_current()
	player.global_position = Vector3(1.3, 0.44, -3.85)
	camera.global_position = Vector3(1.71, 2.035, -3.76)
	camera.look_at(Vector3(-0.25, 1.51, -4.23))
	await _measure("Player at stairs", 1450)
	player.global_position = Vector3(1.3, 2.99, -6.8)
	camera.global_position = Vector3(1.32, 4.49, -5.51)
	camera.look_at(Vector3(1.32, 4.10, -8.14))
	await _measure("Player upstairs", 1450)
	quit()


func _warm_up(frames: int) -> void:
	for i in frames:
		await RenderingServer.frame_post_draw


func _measure(label: String, duration_ms: int) -> void:
	await _warm_up(14)
	var frames := PackedFloat64Array()
	var viewport := root.get_viewport_rid()
	var gpu := 0.0
	var start := Time.get_ticks_usec()
	var last := start
	while last - start < duration_ms * 1000 or frames.size() < 15:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frames.append((now - last) * 0.001)
		last = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
	frames.sort()
	var n := frames.size()
	print("%s: %.1f FPS, p95 %.2f ms, GPU %.2f ms, %d calls, %d primitives" % [
		label, n * 1e6 / (last - start), frames[floori(n * 0.95)], gpu / n,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
