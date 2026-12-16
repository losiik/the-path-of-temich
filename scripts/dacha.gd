extends Node3D

const Graphics := preload("res://scripts/dacha_graphics.gd")
const Garden := preload("res://scripts/dacha_garden.gd")
const WorkshopLayout := preload("res://scripts/dacha_workshop_layout.gd")

var _embers: OmniLight3D
var _time := 0.0
var _grove: PackedScene = load(Graphics.grove_path(Graphics.Preset.read_quality()))


func _enter_tree() -> void:
	# Trunk positions must be available before Collisions._ready().
	$Grove.add_child(_grove.instantiate())
	_grove = null
	var opening := (load(WorkshopLayout.OPENING_MESHES) as PackedScene).instantiate()
	for piece: MeshInstance3D in opening.get_children():
		$Yard.get_node(NodePath(piece.name)).mesh = piece.mesh
	opening.free()


func _ready() -> void:
	# Match the 30.1 mm Blender camera «Под навесом» in game coordinates.
	$Terrace.look_at(Vector3(1.335, 2.053, -8.2), Vector3.UP)
	# Blender exports punctual lights in physical units. The rest of the game
	# uses Godot's relative energy, so calibrate only this imported scene.
	for light: OmniLight3D in $Yard.find_children("*", "OmniLight3D", true, false):
		light.light_specular = 0.45
		if light.name.begins_with("Гирлянда"):
			light.light_energy = 0.14
			light.omni_range = 1.65
		elif light.name.begins_with("Отражение"):
			light.light_energy = 0.52
			light.omni_range = 3.2
		elif light.name.begins_with("Огонь"):
			_embers = light
			_embers.position.y = 0.45
			_embers.omni_range = 1.55
			_embers.light_energy = 0.54
		else:
			light.light_energy = 0.79
			light.omni_range = 3.15
	var materials := {}
	var adjusted := {}
	var window_shader := load("res://scenes/dacha_window.gdshader") as Shader
	for mesh in $Yard.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if mat == null:
				continue
			if mat.resource_name.begins_with("Свет за окном"):
				var backing := ShaderMaterial.new()
				backing.shader = window_shader
				var energy := mat.emission.srgb_to_linear().r * mat.emission_energy_multiplier
				backing.set_shader_parameter("brightness", energy * 0.92)
				mesh.set_surface_override_material(i, backing)
				continue
			if adjusted.has(mat):
				continue
			adjusted[mat] = true
			materials[mat.resource_name] = mat
			# Some boards and pavers share UVs after batching in Blender.
			if mat.resource_name.begins_with("Плитка • оттенок") or mat.resource_name == "Забор • шершавый дуб":
				mat.uv1_triplanar = true
				mat.uv1_world_triplanar = true
				mat.uv1_scale = Vector3(0.7, 0.53, 0.7)
				if mat.resource_name.begins_with("Плитка"):
					mat.albedo_color = Color("cbbfb2")
					mat.roughness = 0.55
			if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
				mat.alpha_scissor_threshold = 0.34
				mat.backlight_enabled = true
				mat.backlight = Color(0.25, 0.29, 0.15)
			if mat.resource_name in ["Стекло окна", "Остекление передних окон"]:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.roughness = 0.18
				mat.albedo_color = Color(0.25, 0.26, 0.28, 0.18)
				mat.metallic_specular = 0.22
			if mat.resource_name.begins_with("Лён"):
				mat.emission_energy_multiplier = 0.53
			if mat.resource_name == "Гирлянда • лампы":
				mat.emission_energy_multiplier = 8.4
			if mat.resource_name == "Светильник • матовое стекло":
				mat.emission_energy_multiplier = 6.2
	var zinc: StandardMaterial3D = materials["Профнастил • цинк"]
	zinc.albedo_texture = materials["Газон • земля"].albedo_texture
	zinc.normal_enabled = true
	zinc.normal_texture = materials["Газон • земля"].normal_texture
	zinc.normal_scale = 0.14
	zinc.uv1_triplanar = true
	zinc.uv1_world_triplanar = true
	zinc.uv1_scale = Vector3(0.44, 0.46, 0.62)
	zinc.albedo_color = Color("aecde5")
	zinc.metallic = 0.28
	zinc.roughness = 0.69
	Garden.new().dress($Yard, materials)
	_gate(materials["Забор • шершавый дуб"], materials["Сталь • воронение"])
	var graphics := Graphics.new()
	graphics.name = "Graphics"
	add_child(graphics)
	var tween := create_tween()
	tween.tween_interval(6.0)
	tween.tween_property($Controls/Hint, "modulate:a", 0.0, 0.8)
	tween.tween_callback($Controls.queue_free)


func _unhandled_input(event: InputEvent) -> void:
	if $Player.climbing or $Player.global_position.y < -0.5:
		return
	if has_node("FedyaCook") and $FedyaCook.is_active():
		return
	if (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_RIGHT_STICK):
		var from_terrace: bool = not $Terrace.current
		$Player.visible = not from_terrace
		$Player.process_mode = Node.PROCESS_MODE_DISABLED if from_terrace else Node.PROCESS_MODE_INHERIT
		if from_terrace:
			$Terrace.make_current()
		else:
			$Player/CameraYaw/CameraArm/Camera3D.make_current()
		if has_node("Controls"):
			$Controls.visible = not from_terrace
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_time += delta
	if _embers:
		_embers.light_energy = 0.53 + 0.06 * sin(7.5 * _time) + 0.035 * sin(13.7 * _time)


func _gate(wood: Material, steel: Material) -> void:
	# Close the two leaves between the existing masonry posts at the edge of the level.
	var board := BoxMesh.new()
	board.size = Vector3(0.144, 1.53, 0.049)
	board.material = wood
	var planks := MultiMesh.new()
	planks.transform_format = MultiMesh.TRANSFORM_3D
	planks.mesh = board
	planks.instance_count = 32
	for i in planks.instance_count:
		var x := 2.90 + i * 0.149 + (0.03 if i >= 16 else 0.0)
		planks.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x, 0.83, 3.514)))
	var panels := MultiMeshInstance3D.new()
	panels.multimesh = planks
	add_child(panels)
	for x in [4.017, 6.431]:
		for y in [0.17, 1.48, 0.825]:
			var rail := MeshInstance3D.new()
			var beam := BoxMesh.new()
			beam.material = steel
			beam.size = Vector3(2.64 if y == 0.825 else 2.375, 0.068, 0.048)
			rail.mesh = beam
			rail.position = Vector3(x, y, 3.465)
			if y == 0.825:
				rail.rotation.z = 0.49 if x < 5.2 else -0.49
			add_child(rail)
