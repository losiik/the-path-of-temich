extends Control

const Controls := preload("res://scripts/roach_controls.gd")
const ROACH := preload("res://assets/roach_game/roach.png")
const POOP := preload("res://assets/roach_game/poop.png")
const CUTOUT := preload("res://scenes/roach_cutout.gdshader")
const ROACH_MUSIC_PATH := "res://assets/roach_game/roach_music.mp3"
const FIELD_SIZE := Vector2(1280.0, 720.0)
const ROACH_COUNT := 21
const ROACH_SCALE := 0.185
const SLIPPER_SPEED := 575.0
const HIT_RADIUS := 52.0
const WINDUP := 0.075
const COOLDOWN := 0.32
const START_POSITIONS := [Vector2(400.0, 400.0), Vector2(880.0, 485.0)]
const KEYBOARD_MOVEMENT := [
	[KEY_A, KEY_D, KEY_W, KEY_S],
	[KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN],
]

enum Phase { INTRO, RUNNING, PAUSED, RESULTS }


class Slipper:
	var position := Vector2.ZERO
	var direction := Vector2.ZERO
	var windup := 0.0
	var cooldown := 0.0
	var flash := 0.0


class Runner:
	var sprite: Node2D
	var start: Vector2
	var finish: Vector2
	var duration: float
	var sway: float
	var age := 0.0
	var is_poop := false

	func advance(delta: float) -> void:
		age += delta
		var progress := clampf(age / duration, 0.0, 1.0)
		var path := finish - start
		var normal := path.normalized().orthogonal()
		var offset := sin(progress * TAU * 1.45) * sin(progress * PI) * sway
		var next := start.lerp(finish, progress) + normal * offset
		var movement := next - sprite.position
		if is_poop:
			sprite.rotation = sin(age * 8.5) * 0.12
		elif movement.length_squared() > 0.01:
			sprite.rotation = movement.angle() + 0.70
		sprite.position = next



@onready var _field: Control = $Field
@onready var _arena = $Field/Arena
@onready var _controls_menu = $Field/RoachControls
@onready var _overlay: Control = $Field/RoundOverlay
@onready var _play: Button = %Play
@onready var _settings: Button = %Settings
@onready var _tally_roach: Sprite2D = $Field/HUD/Tally/Roach

var _phase := Phase.INTRO
var _players := [Slipper.new(), Slipper.new()]
var _runners: Array[Runner] = []
var _stains: Array[Dictionary] = []
var _scores := [0, 0]
var _roach_kills := [0, 0]
var _spawn_in := 0.0
var _rng := RandomNumberGenerator.new()
var _roach_material := ShaderMaterial.new()
var _use_gamepads := false
var _devices: Array[int] = []
var _music: AudioStreamPlayer


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_roach_material.shader = CUTOUT
	_tally_roach.texture = ROACH
	_tally_roach.material = _roach_material
	_arena.players = _players
	_arena.stains = _stains
	_reset_slippers()
	resized.connect(_fit_field)
	Input.joy_connection_changed.connect(_controller_changed)
	_controls_menu.back_pressed.connect(_close_settings)
	_play.pressed.connect(_play_pressed)
	_settings.pressed.connect(_open_settings)
	%Menu.pressed.connect(_return_to_menu)
	_setup_music()
	_fit_field()
	_update_scores()
	_show_overlay()


func _fit_field() -> void:
	var factor := minf(size.x / FIELD_SIZE.x, size.y / FIELD_SIZE.y)
	_field.scale = Vector2.ONE * factor
	_field.position = (size - FIELD_SIZE * factor) * 0.5


func _input(event: InputEvent) -> void:
	if _controls_menu.visible:
		if event.is_action_pressed(&"ui_cancel"):
			_close_settings()
			get_viewport().set_input_as_handled()
		return
	var options_pressed := event.is_action_pressed(&"pause")
	if event.is_action_pressed(&"ui_cancel") or options_pressed:
		if _phase == Phase.RUNNING:
			_pause_round()
		elif _phase == Phase.PAUSED:
			_play_pressed()
		elif event.is_action_pressed(&"ui_cancel"):
			_return_to_menu()
		get_viewport().set_input_as_handled()
		return
	if _phase != Phase.RUNNING:
		return
	var player_index := -1
	if _use_gamepads and event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A:
		player_index = _devices.find(event.device)
	elif not _use_gamepads and event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE:
				player_index = 0
			KEY_ENTER, KEY_KP_ENTER:
				player_index = 1
	if player_index >= 0 and player_index < _players.size():
		var player: Slipper = _players[player_index]
		if player.cooldown <= 0.0:
			player.windup = WINDUP
			player.cooldown = COOLDOWN
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if _phase == Phase.RUNNING or _phase == Phase.RESULTS:
		for i in range(_stains.size() - 1, -1, -1):
			_stains[i].time -= delta
			if _stains[i].time <= 0.0:
				_stains.remove_at(i)
	if _phase != Phase.RUNNING:
		_arena.queue_redraw()
		return

	var striking: Array[int] = []
	for i in _players.size():
		var player: Slipper = _players[i]
		player.direction = _movement(i)
		player.position += player.direction * SLIPPER_SPEED * delta
		player.position = player.position.clamp(Vector2(24, 55), FIELD_SIZE - Vector2(24, 22))
		player.cooldown = maxf(0.0, player.cooldown - delta)
		player.flash = maxf(0.0, player.flash - delta)
		if player.windup > 0.0:
			player.windup = maxf(0.0, player.windup - delta)
			if player.windup == 0.0:
				player.flash = 0.18
				striking.append(i)

	for runner in _runners:
		runner.advance(delta)
	_resolve_strikes(striking)
	if _phase == Phase.RUNNING:
		for i in range(_runners.size() - 1, -1, -1):
			if _runners[i].age >= _runners[i].duration:
				_remove_runner(i)
		_advance_spawns(delta)
	_arena.queue_redraw()


func _advance_spawns(delta: float) -> void:
	_spawn_in -= delta
	var remaining := ROACH_COUNT - _total_hits()
	var active := _active_roach_count()
	if remaining > 0:
		if _spawn_in <= 0.0 and active < mini(2, remaining):
			_spawn_runner_pair()
			_spawn_in = _rng.randf_range(1.7, 2.5)
		return
	if active > 0 or _finish_if_decided():
		return
	# Clear old penalty targets before each tiebreak attempt.
	for i in range(_runners.size() - 1, -1, -1):
		if _runners[i].is_poop:
			_remove_runner(i)
	if _spawn_in <= 0.0:
		_spawn_runner_pair()
		_spawn_in = _rng.randf_range(1.2, 1.8)


func _movement(index: int) -> Vector2:
	if _use_gamepads:
		var device := _devices[index]
		var stick := Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		var distance := stick.length()
		if distance <= 0.19:
			return Vector2.ZERO
		return stick / distance * clampf((distance - 0.19) / 0.81, 0.0, 1.0)
	var keys: Array = KEYBOARD_MOVEMENT[index]
	return Vector2(
		int(Input.is_physical_key_pressed(keys[1])) - int(Input.is_physical_key_pressed(keys[0])),
		int(Input.is_physical_key_pressed(keys[3])) - int(Input.is_physical_key_pressed(keys[2]))
	).normalized()


func _spawn_runner_pair() -> void:
	_spawn_runner(false)
	_spawn_runner(true)


func _spawn_runner(is_poop: bool) -> void:
	var runner := Runner.new()
	runner.is_poop = is_poop
	var edge := _rng.randi_range(0, 3)
	var lane := _rng.randf_range(0.20, 0.80)
	runner.start = _edge_point(edge, lane)
	var finish_edge := (edge + 2) % 4
	if _rng.randf() < 0.45:
		runner.finish = _edge_point(finish_edge, lane)
	else:
		finish_edge = (edge + _rng.randi_range(1, 3)) % 4
		runner.finish = _edge_point(finish_edge, _rng.randf_range(0.15, 0.85))
		if runner.start.distance_to(runner.finish) < 585.0:
			finish_edge = (edge + 2) % 4
			runner.finish = _edge_point(finish_edge, 1.0 - lane)
	runner.duration = runner.start.distance_to(runner.finish) / _rng.randf_range(244.0, 301.0)
	runner.sway = _rng.randf_range(-32.0, 32.0)
	if is_poop:
		runner.start = _poop_companion_point(runner.start, edge)
		runner.finish = _poop_companion_point(runner.finish, finish_edge)
		runner.sway = -runner.sway * 0.8
		runner.duration *= _rng.randf_range(0.94, 1.06)
	runner.sprite = _make_runner_sprite(is_poop)
	runner.sprite.position = runner.start
	if not is_poop:
		runner.sprite.rotation = (runner.finish - runner.start).angle() + 0.70
	else:
		runner.sprite.rotation = _rng.randf_range(-0.12, 0.12)
	$Field/Runners.add_child(runner.sprite)
	_runners.append(runner)


func _make_runner_sprite(is_poop: bool) -> Node2D:
	if is_poop:
		var poop := Sprite2D.new()
		poop.texture = POOP
		poop.scale = _poop_scale()
		poop.z_as_relative = true
		return poop
	var sprite := Sprite2D.new()
	sprite.texture = ROACH
	sprite.material = _roach_material
	sprite.offset = Vector2(64, -24)
	sprite.scale = Vector2.ONE * ROACH_SCALE
	return sprite


func _poop_scale() -> Vector2:
	var roach_size: Vector2 = ROACH.get_size() * ROACH_SCALE
	var poop_size: Vector2 = POOP.get_size()
	# half the roach size, keep aspect ratio
	var s := minf(roach_size.x / maxf(poop_size.x, 1.0), roach_size.y / maxf(poop_size.y, 1.0)) * 0.5
	return Vector2.ONE * s


func _poop_companion_point(point: Vector2, edge: int) -> Vector2:
	var offset := Vector2.ZERO
	match edge:
		0:
			offset = Vector2(84.0, 34.0)
		1:
			offset = Vector2(-34.0, 84.0)
		2:
			offset = Vector2(-84.0, -34.0)
		_:
			offset = Vector2(34.0, -84.0)
	return point + offset


func _edge_point(edge: int, lane: float) -> Vector2:
	match edge:
		0:
			return Vector2(lane * FIELD_SIZE.x, -58.0)
		1:
			return Vector2(FIELD_SIZE.x + 58.0, lane * FIELD_SIZE.y)
		2:
			return Vector2(lane * FIELD_SIZE.x, FIELD_SIZE.y + 58.0)
		_:
			return Vector2(-58.0, lane * FIELD_SIZE.y)


func _resolve_strikes(striking: Array[int]) -> void:
	if striking.is_empty():
		return
	for i in range(_runners.size() - 1, -1, -1):
		var runner := _runners[i]
		var position_on_wall := runner.sprite.position
		if not Rect2(Vector2.ZERO, FIELD_SIZE).has_point(position_on_wall):
			continue
		var best_distance := HIT_RADIUS * HIT_RADIUS
		var hitter := -1
		for index in striking:
			var distance := position_on_wall.distance_squared_to(_players[index].position)
			if distance < best_distance or (distance == best_distance and index == _total_hits() % 2):
				best_distance = distance
				hitter = index
		if hitter >= 0:
			_scores[hitter] += -1 if runner.is_poop else 1
			if not runner.is_poop:
				_roach_kills[hitter] += 1
			_stains.append({
				"position": position_on_wall,
				"angle": _rng.randf_range(0.0, TAU),
				"time": 3.0,
				"is_poop": runner.is_poop,
			})
			_remove_runner(i)
			_update_scores()
			if _finish_if_decided():
				return


func _remove_runner(index: int) -> void:
	var runner := _runners[index]
	runner.sprite.hide()
	runner.sprite.queue_free()
	_runners.remove_at(index)


func _clear_runners() -> void:
	for i in range(_runners.size() - 1, -1, -1):
		_remove_runner(i)


func _reset_slippers() -> void:
	for i in _players.size():
		_players[i].position = START_POSITIONS[i]


func _play_pressed() -> void:
	_use_gamepads = Controls.read_mode() == Controls.GAMEPADS
	_devices = Input.get_connected_joypads()
	if _use_gamepads and _devices.size() < 2:
		_show_overlay()
		return
	var should_restart_music := _phase != Phase.PAUSED
	if should_restart_music:
		_clear_runners()
		_scores = [0, 0]
		_roach_kills = [0, 0]
		_stains.clear()
		_spawn_in = 0.75
		_reset_slippers()
		_update_scores()
	for player: Slipper in _players:
		player.windup = 0.0
		player.cooldown = 0.0
		player.flash = 0.0
	_phase = Phase.RUNNING
	_overlay.hide()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_sync_music(should_restart_music)


func _pause_round() -> void:
	_phase = Phase.PAUSED
	_sync_music()
	_show_overlay()


func _controller_changed(device: int, connected: bool) -> void:
	if _phase == Phase.RUNNING and _use_gamepads and not connected and _devices.find(device) in [0, 1]:
		_pause_round()
	elif _phase != Phase.RUNNING and not _controls_menu.visible:
		_show_overlay()


func _show_overlay() -> void:
	match _phase:
		Phase.INTRO:
			%RoundTitle.text = "Тараканы"
			%RoundDetail.text = "«Таракан утащил мои 15 ₽ за бачок!» — Лёха. Не хлопай по какашкам: -1 очко."
			_play.text = "Начать раунд"
		Phase.PAUSED:
			%RoundTitle.text = "Пауза"
			%RoundDetail.text = "Тёмыч %d  ·  Лёха %d" % _scores
			_play.text = "Продолжить"
		Phase.RESULTS:
			var winner := "Тёмыч победил!" if _scores[0] > _scores[1] else "Лёха победил!"
			%RoundTitle.text = "Ничья!" if _scores[0] == _scores[1] else winner
			%RoundDetail.text = "Тёмыч %d  ·  Лёха %d" % _scores
			_play.text = "Ещё раунд"
	_overlay.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var gamepads := Controls.read_mode() == Controls.GAMEPADS
	var needs_gamepads := gamepads and Input.get_connected_joypads().size() < 2
	_play.disabled = needs_gamepads
	_settings.disabled = false
	%Menu.disabled = false
	if needs_gamepads:
		%RoundStatus.text = "Подключи два геймпада или выбери клавиатуру в настройках."
	elif _phase == Phase.RESULTS:
		%RoundStatus.text = "Тараканов убито: %d (цель %d). Ничьей быть не может." % [_total_hits(), ROACH_COUNT]
	elif gamepads:
		%RoundStatus.text = "Левый стик — движение · ✕ — удар · Options — пауза"
	else:
		%RoundStatus.text = "Тёмыч — WASD и пробел   ·   Лёха — стрелки и Enter. Какашка = -1 очко"
	var focus := _settings if needs_gamepads else _play
	focus.grab_focus()


func _open_settings() -> void:
	_overlay.hide()
	_controls_menu.open()
	_sync_music()


func _close_settings() -> void:
	_controls_menu.hide()
	_show_overlay()
	_settings.grab_focus()


func _update_scores() -> void:
	%TemychScore.text = str(_scores[0])
	%LexaScore.text = str(_scores[1])
	%TotalScore.text = "%d / %d" % [_total_hits(), ROACH_COUNT]


func _finish_if_decided() -> bool:
	if _total_hits() < ROACH_COUNT or _scores[0] == _scores[1]:
		return false
	_clear_runners()
	_phase = Phase.RESULTS
	_sync_music()
	_show_overlay()
	return true


func _total_hits() -> int:
	return _roach_kills[0] + _roach_kills[1]


func _active_roach_count() -> int:
	var count := 0
	for runner in _runners:
		if not runner.is_poop:
			count += 1
	return count


func _setup_music() -> void:
	if not ResourceLoader.exists(ROACH_MUSIC_PATH):
		return
	var stream = load(ROACH_MUSIC_PATH)
	if stream == null:
		return
	_music = AudioStreamPlayer.new()
	_music.stream = stream
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music)
	_music.finished.connect(_on_music_finished)


func _on_music_finished() -> void:
	if _phase == Phase.RUNNING and _music != null:
		_music.play()


func _sync_music(restart: bool = false) -> void:
	if _music == null:
		return
	if _phase == Phase.RUNNING:
		if restart:
			_music.stop()
			_music.play()
		elif not _music.playing:
			_music.play()
		else:
			_music.stream_paused = false
	else:
		_music.stream_paused = false
		if _music.playing:
			_music.stop()


func _return_to_menu() -> void:
	if _music != null:
		_music.stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
