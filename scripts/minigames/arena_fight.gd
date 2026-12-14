extends Node3D

const FighterProfile := preload("res://scripts/minigames/fighter_profile.gd")
const Duelist := preload("res://scripts/minigames/arena_duelist.gd")
const DuelControls := preload("res://scripts/minigames/duel_controls.gd")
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
@onready var controls: DuelControls = $DuelControls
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
var buffered_action: Array[StringName] = [&"", &""]
var buffered_left: Array[float] = [0.0, 0.0]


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
	controls.disconnected.connect(_pad_lost)
	controls.devices_changed.connect(_refresh_controls)
	_new_match()


func _fighters_are_playable() -> bool:
	return (
		player_profile != null and opponent_profile != null
		and player_profile.is_playable() and opponent_profile.is_playable()
	)


func _input(event: InputEvent) -> void:
	var slot := controls.slot_for(event)
	var light := controls.trigger_pressed(event, slot)
	if (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")) \
			and phase not in [Phase.MATCH_END, Phase.UNAVAILABLE]:
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if paused or phase != Phase.ACTIVE:
		return
	if light:
		_queue_action(slot, &"light")
	elif slot >= 0 and event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_RIGHT_SHOULDER: _queue_action(slot, &"heavy")
			JOY_BUTTON_A: _queue_action(slot, &"backstep")
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT: _queue_action(0, &"light")
			MOUSE_BUTTON_RIGHT: _queue_action(0, &"heavy")
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE: _queue_action(0, &"backstep")
			KEY_J: _queue_action(1, &"light")
			KEY_K: _queue_action(1, &"heavy")
			KEY_L: _queue_action(1, &"backstep")


func _queue_action(slot: int, action: StringName) -> void:
	var fighter := player if slot == 0 else opponent
	if fighter.can_buffer(INPUT_BUFFER):
		buffered_action[slot] = action
		buffered_left[slot] = INPUT_BUFFER
	get_viewport().set_input_as_handled()


func _human_step(fighter: Duelist, slot: int, delta: float) -> float:
	if buffered_left[slot] > 0.0:
		if fighter.begin_action(buffered_action[slot]):
			buffered_left[slot] = 0.0
		else:
			buffered_left[slot] -= delta
	var motion := controls.horizontal(slot, KEY_A, KEY_D) if slot == 0 \
			else controls.horizontal(slot, KEY_LEFT, KEY_RIGHT)
	return fighter.advance(delta, motion, controls.guarding(slot))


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
	var player_step := _human_step(player, 0, delta)
	var opponent_step := _human_step(opponent, 1, delta)
	_move_pair(player_step, opponent_step)
	_resolve_strikes()
	player.refresh_visual()
	opponent.refresh_visual()
	_update_hud()

	if player.health <= 0 or opponent.health <= 0 or round_left <= 0.0:
		_finish_round()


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
	var opponent_punish := player.in_recovery()
	if player_hits:
		player.connected = true
		_show_impact(player_strike, opponent.receive_strike(player_strike, player.facing), player_punish, player)
	if opponent_hits:
		opponent.connected = true
		_show_impact(opponent_strike, player.receive_strike(opponent_strike, opponent.facing), opponent_punish, opponent)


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
	_refresh_controls()
	$HUD/Controls.show()
	player_wins = 0
	opponent_wins = 0
	round_number = 1
	_start_round()


func _refresh_controls() -> void:
	var pad := "Стик — ходьба    R2 — лёгкий    R1 — сильный    L2 — блок    ✕ — отскок"
	var hint := "1  Тёмыч    ·    2  Кот    ·    " + pad
	if not (controls.has_pad(0) and controls.has_pad(1)):
		var first := "A / D — ходьба    ЛКМ / ПКМ — удары    S — блок    Пробел — отскок"
		var second := "← / → — ходьба    J / K — удары    ↓ — блок    L — отскок"
		hint = "Тёмыч    " + (pad if controls.has_pad(0) else first)
		hint += "\nКот    " + (pad if controls.has_pad(1) else second)
	$HUD/Controls/Keys.text = hint + "    ·    Options / Esc — пауза"
	$HUD/Controls.offset_top = -84 if "\n" in hint else -61


func _pad_lost() -> void:
	if not paused and phase not in [Phase.MATCH_END, Phase.UNAVAILABLE]:
		_toggle_pause()
		overlay_title.text = "Геймпад отключён"


func _start_round() -> void:
	player.reset_at(lane.get_node("LeftStart").global_position, 1.0)
	opponent.reset_at(lane.get_node("RightStart").global_position, -1.0)
	phase = Phase.INTRO
	paused = false
	stage_left = 1.05
	hitstop = 0.0
	notice_left = 0.0
	impact_left = 0.0
	buffered_left.fill(0.0)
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
	buffered_left.fill(0.0)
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
	buffered_left.fill(0.0)
	if paused:
		_show_overlay("Пауза", true, true)
	else:
		_refresh_controls()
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
