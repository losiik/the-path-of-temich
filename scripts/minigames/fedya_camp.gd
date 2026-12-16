extends Node3D

const Batch := preload("res://scripts/dacha_mesh_batch.gd")
const Preset := preload("res://scripts/dacha_preset.gd")
const Skewer := preload("res://scripts/minigames/fedya_skewer.gd")
const Rules := preload("res://scripts/minigames/fedya_rules.gd")

const ORIGIN := Vector3(2.42, 0.0, -25.72)
const ZONE_X := [-0.36, 0.0, 0.36]
const SKEWER_HEIGHT := 0.365
const TABLE := Vector3(-0.88, 0.985, -25.68)
const EXIT := Vector3(1.63, 0.1, -24.23)
const COOK_LAYER := 1 << 7

var skewers: Array[Skewer] = []
var slots: Array[Vector3] = []
var _coal: Array[StandardMaterial3D] = []
var _flames: Array[Node3D] = []
var _smoke: MeshInstance3D
var _sparks: CPUParticles3D
var _firelight: OmniLight3D
var _pointer: MeshInstance3D
var _wood: StandardMaterial3D
var _bark: StandardMaterial3D
var _stone_grain: Texture2D
var _quality := Preset.Quality.LOW
var _time := 0.0
var _collision: StaticBody3D


func _ready() -> void:
	position = ORIGIN
	rotation.y = -PI * 0.5
	_collision = StaticBody3D.new()
	_collision.name = "CampFurnitureCollisions"
	_collision.collision_mask = 0
	add_child(_collision)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6129
	_wood = _mat("#443128", 0.83)
	_bark = _mat("#4a4239", 0.94)
	_stone_grain = _stone_texture()
	_build_patio(rng)
	_build_bench()
	_build_fence_tables()
	_build_props(rng)
	_build_hearth(rng)
	_build_skewers()
	_build_effects()


func apply_quality(quality: int) -> void:
	_quality = quality
	var high := quality >= Preset.Quality.HIGH
	_firelight.shadow_enabled = high
	_sparks.amount = [7, 9, 12, 16, 20][quality]
	_smoke.visible = high
	if high and _wood.albedo_texture == null:
		_wood.albedo_texture = load("res://assets/dacha/yard_weathered_brown_planks_diff_2k.jpg")
		_wood.normal_texture = load("res://assets/dacha/yard_weathered_brown_planks_nor_gl_2k.jpg")
		_wood.albedo_color = Color("#a08069")
		_bark.albedo_texture = load("res://assets/dacha/yard_pine_tree_01_bark_diff_1k.jpg")
		_bark.normal_texture = load("res://assets/dacha/yard_pine_tree_01_bark_nor_gl_1k.jpg")
		_bark.albedo_color = Color("#af9b80")
	elif not high and _wood.albedo_texture != null:
		_wood.albedo_texture = null
		_wood.normal_texture = null
		_wood.albedo_color = Color("#443128")
		_bark.albedo_texture = null
		_bark.normal_texture = null
		_bark.albedo_color = Color("#4a4239")
	_wood.normal_enabled = high
	_bark.normal_enabled = high


func update_fire(delta: float, rules: Rules, selected_zone := -1) -> void:
	_time += delta
	var playing := selected_zone >= 0
	var total := 0.0
	for zone in Rules.ZONE_COUNT:
		var warm := rules.zone_heat(zone) / 100.0 if playing else 0.49
		var flicker := 0.93 + 0.07 * sin(_time * 12.0 + zone * 2.7)
		_coal[zone].emission_energy_multiplier = lerpf(0.13, 1.15, warm) * flicker
		var flaring := playing and rules.zones[zone].fire > 0.0
		_flames[zone].visible = flaring
		if flaring:
			_flames[zone].scale.y = 0.92 + 0.17 * sin(_time * 19.0 + zone)
		total += warm
	_firelight.light_energy = (0.25 + 0.53 * total / 3.0) * (0.96 + 0.04 * sin(_time * 9.0))
	if _smoke.visible:
		var drift := fposmod(_time * 0.25, 1.0)
		_smoke.position = Vector3(0.12 + drift * 0.30, 0.51 + drift * 0.51, -0.10)
		_smoke.scale = Vector3.ONE * lerpf(0.75, 1.6, drift)
		var mist := _smoke.material_override as StandardMaterial3D
		mist.albedo_color.a = sin(drift * PI) * (0.09 if playing else 0.045)
	_pointer.visible = playing
	if playing:
		_pointer.position.x = ZONE_X[selected_zone]


func warn(zone: int) -> void:
	_sparks.position = Vector3(ZONE_X[zone], 0.22, -0.07)
	_sparks.restart()
	_sparks.emitting = true


func _build_patio(rng: RandomNumberGenerator) -> void:
	var batch := Batch.new()
	var lawn := _mat("#71815e", 0.98)
	lawn.albedo_texture = load("res://assets/dacha/yard_Grass005_1K-JPG_Color.jpg")
	lawn.uv1_scale = Vector3(4.0, 4.0, 1.0)
	batch.box(Vector3(0, -0.095, -0.55), Vector3(6.6, 0.024, 5.5), lawn)
	var sand := _mat("#615d51", 1.0)
	var paving: Array[StandardMaterial3D] = [_stone("#a49f91"), _stone("#938e82"), _stone("#afaa9e")]
	var stained := _stone("#716c64")
	var terracotta := _stone("#a96434")
	batch.box(Vector3(0, 0.014, -0.50), Vector3(2.84, 0.055, 2.66), sand)
	for x in 9:
		for z in 8:
			var at := Vector3((x - 4) * 0.311, 0.042 + rng.randf_range(-0.005, 0.007), (z - 5) * 0.318)
			var mat := paving[rng.randi_range(0, 2)]
			if absf(at.x) + 0.45 * absf(at.z) < 0.58:
				mat = stained
			if x == 3 and z == 7:
				mat = terracotta
			batch.box(at, Vector3(0.299, 0.048, 0.304), mat,
				Vector3(rng.randf_range(-0.015, 0.015), rng.randf_range(-0.019, 0.019), 0.0))
	_mount(batch, "SquareConcretePavers")


func _build_bench() -> void:
	var at := Vector3(-0.18, 0.062, -1.43)
	var batch := Batch.new()
	var iron := _mat("#23241e", 0.67, 0.28)
	var gold := _mat("#af8c42", 0.79)
	var center := _mat("#633c24", 0.99)
	for x in [-0.84, 0.84]:
		for z in [-0.18, 0.19]:
			batch.rod(at + Vector3(x, 0.015, z), at + Vector3(x * 0.96, 0.45, z), 0.019, iron)
		batch.rod(at + Vector3(x, 0.11, -0.20), at + Vector3(x, 1.01, -0.20), 0.024, iron)
		batch.rod(at + Vector3(x, 0.66, -0.19), at + Vector3(x, 0.62, 0.13), 0.021, iron)
		batch.rod(at + Vector3(x, 0.62, 0.13), at + Vector3(x, 0.48, 0.16), 0.018, iron)
	for slat in 4:
		batch.box(at + Vector3(0.0, 0.44, -0.165 + slat * 0.106), Vector3(1.72, 0.039, 0.093), _wood)
	batch.box(at + Vector3(0, 0.55, -0.213), Vector3(1.77, 0.07, 0.05), _wood)
	var crest := PackedVector2Array([Vector2(-0.88, 0.96), Vector2(-0.59, 0.97), Vector2(-0.32, 1.028),
		Vector2(-0.14, 1.062), Vector2(0, 1.07), Vector2(0.14, 1.062), Vector2(0.32, 1.028),
		Vector2(0.59, 0.97), Vector2(0.88, 0.96)])
	for i in range(crest.size() - 1):
		var line := crest[i + 1] - crest[i]
		var midpoint := (crest[i + 1] + crest[i]) * 0.5
		batch.box(at + Vector3(midpoint.x, midpoint.y, -0.20), Vector3(line.length() + 0.015, 0.085, 0.068),
			_wood, Vector3(0, 0, line.angle()))
	var scrollwork := _mat("#292820", 0.76, 0.22)
	var previous_joint := at + Vector3(-0.85, 0.75, -0.20)
	for i in 5:
		var x := (i - 2) * 0.32
		var y := 0.74 + 0.09 * cos((i - 2) * PI * 0.64)
		var joint := at + Vector3(x, y, -0.20)
		var bend := previous_joint.lerp(joint, 0.51)
		bend.y += 0.047 if i % 2 == 0 else -0.045
		batch.rod(previous_joint, bend, 0.022, scrollwork)
		batch.rod(bend, joint, 0.022, scrollwork)
		var foot := at + Vector3(x - 0.055, 0.557, -0.20)
		var stem := joint.lerp(foot, 0.55) - Vector3.RIGHT * 0.059
		batch.rod(foot, stem, 0.018, scrollwork)
		batch.rod(stem, joint, 0.018, scrollwork)
		var flower := at + Vector3(x, y, -0.165)
		batch.oval(joint, Vector3(0.128, 0.128, 0.094), scrollwork)
		batch.oval(flower + Vector3(0, 0, 0.018), Vector3(0.088, 0.088, 0.028), center)
		for petal in 12:
			var angle := TAU * petal / 12.0
			var step := Vector2.from_angle(angle)
			var base := flower + Vector3(step.x, step.y, 0) * 0.041
			var tip := flower + Vector3(step.x, step.y, 0.01) * (0.082 + 0.012 * sin(petal * 3.0 + i))
			batch.rod(base, tip, 0.009, gold)
		previous_joint = joint
	batch.rod(previous_joint, at + Vector3(0.85, 0.75, -0.20), 0.022, scrollwork)
	var basket := at + Vector3(-0.30, 0.67, 0.09)
	for wire in 14:
		var x := (wire - 6.5) * 0.038
		batch.rod(basket + Vector3(x, -0.19, 0.11), basket + Vector3(x, 0.18, -0.095), 0.0025, iron)
	for wire in 11:
		var h := float(wire) / 10.0
		var point := basket + Vector3(0, lerpf(-0.19, 0.18, h), lerpf(0.11, -0.095, h))
		batch.rod(point - Vector3.RIGHT * 0.255, point + Vector3.RIGHT * 0.255, 0.0025, iron)
	batch.rod(basket + Vector3(0, 0.16, -0.08), basket + Vector3(0, 0.58, -0.16), 0.009, iron)
	batch.box(basket + Vector3(0, 0.56, -0.16), Vector3(0.025, 0.18, 0.025), _wood)
	var crate := _mat("#a48a61", 0.94)
	var box := at + Vector3(-0.65, 0.52, 0.03)
	for y in [-0.05, 0.075]:
		batch.box(box + Vector3(0, y, 0), Vector3(0.23, 0.022, 0.26), crate)
	for x in [-0.104, 0.104]:
		batch.box(box + Vector3(x, 0.012, 0), Vector3(0.022, 0.12, 0.26), crate)
	_mount(batch, "SunflowerBenchAndGrillBasket")
	_solid(at + Vector3(0, 0.27, 0), Vector3(1.8, 0.54, 0.48))
	_solid(at + Vector3(0, 0.80, -0.20), Vector3(1.82, 0.63, 0.10))


func _build_fence_tables() -> void:
	# The camp is turned 90 degrees. Its local Z follows the fence.
	const LENGTH := 1.36
	const GAP := 0.05
	var frame := _mat("#222624", 0.55, 0.34)
	var glass := _mat("#a8c3bc", 0.20, 0.09)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.24
	var glass_edge := _mat("#526f66", 0.28, 0.12)
	var black := _mat("#151615", 0.67, 0.13)
	var by_gazebo := Vector3(-1.51, 0.045, 0.16)
	_fence_table("GlassFenceTable", by_gazebo, LENGTH, frame, glass, glass_edge)
	_fence_table("BlackFenceTable", by_gazebo - Vector3.BACK * (LENGTH + GAP), LENGTH, frame, black, black)


func _fence_table(title: String, at: Vector3, length: float, frame: Material, top: Material, rim: Material) -> void:
	const DEPTH := 0.37
	const HEIGHT := 0.51
	var batch := Batch.new()
	for x in [-1, 1]:
		for z in [-1, 1]:
			var leg := at + Vector3(x * (DEPTH * 0.5 - 0.037), 0, z * (length * 0.5 - 0.060))
			batch.rod(leg, leg + Vector3.UP * (HEIGHT - 0.009), 0.017, frame)
		batch.box(at + Vector3(x * (DEPTH * 0.5 - 0.007), HEIGHT, 0),
			Vector3(0.014, 0.026, length), rim)
	for z in [-1, 1]:
		batch.box(at + Vector3(0, HEIGHT, z * (length * 0.5 - 0.007)),
			Vector3(DEPTH - 0.028, 0.026, 0.014), rim)
	batch.box(at + Vector3.UP * HEIGHT, Vector3(DEPTH - 0.028, 0.019, length - 0.028), top)
	_mount(batch, title)
	_solid(at + Vector3.UP * ((HEIGHT + 0.013) * 0.5), Vector3(DEPTH, HEIGHT + 0.013, length))


func _build_props(rng: RandomNumberGenerator) -> void:
	var batch := Batch.new()
	var grain := _mat("#a0805f", 0.98)
	var rings := _mat("#755e49", 0.97)
	var ash := _mat("#31302d", 0.98)
	var iron := _mat("#363731", 0.81, 0.2)
	var blue := _mat("#204cc8", 0.51)
	var blue_inside := _mat("#142c6d", 0.53)
	var bucket := Vector3(1.10, 0.02, -2.04)
	_open_vessel(batch, bucket, 0.24, 0.119, 0.159, blue, blue_inside)
	batch.tapered_root(PackedVector3Array([bucket + Vector3(-0.16, 0.16, 0.01), bucket + Vector3(-0.1, 0.08, 0.14),
		bucket + Vector3(0.08, 0.08, 0.14), bucket + Vector3(0.16, 0.16, 0.01)]), 0.012, iron)
	var barrel := Vector3(2.62, 0.01, -0.07)
	_open_vessel(batch, barrel, 0.78, 0.245, 0.274, _mat("#2d70a4", 0.64), blue_inside)
	_solid(barrel + Vector3.UP * 0.37, Vector3(0.49, 0.74, 0.49))

	for stub in [Vector3(-1.12, 0.05, 0.63), Vector3(1.27, 0.05, 0.64), Vector3(1.57, 0.03, 0.28)]:
		var h := 0.30 if stub.x > 1.5 else 0.40
		var radius := 0.12 if stub.x > 1.5 else 0.18
		batch.rod(stub, stub + Vector3(0.018, h, -0.012), radius, _bark)
		batch.oval(stub + Vector3(0.018, h, -0.012), Vector3(radius * 1.86, 0.02, radius * 1.81), grain)
		batch.oval(stub + Vector3(0.02, h + 0.011, -0.010), Vector3(radius * 1.38, 0.008, radius * 1.31), rings)
		batch.oval(stub + Vector3(0.027, h + 0.015, -0.012), Vector3(radius * 0.91, 0.007, radius * 0.94), grain)
		_solid(stub + Vector3.UP * h * 0.5, Vector3(radius * 1.6, h, radius * 1.6))
	for i in 13:
		var pos := Vector3(-1.08 + rng.randf_range(-0.17, 0.16), 0.082 + i * 0.006,
			rng.randf_range(-1.1, 0.29))
		var end := pos + Vector3(rng.randf_range(-0.26, 0.30), rng.randf_range(0.02, 0.16), rng.randf_range(0.24, 0.42))
		var radius := rng.randf_range(0.013, 0.042)
		batch.rod(pos, end, radius, _bark)
		batch.rod(end, end + (end - pos).normalized() * 0.009, radius * 0.86, grain)
	for i in 24:
		var at := Vector3(rng.randf_range(-0.95, 1.12), 0.072, rng.randf_range(-0.85, 0.68))
		var size := rng.randf_range(0.017, 0.059)
		var material := grain if i % 4 == 0 else ash
		batch.box(at, Vector3(size, 0.012, size * rng.randf_range(0.6, 2.1)), material, Vector3(0, rng.randf() * TAU, 0))

	_mount(batch, "BucketStumpsAndSplitWood")


func _open_vessel(batch: Batch, at: Vector3, height: float, base: float, rim: float,
		exterior: Material, interior: Material) -> void:
	var points := PackedVector3Array()
	const SEGMENTS := 24
	for i in SEGMENTS:
		var angle := TAU * i / SEGMENTS
		points.append(Vector3(cos(angle), 0, sin(angle)))
	for i in SEGMENTS:
		var arc := points[i]
		var next := points[(i + 1) % SEGMENTS]
		var wall_radius := rim * PI / SEGMENTS * 1.09
		batch.rod(at + arc * base, at + Vector3.UP * height + arc * rim, wall_radius, exterior)
		batch.rod(at + Vector3.UP * height + arc * rim, at + Vector3.UP * height + next * rim,
			wall_radius * 0.42, exterior)
	batch.oval(at + Vector3.UP * 0.03, Vector3(base * 1.97, 0.038, base * 1.97), interior)


func _build_hearth(rng: RandomNumberGenerator) -> void:
	var batch := Batch.new()
	var soot := _mat("#302624", 1.0)
	var bricks: Array[StandardMaterial3D] = [_stone("#98503d"), _stone("#793f33"),
		_stone("#a65d42"), _stone("#6c4840")]
	for row in 4:
		var y := 0.085 + 0.075 * row
		for side: int in [-1, 1]:
			for i in 5:
				var x := (i - 2) * 0.227 + (0.028 * side if row % 2 == 1 else 0.0)
				var z := side * (0.357 + rng.randf_range(-0.01, 0.018))
				var mat := bricks[rng.randi_range(0, bricks.size() - 1)]
				var at := Vector3(x, y + rng.randf_range(-0.009, 0.009), z)
				batch.box(at, Vector3(rng.randf_range(0.204, 0.224), 0.065, 0.125), mat,
					Vector3(0, rng.randf_range(-0.11, 0.11), rng.randf_range(-0.045, 0.045)))
				if row > 1 and rng.randf() < 0.7:
					batch.oval(at + Vector3(rng.randf_range(-0.027, 0.032), 0.033, -side * 0.028),
						Vector3(rng.randf_range(0.067, 0.127), 0.008, rng.randf_range(0.041, 0.078)), soot)
			for i in 2:
				batch.box(Vector3(side * (0.585 + row % 2 * 0.024), y, (i - 0.5) * 0.25),
					Vector3(0.13, 0.066, 0.218), bricks[rng.randi_range(0, 3)], Vector3(0, 0.055 * side, 0))
	batch.box(Vector3(0, 0.076, 0), Vector3(1.09, 0.025, 0.61), soot)
	for zone in Rules.ZONE_COUNT:
		var ember := _mat("#531d10", 0.95)
		ember.emission_enabled = true
		ember.emission = Color("#e74c18")
		_coal.append(ember)
		for i in 16:
			var at := Vector3(ZONE_X[zone] + rng.randf_range(-0.16, 0.16), rng.randf_range(0.089, 0.13),
				rng.randf_range(-0.26, 0.26))
			var size := rng.randf_range(0.047, 0.113)
			batch.oval(at, Vector3(size, size * 0.55, size * 1.19), ember if i % 3 == 0 else soot)
	for i in 5:
		var at := Vector3((i - 2) * 0.14, 0.146, rng.randf_range(-0.22, -0.01))
		batch.rod(at, at + Vector3(0.20 + i * 0.015, 0.028, 0.14), 0.027, soot)
	_mount(batch, "OpenBrickFirePit")
	_solid(Vector3(0, 0.17, 0), Vector3(1.34, 0.33, 0.81))


func _build_skewers() -> void:
	var steel := _mat("#797674", 0.44, 0.67)
	var grain := Skewer.make_grain()
	var mesh := Skewer.make_meat()
	for i in Rules.SKEWER_COUNT:
		var skewer := Skewer.new()
		skewer.name = "Skewer%d" % (i + 1)
		add_child(skewer)
		skewer.setup(mesh, grain, steel)
		for part in skewer.get_children():
			if part is MeshInstance3D:
				part.layers |= COOK_LAYER
		var lane := i % Rules.ZONE_COUNT
		var side := -1.0 if i < Rules.FIRST_BATCH else 1.0
		var slot := Vector3(ZONE_X[lane] + side * 0.086, SKEWER_HEIGHT, 0)
		skewer.reset(slot, i < Rules.FIRST_BATCH)
		skewers.append(skewer)
		slots.append(slot)


func _build_effects() -> void:
	_firelight = OmniLight3D.new()
	_firelight.position = Vector3(0, 0.57, 0.07)
	_firelight.light_color = Color("#ff8b52")
	_firelight.omni_range = 2.8
	_firelight.layers |= COOK_LAYER
	add_child(_firelight)
	var flame_texture := _soft_texture(false)
	for zone in Rules.ZONE_COUNT:
		var group := Node3D.new()
		group.position = Vector3(ZONE_X[zone], 0.14, -0.055)
		add_child(group)
		for i in 3:
			var flame := _sprite(flame_texture, Vector2(0.19 + i * 0.031, 0.30 + (i % 2) * 0.12), Color(1.0, 0.75, 0.45, 0.85), true)
			flame.position = Vector3((i - 1) * 0.095, 0.157 + (i % 2) * 0.05, (i - 1) * 0.06)
			group.add_child(flame)
		group.hide()
		_flames.append(group)
	_smoke = _sprite(_soft_texture(true), Vector2(0.48, 0.48), Color(0.62, 0.61, 0.59, 0.1))
	add_child(_smoke)
	_sparks = CPUParticles3D.new()
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.explosiveness = 0.84
	_sparks.lifetime = 0.60
	_sparks.initial_velocity_min = 0.65
	_sparks.initial_velocity_max = 1.35
	_sparks.gravity = Vector3(0, -1.4, 0)
	_sparks.direction = Vector3.UP
	_sparks.spread = 28.0
	var spark := QuadMesh.new()
	spark.size = Vector2(0.034, 0.034)
	_sparks.mesh = spark
	_sparks.material_override = _sprite_material(flame_texture, Color("#ff9d43"), true)
	_sparks.layers |= COOK_LAYER
	add_child(_sparks)
	var pointer_batch := Batch.new()
	var chalk := _mat("#e6bc76", 0.7)
	chalk.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pointer_batch.rod(Vector3(-0.12, 0.334, -0.421), Vector3(0.12, 0.334, -0.421), 0.010, chalk)
	_pointer = _mount(pointer_batch, "SelectedHeatZone")
	_pointer.hide()


func _soft_texture(smoke: bool) -> ImageTexture:
	var image := Image.create_empty(48, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 48:
			var v := float(y) / 63.0
			var u := float(x) / 47.0 * 2.0 - 1.0
			var warp := sin(v * 12.0) * (0.10 if smoke else 0.26)
			var width := pow(sin(v * PI), 0.32 if smoke else 0.7) * (0.95 if smoke else 0.52 + v * 0.32)
			var edge := smoothstep(0.0, 0.43, width - absf(u + warp))
			var color := Color.WHITE if smoke else Color("#ff5617").lerp(Color("#ffe690"), pow(v, 1.5))
			color.a = edge * sin(v * PI)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


func _stone_texture() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 3187
	noise.frequency = 0.12
	var image := Image.create_empty(96, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var grit := noise.get_noise_2d(x * 3.9, y * 4.3)
			var stains := noise.get_noise_2d(x * 0.37 + 100, y * 0.28)
			var value := clampf(0.86 + grit * 0.25 + stains * 0.35, 0.45, 1.0)
			image.set_pixel(x, y, Color(value, value, value))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _stone(color: String) -> StandardMaterial3D:
	var stone := _mat(color, 0.95)
	stone.albedo_texture = _stone_grain
	return stone


func _sprite(texture: Texture2D, size: Vector2, color: Color, glow := false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	instance.mesh = quad
	instance.material_override = _sprite_material(texture, color, glow)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.layers |= COOK_LAYER
	return instance


func _sprite_material(texture: Texture2D, color: Color, glow: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if glow else BaseMaterial3D.BLEND_MODE_MIX
	return material


func _mat(color: String, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = Color(color)
	result.roughness = roughness
	result.metallic = metallic
	return result


func _mount(batch: Batch, title: String) -> MeshInstance3D:
	var instance := batch.mount(self, title)
	instance.layers = 2 | COOK_LAYER
	return instance


func _solid(at: Vector3, size: Vector3) -> void:
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.position = at
	node.shape = shape
	_collision.add_child(node)
