extends Node3D

const Maze := preload("res://scripts/dacha_maze.gd")
const Batch := preload("res://scripts/dacha_mesh_batch.gd")
const Audio := preload("res://scripts/dacha_maze_audio.gd")
const Layout := preload("res://scripts/dacha_workshop_layout.gd")
const Catacombs := preload("res://scripts/dacha_catacombs.gd")
const GENA := preload("res://assets/dacha/maze_gena.scn")
const Traps := preload("res://scripts/dacha_maze_traps.gd")
const Power := preload("res://scripts/dacha_maze_power.gd")
const Player := preload("res://scripts/dacha_player.gd")
const NO_TARGET := -1
const KEY_TARGET := -2
const BELL_TARGET := 0
const MAX_SIGHT := 7.7
const BELL_SIGHT := 6.7
const MIN_HUNT_Z := -3.30
const GENERATOR_WARNING := 5.0
const CORNER_START := Vector3(-2.50, 0, 2.21)
const CORNER_TURN := Vector3(-0.66, 0, 2.21)
const ROOM_ENTRY := Vector3(-0.56, 0, 1.36)
const LOCKER_PAIR_LOOKOUT := Vector3(0, 0, 0.84)
const LOCKER_PAIR_CENTER := Vector3(0, 0, -0.86)
const LOCKER_LOOK_PAUSE := 2.0
const LOCKER_CHECK := Vector3(0, 0, 1.02)
const SPLASH_HEARING := 7.5
const GENA_TRAP_DELAY := 1.15
const MUSIC_DB := -4.0
const MUSIC_UNDER_VOICE_DB := -12.0
const GENERATOR_MUSIC := preload("res://assets/dacha/maze_sfx/generator_alert_music.res")
const CHASE_MUSIC := preload("res://assets/dacha/maze_sfx/gena_chase_music.res")
const BELL_LINES := [
	["Кто тут в колокол звонит? Выходи, я слышал шаги.", preload("res://assets/dacha/maze_voice/gena_bell_1.res")],
	["Так. Кто трогал колокол? Здесь кто-то есть.", preload("res://assets/dacha/maze_voice/gena_bell_2.res")],
]
const NOISE_LINES := [
	["Чё это за шум?", preload("res://assets/dacha/maze_voice/gena_noise_1.res")],
	["Слышу тебя. Где ты?", preload("res://assets/dacha/maze_voice/gena_noise_3.res")],
	["На кой хуй?", preload("res://assets/dacha/maze_voice/gena_noise_4.res")],
]
const WATER_LINE := ["Кто там шлёпает по воде?", preload("res://assets/dacha/maze_voice/gena_noise_2.res")]
const TRAP_LINE := ["Ага. Кто-то попался!", preload("res://assets/dacha/maze_voice/gena_trap.res")]
const LOCKER_QUESTION := ["Ну и где же ты спрятался?", preload("res://assets/dacha/maze_voice/gena_locker_question.res")]
const TRAPPED_LINES := [
	["Ай, сука, больно же!", preload("res://assets/dacha/maze_voice/gena_trapped_1.res")],
	["Блять, кто насрал в капкан?", preload("res://assets/dacha/maze_voice/gena_trapped_2.res")],
	["Ай, больно в ноге, блять!", preload("res://assets/dacha/maze_voice/gena_trapped_3.res")],
	["Ай, сука, сука, сука!", preload("res://assets/dacha/maze_voice/gena_trapped_4.res")],
]
const CAUGHT_LINES := [
	["Никто не смеет трогать моих ребяток. Понял?", preload("res://assets/dacha/maze_voice/gena_caught.res")],
	["Никто не смеет трогать моих ребяток. Ты меня понял?", preload("res://assets/dacha/maze_voice/gena_caught_2.res")],
	["Никто не смеет трогать моих ребят. Ты меня понял?", preload("res://assets/dacha/maze_voice/gena_caught_3.res")],
]
const RESCUE_LINES := [
	["О нет, ребятки, вернитесь! Больше не буду вас бить и трахать кулаками!", preload("res://assets/dacha/maze_voice/gena_escaped_1.res")],
	["Грязный Тёмыч! Я тебе отомщу!", preload("res://assets/dacha/maze_voice/gena_escaped_2.res")],
]

enum Mode { PATROL, BELL_APPROACH, BELL_INSPECT, INVESTIGATE, SEARCH, CHASE }
enum GeneratorAlert { NONE, WARNING, APPROACH, LOOK_AROUND, APPROACH_LOCKER, INSPECT, LEAVE }

@onready var workshop: Node3D = get_parent()
@onready var player: Player = get_node("../../Player")
var maze: Maze
var traps: Traps
var power: Power
var _gena: Node3D
var _animator: AnimationPlayer
var _lantern: OmniLight3D
var _key: MeshInstance3D
var _hud: Label
var _veil: ColorRect
var _caption: Label
var _scare_camera: Camera3D
var _world_audio: AudioStreamPlayer3D
var _steps: AudioStreamPlayer3D
var _player_steps: AudioStreamPlayer3D
var _voice: AudioStreamPlayer3D
var _scene_voice: AudioStreamPlayer
var _stinger: AudioStreamPlayer
var _music: AudioStreamPlayer
var _sounds: Array[AudioStreamWAV] = []
var _mode := Mode.PATROL
var _route := PackedVector3Array()
var _route_end := -1
var _investigate_at := Vector3.ZERO
var _last_seen := Vector3.ZERO
var _patrol_index := 0
var _wait := 0.0
var _grace := 0.0
var _hearing_in := 0.0
var _footstep_in := 0.0
var _player_step_in := 0.0
var _noise_cooldown := 0.0
var _next_noise_line := 0
var _next_bell_line := 0
var _next_caught_line := 0
var _next_trapped_line := 0
var _next_water_line := true
var _curtain := 0.0
var _alerted_once := false
var _glimpsed := false
var _glimpse_left := 0.0
var _active := false
var _recovering := false
var _done := false
var _player_was_visible := true
var _generator_alert := GeneratorAlert.NONE
var _alert_room := 0
var _alert_left := 0.0
var _rounding_corner := false
var _generator_succeeded := true
var _alarm_pursuit := false
var _alarm_run_time := 0.0
var _alarm_repath_in := 0.0
var _bell_ring_cooldown := 0.0
var _alert_locker: Power.Locker
var _seen_locker: Power.Locker
var _locker_reveal_left := 0.0
var _splash_reaction_in := 0.0
var _gena_trap_left := 0.0


func _ready() -> void:
	maze = Maze.new()
	maze.name = "Maze"
	add_child(maze)
	_gena = GENA.instantiate()
	_gena.name = "Gena"
	_gena.position = maze.center(Maze.STATION)
	_gena.scale = Vector3.ONE * 1.68
	add_child(_gena)
	_animator = _gena.get_node("AnimationPlayer")
	for mesh: MeshInstance3D in _gena.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = Catacombs.LIGHT_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lantern = OmniLight3D.new()
	_lantern.light_color = Color("ffbe77")
	_lantern.light_energy = 1.0
	_lantern.omni_range = 3.9
	add_child(_lantern)
	_build_key()
	_build_ui()
	_build_audio()
	traps = Traps.new()
	traps.setup(maze, player, _gena)
	traps.sprung.connect(_trap_sprung)
	traps.gena_sprung.connect(_gena_trap_sprung)
	add_child(traps)
	power = Power.new()
	power.name = "Generators"
	add_child(power)
	power.setup(maze, player, workshop.camera, _sounds)
	power.generator_alarm.connect(_generator_alarm)
	_play(&"Idle")


func apply_quality(quality: int) -> void:
	maze.apply_quality(quality)
	power.apply_quality(quality)
	_lantern.shadow_enabled = quality >= 4


func finish_rescue() -> void:
	_done = true
	_hud.hide()
	_route.clear()
	traps.cancel()
	traps.enabled = false
	_play(&"Idle")
	_rescue_scene.call_deferred()


func target() -> int:
	if _done or _recovering or _locker_reveal_left > 0.0 or traps.is_trapped() or not player.can_process() or player.climbing or absf(player.global_position.y - Layout.LOWER_FLOOR) > 0.3:
		return NO_TARGET
	var power_target := power.target(_generator_alert == GeneratorAlert.NONE
		and not _alarm_pursuit and not workshop.rescue.has_key, not _alarm_pursuit)
	if power_target != Power.NONE or power.occupies_player():
		return power_target
	if _generator_alert != GeneratorAlert.NONE or _alarm_pursuit or power.is_starting():
		return NO_TARGET
	if workshop.rescue.has_key:
		return NO_TARGET
	if power.all_powered() and _mode == Mode.BELL_INSPECT:
		var approach := player.global_position - _gena.global_position
		approach.y = 0.0
		if _gena.basis.z.normalized().dot(approach.normalized()) < -0.5 and _in_reach(_key.position, 1.23):
			return KEY_TARGET
	if _bell_ring_cooldown <= 0.0 and _in_reach(maze.bell_handle(), 1.10):
		return BELL_TARGET
	return NO_TARGET


func action_text(which: int) -> String:
	match which:
		KEY_TARGET:
			return "Снять ключи с пояса"
		BELL_TARGET:
			if not power.all_powered():
				return "Сначала запусти генераторы · %d/%d" % [power.powered_count(), Maze.GENERATOR_ROOMS.size()]
			return "Позвонить в колокол"
		Power.EXIT:
			if _generator_alert != GeneratorAlert.NONE and _generator_alert != GeneratorAlert.WARNING:
				return "Выйти из шкафчика · Гена рядом"
			return power.action_text(which)
		_:
			return power.action_text(which)


func interact(which: int) -> void:
	if which == NO_TARGET or which != target():
		return
	if which == KEY_TARGET:
		workshop.rescue.has_key = true
		_key.hide()
		_voice.stop()
		_caption.hide()
		_play_at(_world_audio, _sounds[Audio.Cue.KEYS], _gena.position + Vector3.UP, -3.0)
		_grace = 0.88
		_begin_chase()
		return
	if which != BELL_TARGET:
		power.interact(which)
		return
	if not power.all_powered():
		return
	_active = true
	_bell_ring_cooldown = 1.7
	maze.ring_bell()
	_play_at(_world_audio, _sounds[Audio.Cue.BELL], maze.bell_handle(), -1.0)
	if _mode not in [Mode.BELL_APPROACH, Mode.BELL_INSPECT, Mode.CHASE]:
		_set_mode(Mode.BELL_APPROACH, maze.bell_stand())


func blocks_ladder_escape() -> bool:
	return _generator_alert != GeneratorAlert.NONE or _alarm_pursuit


func _physics_process(delta: float) -> void:
	var speaking := _voice.playing
	_music.volume_db = move_toward(_music.volume_db, MUSIC_UNDER_VOICE_DB if speaking else MUSIC_DB,
		delta * (90.0 if speaking else 20.0))
	var feet := player.global_position
	var underground := feet.y < -1.3
	_hud.visible = underground and not _recovering and not _done
	_noise_cooldown = maxf(0.0, _noise_cooldown - delta)
	_splash_reaction_in = maxf(0.0, _splash_reaction_in - delta)
	_grace = maxf(0.0, _grace - delta)
	_bell_ring_cooldown = maxf(0.0, _bell_ring_cooldown - delta)
	_curtain = move_toward(_curtain, 0.0, delta * 0.57)
	if not _recovering:
		_veil.color.a = _curtain
	if _recovering:
		_follow_model()
		return
	if _done:
		return
	_watch_locker_entry()
	if _gena_trap_left > 0.0:
		_gena_trap_left = maxf(0.0, _gena_trap_left - delta)
		_follow_model()
		return
	if _generator_alert != GeneratorAlert.NONE:
		_update_generator_alert(delta)
		_follow_model()
		if not _recovering:
			_update_hud()
		return
	if not _alarm_pursuit and power.is_hidden() and _seen_locker != null:
		_start_alarm_pursuit()
	if _alarm_pursuit:
		_follow_alarm_pursuit(delta)
		_follow_model()
		if not _recovering:
			_update_hud()
		return
	if power.is_starting():
		_play(&"Idle")
		_follow_model()
		return
	if underground and feet.z > 4.65:
		_active = true
	if not _active:
		_follow_model()
		_update_hud()
		return
	_update_glimpse(feet, delta)
	_hearing_in -= delta
	if _hearing_in <= 0.0:
		_hearing_in = 0.18
		_sense_player(feet, underground)
	_wait -= delta
	var speed := 3.62 if _mode == Mode.CHASE else 2.18 if _mode == Mode.BELL_APPROACH else 1.51
	var can_pursue := _mode == Mode.CHASE and underground and feet.z > MIN_HUNT_Z and _grace <= 0.0 and not power.occupies_player()
	if can_pursue:
		if _gena.position.distance_to(feet) < 0.81 and _clear_line(_gena.position, feet, 0.58):
			_caught()
			return
	if can_pursue and _clear_line(_gena.position, feet, 0.48):
		_move_to(feet, speed, delta)
		_route_end = -1
	else:
		_follow_route(speed, delta)
	_update_player_steps(feet, delta)
	_follow_model()
	_update_hud()


func _sense_player(feet: Vector3, underground: bool) -> void:
	if _grace > 0.0:
		return
	var at_bell := _mode in [Mode.BELL_APPROACH, Mode.BELL_INSPECT]
	var gap := _gena.position.distance_to(feet)
	var delta := feet - _gena.position
	delta.y = 0
	var facing := _gena.basis.z.normalized().dot(delta.normalized()) > (0.45 if _mode != Mode.CHASE else -0.5)
	var eligible: bool = underground and feet.z > MIN_HUNT_Z and not player.climbing and not power.is_hidden()
	var wet := maze.is_water(feet)
	var speed := player.get_real_velocity().length()
	var heard := (eligible and not at_bell and not wet and not traps.is_trapped()
		and speed > 2.7 and gap < 3.2)
	var sprung_nearby := traps.is_trapped() and _mode == Mode.INVESTIGATE and gap < 2.5
	var clear := (eligible and (facing or sprung_nearby)
		and gap < (BELL_SIGHT if at_bell else MAX_SIGHT) and _clear_line(_gena.position, feet))
	if heard and _noise_cooldown <= 0.0:
		_speak_world(NOISE_LINES[_next_noise_line])
		_next_noise_line = (_next_noise_line + 1) % NOISE_LINES.size()
		_noise_cooldown = 5.2
		if not clear and _mode != Mode.CHASE:
			_investigate_at = feet
			_set_mode(Mode.INVESTIGATE, feet)
	if clear:
		_last_seen = feet
		if _mode != Mode.CHASE:
			_begin_chase()
		if not _music.playing or _music.stream != CHASE_MUSIC:
			_play_music(CHASE_MUSIC)
		_wait = 3.55
		_go_to(_last_seen)
	elif _mode == Mode.CHASE and _wait <= 0.0:
		_set_mode(Mode.SEARCH, _last_seen)


func _follow_route(speed: float, delta: float) -> void:
	if not _route.is_empty() and not (_mode == Mode.CHASE and _grace > 0.0):
		if _move_to(_route[0], speed, delta):
			_route.remove_at(0)
		return
	_play(&"Idle")
	match _mode:
		Mode.BELL_APPROACH:
			var toward := maze.bell_handle() - _gena.position
			_gena.rotation.y = atan2(toward.x, toward.z)
			_mode = Mode.BELL_INSPECT
			_wait = 5.0
			_speak_world(BELL_LINES[_next_bell_line], true)
			_next_bell_line = (_next_bell_line + 1) % BELL_LINES.size()
		Mode.BELL_INSPECT:
			if _wait <= 0.0:
				_next_patrol()
		Mode.INVESTIGATE:
			_set_mode(Mode.SEARCH, _investigate_at)
		Mode.SEARCH:
			if _wait <= 0.0:
				_next_patrol()
			else:
				_gena.rotation.y += delta * 0.76
		Mode.PATROL:
			if _wait <= 0.0:
				_next_patrol()


func _move_to(at: Vector3, speed: float, delta: float) -> bool:
	at.y = _gena.position.y
	var displacement := at - _gena.position
	if displacement.length_squared() < 0.012:
		return true
	_gena.rotation.y = lerp_angle(_gena.rotation.y, atan2(displacement.x, displacement.z), minf(delta * 11.0, 1.0))
	_gena.position = _gena.position.move_toward(at, speed * delta)
	_play(&"Run" if _mode == Mode.CHASE else &"Walk")
	_footstep_in -= delta
	if _footstep_in <= 0.0:
		_footstep_in = 0.30 / _animator.speed_scale if _mode == Mode.CHASE else 0.51
		var wet := maze.is_water(_gena.position)
		if wet:
			_play_splash(_steps, _gena.position, -12.0)
		else:
			_steps.pitch_scale = 1.0
			_play_at(_steps, _sounds[Audio.Cue.STONE], _gena.position, -10.0)
		if not workshop.rescue.has_key and not _world_audio.playing:
			_play_at(_world_audio, _sounds[Audio.Cue.KEYS], _gena.position + Vector3.UP, -13.0)
	if _generator_alert == GeneratorAlert.NONE:
		traps.check_gena(_mode == Mode.CHASE)
	return false


func _next_patrol() -> void:
	_patrol_index = (_patrol_index + 1) % Maze.PATROL.size()
	_set_mode(Mode.PATROL, maze.center(Maze.PATROL[_patrol_index]))


func _set_mode(next: Mode, destination: Vector3) -> void:
	if _mode == Mode.CHASE and next != Mode.CHASE and _music.stream == CHASE_MUSIC:
		_music.stop()
	_mode = next
	_wait = {Mode.PATROL: 0.9, Mode.SEARCH: 3.0, Mode.CHASE: 3.55}.get(next, 0.0)
	_route_end = -1
	_go_to(destination)


func _go_to(destination: Vector3) -> void:
	var end := maze.nearest_route_point(destination)
	if _route_end == end:
		return
	_route_end = end
	_route = maze.find_path(_gena.position, destination)
	if _mode == Mode.BELL_APPROACH:
		_route.append(destination)


func _begin_chase() -> void:
	if _mode == Mode.BELL_INSPECT:
		_voice.stop()
		_caption.hide()
	_last_seen = player.global_position
	_set_mode(Mode.CHASE, _last_seen)
	if not _alerted_once or _grace > 0.0:
		_alerted_once = true
		_curtain = 0.28
		_stinger.volume_db = -13.0
		_stinger.play()


func _generator_alarm(index: int, started: bool) -> void:
	_gena_trap_left = 0.0
	_alert_room = index
	_alert_left = GENERATOR_WARNING
	_generator_alert = GeneratorAlert.WARNING
	_rounding_corner = false
	_alert_locker = null
	_generator_succeeded = started
	_mode = Mode.PATROL
	_route.clear()
	_active = true
	_world_audio.stop()
	_steps.stop()
	_voice.stop()
	_caption.hide()
	_play(&"Idle")
	_play_music(GENERATOR_MUSIC)
	_follow_model()


func _update_generator_alert(delta: float) -> void:
	if _generator_alert == GeneratorAlert.WARNING:
		_alert_left -= delta
		if _alert_left <= 1.0:
			_walk_around_corner(delta)
		if _alert_left > 0.0:
			return
		_generator_alert = GeneratorAlert.APPROACH
	if power.is_entering() and _seen_locker == null:
		return
	if not power.is_hidden() or _seen_locker != null:
		power.close_inspected_locker()
		_start_alarm_pursuit()
		return
	match _generator_alert:
		GeneratorAlert.APPROACH:
			if _move_to(power.patrol_point(_alert_room, LOCKER_PAIR_LOOKOUT), 1.62, delta):
				_generator_alert = GeneratorAlert.LOOK_AROUND
				_alert_left = LOCKER_LOOK_PAUSE
				_play(&"Idle")
				_speak_world(LOCKER_QUESTION, true)
		GeneratorAlert.LOOK_AROUND:
			_face_toward(power.patrol_point(_alert_room, LOCKER_PAIR_CENTER), delta)
			_alert_left -= delta
			if _alert_left <= 0.0 and not _voice.playing:
				_alert_locker = power.empty_locker(_alert_room)
				_generator_alert = GeneratorAlert.APPROACH_LOCKER
		GeneratorAlert.APPROACH_LOCKER:
			var lookout := _alert_locker.body.to_global(LOCKER_CHECK)
			if _move_to(lookout, 1.62, delta):
				_generator_alert = GeneratorAlert.INSPECT
				_alert_left = 1.55
				_play(&"Idle")
				power.inspect_locker(_alert_locker)
		GeneratorAlert.INSPECT:
			_face_toward(_alert_locker.body.global_position, delta)
			_alert_left -= delta
			if _alert_left <= 0.0:
				power.close_inspected_locker()
				_generator_alert = GeneratorAlert.LEAVE
				_route = PackedVector3Array([
					power.patrol_point(_alert_room, CORNER_TURN),
					power.patrol_point(_alert_room, CORNER_START),
				])
		GeneratorAlert.LEAVE:
			if not _route.is_empty() and _move_to(_route[0], 1.62, delta):
				_route.remove_at(0)
			if _route.is_empty():
				_generator_alert = GeneratorAlert.NONE
				_music.stop()
				_grace = 0.75
				_next_patrol()


func _face_toward(point: Vector3, delta: float) -> void:
	var toward := point - _gena.position
	_gena.rotation.y = lerp_angle(_gena.rotation.y, atan2(toward.x, toward.z), minf(delta * 6.0, 1.0))


func _walk_around_corner(delta: float) -> void:
	if not _rounding_corner:
		_rounding_corner = true
		var start := power.patrol_point(_alert_room, CORNER_START)
		var heading := power.patrol_point(_alert_room, CORNER_TURN) - start
		_gena.position = start
		_gena.rotation.y = atan2(heading.x, heading.z)
		_gena.reset_physics_interpolation()
	var progress := clampf(1.0 - _alert_left, 0.0, 1.0)
	var at := (CORNER_START.lerp(CORNER_TURN, progress / 0.67) if progress < 0.67
		else CORNER_TURN.lerp(ROOM_ENTRY, (progress - 0.67) / 0.33))
	_move_to(power.patrol_point(_alert_room, at), 3.12, delta)


func _start_alarm_pursuit() -> void:
	if _generator_alert == GeneratorAlert.LOOK_AROUND:
		_voice.stop()
		_caption.hide()
	_generator_alert = GeneratorAlert.NONE
	_alarm_pursuit = true
	_alarm_run_time = 0.0
	_alarm_repath_in = 0.0
	_grace = 0.0
	_begin_chase()
	_route.clear()
	_route_end = -1
	_play(&"Run")
	_play_music(CHASE_MUSIC)


func _watch_locker_entry() -> void:
	if not power.occupies_player():
		_seen_locker = null
	elif power.is_entering() and _gena.visible and _seen_locker == null:
		var toward := player.global_position - _gena.position
		toward.y = 0.0
		if (toward.length_squared() <= MAX_SIGHT * MAX_SIGHT
				and _gena.basis.z.normalized().dot(toward.normalized()) > 0.45
				and _clear_line(_gena.position, player.global_position, 1.15)):
			_seen_locker = power.occupied_locker()


func _follow_alarm_pursuit(delta: float) -> void:
	if _locker_reveal_left > 0.0:
		_locker_reveal_left -= delta
		if _locker_reveal_left <= 0.0:
			_caught()
		return
	_alarm_run_time += delta
	_alarm_repath_in -= delta
	var destination := power.pursuit_target()
	destination.y = _gena.position.y
	var speed := minf(6.6, 4.25 + 0.56 * _alarm_run_time)
	_animator.speed_scale = speed / 4.25
	var clear := _clear_line(_gena.position, destination, 0.60) and _clear_line(_gena.position, destination)
	if clear:
		if _alarm_run_time > 0.40 and _gena.position.distance_to(destination) <= 0.77:
			if power.is_hidden() and _seen_locker == power.occupied_locker():
				_locker_reveal_left = 0.67
				var toward := power.occupied_locker().body.global_position - _gena.position
				_gena.rotation.y = atan2(toward.x, toward.z)
				_play(&"Idle")
				power.inspect_locker(power.occupied_locker())
			elif not power.occupies_player():
				_caught()
			return
		_move_to(destination, speed, delta)
		_route.clear()
		_route_end = -1
		_alarm_repath_in = 0.0
	else:
		if _alarm_repath_in <= 0.0:
			var end := maze.nearest_accessible_route_point(destination)
			if end != _route_end or _route.is_empty():
				# Finish the current segment before taking a new route around a corner.
				var start := (maze.nearest_accessible_route_point(_gena.position) if _route.is_empty()
					else maze.nearest_route_point(_route[0]))
				_route = maze.path_between(start, end, _gena.position)
				_route_end = end
			_alarm_repath_in = 0.20
		_follow_route(speed, delta)


func _caught() -> void:
	_alarm_pursuit = false
	_gena_trap_left = 0.0
	_seen_locker = null
	_locker_reveal_left = 0.0
	_animator.speed_scale = 1.0
	_start_scene()
	_play(&"Fight")
	var direction := player.global_position - _gena.global_position
	direction.y = 0.0
	if direction.length_squared() < 0.001:
		direction = _gena.basis.z
	direction = direction.normalized()
	_gena.rotation.y = atan2(direction.x, direction.z)
	var face := _gena.global_position + Vector3.UP * 1.45
	_scare_camera.global_position = face + direction * 0.57 + Vector3.UP * 0.035
	_scare_camera.look_at(face)
	_scare_camera.make_current()
	_veil.color.a = 0.28
	create_tween().tween_property(_veil, "color:a", 0.0, 0.5)
	_stinger.volume_db = -7.0
	_stinger.play()
	_speak_scene(CAUGHT_LINES[_next_caught_line])
	_next_caught_line = (_next_caught_line + 1) % CAUGHT_LINES.size()
	await get_tree().create_timer(0.75, false).timeout
	_play(&"Idle")
	await get_tree().create_timer(4.25, false).timeout
	_veil.color.a = 1.0
	workshop.restart_rescue()
	power.reset_after_capture()
	player.reset_after_capture(Maze.CHECKPOINT)
	_gena.position = maze.center(Maze.STATION)
	_gena.rotation.y = PI
	_gena.reset_physics_interpolation()
	_active = false
	_alerted_once = false
	_glimpsed = false
	_glimpse_left = 0.0
	maze.glimpse.hide()
	_patrol_index = 0
	_grace = 0.0
	_bell_ring_cooldown = 0.0
	_noise_cooldown = 0.0
	_splash_reaction_in = 0.0
	_footstep_in = 0.0
	_player_step_in = 0.0
	traps.reset()
	_set_mode(Mode.PATROL, maze.center(Maze.STATION))
	_play(&"Idle")
	_end_scene()
	_follow_model()
	_curtain = 0.72


func _rescue_scene() -> void:
	while _recovering or player.climbing:
		await get_tree().physics_frame
	_start_scene()
	_gena.position = Vector3(5.18, Layout.LOWER_FLOOR + 0.015, -0.72)
	_gena.rotation.y = PI
	_gena.reset_physics_interpolation()
	var torso := _gena.global_position + Vector3.UP * 0.86
	_scare_camera.global_position = torso + Vector3(-0.15, 0.34, -2.52)
	_scare_camera.look_at(torso)
	_scare_camera.reset_physics_interpolation()
	_scare_camera.make_current()
	var motion := create_tween().set_trans(Tween.TRANS_SINE)
	motion.tween_property(_gena, "rotation:z", 0.10, 0.53)
	motion.tween_property(_gena, "rotation:z", 0.04, 0.35)
	motion.tween_property(_gena, "rotation:z", 0.095, 0.48)
	_scene_voice.stream = _sounds[Audio.Cue.SOB]
	_scene_voice.play()
	await get_tree().create_timer(0.82, false).timeout
	_speak_scene(RESCUE_LINES[0])
	await _scene_voice.finished
	create_tween().tween_property(_gena, "rotation:z", 0.0, 0.23)
	_play(&"Fight")
	_speak_scene(RESCUE_LINES[1])
	await get_tree().create_timer(0.75, false).timeout
	_play(&"Idle")
	if _scene_voice.playing:
		await _scene_voice.finished
	_end_scene()


func _start_scene() -> void:
	_recovering = true
	_hud.hide()
	traps.cancel()
	power.cancel_locker()
	player.velocity = Vector3.ZERO
	_player_was_visible = player.visible
	player.hide()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_voice.stop()
	_music.stop()
	workshop.rescue.suspend_voice(true)
	_scare_camera.environment = workshop._environment


func _end_scene() -> void:
	_scene_voice.stop()
	_caption.hide()
	workshop.camera.make_current()
	player.visible = _player_was_visible
	player.process_mode = Node.PROCESS_MODE_INHERIT
	workshop.rescue.suspend_voice(false)
	_recovering = false


func _trap_sprung(at: Vector3) -> void:
	_play_at(_world_audio, Audio.TRAP_SNAP, at, -2.0)
	if _done or _recovering or _alarm_pursuit or _generator_alert != GeneratorAlert.NONE or _mode == Mode.BELL_INSPECT:
		return
	_active = true
	_speak_world(TRAP_LINE, true)
	_noise_cooldown = 5.2
	_investigate_at = at
	_set_mode(Mode.INVESTIGATE, at)


func _gena_trap_sprung(at: Vector3) -> void:
	_gena_trap_left = GENA_TRAP_DELAY
	_play(&"Idle")
	_play_at(_world_audio, Audio.TRAP_SNAP, at, -3.0)
	_speak_world(TRAPPED_LINES[_next_trapped_line], true)
	_next_trapped_line = (_next_trapped_line + 1) % TRAPPED_LINES.size()


func _in_reach(point: Vector3, distance: float) -> bool:
	var to := point - player.global_position
	to.y = 0.0
	return (to.length() < distance
		and (to.length() < 0.35 or (-player.camera_yaw.global_basis.z).dot(to.normalized()) >= 0.18)
		and _clear_line(player.global_position, point - Vector3.UP))


func _clear_line(from: Vector3, to: Vector3, height := 1.08) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * height, to + Vector3.UP * height, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _update_player_steps(feet: Vector3, delta: float) -> void:
	_player_step_in -= delta
	if (traps.is_trapped() or power.occupies_player() or _player_step_in > 0.0 or not player.is_on_floor()
			or not maze.is_water(feet) or player.get_real_velocity().length_squared() < 0.65):
		return
	_player_step_in = 0.34
	_play_splash(_player_steps, feet, -5.0)
	_react_to_splash(feet)


func _react_to_splash(feet: Vector3) -> void:
	if (_splash_reaction_in > 0.0 or _mode == Mode.CHASE or _alarm_pursuit
			or _generator_alert != GeneratorAlert.NONE or not _gena.visible
			or _gena.position.distance_squared_to(feet) > SPLASH_HEARING * SPLASH_HEARING):
		return
	if not _clear_line(_gena.position, feet, 0.80):
		var from := _gena.position
		var distance := 0.0
		for point in maze.find_path(from, feet):
			distance += from.distance_to(point)
			from = point
		if distance + from.distance_to(feet) > SPLASH_HEARING:
			return
	_splash_reaction_in = 2.8
	_investigate_at = feet
	if _next_water_line:
		_speak_world(WATER_LINE, true)
	else:
		_speak_world(NOISE_LINES[_next_noise_line], true)
		_next_noise_line = (_next_noise_line + 1) % NOISE_LINES.size()
	_next_water_line = not _next_water_line
	_set_mode(Mode.INVESTIGATE, feet)


func _update_glimpse(feet: Vector3, delta: float) -> void:
	if _glimpse_left > 0.0:
		_glimpse_left -= delta
		if _glimpse_left <= 0.0:
			maze.glimpse.hide()
		return
	if _glimpsed or _mode == Mode.CHASE or workshop.rescue.has_key:
		return
	var face := maze.glimpse.global_position
	var camera := workshop.camera as Camera3D
	var direction := face - camera.global_position
	if (feet.distance_squared_to(face - Vector3.UP) < 3.25
			and (-camera.global_basis.z).dot(direction.normalized()) > 0.56):
		_glimpsed = true
		_glimpse_left = 0.42
		maze.glimpse.show()
		_curtain = 0.16
		_play_at(_world_audio, _sounds[Audio.Cue.SCARE], face, -7.0)


func _follow_model() -> void:
	var waiting := _generator_alert == GeneratorAlert.WARNING
	_gena.visible = not waiting or _rounding_corner
	_lantern.light_energy = 1.0 - smoothstep(0.0, 0.4, _alert_left) if waiting else 1.0
	_lantern.visible = _gena.visible and _lantern.light_energy > 0.0
	_lantern.position = _gena.position + _gena.basis.z * 0.29 + Vector3.UP * 0.93
	_key.position = _gena.position + _gena.basis.x.normalized() * 0.24 - _gena.basis.z.normalized() * 0.03 + Vector3.UP * 0.84
	_key.rotation = Vector3(PI / 2.0, _gena.rotation.y, 0)
	_key.visible = _gena.visible and not workshop.rescue.has_key
	_voice.position = _gena.position + Vector3.UP * 1.47


func _update_hud() -> void:
	if _generator_alert == GeneratorAlert.WARNING:
		var remaining := ceili(_alert_left)
		_hud.text = ("Гена идёт сюда · %d с" if power.is_hidden() else "Спрячься в шкафчике · %d с") % remaining
		if not _generator_succeeded and not power.is_hidden():
			_hud.text = "Генератор сорвало · Спрячься · %d с" % remaining
	elif _generator_alert == GeneratorAlert.LEAVE:
		_hud.text = "Гена уходит"
	elif _generator_alert != GeneratorAlert.NONE:
		_hud.text = "Гена осматривает шкафчики"
	elif _mode == Mode.CHASE:
		_hud.text = "Гена идёт за тобой!"
	elif workshop.rescue.has_key:
		_hud.text = "Ключ у тебя · Вернись к клеткам"
	elif _mode == Mode.BELL_INSPECT:
		_hud.text = "Гена у колокола · Подойди сзади и сними ключи"
	elif _mode == Mode.BELL_APPROACH:
		_hud.text = "Гена идёт к колоколу"
	elif not power.all_powered():
		_hud.text = "Запусти генераторы · %d/%d" % [power.powered_count(), Maze.GENERATOR_ROOMS.size()]
	else:
		_hud.text = "Ключ у Гены · Отвлеки его колоколом в лабиринте"


func _play(clip: StringName) -> void:
	if _animator.current_animation != clip:
		_animator.play(clip, 0.12)


func _play_splash(channel: AudioStreamPlayer3D, point: Vector3, volume: float) -> void:
	channel.pitch_scale = randf_range(1.0, 1.11)
	_play_at(channel, Audio.WATER.pick_random(), point, volume)
	maze.splash(point)


func _play_at(channel: AudioStreamPlayer3D, sound: AudioStream, point: Vector3, volume: float) -> void:
	channel.global_position = point
	channel.stream = sound
	channel.volume_db = volume
	channel.play()


func _play_music(stream: AudioStream) -> void:
	_music.stream = stream
	_music.play()


func _speak_world(line: Array, interrupt := false) -> void:
	if _voice.playing and not interrupt:
		return
	_voice.stream = line[1]
	_voice.play()
	if player.global_position.distance_to(_gena.global_position) < 12.0:
		_show_caption(line[0])
	else:
		_caption.hide()


func _speak_scene(line: Array) -> void:
	_scene_voice.stream = line[1]
	_scene_voice.play()
	_show_caption(line[0])


func _show_caption(line: String) -> void:
	_caption.text = "Гена — " + line
	_caption.show()


func _build_audio() -> void:
	for cue in Audio.Cue.size():
		_sounds.append(Audio.make(cue))
	_world_audio = AudioStreamPlayer3D.new()
	_world_audio.unit_size = 3.2
	_world_audio.max_distance = 15.0
	add_child(_world_audio)
	_steps = AudioStreamPlayer3D.new()
	_steps.unit_size = 3.1
	_steps.max_distance = 12.0
	add_child(_steps)
	_player_steps = AudioStreamPlayer3D.new()
	_player_steps.unit_size = 3.1
	_player_steps.max_distance = 11.0
	add_child(_player_steps)
	_voice = AudioStreamPlayer3D.new()
	_voice.unit_size = 6.0
	_voice.max_distance = 16.0
	_voice.max_db = 1.0
	_voice.volume_db = 1.0
	add_child(_voice)
	_voice.finished.connect(_caption.hide)
	_scene_voice = AudioStreamPlayer.new()
	_scene_voice.volume_db = 0.5
	add_child(_scene_voice)
	_stinger = AudioStreamPlayer.new()
	_stinger.stream = _sounds[Audio.Cue.SCARE]
	add_child(_stinger)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_DB
	add_child(_music)


func _build_key() -> void:
	var brass := Catacombs._color("ca9d47")
	brass.emission_enabled = true
	brass.emission = Color("e2ad56")
	brass.emission_energy_multiplier = 0.32
	var batch := Batch.new()
	for i in 12:
		var a := i * TAU / 12.0
		var b := (i + 1) * TAU / 12.0
		batch.rod(Vector3(cos(a), 0, sin(a)) * 0.047,
			Vector3(cos(b), 0, sin(b)) * 0.047, 0.011, brass)
	for z in [-0.033, 0.027]:
		batch.rod(Vector3(0.031, 0.003, z), Vector3(0.158, 0.003, z * 1.8), 0.013, brass)
		batch.box(Vector3(0.139, 0.003, z * 1.8 + 0.022), Vector3(0.029, 0.024, 0.055), brass)
	_key = batch.mount(self, "KeyRing")
	_key.layers = Catacombs.LIGHT_LAYER


func _build_ui() -> void:
	var overlay := CanvasLayer.new()
	add_child(overlay)
	_veil = ColorRect.new()
	overlay.add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.color = Color("30191400")
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud = Label.new()
	overlay.add_child(_hud)
	_hud.anchor_right = 1.0
	_hud.offset_top = 29.0
	_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.add_theme_font_size_override("font_size", 21)
	_hud.add_theme_color_override("font_color", Color("ffe6bf"))
	_hud.add_theme_color_override("font_outline_color", Color("17100d"))
	_hud.add_theme_constant_override("outline_size", 7)
	_hud.hide()
	_caption = Label.new()
	overlay.add_child(_caption)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_caption.offset_top = -212.0
	_caption.offset_bottom = -156.0
	_caption.offset_left = 24.0
	_caption.offset_right = -24.0
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_size_override("font_size", 22)
	_caption.add_theme_color_override("font_color", Color("ffe6bf"))
	_caption.add_theme_color_override("font_outline_color", Color("17100d"))
	_caption.add_theme_constant_override("outline_size", 8)
	_caption.hide()
	_scare_camera = Camera3D.new()
	_scare_camera.fov = 58.0
	_scare_camera.near = 0.055
	add_child(_scare_camera)
