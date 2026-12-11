extends Node3D

const FighterProfile := preload("res://scripts/minigames/fighter_profile.gd")
const Duelist := preload("res://scripts/minigames/arena_duelist.gd")
const FightHeader := preload("res://scripts/minigames/fight_header.gd")
const MENU := "res://scenes/main_menu.tscn"
const ROUND_SECONDS := 60.0
const WINS_NEEDED := 2
const INPUT_BUFFER := 0.10
const MAX_SEPARATION := 4.3
const SWISH := preload("res://assets/minigames/fight_audio/swing.wav")
const HIT_LIGHT := preload("res://assets/minigames/fight_audio/light.wav")
const HIT_HEAVY := preload("res://assets/minigames/fight_audio/heavy.wav")
const BLOCK_SOUND := preload("res://assets/minigames/fight_audio/guard.wav")

enum Phase { INTRO, ACTIVE, ROUND_END, MATCH_END, UNAVAILABLE }

@export var player_profile: FighterProfile
@export var opponent_profile: FighterProfile

@onready var player: Duelist = $Player
@onready var opponent: Duelist = $Opponent
@onready var lane: Node3D = $Arena/FightLane
@onready var camera: StageCamera = $Arena/Camera3D
@onready var top: FightHeader = $HUD/Header/Top
@onready var message: Label = $HUD/Message
@onready var impact: Label = $HUD/Impact
@onready var overlay: Control = $HUD/Overlay
@onready var overlay_title: Label = $HUD/Overlay/Card/Body/Title
@onready var resume: Button = $HUD/Overlay/Card/Body/Resume
@onready var restart: Button = $HUD/Overlay/Card/Body/Restart
@onready var audio: AudioStreamPlayer = $FightAudio
var effects: AudioStreamPlaybackPolyphonic

var phase := Phase.UNAVAILABLE
var round_number := 1
var player_wins := 0
var opponent_wins := 0
var round_left := ROUND_SECONDS
var paused := false
var stage_left := 0.0
var hitstop := 0.0
var notice_left := 0.0
var impact_left := 0.0
var buffered_action := &""
var buffered_left := 0.0

var random := RandomNumberGenerator.new()
var cpu_wait := 0.0
var cpu_move := 0.0
var cpu_guard := false
var cpu_last_strike := &"heavy"
var seen_strike := &""
var same_strikes := 0
var memory_left := 0.0
var observed_attack := false


func _ready() -> void:
	resume.pressed.connect(_toggle_pause)
	restart.pressed.connect(_new_match)
	$HUD/Overlay/Card/Body/Exit.pressed.connect(_exit_to_menu)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not _fighters_are_playable():
		_show_overlay("Требуются анимации бойцов", false, false)
		$HUD/Controls.hide()
		$HUD/Header.hide()
		return
	player.configure(player_profile)
	opponent.configure(opponent_profile)
	audio.play()
	effects = audio.get_stream_playback() as AudioStreamPlaybackPolyphonic
	player.swing.connect(_play_swing)
	opponent.swing.connect(_play_swing)
	top.setup(player_profile.display_name, opponent_profile.display_name, WINS_NEEDED)
	random.randomize()
	_new_match()


func _fighters_are_playable() -> bool:
	return (
		player_profile != null and opponent_profile != null
		and player_profile.is_playable() and opponent_profile.is_playable()
	)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and phase not in [Phase.MATCH_END, Phase.UNAVAILABLE]:
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if paused or phase != Phase.ACTIVE:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_queue_action(&"heavy")
	elif event.is_action_pressed(&"fight"):
		_queue_action(&"light")
	elif event.is_action_pressed(&"jump"):
		_queue_action(&"backstep")


func _queue_action(action: StringName) -> void:
	if player.can_buffer(INPUT_BUFFER):
		buffered_action = action
		buffered_left = INPUT_BUFFER
	get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if paused or phase in [Phase.MATCH_END, Phase.UNAVAILABLE]:
		return
	if phase != Phase.ACTIVE:
		_tick_between_rounds(delta)
		return
	if notice_left > 0.0:
		notice_left -= delta
		if notice_left <= 0.0:
			message.hide()
	if impact_left > 0.0:
		impact_left -= delta
		if impact_left <= 0.0:
			impact.hide()
	if hitstop > 0.0:
		hitstop -= delta
		return

	round_left = maxf(0.0, round_left - delta)
	_face_opponents()
	if buffered_left > 0.0:
		if player.begin_action(buffered_action):
			buffered_left = 0.0
		else:
			buffered_left -= delta
	_decide_cpu(delta)
	var motion := Input.get_axis(&"move_left", &"move_right")
	var block := Input.is_action_pressed(&"move_backward")
	var player_step := player.advance(delta, motion, block)
	var opponent_step := opponent.advance(delta, cpu_move, cpu_guard)
	_move_pair(player_step, opponent_step)
	_resolve_strikes()
	player.refresh_visual()
	opponent.refresh_visual()
	_update_hud()

	if player.health <= 0 or opponent.health <= 0 or round_left <= 0.0:
		_finish_round()


func _decide_cpu(delta: float) -> void:
	# Only recognise a move once the wind-up has actually been visible.
	memory_left -= delta
	if memory_left <= 0.0:
		same_strikes = 0
	var visible_attack := player.attack_in_progress() and player.elapsed >= 0.14
	if visible_attack and not observed_attack:
		same_strikes = mini(4, same_strikes + 1) if seen_strike == player.mode else 1
		seen_strike = player.mode
		memory_left = 2.2
	observed_attack = visible_attack
	cpu_wait -= delta
	if cpu_wait > 0.0 or not opponent.accepts_action():
		return
	var distance := absf(player.position.x - opponent.position.x)
	var jab_range := opponent.profile.light_reach
	var lunge_range := opponent.profile.heavy_reach + 0.40
	cpu_wait = random.randf_range(0.14, 0.24)
	cpu_guard = false
	cpu_move = 0.0
	if distance > lunge_range:
		cpu_move = opponent.facing
		return
	# A whiff or a blocked swing leaves time to take the initiative.
	if player.in_recovery() and player.elapsed >= Duelist.STRIKES[player.mode].startup + 0.11:
		if distance <= jab_range:
			_cpu_strike(&"light")
		elif distance > player.profile.light_reach or player.mode == &"heavy":
			_cpu_strike(&"heavy")
		else:
			cpu_move = opponent.facing
		return
	if visible_attack and random.randf() < (0.90 if same_strikes >= 2 else 0.70):
		if player.mode == &"heavy" and distance <= jab_range and player.elapsed < 0.20:
			_cpu_strike(&"light")
		else:
			cpu_guard = true
		return
	if same_strikes >= 2 and random.randf() < 0.84:
		if seen_strike == &"heavy" or distance <= jab_range:
			cpu_guard = true
		else:
			_cpu_strike(&"heavy")
		return
	if player.mode == &"block" and player.elapsed > 0.28:
		_cpu_strike(&"heavy")
		return
	var choice := random.randf()
	if distance > jab_range:
		if choice < 0.50:
			_cpu_strike(&"heavy")
		else:
			cpu_move = opponent.facing
	elif choice < 0.17 and absf(opponent.position.x - lane.get_node("RightLimit").position.x) > 0.75:
		opponent.begin_action(&"backstep")
	elif choice < 0.38:
		cpu_guard = true
	else:
		_cpu_strike(&"heavy" if cpu_last_strike == &"light" and choice < 0.66 else &"light")


func _cpu_strike(strike: StringName) -> void:
	if opponent.begin_action(strike):
		cpu_last_strike = strike
		cpu_move = 0.0
		cpu_wait = float(Duelist.STRIKES[strike].total) + random.randf_range(0.04, 0.20)


func _face_opponents() -> void:
	var direction := 1.0 if player.position.x <= opponent.position.x else -1.0
	if player.accepts_action():
		player.facing = direction
	if opponent.accepts_action():
		opponent.facing = -direction


func _move_pair(player_step: float, opponent_step: float) -> void:
	var low: float = lane.get_node("LeftLimit").position.x
	var high: float = lane.get_node("RightLimit").position.x
	var player_is_left := player.position.x <= opponent.position.x
	var left := player if player_is_left else opponent
	var right := opponent if player_is_left else player
	var left_step := player_step if player_is_left else opponent_step
	var right_step := opponent_step if player_is_left else player_step
	var next_left := clampf(left.position.x + left_step, low, high)
	var next_right := clampf(right.position.x + right_step, low, high)
	var gap := left.profile.body_half_width + right.profile.body_half_width
	if next_right - next_left < gap:
		if left_step > 0.0 and right_step >= 0.0:
			next_left = next_right - gap
		elif right_step < 0.0 and left_step <= 0.0:
			next_right = next_left + gap
		else:
			next_left = (next_left + next_right - gap) * 0.5
			next_right = next_left + gap
		next_left = clampf(next_left, low, high - gap)
		next_right = next_left + gap
	if next_right - next_left > MAX_SEPARATION:
		if next_left < left.position.x:
			next_left = left.position.x
		if next_right > right.position.x:
			next_right = right.position.x
	left.place_on_lane(next_left)
	right.place_on_lane(next_right)


func _resolve_strikes() -> void:
	var player_hits := player.can_connect(opponent.position.x)
	var opponent_hits := opponent.can_connect(player.position.x)
	var player_strike := player.mode
	var opponent_strike := opponent.mode
	var player_punish := opponent.in_recovery()
	var cpu_punish := player.in_recovery()
	if player_hits:
		player.connected = true
		_show_impact(player_strike, opponent.receive_strike(player_strike, player.facing), player_punish, player)
	if opponent_hits:
		opponent.connected = true
		_show_impact(opponent_strike, player.receive_strike(opponent_strike, opponent.facing), cpu_punish, opponent)


func _play_swing(action: StringName) -> void:
	effects.play_stream(SWISH, 0.0, -7.0, 0.83 if action == &"heavy" else 1.18)


func _show_impact(action: StringName, contact: Duelist.Contact, punish: bool, attacker: Duelist) -> void:
	var shake := 1.0 if action == &"heavy" else 0.45
	camera.add_shake(0.15 if contact == Duelist.Contact.BLOCK else shake)
	hitstop = maxf(hitstop, 0.065 if action == &"heavy" else 0.042)
	var sound := HIT_HEAVY if action == &"heavy" else HIT_LIGHT
	effects.play_stream(BLOCK_SOUND if contact == Duelist.Contact.BLOCK else sound)
	if contact == Duelist.Contact.GUARD_BREAK:
		impact.text = "Пробой блока"
		impact.modulate = Color(1.0, 0.69, 0.48)
	elif contact == Duelist.Contact.BLOCK:
		impact.text = "Блок ослаблен" if action == &"heavy" else "Блок"
		impact.modulate = Color(0.73, 0.91, 1.0)
	elif punish:
		impact.text = "%s · Ответный удар" % attacker.profile.display_name
		impact.modulate = Color(1.0, 0.86, 0.55)
	else:
		impact.hide()
		return
	impact_left = 0.48
	impact.show()


func _new_match() -> void:
	player_wins = 0
	opponent_wins = 0
	round_number = 1
	_start_round()


func _start_round() -> void:
	player.reset_at(lane.get_node("LeftStart").global_position, 1.0)
	opponent.reset_at(lane.get_node("RightStart").global_position, -1.0)
	phase = Phase.INTRO
	paused = false
	stage_left = 1.05
	hitstop = 0.0
	notice_left = 0.0
	impact_left = 0.0
	cpu_wait = 0.31
	cpu_move = 0.0
	cpu_guard = false
	cpu_last_strike = &"heavy"
	same_strikes = 0
	memory_left = 0.0
	observed_attack = false
	buffered_left = 0.0
	round_left = ROUND_SECONDS
	overlay.hide()
	impact.hide()
	message.text = "Раунд %d" % round_number
	message.show()
	_update_hud()


func _tick_between_rounds(delta: float) -> void:
	stage_left -= delta
	player.advance(delta, 0.0, false)
	opponent.advance(delta, 0.0, false)
	player.refresh_visual()
	opponent.refresh_visual()
	if stage_left > 0.0:
		return
	if phase == Phase.INTRO:
		phase = Phase.ACTIVE
		notice_left = 0.55
		message.text = "Бой!"
	elif player_wins >= WINS_NEEDED or opponent_wins >= WINS_NEEDED:
		phase = Phase.MATCH_END
		message.hide()
		var winner := player_profile.display_name if player_wins >= WINS_NEEDED else opponent_profile.display_name
		_show_overlay("Победитель — %s" % winner, false, true)
	else:
		round_number += 1
		_start_round()


func _finish_round() -> void:
	phase = Phase.ROUND_END
	stage_left = 1.95
	buffered_left = 0.0
	if player.health == opponent.health:
		message.text = "Ничья"
	elif player.health > opponent.health:
		player_wins += 1
		message.text = "%s побеждает" % player_profile.display_name
	else:
		opponent_wins += 1
		message.text = "%s побеждает" % opponent_profile.display_name
	if mini(player.health, opponent.health) == 0 and player.health != opponent.health:
		message.text = "Нокаут"
	message.show()
	impact.hide()
	_update_hud()


func _update_hud() -> void:
	top.set_health(
		float(player.health) / player_profile.max_health,
		float(opponent.health) / opponent_profile.max_health,
	)
	top.set_round(player_wins, opponent_wins, ceili(round_left))
	top.set_guard_pressure(player.guard_pressure > 0.0, opponent.guard_pressure > 0.0)


func _toggle_pause() -> void:
	paused = not paused
	buffered_left = 0.0
	if paused:
		_show_overlay("Пауза", true, true)
	else:
		overlay.hide()


func _show_overlay(title: String, can_resume: bool, can_restart: bool) -> void:
	overlay_title.text = title
	$HUD/Overlay/Card/Body/Advice.visible = can_resume
	resume.visible = can_resume
	restart.visible = can_restart
	overlay.show()
	if can_resume:
		resume.grab_focus()
	elif can_restart:
		restart.grab_focus()
	else:
		$HUD/Overlay/Card/Body/Exit.grab_focus()


func _exit_to_menu() -> void:
	var result := get_tree().change_scene_to_file(MENU)
	if result != OK:
		push_error("Не удалось открыть главное меню: %s" % error_string(result))
