extends Resource

# Seconds of uninterrupted running between decisions. A feint is a short
# reversal, followed by a return to the original direction.
@export_group("Timing")
@export_range(0.1, 3.0, 0.01) var run_min := 0.8
@export_range(0.1, 3.0, 0.01) var run_max := 1.4
@export_range(0.1, 0.5, 0.01) var feint_duration := 0.25
@export_range(0.1, 0.6, 0.01) var pause_duration := 0.3

@export_group("Relative weights")
@export_range(0, 100, 1) var turn := 50
@export_range(0, 100, 1) var jump := 24
@export_range(0, 100, 1) var dive := 11
@export_range(0, 100, 1) var pause := 15

@export_group("Direction")
@export_range(0.0, 1.0, 0.01) var feint_chance := 0.1
@export_range(0.0, 1.0, 0.01) var reverse_on_recovery := 0.22
