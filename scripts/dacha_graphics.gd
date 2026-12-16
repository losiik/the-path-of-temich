extends Node

# The chapter owns its rendering settings only while its world is loaded.
const Preset := preload("res://scripts/dacha_preset.gd")
const Quality := Preset.Quality
const Garden := preload("res://scripts/dacha_garden.gd")
const FULL_GROVE := "res://scenes/dacha_grove.tscn"
const LIGHT_GROVE := "res://assets/dacha/grove_minimal.scn"
const LIGHT_BODY := "res://assets/dacha/body_minimal.res"
const MINIMAL_SCALES := [1.0, 0.875, 0.75]
const SUNSET := "res://assets/dacha/evening.hdr"
const OUTDOORS := 1 << 1
const FAR_TREES := {
	"fir_sapling0.res": "fir_sapling0__far.res",
	"pine_tree_011.res": "pine_tree_011__far.res",
	"tree_small_020.res": "tree_small_020__far.res",
	"tree_small_020_001.res": "tree_small_020__far.res",
}

var quality: int = Quality.LOW
var _trees: Array[TreeLOD] = []
var _grass: Array[MultiMeshInstance3D] = []
var _body: MeshInstance3D
var _original_body: Mesh
var _shadow_lights: Array[Light3D] = []
var _previous_fps: int
var _resolution_step := 0
var _sample_time := 0.0
var _sample_frames := 0
var _sun: DirectionalLight3D
var _environment: Environment
var _last_camera := Vector3.INF
var _previous_taa: bool
var _previous_occlusion: bool
var _previous_scale: float
var _previous_lod: float


class TreeLOD:
	var tree: MeshInstance3D
	var detailed: Mesh
	var distant: Mesh
	var anchor: Vector3

	func _init(node: MeshInstance3D, proxy: Mesh) -> void:
		tree = node
		detailed = node.mesh
		distant = proxy
		anchor = node.global_position + Vector3.UP * 1.5
		# Keep the shadow silhouette fixed when the visible geometry changes.
		var shadow := MeshInstance3D.new()
		shadow.mesh = proxy
		shadow.layers = OUTDOORS
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tree.add_child(shadow)
		# The birch shares its distant crown with other deciduous trees.
		for i in detailed.get_surface_count():
			var material := detailed.surface_get_material(i)
			if material.resource_name == "birch":
				tree.set_surface_override_material(i, material)

	func update(eye: Vector3, limit: float) -> void:
		# Separate switch distances keep the crown stable near the boundary.
		var radius := limit + (1.0 if tree.mesh == detailed else -1.0)
		var target := detailed if eye.distance_squared_to(anchor) < radius * radius else distant
		if tree.mesh != target:
			tree.mesh = target


static func grove_path(index: int) -> String:
	return LIGHT_GROVE if index == Quality.MINIMAL else FULL_GROVE


func _ready() -> void:
	var viewport := get_viewport()
	_previous_taa = viewport.use_taa
	_previous_occlusion = viewport.use_occlusion_culling
	_previous_scale = viewport.scaling_3d_scale
	_previous_lod = viewport.mesh_lod_threshold
	_previous_fps = Engine.max_fps
	_sun = $"../Yard".find_children("*", "DirectionalLight3D", true, false)[0]
	for light in get_parent().find_children("*", "Light3D", true, false):
		if light.shadow_enabled:
			_shadow_lights.append(light)
	var evening: WorldEnvironment = $"../Evening"
	evening.environment = evening.environment.duplicate()
	_environment = evening.environment
	_body = $"../Player/Visual/Model".find_children("*", "MeshInstance3D", true, false)[0]
	_original_body = _body.mesh
	_setup_geometry()
	_setup_menu()
	viewport.size_changed.connect(_update_scale)


func _exit_tree() -> void:
	var viewport := get_viewport()
	viewport.size_changed.disconnect(_update_scale)
	Engine.max_fps = _previous_fps
	viewport.use_taa = _previous_taa
	viewport.use_occlusion_culling = _previous_occlusion
	viewport.scaling_3d_scale = _previous_scale
	viewport.mesh_lod_threshold = _previous_lod


func _setup_grove() -> void:
	var container := $"../Grove"
	var grove := container.get_child(0)
	var path := grove_path(quality)
	if grove.scene_file_path != path:
		_trees.clear()
		grove.free()
		grove = load(path).instantiate()
		container.add_child(grove)
	elif not _trees.is_empty():
		return
	# Reuse the background grove meshes already loaded with this scene.
	var proxies := {}
	for node in grove.get_children():
		if node is MeshInstance3D and node.mesh.resource_path.ends_with("__far.res"):
			proxies[node.mesh.resource_path.get_file()] = node.mesh
	for node in grove.get_children():
		if node is not GeometryInstance3D:
			continue
		node.layers = OUTDOORS
		if node is MeshInstance3D:
			var key: String = node.mesh.resource_path.get_file()
			if FAR_TREES.has(key) and proxies.has(FAR_TREES[key]):
				_trees.append(TreeLOD.new(node, proxies[FAR_TREES[key]]))


func _setup_geometry() -> void:
	for node in $"../Yard".get_children():
		if node is MeshInstance3D and not (node.name.begins_with("Floor01 ")
				or node.name.begins_with("Floor02 ") or node.name.begins_with("Frame_")):
			# Door leaves are already mounted under House. Keep the two floors,
			# doors, player and any future indoor props on the default layer.
			node.layers = OUTDOORS
	# Indoor lights only need shadows from the house, not the garden or its wind animation.
	for lamp in $"../House".get_children():
		if lamp is OmniLight3D:
			lamp.light_cull_mask &= ~OUTDOORS
			lamp.shadow_caster_mask &= ~OUTDOORS


func _setup_menu() -> void:
	var actions: VBoxContainer = $"../PauseMenu/Overlay/Center/Card/Actions"
	var row := HBoxContainer.new()
	row.name = "Graphics"
	actions.add_child(row)
	actions.move_child(row, actions.get_node("MainMenuButton").get_index())
	var title := Label.new()
	title.text = "Графика"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var selector := Preset.new()
	selector.name = "Preset"
	row.add_child(selector)
	selector.quality_changed.connect(apply_quality)
	selector.save_failed.connect($"../PauseMenu"._show_error.bind("Не удалось сохранить графику."))
	apply_quality(selector.selected)


func _update_scale() -> void:
	var viewport := get_viewport()
	var scale: float = [0.55, 0.70, 0.85, 1.0, 1.0][quality]
	if quality == Quality.MINIMAL:
		var size := viewport.get_visible_rect().size
		if viewport is Window:
			size = Vector2(viewport.size)
		scale = minf(scale, 960.0 / maxf(1.0, maxf(size.x, size.y))) * MINIMAL_SCALES[_resolution_step]
	viewport.scaling_3d_scale = scale


func apply_quality(index: int) -> void:
	quality = clampi(index, Quality.MINIMAL, Quality.ULTRA)
	var minimal := quality == Quality.MINIMAL
	var viewport := get_viewport()
	_resolution_step = 0
	_sample_time = 0.0
	_sample_frames = 0
	Engine.max_fps = 60 if minimal and (_previous_fps == 0 or _previous_fps > 60) else _previous_fps
	var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	viewport.use_taa = not minimal and forward_plus
	viewport.use_occlusion_culling = not minimal
	_update_scale()
	viewport.mesh_lod_threshold = [6.0, 3.0, 2.0, 1.5, 1.0][quality]
	for light in _shadow_lights:
		light.shadow_enabled = not minimal
	for light in $"../House".get_children():
		if light is OmniLight3D:
			light.distance_fade_begin = 6.0 if minimal else 21.0
			light.distance_fade_length = 3.0 if minimal else 9.0
	_setup_grove()
	_body.mesh = load(LIGHT_BODY) if minimal else _original_body
	$"../Terrace".attributes.dof_blur_near_enabled = forward_plus and not minimal
	_update_environment(minimal)
	_environment.ssao_enabled = forward_plus and quality >= Quality.HIGH
	_environment.glow_enabled = quality >= Quality.MEDIUM
	$"../Workshop".apply_quality(quality)
	var fedya := get_parent().get_node_or_null("FedyaCook")
	if fedya != null:
		fedya.apply_quality(quality)
	_sun.directional_shadow_max_distance = [21.0, 21.0, 25.0, 29.0, 43.0][quality]
	_sun.directional_shadow_mode = (DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			if quality == Quality.ULTRA else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
	_sun.directional_shadow_blend_splits = quality >= Quality.HIGH
	_sun.light_angular_distance = 1.1 if quality >= Quality.HIGH else 0.0
	if not minimal and _grass.is_empty():
		_grass = Garden.new().create_grass($"../Yard")
		for patch in _grass:
			patch.layers = OUTDOORS
	var density: float = [0.0, 0.35, 0.65, 1.0, 1.0][quality]
	for patch in _grass:
		patch.visible = not minimal
		patch.multimesh.visible_instance_count = roundi(patch.multimesh.instance_count * density)
	set_process(true)
	if minimal:
		return
	_last_camera = Vector3.INF
	_process(0.0)


func _update_environment(minimal: bool) -> void:
	_environment.background_mode = Environment.BG_COLOR if minimal else Environment.BG_SKY
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if minimal else Environment.AMBIENT_SOURCE_SKY
	_environment.ambient_light_energy = 0.65 if minimal else 0.19
	_environment.fog_enabled = not minimal
	_environment.adjustment_enabled = not minimal
	if minimal:
		_environment.sky = null
	elif _environment.sky == null:
		var sky := Sky.new()
		var material := ShaderMaterial.new()
		material.shader = load("res://scenes/dacha_sunset.gdshader")
		material.set_shader_parameter("panorama", load(SUNSET))
		sky.sky_material = material
		_environment.sky = sky


func _process(delta: float) -> void:
	if quality == Quality.MINIMAL:
		_adapt_resolution(delta)
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(_last_camera) < 0.16:
		return
	_last_camera = camera.global_position
	var limit: float = [0.0, 4.5, 7.0, 10.0, 20.0][quality]
	for entry in _trees:
		entry.update(_last_camera, limit)


func _adapt_resolution(delta: float) -> void:
	# Only step down after sustained slow frames. Never churn GPU buffers
	# back and forth when walking between the garden and the house.
	_sample_time += delta
	_sample_frames += 1
	if _sample_time < 2.0:
		return
	var target := minf(48.0, Engine.max_fps * 0.8)
	if _sample_frames / _sample_time < target:
		_resolution_step += 1
		_update_scale()
		if _resolution_step == MINIMAL_SCALES.size() - 1:
			set_process(false)
	_sample_time = 0.0
	_sample_frames = 0
