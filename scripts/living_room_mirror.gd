extends Node3D

const MIRROR_SHADER := preload("res://scenes/sanitary_mirror.gdshader")
@export var mirror_mesh_name := "Wardrobe"
@export var mirror_material_name := "Silvered mirror"
@export var mirror_normal := Vector3.LEFT
@export var reflection_height := 384
@export var mirror_range := 6.0
@export var reflection_depth := 5.0

@onready var reflection_view: SubViewport = $ReflectionViewport
@onready var reflection_camera: Camera3D = $ReflectionViewport/Camera3D

var mirror_center: Vector3
var mirror_size: Vector2
var mirror_corners: PackedVector3Array
var _normal: Vector3
var _camera_right: Vector3


func _ready() -> void:
	var wardrobe := $FurnishedModel.find_child(mirror_mesh_name, true, false) as MeshInstance3D
	var surface := _mirror_surface(wardrobe)
	if surface < 0:
		push_error("No silvered mirror surface on " + mirror_mesh_name)
		set_process(false)
		return

	_normal = mirror_normal.normalized()
	var basis := Basis.looking_at(_normal)
	_camera_right = basis.x
	var horizontal := -_camera_right
	var vertices: PackedVector3Array = wardrobe.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	var minimum := Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	var plane_depth := -INF
	for vertex in vertices:
		var point := wardrobe.to_global(vertex)
		var projected := Vector2(point.dot(horizontal), point.y)
		minimum = minimum.min(projected)
		maximum = maximum.max(projected)
		plane_depth = maxf(plane_depth, point.dot(_normal))
	var center := (minimum + maximum) * 0.5
	mirror_center = horizontal * center.x + Vector3.UP * center.y + _normal * plane_depth
	mirror_size = maximum - minimum
	var width := horizontal * (mirror_size.x * 0.5)
	var height := Vector3.UP * (mirror_size.y * 0.5)
	mirror_corners = PackedVector3Array([
		mirror_center - width - height,
		mirror_center + width - height,
		mirror_center - width + height,
		mirror_center + width + height,
	])

	reflection_view.size = Vector2i(roundi(reflection_height * mirror_size.aspect()), reflection_height)
	reflection_camera.global_basis = basis
	var material := ShaderMaterial.new()
	material.shader = MIRROR_SHADER
	material.set_shader_parameter("reflection_view", reflection_view.get_texture())
	material.set_shader_parameter("mirror_horizontal", horizontal)
	material.set_shader_parameter("mirror_center", center)
	material.set_shader_parameter("mirror_size", mirror_size)
	wardrobe.set_surface_override_material(surface, material)


func _mirror_surface(wardrobe: MeshInstance3D) -> int:
	if wardrobe != null:
		for surface in wardrobe.mesh.get_surface_count():
			var material := wardrobe.mesh.surface_get_material(surface)
			if material != null and material.resource_name == mirror_material_name:
				return surface
	return -1


func _process(_delta: float) -> void:
	var viewer := get_viewport().get_camera_3d()
	if viewer == null:
		reflection_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return

	var eye := viewer.get_camera_transform().origin
	var distance := (eye - mirror_center).dot(_normal)
	if (
		distance < 0.035
		or eye.distance_squared_to(mirror_center) > mirror_range * mirror_range
		or not _mirror_in_view(viewer)
	):
		reflection_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return

	# Clip the mirror and trace the reflected view into the room.
	var near_clip := distance + 0.008
	var scale_to_near := near_clip / distance
	var offset := Vector2((mirror_center - eye).dot(_camera_right), mirror_center.y - eye.y)
	reflection_camera.global_position = eye - _normal * (2.0 * distance)
	reflection_camera.set_frustum(mirror_size.y * scale_to_near, offset * scale_to_near, near_clip, near_clip + reflection_depth)
	reflection_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_instance_valid(reflection_view):
		reflection_view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _mirror_in_view(camera: Camera3D) -> bool:
	for plane in camera.get_frustum():
		var all_outside := true
		for corner in mirror_corners:
			if not plane.is_point_over(corner):
				all_outside = false
				break
		if all_outside:
			return false
	return true
