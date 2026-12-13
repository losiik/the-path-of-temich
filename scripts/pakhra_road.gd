extends Node3D

const GROUND := preload("res://scenes/pakhra_ground.gdshader")
const POTHOLE := preload("res://scenes/pakhra_pothole.gdshader")
const PEUGEOT := preload("res://assets/pakhra_drive/peugeot.png")
const TREE := preload("res://assets/pakhra_drive/roadside_tree.png")
const HEDGE := preload("res://assets/pakhra_drive/roadside_hedge.png")
const VehicleModels := preload("res://scripts/pakhra_vehicle.gd")
const Yasenevo := preload("res://scripts/pakhra_yasenevo.gd")
const CITY_SKY := preload("res://scenes/pakhra_yasenevo_sky.gdshader")
# Keep the original hit widths independent of decorative mirrors and wheels.
const Kind := VehicleModels.Kind
const TRAFFIC_MODELS := [Kind.SEDAN, Kind.TRUCK, Kind.TRACTOR, Kind.SUV]
const TRAFFIC_WIDTHS := [1.80, 1.92, 2.45, 2.35]
const ONCOMING_MODELS := [Kind.SEDAN, Kind.HATCH, Kind.SUV, Kind.VAN]
const PEDESTRIAN_TEXTURES := [
	preload("res://assets/pakhra_drive/courtyard_grandmother.png"),
	preload("res://assets/pakhra_drive/courtyard_child.png"),
]
const ROAD_HALF_WIDTH := 2.22
const HIGHWAY_HALF_WIDTH := 4.8
const COURTYARD_HALF_WIDTH := 3.2
const CAR_HALF_WIDTH := 0.86
const WHEEL_TRACK_HALF_WIDTH := 0.69
const HIGHWAY_START := 2
const COURTYARD_START := 5
const OPPOSITE_LANES := -11.45
const START := -18.0
const LOCAL_END := 218.0
const HIGHWAY_END := 388.0
const COURTYARD_END := 294.0
const CROSSING_WIDTH := 4.65
const CROSSING_SPAN := 31.0
const TRAFFIC_LANE_OFFSETS := [-3.1, 0.0, 3.1]
const HIGHWAY_TRAFFIC_COUNTS := [5, 6, 7]
const TRAFFIC_SPEED_RATIO := 1.0 / 2.5
const TRAFFIC_HIT_DEPTH := 1.4
const BENDS := [
	[Vector3(25, 52, -4.4), Vector3(79, 112, 7.2), Vector3(133, 167, -3.2)],
	[Vector3(24, 58, 4.1), Vector3(74, 113, -4.8), Vector3(126, 179, 6.8)],
	[Vector3(20, 67, 3.2), Vector3(105, 163, -4.9), Vector3(206, 286, 5.6)],
	[Vector3(26, 85, -3.4), Vector3(110, 171, 4.2), Vector3(197, 271, -5.3), Vector3(294, 361, 3.8)],
	[Vector3(22, 79, 5.0), Vector3(97, 171, 4.8), Vector3(190, 273, -8.0), Vector3(290, 359, 7.0)],
	[Vector3(27, 74, 5.0), Vector3(104, 151, -7.4), Vector3(182, 233, 4.2)],
	[Vector3(21, 60, -4.5), Vector3(91, 147, 6.5), Vector3(184, 232, -3.4)],
]
# Each pothole stores distance along the route, lateral offset, and tire impact radius.
const HIGHWAY_POTHOLES := [
	[Vector3(55, 0.0, 0.82), Vector3(162, -2.52, 0.83), Vector3(291, 2.18, 0.91)],
	[Vector3(42, -1.68, 0.82), Vector3(103, 1.86, 0.91), Vector3(158, -0.22, 0.88),
		Vector3(225, -2.6, 0.85), Vector3(305, 0.55, 0.88)],
	[Vector3(35, 1.25, 0.88), Vector3(76, -2.32, 0.91), Vector3(121, 1.75, 0.96),
		Vector3(172, -0.32, 0.94), Vector3(212, 2.26, 0.94), Vector3(261, -1.64, 0.96),
		Vector3(311, 0.63, 0.92)],
]
const COURTYARD_POTHOLES := [
	[Vector3(13, -1.35, 0.63), Vector3(63, 1.42, 0.70), Vector3(115, 0.21, 0.66),
		Vector3(172, -1.17, 0.74), Vector3(230, 1.32, 0.72)],
	[Vector3(8, 1.35, 0.64), Vector3(48, -1.28, 0.72), Vector3(91, 0.19, 0.71),
		Vector3(113, 1.48, 0.73), Vector3(156, -1.31, 0.69), Vector3(181, 1.13, 0.76),
		Vector3(233, -0.26, 0.73)],
]
# Distance along the route, side of entry, pedestrian texture index, and head start.
const COURTYARD_CROSSINGS := [
	[Vector4(26, 1, 1, 13.2), Vector4(42, -1, 0, 15.5), Vector4(76, -1, 0, 14.1),
		Vector4(99, 1, 1, 18.5), Vector4(128, 1, 1, 16.2), Vector4(156, -1, 0, 12.2),
		Vector4(184, -1, 0, 17.0), Vector4(211, 1, 1, 15.1)],
	[Vector4(16, -1, 0, 12.8), Vector4(34, 1, 1, 15.5), Vector4(56, 1, 1, 16.1),
		Vector4(78, -1, 0, 17.6), Vector4(100, 1, 0, 14.2), Vector4(120, -1, 1, 12.7),
		Vector4(143, -1, 1, 16.4), Vector4(168, 1, 0, 15.5), Vector4(194, 1, 0, 15.9),
		Vector4(218, -1, 1, 16.8)],
]


class Pedestrian:
	var sprite: Sprite3D
	var crossing: Vector4
	var height: float
	var resolved := false


class TrafficCar:
	var model: VehicleModels
	var distance: float
	var lateral: float
	var half_width: float
	var resolved := false


class OncomingCar:
	var model: VehicleModels
	var distance: float
	var lane: float
	var speed: float
	var phase: float

var _rng := RandomNumberGenerator.new()
var _route := -1
var _end := LOCAL_END
var _scenery: Node3D
var _camera := Camera3D.new()
var _car := Sprite3D.new()
var _shadow := MeshInstance3D.new()
var _world := WorldEnvironment.new()
var _sun := DirectionalLight3D.new()
var _evening: Environment
var _daylight: Environment
var _pedestrians: Array[Pedestrian] = []
var _traffic: Array[TrafficCar] = []
var _oncoming: Array[OncomingCar] = []
var _oncoming_rng := RandomNumberGenerator.new()
var _contact_side := 1.0


func _ready() -> void:
	_oncoming_rng.randomize()
	_light_scene()
	set_route(0)
	_build_car()
	_camera.fov = 52.0
	_camera.far = 230.0
	add_child(_camera)
	_camera.make_current()
	show_drive(0.0, 0.0, 0.0, 0.0)


func set_route(index: int) -> void:
	if _route == index:
		return
	_route = index
	_end = HIGHWAY_END if is_highway() else LOCAL_END
	if is_courtyard():
		_end = COURTYARD_END
	_rng.seed = 6127 + index * 149
	_pedestrians.clear()
	_traffic.clear()
	_oncoming.clear()
	if is_instance_valid(_scenery):
		remove_child(_scenery)
		_scenery.queue_free()
	_scenery = Node3D.new()
	_scenery.name = "Scenery"
	add_child(_scenery)
	_set_route_light()
	_landscape()
	_place_potholes()


func center(distance: float) -> float:
	var x := 0.0
	for bend: Vector3 in BENDS[_route]:
		x += smoothstep(bend.x, bend.y, distance) * bend.z
	return x


func elevation(distance: float) -> float:
	if _route != COURTYARD_START:
		return 0.0
	return -3.2 * smoothstep(56.0, 115.0, distance) + 4.1 * smoothstep(126.0, 195.0, distance)


func grade(distance: float) -> float:
	return atan((elevation(distance + 1.0) - elevation(distance - 1.0)) * 0.5)


func bend_pull(distance: float) -> float:
	return (center(distance + 6.0) - center(distance)) * -0.75


func is_highway() -> bool:
	return _route >= HIGHWAY_START and _route < COURTYARD_START


func is_courtyard() -> bool:
	return _route >= COURTYARD_START


func shoulder_limit() -> float:
	return _half_width() - CAR_HALF_WIDTH


func potholes() -> Array:
	if is_courtyard():
		return COURTYARD_POTHOLES[_route - COURTYARD_START]
	return HIGHWAY_POTHOLES[_route - HIGHWAY_START] if is_highway() else []


func _half_width() -> float:
	if is_courtyard():
		return COURTYARD_HALF_WIDTH
	return HIGHWAY_HALF_WIDTH if is_highway() else ROAD_HALF_WIDTH


func advance_pedestrians(last_distance: float, distance: float, last_lateral: float, lateral: float) -> Texture2D:
	var struck: Texture2D
	for pedestrian in _pedestrians:
		if pedestrian.resolved:
			continue
		var crossing := pedestrian.crossing
		var along := distance - crossing.x
		var progress := (along + crossing.w) / CROSSING_SPAN
		pedestrian.sprite.visible = progress >= 0.0 and progress <= 1.0
		if pedestrian.sprite.visible:
			var bob := absf(sin(along * (3.4 if crossing.z == 1.0 else 2.4))) * 0.05
			pedestrian.sprite.position = Vector3(center(crossing.x) + _crossing_offset(crossing, progress),
				elevation(crossing.x) + pedestrian.height * 0.5 + bob, -crossing.x)
		if last_distance < crossing.x and distance >= crossing.x:
			# Test both positions at the instant the car reaches the crossing.
			var fraction := inverse_lerp(last_distance, distance, crossing.x)
			var car_offset := lerpf(last_lateral, lateral, fraction)
			var foot_offset := _crossing_offset(crossing, crossing.w / CROSSING_SPAN)
			if absf(car_offset - foot_offset) <= CAR_HALF_WIDTH + 0.26:
				pedestrian.resolved = true
				pedestrian.sprite.hide()
				_contact_side = -1.0 if foot_offset < car_offset else 1.0
				struck = pedestrian.sprite.texture
		elif progress > 1.0:
			pedestrian.resolved = true
	return struck


func contact_screen_ratio() -> Vector2:
	var wheel := _car.position + Vector3(_contact_side * WHEEL_TRACK_HALF_WIDTH, -0.69, 0.18)
	return _camera.unproject_position(wheel) / _camera.get_viewport().get_visible_rect().size


func advance_traffic(last_distance: float, distance: float, last_lateral: float, lateral: float) -> int:
	var hits := 0
	var player_step := distance - last_distance
	var traffic_step := player_step * TRAFFIC_SPEED_RATIO
	var closing_step := player_step - traffic_step
	for car in _traffic:
		if car.resolved:
			continue
		var gap := car.distance - last_distance
		car.distance += traffic_step
		car.model.roll(traffic_step)
		var fraction := clampf(gap / closing_step, 0.0, 1.0) if closing_step > 0.0 else 0.0
		var player_offset := lerpf(last_lateral, lateral, fraction)
		if absf(gap - closing_step * fraction) <= TRAFFIC_HIT_DEPTH and (
				absf(player_offset - car.lateral) <= CAR_HALF_WIDTH + car.half_width):
			hits += 1
			car.resolved = true
			car.model.hide()
		else:
			_place_traffic_car(car, distance)
	return hits


func reset_traffic(course_length: float) -> void:
	for car in _traffic:
		_scenery.remove_child(car.model)
		car.model.queue_free()
	_traffic.clear()
	for car in _oncoming:
		_scenery.remove_child(car.model)
		car.model.queue_free()
	_oncoming.clear()
	if not is_highway():
		return
	_spawn_oncoming()
	var count: int = HIGHWAY_TRAFFIC_COUNTS[_route - HIGHWAY_START]
	var rng := RandomNumberGenerator.new()
	rng.seed = _rng.seed
	var model_indices: Array = []
	# Leave enough distance before the finish for the Peugeot to overtake every car.
	var spawn_limit := (course_length - 12.0) * (1.0 - TRAFFIC_SPEED_RATIO)
	for _attempt in 400:
		if _traffic.size() == count:
			break
		var lane: float = TRAFFIC_LANE_OFFSETS[rng.randi_range(0, TRAFFIC_LANE_OFFSETS.size() - 1)]
		var distance := rng.randf_range(55.0, spawn_limit)
		if not _traffic_slot_available(distance, lane):
			continue
		if model_indices.is_empty():
			model_indices = range(TRAFFIC_MODELS.size())
		var choice := rng.randi_range(0, model_indices.size() - 1)
		var index: int = model_indices[choice]
		model_indices.remove_at(choice)
		var car := TrafficCar.new()
		car.distance = distance
		car.lateral = lane
		car.half_width = TRAFFIC_WIDTHS[index] * 0.5
		car.model = VehicleModels.new(TRAFFIC_MODELS[index], false, _shadow, TRAFFIC_HIT_DEPTH)
		_scenery.add_child(car.model)
		_place_traffic_car(car, 0.0)
		_traffic.append(car)


func _spawn_oncoming() -> void:
	var kinds := ONCOMING_MODELS.duplicate()
	kinds.shuffle()
	for i in kinds.size():
		var kind: int = kinds[i]
		var car := OncomingCar.new()
		car.model = VehicleModels.new(kind, true, _shadow)
		_scenery.add_child(car.model)
		_respawn_oncoming(car, 42.0 + 34.0 * float(i) + _oncoming_rng.randf_range(-6.0, 6.0))
		_oncoming.append(car)


func _respawn_oncoming(car: OncomingCar, distance: float) -> void:
	car.distance = distance
	car.lane = TRAFFIC_LANE_OFFSETS[_oncoming_rng.randi_range(0, TRAFFIC_LANE_OFFSETS.size() - 1)]
	car.speed = _oncoming_rng.randf_range(10.0, 17.0)
	car.phase = _oncoming_rng.randf_range(0.0, TAU)
	_place_oncoming(car)


func advance_oncoming(player_distance: float, delta: float) -> void:
	for car in _oncoming:
		if not car.model.visible:
			continue
		var next_distance := car.distance - car.speed * delta
		for leading in _oncoming:
			if leading.model.visible and leading.lane == car.lane and leading.distance < car.distance:
				next_distance = maxf(next_distance, minf(car.distance, leading.distance + 8.0))
		car.model.roll(car.distance - next_distance)
		car.distance = next_distance
		if car.distance > player_distance - 20.0:
			_place_oncoming(car)
			continue
		var spawn_distance := player_distance + _oncoming_rng.randf_range(144.0, 178.0)
		for other in _oncoming:
			if other.model.visible:
				spawn_distance = maxf(spawn_distance, other.distance + 12.0)
		if spawn_distance < _end - 4.0:
			_respawn_oncoming(car, spawn_distance)
		else:
			car.model.hide()


func _place_oncoming(car: OncomingCar) -> void:
	var x := center(car.distance) + OPPOSITE_LANES + car.lane + 0.13 * sin(car.distance * 0.06 + car.phase)
	car.model.position = Vector3(x, 0.008, -car.distance)
	car.model.rotation.y = -atan2(center(car.distance + 1.8) - center(car.distance - 1.8), 3.6)


func _traffic_slot_available(distance: float, lane: float) -> bool:
	for car in _traffic:
		if car.lateral == lane and absf(car.distance - distance) < 34.0:
			return false
	# Avoid putting a car next to a pothole when the player catches up.
	var passing_distance := distance / (1.0 - TRAFFIC_SPEED_RATIO)
	for hole: Vector3 in potholes():
		if absf(hole.x - passing_distance) < 18.0 and absf(hole.y - lane) < 1.2:
			return false
	return true


func _place_traffic_car(car: TrafficCar, player_distance: float) -> void:
	var gap := car.distance - player_distance
	car.model.visible = gap > -TRAFFIC_HIT_DEPTH - 1.8 and gap < 170.0
	if car.model.visible:
		car.model.fade_after_pass(gap, TRAFFIC_HIT_DEPTH)
		var d := car.distance + car.model.rear_offset
		car.model.position = Vector3(center(d) + car.lateral, 0.008, -d)
		car.model.rotation.y = PI - atan2(center(d + 1.8) - center(d - 1.8), 3.6)


func _crossing_offset(crossing: Vector4, progress: float) -> float:
	return crossing.y * lerpf(CROSSING_WIDTH, -CROSSING_WIDTH, clampf(progress, 0.0, 1.0))


func show_drive(distance: float, lateral: float, velocity: float, sway: float, impact: float = 0.0) -> void:
	var x := center(distance) + lateral
	var pavement_bump := sin(distance * 1.9) * 0.009
	if absf(lateral) > shoulder_limit():
		pavement_bump += sin(distance * 6.0) * 0.022
	pavement_bump += cos(distance * 6.8) * 0.11 * impact
	_car.position = Vector3(x, elevation(distance) + 0.78 + pavement_bump, -distance)
	_car.rotation = Vector3(-0.15 + grade(distance), clampf(-velocity * 0.065, -0.19, 0.19),
		clampf(-sway * 0.32 + velocity * 0.025, -0.28, 0.28))
	_shadow.position = Vector3(x, elevation(distance + 0.22) + 0.022, -distance - 0.22)
	_shadow.rotation.x = grade(distance)
	_camera.position = Vector3(center(distance - 4.9) + lateral * 0.22,
		elevation(distance - 4.9) + 2.62 + pavement_bump * (0.18 + impact * 0.95), -distance + 4.9)
	_camera.look_at(Vector3(center(distance + 12.0) + lateral * 0.12, elevation(distance + 12.0) + 0.85, -distance - 12.0))


func _light_scene() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#405680")
	sky_material.sky_horizon_color = Color("#b69896")
	sky_material.ground_bottom_color = Color("#303847")
	sky_material.ground_horizon_color = Color("#9b827a")
	sky_material.sun_angle_max = 18.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#c2d0eb")
	environment.ambient_light_energy = 0.72
	environment.fog_enabled = true
	environment.fog_light_color = Color("#707888")
	environment.fog_density = 0.008
	environment.fog_sky_affect = 0.12
	_evening = environment
	_daylight = environment.duplicate()
	var city_sky := Sky.new()
	var clouds := ShaderMaterial.new()
	clouds.shader = CITY_SKY
	clouds.set_shader_parameter("clouds", preload("res://assets/pakhra_drive/yasenevo_sky.png"))
	city_sky.sky_material = clouds
	_daylight.sky = city_sky
	_daylight.ambient_light_color = Color("#d9e8ff")
	_daylight.ambient_light_energy = 0.55
	_daylight.fog_light_color = Color("#bac9da")
	_daylight.fog_density = 0.00155
	add_child(_world)
	_sun.shadow_enabled = true
	add_child(_sun)


func _set_route_light() -> void:
	var city := is_courtyard()
	_world.environment = _daylight if city else _evening
	_sun.rotation_degrees = Vector3(-47, -38, 0) if city else Vector3(-24, -120, 0)
	_sun.light_color = Color("#fff2db") if city else Color("#ffcf9f")
	_sun.light_energy = 1.02 if city else 0.92
	_sun.directional_shadow_max_distance = 72.0 if city else 42.0


func _landscape() -> void:
	if is_courtyard():
		_strip("Газон", 68.0, -0.035, _ground_material(Color("#769b37"), Color("#324a1d"), 2.8), 0.0, int(START), 380)
		Yasenevo.new().build(self, _scenery, _rng, _route == COURTYARD_START,
			COURTYARD_CROSSINGS[_route - COURTYARD_START])
		_spawn_courtyard_pedestrians()
		return
	var ground := PlaneMesh.new()
	ground.size = Vector2(108, _end - START + 48.0)
	var verge := MeshInstance3D.new()
	verge.mesh = ground
	verge.material_override = _ground_material(Color("#526044"), Color("#293627"), 1.1)
	verge.position = Vector3(0, -0.045, -(START + _end) * 0.5)
	_scenery.add_child(verge)
	_strip("Обочина", _half_width() + (0.8 if is_highway() else 0.24), -0.013,
		_ground_material(Color("#756550"), Color("#474332"), 1.7))
	_strip("Дорога", _half_width(), 0.0,
		_ground_material(Color("#666367"), Color("#454046"), 1.2))
	if _route == 0:
		_dacha_scenery()
		_utility_lines(-3.35, 20.0)
	elif _route == 1:
		_meadow_scenery()
		_utility_lines(-4.75, 23.0)
	elif is_highway():
		_highway_scenery()


func _spawn_courtyard_pedestrians() -> void:
	for crossing: Vector4 in COURTYARD_CROSSINGS[_route - COURTYARD_START]:
		var walker := Pedestrian.new()
		walker.crossing = crossing
		walker.height = 1.63 if crossing.z == 0.0 else 1.22
		var sprite := _road_sprite(PEDESTRIAN_TEXTURES[int(crossing.z)], 0.38)
		sprite.pixel_size = walker.height / sprite.texture.get_height()
		sprite.flip_h = crossing.y > 0.0
		walker.sprite = sprite
		_pedestrians.append(walker)


func _road_sprite(texture: Texture2D, alpha_threshold: float) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = texture
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.alpha_scissor_threshold = alpha_threshold
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.hide()
	_scenery.add_child(sprite)
	return sprite


func _highway_scenery() -> void:
	var asphalt := _ground_material(Color("#646367"), Color("#41414a"), 1.05)
	_strip("Встречная дорога", HIGHWAY_HALF_WIDTH, 0.0, asphalt, OPPOSITE_LANES)
	var paint := _material(Color("#d4d0c6"))
	for lane_center: float in [0.0, OPPOSITE_LANES]:
		for side: float in [-1.0, 1.0]:
			_strip("Кромка шоссе", 0.055, 0.008, paint, lane_center + HIGHWAY_HALF_WIDTH * side * 0.95)
	_highway_markings(paint)

	var metal := _material(Color("#8d949a"))
	metal.metallic = 0.48
	var footing := _material(Color("#77716d"))
	for section in range(-2, ceili(_end / 5.6)):
		var distance := float(section) * 5.6
		for lateral: float in [-5.7, 5.55]:
			var x := center(distance) + lateral
			var rail := _box(Vector3(x, 0.57, -distance), Vector3(0.14, 0.19, 5.64), metal)
			rail.rotation.y = -atan2(center(distance + 2.8) - center(distance - 2.8), 5.6)
			_box(Vector3(x, 0.27, -distance), Vector3(0.11, 0.63, 0.14), footing)

	for section in range(-4, ceili(_end / 5.25) + 1):
		var distance := float(section) * 5.25
		var x := center(distance)
		_plant(TREE, Vector3(x + _rng.randf_range(9.8, 15.8), 0, -distance), _rng.randf_range(6.9, 12.4))
		_plant(TREE, Vector3(x - _rng.randf_range(19.2, 27.1), 0, -distance - 0.7), _rng.randf_range(7.7, 13.0))
		if section % 2 == 0:
			_plant(HEDGE, Vector3(x + _rng.randf_range(7.6, 8.6), 0, -distance), _rng.randf_range(1.3, 2.5))

	_highway_lights()
	if _route < HIGHWAY_START + 2:
		var overpass_distance := 118.0 if _route == HIGHWAY_START else 73.0
		_highway_overpass(overpass_distance, footing, metal)
		if _route == HIGHWAY_START + 1:
			_highway_overpass(263.0, footing, metal)
	_highway_sign(55.0 if _route == HIGHWAY_START else 102.0, metal)


func _place_potholes() -> void:
	var holes := potholes()
	if holes.is_empty():
		return
	var hole_material := ShaderMaterial.new()
	hole_material.shader = POTHOLE
	for hole: Vector3 in holes:
		var plane := PlaneMesh.new()
		plane.size = Vector2(hole.z * 3.2, hole.z * 3.65)
		var depression := MeshInstance3D.new()
		depression.name = "Яма"
		depression.mesh = plane
		depression.material_override = hole_material
		depression.position = Vector3(center(hole.x) + hole.y, elevation(hole.x) + 0.019, -hole.x)
		depression.rotation.x = grade(hole.x)
		depression.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_scenery.add_child(depression)


func _highway_markings(paint: Material) -> void:
	var stripe := BoxMesh.new()
	stripe.size = Vector3(0.105, 0.011, 2.5)
	stripe.material = paint
	var dashes := MultiMesh.new()
	dashes.transform_format = MultiMesh.TRANSFORM_3D
	dashes.mesh = stripe
	var last_section := ceili(_end / 5.8)
	dashes.instance_count = (last_section + 2) * 4
	var index := 0
	for section in range(-2, last_section):
		var distance := float(section) * 5.8
		var yaw := -atan2(center(distance + 1.25) - center(distance - 1.25), 2.5)
		var basis := Basis(Vector3.UP, yaw)
		for offset: float in [-1.6, 1.6, OPPOSITE_LANES - 1.6, OPPOSITE_LANES + 1.6]:
			dashes.set_instance_transform(index, Transform3D(basis, Vector3(center(distance) + offset, 0.008, -distance)))
			index += 1
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = dashes
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scenery.add_child(batch)


func _highway_lights() -> void:
	var post := _material(Color("#79797c"))
	var glass := _material(Color("#f4c996"))
	glass.emission_enabled = true
	glass.emission = Color("#ffc88b")
	glass.emission_energy_multiplier = 1.9
	for section in ceili((_end - 9.0) / 31.0):
		var distance := 9.0 + float(section) * 31.0
		var base := Vector3(center(distance) - 5.72, 0, -distance)
		_box(base + Vector3(0, 3.7, 0), Vector3(0.15, 7.4, 0.15), post)
		for side: float in [-1.0, 1.0]:
			_beam(base + Vector3(0, 7.13, 0), base + Vector3(side * 1.3, 7.39, 0), 0.085, post)
			_box(base + Vector3(side * 1.36, 7.31, 0), Vector3(0.44, 0.085, 0.2), glass)
		var lamp := OmniLight3D.new()
		lamp.position = base + Vector3(2.4, 6.8, 0)
		lamp.light_color = Color("#ffd6a9")
		lamp.light_energy = 1.72
		lamp.omni_range = 13.5
		_scenery.add_child(lamp)


func _highway_overpass(distance: float, concrete: Material, guard: Material) -> void:
	var x := center(distance)
	_box(Vector3(x - 5.8, 6.25, -distance), Vector3(32.4, 0.63, 5.2), concrete)
	for support: float in [-17.2, -5.7, 7.4]:
		_box(Vector3(x + support, 3.04, -distance), Vector3(0.64, 6.1, 2.25), concrete)
	for edge: float in [-2.5, 2.5]:
		_box(Vector3(x - 5.8, 6.98, -distance + edge), Vector3(32.4, 0.82, 0.12), guard)


func _highway_sign(distance: float, metal: Material) -> void:
	var x := center(distance) + 7.5
	var panel := _material(Color("#224587"))
	_box(Vector3(x, 1.64, -distance), Vector3(0.105, 3.3, 0.105), metal)
	_box(Vector3(x, 3.04, -distance), Vector3(2.5, 0.62, 0.085), panel)
	var caption := Label3D.new()
	caption.text = "МОСКВА  ↑"
	caption.font_size = 63
	caption.pixel_size = 0.0074
	caption.modulate = Color("#f7f4e3")
	caption.outline_size = 0
	caption.position = Vector3(x, 3.04, -distance + 0.055)
	_scenery.add_child(caption)


func _dacha_scenery() -> void:
	var left_fence := _material(Color("#39352f"))
	var right_fence := _material(Color("#574138"))
	var posts := _material(Color("#716952"))
	var siding := _material(Color("#514c3f"))
	var roof := _material(Color("#3a3534"))
	_house(Vector3(-6.3, 0.0, -4.6), siding, roof)
	_house(Vector3(7.5, 0.0, -32), _material(Color("#70564a")), roof)
	_house(Vector3(-10.0, 0.0, -49), siding, roof)
	_house(Vector3(9.4, 0.0, -66), _material(Color("#766857")), roof)

	var fence_ribs: Array[Vector3] = []
	for section in range(-2, 34):
		var distance := float(section) * 5.2
		for side in [-1, 1]:
			if (section + side) % 6 == 3:
				continue
			var fence_x := center(distance) + float(side) * 3.12
			var panel := _box(Vector3(fence_x, 0.88, -distance), Vector3(0.09, 1.76, 5.23),
				left_fence if side == -1 else right_fence)
			panel.rotation.y = -atan2(center(distance + 2.6) - center(distance - 2.6), 5.2)
			for rib in range(-8, 9):
				var rib_distance := distance + float(rib) * 0.306
				var rib_x := center(rib_distance) + float(side) * 3.08
				fence_ribs.append(Vector3(rib_x, 0.88, -rib_distance))
			_box(Vector3(fence_x, 0.94, -distance - 2.6), Vector3(0.16, 1.88, 0.14), posts)
	var rib_mesh := BoxMesh.new()
	rib_mesh.size = Vector3(0.085, 1.74, 0.038)
	rib_mesh.material = posts
	var ribs := MultiMesh.new()
	ribs.transform_format = MultiMesh.TRANSFORM_3D
	ribs.mesh = rib_mesh
	ribs.instance_count = fence_ribs.size()
	for i in fence_ribs.size():
		ribs.set_instance_transform(i, Transform3D(Basis.IDENTITY, fence_ribs[i]))
	var rib_instances := MultiMeshInstance3D.new()
	rib_instances.multimesh = ribs
	rib_instances.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scenery.add_child(rib_instances)

	for section in range(-2, 54):
		var distance := float(section) * 4.2
		for side in [-1, 1]:
			var near_x := center(distance) + float(side) * _rng.randf_range(3.43, 4.2)
			if _rng.randf() > 0.13:
				_plant(HEDGE, Vector3(near_x, 0, -distance), _rng.randf_range(1.35, 2.24))
			var far_x := center(distance) + float(side) * _rng.randf_range(5.0, 11.6)
			_plant(TREE, Vector3(far_x, 0, -distance - _rng.randf_range(0, 3.9)),
				_rng.randf_range(5.6, 10.1))


func _meadow_scenery() -> void:
	_strip("Луг", 23.9, -0.035, _ground_material(Color("#776d45"), Color("#455436"), 0.62), -27.1)
	_meadow_grass()

	var roof := _material(Color("#594a45"))
	_house(Vector3(-11.1, 0, -116), _material(Color("#b1a68d")), roof)
	_house(Vector3(-18.5, 0, -132), _material(Color("#a39b85")), roof)
	_house(Vector3(-21.0, 0, -151), _material(Color("#7e746a")), roof)
	var turnoff := _ground_material(Color("#696668"), Color("#49474a"), 1.25)
	for distance: float in [42.0, 93.0, 142.0]:
		_box(Vector3(center(distance) + 4.3, -0.024, -distance), Vector3(7.7, 0.027, 2.45), turnoff)
	var yellow := _material(Color("#c2a442"))
	for distance: float in [16.0, 60.0, 102.0, 151.0, 182.0]:
		_box(Vector3(center(distance) + 3.7, 0.35, -distance), Vector3(0.07, 0.7, 0.065), yellow)
	for section in range(-2, 53):
		var distance := float(section) * 4.3
		var right_edge := center(distance) + _rng.randf_range(4.8, 6.4)
		if _rng.randf() > 0.23:
			_plant(HEDGE, Vector3(right_edge, 0, -distance), _rng.randf_range(1.3, 2.4))
		_plant(TREE, Vector3(right_edge + _rng.randf_range(1.2, 4.0), 0, -distance - 0.8), _rng.randf_range(7.2, 11.6))
		_plant(TREE, Vector3(_rng.randf_range(-43.0, -38.0), 0, -distance), _rng.randf_range(7.0, 9.0))
		if section % 2 == 0:
			_plant(TREE, Vector3(_rng.randf_range(-32.0, -24.0), 0, -distance - 2.0), _rng.randf_range(7.0, 10.7))


func _meadow_grass() -> void:
	var grass := SurfaceTool.new()
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6100:
		var distance := _rng.randf_range(START, _end)
		var x := center(distance) - lerpf(3.35, 29.0, pow(_rng.randf(), 2.2))
		var base := Vector3(x, -0.025, -distance)
		var green := Color("#4c6036").lerp(Color("#94824a"), _rng.randf())
		for blade in 4:
			var direction := Vector3(sin(blade * 1.7), 0, cos(blade * 1.7))
			var root_offset := direction * _rng.randf_range(0.025, 0.18)
			var tip := base + root_offset + direction * 0.07 + Vector3.UP * _rng.randf_range(0.14, 0.44)
			for point: Vector3 in [base + root_offset - direction * 0.027, tip, base + root_offset + direction * 0.027]:
				grass.set_color(green)
				grass.set_normal(Vector3.UP)
				grass.add_vertex(point)
	var material := _material(Color.WHITE)
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := MeshInstance3D.new()
	mesh.mesh = grass.commit()
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scenery.add_child(mesh)


func _utility_lines(side_offset: float, spacing: float) -> void:
	var concrete := _material(Color("#92908b"))
	var cable := _material(Color("#23252e"))
	var lamp_glass := _material(Color("#ffbe75"))
	lamp_glass.emission_enabled = true
	lamp_glass.emission = Color("#ffb965")
	lamp_glass.emission_energy_multiplier = 1.7
	var count := int(_end / spacing)
	for section in count:
		var distance := float(section) * spacing + 1.5
		var position := Vector3(center(distance) + side_offset, 0, -distance)
		_box(position + Vector3(0, 2.9, 0), Vector3(0.18, 5.8, 0.18), concrete)
		if section == 0:
			_beam(position + Vector3(-1.3, 0, 0.2), position + Vector3(0, 4.2, 0), 0.12, concrete)
		if section % 2 == 1:
			_beam(position + Vector3(0, 5.34, 0), position + Vector3(0.82, 5.54, 0), 0.055, cable)
			_box(position + Vector3(0.85, 5.52, 0), Vector3(0.27, 0.09, 0.19), cable)
			_box(position + Vector3(0.85, 5.465, 0), Vector3(0.23, 0.027, 0.16), lamp_glass)
			var lamp := OmniLight3D.new()
			lamp.position = position + Vector3(0.85, 5.41, 0)
			lamp.light_color = Color("#ffbd78")
			lamp.light_energy = 1.6
			lamp.omni_range = 10.0
			_scenery.add_child(lamp)
		if section + 1 < count:
			var next_post := Vector3(center(distance + spacing) + side_offset, 5.58, -distance - spacing)
			for wire in [0.0, 0.26]:
				var start_wire := position + Vector3(wire, 5.58, 0)
				var end_wire := next_post + Vector3(wire, 0, 0)
				var middle := start_wire.lerp(end_wire, 0.5) - Vector3(0, 0.46, 0)
				_beam(start_wire, middle, 0.027, cable)
				_beam(middle, end_wire, 0.027, cable)


func _build_car() -> void:
	_car.texture = PEUGEOT
	_car.pixel_size = 1.79 / (PEUGEOT.get_width() * 0.647)
	_car.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_car.alpha_scissor_threshold = 0.17
	_car.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_car)
	var contact := PlaneMesh.new()
	contact.size = Vector2(2.42, 2.7)
	var soft_shadow := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode unshaded, cull_disabled, depth_draw_never; void fragment() { ALBEDO = vec3(0.04, 0.035, 0.038); ALPHA = 0.62 * (1.0 - smoothstep(0.18, 0.51, length(UV - vec2(0.5)))); }"
	soft_shadow.shader = shader
	_shadow.mesh = contact
	_shadow.material_override = soft_shadow
	add_child(_shadow)


func _strip(node_name: String, half_width: float, height: float, material: Material, lateral_offset: float = 0.0,
		start: int = int(START), finish: int = int(_end)) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in range(finish - start + 1):
		var distance := float(start + i)
		var x := center(distance) + lateral_offset
		var edge := half_width
		if not is_courtyard():
			edge += sin(distance * 0.64) * minf(half_width * 0.12, 0.055)
		var y := height + elevation(distance)
		vertices.append(Vector3(x - edge, y, -distance))
		vertices.append(Vector3(x + edge, y, -distance))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		if i > 0:
			var index := (i - 1) * 2
			indices.append_array(PackedInt32Array([index, index + 2, index + 1, index + 1, index + 2, index + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	_scenery.add_child(instance)


func _plant(texture: Texture2D, base: Vector3, plant_height: float) -> void:
	var plant := Sprite3D.new()
	plant.texture = texture
	plant.pixel_size = plant_height / texture.get_height()
	plant.position = base + Vector3.UP * plant_height * 0.46
	plant.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	plant.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	plant.alpha_scissor_threshold = 0.46
	plant.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plant.modulate = Color.from_hsv(_rng.randf_range(0.10, 0.17), 0.11, _rng.randf_range(0.55, 0.90))
	plant.flip_h = _rng.randf() > 0.5
	_scenery.add_child(plant)


func _house(base: Vector3, siding: Material, roof: Material) -> void:
	_box(base + Vector3(0, 1.48, 0), Vector3(4.0, 2.96, 5.35), siding)
	for direction in [-1, 1]:
		var half := _box(base + Vector3(float(direction) * 1.12, 3.6, 0),
			Vector3(2.78, 0.14, 5.68), roof)
		half.rotation.z = float(direction) * -0.55
	var frame := _material(Color("#bdb9ac"))
	var window := _material(Color("#9e7251"))
	window.emission_enabled = true
	window.emission = Color("#e8a355")
	window.emission_energy_multiplier = 0.20
	_box(base + Vector3(0.34, 2.13, 2.685), Vector3(1.02, 0.90, 0.09), frame)
	_box(base + Vector3(0.34, 2.13, 2.74), Vector3(0.84, 0.74, 0.035), window)
	_box(base + Vector3(0.34, 2.13, 2.768), Vector3(0.046, 0.75, 0.03), frame)


func _beam(from: Vector3, to: Vector3, thickness: float, material: Material) -> void:
	var piece := _box((from + to) * 0.5, Vector3(thickness, thickness, from.distance_to(to)), material)
	piece.look_at(to)


func _box(position_in_scene: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = dimensions
	var instance := MeshInstance3D.new()
	instance.position = position_in_scene
	instance.mesh = box
	instance.material_override = material
	_scenery.add_child(instance)
	return instance


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


func _ground_material(color: Color, patch: Color, texture_scale: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GROUND
	material.set_shader_parameter("base_color", color)
	material.set_shader_parameter("patch_color", patch)
	material.set_shader_parameter("texture_scale", texture_scale)
	return material
