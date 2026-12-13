## Камера файтинга: следит за серединой между бойцами, слегка приближается при сближении, трясётся от ударов.
## Стартовая позиция и FOV должны совпадать с rest_camera_* и camera_fov_deg у StageBackdrop.
class_name StageCamera
extends Camera3D

@export var fighter_a: Node3D
@export var fighter_b: Node3D
@export var rest_position := Vector3(0.0, 1.1, 5.9)
@export var fov_far := 30.0
@export var fov_near := 27.5
@export var near_distance := 1.5
@export var far_distance := 6.0
## Максимальный сдвиг камеры по X. Больше нельзя: за краем картинки нет изображения.
@export var max_pan := 1.5
@export var follow_speed := 5.0

var _shake := 0.0


func _ready() -> void:
	position = rest_position
	fov = fov_far


func add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _process(delta: float) -> void:
	if fighter_a and fighter_b:
		var mid := (fighter_a.global_position.x + fighter_b.global_position.x) * 0.5
		var tx := clampf(mid, -max_pan, max_pan)
		position.x = lerpf(position.x, tx, 1.0 - exp(-follow_speed * delta))
		var d := absf(fighter_a.global_position.x - fighter_b.global_position.x)
		var target_fov := remap(clampf(d, near_distance, far_distance), near_distance, far_distance, fov_near, fov_far)
		fov = lerpf(fov, target_fov, 1.0 - exp(-3.0 * delta))
	if _shake > 0.0:
		h_offset = randf_range(-1.0, 1.0) * _shake * 0.06
		v_offset = randf_range(-1.0, 1.0) * _shake * 0.04
		_shake = move_toward(_shake, 0.0, delta * 4.0)
	else:
		h_offset = 0.0
		v_offset = 0.0
