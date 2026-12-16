extends RefCounted

var _surfaces: Dictionary[Material, SurfaceTool] = {}
var _box := BoxMesh.new()
var _cylinder := CylinderMesh.new()
var _sphere := SphereMesh.new()


func _init() -> void:
	_cylinder.radial_segments = 10
	_cylinder.rings = 0
	_sphere.radial_segments = 12
	_sphere.rings = 6


func box(at: Vector3, size: Vector3, material: Material, rotation := Vector3.ZERO) -> void:
	var basis := Basis.from_euler(rotation).scaled_local(size / _box.size)
	_append(_box, Transform3D(basis, at), material)


func oval(at: Vector3, size: Vector3, material: Material) -> void:
	_append(_sphere, Transform3D(Basis.IDENTITY.scaled(size), at), material)


func rod(start: Vector3, end: Vector3, radius: float, material: Material) -> void:
	var axis := end - start
	var direction := axis.normalized()
	var side := (Vector3.RIGHT if absf(direction.x) < 0.9 else Vector3.FORWARD).cross(direction).normalized()
	var basis := Basis(side, direction, side.cross(direction))
	basis = basis.scaled_local(Vector3(radius * 2.0, axis.length() / 2.0, radius * 2.0))
	_append(_cylinder, Transform3D(basis, (start + end) * 0.5), material)


func tapered_root(points: PackedVector3Array, radius: float, material: Material) -> void:
	const SIDES := 7
	var curve := PackedVector3Array()
	for i in range(points.size() - 1):
		var before := points[maxi(0, i - 1)]
		var after := points[mini(points.size() - 1, i + 2)]
		curve.append(points[i])
		curve.append(points[i].cubic_interpolate(points[i + 1], before, after, 0.5))
	curve.append(points[-1])

	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in curve.size():
		var tangent := (curve[mini(i + 1, curve.size() - 1)] - curve[maxi(i - 1, 0)]).normalized()
		var reference := Vector3.RIGHT if absf(tangent.x) < 0.9 else Vector3.FORWARD
		var side := reference.cross(tangent).normalized()
		var binormal := tangent.cross(side)
		var thickness := lerpf(radius, radius * 0.13, float(i) / (curve.size() - 1))
		for j in SIDES:
			var angle := TAU * float(j) / SIDES
			var normal := side * cos(angle) + binormal * sin(angle)
			positions.append(curve[i] + normal * thickness)
			normals.append(normal)

	var surface := _surface(material)
	for i in range(curve.size() - 1):
		for j in SIDES:
			var a := i * SIDES + j
			var b := i * SIDES + (j + 1) % SIDES
			for index in [a, a + SIDES, b, b, a + SIDES, b + SIDES]:
				surface.set_normal(normals[index])
				surface.set_uv(Vector2(positions[index].z, positions[index].y))
				surface.add_vertex(positions[index])


func profile(points: PackedVector2Array, at: Vector3, depth: float, material: Material,
		angle := 0.0) -> void:
	var front := PackedVector3Array()
	var back := PackedVector3Array()
	for point in points:
		var offset := point.rotated(angle)
		front.append(at + Vector3(offset.x, offset.y, depth * 0.5))
		back.append(at + Vector3(offset.x, offset.y, -depth * 0.5))
	var indices := Geometry2D.triangulate_polygon(points)
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		_triangle(front[c], front[b], front[a], material)
		_triangle(back[a], back[b], back[c], material)
	var clockwise := Geometry2D.is_polygon_clockwise(points)
	for i in points.size():
		var j := (i + 1) % points.size()
		if clockwise:
			_triangle(front[j], back[i], front[i], material)
			_triangle(front[j], back[j], back[i], material)
		else:
			_triangle(front[i], back[i], front[j], material)
			_triangle(front[j], back[i], back[j], material)


func _triangle(a: Vector3, b: Vector3, c: Vector3, material: Material) -> void:
	var surface := _surface(material)
	surface.set_normal((c - a).cross(b - a).normalized())
	for vertex in [a, b, c]:
		surface.set_uv(Vector2(vertex.x, vertex.y))
		surface.add_vertex(vertex)


func _append(mesh: Mesh, transform: Transform3D, material: Material) -> void:
	_surface(material).append_from(mesh, 0, transform)


func _surface(material: Material) -> SurfaceTool:
	if not _surfaces.has(material):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(material)
		_surfaces[material] = surface
	return _surfaces[material]


func mount(parent: Node3D, node_name: String) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for surface in _surfaces.values():
		surface.index()
		surface.commit(mesh)
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	parent.add_child(instance)
	return instance
