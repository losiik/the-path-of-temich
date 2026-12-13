extends StaticBody3D

# This chapter uses simple solid volumes for architecture. Only the uneven lawn
# needs a triangle mesh. Thin boards, grass and foliage never snag the player.
func _ready() -> void:
	var yard := $"../Yard"
	var terrain := yard.get_node("Лужайка • рельеф") as MeshInstance3D
	_shape(terrain.mesh.create_trimesh_shape(), terrain.position)
	for child in $"../Grove".get_children():
		if child is MeshInstance3D and child.name.ends_with("• крона"):
			if not child.name.begins_with("Куст"):
				var radius := 0.21 if child.name.begins_with("Сосна") else 0.14
				if child.name.begins_with("Ель") or child.name.begins_with("Туя"):
					radius = 0.31
				_round(child.position.x, child.position.z, radius, 3.8)
	# Fence line and brick gate posts.
	_block(-9.83, -12.08, 0.2, 31.32, 1.73)
	_block(7.81, -12.08, 0.18, 31.32, 1.84)
	_block(-1.0, -27.65, 17.7, 0.22, 1.73)
	_block(-1.0, 3.49, 17.7, 0.2, 1.72)
	for x in [2.60, 7.85]:
		_block(x, 3.51, 0.43, 0.43, 1.87)
	_house()
	_gazebo()
	_round(4.04, -24.8, 0.55, 0.43)
	_block(3.96, -26.26, 2.08, 0.42, 0.43)
	_block(5.54, -24.7, 0.41, 1.98, 0.43)
	_round(3.49, -10.26, 0.282, 0.85)
	_round(4.33, -18.87, 0.282, 0.84)


func _house() -> void:
	# Individual ground-floor walls live in dacha_house.gd. Keep the attic solid.
	_block(1.32, -5.006, 5.38, 6.46, 5.2, 3.1)
	_block(1.25, -1.42, 1.04, 0.49, 1.0)
	_block(4.29, -3.2, 0.49, 0.6, 2.5)
	# The top face of each ramp follows the stair nosings.
	_block(-0.062, -1.438, 1.3, 0.746, 0.42)
	_ramp(-0.713, 0.588, -0.48, -1.066, 0.42)
	for x in [-0.812, 0.688]:
		_block(x, -0.841, 0.116, 0.116, 2.34)
	_block(-4.78, -5.006, 0.8, 1.34, 0.46)
	_ramp(-5.18, -4.38, -3.42, -4.336, 0.46)
	_ramp(-5.18, -4.38, -6.59, -5.676, 0.46)
	_block(-5.12, -5.006, 0.1, 2.63, 1.32)
	for z in [-4.398, -5.614]:
		_block(-5.12, z, 0.12, 0.12, 2.42)
	# Low overhangs limit the camera without catching the player during a jump.
	_block(-0.06, -1.26, 1.82, 1.1, 2.6, 2.32, _camera)
	_block(1.32, -1.51, 5.52, 0.55, 2.6, 2.37, _camera)
	_block(-4.8, -5.006, 0.86, 6.74, 2.64, 2.4, _camera)


func _gazebo() -> void:
	_block(-0.86, -25.768, 4.86, 2.538, 0.21)
	_ramp(-1.74, -0.022, -24.05, -24.5, 0.21)
	# Walk up the open ends of the deck without jumping the 21 cm edge.
	for x in [-2.49, 0.76]:
		_ramp(x - 0.79, x + 0.79, -24.21, -24.503, 0.21)
	_ramp(24.5, 27.03, 1.89, 1.56, 0.21, true)
	for x in [-3.16, -0.86, 1.44]:
		for z in [-24.63, -26.906]:
			_block(x, z, 0.13, 0.13, 2.41)
	_block(-0.86, -26.91, 4.6, 0.11, 0.98)
	_block(-3.16, -25.77, 0.11, 2.28, 0.98)
	_block(-0.86, -25.77, 2.46, 0.79, 0.98)
	_block(-0.86, -25.01, 2.2, 0.36, 0.66)
	_block(-0.86, -26.55, 2.2, 0.42, 1.05)
	_block(-0.86, -25.77, 5.34, 3.06, 3.18, 2.31, _camera)


@onready var _camera := _camera_body()


func _camera_body() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Eaves"
	body.collision_layer = 4
	body.collision_mask = 0
	add_child(body)
	return body


func _shape(shape: Shape3D, at: Vector3, body: StaticBody3D = self) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	body.add_child(collider)


func _block(x: float, z: float, w: float, d: float, top: float, bottom := -0.12,
		body: StaticBody3D = self) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(w, top - bottom, d)
	_shape(shape, Vector3(x, (top + bottom) * 0.5, z), body)


func _round(x: float, z: float, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height + 0.1
	_shape(shape, Vector3(x, (height - 0.1) / 2.0, z))


func _ramp(left: float, right: float, start: float, end: float, height: float, side := false) -> void:
	var points := PackedVector3Array()
	for x in [left, right]:
		for z in [start, end]:
			for y in [-0.12, 0.0 if z == start else height]:
				points.append(Vector3(z, y, -x) if side else Vector3(x, y, z))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	_shape(hull, Vector3.ZERO)
