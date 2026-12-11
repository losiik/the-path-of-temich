extends Control

const HEALTH_SHADER := preload("res://scenes/minigames/fight_health.gdshader")
const WIDTH := 1200.0
const PLAYER_TINT := Color("#63e5ff")
const OPPONENT_TINT := Color("#ff4e53")
const INK := Color("#f0f7ff")
const SILVER := Color("#d0dbe9")
const STEEL := Color("#314866")
const GUARD := Color("#ffd086")
const CLOCK: Array[Vector2] = [
	Vector2(543, 4), Vector2(657, 4), Vector2(668, 15), Vector2(668, 44),
	Vector2(640, 69), Vector2(620, 69), Vector2(600, 84), Vector2(580, 69),
	Vector2(560, 69), Vector2(532, 44), Vector2(532, 15),
]
const WING: Array[Vector2] = [
	Vector2(4, 17), Vector2(15, 2), Vector2(193, 2), Vector2(213, 20),
	Vector2(414, 20), Vector2(430, 14), Vector2(489, 14), Vector2(504, 24),
	Vector2(550, 24), Vector2(570, 47), Vector2(559, 71), Vector2(537, 71),
	Vector2(524, 77), Vector2(467, 77), Vector2(452, 69), Vector2(195, 69),
	Vector2(181, 77), Vector2(62, 77), Vector2(20, 38), Vector2(4, 30),
]
const WELL: Array[Vector2] = [
	Vector2(19, 28), Vector2(499, 28), Vector2(532, 53), Vector2(50, 53),
]

var _health := Vector2.ONE
var _trail := Vector2.ONE
var _hold := Vector2.ZERO
var _wins := Vector2i.ZERO
var _required_wins := 2
var _bars: Array[ShaderMaterial] = []
var _display_font := FontVariation.new()
var _clock_font := FontVariation.new()

@onready var player_name: Label = $Player/Name
@onready var opponent_name: Label = $Opponent/Name
@onready var player_wins: Label = $Player/Wins
@onready var opponent_wins: Label = $Opponent/Wins
@onready var player_guard: Label = $Player/Guard
@onready var opponent_guard: Label = $Opponent/Guard
@onready var clock: Label = $Time


func _ready() -> void:
	_display_font.base_font = ThemeDB.fallback_font
	_display_font.variation_embolden = 0.75
	_display_font.variation_transform = Transform2D(Vector2.RIGHT, Vector2(0.17, 1.0), Vector2.ZERO)
	_clock_font.base_font = ThemeDB.fallback_font
	_clock_font.variation_embolden = 1.45
	_clock_font.variation_transform = Transform2D(Vector2(1.12, 0.0), Vector2(0.19, 1.0), Vector2.ZERO)
	for label: Label in [player_name, opponent_name, $Player/Number, $Opponent/Number]:
		label.add_theme_font_override("font", _display_font)
	clock.add_theme_font_override("font", _clock_font)
	for side in 2:
		var bar: ColorRect = $Player/Health if side == 0 else $Opponent/Health
		var flame := ShaderMaterial.new()
		flame.shader = HEALTH_SHADER
		flame.set_shader_parameter("mirrored", side == 1)
		bar.material = flame
		_bars.append(flame)
	var frame := get_parent() as Control
	frame.resized.connect(_fit)
	_fit()


func setup(left_name: String, right_name: String, required_wins: int) -> void:
	player_name.text = left_name
	opponent_name.text = right_name
	_required_wins = required_wins


func set_health(left: float, right: float) -> void:
	var next := Vector2(clampf(left, 0.0, 1.0), clampf(right, 0.0, 1.0))
	for side in 2:
		if next[side] > _health[side]:
			_trail[side] = next[side]
			_hold[side] = 0.0
		elif next[side] < _health[side]:
			_hold[side] = 0.17
		if next[side] != _health[side]:
			_bars[side].set_shader_parameter("health", next[side])
			_bars[side].set_shader_parameter("trail", _trail[side])
	_health = next


func set_round(left_wins: int, right_wins: int, seconds: int) -> void:
	var next_wins := Vector2i(left_wins, right_wins)
	if _wins != next_wins or player_wins.text.is_empty():
		_wins = next_wins
		player_wins.text = "Победы %d / %d" % [left_wins, _required_wins]
		opponent_wins.text = "Победы %d / %d" % [right_wins, _required_wins]
		queue_redraw()
	var time := "%02d" % seconds
	if clock.text != time:
		clock.text = time
		clock.add_theme_color_override("font_color", GUARD if seconds <= 10 else INK)


func set_guard_pressure(left: bool, right: bool) -> void:
	player_guard.visible = left
	opponent_guard.visible = right


func _process(delta: float) -> void:
	for side in 2:
		if _hold[side] > 0.0:
			_hold[side] -= delta
		elif _trail[side] > _health[side]:
			_trail[side] = move_toward(_trail[side], _health[side], delta * 0.7)
			_bars[side].set_shader_parameter("trail", _trail[side])


func _fit() -> void:
	var room := (get_parent() as Control).size.x
	var zoom := minf(1.16, room / WIDTH)
	scale = Vector2.ONE * zoom
	position.x = (room - WIDTH * zoom) * 0.5


func _draw() -> void:
	for side in 2:
		var mirror := side == 1
		var shell := _points(WING, mirror)
		var recess := _points(WELL, mirror)
		_face(shell, Color("#18273e"), Color("#080f1c"), 77.0)
		_edge(shell, Color("#324862"), 1.4)
		_line([Vector2(12, 16), Vector2(21, 8), Vector2(190, 8), Vector2(210, 25),
			Vector2(411, 25), Vector2(432, 19), Vector2(486, 19), Vector2(501, 29)], mirror, Color("#445d7e"))
		_line([Vector2(270, 21), Vector2(414, 21), Vector2(430, 15), Vector2(488, 15)], mirror, Color("#2c4667"))
		_line([Vector2(433, 21), Vector2(484, 21), Vector2(493, 26)], mirror, OPPONENT_TINT.darkened(0.54))
		_face(recess, Color("#0d1421"), Color("#111c2c"), 53.0)
		_edge(recess, Color("#982f21"), 1.6)
		_line([Vector2(20, 27), Vector2(500, 27), Vector2(533, 53)], mirror, Color("#a3b6ca"))
		_line([Vector2(54, 54), Vector2(534, 54), Vector2(500, 27)], mirror, STEEL, 2.0)
		_line([Vector2(65, 75), Vector2(179, 75), Vector2(194, 67), Vector2(454, 67)], mirror, STEEL)
		_line([Vector2(445, 54), Vector2(468, 54)], mirror, Color("#5398e7"))
		_line([Vector2(451, 54), Vector2(461, 54)], mirror, Color("#b5e5ff"))
		for i in _required_wins:
			var pip := Vector2(488 + i * 27, 64)
			if mirror:
				pip.x = WIDTH - pip.x
			var tint := OPPONENT_TINT if mirror else PLAYER_TINT
			var won := i < _wins[side]
			draw_circle(pip, 9.2, tint if won else Color("#091321"), true, -1.0, true)
			draw_arc(pip, 9.2, 0.0, TAU, 30, tint.lightened(0.42) if won else SILVER, 1.45, true)
			if won:
				draw_arc(pip, 6.4, PI, TAU, 18, INK, 1.0, true)

	var rear := PackedVector2Array([Vector2(511, 26), Vector2(689, 26), Vector2(699, 32),
		Vector2(654, 59), Vector2(546, 59), Vector2(501, 32)])
	_face(rear, Color("#324a6b"), Color("#101a2d"), 59.0)
	_edge(rear, STEEL, 2.0)
	_line([Vector2(507, 32), Vector2(524, 32), Vector2(545, 51)], false, Color("#6a839c"))
	_line([Vector2(507, 32), Vector2(524, 32), Vector2(545, 51)], true, Color("#6a839c"))
	var clock_shell := PackedVector2Array(CLOCK)
	_face(clock_shell, Color("#4b6383"), Color("#182b4b"), 84.0)
	_edge(clock_shell, Color("#0c172d"), 4.0)
	_edge(clock_shell, Color("#6684a9"), 1.4)
	var plate := PackedVector2Array([Vector2(546, 9), Vector2(654, 9), Vector2(662, 17),
		Vector2(662, 42), Vector2(638, 64), Vector2(617, 64), Vector2(600, 78), Vector2(583, 64),
		Vector2(562, 64), Vector2(538, 42), Vector2(538, 17)])
	_face(plate, Color("#081220"), Color("#213754"), 80.0)
	_edge(plate, Color("#7d93ae"), 1.1)
	draw_polyline(PackedVector2Array([Vector2(541, 19), Vector2(548, 12), Vector2(579, 12)]), SILVER, 1.0, true)
	draw_polyline(PackedVector2Array([Vector2(586, 67), Vector2(600, 78), Vector2(614, 67)]), Color("#3473a6"), 5.0, true)
	draw_polyline(PackedVector2Array([Vector2(591, 71), Vector2(600, 78), Vector2(609, 71)]), PLAYER_TINT, 1.6, true)


func _points(points: Array[Vector2], mirror: bool) -> PackedVector2Array:
	if not mirror:
		return PackedVector2Array(points)
	var result := PackedVector2Array()
	for point in points:
		result.append(Vector2(WIDTH - point.x, point.y))
	return result


func _face(points: PackedVector2Array, upper: Color, lower: Color, height: float) -> void:
	var colors := PackedColorArray()
	for point in points:
		colors.append(upper.lerp(lower, point.y / height))
	draw_polygon(points, colors)


func _edge(points: PackedVector2Array, color: Color, weight: float) -> void:
	var loop := points.duplicate()
	loop.append(loop[0])
	draw_polyline(loop, color, weight, true)


func _line(points: Array[Vector2], mirror: bool, color: Color, weight := 1.0) -> void:
	draw_polyline(_points(points, mirror), color, weight, true)
