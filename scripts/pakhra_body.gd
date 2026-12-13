extends RefCounted

enum Kind { SEDAN, ESTATE, SUV, HATCH, VAN, TRUCK, TRACTOR }

# Body sections traced on the side elevations, from sill to roof.
# Each section holds the image row, tail, nose and half width in atlas pixels.
const ATLAS := preload("res://assets/pakhra_drive/yasenevo_cars.png")
const HEAVY := preload("res://assets/pakhra_drive/highway_atlas.png")
const SECTIONS := [
	[
		[217, 43, 752, 142],
		[201, 29, 770, 152],
		[159, 24, 775, 158],
		[124, 32, 755, 155],
		[98, 37, 706, 151],
		[83, 41, 632, 147],
		[72, 53, 581, 140],
		[66, 108, 565, 137],
		[24, 205, 485, 121],
		[12, 250, 449, 109],
		[7, 299, 394, 93]
	],
	[
		[486, 41, 750, 142],
		[466, 19, 767, 155],
		[435, 18, 769, 158],
		[403, 29, 749, 156],
		[374, 29, 693, 150],
		[353, 47, 594, 138],
		[343, 65, 568, 130],
		[294, 124, 467, 114],
		[278, 169, 406, 99],
		[273, 218, 360, 87]
	],
	[
		[759, 49, 745, 143],
		[742, 29, 763, 154],
		[708, 38, 765, 159],
		[673, 44, 751, 156],
		[643, 46, 699, 150],
		[618, 65, 566, 135],
		[608, 76, 547, 130],
		[555, 113, 446, 111],
		[542, 163, 389, 97],
		[539, 223, 347, 84]
	],
	[
		[1011, 91, 724, 136],
		[997, 71, 734, 146],
		[962, 67, 736, 152],
		[930, 82, 718, 150],
		[906, 88, 655, 144],
		[891, 108, 557, 136],
		[880, 120, 534, 129],
		[838, 148, 448, 109],
		[828, 174, 401, 98],
		[823, 226, 344, 84]
	],
	[
		[300, 14, 674, 112],
		[283, 7, 688, 117],
		[245, 9, 684, 119],
		[210, 11, 679, 116],
		[169, 14, 618, 109],
		[92, 19, 548, 100],
		[52, 28, 493, 91],
		[40, 53, 446, 78]
	],
	[
		[712, 33, 648, 108],
		[674, 20, 645, 109],
		[657, 10, 644, 109],
		[608, 10, 640, 106],
		[525, 10, 609, 99],
		[507, 12, 589, 93]
	],
	[[1141, 110, 513, 60], [1080, 99, 521, 64], [994, 91, 533, 64]],
]
# Wheel centres, tyre contact row, radius, front and rear projection centres, real length.
const FIT := [
	[179, 649, 257, 56, 982, 1355, 4.62],
	[184, 649, 529, 56, 978, 1355, 4.51],
	[192, 646, 816, 61, 977, 1356, 4.57],
	[186, 626, 1051, 54, 979, 1356, 4.23],
	[164, 607, 349, 45, 834, 1126, 6.12],
	[189, 550, 772, 48, 821, 1124, 6.85],
	[151, 464, 1251, 123, 733, 1094, 3.55],
]
const PAINT := ["#b6bdc7", "#872733", "#252931", "#2f6192", "#e4e6eb", "#a31f17", "#2262ae"]
var _builder: SurfaceTool
var _kind: int
var _atlas: Texture2D
var _wheel_uv: Vector2
var _wheel_z: float
var _wheel_radius: float
var _origin := Vector3.ZERO
var _material: StandardMaterial3D
var _scale: float
var _middle: float
var _ground: int
var _fit: Array
var _paint: Color


func build(kind: int, rolling: MeshInstance3D = null) -> ArrayMesh:
	_kind = kind
	_atlas = ATLAS if kind < Kind.VAN else HEAVY
	_fit = FIT[kind]
	_paint = Color(PAINT[kind])
	_ground = _fit[2]
	var sections: Array = SECTIONS[kind]
	_middle = (sections[2][1] + sections[2][2]) * 0.5
	_scale = _fit[6] / (sections[2][2] - sections[2][1])
	_material = StandardMaterial3D.new()
	_material.albedo_texture = _atlas
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.43
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_begin()
	_shell(sections)
	if kind == Kind.TRUCK:
		_shell([[660, 7, 490, 120], [430, 8, 490, 117]], Color("#d4d5d9"))
	elif kind == Kind.TRACTOR:
		_shell([[989, 92, 316, 103], [853, 108, 307, 88], [838, 126, 290, 77]], Color("#909397"))
		_shell([[1040, 52, 257, 142], [994, 98, 214, 132]], Color("#20558b"))
	for side: int in [-1, 1]:
		if kind == Kind.TRACTOR:
			_mirror(side, [912, 0, 391, 88])
		elif kind == Kind.TRUCK:
			_mirror(side, [573, 0, 712, 106])
		else:
			_mirror(side, sections[4] if kind == Kind.VAN else sections[5])
	var mesh: ArrayMesh
	if rolling:
		mesh = _finish()
	for side: int in [-1, 1]:
		for z in [_fit[0], _fit[1]]:
			if rolling:
				_begin()
			_wheel(z, side, sections[2][3], rolling)
	return mesh if rolling else _finish()


func _begin() -> void:
	_origin = Vector3.ZERO
	_builder = SurfaceTool.new()
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish() -> ArrayMesh:
	_builder.generate_normals()
	_builder.set_material(_material)
	return _builder.commit()


func _shell(sections: Array, roof := Color.TRANSPARENT) -> void:
	if roof.a > 0:
		_paint = roof
	var last := _ring(sections[0])
	for section in sections.slice(1):
		var ring := _ring(section)
		for j in 8:
			var k := (j + 1) % 8
			var face := 1 if j == 0 else -1 if j == 4 else 0
			_quad(last[j], last[k], ring[k], ring[j], face)
		last = ring
	for j in range(1, 7):
		_triangle(last[0], last[j], last[j + 1], 2)


func _ring(s: Array) -> PackedVector3Array:
	var y: float = s[0]
	var back: float = s[1]
	var front: float = s[2]
	var w: float = s[3]
	var a := w * 0.87
	var bevel := minf(30.0, (front - back) * 0.14)
	return PackedVector3Array(
		[
			Vector3(-a, y, front),
			Vector3(a, y, front),
			Vector3(w, y, front - bevel),
			Vector3(w, y, back + bevel),
			Vector3(a, y, back),
			Vector3(-a, y, back),
			Vector3(-w, y, back + bevel),
			Vector3(-w, y, front - bevel)
		]
	)


func _vertex(p: Vector3, face: int) -> void:
	var uv := Vector2(p.z, p.y)
	var tint := Color.WHITE
	match face:
		1, -1:
			var x: float = _fit[4 if face == 1 else 5]
			uv.x = x + p.x * face * (1.06 if _kind < Kind.VAN else 1.04)
		2, 3:
			uv = Vector2(8, 8)
			tint = _paint if face == 2 else Color("#1a1b1f")
		4:
			uv = _wheel_uv + Vector2(p.z - _wheel_z, p.y - _ground + _wheel_radius) * 0.96
	_builder.set_color(tint)
	_builder.set_uv(uv / Vector2(_atlas.get_size()))
	_builder.add_vertex(Vector3(p.x, _ground - p.y, p.z - _middle) * _scale - _origin)


func _triangle(a: Vector3, b: Vector3, c: Vector3, face: int) -> void:
	_vertex(a, face)
	_vertex(b, face)
	_vertex(c, face)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, face: int) -> void:
	_triangle(a, c, b, face)
	_triangle(a, d, c, face)


func _wheel(z: float, side: int, width: float, rolling: MeshInstance3D) -> void:
	_wheel_z = z
	var radius: float = _fit[3]
	if _kind == Kind.TRACTOR:
		radius = 123 if z == _fit[0] else 79
		width = 149 if z == _fit[0] else 136
	_wheel_uv = Vector2(z, _ground - radius)
	if _kind == Kind.HATCH:
		_wheel_uv = Vector2(179, 201)
	_wheel_radius = radius
	var hub := Vector3((width + 1) * side, _ground - radius, z)
	var axle := Vector3(-side * (68 if _kind == Kind.TRACTOR else 37), 0, 0)
	if rolling:
		_origin = Vector3(hub.x, radius, hub.z - _middle) * _scale
	for i in 24:
		var angle := TAU * i / 24.0
		var next := TAU * (i + 1) / 24.0
		var a := hub + Vector3(0, sin(angle), cos(angle)) * radius
		var b := hub + Vector3(0, sin(next), cos(next)) * radius
		_triangle(hub, a, b, 4)
		_quad(a, b, b + axle, a + axle, 3)
		_triangle(hub + axle, b + axle, a + axle, 3)
		if _kind == Kind.TRACTOR:
			# Raised tread pairs turn with the wheel.
			var radial := Vector3(0, sin(angle), cos(angle))
			var edge := hub + radial * (radius - 2)
			var ridge := edge + radial * 6
			var centre := ridge + axle * 0.5 + Vector3(0, cos(angle), -sin(angle)) * 11
			_quad(edge, ridge, centre, centre - radial * 6, 3)
			_quad(edge + axle, ridge + axle, centre, centre - radial * 6, 3)

	if rolling:
		var wheel := MeshInstance3D.new()
		wheel.mesh = _finish()
		wheel.position = _origin
		rolling.add_child(wheel)


func _mirror(side: int, section: Array) -> void:
	var origin := Vector3(side * (section[3] - 10), section[0], section[2] - 89)
	var tip := origin + Vector3(side * 40, -7, 0)
	var up := Vector3(0, -17, 0)
	var depth := Vector3(0, 0, 17)
	_quad(origin, tip, tip + up, origin + up, 3)
	_quad(origin + depth, tip + depth, tip + up + depth, origin + up + depth, 2)
	_quad(origin + up, tip + up, tip + up + depth, origin + up + depth, 2)
	_quad(tip, tip + up, tip + up + depth, tip + depth, 2)
