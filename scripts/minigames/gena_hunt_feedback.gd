extends Node2D

enum Cover { NONE, BARREL, TREE }

const HuntMatch := preload("res://scripts/minigames/gena_hunt_match.gd")
const Phase := HuntMatch.Phase
const Team := HuntMatch.Team
const FONT := preload("res://assets/minigames/gena_hunt/yard_type.fnt")
const HIT_CUE := preload("res://assets/minigames/gena_hunt/shot_hit.wav")
const MISS_CUE := preload("res://assets/minigames/gena_hunt/shot_miss.wav")
const BAR_Y := 163
const HIT := Color("ff5348")
const MISS := Color("69f797")
const GOLD := Color("ffcc4a")
const PAPER := Color("fff7de")
const INK := Color("090923")
const MUTED := Color("8896bb")
const TRACK := Color("4c4a60")
# Clockwise from the top of cursor.png. Reuse its outline without covering
# the centre or adding another bar across the runner.
const QUARTER_RING := [
	Vector2(0, -6), Vector2(1, -6), Vector2(2, -6), Vector2(3, -5), Vector2(4, -5),
	Vector2(4, -4), Vector2(5, -4), Vector2(5, -3), Vector2(6, -2), Vector2(6, -1),
]
const CONFIRM := Rect2(51, 134, 131, 17)
const MENU := Rect2(188, 134, 81, 17)

@onready var _crosshair: Sprite2D = %Crosshair

var _game: HuntMatch
var _impact: Vector2
var _cover := Cover.NONE
var _hovered := Rect2()
var shooter_pad := false
var runner_pad := false


func bind_match(game: HuntMatch) -> void:
	_game = game


func refresh_phase() -> void:
	_hovered = Rect2()
	$Cue.stream_paused = _game.paused
	if _game.phase == Phase.COUNTDOWN and _game.phase_time == 0.0:
		$Cue.stop()
	queue_redraw()


func hover(point: Vector2) -> void:
	var button := Rect2()
	if CONFIRM.has_point(point):
		button = CONFIRM
	elif MENU.has_point(point):
		button = MENU
	if button != _hovered:
		_hovered = button
		queue_redraw()


func show_shot(point: Vector2, cover: Cover) -> void:
	_impact = point
	_cover = cover
	$Cue.stream = HIT_CUE if _game.history.back().hit else MISS_CUE
	$Cue.play()
	queue_redraw()


func _draw() -> void:
	if _game.paused:
		_panel()
		_headline("ПАУЗА", 52, GOLD, 2)
		_headline("ВОЛНА %d" % [_game.wave + 1], 85, PAPER)
		_history(160, 108, true)
		_buttons("ПРОДОЛЖИТЬ", "P")
		return
	match _game.phase:
		Phase.INSTRUCTIONS:
			_instructions()
		Phase.COUNTDOWN:
			var progress := _game.phase_time / _game.rules.countdown_duration
			_center("ВОЛНА %d/%d" % [_game.wave+1, _game.rules.waves_count], 11, GOLD, 2, 119)
			_center(str(3 - int(progress * 3)), 64, PAPER, 5)
			_bar()
		Phase.PLAYING:
			_shot_result()
			_bar()
		Phase.WAVE_RESULTS, Phase.MATCH_RESULTS:
			_summary(_game.phase == Phase.MATCH_RESULTS)


func _shot_result() -> void:
	if _game.shot_age >= _game.rules.feedback_duration():
		return
	var last := _game.history.back() as HuntMatch.Shot
	if last.timed_out:
		var unused := 0
		for shot in _game.history:
			if shot.wave_index == _game.wave and shot.timed_out:
				unused += 1
		_center("ВРЕМЯ ВЫШЛО", 10, GOLD, 2, 107)
		_center("ШТРАФ КОМАНДЕ ГЕНЫ +%d" % unused, 35, PAPER, 1, 137)
		return
	if _game.shot_age < _game.rules.burst_duration:
		_burst(last.hit, _game.shot_age / _game.rules.burst_duration)
	if _game.shot_age < _game.rules.result_duration:
		var y := 16 + roundi(2.0 * maxf(0.0, 1.0 - _game.shot_age / 0.12))
		var title := "ПОПАЛ!" if last.hit else "МИМО!"
		if _cover == Cover.BARREL:
			title = "В БОЧКУ!"
		elif _cover == Cover.TREE:
			title = "В СОСНУ!"
		var x := 137 if _cover == Cover.NONE else 119
		_center(title, y, HIT if last.hit else MISS, 2, x)
		_center("ШТРАФ КОМАНДЕ ТЁМЫЧА" if last.hit else "ШТРАФ КОМАНДЕ ГЕНЫ", y + 19, PAPER, 1, x)


func _text(x: int, y: int, message: String, color: Color) -> void:
	draw_string(FONT, Vector2(x, y + 7), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, color)


func _center(message: String, y: int, color: Color, zoom := 1, x := 160) -> void:
	draw_set_transform(Vector2(x - message.length() * 3 * zoom, y), 0.0, Vector2.ONE * zoom)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx != 0 or dy != 0:
				_text(dx, dy, message, INK)
	_text(0, 0, message, color)
	draw_set_transform(Vector2.ZERO)


func _headline(message: String, y: int, color: Color, zoom := 1, x := 160) -> void:
	draw_set_transform(Vector2(x - message.length() * 3 * zoom, y), 0.0, Vector2.ONE * zoom)
	_text(0, 0, message, color)
	draw_set_transform(Vector2.ZERO)


func _panel() -> void:
	draw_rect(Rect2(40, 20, 244, 145), INK)
	draw_rect(Rect2(38, 17, 244, 145), Color.BLACK)
	draw_rect(Rect2(40, 19, 240, 141), PAPER, false, 1)
	for x in [40, 277]:
		for y in [19, 157]:
			draw_rect(Rect2(x, y, 3, 3), GOLD)


func _buttons(action: String, key := "ПРОБЕЛ") -> void:
	var pad := shooter_pad or runner_pad
	draw_rect(CONFIRM, PAPER if _hovered == CONFIRM else GOLD)
	draw_rect(MENU, PAPER, _hovered == MENU)
	_headline(("КРЕСТ" if pad else key) + "  " + action, 139, Color.BLACK, 1, 117)
	_headline("В МЕНЮ", 139, Color.BLACK if _hovered == MENU else PAPER, 1, 229)


func _instructions() -> void:
	_panel()
	_headline("ПЕРЕСТРЕЛКА", 25, GOLD, 2)
	_headline("ГЕНЫ И ТЁМЫЧА", 43, PAPER)
	var waves := _game.rules.waves_count
	var shots := _game.rules.shots_per_wave
	var unit := "ВЫСТРЕЛУ" if shots == 1 else ("ВЫСТРЕЛА" if shots < 5 else "ВЫСТРЕЛОВ")
	_headline("%d %s ПО %d %s" % [waves, "ВОЛНА" if waves == 1 else "ВОЛНЫ", shots, unit], 55, PAPER)
	_mark(69, 70, true)
	_text(80, 67, "ПОПАЛ   ШТРАФ КОМАНДЕ ТЁМЫЧА", HIT)
	_mark(69, 81, false)
	_text(80, 78, "МИМО    ШТРАФ КОМАНДЕ ГЕНЫ", MISS)
	_headline("БОЧКИ И СОСНА ПРИКРЫВАЮТ ТЁМЫЧА", 89, GOLD)
	if _game.rules.wave_timer_enabled and _game.rules.unused_shots_count_as_misses:
		_headline("НЕИСПОЛЬЗОВАННЫЙ ПАТРОН - ПРОМАХ", 99, MUTED)
	_headline("1 ГЕНА  " + ("СТИК ПРИЦЕЛ  R2 ОГОНЬ" if shooter_pad else "МЫШЬ ПРИЦЕЛ  ЛКМ ОГОНЬ"), 111, PAPER)
	_headline("2 ТЁМЫЧ  " + ("СТИК БЕГ  КРЕСТ ПРЫЖОК" if runner_pad else "СТРЕЛКИ БЕГ  ПРОБЕЛ ПРЫЖОК"), 122, PAPER)
	_center("КВАДРАТ - ЛЕЧЬ    СТАРТ - ПАУЗА" if runner_pad else "S - ЛЕЧЬ    P - ПАУЗА", 167, PAPER)
	_buttons("НАЧАТЬ")


func _summary(final: bool) -> void:
	_panel()
	var hits := _game.hits(-1 if final else _game.wave)
	var total := _game.total_shots() if final else _game.rules.shots_per_wave
	var title := "СТРЕЛЬБА ОКОНЧЕНА!" if final else "ВОЛНА %d ЗАВЕРШЕНА" % [_game.wave+1]
	_headline(title, 28, PAPER, 2)
	_history(160, 53, true)
	_text(58, 64, "ЗА МАТЧ" if final else "ЗА ВОЛНУ", MUTED)
	_text(159, 64, "ШТРАФЫ ЗА МАТЧ", MUTED)
	_mark(61, 81, true)
	_mark(61, 93, false)
	_text(70, 78, "ПОПАЛ %d/%d" % [hits, total], HIT)
	_text(70, 90, "МИМО  %d/%d" % [total - hits, total], MISS)
	_text(159, 78, "КОМАНДА ТЁМЫЧА  %d" % _game.penalties(Team.TEMYCH), HIT)
	_text(159, 90, "КОМАНДА ГЕНЫ    %d" % _game.penalties(Team.GENA), MISS)
	if final:
		var winner := _game.winner()
		var message := "ПОБЕДИЛ ГЕНА!" if winner == Team.GENA else "ПОБЕДИЛ ТЁМЫЧ!"
		_headline("НИЧЬЯ" if winner == Team.DRAW else message, 108, GOLD, 2)
		for x in [61, 259]:
			for i in 5:
				var half_width: int = [0, 0, 1, 2, 4][i]
				draw_rect(Rect2(x - half_width, 111 + i, 2 * half_width + 1, 1), GOLD)
				draw_rect(Rect2(x - half_width, 119 - i, 2 * half_width + 1, 1), GOLD)
		_buttons("ИГРАТЬ СНОВА", "R")
	else:
		var info := "СЛЕДУЮЩАЯ ВОЛНА  %d" % [_game.wave + 2]
		if _game.rules.wave_timer_enabled:
			info += "     %d С" % ceili(_game.rules.wave_seconds(_game.wave + 1))
		_headline(info, 110, GOLD)
		_buttons("ДАЛЬШЕ")


func _bar() -> void:
	var left := _game.shots_left()
	var hits := _game.hits()
	draw_rect(Rect2(0, BAR_Y, 320, 180 - BAR_Y), Color.BLACK)
	for panel in [Rect2(3,164,89,15), Rect2(95,164,33,15), Rect2(131,164,88,15), Rect2(222,164,95,15)]:
		draw_rect(panel, PAPER, false, 1)
	if _game.is_reloading():
		_reload(left)
	else:
		_text(7, 168, "ВОЛНА %d/%d" % [_game.wave + 1, _game.rules.waves_count], PAPER)
		_ammo(left)
	var seconds := ceili(_game.time_left)
	var timed := _game.rules.wave_timer_enabled and (seconds > 0 or _game.rules.unused_shots_count_as_misses)
	var clock := "%02d С" % mini(seconds, 99) if timed else "-- С"
	_text(100, 168, clock, HIT if seconds <= 3 and timed else GOLD)
	_history(175, 171, false)
	_text(227, 168, "ПОПАЛ", PAPER)
	_text(260, 168, str(hits), HIT)
	_text(276, 168, "МИМО", PAPER)
	_text(303, 168, str(_game.history.size() - hits), MISS)


func _reload(left: int) -> void:
	var progress := _game.shot_age / _game.lock_duration()
	_text(7, 166, "ПЕРЕЗАРЯДКА", GOLD)
	if _game.rules.shots_per_wave == 3:
		for i in left:
			_round_icon(75 + i * 7, 166, true)
	else:
		_text(82, 166, str(left), PAPER)
	draw_rect(Rect2(7, 175, 80, 2), TRACK)
	draw_rect(Rect2(7, 175, floorf(80 * progress), 2), GOLD)
	if _game.shot_age < _game.rules.burst_duration:
		return
	var filled := floori(4 * QUARTER_RING.size() * progress)
	for quadrant in 4:
		for i in QUARTER_RING.size():
			var offset: Vector2 = QUARTER_RING[i].rotated(quadrant * PI / 2.0).round()
			var point := _crosshair.position + offset
			if point.y < BAR_Y:
				var lit := quadrant * QUARTER_RING.size() + i < filled
				draw_rect(Rect2(point, Vector2.ONE), GOLD if lit else MUTED)


func _ammo(left: int) -> void:
	if _game.rules.shots_per_wave == 3:
		for i in 3:
			_round_icon(65 + i * 8, 167, i < left)
	else:
		_text(67, 168, "%d/%d" % [left, _game.rules.shots_per_wave], GOLD)


func _round_icon(x: int, y: int, loaded: bool) -> void:
	var fill := GOLD if loaded else TRACK
	draw_rect(Rect2(x+1, y, 3, 8), fill)
	draw_rect(Rect2(x, y+2, 5, 6), fill)
	draw_rect(Rect2(x, y+8, 5, 1), HIT if loaded else fill)
	if loaded:
		draw_rect(Rect2(x+1, y+2, 1, 4), PAPER)


func _history(cx: int, y: int, large: bool) -> void:
	var waves := _game.rules.waves_count
	var per_wave := _game.rules.shots_per_wave
	var gap := 10 if large else 4
	var room := 194 if large else 81
	var step := mini(14 if large else 8, (room - gap * (waves-1)) / _game.total_shots())
	var x := cx - (step * (_game.total_shots()-1) + gap * (waves-1)) / 2
	for wave in waves:
		for slot in per_wave:
			var i := wave * per_wave + slot
			if i < _game.history.size():
				var hit := _game.history[i].hit
				if step >= 7:
					_mark(x, y, hit)
				else:
					draw_rect(Rect2(x, y-3, step-1, 7 if hit else 4), HIT if hit else MISS)
			elif step >= 7:
				draw_rect(Rect2(x-2, y-2, 5, 5), PAPER if wave == _game.wave else MUTED, false)
			else:
				draw_rect(Rect2(x, y, step-1, 1), MUTED)
			x += step
		x += gap


func _mark(x: int, y: int, hit: bool) -> void:
	if hit:
		draw_rect(Rect2(x-2, y-3, 5, 7), HIT)
		draw_rect(Rect2(x-3, y-2, 7, 5), HIT)
		draw_rect(Rect2(x-1, y-1, 3, 3), Color.BLACK)
		draw_rect(Rect2(x, y, 1, 1), PAPER)
	else:
		for i in range(-3,4):
			draw_rect(Rect2(x+i, y+i, 1, 1), MISS)
			draw_rect(Rect2(x+i, y-i, 1, 1), MISS)


func _burst(hit: bool, progress: float) -> void:
	var frame := int(progress * 6.0)
	if frame < 2:
		var r := 4 + frame * 3
		draw_rect(Rect2(_impact - Vector2(r, 1), Vector2(2*r+1, 3)), GOLD)
		draw_rect(Rect2(_impact - Vector2(1, r), Vector2(3, 2*r+1)), GOLD)
		draw_rect(Rect2(_impact - Vector2(2, 2), Vector2(5, 5)), Color.WHITE)
	for i in 8:
		var angle := i * TAU / 8.0
		var distance := 6 + frame * (3 if i % 2 == 0 else 2)
		var offset := Vector2.from_angle(angle) * distance
		if not hit:
			offset.y = -absf(offset.y) - frame + i % 3
		var pos := _impact + offset.round()
		if hit:
			var color := PAPER if i % 2 == 0 else GOLD
			var arm := 2 if frame < 4 else 1
			draw_rect(Rect2(pos - Vector2(arm, 0), Vector2(2*arm+1, 1)), color)
			draw_rect(Rect2(pos - Vector2(0, arm), Vector2(1, 2*arm+1)), color)
		else:
			var side := 3 if frame < 3 else 2
			var tint := PAPER if i % 2 == 0 else Color("94a7ba")
			if _cover != Cover.NONE:
				tint = GOLD if i % 2 == 0 else Color("d37332")
			draw_rect(Rect2(pos, Vector2.ONE * side), INK)
			draw_rect(Rect2(pos - Vector2.ONE, Vector2.ONE * side), tint)
