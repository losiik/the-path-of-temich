extends Node2D

const LAYOUT := preload("res://assets/minigames/gena_hunt/dacha_summer/layers.json")
const ATLAS := preload("res://assets/minigames/gena_hunt/dacha_summer/star_atlas.png")
const STEP := 0.13
const BRIGHTNESS := [0.76, 0.88, 1.0, 1.0, 0.88, 0.66, 0.46, 0.52, 0.63]

var _points: Array = LAYOUT.data.stars.instances
var _timers := PackedFloat32Array()
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	_random.randomize()
	for point in _points:
		_timers.append(-_random.randf_range(0.0, 6.0))


func advance(delta: float) -> void:
	var changed := false
	for i in _timers.size():
		var before := floori(maxf(-1.0, _timers[i] / STEP))
		_timers[i] += delta
		if _timers[i] >= BRIGHTNESS.size() * STEP:
			_timers[i] = -_random.randf_range(2.5, 6.5)
		if before != floori(maxf(-1.0, _timers[i] / STEP)):
			changed = true
	if changed:
		queue_redraw()


func _draw() -> void:
	for i in _points.size():
		var p: Array = _points[i]
		var frame := int(p[2])
		var alpha := float(p[3]) * 0.8
		if _timers[i] >= 0.0:
			var beat := int(_timers[i] / STEP)
			alpha = BRIGHTNESS[beat]
			if beat in [2, 3]:
				frame = mini(frame + 1, 2)
			elif beat in [5, 6, 7]:
				frame = 0
		var dest := Rect2(p[0] - 2, p[1] - 2, 5, 5)
		draw_texture_rect_region(ATLAS, dest, Rect2(frame * 5, 0, 5, 5), Color(Color.WHITE, alpha))
