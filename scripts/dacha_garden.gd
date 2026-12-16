extends RefCounted

var _rng := RandomNumberGenerator.new()


func dress(yard: Node3D, materials: Dictionary) -> void:
	_ground(yard.get_node("Лужайка • рельеф"), materials)
	for node in yard.get_children():
		if node is MeshInstance3D and node.name.begins_with("Полоса травы"):
			node.hide()


func create_grass(yard: Node3D) -> Array[MultiMeshInstance3D]:
	_rng.seed = 713
	var patches: Array[MultiMeshInstance3D] = []
	var blades := _tuft()
	for node in yard.get_children():
		if node is MeshInstance3D and node.name.begins_with("Полоса травы"):
			patches.append(_fill_patch(node, blades))
	return patches


# The two surfaces share the same 107 x 189 height grid. Give shared vertices
# 50% coverage so filtering blends the paths without changing the walking mesh.
func _ground(lawn: MeshInstance3D, materials: Dictionary) -> void:
	var mask := Image.create_empty(107, 189, false, Image.FORMAT_R8)
	for i in lawn.mesh.get_surface_count():
		var is_soil: bool = lawn.mesh.surface_get_material(i).resource_name == "Газон • земля"
		var points: PackedVector3Array = lawn.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for v in points:
			var x := roundi((v.x + 9.85) * 106.0 / 17.7)
			var y := roundi((3.515 - v.z) * 188.0 / 31.215)
			var value := 1.0 if is_soil else 0.01
			if mask.get_pixel(x, y).r > 0.0:
				value = 0.5
			mask.set_pixel(x, y, Color(value, 0, 0))
	mask.generate_mipmaps()
	var surface := ShaderMaterial.new()
	surface.shader = load("res://scenes/dacha_lawn.gdshader")
	surface.set_shader_parameter("paths", ImageTexture.create_from_image(mask))
	surface.set_shader_parameter("grass", materials["Газон • трава"].albedo_texture)
	surface.set_shader_parameter("soil", materials["Газон • земля"].albedo_texture)
	surface.set_shader_parameter("soil_normal", materials["Газон • земля"].normal_texture)
	lawn.material_override = surface


# Reuse the exported, hand-placed clump distribution. Each atlas card has
# exactly one triangle with two root vertices, regardless of its index order.
func _fill_patch(cards: MeshInstance3D, tuft: ArrayMesh) -> MultiMeshInstance3D:
	var arrays := cards.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var patch := MultiMesh.new()
	patch.transform_format = MultiMesh.TRANSFORM_3D
	patch.mesh = tuft
	patch.instance_count = indices.size() / 6
	var count := 0
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		if uvs[a].y < 0.2:
			a = c
		elif uvs[b].y < 0.2:
			b = c
		if uvs[a].y < 0.2 or uvs[b].y < 0.2:
			continue
		var point := (vertices[a] + vertices[b]) * 0.5
		var size := clampf(vertices[a].distance_to(vertices[b]) * 3.75, 0.55, 1.68)
		var rot := Basis(Vector3.UP, _rng.randf_range(0, TAU))
		patch.set_instance_transform(count, Transform3D(rot.scaled(Vector3.ONE * size), point))
		count += 1
	patch.visible_instance_count = count
	var plants := MultiMeshInstance3D.new()
	plants.name = "GrassPatch_" + str(cards.get_index())
	plants.multimesh = patch
	plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plants.extra_cull_margin = 0.18
	cards.get_parent().add_child(plants)
	plants.transform = cards.transform
	return plants


func _tuft() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 17:
		var angle := _rng.randf_range(0, TAU)
		var pos := Vector3(cos(angle), 0.0, sin(angle)) * _rng.randf_range(0.018, 0.159)
		angle += _rng.randf_range(-1.6, 1.6)
		var edge := Vector3(-sin(angle), 0, cos(angle)) * _rng.randf_range(0.003, 0.007)
		var bend := Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(0.025, 0.091)
		var rise := Vector3.UP * _rng.randf_range(0.085, 0.204)
		var mid := pos + rise * 0.61 + bend * 0.25
		var tint := Color(0.054, 0.117, 0.014).lerp(Color(0.295, 0.31, 0.055), _rng.randf())
		for j in [0, 1, 2, 1, 3, 2, 2, 3, 4]:
			var v: Vector3 = [pos - edge, pos + edge, mid - edge * 0.59, mid + edge * 0.59, pos + rise + bend][j]
			var t: float = [0.0, 0.0, 0.56, 0.56, 1.0][j]
			surface.set_uv(Vector2(0, t))
			surface.set_normal(Vector3.UP)
			surface.set_color(tint * (0.18 + t * 1.15))
			surface.add_vertex(v)
	surface.index()
	var material := ShaderMaterial.new()
	material.shader = load("res://scenes/dacha_grass.gdshader")
	surface.set_material(material)
	return surface.commit()
