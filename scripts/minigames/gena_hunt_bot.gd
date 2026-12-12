extends RefCounted

const Profile := preload("res://scripts/minigames/gena_hunt_bot_profile.gd")
const Runner := preload("res://scripts/minigames/gena_hunt_runner.gd")
const Pose := Runner.State

# The bot chooses inputs. The runner owns all airborne, prone, recovery
# and hit reaction states, including their duration and movement limits.
enum Move { TURN, JUMP, DIVE, PAUSE, RUN, FEINT }

var _profile: Profile
var _rng := RandomNumberGenerator.new()
var _move := Move.RUN
var _previous := Move.RUN
var _direction := 1.0
var _remaining := 0.0


func setup(profile: Profile) -> void:
	_profile = profile
	_direction = -1.0 if _rng.randf() < 0.5 else 1.0
	_previous = Move.RUN
	_run()


func step(delta: float, runner: Runner) -> void:
	if runner.is_reacting():
		runner.step(delta, 0.0, false, false)
		return
	if runner.state not in [Pose.IDLE, Pose.RUN]:
		# Commit to the jump through landing, or wait until fully upright.
		runner.step(delta, _direction, false, false)
		return

	if _move in [Move.JUMP, Move.DIVE]:
		_resume(runner)
	elif _move == Move.PAUSE:
		if _remaining <= 0.0:
			_resume(runner)
	elif _remaining <= 0.0 or runner.seconds_to_edge(_direction) <= delta:
		if _move == Move.FEINT:
			_direction = -_direction
			_run()
		else:
			_choose(runner)

	var axis := 0.0 if _move == Move.PAUSE else _direction
	runner.step(delta, axis, _move == Move.JUMP, _move == Move.DIVE)
	_remaining -= delta


func _run() -> void:
	_move = Move.RUN
	_remaining = _rng.randf_range(_profile.run_min, maxf(_profile.run_min, _profile.run_max))


func _resume(runner: Runner) -> void:
	if _rng.randf() < _profile.reverse_on_recovery:
		_direction = -_direction
	if runner.seconds_to_edge(_direction) < _profile.run_min:
		_direction = -_direction
	_run()


func _choose(runner: Runner) -> void:
	# Don't repeat the last trick or request a dive while it's locked.
	var weights := PackedFloat32Array([_profile.turn, _profile.jump, _profile.dive, _profile.pause])
	if _previous != Move.RUN:
		weights[_previous] = 0.0
	if not runner.can_dive():
		weights[Move.DIVE] = 0.0
	# A custom profile may have disabled every remaining move.
	_move = Move.TURN
	if weights.count(0.0) < weights.size():
		_move = _rng.rand_weighted(weights) as Move
	_previous = _move
	var room := runner.seconds_to_edge(_direction)
	match _move:
		Move.TURN:
			_direction = -_direction
			if room >= _profile.run_min and _rng.randf() < _profile.feint_chance:
				_move = Move.FEINT
				_remaining = _profile.feint_duration
			else:
				_run()
		Move.JUMP:
			# Take off facing into the field when the current arc would hit the edge.
			if room < runner.movement.jump_duration() + runner.movement.land_time:
				_direction = -_direction
		Move.PAUSE:
			_remaining = _profile.pause_duration
