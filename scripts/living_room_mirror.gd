extends Node3D

const MIRROR_SHADER := preload("res://scenes/sanitary_mirror.gdshader")
const MIRROR_MATERIAL := "Silvered mirror"
const NORMAL := Vector3.LEFT
const CAMERA_RIGHT := Vector3.FORWARD
const REFLECTION_HEIGHT := 384
const MIRROR_RANGE := 6.0

@onready var reflection_view: SubViewport = $ReflectionViewport
@onready var reflection_camera: Camera3D = $ReflectionViewport/Camera3D

var mirror_center: Vector3
var mirror_size: Vector2
var mirror_corners: PackedVector3Array


func _ready() -> void:
	var wardrobe := $FurnishedModel.find_child("Wardrobe", true, false) as MeshInstance3D
	var surface := _mirror_surface(wardrobe)
	if surface < 0:
		push_error("The living-room wardrobe has no silvered mirror surface.")
		set_process(false)
		return

	var vertices: PackedVector3Array = wardrobe.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	var bounds := AABB(wardrobe.to_global(vertices[0]), Vector3.ZERO)
	for vertex in vertices:
		bounds = bounds.expand(wardrobe.to_global(vertex))
	mirror_center = bounds.get_center()
	mirror_center.x = bounds.position.x
	mirror_size = Vector2(bounds.size.z, bounds.size.y)
	mirror_corners = PackedVector3Array([
		Vector3(mirror_center.x, bounds.position.y, bounds.position.z),
		Vector3(mirror_center.x, bounds.position.y, bounds.end.z),
		Vector3(mirror_center.x, bounds.end.y, bounds.position.z),
		Vector3(mirror_center.x, bounds.end.y, bounds.end.z),
	])

	reflection_view.size = Vector2i(roundi(REFLECTION_HEIGHT * mirror_size.aspect()), REFLECTION_HEIGHT)
	reflection_camera.global_basis = Basis.looking_at(NORMAL)
	var material := ShaderMaterial.new()
	material.shader = MIRROR_SHADER
	material.set_shader_parameter("reflection_view", reflection_view.get_texture())
	material.set_shader_parameter("mirror_horizontal", -CAMERA_RIGHT)
	material.set_shader_parameter("mirror_center", Vector2(mirror_center.z, mirror_center.y))
	material.set_shader_parameter("mirror_size", mirror_size)
	wardrobe.set_surface_override_material(surface, material)


func _mirror_surface(wardrobe: MeshInstance3D) -> int:
	if wardrobe != null:
		for surface in wardrobe.mesh.get_surface_count():
			var material := wardrobe.mesh.surface_get_material(surface)
			if material != null and material.resource_name == MIRROR_MATERIAL:
				return surface
	return -1


func _process(_delta: float) -> void:
	var viewer := get_viewport().get_camera_3d()
	if viewer == null:
		reflection_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return

	var eye := viewer.get_camera_transform().origin
	var distance := (eye - mirror_center).dot(NORMAL)
	if (
		distance < 0.035
		or eye.distance_squared_to(mirror_center) > MIRROR_RANGE * MIRROR_RANGE
		or not _mirror_in_view(viewer)
	):
		reflection_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return

	# Clip the wardrobe itself and project only the room in front of the mirror.
	var near_clip := distance + 0.008
	var scale_to_near := near_clip / distance
	var offset := Vector2((mirror_center - eye).dot(CAMERA_RIGHT), mirror_center.y - eye.y)
	reflection_camera.global_position = eye - NORMAL * (2.0 * distance)
	reflection_camera.set_frustum(mirror_size.y * scale_to_near, offset * scale_to_near, near_clip, near_clip + 5.0)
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
