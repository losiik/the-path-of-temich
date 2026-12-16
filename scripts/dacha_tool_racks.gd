extends RefCounted

const Batch := preload("res://scripts/dacha_mesh_batch.gd")

var _metal := _finish("797e7a", 0.54)
var _edge := _finish("b4b8aa", 0.65)
var _dark := _finish("252e2c", 0.30)
var _handle := _finish("a06a33")
var _red := _finish("9e3e28")
var _ochre := _finish("c08e3c")
var _wood := _finish("745033")
var _hook := _finish("413d34", 0.42)


static func _finish(color: String, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.metallic = metallic
	material.roughness = 0.76
	return material


func build(parent: Node3D) -> void:
	var back := _rack(parent, "WorkbenchTools", Vector3(5.11, 0.0, -7.86), 0.0, 1.77)
	_saw(back, Vector3(-0.49, 1.65, 0.06))
	_hammer(back, Vector3(0.35, 1.48, 0.064))
	for i in 3:
		_wrench(back, Vector3(-0.65 + float(i) * 0.19, 1.19 + i * 0.04, 0.064), 0.26 + 0.05 * i)
	_shelf(back, Vector3(0, 0.92, 0.125), 1.69)
	back.box(Vector3(0.51, 1.015, 0.15), Vector3(0.45, 0.15, 0.18), _dark)
	back.box(Vector3(0.51, 1.087, 0.15), Vector3(0.47, 0.031, 0.2), _red)
	back.rod(Vector3(0.43, 1.128, 0.15), Vector3(0.59, 1.128, 0.15), 0.015, _metal)
	_mount(back, parent.get_child(-1))

	var left := _rack(parent, "GardenToolRack", Vector3(4.147, 0.0, -6.13), PI / 2.0, 2.87)
	_spade(left, Vector3(-0.93, 1.03, 0.095))
	_rake(left, Vector3(-0.4, 1.08, 0.09))
	_hammer(left, Vector3(0.18, 1.43, 0.072), true)
	_saw(left, Vector3(0.58, 1.58, 0.072), true)
	_shelf(left, Vector3(0.79, 0.8, 0.10), 0.99)
	_spools(left, Vector3(0.62, 0.87, 0.12))
	_mount(left, parent.get_child(-1))

	var right := _rack(parent, "HandToolRack", Vector3(6.078, 0.0, -6.01), -PI / 2.0, 2.88)
	for i in 4:
		_screwdriver(right, Vector3(-1.12 + i * 0.145, 1.39, 0.065), i)
	_pliers(right, Vector3(-0.39, 1.44, 0.07))
	_hammer(right, Vector3(-0.02, 1.42, 0.075), true)
	_spade(right, Vector3(1.07, 0.96, 0.095))
	_shelf(right, Vector3(0.39, 1.13, 0.1), 0.76)
	_spools(right, Vector3(0.31, 1.2, 0.13))
	right.box(Vector3(0.42, 0.51, 0.108), Vector3(0.42, 0.37, 0.21), _wood)
	right.box(Vector3(0.42, 0.704, 0.113), Vector3(0.46, 0.036, 0.23), _dark)
	_mount(right, parent.get_child(-1))

	var front := _rack(parent, "DoorToolStrip", Vector3(5.84, 0.0, -4.215), PI, 0.43)
	_wrench(front, Vector3(-0.095, 1.42, 0.064), 0.32)
	_screwdriver(front, Vector3(0.10, 1.38, 0.064), 1)
	_mount(front, parent.get_child(-1))


func _rack(parent: Node3D, title: String, at: Vector3, yaw: float, width: float) -> Batch:
	var board := Node3D.new()
	board.name = title
	board.position = at
	board.rotation.y = yaw
	parent.add_child(board)
	var batch := Batch.new()
	for y in [1.315, 1.57]:
		batch.box(Vector3(0, y, 0.015), Vector3(width, 0.105, 0.045), _wood)
		for x in [-width * 0.46, width * 0.46]:
			batch.rod(Vector3(x, y, 0.036), Vector3(x, y, 0.045), 0.012, _hook)
	return batch


func _mount(batch: Batch, parent: Node3D) -> void:
	batch.mount(parent, "Tools").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _hanger(batch: Batch, at: Vector3) -> void:
	batch.rod(Vector3(at.x, at.y, 0.028), at + Vector3(0, 0, 0.028), 0.0125, _hook)
	batch.rod(at + Vector3(0, 0, 0.028), at + Vector3(0, 0.044, 0.041), 0.0125, _hook)


func _shelf(batch: Batch, at: Vector3, width: float) -> void:
	batch.box(at, Vector3(width, 0.043, at.z * 2.0), _wood)
	for x in [-width * 0.36, width * 0.36]:
		batch.rod(at + Vector3(x, -0.024, at.z * 0.7), Vector3(at.x + x, at.y - 0.16, 0.024), 0.016, _dark)


func _saw(batch: Batch, at: Vector3, short := false) -> void:
	var length := 0.42 if short else 0.61
	var points := PackedVector2Array([Vector2(-0.02, 0.07), Vector2(length, -0.004), Vector2(length, -0.071)])
	for i in 19:
		var x := length * (1.0 - float(i) / 18.0)
		points.append(Vector2(x - 0.009, -0.075 - (1.0 - x / length) * 0.035 - (0.008 if i % 2 == 0 else 0.0)))
	batch.profile(points, at, 0.015, _edge, -0.13)
	for y in [-0.079, 0.062]:
		batch.rod(at + Vector3(-0.12, y * 0.7, 0), at + Vector3(-0.03, y, 0), 0.027, _handle)
	batch.rod(at + Vector3(-0.122, -0.062, 0), at + Vector3(-0.122, 0.051, 0), 0.028, _handle)
	_hanger(batch, at + Vector3(0.16, 0.04, 0))


func _hammer(batch: Batch, at: Vector3, mallet := false) -> void:
	batch.rod(at + Vector3(-0.043, -0.39, 0), at + Vector3(0, 0.015, 0), 0.024, _handle)
	batch.rod(at + Vector3(-0.044, -0.39, 0), at + Vector3(-0.033, -0.27, 0), 0.028, _dark)
	batch.box(at, Vector3(0.23 if mallet else 0.18, 0.095 if mallet else 0.059, 0.069), _dark if mallet else _metal)
	if not mallet:
		batch.rod(at + Vector3(-0.115, 0, 0), at + Vector3(-0.063, 0, 0), 0.046, _edge)
	_hanger(batch, at + Vector3(0.044, -0.021, 0))


func _wrench(batch: Batch, at: Vector3, length: float) -> void:
	batch.box(at - Vector3(0.02, length * 0.47, 0), Vector3(0.035, length * 0.94, 0.019), _edge, Vector3(0, 0, -0.046))
	batch.profile(PackedVector2Array([Vector2(-0.051, 0.038), Vector2(-0.024, 0.045),
		Vector2(-0.02, 0.01), Vector2(0.02, 0.01), Vector2(0.024, 0.045), Vector2(0.052, 0.038),
		Vector2(0.052, -0.016), Vector2(0.028, -0.052), Vector2(-0.033, -0.052), Vector2(-0.053, -0.014)]),
		at, 0.021, _metal)
	_hanger(batch, at)


func _screwdriver(batch: Batch, at: Vector3, index: int) -> void:
	batch.rod(at - Vector3(0, 0.076, 0), at + Vector3(0, 0.043, 0), 0.025, _red if index % 2 == 0 else _ochre)
	batch.rod(at - Vector3(0, 0.22 + index * 0.02, 0), at - Vector3(0, 0.073, 0), 0.009, _edge)
	_hanger(batch, at - Vector3(0, 0.071, 0))


func _pliers(batch: Batch, at: Vector3) -> void:
	for side in [-1, 1]:
		var s := float(side)
		batch.rod(at + Vector3(s * 0.065, -0.205, 0), at + Vector3(s * 0.012, -0.035, 0), 0.023, _red)
		batch.rod(at + Vector3(s * 0.012, -0.045, 0), at + Vector3(s * 0.043, 0.082, 0), 0.024, _metal)
	batch.rod(at - Vector3(0, 0, 0.02), at + Vector3(0, 0, 0.022), 0.028, _edge)
	_hanger(batch, at + Vector3(0, 0.087, 0))


func _spade(batch: Batch, at: Vector3) -> void:
	batch.rod(at - Vector3(0.022, 0.45, 0), at + Vector3(0.03, 0.61, 0), 0.029, _handle)
	batch.rod(at + Vector3(-0.067, 0.65, 0), at + Vector3(0.12, 0.65, 0), 0.027, _red)
	batch.profile(PackedVector2Array([Vector2(-0.151, 0.15), Vector2(0.151, 0.15), Vector2(0.132, -0.105),
		Vector2(0.056, -0.177), Vector2(-0.05, -0.177), Vector2(-0.132, -0.105)]),
		at - Vector3(0.023, 0.61, 0), 0.049, _metal)
	_hanger(batch, at + Vector3(0.029, 0.57, 0))


func _rake(batch: Batch, at: Vector3) -> void:
	batch.rod(at - Vector3(0.007, 0.79, 0), at + Vector3(0.035, 0.61, 0), 0.028, _handle)
	var crown := at + Vector3(0.036, 0.65, 0)
	batch.box(crown, Vector3(0.356, 0.044, 0.029), _metal)
	for i in 10:
		batch.rod(crown + Vector3(-0.166 + i * 0.037, 0, 0), crown + Vector3(-0.166 + i * 0.037, -0.1, 0.035), 0.008, _edge)
	_hanger(batch, crown)


func _spools(batch: Batch, at: Vector3) -> void:
	for i in 2:
		var p := at + Vector3(i * 0.19, 0, 0)
		batch.rod(p, p + Vector3(0, 0.11, 0), 0.07, _wood)
		for j in 5:
			var y := 0.012 + j * 0.016
			batch.rod(p + Vector3(0, y, 0), p + Vector3(0, y + 0.015, 0), 0.075, _metal if i == 0 else _ochre)
