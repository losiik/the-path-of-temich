extends Node3D

const FighterProfile := preload("res://scripts/minigames/fighter_profile.gd")

signal swing(action: StringName)
enum Contact { HIT, BLOCK, GUARD_BREAK }

const GUARD_PRESSURE_TIME := 2.2
const STEP_START := 0.033
const STEP_END := 0.21
const STEP_TOTAL := 0.37
const STEP_DISTANCE := 0.98

const STRIKES := {
	&"light": {"startup": 0.15, "active": 0.075, "total": 0.40, "miss_recovery": 0.05, "damage": 10, "travel": 0.0, "stagger": 0.26, "blockstun": 0.17},
	&"heavy": {"startup": 0.37, "active": 0.085, "total": 0.84, "miss_recovery": 0.17, "damage": 22, "travel": 0.48, "stagger": 0.40, "blockstun": 0.14},
}

@onready var visual: Sprite3D = $Sprite3D
@onready var shadow: MeshInstance3D = $Shadow

var profile: FighterProfile
var health: int
var facing := 1.0
var mode := &"idle"
var walk_phase := 0.0
var elapsed := 0.0
var guard_lock := 0.0
var guard_pressure := 0.0
var connected := false
var stagger_time := 0.0
var shove_speed := 0.0
var flash_time := 0.0
var flash_color := Color.WHITE


func configure(data: FighterProfile) -> void:
	profile = data
	visual.pixel_size = data.pixel_size / data.texture_scale
	visual.offset = data.sprite_offset * data.texture_scale


func reset_at(point: Vector3, direction: float) -> void:
	position = point
	walk_phase = 0.0
	health = profile.max_health
	facing = direction
	guard_lock = 0.0
	guard_pressure = 0.0
	flash_time = 0.0
	shove_speed = 0.0
	_enter(&"idle")
	refresh_visual()


func accepts_action() -> bool:
	return guard_lock <= 0.0 and mode in [&"idle", &"walk", &"block"]


func attack_in_progress() -> bool:
	return STRIKES.has(mode)


func in_recovery() -> bool:
	if not attack_in_progress():
		return false
	var attack: Dictionary = STRIKES[mode]
	return elapsed >= attack.startup + attack.active


func _attack_duration(attack: Dictionary) -> float:
	return attack.total if connected else float(attack.total) + float(attack.miss_recovery)


func can_buffer(window: float) -> bool:
	if accepts_action():
		return true
	if attack_in_progress():
		return elapsed >= _attack_duration(STRIKES[mode]) - window
	match mode:
		&"backstep": return elapsed >= STEP_TOTAL - window
		&"hit": return elapsed >= stagger_time - window
		&"block": return guard_lock <= window
	return false


func begin_action(action: StringName) -> bool:
	if not accepts_action():
		return false
	if action != &"backstep" and not STRIKES.has(action):
		return false
	_enter(action)
	return true


func advance(delta: float, movement: float, guard: bool) -> float:
	var previous := elapsed
	elapsed += delta
	flash_time = maxf(0.0, flash_time - delta)
	guard_lock = maxf(0.0, guard_lock - delta)
	guard_pressure = maxf(0.0, guard_pressure - delta)
	var travel := 0.0
	if attack_in_progress():
		var attack: Dictionary = STRIKES[mode]
		var swish_at := float(attack.startup) * 0.53
		if previous < swish_at and elapsed >= swish_at:
			swing.emit(mode)
		# A heavy attack moves during its approach. Body separation can stop the lunge.
		var start: float = attack.startup * 0.33
		var stop: float = attack.startup + attack.active * 0.45
		var progress := smoothstep(start, stop, elapsed) - smoothstep(start, stop, previous)
		travel += facing * float(attack.travel) * progress
		if elapsed >= _attack_duration(attack):
			_enter(&"idle")
	elif mode in [&"hit", &"knockdown"]:
		travel += shove_speed * delta
		shove_speed = move_toward(shove_speed, 0.0, 9.0 * delta)
		if mode == &"hit" and elapsed >= stagger_time:
			_enter(&"idle")
	elif mode == &"backstep":
		var progress := smoothstep(STEP_START, STEP_END, elapsed) - smoothstep(STEP_START, STEP_END, previous)
		travel -= facing * STEP_DISTANCE * progress
		if elapsed >= STEP_TOTAL:
			_enter(&"idle")
	elif guard or guard_lock > 0.0:
		if mode != &"block":
			_enter(&"block")
	else:
		var next := &"walk" if absf(movement) > 0.05 else &"idle"
		if next != mode:
			_enter(next)
		travel += movement * profile.walk_speed * delta
	return travel


func can_connect(other_x: float) -> bool:
	if not attack_in_progress() or connected:
		return false
	var attack: Dictionary = STRIKES[mode]
	var distance := other_x - position.x
	var reach := profile.heavy_reach if mode == &"heavy" else profile.light_reach
	return (
		elapsed >= attack.startup and elapsed <= attack.startup + attack.active
		and distance * facing >= 0.0 and absf(distance) <= reach
	)


func place_on_lane(next_x: float) -> void:
	var distance := next_x - position.x
	position.x = next_x
	if profile.walk_stride > 0.0 and mode in [&"walk", &"backstep"]:
		if is_zero_approx(distance) and mode == &"walk":
			_enter(&"idle")
		else:
			walk_phase = fposmod(walk_phase + distance * facing / profile.walk_stride, 1.0)


func receive_strike(action: StringName, direction: float) -> Contact:
	var attack: Dictionary = STRIKES[action]
	var blocked := mode == &"block" and facing * direction < 0.0
	var guard_break := blocked and action == &"heavy" and guard_pressure > 0.0
	if blocked and not guard_break:
		guard_lock = attack.blockstun
		if action == &"heavy":
			health = maxi(1, health - 3)
			guard_pressure = GUARD_PRESSURE_TIME
		flash_time = 0.17
		flash_color = Color(0.62, 0.87, 1.0)
		return Contact.BLOCK

	guard_pressure = 0.0
	guard_lock = 0.0
	health = maxi(0, health - (13 if guard_break else int(attack.damage)))
	stagger_time = attack.stagger
	shove_speed = direction * (2.05 if action == &"heavy" else 1.0)
	flash_time = 0.17
	flash_color = Color(1.0, 0.63, 0.55)
	_enter(&"knockdown" if health == 0 else &"hit")
	return Contact.GUARD_BREAK if guard_break else Contact.HIT


func refresh_visual() -> void:
	var clip := mode
	if mode == &"backstep":
		clip = &"walk" if profile.walk_stride > 0.0 else &"jump"
		if clip == &"walk" and elapsed >= STEP_END:
			clip = &"idle"
	var count := profile.animations.get_frame_count(clip)
	var frame := clampi(_animation_frame(clip), 0, count - 1)
	visual.position.x = 0.0
	if clip == &"walk" and profile.walk_stride > 0.0:
		# Keep the planted sole in place between the discrete atlas poses.
		var cycle_count := maxi(1, profile.walk_cycle.y - profile.walk_cycle.x + 1)
		var pose_phase := roundf(walk_phase * cycle_count) / cycle_count
		visual.position.x = (pose_phase - walk_phase) * profile.walk_stride * facing
	var hop := 0.0
	var baked_lift := 0.0
	if clip == &"jump":
		hop = 0.09 * sin(PI * clampf((elapsed - STEP_START) / (STEP_END - STEP_START), 0.0, 1.0))
		if frame < profile.jump_lift_pixels.size():
			baked_lift = profile.jump_lift_pixels[frame] * profile.pixel_size
	visual.texture = profile.animations.get_frame_texture(clip, frame)
	visual.flip_h = facing < 0.0
	visual.position.y = hop - baked_lift
	visual.modulate = Color.WHITE.lerp(flash_color, minf(flash_time * 7.0, 0.9))
	var shadow_scale := 1.0 - hop * 0.33
	shadow.scale = Vector3(shadow_scale, 1.0, shadow_scale)
	shadow.transparency = hop * 0.56


func _enter(next: StringName) -> void:
	if mode not in [&"walk", &"backstep"]:
		walk_phase = 0.0
	mode = next
	elapsed = 0.0
	connected = false


func _animation_frame(clip: StringName) -> int:
	if clip == &"idle":
		var count := profile.animations.get_frame_count(clip)
		return floori(elapsed * profile.animations.get_animation_speed(clip)) % count
	if clip == &"walk":
		var cycle := profile.walk_cycle
		var count := maxi(1, cycle.y - cycle.x + 1)
		if profile.walk_stride > 0.0:
			return cycle.x + roundi(walk_phase * count) % count
		return cycle.x + floori(elapsed * 33.0) % count

	var frames := profile.frames_for(clip)
	if attack_in_progress():
		var attack: Dictionary = STRIKES[mode]
		if elapsed < attack.startup:
			return _between(frames.x, frames.y, elapsed, attack.startup)
		var active_time: float = elapsed - attack.startup
		if active_time < attack.active:
			return _between(frames.y, frames.z, active_time, attack.active)
		return _between(frames.z, frames.w, active_time - attack.active, _attack_duration(attack) - attack.startup - attack.active)
	if mode == &"backstep":
		if elapsed < STEP_START:
			return _between(frames.x, frames.y, elapsed, STEP_START)
		if elapsed < STEP_END:
			return _between(frames.y, frames.z, elapsed - STEP_START, STEP_END - STEP_START)
		return _between(frames.z, frames.w, elapsed - STEP_END, STEP_TOTAL - STEP_END)
	if mode == &"block":
		return _between(frames.x, frames.y, elapsed, 0.135)
	if mode == &"knockdown":
		return _between(frames.x, frames.w, elapsed, 0.64)
	return _between(frames.x, frames.w, elapsed, stagger_time)


func _between(first: int, last: int, time: float, duration: float) -> int:
	return roundi(lerpf(first, last, clampf(time / maxf(duration, 0.01), 0.0, 1.0)))
