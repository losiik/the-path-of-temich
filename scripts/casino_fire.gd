extends Control

## The original ReelFire tongue outline and flicker in Godot canvas coordinates.
const TONGUES := 7
const OUTER_TIP := Color(1.0, .294, .082, .459)
const OUTER_BASE := Color(1.0, .635, .122, 1)
const INNER_TIP := Color(1.0, .749, .278, .451)
const INNER_BASE := Color(1.0, .949, .69, 1)

var _outline := PackedVector2Array()
var _glow: StyleBoxFlat
var _rim: StyleBoxFlat
var _core: StyleBoxFlat
var _seconds := 0.0
var _last_frame := -1
var _intensity := 1.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	var start := Vector2(.13, 1)
	_outline.append(start)
	for segment: Array in [
		[Vector2(-.04,.73),Vector2(.19,.53),Vector2(.26,.30)],
		[Vector2(.39,.41),Vector2(.37,.51),Vector2(.43,.57)],
		[Vector2(.54,.40),Vector2(.73,.18),Vector2(.65,.01)],
		[Vector2(.85,.25),Vector2(.91,.59),Vector2(.78,.68)],
		[Vector2(.89,.65),Vector2(.94,.58),Vector2(.96,.56)],
		[Vector2(1.03,.77),Vector2(.93,.94),Vector2(.85,1)],
	]:
		for i in range(1, 6):
			_outline.append(start.bezier_interpolate(segment[0], segment[1], segment[2], float(i) / 5))
		start = segment[2]
	_glow = _outline_style(9, Color("ff5b17d4"))
	_rim = _outline_style(4, Color("fba62a"))
	_core = _outline_style(2, Color("fff4ab"))
	show_fire(0)


func show_fire(strength: float) -> void:
	_intensity = strength
	_seconds = 0
	_last_frame = -1
	visible = strength > 0
	set_process(visible)
	queue_redraw()


func _process(delta: float) -> void:
	_seconds += delta
	var frame := int(_seconds * 30)
	if frame != _last_frame:
		_last_frame = frame
		queue_redraw()


func _draw() -> void:
	if not visible or size.x <= 9 or size.y <= 9 or _outline.is_empty():
		return
	var seconds := _seconds
	var pulse := .72 + .10 * sin(seconds * 8) + .17 * _intensity
	var bounds := Rect2(Vector2(4.5, 4.5), size - Vector2(9, 9))
	for style in [_glow, _rim, _core]:
		var color: Color = style.get_meta("fire_color")
		style.border_color = Color(color, color.a * pulse)
		draw_style_box(style, bounds)
	_heat(Rect2(Vector2.ZERO, Vector2(size.x * .12, size.y)), true, false, pulse)
	_heat(Rect2(Vector2(size.x * .88, 0), Vector2(size.x * .12, size.y)), true, true, pulse)
	_heat(Rect2(Vector2.ZERO, Vector2(size.x, size.y * .12)), false, false, pulse)
	_heat(Rect2(Vector2(0, size.y * .88), Vector2(size.x, size.y * .12)), false, true, pulse)
	var spacing := size.x / TONGUES
	var flame_size := minf(78 + 19 * _intensity, size.y * .25)
	for i in TONGUES:
		var flicker := .5 + .5 * sin(seconds * (10 + i % 3) + i * 2.2)
		var height := flame_size * (.55 + .53 * flicker)
		var x := i * spacing - spacing * .13
		_tongue(x, spacing * 1.42, height, size.y, OUTER_TIP, OUTER_BASE)
		_tongue(x + spacing * .28, spacing * .76, height * .67, size.y, INNER_TIP, INNER_BASE)
		_tongue(x + spacing * .16, spacing * 1.06, -height * .39, 0, OUTER_TIP, OUTER_BASE)
		_tongue(x + spacing * .36, spacing * .59, -height * .25, 0, INNER_TIP, INNER_BASE)
		var lift := fposmod(seconds * (.8 + i * .025) + i * .21, 1)
		draw_set_transform(Vector2(x + spacing * .62 + 4 * sin(lift * 6 + i),
				size.y - 9 - lift * flame_size * 1.7), 0, Vector2(1.6, 2.7))
		draw_circle(Vector2.ZERO, 1, Color(1, .851, .522, 1 - lift), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)


func _tongue(x: float, width: float, height: float, base: float, tip: Color, root: Color) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for point in _outline:
		points.append(Vector2(x + width * point.x, base + (point.y - 1) * height))
		colors.append(tip.lerp(root, point.y))
	draw_polygon(points, colors)


func _heat(rect: Rect2, horizontal: bool, flip: bool, pulse: float) -> void:
	var hot := Color(1, .408, .11, .45 * pulse)
	var clear := Color(hot, 0)
	var a := clear if flip else hot
	var b := hot if flip else clear
	var corners := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)])
	draw_polygon(corners, PackedColorArray([a, b, b, a] if horizontal else [a, a, b, b]))


func _outline_style(width: int, color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.set_corner_radius_all(8)
	style.set_border_width_all(width)
	style.set_meta("fire_color", color)
	return style
