extends Node3D

const Batch := preload("res://scripts/dacha_mesh_batch.gd")
const MeatShader := preload("res://scenes/minigames/fedya_meat.gdshader")
const FLIP_SECONDS := 0.25
const HANDLE_END := 0.51

var _meat: ShaderMaterial
var _handle: StandardMaterial3D
var _flip: Tween
var _travel: Tween


func setup(meat_mesh: ArrayMesh, grain: Texture2D, steel: StandardMaterial3D) -> void:
	var blade := Batch.new()
	blade.box(Vector3(0, 0, -0.034), Vector3(0.017, 0.004, 0.855), steel)
	blade.oval(Vector3(0, 0, -0.452), Vector3(0.016, 0.004, 0.14), steel)
	blade.mount(self, "SteelBlade")

	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.023
	hoop.outer_radius = 0.033
	hoop.rings = 12
	hoop.ring_segments = 8
	_handle = steel.duplicate() as StandardMaterial3D
	var handle := MeshInstance3D.new()
	handle.name = "LoopHandle"
	handle.mesh = hoop
	handle.position.z = HANDLE_END - 0.038
	handle.scale.z = 1.32
	handle.material_override = _handle
	add_child(handle)

	_meat = ShaderMaterial.new()
	_meat.shader = MeatShader
	_meat.set_shader_parameter("grain", grain)
	var meat := MeshInstance3D.new()
	meat.name = "Shashlik"
	meat.mesh = meat_mesh
	meat.material_override = _meat
	add_child(meat)


func reset(at: Vector3, on_fire: bool) -> void:
	if _flip != null:
		_flip.kill()
	if _travel != null:
		_travel.kill()
	_flip = null
	_travel = null
	position = at
	rotation = Vector3.ZERO
	visible = on_fire
	set_cook(0.0, 0.0)
	select(false)


func set_cook(first: float, second: float) -> void:
	_meat.set_shader_parameter("sides", Vector2(first, second))


func select(active: bool) -> void:
	_handle.albedo_color = Color("#d7994b") if active else Color("#797674")
	_handle.emission_enabled = active
	_handle.emission = Color("#e6a246")
	_handle.emission_energy_multiplier = 0.35


func is_busy() -> bool:
	return (_flip != null and _flip.is_running()) or (_travel != null and _travel.is_running())


func turn() -> void:
	_flip = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_flip.tween_property(self, "rotation:z", rotation.z + PI, FLIP_SECONDS)


func move_between(from: Vector3, to: Vector3, duration: float, yaw: float) -> void:
	if _travel != null:
		_travel.kill()
	global_position = from
	visible = true
	var middle := from.lerp(to, 0.53) + Vector3.UP * 0.22
	_travel = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_travel.tween_property(self, "global_position", middle, duration * 0.5)
	_travel.parallel().tween_property(self, "rotation:y", yaw, duration * 0.5)
	_travel.tween_property(self, "global_position", to, duration * 0.5)


static func make_meat() -> ArrayMesh:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 8
	var sphere := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = sphere[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = sphere[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = sphere[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = sphere[Mesh.ARRAY_INDEX]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece in 4:
		var size := [Vector3(0.084, 0.079, 0.108), Vector3(0.105, 0.083, 0.109),
			Vector3(0.095, 0.097, 0.115), Vector3(0.088, 0.079, 0.101)][piece] as Vector3
		var basis := Basis.from_euler(Vector3(0.09 * (piece - 1), -0.23 + piece * 0.12, 0.31 * (piece - 1)))
		var center := Vector3(0.009 * sin(piece * 4.1), 0.005 * cos(piece * 1.9), -0.228 + 0.115 * piece)
		for index in indices:
			var point := vertices[index]
			var organic := 1.0 + 0.16 * sin(point.dot(Vector3(10, 7, 8)) + piece * 2.8)
			var irregular := point.sign() * Vector3(pow(absf(point.x), 0.73),
				pow(absf(point.y), 0.73), pow(absf(point.z), 0.73))
			surface.set_normal(basis * (normals[index] / size).normalized())
			surface.set_uv(uvs[index] * Vector2(1.0, 1.25) + Vector2(piece * 0.28, piece * 0.47))
			surface.set_color(Color(0.96 - 0.036 * piece, 0.90 + 0.025 * piece, 0.89))
			surface.add_vertex(center + basis * (irregular * size * organic))
	surface.index()
	return surface.commit()


static func make_grain() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 271
	noise.frequency = 0.084
	noise.fractal_octaves = 4
	var image := Image.create_empty(96, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var mottled := 0.5 + noise.get_noise_2d(x * 1.1, y * 1.4) * 0.83
			var veins := maxf(0.0, 1.0 - absf(noise.get_noise_2d(x * 1.9 + 173, y * 1.46)) * 2.8)
			var skin := 0.5 + noise.get_noise_2d(x * 3.9 - 39, y * 3.7 + 57) * 1.1
			image.set_pixel(x, y, Color(mottled, veins * veins, skin).clamp())
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
