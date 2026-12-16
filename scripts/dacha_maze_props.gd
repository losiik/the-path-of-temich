extends RefCounted

const Batch := preload("res://scripts/dacha_mesh_batch.gd")
const Catacombs := preload("res://scripts/dacha_catacombs.gd")

var _wood: Material
var _iron: Material
var _steel := Catacombs._color("a5aba3")


func build(maze: StaticBody3D, timber: Material, metal: Material, altar_niche: Vector3) -> void:
	_wood = timber
	_iron = metal
	_steel.metallic = 0.62
	_steel.roughness = 0.43
	var frame := Batch.new()
	_blade_frame(frame)
	_mount(maze, frame, "OldGuillotine", Vector2i(0, 3), -1.0, 0.41, Vector3(1.08, 2.18, 0.64))
	var chair := Batch.new()
	_restraint_chair(chair)
	_mount(maze, chair, "RestraintChair", Vector2i(0, 8), -1.0, 0.37, Vector3(0.84, 1.59, 0.58))
	var rack := Batch.new()
	_stretching_rack(rack)
	_mount(maze, rack, "StretchingRack", Vector2i(4, 6), 1.0, -0.19, Vector3(2.15, 1.14, 0.72))
	var stocks := Batch.new()
	_stocks(stocks)
	_mount(maze, stocks, "StocksAndShackles", Vector2i(4, 1), 1.0, -0.39, Vector3(1.03, 1.46, 0.34))
	_sacrifice_altar(maze, altar_niche + Vector3(0, 0, 0.76))


func _blade_frame(batch: Batch) -> void:
	for side in [-1, 1]:
		batch.box(Vector3(side * 0.43, 1.06, 0), Vector3(0.134, 2.12, 0.16), _wood)
		batch.box(Vector3(side * 0.43, 0.08, 0.035), Vector3(0.20, 0.16, 0.54), _wood)
		batch.box(Vector3(side * 0.35, 1.38, 0.0), Vector3(0.035, 1.14, 0.076), _iron)
		for height in [0.73, 1.98]:
			batch.box(Vector3(side * 0.43, height, 0.091), Vector3(0.145, 0.062, 0.041), _iron)
	batch.box(Vector3(0, 2.10, 0), Vector3(1.08, 0.15, 0.21), _wood)
	_yoke(batch, Vector3(0, 0.80, 0.014), [0.0], [0.148], 0.41, 0.20)
	batch.profile(PackedVector2Array([Vector2(-0.345, 0.20), Vector2(0.345, 0.20),
		Vector2(0.345, -0.04), Vector2(-0.345, -0.27)]), Vector3(0, 1.64, 0.027), 0.052, _steel)
	batch.rod(Vector3(-0.33, 1.38, 0.056), Vector3(0.33, 1.60, 0.056), 0.009, _steel)
	batch.rod(Vector3(0, 1.82, 0.02), Vector3(0, 2.03, 0.02), 0.019, _iron)


func _restraint_chair(batch: Batch) -> void:
	for x in [-0.29, 0.29]:
		for z in [-0.17, 0.18]:
			batch.box(Vector3(x, 0.26, z), Vector3(0.095, 0.52, 0.095), _wood)
		batch.box(Vector3(x, 0.96, -0.18), Vector3(0.1, 0.96, 0.11), _wood)
		batch.box(Vector3(x, 0.76, 0.035), Vector3(0.13, 0.08, 0.43), _wood)
		batch.box(Vector3(x, 0.62, 0.20), Vector3(0.079, 0.27, 0.08), _wood)
		_shackle(batch, Vector3(x, 0.76, 0.25), 0.094)
		_shackle(batch, Vector3(x, 0.34, 0.25), 0.080)
	for i in 4:
		batch.box(Vector3(0, 0.56, -0.18 + i * 0.112), Vector3(0.65, 0.091, 0.106), _wood)
		batch.box(Vector3(0, 0.78 + i * 0.137, -0.18), Vector3(0.67, 0.125, 0.11), _wood)
	batch.box(Vector3(0, 1.35, -0.18), Vector3(0.57, 0.18, 0.13), _wood)
	batch.box(Vector3(0, 1.04, -0.10), Vector3(0.69, 0.105, 0.047), _iron)
	batch.box(Vector3(0, 1.40, -0.10), Vector3(0.60, 0.092, 0.047), _iron)
	_shackle(batch, Vector3(0, 1.42, -0.055), 0.115)


func _stretching_rack(batch: Batch) -> void:
	for z in [-0.24, 0.24]:
		batch.box(Vector3(0, 0.60, z), Vector3(2.12, 0.15, 0.11), _wood)
		for x in [-0.87, 0.87]:
			batch.box(Vector3(x, 0.30, z), Vector3(0.115, 0.60, 0.11), _wood)
	for i in 10:
		batch.box(Vector3(-0.63 + i * 0.14, 0.65, 0), Vector3(0.126, 0.075, 0.45), _wood)
	for x in [-0.87, 0.87]:
		batch.rod(Vector3(x, 0.76, -0.29), Vector3(x, 0.76, 0.31), 0.118, _iron)
		for z in [-0.12, 0.12]:
			batch.rod(Vector3(x, 0.81, z), Vector3(x * 0.64, 0.73, z), 0.020, _iron)
			_shackle(batch, Vector3(x * 0.62, 0.77, z), 0.079)
	var hub := Vector3(0.87, 0.76, 0.34)
	_shackle(batch, hub, 0.31)
	for i in 6:
		var angle := TAU * i / 6.0
		batch.rod(hub, hub + Vector3(cos(angle), sin(angle), 0) * 0.304, 0.022, _iron)
	batch.oval(hub, Vector3(0.15, 0.15, 0.10), _steel)


func _stocks(batch: Batch) -> void:
	for x in [-0.42, 0.42]:
		batch.box(Vector3(x, 0.64, 0), Vector3(0.12, 1.28, 0.15), _wood)
	_yoke(batch, Vector3(0, 1.03, 0), [-0.30, 0.0, 0.30], [0.074, 0.118, 0.074], 0.50, 0.19)
	for i in 4:
		_shackle(batch, Vector3(0.36, 0.77 - i * 0.097, 0.13), 0.060)


func _yoke(batch: Batch, at: Vector3, holes: Array, radii: Array, half: float, height: float) -> void:
	for side in [-1, 1]:
		var board := PackedVector2Array([Vector2(-half, side * height), Vector2(half, side * height),
			Vector2(half, side * 0.013)])
		for index in range(holes.size() - 1, -1, -1):
			for i in 9:
				var angle := PI * i / 8.0
				board.append(Vector2(holes[index] + cos(angle) * radii[index],
					side * (0.013 + sin(angle) * radii[index])))
		board.append(Vector2(-half, side * 0.013))
		batch.profile(board, at, 0.18, _wood)


func _sacrifice_altar(maze: StaticBody3D, at: Vector3) -> void:
	var batch := Batch.new()
	var stone := Catacombs._stone("6f6659")
	var trim := Catacombs._stone("988978")
	var cloth := Catacombs._color("652b2a")
	var wax := Catacombs._color("dad0ad")
	var flame := Catacombs._color("ffac56")
	flame.emission_enabled = true
	flame.emission = Color("ffc47a")
	batch.box(Vector3(0, 0.075, 0), Vector3(1.57, 0.15, 0.76), trim)
	for side in [-1, 1]:
		batch.box(Vector3(side * 0.47, 0.43, 0), Vector3(0.40, 0.62, 0.59), stone)
		for i in 3:
			batch.box(Vector3(side * 0.47, 0.20 + i * 0.20, -0.305), Vector3(0.31, 0.045, 0.037), trim)
	batch.box(Vector3(0, 0.80, 0), Vector3(1.71, 0.17, 0.86), trim)
	batch.box(Vector3(0, 0.893, 0), Vector3(0.51, 0.02, 0.86), cloth)
	batch.profile(PackedVector2Array([Vector2(-0.255, 0), Vector2(0.255, 0),
		Vector2(0.255, -0.34), Vector2(0.0, -0.44), Vector2(-0.255, -0.34)]),
		Vector3(0, 0.889, -0.438), 0.021, cloth)
	for side in [-1, 1]:
		_shackle(batch, Vector3(side * 0.62, 0.73, -0.444), 0.078)
		for i in 3:
			var candle := Vector3(side * (0.45 + i * 0.12), 0.889, 0.17 - i * 0.09)
			var height := 0.10 + i * 0.031
			batch.rod(candle, candle + Vector3.UP * height, 0.025, wax)
			batch.oval(candle + Vector3.UP * (height + 0.024), Vector3(0.033, 0.053, 0.031), flame)
	_mount_solid(maze, batch, "SacrificeAltar", at, 0.0, Vector3(1.71, 0.89, 0.86))


func _shackle(batch: Batch, at: Vector3, radius: float) -> void:
	for i in 8:
		var a := i * TAU / 8.0
		var b := (i + 1) * TAU / 8.0
		batch.rod(at + Vector3(cos(a), sin(a), 0) * radius,
			at + Vector3(cos(b), sin(b), 0) * radius, 0.012, _iron)


func _mount(maze: StaticBody3D, batch: Batch, title: String, cell: Vector2i, side: float,
		offset: float, dimensions: Vector3) -> void:
	var at: Vector3 = maze.center(cell) + Vector3(side * (1.18 - dimensions.z * 0.5), 0, offset)
	_mount_solid(maze, batch, title, at, -side * PI / 2.0, dimensions)


func _mount_solid(maze: StaticBody3D, batch: Batch, title: String, at: Vector3, yaw: float,
		dimensions: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_mask = 0
	body.position = at
	body.rotation.y = yaw
	maze.add_child(body)
	var model := batch.mount(body, "Model")
	model.layers = Catacombs.LIGHT_LAYER
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dimensions
	collider.shape = box
	collider.position.y = dimensions.y * 0.5
	body.add_child(collider)
