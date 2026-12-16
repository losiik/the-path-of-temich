extends StaticBody3D

const Batch := preload("res://scripts/dacha_mesh_batch.gd")
const Catacombs := preload("res://scripts/dacha_catacombs.gd")
const Layout := preload("res://scripts/dacha_workshop_layout.gd")
const Props := preload("res://scripts/dacha_maze_props.gd")
const TILE := 2.7
const HEIGHT := 2.37
const ORIGIN := Vector2(-0.225, 5.84)
const ROWS := [
	"##E##", "R.C.D", "R#C#D", "R.C.D", "W#C#W", "R.C.D", "R###D",
	"R...D", "W#C#W", "R.C.D", "R#C#D", "R...K", "##X##",
]
const DIRECTIONS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const STATION := Vector2i(4, 11)
const CHECKPOINT := Vector3(5.175, Layout.LOWER_FLOOR + 0.03, -5.15)
const BELL_CELL := Vector2i(2, 9)
const ALTAR_CELL := Vector2i(2, 12)
const GENERATOR_ROOMS := [Vector2i(-1, 1), Vector2i(5, 5), Vector2i(-1, 9)]
const WATER_SHADER := preload("res://scenes/dacha_maze_water.gdshader")
const WOOD_TEXTURE := preload("res://assets/dacha/yard_wood_table_001_diff_2k.jpg")
const WOOD_NORMAL := preload("res://assets/dacha/yard_wood_table_001_nor_gl_2k.jpg")
const PATROL := [STATION, Vector2i(4, 7), Vector2i(4, 2), Vector2i(0, 2),
	Vector2i(0, 6), Vector2i(0, 10), BELL_CELL]

var graph := AStar2D.new()
var _tile_nodes: Dictionary[Vector2i, int] = {}
var _rock := Catacombs._stone("646354")
var _rim := Catacombs._stone("85806c")
var _floor := Catacombs._stone("656250")
var _root := Catacombs._color("62442e")
var _wood := Catacombs._color("5b3e2d")
var _iron := Catacombs._stone("60534b")
var _water := ShaderMaterial.new()
var _water_shapes: Array[PackedVector2Array] = []
var _ripple_age := 2.0
var _bell_head: Node3D
var _lanterns: Array[OmniLight3D] = []
var _rng := RandomNumberGenerator.new()
var glimpse: MeshInstance3D


func _ready() -> void:
	collision_mask = 0
	_rng.seed = 5276
	_water.shader = WATER_SHADER
	_wood.albedo_texture = WOOD_TEXTURE
	_wood.normal_texture = WOOD_NORMAL
	_wood.albedo_color = Color("ac8e68")
	_wood.uv1_triplanar = true
	_wood.uv1_scale = Vector3(0.94, 1.0, 0.96)
	_root.albedo_texture = WOOD_TEXTURE
	_root.uv1_triplanar = true
	_root.uv1_scale = Vector3(1.8, 0.83, 1.8)
	_iron.metallic = 0.49
	_iron.roughness = 0.73
	for y in ROWS.size():
		for x in ROWS[y].length():
			var cell := Vector2i(x, y)
			if _type(cell) != "#":
				_add_cell(cell)
	for cell: Vector2i in GENERATOR_ROOMS:
		_add_cell(cell)
	_build_graph()
	Props.new().build(self, _wood, _iron, center(ALTAR_CELL))
	_wayfinding()
	_glimpse_recess()
	set_process(false)


func apply_quality(quality: int) -> void:
	for material in [_rock, _rim, _floor, _wood, _iron]:
		material.normal_enabled = quality >= 3
	for i in _lanterns.size():
		_lanterns[i].shadow_enabled = quality >= 4 and i % 4 == 0


func center(cell: Vector2i) -> Vector3:
	var p := ORIGIN + Vector2(cell) * TILE
	return Vector3(p.x, Layout.LOWER_FLOOR + 0.015, p.y)


func bell_handle() -> Vector3:
	return center(BELL_CELL) + Vector3(0.84, 0.92, 0.22)


func bell_stand() -> Vector3:
	return center(BELL_CELL) + Vector3(0.16, 0, 0.18)


func ring_bell() -> void:
	var swing := create_tween().set_trans(Tween.TRANS_SINE)
	for angle in [0.34, -0.24, 0.15, -0.08, 0.0]:
		swing.tween_property(_bell_head, "rotation:z", angle, 0.13)


func is_water(at: Vector3) -> bool:
	if at.z < ORIGIN.y or at.z > center(ALTAR_CELL).z:
		return false
	for shape in _water_shapes:
		if Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), shape):
			return true
	return false


func splash(at: Vector3) -> void:
	_ripple_age = 0.0
	_water.set_shader_parameter("ripple_at", Vector2(at.x, at.z))
	set_process(true)


func _process(delta: float) -> void:
	_ripple_age = minf(_ripple_age + delta, 1.0)
	_water.set_shader_parameter("ripple_age", _ripple_age)
	if _ripple_age >= 1.0:
		set_process(false)


func nearest_route_point(point: Vector3) -> int:
	return graph.get_closest_point(Vector2(point.x, point.z))


func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return path_between(nearest_route_point(from), nearest_route_point(to), from)


func nearest_accessible_route_point(at: Vector3) -> int:
	var position_xz := Vector2(at.x, at.z)
	var best := nearest_route_point(at)
	var best_distance := INF
	var world := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1)
	var floor_y := Layout.LOWER_FLOOR + 0.015
	for id in graph.get_point_ids():
		var point := graph.get_point_position(id)
		var distance := position_xz.distance_squared_to(point)
		if distance >= best_distance:
			continue
		ray.from = Vector3(at.x, floor_y + 0.60, at.z)
		ray.to = Vector3(point.x, floor_y + 0.60, point.y)
		if not world.intersect_ray(ray).is_empty():
			continue
		ray.from.y = floor_y + 1.08
		ray.to.y = floor_y + 1.08
		if world.intersect_ray(ray).is_empty():
			best = id
			best_distance = distance
	return best


func path_between(start: int, end: int, from: Vector3) -> PackedVector3Array:
	var result := PackedVector3Array()
	var y := Layout.LOWER_FLOOR + 0.015
	for point in graph.get_point_path(start, end):
		var step := Vector3(point.x, y, point.y)
		if result.is_empty() and from.distance_squared_to(step) < 0.04:
			continue
		result.append(step)
	return result


func _type(cell: Vector2i) -> String:
	if cell in GENERATOR_ROOMS:
		return "G"
	if cell.y < 0 or cell.y >= ROWS.size() or cell.x < 0 or cell.x >= ROWS[0].length():
		return "#"
	return ROWS[cell.y][cell.x]


func _build_graph() -> void:
	for cell in _tile_nodes:
		for direction: Vector2i in DIRECTIONS:
			var adjacent := cell + direction
			if _tile_nodes.has(adjacent):
				graph.connect_points(_tile_nodes[cell], _tile_nodes[adjacent])
	# The original shrine, crypt and side entrance share the hunt's routes.
	var old := [
		Vector2(5.175, 4.1), Vector2(5.175, 2.30), Vector2(5.175, 0.10),
		Vector2(5.175, -1.58), Vector2(5.175, -3.52),
		Vector2(6.76, -1.58), Vector2(7.46, -1.58), Vector2(8.58, -1.23),
		Vector2(5.175, -5.34), Vector2(10.73, -1.23), Vector2(11.57, -1.23),
	]
	var entrance_id := _tile_nodes.size()
	for i in old.size():
		graph.add_point(entrance_id + i, old[i])
	graph.connect_points(_tile_nodes[Vector2i(2, 0)], entrance_id)
	for i in range(4):
		graph.connect_points(entrance_id + i, entrance_id + i + 1)
	graph.connect_points(entrance_id + 3, entrance_id + 5)
	graph.connect_points(entrance_id + 5, entrance_id + 6)
	graph.connect_points(entrance_id + 6, entrance_id + 7)
	graph.connect_points(entrance_id + 4, entrance_id + 8)
	graph.connect_points(entrance_id + 7, entrance_id + 9)
	graph.connect_points(entrance_id + 9, entrance_id + 10)


func _add_cell(cell: Vector2i) -> void:
	var p := center(cell)
	var id := _tile_nodes.size()
	_tile_nodes[cell] = id
	graph.add_point(id, Vector2(p.x, p.z))
	var marker := _type(cell)
	var batch := Batch.new()
	_block(batch, p - Vector3.UP * 0.140, Vector3(TILE + 0.025, 0.25, TILE + 0.025), _floor)
	_block(batch, p + Vector3.UP * HEIGHT, Vector3(TILE + 0.025, 0.27, TILE + 0.025), _rock)
	for direction: Vector2i in DIRECTIONS:
		if cell == Vector2i(2, 0) and direction == Vector2i.UP:
			continue
		var edge := p + Vector3(direction.x, 0, direction.y) * TILE * 0.5
		var size := Vector3(0.23, HEIGHT, TILE + 0.24) if direction.x else Vector3(TILE + 0.24, HEIGHT, 0.23)
		if _type(cell + direction) == "#":
			_block(batch, edge + Vector3.UP * HEIGHT * 0.48, size, _rock)
			_trim_wall(batch, edge, direction)
	for x in 3:
		for z in 3:
			var spot := p + Vector3((x - 1) * 0.86, 0.004, (z - 1) * 0.86)
			batch.box(spot, Vector3(_rng.randf_range(0.72, 0.87), 0.022, _rng.randf_range(0.72, 0.87)),
				_floor, Vector3(0, _rng.randf_range(-0.07, 0.07), 0))
	if marker == "R":
		_roots(batch, p, cell)
	elif marker in ["C", "W"]:
		_puddles(cell, p)
	elif marker in ["D", "K"]:
		_store(batch, p, cell == STATION)
	if cell == BELL_CELL:
		_bell(batch, p + Vector3(0.89, 1.77, 0.22))
	if (cell.x + cell.y) % 3 == 2 or marker in ["K", "X", "G"]:
		var color := Color("bdc9cb") if marker in ["C", "W"] else Color("daae77") if marker != "R" else Color("c2d298")
		_lantern(batch, p + Vector3(0.0, 1.86, -0.48), color)
	if cell.y in [2, 4, 8, 10] and cell.x in [0, 2, 4]:
		_arch(batch, p + Vector3(0, 0, -TILE * 0.42))
	var model := batch.mount(self, "Vault_%d_%d" % [cell.x, cell.y])
	model.layers = Catacombs.LIGHT_LAYER


func _trim_wall(batch: Batch, at: Vector3, direction: Vector2i) -> void:
	var inner := Vector3(-direction.x, 0, -direction.y)
	var horizontal := Vector3(direction.y, 0, -direction.x)
	for height in [0.24, 1.83, 2.15]:
		var strip := Vector3(0.28, 0.112, TILE - 0.01) if direction.x else Vector3(TILE - 0.01, 0.112, 0.28)
		batch.box(at + inner * 0.09 + Vector3.UP * height, strip, _rim)
	for segment: int in [-1, 1]:
		for i in 4:
			var offset := at + horizontal * segment * 1.145 + inner * 0.13 + Vector3.UP * (0.25 + i * 0.49)
			batch.box(offset, Vector3(0.26, 0.47, 0.26), _rim, Vector3(0, 0.08 * segment, 0))


func _arch(batch: Batch, at: Vector3) -> void:
	for side in [-1, 1]:
		_block(batch, at + Vector3(side * 1.15, 0.81, 0), Vector3(0.22, 1.62, 0.225), _rim)
	for i in 9:
		var a := PI * (i + 0.040) / 9.0
		var b := PI * (i + 0.96) / 9.0
		var inner := Vector2(1.05, 0.58)
		var outer := Vector2(1.24, 0.79)
		batch.profile(PackedVector2Array([
			inner * Vector2(cos(a), sin(a)), inner * Vector2(cos(b), sin(b)),
			outer * Vector2(cos(b), sin(b)), outer * Vector2(cos(a), sin(a)),
		]), at + Vector3.UP * 1.60, 0.22, _rim if i % 2 else _rock)


func _wayfinding() -> void:
	var junction := center(Vector2i(2, 0))
	_sign("КЛАДОВАЯ →", junction + Vector3(1.115, 1.39, 0.37), -PI / 2.0)
	_sign("← КОРНИ", junction + Vector3(-1.115, 1.39, 0.37), PI / 2.0)
	_sign("ВОДЯНОЙ ХОД", center(Vector2i(2, 2)) + Vector3(0.96, 1.34, -0.03), -PI / 2.0)


func _sign(title: String, at: Vector3, yaw: float) -> void:
	var label := Label3D.new()
	label.text = title
	label.position = at
	label.rotation.y = yaw
	label.font_size = 30
	label.pixel_size = 0.00155
	label.outline_size = 3
	label.modulate = Color("ad9a77")
	label.layers = Catacombs.LIGHT_LAYER
	add_child(label)


func _glimpse_recess() -> void:
	var at := center(Vector2i(0, 2)) + Vector3(1.16, 1.42, 0.47)
	var black := Catacombs._color("15140f")
	var trim := Batch.new()
	trim.box(at, Vector3(0.045, 0.47, 0.54), black)
	for z in [-0.23, 0.23]:
		trim.box(at + Vector3(-0.027, 0, z), Vector3(0.075, 0.52, 0.088), _rim)
	for y in [-0.23, 0.23]:
		trim.box(at + Vector3(-0.027, y, 0), Vector3(0.075, 0.087, 0.48), _rim)
	trim.mount(self, "DarkNiche").layers = Catacombs.LIGHT_LAYER
	var shadow := Batch.new()
	var pale := Catacombs._color("958877")
	var eye := Catacombs._color("c0b27b")
	eye.emission_enabled = true
	eye.emission = Color("a39363")
	shadow.oval(Vector3.ZERO, Vector3(0.13, 0.35, 0.27), pale)
	for z in [-0.071, 0.071]:
		shadow.oval(Vector3(-0.062, 0.031, z), Vector3(0.018, 0.027, 0.054), black)
		shadow.oval(Vector3(-0.075, 0.034, z), Vector3(0.009, 0.012, 0.022), eye)
	shadow.oval(Vector3(-0.061, -0.084, 0), Vector3(0.018, 0.076, 0.056), black)
	glimpse = shadow.mount(self, "FaceInNiche")
	glimpse.position = at - Vector3.RIGHT * 0.055
	glimpse.layers = Catacombs.LIGHT_LAYER
	glimpse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glimpse.hide()


func _roots(batch: Batch, p: Vector3, cell: Vector2i) -> void:
	for side in [-1, 1]:
		if _type(cell + Vector2i(side, 0)) != "#":
			continue
		var direction := -1.0 if (cell.y + side) % 4 == 0 else 1.0
		var drift := 0.08 * sin(cell.y * 1.72 + side)
		var root := PackedVector3Array([
			p + Vector3(side * 1.24, 2.30, direction * -0.97),
			p + Vector3(side * 1.18, 1.96, direction * (-0.84 + drift)),
			p + Vector3(side * 1.16, 1.62, direction * (-0.55 + drift)),
			p + Vector3(side * 1.20, 1.22, direction * -0.40),
			p + Vector3(side * 1.18, 0.77, direction * -0.03),
			p + Vector3(side * 1.23, 0.40, direction * 0.47),
		])
		batch.tapered_root(root, 0.047, _root)
		for branch in [2, 4]:
			var at := root[branch]
			var split := -direction if branch == 2 else direction
			batch.tapered_root(PackedVector3Array([
				at, at + Vector3(side * 0.022, -0.21, split * 0.22),
				at + Vector3(side * 0.047, -0.42, split * 0.33),
			]), 0.019, _root)


func _puddles(cell: Vector2i, p: Vector3) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_water)
	var y := p.y + 0.021
	for i in 2:
		var phase := _rng.randf_range(0, TAU)
		var mid := Vector2(p.x + _rng.randf_range(-0.23, 0.27), p.z + (-0.52 if i == 0 else 0.63))
		var outline := PackedVector2Array()
		for j in 28:
			var angle := TAU * j / 28.0
			var radius := 1.0 + 0.13 * sin(angle * 3.0 + phase) + sin(angle * 7.0 - phase) * 0.071
			outline.append(mid + Vector2(cos(angle) * (0.64 if i == 0 else 0.47), sin(angle) * 0.47) * radius)
		_water_shapes.append(outline)
		for j in outline.size():
			var a := outline[j]
			var b := outline[(j + 1) % outline.size()]
			for point in [mid, a, b]:
				surface.set_normal(Vector3.UP)
				surface.set_uv(point - mid)
				surface.set_color(Color(1.0, 1.0, 1.0, 1.0 if point == mid else 0.0))
				surface.add_vertex(Vector3(point.x, y, point.y))
	surface.generate_tangents()
	var mesh := MeshInstance3D.new()
	mesh.name = "Puddles_%d" % cell.y
	mesh.mesh = surface.commit()
	mesh.layers = Catacombs.LIGHT_LAYER
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _store(batch: Batch, p: Vector3, key_room: bool) -> void:
	for i in 2:
		var at := p + Vector3(0.98, 0.20 + 0.39 * i, 0.89)
		for board in range(4):
			batch.box(at + Vector3(0, -0.145 + board * 0.097, 0), Vector3(0.59, 0.093, 0.46), _wood)
		for x in [-0.26, 0.26]:
			for z in [-0.21, 0.21]:
				batch.box(at + Vector3(x, 0, z), Vector3(0.055, 0.40, 0.056), _iron)
				batch.rod(at + Vector3(x, 0.17, z), at + Vector3(x, 0.205, z), 0.017, _iron)
		_shape(at, Vector3(0.61, 0.39, 0.48))
	if not key_room:
		return
	var top := p + Vector3(1.0, 0.755, -0.23)
	_block(batch, top, Vector3(0.64, 0.105, 0.81), _wood)
	for z in [-0.32, 0.32]:
		for x in [-0.22, 0.22]:
			_block(batch, top + Vector3(x, -0.393, z), Vector3(0.10, 0.76, 0.11), _wood)
	_block(batch, top + Vector3(0.22, 0.14, 0.23), Vector3(0.17, 0.18, 0.20), _iron)


func _bell(batch: Batch, at: Vector3) -> void:
	batch.rod(at + Vector3.UP * 0.63, at, 0.019, _iron)
	_bell_head = Node3D.new()
	_bell_head.name = "CentralBell"
	_bell_head.position = at
	add_child(_bell_head)
	var bronze := Catacombs._stone("b19a65")
	bronze.metallic = 0.58
	var head := Batch.new()
	head.oval(Vector3.DOWN * 0.12, Vector3(0.30, 0.35, 0.30), bronze)
	head.rod(Vector3.DOWN * 0.225, Vector3.DOWN * 0.285, 0.18, bronze)
	head.oval(Vector3.DOWN * 0.308, Vector3(0.058, 0.078, 0.058), _iron)
	head.rod(Vector3.DOWN * 0.29, Vector3.DOWN * 0.87, 0.009, _iron)
	head.rod(Vector3(-0.10, -0.86, 0), Vector3(0.10, -0.86, 0), 0.021, bronze)
	head.mount(_bell_head, "BellAndChain").layers = Catacombs.LIGHT_LAYER


func _lantern(batch: Batch, at: Vector3, color: Color) -> void:
	var glass := Catacombs._color("e9be8c")
	glass.emission_enabled = true
	glass.emission = color
	batch.box(at, Vector3(0.12, 0.23, 0.12), glass)
	for y in [-0.124, 0.124]:
		batch.box(at + Vector3(0, y, 0), Vector3(0.20, 0.045, 0.18), _iron)
	var lamp := OmniLight3D.new()
	lamp.position = at - Vector3.UP * 0.09
	lamp.light_cull_mask = Catacombs.LIGHT_LAYER | 1
	lamp.shadow_caster_mask = Catacombs.LIGHT_LAYER | 1
	lamp.omni_range = 4.15
	lamp.light_color = color
	lamp.light_energy = 0.86
	add_child(lamp)
	_lanterns.append(lamp)


func _block(batch: Batch, at: Vector3, size: Vector3, material: Material) -> void:
	batch.box(at, size, material)
	_shape(at, size)


func _shape(at: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	collider.position = at
	add_child(collider)
