extends Control

const DriveAudio := preload("res://scripts/pakhra_audio.gd")
const ROUND_COUNT := 7
const LOCAL_ROUND_SECONDS := 20.0
const HIGHWAY_ROUND_SECONDS := 40.0
const COURTYARD_ROUND_SECONDS := 40.0
const SPEED := 8.5
const COURTYARD_SPEED := 6.2
const PEDESTRIAN_NOTICE_SECONDS := 2.0
const ROUND_NAMES := [
	"Майская улица",
	"Дорога к Калужскому шоссе",
	"Калужское шоссе · Въезд",
	"Калужское шоссе · Эстакада",
	"Калужское шоссе · Поворот",
	"Ясенево · Вильнюсская",
	"Ясенево · Первый подъезд",
]
const WAVE_WINDOWS := [Vector2(1.7, 2.9), Vector2(7.1, 8.5), Vector2(13.2, 14.5)]
const HIGHWAY_WAVE_WINDOWS := [
	Vector2(2.0, 3.0), Vector2(7.5, 8.5), Vector2(13.1, 14.0), Vector2(18.6, 19.5),
	Vector2(24.0, 25.0), Vector2(29.6, 30.5), Vector2(34.8, 35.25),
]
const HIGHWAY_DECOY_COUNTS := [1, 1, 3]
const REVERSAL_CHANCE := 0.42
const WAVE_GAP := 0.25
const CURSOR_SPEED := 1080.0
const SWAY_DRIFT := 3.375
enum Phase { INTRO, RUNNING, PAUSED, BETWEEN_ROUNDS, RESULTS, HIGHWAY_BRIEFING }
enum ControlMode { AUTO, KEYBOARD, GAMEPADS }

@onready var _field: Control = $Field
@onready var _road_view: TextureRect = $Field/RoadView
@onready var _road_viewport: SubViewport = $Field/RoadView/Viewport
@onready var _road = $Field/RoadView/Viewport/Road
@onready var _hud = $Field/HUD
@onready var _audio: DriveAudio = $DriveAudio

var _phase := Phase.INTRO
var _round_index := 0
var _points := [0, 0]
var _control_mode := ControlMode.AUTO
var _using_gamepads := false
var _devices: Array[int] = []
var _speed := SPEED
var _course_length := SPEED * LOCAL_ROUND_SECONDS
var _distance := 0.0
var _lateral := 0.0
var _lateral_speed := 0.0
var _sway := 0.0
var _selected := 1
var _cursor_position := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _waves: Array[Dictionary] = []
var _next_incident := 0
var _active_seat := -1
var _incident_time := 0.0
var _incident_duration := 0.0
var _incident_direction := 0.0
var _incident_voiced := false
var _reversal_clip: AudioStream
var _reversing := false
var _reaction_lock := 0.0
var _decoy_seat := -1
var _departures := 0
var _pothole_hits := 0
var _pedestrian_hits := 0
var _traffic_hits := 0
var _pedestrian_notice := 0.0
var _next_pothole := 0
var _potholes: Array = []
var _impact := 0.0
var _outside := false
var _offroad_time := 0.0
var _missed_waves := 0
var _message_time := 0.0
var _message := ""


func _ready() -> void:
	_road_view.texture = _road_viewport.get_texture()
	_hud.play_pressed.connect(_play)
	_hud.controls_pressed.connect(_cycle_controls)
	_hud.menu_pressed.connect(_leave)
	Input.joy_connection_changed.connect(_joy_connection_changed)
	resized.connect(_fit)
	_fit()
	_hud.set_round(_round_index + 1, ROUND_COUNT, ROUND_NAMES[_round_index])
	_show_overlay()


func _fit() -> void:
	var layout_size := Vector2(1280.0, 720.0)
	var factor := minf(size.x / layout_size.x, size.y / layout_size.y)
	_field.scale = Vector2.ONE * factor
	_field.position = (size - layout_size * factor) * 0.5


func _input(event: InputEvent) -> void:
	var options := event.is_action_pressed(&"pause")
	if event.is_action_pressed(&"ui_cancel") or options:
		match _phase:
			Phase.RUNNING:
				_phase = Phase.PAUSED
				_show_overlay()
			Phase.PAUSED:
				_play()
			Phase.HIGHWAY_BRIEFING:
				if not options:
					_phase = Phase.BETWEEN_ROUNDS
					_show_overlay()
			_:
				if not options:
					_leave()
		get_viewport().set_input_as_handled()
		return
	if _phase != Phase.RUNNING:
		return
	if _using_gamepads and event is InputEventJoypadButton and event.pressed:
		if event.device == _devices[1] and event.button_index == JOY_BUTTON_A:
			_calm_passenger(_hud.passenger_at(_cursor_position))
			get_viewport().set_input_as_handled()
	elif not _using_gamepads and event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_LEFT:
				_selected = 0
			KEY_UP:
				_selected = 1
			KEY_RIGHT:
				_selected = 2
			KEY_ENTER, KEY_KP_ENTER:
				_calm_passenger(_selected)
			_:
				return
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if _phase != Phase.RUNNING:
		return
	if _pedestrian_notice > 0.0:
		_pedestrian_notice = maxf(0.0, _pedestrian_notice - delta)
		if _pedestrian_notice <= 0.00001:
			_pedestrian_notice = 0.0
			_hud.hide_pedestrian_notice()
	var last_distance := _distance
	var last_lateral := _lateral
	_distance = minf(_course_length, _distance + _speed * delta)
	_reaction_lock = maxf(0.0, _reaction_lock - delta)
	_message_time = maxf(0.0, _message_time - delta)
	_impact = maxf(0.0, _impact - delta * 2.8)
	if _using_gamepads:
		var axes := Vector2(Input.get_joy_axis(_devices[1], JOY_AXIS_LEFT_X),
			Input.get_joy_axis(_devices[1], JOY_AXIS_LEFT_Y))
		_move_cursor(axes, delta)
	_advance_incident(delta)
	_drive(delta)
	_check_potholes(last_distance, last_lateral)
	_road.advance_oncoming(_distance, delta)
	var traffic_hits: int = _road.advance_traffic(last_distance, _distance, last_lateral, _lateral)
	if traffic_hits > 0:
		_traffic_hits += traffic_hits
		_impact = 1.0
		_update_errors()
		_set_message("Столкновение с машиной")
	var struck: Texture2D = _road.advance_pedestrians(last_distance, _distance, last_lateral, _lateral)
	_road.show_drive(_distance, _lateral, _lateral_speed, _sway, _impact)
	if struck != null:
		_pedestrian_hits += 1
		_update_errors()
		_pedestrian_notice = PEDESTRIAN_NOTICE_SECONDS
		_hud.show_pedestrian_notice(struck, PEDESTRIAN_NOTICE_SECONDS, _road.contact_screen_ratio())
	var strength := absf(_sway)
	var decoy := _decoy_seat if _incident_time < 0.95 else -1
	_hud.update_round(_distance / _course_length, strength, _selected, _active_seat,
		_outside or _impact > 0, _message if _message_time > 0 else "", decoy)
	if _distance >= _course_length and _pedestrian_notice == 0.0 and (
			_active_seat < 0 and _next_incident >= _waves.size()):
		_finish()


func _advance_incident(delta: float) -> void:
	var target_sway := 0.0
	if _active_seat >= 0:
		_incident_time += delta
		var finished := not _audio.voice_playing() if _incident_voiced else _incident_time >= _incident_duration
		if finished:
			_end_wave(false)
	if _active_seat < 0 and _next_incident < _waves.size():
		var wave := _waves[_next_incident]
		if _distance >= minf(_course_length, wave.time * _speed):
			_decoy_seat = wave.decoy
			_next_incident += 1
			_reversal_clip = wave.reversal_clip
			_start_wave(wave.seat, wave.direction, wave.duration, false, wave.clip)
	if _active_seat >= 0:
		var buildup_end := minf(0.22 if _reversing else 0.66, _incident_duration * 0.55)
		var buildup := smoothstep(0.0 if _reversing else 0.10, buildup_end, _incident_time)
		target_sway = _incident_direction * buildup * (0.62 + 0.22 * sin(_incident_time * 7.2))
	var response := 7.6 if _reversing else 4.1
	_sway = move_toward(_sway, target_sway, delta * (2.9 if _active_seat < 0 else response))


func _plan_waves(round_seconds: float) -> void:
	_waves.clear()
	var windows := HIGHWAY_WAVE_WINDOWS if _road.is_highway() or _road.is_courtyard() else WAVE_WINDOWS
	var reserved_seats := _audio.plan_seats(_round_index, windows.size())
	var reversals: Array[int] = []
	var extra_speakers: Array[int] = []
	for i in windows.size():
		var window: Vector2 = windows[i]
		var direction := -1.0 if _rng.randf() < 0.5 else 1.0
		var seat := reserved_seats[i]
		if seat < 0:
			seat = _side_seat(direction)
			extra_speakers.append(i)
		elif seat != DriveAudio.TEMYCH_SEAT:
			direction = -1.0 if seat == DriveAudio.POLZH_SEAT else 1.0
		var reverses := _rng.randf() < REVERSAL_CHANCE
		if reverses:
			reversals.append(i)
		_waves.append({
			"time": _rng.randf_range(window.x, window.y),
			"seat": seat,
			"direction": direction,
			"duration": _rng.randf_range(1.85, 2.35),
			"reverses": reverses,
			"decoy": -1,
		})
	_fit_waves(round_seconds, reversals, extra_speakers)
	if _road.is_highway():
		var remaining_indices := range(_waves.size())
		var count: int = HIGHWAY_DECOY_COUNTS[_round_index - _road.HIGHWAY_START]
		for i in count:
			var choice := _rng.randi_range(0, remaining_indices.size() - 1)
			var wave := _waves[remaining_indices[choice]]
			wave.decoy = (int(wave.seat) + _rng.randi_range(1, 2)) % 3
			remaining_indices.remove_at(choice)


func _fit_waves(round_seconds: float, reversals: Array[int], extra_speakers: Array[int]) -> void:
	while true:
		var draft := _audio.draft_voice_order(_round_index)
		var opening: float = _waves[0].time
		var remaining := 0.0
		for wave in _waves:
			var clip := _audio.draw_line(draft, wave.seat)
			var reversal: AudioStream = null
			if wave.reverses:
				reversal = _audio.draw_line(draft, _side_seat(-wave.direction))
			wave.clip = clip
			wave.reversal_clip = reversal
			wave.span = (clip.get_length() if clip != null else float(wave.duration)) + WAVE_GAP
			if reversal != null:
				wave.span += reversal.get_length()
			remaining += wave.span
		var needed := opening + remaining
		if needed <= round_seconds or (reversals.is_empty() and extra_speakers.is_empty()):
			_audio.commit_voice_order(draft)
			# Bound each preferred start by the time needed for the remaining phrases.
			var deadline := maxf(round_seconds, needed)
			var earliest := 0.0
			for wave in _waves:
				wave.time = clampf(wave.time, earliest, maxf(earliest, deadline - remaining))
				earliest = wave.time + wave.span
				remaining -= wave.span
			return
		if not reversals.is_empty():
			var slot := _rng.randi_range(0, reversals.size() - 1)
			_waves[reversals[slot]].reverses = false
			reversals.remove_at(slot)
		else:
			# Preserve the reserved speakers and cover every recorded line over the trip.
			_waves.remove_at(extra_speakers.pop_back())


func _side_seat(direction: float) -> int:
	# Portraits face the rear bench, so the driver's side appears on the right.
	return DriveAudio.POLZH_SEAT if direction < 0.0 else DriveAudio.GENA_SEAT


func _start_wave(seat: int, direction: float, duration: float, reversing: bool, clip: AudioStream = null) -> void:
	_active_seat = seat
	_incident_direction = direction
	_incident_voiced = clip != null
	_incident_duration = clip.get_length() if _incident_voiced else duration
	_incident_time = 0.0
	_reversing = reversing
	if _incident_voiced:
		_audio.play_voice(seat, clip)


func _end_wave(calmed: bool) -> void:
	_audio.stop_voice()
	_active_seat = -1
	_decoy_seat = -1
	_reversing = false
	if not calmed:
		_missed_waves += 1
		_update_errors()
	if _reversal_clip != null:
		var direction := -_incident_direction
		var clip := _reversal_clip
		_reversal_clip = null
		_start_wave(_side_seat(direction), direction, 0.0, true, clip)
		_set_message("Крен в другую сторону!")
	else:
		_set_message("Раскачка погашена" if calmed else "Раскачку не погасили")


func _drive(delta: float) -> void:
	var steer: float
	if _using_gamepads:
		var axis := Input.get_joy_axis(_devices[0], JOY_AXIS_LEFT_X)
		steer = signf(axis) * clampf((absf(axis) - 0.16) / 0.84, 0.0, 1.0)
	else:
		steer = float(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)))
	var target_speed: float = steer * 2.85 + _sway * SWAY_DRIFT + _road.bend_pull(_distance)
	var road_limit: float = _road.shoulder_limit()
	if absf(_lateral) > road_limit + 0.19:
		target_speed -= signf(_lateral) * (absf(_lateral) - road_limit - 0.19) * 3.35
	_lateral_speed = move_toward(_lateral_speed, target_speed, delta * 9.0)
	_lateral = clampf(_lateral + _lateral_speed * delta, -road_limit - 0.99, road_limit + 0.99)
	if absf(_lateral) > road_limit:
		_offroad_time += delta
		if _offroad_time >= 0.28 and not _outside:
			_outside = true
			_departures += 1
			_update_errors()
			_set_message("Съезд с дороги")
	else:
		_offroad_time = 0.0
		if absf(_lateral) < road_limit - 0.26:
			_outside = false


func _check_potholes(last_distance: float, last_lateral: float) -> void:
	while _next_pothole < _potholes.size():
		var hole: Vector3 = _potholes[_next_pothole]
		if hole.x > _distance:
			return
		_next_pothole += 1
		var crossing := inverse_lerp(last_distance, _distance, hole.x)
		var wheel_center := lerpf(last_lateral, _lateral, clampf(crossing, 0.0, 1.0))
		var distance_to_wheel := absf(absf(wheel_center - hole.y) - _road.WHEEL_TRACK_HALF_WIDTH)
		if distance_to_wheel <= hole.z:
			_pothole_hits += 1
			_impact = 1.0
			_update_errors()
			_set_message("Попали в яму")


func _update_errors() -> void:
	_hud.set_errors(_departures, _missed_waves, _pothole_hits, _pedestrian_hits, _traffic_hits)


func _move_cursor(axes: Vector2, delta: float) -> void:
	var magnitude := axes.length()
	if magnitude > 0.18:
		var gain := clampf((magnitude - 0.18) / 0.82, 0.0, 1.0)
		_cursor_position += axes / magnitude * gain * CURSOR_SPEED * delta
		_cursor_position = _hud.clamp_cursor(_cursor_position)
	_selected = _hud.passenger_at(_cursor_position)
	_hud.move_cursor(_cursor_position)


func _calm_passenger(seat: int) -> void:
	if _reaction_lock > 0 or _active_seat < 0:
		return
	_reaction_lock = 0.23
	if _active_seat == seat:
		_end_wave(true)
	else:
		_set_message("Выбери того, кто раскачивает")


func _set_message(value: String) -> void:
	_message = value
	_message_time = 1.35


func _play() -> void:
	if _phase == Phase.BETWEEN_ROUNDS and _round_index + 1 == _road.HIGHWAY_START:
		_phase = Phase.HIGHWAY_BRIEFING
		_show_overlay()
		return
	_devices = Input.get_connected_joypads()
	var was_using_gamepads := _using_gamepads
	_using_gamepads = _control_mode == ControlMode.GAMEPADS or (
		_control_mode == ControlMode.AUTO and _devices.size() >= 2)
	if _using_gamepads and _devices.size() < 2:
		_show_overlay()
		return
	match _phase:
		Phase.INTRO, Phase.RESULTS:
			_round_index = 0
			_points = [0, 0]
			_audio.reset_trip()
			_reset_round()
		Phase.BETWEEN_ROUNDS, Phase.HIGHWAY_BRIEFING:
			_round_index += 1
			_reset_round()
		Phase.PAUSED:
			if not was_using_gamepads and _using_gamepads:
				_cursor_position = _hud.passenger_center(maxi(_selected, 0))
			elif was_using_gamepads and not _using_gamepads and _selected < 0:
				_selected = 1
	_phase = Phase.RUNNING
	_audio.set_paused(false)
	_hud.move_cursor(_cursor_position)
	_hud.hide_overlay(_using_gamepads)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _reset_round() -> void:
	_distance = 0.0
	_lateral = 0.0
	_lateral_speed = 0.0
	_sway = 0.0
	_selected = 1
	_cursor_position = _hud.passenger_center(1)
	_next_incident = 0
	_active_seat = -1
	_reversal_clip = null
	_reversing = false
	_reaction_lock = 0.0
	_departures = 0
	_pothole_hits = 0
	_pedestrian_hits = 0
	_traffic_hits = 0
	_pedestrian_notice = 0.0
	_next_pothole = 0
	_impact = 0.0
	_outside = false
	_offroad_time = 0.0
	_missed_waves = 0
	_message_time = 0.0
	_road.set_route(_round_index)
	var detailed: bool = _road.is_courtyard() or _road.is_highway()
	_road_viewport.size = Vector2i(1920, 743) if detailed else Vector2i(1280, 495)
	_road_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if detailed else Viewport.SCREEN_SPACE_AA_DISABLED
	_speed = COURTYARD_SPEED if _road.is_courtyard() else SPEED
	var duration := LOCAL_ROUND_SECONDS
	if _road.is_courtyard():
		duration = COURTYARD_ROUND_SECONDS
	elif _road.is_highway():
		duration = HIGHWAY_ROUND_SECONDS
	_course_length = _speed * duration
	_road.reset_traffic(_course_length)
	_plan_waves(duration)
	_potholes = _road.potholes()

	_decoy_seat = -1
	_road.show_drive(0.0, 0.0, 0.0, 0.0)
	_hud.hide_pedestrian_notice()
	_hud.set_round(_round_index + 1, ROUND_COUNT, ROUND_NAMES[_round_index], _road.is_highway(), _road.is_courtyard())
	_hud.set_scores(_points[0], _points[1])
	_update_errors()
	_hud.update_round(0.0, 0.0, 1, -1, false, "")
	_audio.start_round(_round_index)


func _round_winner() -> int:
	var brother_errors := _departures + _pothole_hits + _traffic_hits + _pedestrian_hits
	if brother_errors == _missed_waves:
		return -1
	return 0 if brother_errors < _missed_waves else 1


func _finish() -> void:
	_audio.end_round()
	var winner := _round_winner()
	if winner >= 0:
		_points[winner] += 1
	_hud.set_scores(_points[0], _points[1])
	_update_errors()
	_phase = Phase.BETWEEN_ROUNDS if _round_index + 1 < ROUND_NAMES.size() else Phase.RESULTS
	_show_overlay()

func _leave() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _joy_connection_changed(device: int, connected: bool) -> void:
	if _phase == Phase.RUNNING:
		if _using_gamepads and not connected and device in _devices.slice(0, 2):
			_phase = Phase.PAUSED
			_control_mode = ControlMode.GAMEPADS
			_show_overlay()
	else:
		_show_overlay()

func _cycle_controls() -> void:
	match _control_mode:
		ControlMode.AUTO:
			_control_mode = ControlMode.KEYBOARD
		ControlMode.KEYBOARD:
			_control_mode = ControlMode.GAMEPADS
		ControlMode.GAMEPADS:
			_control_mode = ControlMode.AUTO
	_show_overlay()


func _show_overlay() -> void:
	_audio.set_paused(_phase == Phase.PAUSED)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var pads := Input.get_connected_joypads().size()
	var use_pads := _control_mode == ControlMode.GAMEPADS or (_control_mode == ControlMode.AUTO and pads >= 2)
	var available := not use_pads or pads >= 2
	var mode_text: String = ["Авто", "Клавиатура", "Два геймпада"][_control_mode]
	var controls := "Брат  A / D  ·  Докик  ← ↑ → и Enter"
	if use_pads:
		controls = "Брат рулит стиком  ·  Докик наводит курсор и жмёт ×"
	if not available:
		controls = "Подключи два геймпада или выбери клавиатуру."
	match _phase:
		Phase.INTRO:
			_hud.show_overlay("Поездка за Лосем", "Майская улица · Первый заезд",
				"Поехали", controls, mode_text, available, "Меньше ошибок в раунде — одно очко")
		Phase.PAUSED:
			_hud.show_overlay("Пауза", ROUND_NAMES[_round_index], "Продолжить", controls, mode_text, available)
		Phase.HIGHWAY_BRIEFING:
			var rounds := PackedStringArray()
			for i in HIGHWAY_DECOY_COUNTS.size():
				rounds.append("%d-й раунд   ·   Ямы %d   ·   Машины %d   ·   Ложные сигналы %d" % [
					_road.HIGHWAY_START + i + 1, _road.HIGHWAY_POTHOLES[i].size(),
					_road.HIGHWAY_TRAFFIC_COUNTS[i], HIGHWAY_DECOY_COUNTS[i]])
			_hud.show_highway_briefing(int(HIGHWAY_ROUND_SECONDS), "\n".join(rounds), available)
		Phase.BETWEEN_ROUNDS, Phase.RESULTS:
			var winner := _round_winner()
			var result := "Ничья в раунде"
			if winner >= 0:
				result = ["Брат выиграл раунд", "Докик выиграл раунд"][winner]
			var action := "Проехать заново"
			if _phase == Phase.BETWEEN_ROUNDS:
				action = "Второй заезд" if _round_index == 0 else "Дальше"
			var standings := "Брат %d  ·  Докик %d" % _points
			if _round_index + 1 == _road.COURTYARD_START:
				action = "В Ясенево"
			if _phase == Phase.RESULTS:
				var last_round_result := result
				result = "Брат выиграл поездку" if _points[0] > _points[1] else "Докик выиграл поездку"
				if _points[0] == _points[1]:
					result = "Ничья в поездке"
				standings = last_round_result + "   ·   " + standings
			_hud.show_overlay(result, _hud.round_error_summary(), action, controls, mode_text, available, standings)
