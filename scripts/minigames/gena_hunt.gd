extends ColorRect

const Runner := preload("res://scripts/minigames/gena_hunt_runner.gd")
const Feedback := preload("res://scripts/minigames/gena_hunt_feedback.gd")
const Shooting := preload("res://scripts/minigames/gena_hunt_shooting.gd")
const HuntMatch := preload("res://scripts/minigames/gena_hunt_match.gd")
const Phase := HuntMatch.Phase
const Cover := Feedback.Cover
const DuelControls := preload("res://scripts/minigames/duel_controls.gd")
const AIM_SPEED := 190.0

@export var shooting: Shooting

@onready var controls: DuelControls = $DuelControls
@onready var _screen: SubViewportContainer = $Screen
@onready var _world: SubViewport = $Screen/World
@onready var _yard := $Screen/World/Environment
@onready var _crosshair: Sprite2D = %Crosshair
@onready var _runner: Runner = %Runner
@onready var _barrels: Array[Sprite2D] = [%Barrel, %RightBarrel]
@onready var _pine: Sprite2D = %PineTrunk
@onready var _feedback: Feedback = %Feedback

var _previous_mouse_mode: Input.MouseMode
var _game: HuntMatch
var _cursor := Vector2.ZERO
var _jump := false
var _dive := false
var _menu_selected := false


func _ready() -> void:
	_previous_mouse_mode = Input.mouse_mode
	_game = HuntMatch.new(shooting)
	_feedback.bind_match(_game)
	get_viewport().size_changed.connect(_fit_screen)
	_fit_screen()
	_refresh_phase()
	controls.disconnected.connect(_pad_lost)
	controls.devices_changed.connect(_refresh_phase)


func _pad_lost() -> void:
	if not _game.paused and _game.phase in [Phase.COUNTDOWN, Phase.PLAYING]:
		_game.toggle_pause()


func _exit_tree() -> void:
	Input.mouse_mode = _previous_mouse_mode


func _fit_screen() -> void:
	# The main project already scales its canvas. Snap in window pixels.
	var canvas_scale := get_viewport().get_final_transform().get_scale()
	var available := size * canvas_scale
	var resolution := Vector2(_world.size)
	var fit := available / resolution
	var factor := minf(fit.x, fit.y)
	if factor >= 1.0:
		factor = floorf(factor)
	_screen.scale = Vector2.ONE * factor / canvas_scale
	_screen.position = ((available - resolution * factor) * 0.5).floor() / canvas_scale
	if _game.phase == Phase.PLAYING and not _game.paused and not controls.has_pad(0):
		_aim(get_viewport().get_mouse_position())


func _refresh_phase(entering := false) -> void:
	_jump = false
	_dive = false
	_menu_selected = false
	_feedback.shooter_pad = controls.has_pad(0)
	_feedback.runner_pad = controls.has_pad(1)
	if entering and _game.phase == Phase.COUNTDOWN:
		_runner.setup(%Ground.position, %LeftBoundary.position.x, %RightBoundary.position.x,
				shooting.wave_speed(_game.wave))
		_place_cursor(Vector2(_world.size) / 2.0)
		_crosshair.self_modulate = Color.WHITE
	var field_active := _game.phase in [Phase.COUNTDOWN, Phase.PLAYING] and not _game.paused
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if field_active else Input.MOUSE_MODE_VISIBLE
	_yard.set_field(field_active, _game.paused)
	_runner.visible = _game.phase == Phase.PLAYING
	_crosshair.visible = _runner.visible and not _game.paused and _game.shots_left() > 0
	_feedback.refresh_phase()


func _confirm() -> void:
	var before := _game.phase
	if _game.paused:
		_game.toggle_pause()
	elif _game.phase == Phase.WAVE_RESULTS:
		_game.continue_wave()
	elif _game.phase in [Phase.INSTRUCTIONS, Phase.MATCH_RESULTS]:
		_game.start()
	else:
		return
	_refresh_phase(_game.phase != before)


func _pixel(viewport_point: Vector2) -> Vector2:
	return _screen.get_global_transform_with_canvas().affine_inverse() * viewport_point


func _aim(viewport_point: Vector2) -> bool:
	var pixel := _pixel(viewport_point)
	_place_cursor(pixel)
	return Rect2(0, 0, _world.size.x, Feedback.BAR_Y).has_point(pixel)


func _place_cursor(point: Vector2) -> void:
	_cursor = point.clamp(Vector2.ZERO, Vector2(_world.size.x - 1, Feedback.BAR_Y - 1))
	_crosshair.position = _cursor.floor()


func _aim_with_pad(delta: float) -> void:
	var direction := controls.stick(0, true)
	if direction.is_zero_approx():
		direction = controls.stick(0)
	if not direction.is_zero_approx():
		_place_cursor(_cursor + direction * direction.length() * AIM_SPEED * delta)


func _cover_at(point: Vector2) -> Cover:
	# Only solid foreground sprites cover the runner. Foliage and shadows stay decorative.
	var center := point + Vector2(0.5, 0.5)
	for barrel in _barrels:
		if barrel.is_visible_in_tree() and barrel.is_pixel_opaque(barrel.to_local(center)):
			return Cover.BARREL
	if _pine.is_visible_in_tree() and _pine.is_pixel_opaque(_pine.to_local(center)):
		return Cover.TREE
	return Cover.NONE


func _shoot() -> void:
	if not _game.can_fire() or _runner.is_reacting():
		return
	# Resolve immediately, before the next physics step can change the pose.
	var point := _crosshair.position
	var cover := _cover_at(point)
	var hit := cover == Cover.NONE and _runner.contains_pixel(point)
	_game.register_shot(hit, _runner.state)
	if hit:
		_runner.react(shooting.hit_reaction_duration)
	_feedback.show_shot(point, cover)
	_crosshair.self_modulate = Feedback.HIT if hit else Feedback.MISS


func _input(event: InputEvent) -> void:
	var playing := _game.phase == Phase.PLAYING and not _game.paused
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel") \
			or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_P):
		get_viewport().set_input_as_handled()
		if _game.phase in [Phase.PLAYING, Phase.COUNTDOWN]:
			_game.toggle_pause()
			_refresh_phase()
		elif event.is_action_pressed(&"ui_cancel"):
			_return_to_menu()
		return
	if event is InputEventJoypadMotion or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		_pad_input(event, playing)
		return
	if event is InputEventMouseMotion:
		if playing:
			if not controls.has_pad(0):
				_aim(event.position)
		else:
			_feedback.hover(_pixel(event.position))
			_menu_selected = Feedback.MENU.has_point(_pixel(event.position))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		if not event.pressed:
			return
		if playing:
			if not controls.has_pad(0) and _aim(event.position):
				_shoot()
		elif _game.paused or _game.phase != Phase.COUNTDOWN:
			var pixel := _pixel(event.position)
			if Feedback.CONFIRM.has_point(pixel):
				_confirm()
			elif Feedback.MENU.has_point(pixel):
				_return_to_menu()
	elif event is InputEventKey and event.pressed and not event.echo:
		if playing:
			if event.physical_keycode in [KEY_W, KEY_SPACE, KEY_UP]:
				_jump = true
			elif event.physical_keycode in [KEY_S, KEY_Z, KEY_DOWN]:
				_dive = true
		elif event.physical_keycode == KEY_R and _game.phase == Phase.MATCH_RESULTS:
			_confirm()
		elif event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_confirm()
		else:
			return
		get_viewport().set_input_as_handled()


func _pad_input(event: InputEvent, playing: bool) -> void:
	var slot := controls.slot_for(event)
	var fire := controls.trigger_pressed(event, slot)
	if playing:
		if slot == 0 and fire:
			_shoot()
		elif slot == 1 and event is InputEventJoypadButton and event.pressed:
			if event.button_index in [JOY_BUTTON_A, JOY_BUTTON_DPAD_UP]:
				_jump = true
			elif event.button_index in [JOY_BUTTON_X, JOY_BUTTON_DPAD_DOWN]:
				_dive = true
	elif _game.paused or _game.phase != Phase.COUNTDOWN:
		if event.is_action_pressed(&"ui_accept"):
			if _menu_selected:
				_return_to_menu()
			else:
				_confirm()
		elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
			_menu_selected = event.is_action_pressed(&"ui_right")
			_feedback.hover((Feedback.MENU if _menu_selected else Feedback.CONFIRM).get_center())


func _physics_process(delta: float) -> void:
	if _game.paused:
		return
	var before := _game.phase
	if before == Phase.PLAYING:
		_aim_with_pad(delta)
		_step_runner(delta)
	_game.tick(delta, _runner.state)
	if _game.phase != before:
		_refresh_phase(true)
	elif before in [Phase.PLAYING, Phase.COUNTDOWN, Phase.WAVE_RESULTS]:
		if before == Phase.PLAYING and _game.shots_left() == 0:
			_crosshair.hide()
		if _game.shot_age >= shooting.burst_duration:
			_crosshair.self_modulate = Feedback.GOLD if _game.is_reloading() else Color.WHITE
		_feedback.queue_redraw()


func _step_runner(delta: float) -> void:
	if _game.shots_left() == 0:
		_runner.step(delta, 0.0, false, false)
		return
	var direction := controls.horizontal(1, KEY_A, KEY_D)
	if is_zero_approx(direction):
		direction = int(Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_LEFT))
	_runner.step(delta, direction, _jump, _dive)
	_jump = false
	_dive = false


func _return_to_menu() -> void:
	get_tree().change_scene_to_file(GameSession.MAIN_MENU)
