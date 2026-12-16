extends RefCounted

# Правила готовки шашлыка у беседки. Ничего не знает о камерах, узлах сцены
# и анимациях: только шампуры, жар зон, вспышки жира и итог дегустации.

const ROUND_SECONDS := 62.0
const SKEWER_COUNT := 6
const ZONE_COUNT := 3
const FIRST_BATCH := 3
const SECOND_BATCH_AT := 29.0

const ZONE_NAMES := ["Левый", "Центр", "Правый"]
const SCREEN_ORDER := [0, 3, 1, 4, 2, 5]
const ZONE_START_HEAT := [42.0, 56.0, 47.0]
const ZONE_NATURAL := [46.0, 52.0, 48.0]

# Готовность одной стороны: сырое -> схватилось -> румяное -> подгорело.
const SEARED := 0.45
const READY_MIN := 0.78
const BURNT := 1.18

# Калибровка: при жаре 55 от сырого до румяного ~8 с, румяное окно ~4.1 с.
const HEAT_REF := 55.0
const RATE_AT_REF := 0.0975
const RATE_MIN_FACTOR := 0.18
const RATE_EXPONENT := 1.15

const HEAT_MAX := 100.0
const NORMAL_MIN := 45.0
const NORMAL_MAX := 65.0
const OVERHEAT := 75.0
const FAN_RATE := 26.0
const DAMPER_RATE := 30.0
const INPUT_INERTIA := 3.2
const NATURAL_DRIFT := 0.05

const FLASH_COUNT := 2
const FLASH_WARNING := 1.0
const FLASH_DURATION := 2.2
const FLASH_SAFE_HEAT := 50.0
const FLASH_HEAT := 100.0


class Skewer:
	var sides := [0.0, 0.0]
	var facing := 0
	var zone := 0
	var on_grill := false
	var taken := false


class Zone:
	var heat := 50.0
	var natural := 50.0
	var push := 0.0
	var fire := 0.0


var skewers: Array[Skewer] = []
var zones: Array[Zone] = []
var time_left := ROUND_SECONDS
var finished := false
var events: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var _flash_times: Array[float] = []
var _flash_zones: Array[int] = []
var _flash_warned: Array[bool] = []
var _flash_done: Array[bool] = []
var _second_batch := false


func start(seed_value: int = 0) -> void:
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	skewers.clear()
	zones.clear()
	events.clear()
	_second_batch = false
	finished = false
	time_left = ROUND_SECONDS
	for i in ZONE_COUNT:
		var zone := Zone.new()
		zone.heat = ZONE_START_HEAT[i]
		zone.natural = ZONE_NATURAL[i]
		zones.append(zone)
	for i in SKEWER_COUNT:
		var skewer := Skewer.new()
		skewer.zone = i % ZONE_COUNT
		skewer.on_grill = i < FIRST_BATCH
		skewers.append(skewer)
	# Центральный шампур первой тройки уже схватился: задаёт порядок действий.
	skewers[1].sides[0] = 0.30
	_plan_flashes()


func _plan_flashes() -> void:
	_flash_times.clear()
	_flash_zones.clear()
	_flash_warned.clear()
	_flash_done.clear()
	_flash_times.append(rng.randf_range(11.0, 19.0))
	_flash_times.append(rng.randf_range(36.0, 48.0))
	for i in FLASH_COUNT:
		_flash_zones.append(-1)
		_flash_warned.append(false)
		_flash_done.append(false)


func elapsed() -> float:
	return ROUND_SECONDS - time_left


func step(delta: float, selected_zone: int, fan: float, damper: float) -> void:
	if finished:
		return
	events.clear()
	time_left = maxf(0.0, time_left - delta)
	_update_zones(delta, selected_zone, clampf(fan - damper, -1.0, 1.0))
	_update_flashes()
	_update_cooking(delta)
	if not _second_batch and elapsed() >= SECOND_BATCH_AT:
		_spawn_second_batch()
	if time_left <= 0.0 or _all_taken():
		finished = true


func _update_zones(delta: float, selected_zone: int, effort: float) -> void:
	for index in zones.size():
		var zone := zones[index]
		var target := effort if index == selected_zone else 0.0
		zone.push = move_toward(zone.push, target, delta * INPUT_INERTIA)
		var rate := FAN_RATE if zone.push > 0.0 else DAMPER_RATE
		zone.heat += zone.push * rate * delta
		zone.heat += (zone.natural - zone.heat) * NATURAL_DRIFT * delta
		zone.heat = clampf(zone.heat, 0.0, HEAT_MAX)
		zone.fire = maxf(0.0, zone.fire - delta * (1.0 + 3.0 * maxf(0.0, -zone.push)))


func _update_flashes() -> void:
	var now := elapsed()
	for i in _flash_times.size():
		if _flash_done[i]:
			continue
		var moment: float = _flash_times[i]
		if not _flash_warned[i] and now >= moment - FLASH_WARNING:
			var candidates: Array[int] = []
			for skewer in skewers:
				if skewer.on_grill and skewer.zone not in candidates:
					candidates.append(skewer.zone)
			if candidates.is_empty():
				_flash_done[i] = true
				continue
			_flash_zones[i] = candidates[rng.randi_range(0, candidates.size() - 1)]
			_flash_warned[i] = true
			events.append({"type": "flash_warning", "zone": _flash_zones[i]})
		if now >= moment:
			var zone: Zone = zones[_flash_zones[i]]
			_flash_done[i] = true
			var still_cooking := skewers.any(func(skewer: Skewer) -> bool:
				return skewer.on_grill and skewer.zone == _flash_zones[i])
			if still_cooking and zone.heat >= FLASH_SAFE_HEAT:
				zone.fire = FLASH_DURATION
				events.append({"type": "flash", "zone": _flash_zones[i]})
			else:
				events.append({"type": "fizzle", "zone": _flash_zones[i]})


func _update_cooking(delta: float) -> void:
	for skewer in skewers:
		if not skewer.on_grill or skewer.taken:
			continue
		var heat := zone_heat(skewer.zone)
		var factor := maxf(RATE_MIN_FACTOR, pow(heat / HEAT_REF, RATE_EXPONENT))
		var side: int = skewer.facing
		skewer.sides[side] = minf(skewer.sides[side] + RATE_AT_REF * factor * delta, BURNT + 0.6)


func _spawn_second_batch() -> void:
	_second_batch = true
	for i in range(FIRST_BATCH, SKEWER_COUNT):
		skewers[i].on_grill = true
	events.append({"type": "second_batch"})


func _all_taken() -> bool:
	for skewer in skewers:
		if not skewer.taken:
			return false
	return true


func zone_heat(index: int) -> float:
	var zone := zones[index]
	return FLASH_HEAT if zone.fire > 0.0 else zone.heat


func zone_name(index: int) -> String:
	return ZONE_NAMES[index]


func heat_state(index: int) -> String:
	var heat := zone_heat(index)
	if heat > OVERHEAT:
		return "Перегрев"
	if heat > NORMAL_MAX:
		return "Жарко"
	if heat < NORMAL_MIN:
		return "Слабо"
	return "Норма"


func flip(index: int) -> bool:
	if index < 0:
		return false
	var skewer: Skewer = skewers[index]
	if not skewer.on_grill or skewer.taken:
		return false
	skewer.facing = 1 - skewer.facing
	return true


func take(index: int) -> String:
	if index < 0:
		return ""
	var skewer: Skewer = skewers[index]
	if not skewer.on_grill or skewer.taken:
		return ""
	skewer.taken = true
	skewer.on_grill = false
	return skewer_name(skewer)


func skewer_name(skewer: Skewer) -> String:
	if is_burnt(skewer):
		return "Подгорел"
	if is_ready(skewer):
		return "Готов"
	return "Сырой"


func is_burnt(skewer: Skewer) -> bool:
	return skewer.sides[0] >= BURNT or skewer.sides[1] >= BURNT


func is_ready(skewer: Skewer) -> bool:
	return not is_burnt(skewer) and skewer.sides[0] >= READY_MIN and skewer.sides[1] >= READY_MIN


func next_selectable(from: int, direction: int) -> int:
	if direction == 0:
		return from
	var index := SCREEN_ORDER.find(from)
	if index < 0 and direction < 0:
		index = 0
	for _i in SKEWER_COUNT:
		index = posmod(index + direction, SKEWER_COUNT)
		var skewer: Skewer = skewers[SCREEN_ORDER[index]]
		if skewer.on_grill and not skewer.taken:
			return SCREEN_ORDER[index]
	return -1


func active_on_grill() -> int:
	var count := 0
	for skewer in skewers:
		if skewer.on_grill and not skewer.taken:
			count += 1
	return count


func results() -> Dictionary:
	var success := 0
	var burnt := 0
	var raw := 0
	for skewer in skewers:
		if is_burnt(skewer):
			burnt += 1
		elif is_ready(skewer):
			success += 1
		else:
			raw += 1
	return {"success": success, "burnt": burnt, "raw": raw}


func outcome() -> String:
	var tally := results()
	if int(tally.success) >= 5:
		return "fed"
	if int(tally.success) >= 3:
		return "salvage"
	if int(tally.burnt) >= int(tally.raw):
		return "fail_burnt"
	return "fail_raw"


func sizzle_level() -> float:
	var total := 0.0
	for i in zones.size():
		total += zone_heat(i) * 0.01
	return total / ZONE_COUNT
