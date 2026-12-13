extends ColorRect

const Runner := preload("res://scripts/minigames/gena_hunt_runner.gd")
const Bot := preload("res://scripts/minigames/gena_hunt_bot.gd")
const BotProfile := preload("res://scripts/minigames/gena_hunt_bot_profile.gd")
const Feedback := preload("res://scripts/minigames/gena_hunt_feedback.gd")
const Shooting := preload("res://scripts/minigames/gena_hunt_shooting.gd")
const HuntMatch := preload("res://scripts/minigames/gena_hunt_match.gd")
const Phase := HuntMatch.Phase
const Cover := Feedback.Cover

@export var shooting: Shooting
@export var bot_profiles: Array[BotProfile] = []
@export_group("Testing")
@export var manual_runner := false

@onready var _screen: SubViewportContainer = $Screen
@onready var _world: SubViewport = $Screen/World
@onready var _yard := $Screen/World/Environment
@onready var _crosshair: Sprite2D = %Crosshair
@onready var _runner: Runner = %Runner
@onready var _barrels: Array[Sprite2D] = [%Barrel, %RightBarrel]
@onready var _pine: Sprite2D = %PineTrunk
@onready var _feedback: Feedback = %Feedback

var _previous_mouse_mode: Input.MouseMode
var _bot := Bot.new()
var _game: HuntMatch


func _ready() -> void:
	_previous_mouse_mode = Input.mouse_mode
	_game = HuntMatch.new(shooting)
	_feedback.bind_match(_game)
	get_viewport().size_changed.connect(_fit_screen)
	_fit_screen()
	_refresh_phase()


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
	if _game.phase == Phase.PLAYING and not _game.paused:
		_aim(get_viewport().get_mouse_position())


func _refresh_phase(entering := false) -> void:
	if entering and _game.phase == Phase.COUNTDOWN:
		var profile: BotProfile
		if not bot_profiles.is_empty():
			profile = bot_profiles[mini(_game.wave, bot_profiles.size() - 1)]
		_bot.setup(profile if profile != null else BotProfile.new())
		_runner.setup(%Ground.position, %LeftBoundary.position.x, %RightBoundary.position.x,
				shooting.wave_speed(_game.wave))
		_crosshair.position = Vector2(_world.size) / 2.0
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
	var field := Vector2(_world.size.x, Feedback.BAR_Y)
	_crosshair.position = pixel.floor().clamp(Vector2.ZERO, field - Vector2.ONE)
	return Rect2(Vector2.ZERO, field).has_point(pixel)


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
	if event is InputEventMouseMotion:
		if playing:
			_aim(event.position)
		else:
			_feedback.hover(_pixel(event.position))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		if not event.pressed:
			return
		if playing:
			if _aim(event.position):
				_shoot()
		elif _game.paused or _game.phase != Phase.COUNTDOWN:
			var pixel := _pixel(event.position)
			if Feedback.CONFIRM.has_point(pixel):
				_confirm()
			elif Feedback.MENU.has_point(pixel):
				_return_to_menu()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_P and _game.phase in [Phase.PLAYING, Phase.COUNTDOWN]:
			_game.toggle_pause()
			_refresh_phase()
		elif event.physical_keycode == KEY_R and _game.phase == Phase.MATCH_RESULTS:
			_confirm()
		elif not playing and not _game.paused and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_confirm()
		else:
			return
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if _game.paused:
		return
	var before := _game.phase
	if before == Phase.PLAYING:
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
	if not manual_runner:
		_bot.step(delta, _runner)
		return
	var direction := Input.get_axis(&"move_left", &"move_right")
	var jump := Input.is_action_just_pressed(&"jump")
	var dive := Input.is_action_just_pressed(&"lie") or Input.is_action_just_pressed(&"move_backward")
	_runner.step(delta, direction, jump, dive)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_menu()


func _return_to_menu() -> void:
	get_tree().change_scene_to_file(GameSession.MAIN_MENU)
