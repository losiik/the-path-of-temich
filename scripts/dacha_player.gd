extends "res://scripts/player.gd"

const EYE_HEIGHT := 1.54
const SHOULDER_HEIGHT := 1.36
var _distance := 2.85
var _first_person := false


func _ready() -> void:
	super()
	camera_arm.collision_mask = 1 | 4
	camera_arm.spring_length = _distance
	camera_arm.rotation.x = -0.16
	camera_yaw.position.y = SHOULDER_HEIGHT
	camera_yaw.rotation.y = PI
	visual.rotation.y = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_V:
		_first_person = not _first_person
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_yaw.rotate_y(-event.relative.x * 0.003)
		camera_arm.rotation.x = clampf(camera_arm.rotation.x - event.relative.y * 0.003,
				CAMERA_PITCH_MIN, 1.35 if _first_person else 0.65)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN
	]:
		var step := 0.35 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -0.35
		_distance = clampf(_distance + step, 1.1, 4.25)
		_first_person = false
	else:
		super(event)
		return
	camera_arm.spring_length = 0.0 if _first_person else _distance
	camera_yaw.position.y = EYE_HEIGHT if _first_person else SHOULDER_HEIGHT
	if not _first_person:
		camera_arm.rotation.x = minf(camera_arm.rotation.x, 0.65)


func _process(_delta: float) -> void:
	# Hide the avatar if a wall pushes the spring arm inside his head.
	visual.visible = not _first_person and camera_arm.get_hit_length() > 0.5
