extends Node

const GENA_SEAT := 0
const TEMYCH_SEAT := 1
const POLZH_SEAT := 2
const GENA_VOICE_GAIN := 1.5 * 1.5
const POLZH_VOICE_GAIN := 1.5 * 2.0
const MUSIC: Array[AudioStream] = [
	preload("res://assets/pakhra_drive/audio/music/round_1.mp3"),
	preload("res://assets/pakhra_drive/audio/music/round_2.mp3"),
	preload("res://assets/pakhra_drive/audio/music/round_3.mp3"),
	preload("res://assets/pakhra_drive/audio/music/round_4.mp3"),
	preload("res://assets/pakhra_drive/audio/music/round_5.mp3"),
	preload("res://assets/pakhra_drive/audio/music/round_6.mp3"),
	preload("res://assets/pakhra_drive/audio/music/round_7.mp3"),
]
# Match the backing tracks before applying the extra 2 dB reduction.
const MUSIC_GAIN_DB := [-18.7, -18.3, -20.3, -20.4, -20.6, -15.0, -15.4]
const GENA_LINES: Array[AudioStream] = [
	preload("res://assets/pakhra_drive/audio/voices/гена_250.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_бабка.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_газ.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_зюзино.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_кто_так_водит.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_менты.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_на_дачу.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_на_козе.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_на_кой_хуй.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_налево.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_налево2.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_направо.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_пиво.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_поворот.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_придудеться.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_прыгну_за_руль.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_прямо.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_сухарики.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_тапку.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_тормози.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_хуйня.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/гена_шутка.ogg"),
]
const POLZH_LINES: Array[AudioStream] = [
	preload("res://assets/pakhra_drive/audio/voices/пыж_полж1.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/пыж_полж2.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/пыж_полж3.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/пыж_полж4.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/пыж_полж5.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/пыж_полж6.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/пыж_полж7.ogg"),
]
const TEMYCH_LINES: Array[AudioStream] = [
	preload("res://assets/pakhra_drive/audio/voices/темыч_вы_заебали.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/темыч_барецкий_малинка.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/темыч_отсоси.ogg"),
	preload("res://assets/pakhra_drive/audio/voices/темыч_я_колобок.ogg"),
]
const TEMYCH_GAIN_DB := [-6.8, 0.2, 7.2, 10.9]
const GENA_EARLY := preload("res://assets/pakhra_drive/audio/voices/гена_девка.ogg")
const GENA_LATE := preload("res://assets/pakhra_drive/audio/voices/гена_дети_старики.ogg")

var _music := AudioStreamPlayer.new()
var _voice := AudioStreamPlayer.new()
var _voice_bus: StringName
var _decks: Dictionary
var _early_round := -1
var _late_round := -1
var _extra_gena_rounds: Array
var _temych_by_round: Dictionary[int, AudioStream] = {}


func _ready() -> void:
	_voice_bus = StringName("PakhraDialogue_%s" % get_instance_id())
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, _voice_bus)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -3.0
	AudioServer.add_bus_effect(bus, limiter)
	_voice.bus = _voice_bus
	add_child(_music)
	add_child(_voice)


func _exit_tree() -> void:
	end_round()
	var bus := AudioServer.get_bus_index(_voice_bus)
	if bus > 0:
		AudioServer.remove_bus(bus)


func reset_trip() -> void:
	_decks = {
		GENA_SEAT: {"unplayed": [], "last": null},
		POLZH_SEAT: {"unplayed": [], "last": null},
	}
	_early_round = randi_range(0, 1)
	_late_round = randi_range(5, 6)
	var long_rounds := range(2, 7)
	long_rounds.shuffle()
	_extra_gena_rounds = long_rounds.slice(0, 2)
	_temych_by_round.clear()
	# Save the two longest recordings for rounds with fewer reserved Gena waves.
	var temych_rounds := long_rounds.filter(func(index: int) -> bool: return index != _late_round)
	var short_lines := TEMYCH_LINES.slice(0, 2)
	var long_lines := TEMYCH_LINES.slice(2)
	short_lines.shuffle()
	long_lines.shuffle()
	var lines := short_lines + long_lines
	for i in temych_rounds.size():
		_temych_by_round[temych_rounds[i]] = lines[i]


func plan_seats(round_index: int, wave_count: int) -> Array[int]:
	# Reserve 24 Gena waves and seven Polzh waves across the trip,
	# so the full voice library plays even if there are no reversals.
	var gena_count := 1 if round_index < 2 else 4 + int(round_index in _extra_gena_rounds)
	var seats: Array[int] = [POLZH_SEAT]
	if _temych_by_round.has(round_index):
		seats.append(TEMYCH_SEAT)
	for _i in gena_count:
		seats.append(GENA_SEAT)
	while seats.size() < wave_count:
		seats.append(-1)
	seats.shuffle()
	if round_index == _early_round or round_index == _late_round:
		# Give the longer route-specific lines time to finish within the round.
		var opening_slot := randi_range(0, 1)
		var gena_slot := seats.find(GENA_SEAT)
		seats[gena_slot] = seats[opening_slot]
		seats[opening_slot] = GENA_SEAT
	return seats


func start_round(round_index: int) -> void:
	_music.stream = MUSIC[round_index]
	_music.volume_db = MUSIC_GAIN_DB[round_index] - 2.0
	_music.play()


func end_round() -> void:
	_music.stop()
	stop_voice()


func set_paused(paused: bool) -> void:
	_music.stream_paused = paused
	_voice.stream_paused = paused


func draft_voice_order(round_index: int) -> Dictionary:
	var special: AudioStream
	if round_index == _early_round:
		special = GENA_EARLY
	elif round_index == _late_round:
		special = GENA_LATE
	return {"decks": _decks.duplicate(true), "special": special, "temych": _temych_by_round.get(round_index)}


func commit_voice_order(draft: Dictionary) -> void:
	_decks = draft.decks


func draw_line(draft: Dictionary, seat: int) -> AudioStream:
	if seat == TEMYCH_SEAT:
		var line: AudioStream = draft.temych
		draft.temych = null
		return line
	var voice: Dictionary = draft.decks[seat]
	if seat == GENA_SEAT and draft.special != null:
		voice.last = draft.special
		draft.special = null
		return voice.last
	var deck: Array = voice.unplayed
	if deck.is_empty():
		deck.assign(GENA_LINES if seat == GENA_SEAT else POLZH_LINES)
		deck.shuffle()
		if deck.size() > 1 and deck.back() == voice.last:
			deck.push_front(deck.pop_back())
	voice.last = deck.pop_back()
	return voice.last


func play_voice(seat: int, clip: AudioStream) -> void:
	if seat == TEMYCH_SEAT:
		_voice.volume_db = TEMYCH_GAIN_DB[TEMYCH_LINES.find(clip)]
	else:
		_voice.volume_db = linear_to_db(POLZH_VOICE_GAIN if seat == POLZH_SEAT else GENA_VOICE_GAIN)
	_voice.stream = clip
	_voice.play()


func stop_voice() -> void:
	_voice.stop()


func voice_playing() -> bool:
	return _voice.playing
