extends StaticBody3D

const Batch := preload("res://scripts/dacha_mesh_batch.gd")
const Layout := preload("res://scripts/dacha_workshop_layout.gd")
const GROUND := Layout.LOWER_FLOOR
const LIGHT_LAYER := 1 << 2
const AXIS := 5.175
const STONE := preload("res://assets/dacha/yard_rock_boulder_cracked_diff_1k.jpg")
const STONE_NORMAL := preload("res://assets/dacha/yard_rock_boulder_cracked_nor_gl_1k.jpg")
const LAMP_ENERGY := [0.87, 0.76, 0.46, 0.94, 0.55]

var _rock := _stone("7d7a64")
var _blocks := [_stone("676d5a"), _stone("928d73"), _stone("54564b")]
var _soil := _stone("544838")
var _brick := _stone("855c47")
var _iron := _color("342b23")
var _roots := _color("403222")
var _wax := _color("e1c49b")
var _flame := _color("ffbc58")
var _lamps: Array[OmniLight3D] = []
var _rng := RandomNumberGenerator.new()
var _light_clock := 0.0


func _ready() -> void:
	collision_mask = 0
	_rng.seed = 1874
	_flame.emission_enabled = true
	_flame.emission = Color("ffc062")
	_flame.emission_energy_multiplier = 1.8
	_shaft()
	_passage()
	_crypt()
	_end_vault()
	_side_chamber()
	set_process(false)


func apply_quality(quality: int) -> void:
	# Triplanar color works in both renderers. Only the higher presets sample normal maps.
	var smooth_lighting := quality >= 3
	for material: StandardMaterial3D in [_rock, _soil, _brick] + _blocks:
		material.normal_enabled = smooth_lighting
	for i in _lamps.size():
		_lamps[i].shadow_enabled = smooth_lighting and i in [1, 3]
		_lamps[i].light_energy = LAMP_ENERGY[i]
	set_process(smooth_lighting)


func _process(delta: float) -> void:
	_light_clock += delta
	for i in range(1, _lamps.size()):
		_lamps[i].light_energy = LAMP_ENERGY[i] + 0.07 * sin(_light_clock * (5.5 + i) + i * 1.8)


static func _color(hex: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.roughness = 0.94
	return material


static func _stone(hex: String) -> StandardMaterial3D:
	var material := _color(hex)
	material.albedo_texture = STONE
	material.normal_texture = STONE_NORMAL
	material.normal_scale = 0.72
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.59
	return material


func _shaft() -> void:
	var batch := Batch.new()
	var opening := Layout.HATCH
	var z := opening.get_center().y
	var height := Layout.FLOOR - GROUND
	var mid := GROUND + height * 0.5
	for x in [opening.position.x - 0.1, opening.end.x + 0.1]:
		_solid(batch, Vector3(x, mid, z), Vector3(0.20, height, opening.size.y + 0.19), _brick)
	_solid(batch, Vector3(AXIS, mid, opening.position.y - 0.1), Vector3(opening.size.x + 0.39, height, 0.2), _brick)
	_solid(batch, Vector3(AXIS, -0.43, opening.end.y + 0.10), Vector3(opening.size.x, 0.96, 0.2), _brick)
	_pave(batch, AXIS, opening.size.x, opening.position.y - 0.015, opening.end.y + 0.03)
	# The rung nearest the surface sits below the lid.
	for x in [AXIS - 0.34, AXIS + 0.34]:
		batch.rod(Vector3(x, GROUND + 0.04, -7.065), Vector3(x, Layout.FLOOR - 0.055, -7.065), 0.038, _iron)
		for y in [-0.29, -1.3, -2.37, -3.18]:
			batch.rod(Vector3(x, y, -7.215), Vector3(x, y, -7.056), 0.017, _iron)
	for i in 12:
		var y := GROUND + 0.24 + i * 0.272
		batch.rod(Vector3(AXIS - 0.34, y, -7.038), Vector3(AXIS + 0.34, y, -7.038), 0.021, _iron)
	_lantern(batch, Vector3(AXIS + 0.48, -1.11, -6.68))
	_light(Vector3(AXIS + 0.43, -1.0, -6.66), Color("ffce91"), 4.1)
	_mount(batch, "BrickShaft")


func _passage() -> void:
	var batch := Batch.new()
	_vault(batch, AXIS, 1.17, Layout.HATCH.end.y, -4.1, 1.63, 0.76, _rock)
	_arch(batch, AXIS, -4.18, 0.62, 1.49, 0.73, 0.22)
	_mount(batch, "EntranceVault")


func _crypt() -> void:
	var batch := Batch.new()
	var start := -4.1
	var end := 1.03
	_pave(batch, AXIS, 4.14, start, end)
	_shell_roof(batch, AXIS, 4.14, start, end, 2.06, 0.89, _rock)
	_end_wall(batch, start - 0.11, 4.14, 1.17, 2.97)
	_end_wall(batch, end + 0.10, 4.14, 1.55, 2.97)
	for side in [-1, 1]:
		var wall := Node3D.new()
		wall.position = Vector3(AXIS + side * 2.07, GROUND, -1.53)
		wall.rotation.y = -side * PI / 2.0
		add_child(wall)
		_niche_wall(wall, side == 1)
	_arch(batch, AXIS, end - 0.04, 0.785, 1.52, 0.82, 0.22)
	for side in [-1, 1]:
		var pedestal := Vector3(AXIS + side * 1.18, GROUND, -2.18 if side < 0 else -0.41)
		_sarcophagus(batch, pedestal, float(side) * 0.09)
		_candles(batch, pedestal + Vector3(0.14, 0.59, 0.64))
	_roots_at(batch, Vector3(AXIS - 1.76, -0.79, -0.42), Vector3(-0.19, -1.54, 0.56))
	_roots_at(batch, Vector3(AXIS + 1.70, -0.93, -3.03), Vector3(0.14, -1.92, -0.52))
	_light(Vector3(AXIS - 1.16, -2.45, -1.47), Color("ffc590"), 3.65)
	_light(Vector3(AXIS + 1.14, -2.42, 0.25), Color("b0bba9"), 3.2)
	_mount(batch, "BurialChamber")


func _end_vault() -> void:
	var batch := Batch.new()
	_vault(batch, AXIS, 1.55, 1.03, 2.54, 1.55, 0.86, _rock)
	_vault(batch, AXIS, 2.65, 2.54, 4.51, 1.88, 0.79, _rock)
	_end_wall(batch, 2.64, 2.65, 1.55, 2.72)
	_end_wall(batch, 4.55, 2.72, 1.30, 2.69)
	_arch(batch, AXIS + 0.29, 4.44, 0.63, 1.46, 0.63, 0.17)
	var altar_top := Layout.SHRINE_ALTAR + Vector3(-0.88, 0, -0.22)
	_solid(batch, altar_top - Vector3.UP * 0.37, Vector3(0.65, 0.70, 0.43), _blocks[2])
	batch.box(altar_top - Vector3.UP * 0.035, Vector3(0.78, 0.09, 0.52), _blocks[1])
	var stele := PackedVector2Array([Vector2(-0.47, 0.02), Vector2(0.47, 0.02), Vector2(0.47, 1.49),
		Vector2(0.27, 1.83), Vector2(0, 1.94), Vector2(-0.29, 1.81), Vector2(-0.47, 1.49)])
	batch.profile(stele, Vector3(altar_top.x - 0.05, GROUND + 0.065, 4.32), 0.2, _blocks[1])
	_relief(batch, Vector3(altar_top.x - 0.05, GROUND + 1.23, 4.183))
	_candles(batch, altar_top)
	_light(Vector3(AXIS, GROUND + 1.17, 3.73), Color("e5c4a0"), 3.6)
	_mount(batch, "CarvedShrine")


func _vault(batch: Batch, center: float, width: float, start: float, end: float,
		spring: float, rise: float, material: Material) -> void:
	_pave(batch, center, width, start, end)
	var length := end - start
	for side in [-1, 1]:
		_solid(batch, Vector3(center + side * (width * 0.5 + 0.13), GROUND + spring * 0.5, (start + end) * 0.5),
			Vector3(0.26, spring, length + 0.1), material)
	_shell_roof(batch, center, width, start, end, spring, rise, material)


func _shell_roof(batch: Batch, center: float, width: float, start: float, end: float,
		spring: float, rise: float, material: Material) -> void:
	for i in 11:
		var a := PI * float(i) / 11.0
		var b := PI * float(i + 1) / 11.0
		var p := Vector2(cos(a) * width * 0.5, sin(a) * rise)
		var q := Vector2(cos(b) * width * 0.5, sin(b) * rise)
		var middle := (p + q) * 0.5
		var rotation := Vector3(0, 0, (q - p).angle())
		var position := Vector3(center + middle.x, GROUND + spring + middle.y, (start + end) * 0.5)
		var size := Vector3(p.distance_to(q) + 0.078, 0.29, end - start + 0.04)
		batch.box(position, size, material, rotation)
		_collision(self, position, size, rotation)


func _end_wall(batch: Batch, z: float, width: float, opening: float, height: float) -> void:
	var shoulder := (width - opening) * 0.5
	for side in [-1, 1]:
		_solid(batch, Vector3(AXIS + side * (opening + shoulder) * 0.5, GROUND + height * 0.5, z),
			Vector3(shoulder + 0.03, height, 0.24), _rock)
	_solid(batch, Vector3(AXIS, GROUND + (2.24 + height) * 0.5, z), Vector3(opening + 0.03, height - 2.24, 0.24), _rock)


func _niche_wall(wall: Node3D, has_passage: bool) -> void:
	var batch := Batch.new()
	var centers := [-1.24, 1.15]
	var spans := [Vector2(-2.61, -0.61), Vector2(0.52, 2.61)] if has_passage else [Vector2(-2.61, 2.61)]
	for span: Vector2 in spans:
		var center := (span.x + span.y) * 0.5
		var length := span.y - span.x
		_solid(batch, Vector3(center, 1.1, -0.45), Vector3(length, 2.45, 0.2), _rock, wall)
		_solid(batch, Vector3(center, 0.18, -0.17), Vector3(length, 0.36, 0.36), _rock, wall)
	_solid(batch, Vector3(0, 2.02, -0.17), Vector3(5.2, 0.40, 0.36), _rock, wall)
	for interval in [Vector2(-2.61, -1.87), Vector2(-0.61, 0.52), Vector2(1.78, 2.61)]:
		if has_passage and is_equal_approx(interval.x, -0.61):
			_arch(batch, -0.045, 0.13, 0.565, 1.25, 0.57, 0.24, 0.0)
			continue
		_solid(batch, Vector3((interval.x + interval.y) * 0.5, 1.23, -0.17),
			Vector3(interval.y - interval.x, 1.74, 0.36), _rock, wall)
	for center: float in centers:
		_arch(batch, center, 0.058, 0.60, 1.24, 0.56, 0.17, 0.0, 0.36)
		batch.box(Vector3(center, 0.61, -0.17), Vector3(1.15, 0.07, 0.37), _blocks[2])
		batch.box(Vector3(center, 0.4, 0.04), Vector3(1.35, 0.12, 0.25), _blocks[1])
		_candles(batch, Vector3(center + 0.31, 0.46, 0.08))
		for i in 2:
			var x := center - 0.3 + i * 0.39
			batch.rod(Vector3(x, 0.65, -0.17), Vector3(x, 0.89, -0.17), 0.086 - i * 0.019, _soil)
			batch.rod(Vector3(x, 0.88, -0.17), Vector3(x, 0.93, -0.17), 0.054 - i * 0.011, _blocks[2])
	_mount(batch, "RecessedNiches", wall)


func _side_chamber() -> void:
	var batch := Batch.new()
	const CENTER := 9.62
	_pave(batch, CENTER, 4.78, -2.97, -0.80)
	for z in [-3.08, -0.69]:
		_solid(batch, Vector3(CENTER, GROUND + 1.13, z), Vector3(4.80, 2.28, 0.23), _rock)
	_solid(batch, Vector3(12.11, GROUND + 1.13, -1.88), Vector3(0.23, 2.28, 2.4), _rock)
	_solid(batch, Vector3(CENTER, GROUND + 2.18, -1.88), Vector3(4.80, 0.26, 2.43), _rock)
	# Close the two shoulders around the existing entrance arch.
	for interval in [Vector2(-3.08, -2.14), Vector2(-1.01, -0.69)]:
		_solid(batch, Vector3(7.46, GROUND + 1.13, (interval.x + interval.y) * 0.5),
			Vector3(0.24, 2.28, interval.y - interval.x), _rock)
	for x in [7.85, 9.86, 11.69]:
		batch.box(Vector3(x, GROUND + 2.02, -1.88), Vector3(0.20, 0.19, 2.30), _roots)
		for z in [-2.90, -0.88]:
			batch.box(Vector3(x, GROUND + 0.99, z), Vector3(0.16, 1.99, 0.14), _roots)
	_lantern(batch, Vector3(9.82, GROUND + 1.54, -0.93))
	_light(Vector3(9.82, GROUND + 1.48, -1.14), Color("edc5a5"), 4.1)
	_mount(batch, "HoldingHall")


func _arch(batch: Batch, center: float, z: float, half_width: float, spring: float,
		rise: float, depth: float, floor_height := GROUND, sill := 0.0) -> void:
	for side in [-1, 1]:
		for row in 4:
			var y := lerpf(sill, spring, (row + 0.5) / 4.0)
			batch.box(Vector3(center + side * (half_width + 0.09), floor_height + y, z),
				Vector3(0.185, (spring - sill) / 4.0 - 0.013, depth), _blocks[(row + side + 3) % 3])
	for i in 11:
		var start := (float(i) + 0.045) * PI / 11.0
		var end := (float(i + 1) - 0.045) * PI / 11.0
		var trim := 0.19 if i != 5 else 0.25
		var piece := PackedVector2Array([Vector2(cos(start) * half_width, sin(start) * rise),
			Vector2(cos(end) * half_width, sin(end) * rise),
			Vector2(cos(end) * (half_width + trim), sin(end) * (rise + trim)),
			Vector2(cos(start) * (half_width + trim), sin(start) * (rise + trim))])
		batch.profile(piece, Vector3(center, floor_height + spring, z), depth, _blocks[i % 3])


func _pave(batch: Batch, center: float, width: float, start: float, end: float) -> void:
	_solid(batch, Vector3(center, GROUND - 0.105, (start + end) * 0.5), Vector3(width + 0.08, 0.21, end - start + 0.04), _soil)
	var rows := maxi(1, ceili((end - start) / 0.58))
	var columns := maxi(1, roundi(width / 0.68))
	for row in rows:
		for col in columns:
			var x := center - width * 0.5 + (col + 0.5) * width / columns
			var z := lerpf(start, end, (row + 0.5) / rows)
			var angle := _rng.randf_range(-0.13, 0.13)
			var size := Vector3(width / columns * _rng.randf_range(0.80, 0.97), 0.077, (end - start) / rows * _rng.randf_range(0.81, 0.98))
			batch.box(Vector3(x, GROUND - 0.026, z), size, _blocks[_rng.randi_range(0, 2)], Vector3(0, angle, 0))


func _sarcophagus(batch: Batch, at: Vector3, yaw: float) -> void:
	_solid(batch, at + Vector3(0, 0.21, 0), Vector3(0.61, 0.42, 1.46), _blocks[2], self, Vector3(0, yaw, 0))
	batch.box(at + Vector3(0, 0.46, 0), Vector3(0.71, 0.11, 1.53), _blocks[0], Vector3(0, yaw, 0))
	batch.box(at + Vector3(0, 0.54, 0), Vector3(0.48, 0.075, 1.28), _blocks[1], Vector3(0, yaw, 0))
	for i in 4:
		batch.box(at + Vector3(0, 0.582, -0.35 + i * 0.22), Vector3(0.26, 0.012, 0.024), _blocks[2], Vector3(0, yaw + 0.7, 0))


func _roots_at(batch: Batch, from: Vector3, reach: Vector3) -> void:
	var root := PackedVector3Array([from])
	for i in range(1, 7):
		root.append(from + reach * (i / 6.0) + Vector3(sin(i * 1.7) * 0.024, 0, sin(i * 1.3) * 0.075))
	batch.tapered_root(root, 0.041, _roots)
	for i in [2, 4]:
		var at := root[i]
		batch.tapered_root(PackedVector3Array([
			at, at + Vector3(reach.x * 0.09, -0.21, 0.19),
			at + Vector3(reach.x * 0.15, -0.36, 0.29),
		]), 0.015, _roots)


func _relief(batch: Batch, at: Vector3) -> void:
	for i in 18:
		var a := i * TAU / 18.0
		var b := (i + 1) * TAU / 18.0
		batch.rod(at + Vector3(cos(a), sin(a), 0) * 0.275,
			at + Vector3(cos(b), sin(b), 0) * 0.275, 0.017, _blocks[2])
	for i in 8:
		var angle := i * TAU / 8.0
		var tip := Vector2(0.22 if i % 2 == 0 else 0.13, 0).rotated(angle)
		batch.profile(PackedVector2Array([tip, Vector2(0.038, 0.036).rotated(angle),
			Vector2(0.019, 0).rotated(angle), Vector2(0.038, -0.036).rotated(angle)]), at, 0.028, _blocks[2])


func _candles(batch: Batch, at: Vector3) -> void:
	for i in 3:
		var p := at + Vector3((i - 1) * 0.083, 0, (i % 2) * 0.067)
		var height := [0.126, 0.082, 0.162][i] as float
		batch.rod(p - Vector3.UP * 0.005, p + Vector3.UP * height, 0.025, _wax)
		batch.rod(p + Vector3.UP * height, p + Vector3.UP * (height + 0.023), 0.004, _iron)
		var point := p + Vector3.UP * (height + 0.027)
		var flame := PackedVector2Array([Vector2(-0.014, 0), Vector2(0, 0.043), Vector2(0.018, 0.006), Vector2(0.001, -0.01)])
		batch.profile(flame, point, 0.016, _flame)


func _lantern(batch: Batch, at: Vector3) -> void:
	for y in [-0.095, 0.096]:
		batch.box(at + Vector3(0, y, 0), Vector3(0.13, 0.032, 0.14), _iron)
	batch.box(at, Vector3(0.094, 0.17, 0.098), _flame)
	for x in [-0.061, 0.061]:
		for z in [-0.064, 0.064]:
			batch.rod(at + Vector3(x, -0.095, z), at + Vector3(x, 0.11, z), 0.009, _iron)


func _light(at: Vector3, color: Color, radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_specular = 0.19
	lamp.omni_range = radius
	lamp.light_cull_mask = 1 | LIGHT_LAYER
	lamp.shadow_caster_mask = 1 | LIGHT_LAYER
	lamp.shadow_bias = 0.055
	add_child(lamp)
	_lamps.append(lamp)


func _solid(batch: Batch, at: Vector3, size: Vector3, material: Material,
		parent: Node3D = self, rotation := Vector3.ZERO) -> void:
	batch.box(at, size, material, rotation)
	_collision(parent, at, size, rotation)


func _collision(parent: Node3D, at: Vector3, size: Vector3, rotation := Vector3.ZERO) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	# All collision shapes belong to this body, even for rotated niche walls.
	collider.transform = Transform3D(Basis.from_euler(rotation), at)
	if parent != self:
		collider.transform = parent.transform * collider.transform
	add_child(collider)


func _mount(batch: Batch, title: String, parent: Node3D = self) -> void:
	var mesh := batch.mount(parent, title)
	mesh.layers = LIGHT_LAYER
