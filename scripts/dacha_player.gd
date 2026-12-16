extends "res://scripts/player.gd"

const EYE_HEIGHT := 1.54
const SHOULDER_HEIGHT := 1.36
const TRAP_KNEEL := preload("res://assets/dacha/trap_kneel.res")
const TRAPPED_BOOT := Vector3(-0.134, 0.0, 0.470)
var _distance := 2.85
var _first_person := false
var _trapped := false
var _camera_before_trap := Vector2.ZERO
var locker_view := false
var climbing := false


func _ready() -> void:
	super()
	camera_arm.collision_mask = 1 | 4
	camera_arm.spring_length = _distance
	camera_arm.rotation.x = -0.16
	camera_yaw.position.y = SHOULDER_HEIGHT
	camera_yaw.rotation.y = PI
	visual.rotation.y = 0.0
	animations.get_animation_library(&"poses").add_animation(&"TrapKneel", TRAP_KNEEL)


func _rotate_camera(amount: Vector2) -> void:
	camera_yaw.rotate_y(-amount.x)
	camera_arm.rotation.x = clampf(camera_arm.rotation.x - amount.y,
			CAMERA_PITCH_MIN, 1.35 if _first_person else 0.65)


func _unhandled_input(event: InputEvent) -> void:
	if not is_physics_processing():
		return
	var pad: bool = event is InputEventJoypadButton and event.pressed
	if (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_V) \
			or (pad and event.button_index == JOY_BUTTON_Y):
		_first_person = not _first_person
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_camera(event.relative * 0.003)
		return
	elif (event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]) \
			or (pad and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]):
		var farther: bool = event.button_index == (JOY_BUTTON_RIGHT_SHOULDER if pad else MOUSE_BUTTON_WHEEL_DOWN)
		_distance = clampf(_distance + (0.35 if farther else -0.35), 1.1, 4.25)
		_first_person = false
	else:
		super(event)
		return
	camera_arm.spring_length = 0.0 if _first_person else _distance
	camera_yaw.position.y = EYE_HEIGHT if _first_person else SHOULDER_HEIGHT
	if not _first_person:
		camera_arm.rotation.x = minf(camera_arm.rotation.x, 0.65)
	get_viewport().set_input_as_handled()


func reset_after_capture(entrance: Vector3) -> void:
	restore_checkpoint({"position": entrance, "angles": Vector3(PI, -0.12, 0.0)})
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	jump_pending = false
	one_shot = &""
	posture = Posture.STANDING
	animations.speed_scale = 1.0
	_play(IDLE)


func kneel_in_trap(at: Vector3) -> void:
	_trapped = true
	velocity = Vector3.ZERO
	jump_pending = false
	one_shot = &""
	posture = Posture.STANDING
	animations.speed_scale = 1.0
	set_physics_process(false)
	var toward := at - global_position
	toward.y = 0.0
	if toward.length_squared() > 0.018:
		visual.rotation.y = atan2(toward.x, toward.z)
	var boot_offset := TRAPPED_BOOT.rotated(Vector3.UP, visual.rotation.y)
	global_position = Vector3(at.x, global_position.y, at.z) - boot_offset
	reset_physics_interpolation()
	_camera_before_trap = Vector2(camera_yaw.position.y, camera_arm.rotation.x)
	camera_yaw.position.y = 0.84
	camera_arm.spring_length = minf(_distance, 2.45)
	camera_arm.rotation.x = -0.23
	_play(&"poses/TrapKneel", 0.20)


func release_from_trap() -> void:
	_trapped = false
	camera_yaw.position.y = _camera_before_trap.x
	camera_arm.rotation.x = _camera_before_trap.y
	camera_arm.spring_length = 0.0 if _first_person else _distance
	_play(IDLE, 0.21)
	set_physics_process(true)


func _process(_delta: float) -> void:
	# Hide the avatar if a wall pushes the spring arm inside his head.
	visual.visible = (not locker_view and not climbing
		and (_trapped or not _first_person) and camera_arm.get_hit_length() > 0.5)


func play_interaction_motion(walking: bool) -> void:
	velocity = Vector3.ZERO
	jump_pending = false
	one_shot = &""
	posture = Posture.STANDING
	animations.speed_scale = 1.0
	_play(WALK if walking else IDLE, 0.16)


func climb_ladder(entry: Vector3, rung_end: Vector3, landing: Vector3) -> void:
	if climbing:
		return
	climbing = true
	set_physics_process(false)
	velocity = Vector3.ZERO
	jump_pending = false
	one_shot = &""
	posture = Posture.STANDING
	animations.speed_scale = 1.0
	_play(IDLE)
	camera_arm.spring_length = 0.0
	camera_yaw.position.y = EYE_HEIGHT
	camera_yaw.rotation.y = 0.0
	camera_arm.rotation.x = -0.11 if entry.y > rung_end.y else 0.14
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "global_position", entry, 0.43).set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "global_position", rung_end, 2.12)
	tween.tween_property(self, "global_position", landing, 0.39).set_trans(Tween.TRANS_SINE)
	await tween.finished
	climbing = false
	camera_arm.spring_length = 0.0 if _first_person else _distance
	camera_yaw.position.y = EYE_HEIGHT if _first_person else SHOULDER_HEIGHT
	camera_arm.rotation.x = -0.16
	set_physics_process(true)
