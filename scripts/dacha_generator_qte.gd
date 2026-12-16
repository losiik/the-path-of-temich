extends CanvasLayer

signal resolved(success: bool)

const STEPS := 3
const ROTATION_TIME := 1.60
const HIT_SOUND := preload("res://assets/dacha/maze_sfx/generator_skill_hit.res")

class Dial extends Control:
	const RADIUS := 71.0
	const WINDOW_RADIUS := 0.072
	var progress := 0.0
	var goal := 0.5
	var armed := false

	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center, RADIUS + 13.0, Color("191512ed"), true, -1.0, true)
		draw_arc(center, RADIUS + 9.0, 0.0, TAU, 72, Color("82634a"), 1.0, true)
		draw_arc(center, RADIUS, 0.0, TAU, 72, Color("605346"), 4.0, true)
		for i in 12:
			var tick := Vector2.from_angle(i * TAU / 12.0)
			draw_line(center + tick * (RADIUS - 11.0), center + tick * (RADIUS - 7.0), Color("9b876f"), 1.5, true)
		draw_arc(center, RADIUS, _angle(goal - WINDOW_RADIUS), _angle(goal + WINDOW_RADIUS),
			24, Color("a6cba3"), 8.0, true)
		var needle := Vector2.from_angle(_angle(progress))
		var tangent := needle.orthogonal()
		var tip := center + needle * (RADIUS + 5.0)
		var base := center + needle * (RADIUS - 16.0)
		draw_colored_polygon(PackedVector2Array([tip, base + tangent * 5.0, base - tangent * 5.0]),
			Color("ffd293") if armed else Color("8d7863"))

	func _angle(fraction: float) -> float:
		return -PI / 2.0 + fraction * TAU

var active := false
var _step := 0
var _progress := 0.0
var _goal := 0.0
var _ready_in := 0.0
var _dial: Dial
var _label: Label
var _hit_audio: AudioStreamPlayer


func _ready() -> void:
	_dial = Dial.new()
	add_child(_dial)
	_dial.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_dial.offset_left = -92.0
	_dial.offset_right = 92.0
	_dial.offset_top = -263.0
	_dial.offset_bottom = -79.0
	_dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var input := Label.new()
	input.text = "E / □"
	input.position = Vector2(32, 63)
	input.size.x = 120
	input.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	input.add_theme_font_size_override("font_size", 25)
	input.add_theme_color_override("font_color", Color("ffe6c1"))
	_dial.add_child(input)
	_label = Label.new()
	_label.position = Vector2(32, 100)
	_label.size.x = 120
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_color_override("font_color", Color("d3be9e"))
	_dial.add_child(_label)
	_hit_audio = AudioStreamPlayer.new()
	_hit_audio.stream = HIT_SOUND
	_hit_audio.volume_db = -3.0
	_hit_audio.max_polyphony = 2
	add_child(_hit_audio)
	cancel()


func start() -> void:
	active = true
	_step = 0
	_progress = 0.0
	_ready_in = 0.35
	_dial.progress = 0.0
	_dial.armed = false
	_next_target()
	_dial.show()
	set_physics_process(true)


func cancel() -> void:
	active = false
	_dial.hide()
	set_physics_process(false)


func press() -> void:
	if not active or _ready_in > 0.0:
		return
	if absf(_progress - _goal) > Dial.WINDOW_RADIUS:
		_finish(false)
		return
	_hit_audio.play()
	_step += 1
	if _step == STEPS:
		_finish(true)
	else:
		_next_target()


func _physics_process(delta: float) -> void:
	if _ready_in > 0.0:
		_ready_in -= delta
		return
	_progress += delta / ROTATION_TIME
	if _progress > _goal + Dial.WINDOW_RADIUS:
		_finish(false)
	else:
		_dial.progress = fposmod(_progress, 1.0)
		_dial.armed = true
		_dial.queue_redraw()


func _next_target() -> void:
	_goal = _progress + randf_range(0.43, 0.76)
	_dial.goal = fposmod(_goal, 1.0)
	_dial.queue_redraw()
	_label.text = "%d из %d" % [_step + 1, STEPS]


func _finish(success: bool) -> void:
	cancel()
	resolved.emit(success)
