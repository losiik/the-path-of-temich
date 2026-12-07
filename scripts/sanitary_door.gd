extends AnimatableBody3D

const SWING_SPEED := 3.8
const INTERACTION_GROUP := &"apartment_door"

@export var open_angle_degrees := 0.0
@onready var leaf_collision: CollisionShape3D = $CollisionShape3D

var doorway_center: Vector3
var _closed_angle: float
var _target_angle: float
var _open := false
var _swing_query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	set_physics_process(false)
	_swing_query.shape = leaf_collision.shape
	_swing_query.margin = 0.015
	# The player's capsule uses physics layer 2.
	_swing_query.collision_mask = 2


func mount_leaf(leaf: MeshInstance3D) -> void:
	global_transform = leaf.global_transform
	leaf.reparent(self, false)
	leaf.transform = Transform3D.IDENTITY
	doorway_center = to_global(leaf_collision.position)
	_closed_angle = rotation.y
	_target_angle = _closed_angle
	add_to_group(INTERACTION_GROUP)


func toggle() -> void:
	_open = not _open
	_target_angle = deg_to_rad(open_angle_degrees) if _open else _closed_angle
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	var next_angle := move_toward(rotation.y, _target_angle, SWING_SPEED * delta)
	var next_pose := global_transform
	next_pose.basis = next_pose.basis.rotated(Vector3.UP, next_angle - rotation.y)
	_swing_query.transform = next_pose * leaf_collision.transform
	if not get_world_3d().direct_space_state.intersect_shape(_swing_query, 1).is_empty():
		return

	rotation.y = next_angle
	if is_equal_approx(next_angle, _target_angle):
		set_physics_process(false)
