extends Node3D

signal generator_alarm(index: int, started: bool)

const Batch := preload("res://scripts/dacha_mesh_batch.gd")
const Catacombs := preload("res://scripts/dacha_catacombs.gd")
const Maze := preload("res://scripts/dacha_maze.gd")
const Player := preload("res://scripts/dacha_player.gd")
const Audio := preload("res://scripts/dacha_maze_audio.gd")
const GeneratorQte := preload("res://scripts/dacha_generator_qte.gd")
const NONE := -1
const EXIT := -3
const FIRST_TARGET := 1
const OUTSIDE := Vector3(0, 0, 0.79)
const INSIDE := Vector3(0, 0, -0.07)
const EYE := Vector3(0, 1.50, 0.065)
const OPEN_ANGLE := -1.60
const EXPLOSION := preload("res://assets/dacha/maze_sfx/generator_explosion.res")

enum LockerState { FREE, ENTERING, HIDDEN, EXITING }

class Locker:
	var body: StaticBody3D
	var door: Node3D
	var door_shape: CollisionShape3D

class Station:
	var room: Node3D
	var generator: Node3D
	var lever: Node3D
	var indicator: MeshInstance3D
	var lamp: OmniLight3D
	var motor: AudioStreamPlayer3D
	var lockers: Array[Locker] = []
	var powered := false

var _stations: Array[Station] = []
var _player: Player
var _normal_camera: Camera3D
var _locker_camera: Camera3D
var _locker_state := LockerState.FREE
var _occupied: Locker
var _starting := false
var _qte: GeneratorQte
var _generator_index := 0
var _lever_motion: Tween
var _locker_motion: Tween
var _inspection_motion: Tween
var _inspected: Locker
var _effects: AudioStreamPlayer3D
var _engine: AudioStreamWAV
var _switch: AudioStreamWAV
var _creak: AudioStreamWAV
var _fault: AudioStreamPlayer3D
var _green := Color("78e29a")
var _red := Color("f25040")
var _off_material: StandardMaterial3D
var _on_material: StandardMaterial3D
var _metal := Catacombs._stone("6f7267")
var _enamel := Catacombs._stone("475d57")
var _dark := Catacombs._color("232726")
var _edge := Catacombs._color("9f9e8d")
var _warning := Catacombs._color("c58d50")


func setup(maze: Maze, body: Player, camera: Camera3D, sounds: Array[AudioStreamWAV]) -> void:
	_player = body
	_normal_camera = camera
	_metal.metallic = 0.35
	_enamel.metallic = 0.16
	_metal.uv1_scale = Vector3.ONE * 2.3
	_enamel.uv1_scale = Vector3.ONE * 1.9
	_off_material = _indicator_material(_red)
	_on_material = _indicator_material(_green)
	_engine = sounds[Audio.Cue.ENGINE]
	_switch = sounds[Audio.Cue.SWITCH]
	_creak = sounds[Audio.Cue.LOCKER]
	_qte = GeneratorQte.new()
	add_child(_qte)
	_qte.resolved.connect(_generator_result)
	_effects = AudioStreamPlayer3D.new()
	_effects.unit_size = 2.0
	_effects.max_distance = 13.0
	add_child(_effects)
	_fault = AudioStreamPlayer3D.new()
	_fault.stream = EXPLOSION
	_fault.volume_db = -2.0
	_fault.unit_size = 3.0
	_fault.max_distance = 16.0
	add_child(_fault)
	_locker_camera = Camera3D.new()
	_locker_camera.name = "LockerCamera"
	_locker_camera.near = 0.025
	_locker_camera.fov = 58.0
	add_child(_locker_camera)
	for cell: Vector2i in Maze.GENERATOR_ROOMS:
		_build_station(maze, cell)


func apply_quality(quality: int) -> void:
	_metal.normal_enabled = quality >= 3
	_enamel.normal_enabled = quality >= 3


func powered_count() -> int:
	var count := 0
	for station in _stations:
		count += int(station.powered)
	return count


func all_powered() -> bool:
	return _stations.all(func(station: Station) -> bool: return station.powered)


func occupies_player() -> bool:
	return _locker_state != LockerState.FREE


func is_hidden() -> bool:
	return _locker_state == LockerState.HIDDEN


func is_entering() -> bool:
	return _locker_state == LockerState.ENTERING


func occupied_locker() -> Locker:
	return _occupied


func empty_locker(index: int) -> Locker:
	var lockers := _stations[index].lockers
	return lockers[1] if lockers[0] == _occupied else lockers[0]


func inspect_locker(locker: Locker) -> void:
	_inspected = locker
	locker.door_shape.set_deferred("disabled", true)
	_play(_creak, locker.body, -6.0)
	_inspection_motion = _motion()
	_inspection_motion.tween_property(locker.door, "rotation:y", OPEN_ANGLE, 0.30)


func close_inspected_locker() -> void:
	var locker := _inspected
	if locker == null:
		return
	_inspected = null
	if _inspection_motion != null:
		_inspection_motion.kill()
	_inspection_motion = _motion()
	_inspection_motion.tween_property(locker.door, "rotation:y", 0.0, 0.25)
	_inspection_motion.tween_callback(_close_door.bind(locker))


func pursuit_target() -> Vector3:
	if occupies_player():
		return _occupied.body.to_global(OUTSIDE)
	return _player.global_position


func is_starting() -> bool:
	return _starting


func is_qte_active() -> bool:
	return _qte.active


func attempt_qte() -> void:
	_qte.press()


func patrol_point(index: int, offset: Vector3) -> Vector3:
	return _stations[index].room.to_global(offset)


func generator_focus(index: int) -> Vector3:
	return _stations[index].generator.to_global(Vector3(0, 0.87, 0.28))


func target(can_start: bool, can_hide: bool) -> int:
	if occupies_player():
		return EXIT if is_hidden() else NONE
	if absf(_player.global_position.y - Maze.CHECKPOINT.y) > 0.27:
		return NONE
	var best := NONE
	var best_distance := 0.98 * 0.98
	for i in _stations.size():
		var station := _stations[i]
		if can_start and not (_starting or station.powered):
			var gap := _reach_distance(station.generator)
			if gap < best_distance:
				best_distance = gap
				best = FIRST_TARGET + i * 3
		if not can_hide:
			continue
		for slot in station.lockers.size():
			var locker_gap := _reach_distance(station.lockers[slot].body)
			if locker_gap < best_distance:
				best_distance = locker_gap
				best = FIRST_TARGET + i * 3 + slot + 1
	return best


func action_text(which: int) -> String:
	if which == EXIT:
		return "Выйти из шкафчика"
	if _is_locker_target(which):
		return "Спрятаться в шкафчике"
	return "Опустить рычаг · Генератор %d" % (_station_index(which) + 1)


func interact(which: int) -> void:
	if which == EXIT:
		_leave_locker()
	elif _is_locker_target(which):
		var slot := (which - FIRST_TARGET) % 3 - 1
		_enter_locker(_stations[_station_index(which)].lockers[slot])
	else:
		_generator_index = _station_index(which)
		_starting = true
		_player.set_physics_process(false)
		_player.play_interaction_motion(false)
		_qte.start()


func cancel_locker() -> void:
	if not occupies_player():
		return
	if _locker_motion != null:
		_locker_motion.kill()
	_close_door(_occupied)
	_occupied = null
	_locker_state = LockerState.FREE
	_player.locker_view = false
	_player.play_interaction_motion(false)
	_player.set_physics_process(true)
	_normal_camera.make_current()


func reset_after_capture() -> void:
	var keep_power := all_powered()
	cancel_locker()
	if _qte.active:
		_qte.cancel()
		_player.set_physics_process(true)
	if _lever_motion != null:
		_lever_motion.kill()
	if _inspection_motion != null:
		_inspection_motion.kill()
	_inspected = null
	_starting = false
	_effects.stop()
	_fault.stop()
	for station in _stations:
		for locker in station.lockers:
			_close_door(locker)
		station.powered = keep_power
		station.lever.rotation.x = 1.27 if keep_power else -0.87
		station.lamp.light_energy = 0.62
		_show_power(station)


func _station_index(which: int) -> int:
	return floori(float(which - FIRST_TARGET) / 3.0)


func _is_locker_target(which: int) -> bool:
	return (which - FIRST_TARGET) % 3 != 0


func _reach_distance(object: Node3D) -> float:
	var front := object.to_local(_player.global_position)
	if front.z < 0.24:
		return INF
	var target_point := object.to_global(Vector3(0, 0, 0.36))
	var toward := target_point - _player.global_position
	toward.y = 0.0
	if toward.length_squared() > 0.09 and (-_player.camera_yaw.global_basis.z).dot(toward.normalized()) < 0.13:
		return INF
	return toward.length_squared()


func _generator_result(success: bool) -> void:
	var station := _stations[_generator_index]
	_player.set_physics_process(true)
	if not success:
		_starting = false
		_fault.global_position = station.generator.global_position + Vector3.UP
		_fault.play()
		station.lamp.light_energy = 2.4
		_lever_motion = create_tween().set_parallel(true)
		station.lever.rotation.x = -0.43
		_lever_motion.tween_property(station.lever, "rotation:x", -0.87, 0.26)
		_lever_motion.tween_property(station.lamp, "light_energy", 0.62, 0.32)
		generator_alarm.emit(_generator_index, false)
		return

	_play(_switch, station.generator, -3.0)
	_lever_motion = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_lever_motion.tween_property(station.lever, "rotation:x", 1.27, 0.30)
	_lever_motion.finished.connect(func() -> void:
		_starting = false
		station.powered = true
		_show_power(station)
		generator_alarm.emit(_generator_index, true)
	)


func _show_power(station: Station) -> void:
	station.indicator.material_override = _on_material if station.powered else _off_material
	station.lamp.light_color = _green if station.powered else _red
	if station.powered:
		station.motor.play()
	else:
		station.motor.stop()


func _enter_locker(locker: Locker) -> void:
	_locker_state = LockerState.ENTERING
	_occupied = locker
	_player.set_physics_process(false)
	_player.play_interaction_motion(true)
	var outside := locker.body.to_global(OUTSIDE)
	var inside := locker.body.to_global(INSIDE)
	var outward := locker.body.global_basis.z
	var view := _look_out(locker)
	var near_door := Transform3D(view.basis, outside + Vector3.UP * 1.48)
	_locker_camera.environment = _normal_camera.environment
	_locker_camera.global_transform = _normal_camera.global_transform
	_locker_camera.reset_physics_interpolation()
	_locker_camera.make_current()
	locker.door_shape.set_deferred("disabled", true)
	_play(_creak, locker.body, -8.0)
	_locker_motion = _motion()
	_locker_motion.tween_property(locker.door, "rotation:y", OPEN_ANGLE, 0.30)
	_locker_motion.parallel().tween_property(_player, "global_position", outside, 0.30)
	_locker_motion.parallel().tween_property(_player.visual, "rotation:y",
		lerp_angle(_player.visual.rotation.y, atan2(outward.x, outward.z), 1.0), 0.30)
	_locker_motion.parallel().tween_property(_locker_camera, "global_transform", near_door, 0.30)
	_locker_motion.tween_callback(func() -> void: _player.locker_view = true)
	var halfway := view.interpolate_with(near_door, 0.48)
	halfway.origin.y -= 0.045
	_locker_motion.tween_property(_locker_camera, "global_transform", halfway, 0.19)
	_locker_motion.parallel().tween_property(_player, "global_position", outside.lerp(inside, 0.57), 0.19)
	_locker_motion.tween_property(_locker_camera, "global_transform", view, 0.18)
	_locker_motion.parallel().tween_property(_player, "global_position", inside, 0.18)
	_locker_motion.tween_callback(func() -> void: _player.play_interaction_motion(false))
	_locker_motion.tween_property(locker.door, "rotation:y", 0.0, 0.25)
	_locker_motion.tween_callback(func() -> void:
		_close_door(locker)
		_locker_state = LockerState.HIDDEN
		_play(_switch, locker.body, -14.0)
	)


func _leave_locker() -> void:
	_locker_state = LockerState.EXITING
	var locker := _occupied
	var outside := locker.body.to_global(OUTSIDE)
	var view := _look_out(locker)
	var near_door := Transform3D(view.basis, outside + Vector3.UP * 1.48)
	locker.door_shape.set_deferred("disabled", true)
	_play(_creak, locker.body, -8.0)
	_locker_motion = _motion()
	_locker_motion.tween_property(locker.door, "rotation:y", OPEN_ANGLE, 0.28)
	_locker_motion.tween_callback(func() -> void: _player.play_interaction_motion(true))
	_locker_motion.tween_property(_locker_camera, "global_transform", near_door, 0.36)
	_locker_motion.parallel().tween_property(_player, "global_position", outside, 0.36)
	_locker_motion.tween_property(locker.door, "rotation:y", 0.0, 0.26)
	_locker_motion.parallel().tween_method(func(blend: float) -> void:
		_locker_camera.global_transform = near_door.interpolate_with(_normal_camera.global_transform, blend)
	, 0.0, 1.0, 0.26)
	_locker_motion.finished.connect(cancel_locker)


func _look_out(locker: Locker) -> Transform3D:
	var basis := locker.body.global_basis
	var toward_pair := basis.x * -signf(locker.body.position.x) * 0.18
	var facing := (basis.z + toward_pair - Vector3.UP * 0.06).normalized()
	return Transform3D(Basis.looking_at(facing), locker.body.to_global(EYE))


func _motion() -> Tween:
	return create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _close_door(locker: Locker) -> void:
	locker.door.rotation.y = 0.0
	locker.door_shape.set_deferred("disabled", false)


func _play(stream: AudioStream, object: Node3D, volume: float) -> void:
	_effects.global_position = object.global_position + Vector3.UP
	_effects.stream = stream
	_effects.volume_db = volume
	_effects.play()


func _build_station(maze: Maze, cell: Vector2i) -> void:
	var station := Station.new()
	station.room = Node3D.new()
	station.room.name = "ServiceRoom%d" % (_stations.size() + 1)
	station.room.position = maze.center(cell)
	station.room.rotation.y = PI / 2.0 if cell.x < 0 else -PI / 2.0
	add_child(station.room)
	station.generator = _body(station.room, "Generator", Vector3(0.97, 0, 0.81))
	station.generator.rotation.y = -PI / 2.0
	_build_generator(station, _stations.size() + 1)
	for slot in 2:
		var locker := Locker.new()
		locker.body = _body(station.room, "Locker%d" % (slot + 1), Vector3(-0.57 + slot * 1.14, 0, -0.86))
		_build_locker(locker)
		station.lockers.append(locker)
	_stations.append(station)


func _build_generator(station: Station, number: int) -> void:
	var body := station.generator as StaticBody3D
	var batch := Batch.new()
	batch.box(Vector3(0, 0.16, 0.027), Vector3(1.02, 0.15, 0.64), _dark)
	batch.box(Vector3(0, 0.63, 0), Vector3(0.91, 0.88, 0.56), _enamel)
	batch.box(Vector3(0, 1.07, 0), Vector3(0.97, 0.095, 0.59), _metal)
	batch.box(Vector3(-0.22, 0.65, 0.29), Vector3(0.40, 0.55, 0.060), _dark)
	for i in 7:
		batch.box(Vector3(-0.22, 0.43 + i * 0.073, 0.33), Vector3(0.36, 0.026, 0.035), _edge)
	batch.box(Vector3(0.26, 0.77, 0.30), Vector3(0.24, 0.53, 0.10), _metal)
	batch.box(Vector3(0.26, 0.87, 0.356), Vector3(0.081, 0.31, 0.029), _dark)
	for x in [-0.40, 0.40]:
		for height in [0.23, 1.0]:
			batch.oval(Vector3(x, height, 0.295), Vector3(0.06, 0.057, 0.032), _edge)
	batch.rod(Vector3(-0.34, 1.06, -0.15), Vector3(-0.34, 1.57, -0.15), 0.061, _dark)
	batch.rod(Vector3(-0.34, 1.57, -0.15), Vector3(-0.34, 1.57, -0.36), 0.061, _dark)
	batch.rod(Vector3(0.34, 0.20, -0.15), Vector3(0.34, 0.05, 0.37), 0.021, _warning)
	_mount(batch, body, "Housing")
	_box_shape(body, Vector3(0, 0.57, 0), Vector3(1.02, 1.14, 0.65))
	station.lever = Node3D.new()
	station.lever.position = Vector3(0.26, 0.81, 0.38)
	station.lever.rotation.x = -0.87
	body.add_child(station.lever)
	var handle := Batch.new()
	handle.rod(Vector3.ZERO, Vector3(0, 0.31, 0), 0.026, _edge)
	handle.rod(Vector3(-0.083, 0.32, 0), Vector3(0.083, 0.32, 0), 0.038, _warning)
	_mount(handle, station.lever, "Lever")
	var lens := Batch.new()
	lens.oval(Vector3(0.08, 1.21, 0.29), Vector3(0.15, 0.14, 0.07), _off_material)
	station.indicator = _mount(lens, body, "Status")
	station.lamp = OmniLight3D.new()
	station.lamp.position = Vector3(0.08, 1.20, 0.45)
	station.lamp.omni_range = 1.15
	station.lamp.light_energy = 0.62
	station.lamp.light_color = _red
	station.lamp.light_cull_mask = Catacombs.LIGHT_LAYER | 1
	body.add_child(station.lamp)
	station.motor = AudioStreamPlayer3D.new()
	station.motor.position.y = 0.70
	station.motor.stream = _engine
	station.motor.volume_db = -17.0
	station.motor.unit_size = 2.0
	station.motor.max_distance = 9.0
	body.add_child(station.motor)
	_plate(body, "ГЕНЕРАТОР %02d" % number, Vector3(-0.11, 0.994, 0.307), 0.00115)


func _build_locker(slot: Locker) -> void:
	var locker := slot.body
	var box := Batch.new()
	for x in [-0.405, 0.405]:
		var at := Vector3(x, 0.965, -0.015)
		var size := Vector3(0.055, 1.93, 0.61)
		box.box(at, size, _metal)
		_box_shape(locker, at, size)
	for y in [0.025, 1.91]:
		box.box(Vector3(0, y, -0.015), Vector3(0.81, 0.05, 0.61), _dark)
	box.box(Vector3(0, 0.97, -0.307), Vector3(0.81, 1.93, 0.043), _metal)
	_box_shape(locker, Vector3(0, 0.97, -0.307), Vector3(0.81, 1.93, 0.043))
	_mount(box, locker, "Shell")
	slot.door = Node3D.new()
	slot.door.position = Vector3(-0.383, 0, 0.302)
	locker.add_child(slot.door)
	var leaf := Batch.new()
	for x in [0.051, 0.711]:
		leaf.box(Vector3(x, 0.971, 0), Vector3(0.103, 1.86, 0.032), _enamel)
	leaf.box(Vector3(0.381, 0.683, 0), Vector3(0.558, 1.28, 0.032), _enamel)
	leaf.box(Vector3(0.381, 1.755, 0), Vector3(0.558, 0.29, 0.032), _enamel)
	# The four gaps are open mesh, so the first-person camera sees the actual room.
	for y in [1.385, 1.465, 1.545]:
		leaf.box(Vector3(0.381, y, 0), Vector3(0.558, 0.039, 0.033), _enamel)
		leaf.box(Vector3(0.381, y + 0.018, 0.021), Vector3(0.551, 0.012, 0.021), _metal)
	for y in [0.28, 1.71]:
		leaf.rod(Vector3(0.025, y - 0.064, 0.037), Vector3(0.025, y + 0.064, 0.037), 0.025, _edge)
	leaf.box(Vector3(0.649, 0.94, 0.029), Vector3(0.098, 0.227, 0.018), _dark)
	leaf.rod(Vector3(0.649, 0.87, 0.075), Vector3(0.649, 1.02, 0.075), 0.023, _edge)
	_mount(leaf, slot.door, "SlottedDoor")
	slot.door_shape = _box_shape(locker, Vector3(0, 0.96, 0.302), Vector3(0.765, 1.86, 0.05))
	_plate(slot.door, "ИНВЕНТАРЬ", Vector3(0.38, 1.741, 0.025), 0.00125)


func _body(parent: Node3D, title: String, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_mask = 0
	body.position = at
	parent.add_child(body)
	return body


func _box_shape(body: StaticBody3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.position = at
	collider.shape = shape
	body.add_child(collider)
	return collider


func _indicator_material(color: Color) -> StandardMaterial3D:
	var material := Catacombs._color("dedfd2")
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	return material


func _plate(parent: Node3D, title: String, at: Vector3, pixel_size: float) -> void:
	var label := Label3D.new()
	label.text = title
	label.position = at
	label.pixel_size = pixel_size
	label.font_size = 27
	label.outline_size = 4
	label.modulate = Color("e4cfa6")
	label.layers = Catacombs.LIGHT_LAYER
	parent.add_child(label)


func _mount(batch: Batch, parent: Node3D, title: String) -> MeshInstance3D:
	var mesh := batch.mount(parent, title)
	mesh.layers = Catacombs.LIGHT_LAYER
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh
