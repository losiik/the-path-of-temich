extends RefCounted

const Rules := preload("res://scripts/minigames/gena_hunt_shooting.gd")

enum Phase { INSTRUCTIONS, COUNTDOWN, PLAYING, WAVE_RESULTS, MATCH_RESULTS }
enum Team { GENA, TEMYCH, DRAW }


class Shot:
	var wave_index: int
	var shot_index: int
	var hit: bool
	var target_state: int
	var timestamp: float
	var timed_out: bool
	var penalty_team: Team:
		get:
			return Team.TEMYCH if hit else Team.GENA


var rules: Rules
var phase := Phase.INSTRUCTIONS
var paused := false
var wave := 0
var history: Array[Shot] = []
var phase_time := 0.0
var time_left := 0.0
var shot_age := INF
var _elapsed := 0.0


func _init(settings: Rules) -> void:
	rules = settings


func start() -> void:
	history.clear()
	_elapsed = 0.0
	paused = false
	_begin_wave(0)


func _begin_wave(index: int) -> void:
	wave = index
	time_left = rules.wave_seconds(wave)
	shot_age = INF
	phase = Phase.COUNTDOWN
	phase_time = 0.0


func continue_wave() -> void:
	if phase == Phase.WAVE_RESULTS:
		_begin_wave(wave + 1)


func toggle_pause() -> void:
	if phase in [Phase.COUNTDOWN, Phase.PLAYING]:
		paused = not paused


func shots_left() -> int:
	return (wave + 1) * rules.shots_per_wave - history.size()


func total_shots() -> int:
	return rules.waves_count * rules.shots_per_wave


func hits(in_wave := -1) -> int:
	var count := 0
	for shot in history:
		if shot.hit and (in_wave < 0 or shot.wave_index == in_wave):
			count += 1
	return count


func penalties(team: Team) -> int:
	var count := 0
	for shot in history:
		if shot.penalty_team == team:
			count += 1
	return count


func winner() -> Team:
	var score := hits() * 2 - history.size()
	if score == 0:
		return Team.DRAW
	return Team.GENA if score > 0 else Team.TEMYCH


func lock_duration() -> float:
	if not history.is_empty() and history.back().hit:
		return maxf(rules.shot_cooldown, rules.hit_reaction_duration)
	return rules.shot_cooldown


func is_reloading() -> bool:
	return phase == Phase.PLAYING and shots_left() > 0 and shot_age < lock_duration()


func can_fire() -> bool:
	return phase == Phase.PLAYING and not paused and shots_left() > 0 and not is_reloading()


func register_shot(hit: bool, target_state: int) -> bool:
	if not can_fire():
		return false
	_append(hit, target_state, false)
	return true


func _append(hit: bool, target_state: int, timed_out: bool) -> void:
	var shot := Shot.new()
	shot.wave_index = wave
	shot.shot_index = history.size() % rules.shots_per_wave
	shot.hit = hit
	shot.target_state = target_state
	shot.timestamp = _elapsed
	shot.timed_out = timed_out
	history.append(shot)
	shot_age = 0.0


func tick(delta: float, target_state: int) -> void:
	if paused:
		return
	phase_time += delta
	match phase:
		Phase.COUNTDOWN:
			if phase_time >= rules.countdown_duration:
				phase = Phase.PLAYING
				phase_time = 0.0
		Phase.PLAYING:
			_tick_play(delta, target_state)
		Phase.WAVE_RESULTS:
			if not rules.manual_wave_continue and phase_time >= rules.wave_result_duration:
				continue_wave()


func _tick_play(delta: float, target_state: int) -> void:
	_elapsed += delta
	# Only charge the part of this tick for which a shot was possible.
	var delay := lock_duration()
	var playable := delta - clampf(delay - shot_age, 0.0, delta)
	shot_age += delta
	# At 60 Hz the ninetieth tick can land a fraction below 1.5 seconds.
	if shot_age < delay and delay - shot_age < 0.000001:
		shot_age = delay
	if shots_left() == 0:
		if shot_age >= rules.feedback_duration():
			phase = Phase.MATCH_RESULTS if wave + 1 == rules.waves_count else Phase.WAVE_RESULTS
			phase_time = 0.0
		return
	if not rules.wave_timer_enabled or time_left <= 0.0:
		return
	time_left = maxf(0.0, time_left - playable)
	if time_left < 0.000001:
		time_left = 0.0
		# Optional overtime keeps all nine attempts when automatic misses are off.
		if rules.unused_shots_count_as_misses:
			while shots_left() > 0:
				_append(false, target_state, true)
