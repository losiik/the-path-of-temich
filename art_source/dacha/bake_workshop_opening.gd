# Run after reimporting yard.glb:
# godot --headless --script res://art_source/dacha/bake_workshop_opening.gd
extends SceneTree

const Layout := preload("res://scripts/dacha_workshop_layout.gd")
const TARGETS := ["Floor01 Shell", "Floor01 Timber", "Лужайка • рельеф", "Земля под оградой"]


func _initialize() -> void:
	var yard := (load("res://assets/dacha/yard.glb") as PackedScene).instantiate()
	var patches := Node3D.new()
	for path in TARGETS:
		var source := yard.get_node(path) as MeshInstance3D
		var cut := MeshInstance3D.new()
		cut.name = source.name
		cut.mesh = _cut_mesh(source)
		patches.add_child(cut)
		cut.owner = patches
	var scene := PackedScene.new()
	var result := scene.pack(patches)
	if result == OK:
		result = ResourceSaver.save(scene, Layout.OPENING_MESHES, ResourceSaver.FLAG_COMPRESS)
	yard.free()
	patches.free()
	print("Workshop opening: ", error_string(result))
	quit(result)


func _cut_mesh(source: MeshInstance3D) -> ArrayMesh:
	var result := ArrayMesh.new()
	var opening := Layout.HATCH
	# Subtract a rectangular prism by splitting each intersecting triangle
	# into its outside pieces. Keep the original material, UVs and normals.
	var planes := [
		Plane(Vector3.LEFT, -opening.position.x), Plane(Vector3.RIGHT, opening.end.x),
		Plane(Vector3.FORWARD, -opening.position.y), Plane(Vector3.BACK, opening.end.y),
		Plane(Vector3.UP, 0.19), Plane(Vector3.DOWN, 0.42),
	]
	for surface in source.mesh.get_surface_count():
		var arrays := source.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var output := SurfaceTool.new()
		output.begin(Mesh.PRIMITIVE_TRIANGLES)
		output.set_material(source.mesh.surface_get_material(surface))
		var count := vertices.size() if indices.is_empty() else indices.size()
		for i in range(0, count, 3):
			var triangle: Array[Vector3] = []
			var original: Array[int] = []
			for j in 3:
				var index := i + j if indices.is_empty() else indices[i + j]
				original.append(index)
				triangle.append(source.transform * vertices[index])
			if (triangle[1] - triangle[0]).cross(triangle[2] - triangle[0]).length_squared() < 1e-14:
				continue
			var remainder := triangle
			for plane: Plane in planes:
				if remainder.size() < 3:
					break
				var outside := _clip(remainder, plane)
				for j in range(1, outside.size() - 1):
					for vertex: Vector3 in [outside[0], outside[j], outside[j + 1]]:
						var weight := Geometry3D.get_triangle_barycentric_coords(
							vertex, triangle[0], triangle[1], triangle[2])
						output.set_uv(uv[original[0]] * weight.x + uv[original[1]] * weight.y + uv[original[2]] * weight.z)
						output.set_normal((normals[original[0]] * weight.x + normals[original[1]] * weight.y
								+ normals[original[2]] * weight.z).normalized())
						output.add_vertex(source.transform.affine_inverse() * vertex)
				remainder = _clip(remainder, -plane)
		output.index()
		output.generate_tangents()
		output.commit(result)
		result.surface_set_name(surface, source.mesh.surface_get_name(surface))
	return result


func _clip(points: Array[Vector3], plane: Plane) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var previous := points[-1]
	var distance := plane.distance_to(previous)
	for vertex in points:
		var next_distance := plane.distance_to(vertex)
		if (next_distance > 0.0) != (distance > 0.0):
			result.append(previous.lerp(vertex, distance / (distance - next_distance)))
		if next_distance > 0.0:
			result.append(vertex)
		previous = vertex
		distance = next_distance
	return result
