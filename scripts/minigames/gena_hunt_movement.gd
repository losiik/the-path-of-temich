extends Resource

# Distances in the 320 × 180 viewport, times in seconds.
@export_range(1, 320, 1) var run_speed := 88.0
@export_range(1, 128, 1) var jump_height := 47.0
@export_range(50, 2000, 10) var gravity := 760.0
@export_range(0.01, 1.0, 0.01) var land_time := 0.10
@export_range(0.01, 1.0, 0.01) var dive_time := 0.13
@export_range(0.01, 3.0, 0.01) var prone_duration := 0.35
@export_range(0.01, 1.0, 0.01) var get_up_time := 0.18
@export_range(0.0, 5.0, 0.1) var prone_cooldown := 1.2


func jump_duration() -> float:
	return 2.0 * sqrt(2.0 * jump_height / gravity)
