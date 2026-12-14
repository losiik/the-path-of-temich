extends Node

# The chapter owns its rendering settings only while its world is loaded.
enum Quality { LOW, MEDIUM, HIGH, ULTRA }
const CONFIG := "user://dacha_graphics.cfg"
const OUTDOORS := 1 << 1
const PROFILES := ["Низкая", "Средняя", "Высокая", "Ультра"]
const FAR_TREES := {
	"fir_sapling0.res": "fir_sapling0__far.res",
	"pine_tree_011.res": "pine_tree_011__far.res",
	"tree_small_020.res": "tree_small_020__far.res",
	"tree_small_020_001.res": "tree_small_020__far.res",
}

var quality: int = Quality.LOW
var _trees: Array[TreeLOD] = []
var _grass: Array[MultiMeshInstance3D] = []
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


func _ready() -> void:
	var viewport := get_viewport()
	_previous_taa = viewport.use_taa
	_previous_occlusion = viewport.use_occlusion_culling
	_previous_scale = viewport.scaling_3d_scale
	_previous_lod = viewport.mesh_lod_threshold
	viewport.use_taa = true
	viewport.use_occlusion_culling = true
	_sun = $"../Yard".find_children("*", "DirectionalLight3D", true, false)[0]
	var evening: WorldEnvironment = $"../Evening"
	evening.environment = evening.environment.duplicate()
	_environment = evening.environment
	_setup_geometry()
	_setup_menu()


func _exit_tree() -> void:
	var viewport := get_viewport()
	viewport.use_taa = _previous_taa
	viewport.use_occlusion_culling = _previous_occlusion
	viewport.scaling_3d_scale = _previous_scale
	viewport.mesh_lod_threshold = _previous_lod


func _setup_geometry() -> void:
	# Reuse the background grove meshes already loaded with this scene.
	var proxies := {}
	for node in $"../Grove".get_children():
		if node is MeshInstance3D and node.mesh.resource_path.ends_with("__far.res"):
			proxies[node.mesh.resource_path.get_file()] = node.mesh
	for node in $"../Grove".get_children():
		if node is not GeometryInstance3D:
			continue
		node.layers = OUTDOORS
		if node is MeshInstance3D:
			var key: String = node.mesh.resource_path.get_file()
			if FAR_TREES.has(key) and proxies.has(FAR_TREES[key]):
				_trees.append(TreeLOD.new(node, proxies[FAR_TREES[key]]))
	for node in $"../Yard".get_children():
		if node is MultiMeshInstance3D and node.name.begins_with("GrassPatch"):
			node.layers = OUTDOORS
			_grass.append(node)
		elif node is MeshInstance3D and not (node.name.begins_with("Floor01 ")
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
	var selector := OptionButton.new()
	selector.name = "Preset"
	selector.custom_minimum_size = Vector2(188, 46)
	for label in PROFILES:
		selector.add_item(label)
	row.add_child(selector)
	for state in ["normal", "hover", "pressed", "focus"]:
		selector.add_theme_stylebox_override(state, actions.get_theme_stylebox(state, "Button"))
	var popup := selector.get_popup()
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("211c17")
	panel.border_color = Color("846c4d")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(6)
	panel.set_content_margin_all(7)
	popup.add_theme_stylebox_override("panel", panel)
	popup.add_theme_stylebox_override("hover", actions.get_theme_stylebox("hover", "Button"))
	popup.add_theme_color_override("font_color", Color("f5ead6"))
	popup.add_theme_constant_override("v_separation", 13)
	var config := ConfigFile.new()
	if config.load(CONFIG) == OK:
		var saved: Variant = config.get_value("graphics", "quality")
		if saved is int and saved >= 0 and saved < PROFILES.size():
			quality = saved
	selector.select(quality)
	selector.item_selected.connect(_select_quality)
	apply_quality(quality)


func _select_quality(index: int) -> void:
	apply_quality(index)
	var config := ConfigFile.new()
	config.set_value("graphics", "quality", quality)
	if config.save(CONFIG) != OK:
		push_warning("Не удалось сохранить качество графики дачи.")


func apply_quality(index: int) -> void:
	quality = clampi(index, Quality.LOW, Quality.ULTRA)
	var viewport := get_viewport()
	viewport.scaling_3d_scale = [0.70, 0.85, 1.0, 1.0][quality]
	viewport.mesh_lod_threshold = [3.0, 2.0, 1.5, 1.0][quality]
	_environment.ssao_enabled = quality >= Quality.HIGH
	_environment.glow_enabled = quality != Quality.LOW
	_sun.directional_shadow_max_distance = [21.0, 25.0, 29.0, 43.0][quality]
	_sun.directional_shadow_mode = (DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			if quality == Quality.ULTRA else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
	_sun.directional_shadow_blend_splits = quality >= Quality.HIGH
	_sun.light_angular_distance = 1.1 if quality >= Quality.HIGH else 0.0
	var density: float = [0.35, 0.65, 1.0, 1.0][quality]
	for patch in _grass:
		patch.multimesh.visible_instance_count = roundi(patch.multimesh.instance_count * density)
	_last_camera = Vector3.INF
	_process(0.0)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(_last_camera) < 0.16:
		return
	_last_camera = camera.global_position
	var limit: float = [4.5, 7.0, 10.0, 20.0][quality]
	for entry in _trees:
		entry.update(_last_camera, limit)
