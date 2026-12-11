extends Camera3D

## Perspective framing for two fighters on a fixed lane. The environment
## remains in world space while the camera tracks and pads the active pair.
@export var player_path := NodePath("../../Player")
@export var opponent_path := NodePath("../../Opponent")
@export var closest_distance := 6.2
@export var side_padding := 1.1
@export var view_center := 0.96
@export var height_above_center := 0.39

@onready var player := get_node_or_null(player_path) as Node3D
@onready var opponent := get_node_or_null(opponent_path) as Node3D


func _process(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(opponent):
		return
	var frame := get_viewport().get_visible_rect().size
	var aspect := frame.x / maxf(frame.y, 1.0)
	var half_y := tan(deg_to_rad(fov * 0.5))
	var center := (player.global_position + opponent.global_position) * 0.5
	var half_span := absf(player.global_position.x - opponent.global_position.x) * 0.5
	var distance := maxf(closest_distance, (half_span + side_padding) / (half_y * aspect))
	var target := Vector3(center.x, center.y + view_center, center.z)
	var goal := target + Vector3(0, height_above_center, distance)
	var ease := 1.0 - exp(-10.0 * delta)
	global_position = global_position.lerp(goal, ease)
	look_at(Vector3(global_position.x, target.y, target.z))
