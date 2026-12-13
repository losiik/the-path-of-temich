extends Node2D

const SLIPPERS := [
	preload("res://assets/roach_game/temych_slipper.png"),
	preload("res://assets/roach_game/lexa_slipper.png"),
]
const CENTERS := [Vector2(1032, 628), Vector2(626, 591)]
const ANGLES := [-1.40, 1.54]
const PLAYER_COLORS := [Color("4d76b0"), Color("a56539")]
const OUTLINES := [
	[Vector2(43, 252), Vector2(54, 213), Vector2(88, 182), Vector2(131, 157),
	Vector2(202, 134), Vector2(283, 125), Vector2(371, 132), Vector2(447, 148),
	Vector2(519, 180), Vector2(562, 201), Vector2(637, 157), Vector2(732, 121),
	Vector2(824, 104), Vector2(901, 101), Vector2(948, 115), Vector2(993, 147),
	Vector2(1051, 202), Vector2(1119, 273), Vector2(1201, 367), Vector2(1268, 460),
	Vector2(1300, 527), Vector2(1310, 586), Vector2(1306, 630), Vector2(1358, 691),
	Vector2(1390, 749), Vector2(1401, 802), Vector2(1392, 855), Vector2(1373, 909),
	Vector2(1343, 950), Vector2(1309, 979), Vector2(1256, 997), Vector2(1203, 999),
	Vector2(1139, 984), Vector2(1072, 955), Vector2(1002, 911), Vector2(921, 856),
	Vector2(823, 802), Vector2(712, 748), Vector2(588, 688), Vector2(472, 631),
	Vector2(364, 575), Vector2(271, 516), Vector2(191, 451), Vector2(127, 391),
	Vector2(79, 335), Vector2(51, 291)],
	[Vector2(225, 753), Vector2(238, 685), Vector2(272, 616), Vector2(322, 556),
	Vector2(384, 497), Vector2(453, 435), Vector2(518, 377), Vector2(567, 316),
	Vector2(602, 241), Vector2(640, 182), Vector2(675, 152), Vector2(716, 138),
	Vector2(754, 142), Vector2(795, 156), Vector2(858, 187), Vector2(905, 213),
	Vector2(952, 166), Vector2(1023, 119), Vector2(1097, 91), Vector2(1184, 79),
	Vector2(1241, 79), Vector2(1300, 93), Vector2(1340, 113), Vector2(1371, 146),
	Vector2(1392, 203), Vector2(1393, 255), Vector2(1384, 312), Vector2(1360, 377),
	Vector2(1325, 446), Vector2(1270, 518), Vector2(1214, 567), Vector2(1178, 612),
	Vector2(1137, 707), Vector2(1085, 772), Vector2(1006, 836), Vector2(923, 886),
	Vector2(819, 930), Vector2(702, 964), Vector2(575, 987), Vector2(456, 991),
	Vector2(370, 971), Vector2(304, 944), Vector2(266, 905), Vector2(241, 859),
	Vector2(226, 805)],
]

var players: Array = []
var stains: Array = []
var _shapes: Array[PackedVector2Array] = []
var _uvs: Array[PackedVector2Array] = []


func _ready() -> void:
	for i in SLIPPERS.size():
		var shape := PackedVector2Array()
		var uv := PackedVector2Array()
		var image_size: Vector2 = SLIPPERS[i].get_size()
		for vertex: Vector2 in OUTLINES[i]:
			shape.append((vertex - CENTERS[i]) * (147.0 / image_size.x))
			uv.append(vertex / image_size)
		_shapes.append(shape)
		_uvs.append(uv)


func _draw() -> void:
	for stain: Dictionary in stains:
		_draw_stain(stain)
	for i in players.size():
		_draw_slipper(i)


func _draw_stain(stain: Dictionary) -> void:
	var fade := clampf(stain.time / 0.45, 0.0, 1.0)
	var is_poop: bool = stain.get("is_poop", false)
	var stain_color := Color(0.42, 0.24, 0.10, 0.88 * fade) if is_poop else Color(0.35, 0.54, 0.075, 0.85 * fade)
	var highlight := Color(0.58, 0.38, 0.18, 0.62 * fade) if is_poop else Color(0.62, 0.76, 0.13, 0.65 * fade)
	var position: Vector2 = stain.position
	var outline := PackedVector2Array()
	for i in 48:
		var angle := TAU * float(i) / 48.0
		var radius := 20.0 + 5.0 * sin(angle * 5.0 + stain.angle) + 4.0 * cos(angle * 9.0)
		outline.append(position + Vector2.from_angle(angle) * radius)
	draw_colored_polygon(outline, stain_color)
	draw_circle(position + Vector2(-4, -4), 12, highlight, true, -1.0, true)
	for i in 7:
		var direction := Vector2.from_angle(stain.angle + float(i) * 2.399)
		draw_circle(position + direction * (29.0 + float(i % 3) * 5.0), 2.4 + float(i % 4), stain_color, true, -1.0, true)


func _draw_slipper(index: int) -> void:
	var player = players[index]
	var angle: float = ANGLES[index] + 0.10 * player.direction.x
	var pressed := clampf(player.flash / 0.14 - 0.25, 0.0, 1.0)
	var position: Vector2 = player.position
	if player.flash > 0.0:
		var tint: Color = PLAYER_COLORS[index]
		tint.a = 0.66 * player.flash / 0.18
		draw_arc(position, lerpf(58.0, 34.0, player.flash / 0.18), 0.0, TAU, 40, tint, 2.5, true)
	draw_set_transform(position + Vector2(6, 9), angle)
	draw_colored_polygon(_shapes[index], Color(0.19, 0.11, 0.07, 0.27))
	var squash := Vector2(1.0 + 0.08 * pressed, 1.0 - 0.10 * pressed)
	var lift: float = 4.0 * (1.0 - pressed) + 60.0 * player.windup
	draw_set_transform(position - Vector2(0, lift), angle, squash)
	draw_polygon(_shapes[index], PackedColorArray([Color.WHITE]), _uvs[index], SLIPPERS[index])
	draw_set_transform(Vector2.ZERO)
