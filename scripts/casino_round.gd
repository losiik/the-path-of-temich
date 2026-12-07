extends RefCounted

const STARTING_BALANCE := 100
const SPIN_PRICE := 10
const REELS := 5
const ROWS := 3
const JACKPOT := 10000
const DIANA := -1
const TOTAL_SPINS := 10

var spins := 0
var symbols := PackedInt32Array()
var _random := RandomNumberGenerator.new()


func balance() -> int:
	return STARTING_BALANCE - spins * SPIN_PRICE


func finished() -> bool:
	return spins == TOTAL_SPINS


func spin(friend_count: int) -> void:
	assert(not finished() and friend_count > 0)
	spins += 1
	symbols.resize(REELS * ROWS)
	for i in symbols.size():
		symbols[i] = _random.randi_range(0, friend_count - 1)
	if spins == TOTAL_SPINS - 1:
		return
	if spins == TOTAL_SPINS - 2:
		_place_diana(0)
		_place_diana(1)
		return
	var matches := 2 if finished() else _random.randi_range(0, 2)
	if matches == 0:
		return
	var first := _random.randi_range(0, REELS - 2)
	_place_diana(first)
	if matches == 2:
		var second := _random.randi_range(0, REELS - 3)
		_place_diana(second + int(second >= first))
	if finished():
		_place_diana(REELS - 1)


func _place_diana(reel: int) -> void:
	var row := 1 if finished() else _random.randi_range(0, ROWS - 1)
	symbols[reel * ROWS + row] = DIANA
