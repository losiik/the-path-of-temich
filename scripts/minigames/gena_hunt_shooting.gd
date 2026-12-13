extends Resource

@export_group("Match")
@export_range(1, 3) var waves_count := 3
@export_range(1, 9) var shots_per_wave := 3
@export var wave_timer_enabled := true
@export var wave_durations := PackedFloat32Array([15, 12, 10])
@export var movement_speed_multipliers := PackedFloat32Array([1.0, 1.25, 1.5])
@export var unused_shots_count_as_misses := true
@export_range(0.1, 10.0, 0.1) var countdown_duration := 3.0
@export var manual_wave_continue := true
@export_range(0.5, 15.0, 0.5) var wave_result_duration := 3.0

@export_group("Shots")
@export_range(0.1, 3.0, 0.05) var shot_cooldown := 1.5
@export_range(0.1, 1.0, 0.05) var hit_reaction_duration := 0.45
@export_range(0.1, 1.0, 0.05) var burst_duration := 0.3
@export_range(0.3, 3.0, 0.05) var result_duration := 1.15


func feedback_duration() -> float:
	# The final result only waits for the effects. There is no next shot to load.
	return maxf(hit_reaction_duration, maxf(burst_duration, result_duration))


func wave_seconds(index: int) -> float:
	return maxf(0.1, wave_durations[index]) if index < wave_durations.size() else 15.0


func wave_speed(index: int) -> float:
	return maxf(0.1, movement_speed_multipliers[index]) if index < movement_speed_multipliers.size() else 1.0
