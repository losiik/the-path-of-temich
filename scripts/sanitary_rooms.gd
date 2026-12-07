extends Node3D

const MIRROR_SHADER := preload("res://scenes/sanitary_mirror.gdshader")
const SanitaryDoor := preload("res://scripts/sanitary_door.gd")
const ROOM_LAYER := 4
const MIRROR_LAYER := 8
const DOORWAY_LIGHT_LAYER := 16
const WORLD_LAYER := 1
const REFLECTION_HEIGHT := 512
const MIRROR_RANGE := 3.2
const DOOR_REACH := 1.2

@onready var model: Node3D = $FurnishedModel
@onready var player := get_node_or_null("../Player") as CharacterBody3D
@onready var doors: Array[SanitaryDoor] = [$BathroomDoor, $ToiletDoor]
@onready var reflection_view: SubViewport = $ReflectionViewport
@onready var reflection_camera: Camera3D = $ReflectionViewport/Camera3D

var mirror_center: Vector3
var mirror_size: Vector2
var mirror_corners: PackedVector3Array


func _ready() -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		part.layers = ROOM_LAYER
		if String(part.name).begins_with("DoorwayFinish"):
			part.layers |= DOORWAY_LIGHT_LAYER

	for door in doors:
		var leaf := model.find_child(String(door.name) + "Leaf", true, false) as MeshInstance3D
		if leaf == null:
			push_error("Missing door mesh for " + String(door.name))
			continue
		leaf.layers |= DOORWAY_LIGHT_LAYER
		door.mount_leaf(leaf)

	var left := model.find_child("VanityMirrorLeft", true, false) as MeshInstance3D
	var right := model.find_child("VanityMirrorRight", true, false) as MeshInstance3D
	if left == null or right == null:
		push_error("Missing one or both bathroom mirror doors.")
		set_process(false)
		return

	var bounds := (left.global_transform * left.get_aabb()).merge(
		right.global_transform * right.get_aabb()
	)
	mirror_center = bounds.get_center()
	mirror_center.z = bounds.end.z
	mirror_size = Vector2(bounds.size.x, bounds.size.y)
	mirror_corners = PackedVector3Array([
		Vector3(bounds.position.x, bounds.position.y, mirror_center.z),
		Vector3(bounds.end.x, bounds.position.y, mirror_center.z),
		Vector3(bounds.position.x, bounds.end.y, mirror_center.z),
		Vector3(bounds.end.x, bounds.end.y, mirror_center.z),
	])
	reflection_view.size = Vector2i(
		roundi(REFLECTION_HEIGHT * mirror_size.aspect()), REFLECTION_HEIGHT
	)
	reflection_camera.cull_mask = WORLD_LAYER | ROOM_LAYER

	var material := ShaderMaterial.new()
	material.shader = MIRROR_SHADER
	material.set_shader_parameter("reflection_view", reflection_view.get_texture())
	material.set_shader_parameter("mirror_center", Vector2(mirror_center.x, mirror_center.y))
	material.set_shader_parameter("mirror_size", mirror_size)
	for door in [left, right]:
		door.layers = MIRROR_LAYER
		door.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		door.material_override = material


func _unhandled_input(event: InputEvent) -> void:
	if player == null or not event.is_action_pressed(&"interact"):
		return

	var closest: SanitaryDoor
	var best_distance := DOOR_REACH * DOOR_REACH
	for door in doors:
		if not door.mounted:
			continue
		var offset := door.doorway_center - player.global_position
		var distance := Vector2(offset.x, offset.z).length_squared()
		if distance < best_distance:
			best_distance = distance
			closest = door

	if closest != null:
		closest.toggle()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	var viewer := get_viewport().get_camera_3d()
	if viewer == null:
		reflection_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return

	var eye := viewer.get_camera_transform().origin
	var distance := eye.z - mirror_center.z
	if distance < 0.035 or eye.distance_squared_to(mirror_center) > MIRROR_RANGE * MIRROR_RANGE:
		reflection_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if not _mirror_in_view(viewer):
		reflection_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return

	# The reflected eye sits behind the mirror. Fit the near plane to the
	# doors so the wall behind them is clipped and perspective stays continuous.
	var near_clip := distance + 0.008
	var scale_to_near := near_clip / distance
	var offset := Vector2(eye.x - mirror_center.x, mirror_center.y - eye.y) * scale_to_near
	reflection_camera.global_position = Vector3(eye.x, eye.y, mirror_center.z - distance)
	reflection_camera.set_frustum(mirror_size.y * scale_to_near, offset, near_clip, near_clip + 5.0)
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
