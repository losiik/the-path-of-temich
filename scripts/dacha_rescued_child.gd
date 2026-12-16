extends Node3D

const Batch := preload("res://scripts/dacha_mesh_batch.gd")
const Tools := preload("res://scripts/dacha_tool_racks.gd")
const Catacombs := preload("res://scripts/dacha_catacombs.gd")
const MODELS := [
	preload("res://assets/dacha/rescue/anya.scn"),
	preload("res://assets/dacha/rescue/misha.scn"),
]

enum Motion { WAITING, RUNNING, CLIMBING }
var _body: Node3D
var _skeleton: Skeleton3D
var _upper_arms: Array[int] = []
var _forearms: Array[int] = []
var _thighs: Array[int] = []
var _shins: Array[int] = []
var _head: int
var _back: int
var _restraint: Node3D
var _motion := Motion.WAITING
var _clock := 0.0
var _last_position := Vector3.ZERO


func build(index: int) -> void:
	_body = MODELS[index].instantiate()
	add_child(_body)
	_skeleton = _body.find_children("*", "Skeleton3D", true, false)[0]
	for suffix in ["_L", "_R"]:
		_upper_arms.append(_skeleton.find_bone("upperarm01" + suffix))
		_forearms.append(_skeleton.find_bone("lowerarm01" + suffix))
		_thighs.append(_skeleton.find_bone("upperleg01" + suffix))
		_shins.append(_skeleton.find_bone("lowerleg01" + suffix))
	_head = _skeleton.find_bone("head")
	_back = _skeleton.find_bone("spine03")
	for mesh: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = Catacombs.LIGHT_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var iron := Tools._finish("44433a", 0.42)
	var chain := Batch.new()
	var ankle := _skeleton.get_bone_global_rest(_skeleton.find_bone("foot_L")).origin
	ankle.y = maxf(0.10, ankle.y + 0.015)
	_ring(chain, ankle, 0.062, 0.015, iron, Vector3.UP, Vector3.RIGHT)
	var previous := ankle + Vector3(0.044, 0, -0.050)
	for i in 8:
		var link := previous + Vector3(0.039, -0.008 if i < 6 else 0.025, -0.039)
		var cross_axis := Vector3.UP if i % 2 == 0 else Vector3(0.707, 0, 0.707)
		_ring(chain, link, 0.039, 0.009, iron, cross_axis, Vector3(0.707, 0, -0.707))
		previous = link
	_restraint = chain.mount(self, "AnkleChain")
	_restraint.layers = Catacombs.LIGHT_LAYER
	_restraint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_last_position = position
	_update_pose(1.0)


func _ring(batch: Batch, at: Vector3, radius: float, thickness: float, material: Material,
		normal: Vector3, direction: Vector3) -> void:
	var lateral := normal.cross(direction).normalized()
	for i in 8:
		var a := i * TAU / 8.0
		var b := (i + 1) * TAU / 8.0
		var start := at + direction * radius * cos(a) + lateral * radius * 0.82 * sin(a)
		var end := at + direction * radius * cos(b) + lateral * radius * 0.82 * sin(b)
		batch.rod(start, end, thickness, material)


func free_chain() -> void:
	_restraint.queue_free()


func move_along(points: Array[Vector3], speed: float, motion := Motion.RUNNING) -> void:
	_motion = motion
	var sequence := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var start := position
	for goal in points:
		sequence.tween_property(self, "position", goal, maxf(0.06, start.distance_to(goal) / speed))
		start = goal
	await sequence.finished
	_motion = Motion.WAITING


func _process(delta: float) -> void:
	_clock = fmod(_clock + delta, TAU * 10.0)
	var movement := position - _last_position
	movement.y = 0.0
	if _motion == Motion.CLIMBING:
		rotation.y = PI
	elif movement.length_squared() > 0.000002:
		rotation.y = lerp_angle(rotation.y, atan2(movement.x, movement.z), minf(delta * 15.0, 1.0))
	_update_pose(minf(delta * 16.0, 1.0))
	_last_position = position


func _update_pose(blend: float) -> void:
	var running := _motion == Motion.RUNNING
	var climbing := _motion == Motion.CLIMBING
	var cycle := sin(_clock * (15.0 if running else 8.0))
	var breath := sin(_clock * 2.6)
	var rise := absf(cycle) * 0.022 if running else breath * 0.004
	_body.position.y = lerpf(_body.position.y, rise, blend)
	_pose(_back, Vector3(0.13 if running else -0.07 if climbing else 0.04, cycle * 0.105 if running else 0.0, 0.0), blend)
	_pose(_head, Vector3(-0.15 if climbing else 0.03, breath * 0.11 if _motion == Motion.WAITING else 0.0, 0.018), blend)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var step := cycle * side
		var shoulder := Vector3(-0.04, 0.0, -side * 0.40)
		var elbow := Vector3(-0.10, 0.0, 0.0)
		var hip := Vector3.ZERO
		var knee := Vector3.ZERO
		if running:
			shoulder.x = step * 0.61
			elbow.x = -0.55 - maxf(0.0, -step) * 0.33
			hip.x = -step * 0.64
			knee.x = 0.15 + pow(maxf(0.0, -step), 2.0) * 0.77
		elif climbing:
			shoulder.x = -1.49 + step * 0.43
			shoulder.z = -side * 0.26
			elbow.x = -0.43 - maxf(0.0, step) * 0.35
			hip.x = -0.27 - maxf(0.0, step) * 0.39
			knee.x = 0.45 + maxf(0.0, step) * 0.39
		else:
			shoulder.x += breath * 0.026 * side
		_pose(_upper_arms[i], shoulder, blend)
		_pose(_forearms[i], elbow, blend)
		_pose(_thighs[i], hip, blend)
		_pose(_shins[i], knee, blend)


func _pose(bone: int, rotation_euler: Vector3, blend: float) -> void:
	var pose := _skeleton.get_bone_pose_rotation(bone)
	var target := _skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() * Quaternion.from_euler(rotation_euler)
	_skeleton.set_bone_pose_rotation(bone, pose.slerp(target, blend))
