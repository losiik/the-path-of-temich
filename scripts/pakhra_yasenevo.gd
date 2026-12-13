extends RefCounted

const FACADE := preload("res://assets/pakhra_drive/yasenevo_facade.png")
const SIGN := preload("res://assets/pakhra_drive/yasenevo_crossing.svg")
const Body := preload("res://scripts/pakhra_body.gd")
const FRONTS := preload("res://assets/pakhra_drive/yasenevo_fronts.png")
const TREES := preload("res://assets/pakhra_drive/yasenevo_trees.png")
const TREE_REGIONS := [Rect2(0, 0, 295, 1014), Rect2(296, 0, 771, 1014), Rect2(1068, 0, 468, 1014)]
const FLOOR_HEIGHT := 2.74
const PANEL_WIDTH := 3.35
const SHOP_FACE := -19.5
const PARKING_CENTER := -13.1
const ENTRY_DISTANCE := 254.0
const DOORS := [26, 62, 97, 131, 170, 197, 226, ENTRY_DISTANCE]

var _road: Node3D
var _scenery: Node3D
var _rng: RandomNumberGenerator
var _concrete: StandardMaterial3D
var _green: StandardMaterial3D
var _glass: StandardMaterial3D
var _metal: StandardMaterial3D
var _cream: StandardMaterial3D
var _models: Array[Mesh] = []
var _paint_marks: Array[Transform3D] = []


func build(road: Node3D, scenery: Node3D, rng: RandomNumberGenerator, avenue: bool, crossings: Array) -> void:
	_road = road
	_scenery = scenery
	_rng = rng
	_concrete = _road._material(Color("#aaa99e"))
	_green = _road._material(Color("#35834d"))
	_glass = _road._material(Color("#405464"))
	_metal = _road._material(Color("#737b7c"))
	_cream = _road._material(Color("#d2d1c9"))
	var asphalt: ShaderMaterial = _road._ground_material(Color("#777a7b"), Color("#4c5051"), 1.0)
	asphalt.set_shader_parameter("pavement_detail", 0.87)
	var paving: ShaderMaterial = _road._ground_material(Color("#a4a19a"), Color("#7d7972"), 1.35)
	paving.set_shader_parameter("pavement_detail", 0.45)
	for kind in [Body.Kind.SEDAN, Body.Kind.ESTATE, Body.Kind.SUV, Body.Kind.HATCH]:
		_models.append(Body.new().build(kind))
	if avenue:
		_road._strip("Вильнюсская", 6.4, 0.0, asphalt, -3.2)
		_road._strip("За поворотом", 6.4, 0.0, asphalt, -3.2, 294, 337)
		_road._strip("Бордюр", 0.10, 0.085, _concrete, 3.3)
		_road._strip("Тротуар", 1.24, 0.07, paving, 6.5)
		_road._strip("Аллея", 1.35, 0.056, paving, 16.4)
		for span: Vector2i in [Vector2i(-18, 10), Vector2i(55, 196), Vector2i(243, 294)]:
			_road._strip("Бордюр", 0.1, 0.085, _concrete, -9.7, span.x, span.y)
			_road._strip("Тротуар", 1.25, 0.07, paving, -12.0, span.x, span.y)
		for span: Vector2i in [Vector2i(10, 55), Vector2i(196, 243)]:
			_road._strip("Парковка ТЦ", 3.15, 0.0, asphalt, -12.75, span.x, span.y)
			_road._strip("Площадка перед входом", 4.6, 0.065, paving, -20.5, span.x, span.y)
		_build_avenue(crossings)
	else:
		_road._strip("Двор", 8.05, 0.0, asphalt, -1.35)
		_road._strip("Проезд налево", 7.6, 0.0, asphalt, -17.0, 259, 274)
		_road._strip("Карман во дворе", 3.3, 0.0, asphalt, 10.0, 262, 274)
		for curb: float in [-9.4, 6.7]:
			var end := 259 if curb < 0 else 262
			_road._strip("Бордюр", 0.11, 0.102, _concrete, curb, int(_road.START), end)
			_road._strip("Тротуар", 0.97, 0.09, paving, curb + signf(curb), int(_road.START), end)
		_build_court(crossings)
	_foliage(avenue)
	_street_lamps(avenue)
	_batch_paint()


func _build_avenue(crossings: Array) -> void:
	for offset: float in [-3.34, -3.06]:
		_road._strip("Двойная сплошная", 0.065, 0.012, _cream, offset)
	for i in range(-2, 51):
		for offset: float in [-6.4, 0.0]:
			_mark(float(i) * 5.8, offset, 0.115, 2.15)
	for crossing: Vector4 in crossings:
		for i in 20:
			_mark(crossing.x, -9.27 + float(i) * 0.635, 0.38, 2.65)
		_crosswalk_sign(crossing.x - 1.6, 3.89)
		_crosswalk_sign(crossing.x + 1.6, -10.52)
		if crossing.x in [26.0, 99.0, 184.0, 211.0]:
			_signal(crossing.x - 1.6)
	# Terraced blocks behind the shops. Leave the right-hand park open.
	_panel_block(32, -38, 7, 16)
	_panel_block(118, -31, 5, 9)
	_panel_block(218, -38, 8, 16)
	_panel_block(79, 45, 4, 12)
	_panel_block(147, 38, 2, 20)
	_panel_block(230, 34, 7, 12)
	_panel_block(298, -23, 2, 12)
	_panel_block(311, 17, 2, 16)
	_skyline(337)
	_shop(32.0, false)
	_shop(219.0, true)
	_bus_shelter(110.0)
	_street_details()
	for start: float in [14.0, 199.0]:
		for i in 13:
			var d := start + 3.12 * i
			_mark(d - 1.56, PARKING_CENTER, 5.1, 0.08)
			if i in [3, 4, 8] or _near_crossing(d, crossings, 2.9):
				continue
			_parked(d, PARKING_CENTER, PI * (0.5 if i % 4 else -0.5), i + int(start))


func _street_details() -> void:
	var blue: Material = _road._material(Color("#175293"))
	var p := _at(27.5, 6.15)
	_road._box(p + Vector3.UP * 1.33, Vector3(0.06, 2.66, 0.06), _metal)
	_road._box(p + Vector3.UP * 2.52, Vector3(2.94, 0.52, 0.075), blue)
	_label(p + Vector3(0, 2.52, 0.05), "Вильнюсская ул.", 0, 0.009)
	var walkway: Material = _road._ground_material(Color("#aaa7a0"), Color("#807d77"), 1.8)
	for d: int in [26, 99, 156, 211]:
		_road._strip("Дорожка", 7.1, 0.058, walkway, 10.5, d - 1, d + 1)
	var flowers: Material = _road._ground_material(Color("#db355a"), Color("#681628"), 19)
	for d: int in [13, 37, 204, 226]:
		_road._strip("Цветник", 0.59, 0.14, flowers, 4.12, d - 4, d + 4)
		_road._strip("Самшит", 0.65, 0.08, _green, 4.12, d - 4, d + 4)


func _skyline(distance: float) -> void:
	# Close the view beyond the finish even when the camera is at the top of the hill.
	for i in 5:
		var p := _at(distance + 12 + i % 3 * 7, -48 + 23 * i)
		var height := FLOOR_HEIGHT * float([12, 16, 9, 12, 16][i])
		_facade(p + Vector3.UP * height * 0.5, Vector2(26.8, height), 0.0)
	for i in 19:
		var x := -34.0 + 3.8 * i
		_tree(distance + _rng.randf_range(-4, 6), x, i % 3, _rng.randf_range(10, 18))
		_road._plant(_road.HEDGE, _at(distance - 4.0, x), 3.6)


func _build_court(crossings: Array) -> void:
	# Connected wings of the P-3 block. The last doorway opens on the right.
	_panel_block(34, 13.0, 6, 16)
	_panel_block(114, 13.5, 6, 16)
	_panel_block(207, 10.1, 8, 16)
	_panel_block(60, -26, 5, 12)
	_panel_block(166, -29, 6, 16)
	_panel_block(275, -25, 2, 16)
	for index in DOORS.size():
		var d: float = DOORS[index]
		var wing := 34.0 if d < 74 else 114.0 if d < 154 else 207.0
		var face := 13.0 if wing == 34 else 13.5 if wing == 114 else 10.1
		_entrance(d, _road.center(wing) + face - _road.center(d), DOORS.size() - index)
	for i in 81:
		var d := 4.0 + i * 3.12
		_mark(d - 1.56, -6.68, 5.0, 0.075)
		if (i % 9 in [2, 3, 7] and d < 225) or _near_crossing(d, crossings, 2.75):
			continue
		_parked(d, -6.72, PI * (0.5 if i % 5 != 3 else -0.5), i * 3 + floori(i / 7.0) * 2)
	for i in 35:
		var d := 5.0 + i * 6.6
		if i % 6 == 2 or _near_crossing(d, crossings, 3.5) or _near_door(d, 7.1):
			continue
		_parked(d, 5.41, PI if i % 4 else 0.0, i + 2)
		_mark(d + 3.1, 5.31, 2.36, 0.08)
	_parked(237, 5.45, PI, 2)
	_parked(244, 5.45, PI, 1)
	for i in [0, 1, 2, 3, 6, 7]:
		_parked(270, -13.0 + i * 3.1, 0.0, i)
	_skyline(281)
	var yellow: Material = _road._material(Color("#f4bc32"))
	for i in 4:
		var bollard := MeshInstance3D.new()
		var dome := SphereMesh.new()
		dome.is_hemisphere = true
		dome.radius = 0.32
		dome.height = 0.25
		dome.material = yellow
		bollard.mesh = dome
		bollard.position = _at(263.0 - i * 1.25, 2.4 + i * 1.3)
		_scenery.add_child(bollard)


func _near_crossing(d: float, crossings: Array, margin: float) -> bool:
	for crossing: Vector4 in crossings:
		if absf(crossing.x - d) < margin:
			return true
	return false


func _panel_block(distance: float, face: float, bays: int, floors: int) -> void:
	var length := float(bays) * PANEL_WIDTH * 4.0
	var height := float(floors) * FLOOR_HEIGHT
	var depth := PANEL_WIDTH * 4.0
	var side := signf(face)
	var street_face := _at(distance, face)
	# Extend the plinth below grade on the sloping parts of the avenue.
	var base := street_face + Vector3(side * depth * 0.5, 0, 0)
	_road._box(base + Vector3(0, height * 0.5, 0), Vector3(depth, height, length), _cream)
	_road._box(base + Vector3(0, -1.42, 0), Vector3(depth + 0.15, 4.55, length + 0.15), _green)
	_road._box(base + Vector3(0, height + 0.15, 0), Vector3(depth + 0.21, 0.30, length + 0.24), _concrete)
	var wall_y := height * 0.5 + 0.25
	_facade(street_face + Vector3(-side * 0.026, wall_y, 0), Vector2(length, height - 0.5), side * -PI * 0.5)
	_facade(base + Vector3(0, wall_y, length * 0.5 + 0.026), Vector2(depth, height - 0.5), 0.0)
	_facade(base + Vector3(0, wall_y, -length * 0.5 - 0.026), Vector2(depth, height - 0.5), PI)
	for i in bays:
		var offset := length * 0.5 - (float(i) * 4.0 + 1.5) * PANEL_WIDTH
		var balcony := street_face + Vector3(-side * 0.56, wall_y, offset * side)
		_road._box(balcony + Vector3(side * 0.22, 0, 0), Vector3(0.74, height - 0.5, PANEL_WIDTH * 0.97), _green)
		_facade(
			balcony + Vector3(-side * 0.16, 0, 0),
			Vector2(PANEL_WIDTH * 0.97, height - 0.5),
			side * -PI * 0.5,
			true
		)


func _facade(position: Vector3, size: Vector2, yaw: float, balcony: bool = false) -> void:
	var mesh := QuadMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_texture = FACADE
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.roughness = 0.88
	material.uv1_scale = Vector3(
		0.242 if balcony else size.x / (PANEL_WIDTH * 4.0), (size.y + 0.5) / (FLOOR_HEIGHT * 4.0), 1.0
	)
	if balcony:
		material.uv1_offset.x = 0.257
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	surface.material_override = material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.position = position
	surface.rotation.y = yaw
	_scenery.add_child(surface)


func _front(
	pos: Vector3, width: float, height: float, yaw: float, top: int, bottom: int, left: int = 0, right: int = 1254
) -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(width, height)
	var material := StandardMaterial3D.new()
	material.albedo_texture = FRONTS
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = Vector3(right - left, bottom - top, 1) / float(FRONTS.get_width())
	material.uv1_offset = Vector3(left, top, 0) / float(FRONTS.get_width())
	mesh.material = material
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	surface.position = pos + Vector3.UP * (height * 0.5)
	surface.rotation.y = yaw
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scenery.add_child(surface)


func _entrance(distance: float, offset: float, number: int) -> void:
	var front := _at(distance, offset)
	var door := front + Vector3(-1.38, 0.12, 0)
	_road._box(front + Vector3(-1.57, 0.059, 0), Vector3(3.2, 0.12, 9.0), _concrete)
	_road._box(front + Vector3(-0.65, 1.57, 0), Vector3(1.42, 3.14, 8.6), _metal)
	_road._box(front + Vector3(-1.40, 3.23, 0), Vector3(2.94, 0.64, 8.9), _green)
	_front(front + Vector3(-2.89, 2.91, 0), 8.9, 0.64, -PI * 0.5, 867, 935)
	_front(door, 8.61, 2.8, -PI * 0.5, 942, 1252)
	_bench(door + Vector3(-0.55, 0, 2.52), -PI * 0.5)
	_road._box(front + Vector3(-3.17, 0.07, 0), Vector3(0.06, 0.12, 8.8), _road._material(Color("#d1ad52")))
	var plaque := door + Vector3(-0.042, 2.12, 1.42)
	_road._box(plaque, Vector3(0.065, 0.34, 1.23), _road._material(Color("#17467a")))
	_label(plaque + Vector3.LEFT * 0.04, "ПОДЪЕЗД %d" % number, -PI * 0.5, 0.0045)
	if distance == ENTRY_DISTANCE:
		var address := front + Vector3(-0.71, 2.20, 4.36)
		_road._box(address, Vector3(1.38, 0.42, 0.09), _road._material(Color("#1b4680")))
		_label(address + Vector3.BACK * 0.06, "ВИЛЬНЮССКАЯ\n7 к. 2", 0.0, 0.0040)


func _shop(distance: float, second: bool) -> void:
	# Flat sites on either side of the hill, outside the full envelope of the curved parking bays.
	var p := Vector3(SHOP_FACE, _road.elevation(distance), -distance)
	var height := 5.32 if second else 6.55
	var top := 427 if second else 3
	var bottom := 855 if second else 418
	_road._box(p + Vector3(-7.0, height * 0.5, 0), Vector3(14, height, 42), _cream)
	_road._box(p + Vector3(-6.87, height, 0), Vector3(14.55, 0.18, 42.6), _metal)
	_front(p + Vector3(-7.0, 0.06, 21.03), 14.0, height, 0.0, top, bottom)
	_front(p + Vector3(0.03, 0.06, 2.0), 27.0, height, PI * 0.5, top, bottom)
	for z: float in [18.25, -16.25]:
		var width := 5.50 if z > 0 else 9.50
		_front(p + Vector3(0.03, 0.06, z), width, height * 0.63, PI * 0.5, 632 if second else 137, bottom, 33, 368)
	_road._box(p + Vector3(0.5, 0.19, 0), Vector3(1.12, 0.28, 42.0), _concrete)
	_road._box(p + Vector3(1.24, 0.12, 1), Vector3(0.5, 0.14, 7.6), _concrete)
	if second:
		var canopy: MeshInstance3D = _road._box(p + Vector3(0.60, 4.64, 0), Vector3(0.17, 1.71, 42.3), _cream)
		canopy.rotation.z = 0.62
	else:
		for z: float in [-8.0, 12.0]:
			_road._box(p + Vector3(0.52, 0.72, z), Vector3(1.3, 1.36, 0.15), _metal)


func _bus_shelter(distance: float) -> void:
	var p := _at(distance, 5.25)
	_road._box(p + Vector3(0, 2.27, 0), Vector3(1.48, 0.12, 4.20), _metal)
	_road._box(p + Vector3(0.65, 1.30, 0), Vector3(0.055, 1.82, 4.00), _glass)
	for side: float in [-1, 1]:
		_road._box(p + Vector3(-0.62, 1.10, side * 2.0), Vector3(0.065, 2.2, 0.065), _metal)
	_bench(p + Vector3(0.30, 0.07, 0), -PI * 0.5)


func _crosswalk_sign(distance: float, lateral: float) -> void:
	var p := _at(distance, lateral)
	_road._box(p + Vector3.UP * 1.38, Vector3(0.055, 2.76, 0.055), _metal)
	var sign := Sprite3D.new()
	sign.texture = SIGN
	sign.pixel_size = 0.72 / float(SIGN.get_width())
	sign.position = p + Vector3(0, 2.51, 0.14)
	sign.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_scenery.add_child(sign)


func _signal(distance: float) -> void:
	var p := _at(distance, 4.48)
	_road._box(p + Vector3.UP * 2.95, Vector3(0.13, 5.9, 0.13), _metal)
	_road._beam(p + Vector3.UP * 5.2, p + Vector3(-1.28, 6.4, 0), 0.095, _metal)
	_road._beam(p + Vector3(-1.28, 6.4, 0), p + Vector3(-5.4, 6.4, 0), 0.095, _metal)
	var sign := Sprite3D.new()
	sign.texture = SIGN
	sign.pixel_size = 1.05 / SIGN.get_width()
	sign.position = p + Vector3(-5.1, 6.38, 0.11)
	_scenery.add_child(sign)
	for dx: float in [0, -14.42]:
		var signal_pos := p + Vector3(dx, 3.54, 0.18)
		if dx != 0:
			_road._box(p + Vector3(dx, 1.52, 0), Vector3(0.10, 3.08, 0.10), _metal)
		_road._box(signal_pos, Vector3(0.50, 1.34, 0.32), _road._material(Color("#242728")))
		for i in 3:
			var lens := MeshInstance3D.new()
			var globe := SphereMesh.new()
			globe.radius = 0.178
			globe.height = 0.356
			globe.radial_segments = 12
			globe.rings = 6
			var mat: StandardMaterial3D = _road._material(Color(["#471e27", "#524328", "#29fc94"][i]))
			if i == 2:
				mat.emission_enabled = true
				mat.emission = Color("#26ff98")
			globe.material = mat
			lens.mesh = globe
			lens.position = signal_pos + Vector3(0, 0.43 - i * 0.43, 0.165)
			lens.scale.z = 0.35
			_scenery.add_child(lens)


func _street_lamps(avenue: bool) -> void:
	var post_height := 8.6 if avenue else 5.8
	var glass: StandardMaterial3D = _road._material(Color("#43494e"))
	var cable: StandardMaterial3D = _road._material(Color("#2e3439"))
	for side: float in [-1, 1]:
		var previous := Vector3.ZERO
		for i in 11:
			var d := 6.0 + float(i) * 26.0
			var lateral := 4.85 if side > 0 else -9.93
			if not avenue:
				if side > 0:
					continue
				lateral = -11.3
			var p := _at(d, lateral)
			_road._box(p + Vector3.UP * 0.36, Vector3(0.26, 0.72, 0.26), _concrete)
			_road._box(p + Vector3.UP * (post_height * 0.5), Vector3(0.125, post_height, 0.125), _metal)
			var top := p + Vector3.UP * (post_height - 0.045)
			var elbow := top + Vector3(-side * 0.41, 0.63, 0)
			var arm := top + Vector3(-side * 1.94, 0.8, 0)
			_road._beam(top, elbow, 0.085, _metal)
			_road._beam(elbow, arm, 0.085, _metal)
			_road._box(arm, Vector3(0.77, 0.12, 0.27), glass)
			if i > 0 and avenue:
				var middle := previous.lerp(top, 0.5) - Vector3.UP * 0.52
				_road._beam(previous, middle, 0.023, cable)
				_road._beam(middle, top, 0.023, cable)
			if side > 0 and i % 2 == 0:
				_road._beam(top - Vector3.UP, top + Vector3(-14.85, -1.18, 0), 0.027, cable)
			previous = top


func _tree(d: float, offset: float, kind: int, height: float) -> void:
	var tree := Sprite3D.new()
	tree.texture = TREES
	tree.region_enabled = true
	tree.region_rect = TREE_REGIONS[kind]
	tree.pixel_size = height / tree.region_rect.size.y
	tree.position = _at(d, offset) + Vector3.UP * (height * 0.5 - 0.10)
	tree.flip_h = _rng.randf() > 0.5
	tree.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	tree.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	tree.alpha_scissor_threshold = 0.44
	tree.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tree.modulate = Color(0.80, 0.88, 0.79) * _rng.randf_range(0.76, 1.0)
	tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_scenery.add_child(tree)


func _foliage(avenue: bool) -> void:
	for section in range(-1, 53):
		var d := float(section) * 5.65
		for side: float in [-1, 1]:
			var along := d + _rng.randf_range(-1.2, 1.2)
			if avenue and side < 0 and (along < 57 or along > 193 and along < 246):
				continue
			var row := 9.5 if avenue else 8.86
			if side < 0:
				row = -14.9 if avenue else -12.7
			if avenue or side < 0:
				if not avenue and along > 256:
					continue
				_tree(
					along + 2.6,
					row + side * _rng.randf_range(8.5, 12.0),
					_rng.randi_range(0, 2),
					_rng.randf_range(11, 19)
				)
				if not avenue or side > 0:
					_road._plant(_road.HEDGE, _at(along, row + side * 4), _rng.randf_range(1.8, 3.5))
			elif _near_door(along):
				continue
			elif along > 260:
				continue
			else:
				# Keep the tree trunks in the strip between the footpath and the wall.
				row = minf(row, _road.center(207.0) + 9.0 - _road.center(along)) if along > 154 else row
			if section % 4 == 1 or (not avenue and section % 5 == 3):
				_road._plant(_road.TREE, _at(along, row), _rng.randf_range(10, 14))
			else:
				var kind := (0 if avenue else 1) if section % 5 else 2
				_tree(along, row, kind, _rng.randf_range(10, 16) if avenue else _rng.randf_range(9, 13))
			if section % 3:
				_road._plant(_road.HEDGE, _at(along + 0.6, row - side * 0.18), _rng.randf_range(0.68, 1.32))


func _near_door(distance: float, margin: float = 5.2) -> bool:
	for door: float in DOORS:
		if absf(distance - door) < margin:
			return true
	return false


func _parked(distance: float, lateral: float, yaw: float, index: int) -> void:
	var car := MeshInstance3D.new()
	car.name = "ParkedCar"
	car.mesh = _models[index % _models.size()]
	car.position = _at(distance, lateral) + Vector3.UP * 0.008
	var road_angle := -atan2(_road.center(distance + 1) - _road.center(distance - 1), 2)
	car.rotation.y = yaw + road_angle + _rng.randf_range(-0.035, 0.035)
	_scenery.add_child(car)
	var shade := MeshInstance3D.new()
	shade.mesh = _road._shadow.mesh
	shade.material_override = _road._shadow.material_override
	shade.position.y = 0.014
	shade.scale = Vector3(1.23, 1.0, 2.1)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(shade)


func _bench(position: Vector3, yaw: float) -> void:
	var wood: Material = _road._material(Color("#735341"))
	var orientation := Basis(Vector3.UP, yaw)
	for i in 3:
		var p := Vector3(0, 0.43, -0.22 + float(i) * 0.17)
		var slat: MeshInstance3D = _road._box(position + orientation * p, Vector3(1.66, 0.067, 0.128), wood)
		slat.rotation.y = yaw
		p = Vector3(0, 0.65 + float(i) * 0.104, -0.29)
		slat = _road._box(position + orientation * p, Vector3(1.66, 0.085, 0.058), wood)
		slat.rotation.y = yaw
	for x: float in [-0.65, 0.65]:
		var support: MeshInstance3D = _road._box(
			position + orientation * Vector3(x, 0.22, 0), Vector3(0.055, 0.44, 0.48), _metal
		)
		support.rotation.y = yaw


func _label(position: Vector3, value: String, yaw: float, pixel_size: float) -> void:
	var sign := Label3D.new()
	sign.text = value
	sign.pixel_size = pixel_size
	sign.font_size = 35
	sign.outline_size = 0
	sign.modulate = Color("#eee9db")
	sign.position = position
	sign.rotation.y = yaw
	_scenery.add_child(sign)


func _at(distance: float, lateral: float) -> Vector3:
	return Vector3(_road.center(distance) + lateral, _road.elevation(distance), -distance)


func _mark(distance: float, lateral: float, width: float, length: float) -> void:
	var yaw := -atan2(_road.center(distance + 0.9) - _road.center(distance - 0.9), 1.8)
	var basis := (
		Basis(Vector3.RIGHT, _road.grade(distance))
		* Basis(Vector3.UP, yaw).scaled_local(Vector3(width, 0.006, length))
	)
	_paint_marks.append(Transform3D(basis, _at(distance, lateral) + Vector3.UP * 0.018))


func _batch_paint() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = _cream
	var markings := MultiMesh.new()
	markings.transform_format = MultiMesh.TRANSFORM_3D
	markings.mesh = mesh
	markings.instance_count = _paint_marks.size()
	for i in _paint_marks.size():
		markings.set_instance_transform(i, _paint_marks[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = markings
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scenery.add_child(instance)
