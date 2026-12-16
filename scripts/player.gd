extends CharacterBody3D

enum Posture { STANDING, CRAWLING, SITTING, LYING }

# Godot imports the -loop suffix as a loop flag and removes it from the name.
const WALK := &"Walk"
const RUN := &"Run"
const CRAWL := &"Crawl"
const SIT := &"Sit"
const LIE := &"Lie"
const FIGHT := &"Fight"
const JUMP := &"Jump"
const IDLE := &"Idle"
const CRAWL_REST := &"poses/CrawlRest"

const WALK_SPEED := 1.65
const RUN_SPEED := 3.4
const CRAWL_SPEED := 0.85
const GRAVITY := 18.0
const JUMP_SPEED := 2.8
const CAMERA_PITCH_MIN := -1.25
const CAMERA_PITCH_MAX := -0.08
const STICK_LOOK_SPEED := 2.65
# Takeoff and first foot contact in the source animation.
const JUMP_TAKEOFF := 0.30
const JUMP_LANDING := 0.80

@export_range(0.1, 10.0, 0.05) var jump_speed := JUMP_SPEED
@export var fall_reset_height := -3.0

@onready var visual: Node3D = $Visual
@onready var animations: AnimationPlayer = $Visual/Model/AnimationPlayer
@onready var camera_yaw: Node3D = $CameraYaw
@onready var camera_arm: SpringArm3D = $CameraYaw/CameraArm
@onready var spawn: Transform3D = global_transform

var posture := Posture.STANDING
var one_shot: StringName = &""
var jump_pending := false
var _checkpoint_position: Vector3


func _ready() -> void:
	_checkpoint_position = global_position
	animations.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	var poses := AnimationLibrary.new()
	poses.add_animation(&"CrawlRest", _pose_from(animations.get_animation(CRAWL), 0.0))
	animations.add_animation_library(&"poses", poses)
	animations.animation_finished.connect(_on_animation_finished)
	_play(IDLE, 0.0)
	animations.advance(0.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
		and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_camera(event.relative * 0.003)
	elif is_on_floor() and one_shot == &"":
		_read_stance_and_actions(event)


func _physics_process(delta: float) -> void:
	var look := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	_rotate_camera(look * look.length() * STICK_LOOK_SPEED * delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	if jump_pending and animations.current_animation_position >= JUMP_TAKEOFF:
		jump_pending = false
		if is_on_floor():
			velocity.y = jump_speed
			# Fit the airborne frames to the existing physical jump.
			var flight_time := 2.0 * jump_speed / GRAVITY + delta
			animations.speed_scale = (JUMP_LANDING - JUMP_TAKEOFF) / flight_time

	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_backward")
	var direction := camera_yaw.transform.basis * Vector3(input.x, 0.0, input.y)
	var running := Input.is_action_pressed(&"run")
	var speed := RUN_SPEED if running else WALK_SPEED
	if posture == Posture.CRAWLING:
		speed = CRAWL_SPEED
	if posture in [Posture.SITTING, Posture.LYING] or one_shot == FIGHT:
		direction = Vector3.ZERO

	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not direction.is_zero_approx():
		# The model faces local +Z.
		var heading := atan2(direction.x, direction.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, heading, minf(delta * 18.0, 1.0))

	move_and_slide()
	if one_shot == JUMP and (is_on_floor() or animations.current_animation_position >= JUMP_LANDING):
		animations.speed_scale = 1.0
	if global_position.y < fall_reset_height:
		global_transform = spawn
		velocity = Vector3.ZERO
	if is_on_floor():
		_checkpoint_position = global_position

	if one_shot == &"" and is_on_floor():
		var moving := Vector2(get_real_velocity().x, get_real_velocity().z).length() > 0.08
		_play(_movement_clip(moving, running))


func make_checkpoint() -> Dictionary:
	return {
		"position": _checkpoint_position,
		"angles": Vector3(camera_yaw.rotation.y, camera_arm.rotation.x, visual.rotation.y),
	}


func restore_checkpoint(checkpoint: Dictionary) -> void:
	var saved_position: Variant = checkpoint.get("position")
	if saved_position is Vector3 and saved_position.is_finite():
		global_position = saved_position
		_checkpoint_position = saved_position
	var angles: Variant = checkpoint.get("angles")
	if angles is Vector3 and angles.is_finite():
		camera_yaw.rotation.y = angles.x
		camera_arm.rotation.x = clampf(angles.y, CAMERA_PITCH_MIN, CAMERA_PITCH_MAX)
		visual.rotation.y = angles.z


func _rotate_camera(amount: Vector2) -> void:
	camera_yaw.rotate_y(-amount.x)
	camera_arm.rotation.x = clampf(
		camera_arm.rotation.x - amount.y, CAMERA_PITCH_MIN, CAMERA_PITCH_MAX
	)


func _read_stance_and_actions(event: InputEvent) -> void:
	if event.is_action_pressed(&"crawl"):
		_toggle_posture(Posture.CRAWLING)
	elif event.is_action_pressed(&"sit"):
		_toggle_posture(Posture.SITTING)
	elif event.is_action_pressed(&"lie"):
		_toggle_posture(Posture.LYING)

	if posture != Posture.STANDING:
		return
	if event.is_action_pressed(&"jump"):
		jump_pending = true
		one_shot = JUMP
		_play(JUMP)
	elif Input.is_action_just_pressed_by_event(&"fight", event):
		one_shot = FIGHT
		_play(FIGHT)


func _toggle_posture(next_posture: Posture) -> void:
	posture = Posture.STANDING if posture == next_posture else next_posture


func _movement_clip(moving: bool, running: bool) -> StringName:
	match posture:
		Posture.CRAWLING:
			return CRAWL if moving else CRAWL_REST
		Posture.SITTING:
			return SIT
		Posture.LYING:
			return LIE
	if moving:
		return RUN if running else WALK
	return IDLE


func _play(clip: StringName, blend: float = 0.14) -> void:
	if animations.current_animation != clip:
		animations.play(clip, blend)


func _on_animation_finished(clip: StringName) -> void:
	if clip == one_shot:
		one_shot = &""
		jump_pending = false
		animations.speed_scale = 1.0


func _pose_from(source: Animation, time: float) -> Animation:
	var pose := Animation.new()
	pose.length = 1.0
	pose.loop_mode = Animation.LOOP_LINEAR
	for track in source.get_track_count():
		var value: Variant
		var track_type := source.track_get_type(track)
		match track_type:
			Animation.TYPE_POSITION_3D:
				value = source.position_track_interpolate(track, time)
			Animation.TYPE_ROTATION_3D:
				value = source.rotation_track_interpolate(track, time)
			Animation.TYPE_SCALE_3D:
				value = source.scale_track_interpolate(track, time)
			_:
				continue
		var pose_track := pose.add_track(track_type)
		pose.track_set_path(pose_track, source.track_get_path(track))
		pose.track_insert_key(pose_track, 0.0, value)
	return pose
