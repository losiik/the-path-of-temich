extends Node2D

const Movement := preload("res://scripts/minigames/gena_hunt_movement.gd")
enum State { IDLE, RUN, JUMP, LAND, DIVE, PRONE, GET_UP }

@export var movement: Movement
@onready var sprite: Sprite2D = $Sprite

var state := State.IDLE
var _time := 0.0
var _distance := 0.0
var _left: float
var _right: float
var _x: float
var _height := 0.0
var _vertical_speed := 0.0
var _dive_lock := 0.0
var _flinch_left := 0.0
var _flinch_length := 0.0
var _hit_pose := State.IDLE
var _run_speed: float


func setup(start: Vector2, left: float, right: float, speed_multiplier := 1.0) -> void:
	# Leave room for the widest pose, including when diving against an edge.
	var margin := sprite.get_rect().size.x * 0.5
	_left = left + margin
	_right = right - margin
	_x = clampf(start.x, _left, _right)
	_run_speed = movement.run_speed * speed_multiplier
	position = Vector2(roundf(_x), start.y)
	state = State.IDLE
	_time = 0.0
	_distance = 0.0
	_height = 0.0
	_vertical_speed = 0.0
	_dive_lock = 0.0
	_flinch_left = 0.0
	_flinch_length = 0.0
	_hit_pose = State.IDLE
	sprite.flip_h = false
	_display_pose()


func contains_pixel(point: Vector2) -> bool:
	# Test the center of the displayed texel. Sprite2D applies atlas frame,
	# offset and horizontal flip. The ground shadow is a separate drawing.
	return sprite.is_visible_in_tree() and sprite.is_pixel_opaque(sprite.to_local(point + Vector2(0.5, 0.5)))


func is_reacting() -> bool:
	return _flinch_left > 0.0


func react(duration: float) -> void:
	_hit_pose = state
	_flinch_length = duration
	_flinch_left = duration
	_display_pose()


func seconds_to_edge(direction: float) -> float:
	return (_x - _left if direction < 0 else _right - _x) / _run_speed


func can_dive() -> bool:
	return _dive_lock <= 0.0 and state in [State.IDLE, State.RUN, State.LAND] and not is_reacting()


func step(delta: float, direction: float, jump: bool, dive: bool) -> void:
	_time += delta
	if is_reacting():
		_flinch_left = maxf(0.0, _flinch_left - delta)
		# A reaction must not extend a dive or suspend the jump.
		if state == State.JUMP:
			_move(delta, 0.0, false, false)
		elif state in [State.DIVE, State.PRONE, State.GET_UP]:
			_step_dive()
		_display_pose()
		return

	_dive_lock = maxf(0.0, _dive_lock - delta)
	if state in [State.DIVE, State.PRONE, State.GET_UP]:
		_step_dive()
	else:
		_move(delta, direction, jump, dive)

	_display_pose()


func _step_dive() -> void:
	match state:
		State.DIVE:
			if _time >= movement.dive_time:
				_enter(State.PRONE)
		State.PRONE:
			if _time + 0.000001 >= movement.prone_duration:
				_enter(State.GET_UP)
		State.GET_UP:
			if _time >= movement.get_up_time:
				_dive_lock = movement.prone_cooldown
				_enter(State.IDLE)


func _display_pose() -> void:
	# Only snap the display. Keep the fractional motion for the next physics tick.
	position.x = roundf(_x)
	sprite.position.y = -roundf(_height)
	sprite.frame = _pose_frame()
	if is_reacting():
		var phase := 1.0 - _flinch_left / _flinch_length
		var beat := mini(4, int(phase * 5))
		var low := _hit_pose in [State.DIVE, State.PRONE, State.GET_UP]
		if state == State.PRONE:
			sprite.frame = 27 if beat in [1, 2] else 28
		elif not low:
			sprite.frame = 22 + beat
		if _hit_pose != State.JUMP:
			var hop := 2.0 if low else 6.0
			sprite.position.y -= roundf(hop * sin(phase * PI))
	queue_redraw()


func _move(delta: float, direction: float, jump: bool, dive: bool) -> void:
	if direction != 0.0:
		sprite.flip_h = direction < 0.0
	if state != State.JUMP:
		if jump:
			_vertical_speed = sqrt(2.0 * movement.gravity * movement.jump_height)
			_enter(State.JUMP)
		elif dive and can_dive():
			_enter(State.DIVE)
			return

	var next := clampf(_x + direction * _run_speed * delta, _left, _right)
	var travel := absf(next - _x)
	_x = next
	if state == State.JUMP:
		_height += (_vertical_speed - 0.5 * movement.gravity * delta) * delta
		_vertical_speed -= movement.gravity * delta
		if _height <= 0.0:
			_height = 0.0
			_enter(State.LAND)
	elif state != State.LAND or _time >= movement.land_time:
		_enter(State.RUN if travel > 0.0 else State.IDLE)
		_distance += travel


func _enter(next: State) -> void:
	if state == next:
		return
	state = next
	_time = 0.0
	_distance = 0.0


func _pose_frame() -> int:
	# The sprite sheet uses one row, with the feet aligned to its bottom.
	match state:
		State.RUN:
			# The support foot travels nine pixels in two animation frames.
			return 2 + int(_distance / 4.5) % 6
		State.JUMP:
			var progress := _time / movement.jump_duration()
			return 8 + mini(3, int(progress * 4.0))
		State.LAND:
			return 12 + mini(1, int(_time / movement.land_time * 2.0))
		State.DIVE:
			return 14 + mini(2, int(_time / movement.dive_time * 3.0))
		State.PRONE:
			return 17 + mini(1, int(_time * 2.0 / movement.prone_duration))
		State.GET_UP:
			return 19 + mini(2, int(_time / movement.get_up_time * 3.0))
		_:
			return int(_time * 2.5) % 2


func _draw() -> void:
	var radius := 8 - roundi(3.0 * _height / movement.jump_height)
	if state == State.PRONE:
		radius = 14
	draw_rect(Rect2(-radius, -1, 2 * radius, 2), Color("34712d"))
	draw_rect(Rect2(3 - radius, 1, 2 * radius - 6, 1), Color("468726"))
