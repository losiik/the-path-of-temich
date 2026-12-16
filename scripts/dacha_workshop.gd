extends Node3D

const Batch := preload("res://scripts/dacha_mesh_batch.gd")
const Layout := preload("res://scripts/dacha_workshop_layout.gd")
const Tools := preload("res://scripts/dacha_tool_racks.gd")
const Catacombs := preload("res://scripts/dacha_catacombs.gd")
const Player := preload("res://scripts/dacha_player.gd")
const Preset := preload("res://scripts/dacha_preset.gd")
const Rescue := preload("res://scripts/dacha_rescue.gd")
const Hunt := preload("res://scripts/dacha_hunt.gd")
const CatacombsIntro := preload("res://scripts/dacha_catacombs_intro.gd")

enum Action { NONE, OPEN, CLOSE, DESCEND, ASCEND, ASCEND_BLOCKED }
const ROOM := Rect2(4.0305, -7.993, 2.18, 3.902)
const HATCH := Layout.HATCH
const TOP := Layout.LADDER_TOP
const BOTTOM := Layout.LADDER_BOTTOM
const TRACK_Z := Layout.LADDER_RUNG_Z

@onready var player: Player = $"../Player"
@onready var camera: Camera3D = player.camera_arm.get_node("Camera3D")
var _cave: Catacombs
var _environment: Environment
var _lid: Node3D
var _lid_shape: CollisionShape3D
var _open := false
var _moving := false
var _intro: CatacombsIntro
var rescue: Rescue
var hunt: Hunt


func _ready() -> void:
	_build_floor()
	_build_lid()
	Tools.new().build(self)
	_cave = Catacombs.new()
	_cave.name = "Catacombs"
	add_child(_cave)
	_add_rescue()
	hunt = Hunt.new()
	hunt.name = "Hunt"
	add_child(hunt)
	rescue.all_children_escaped.connect(hunt.finish_rescue)
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color("10100e")
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("b8b39c")
	_environment.ambient_light_energy = 0.31
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_intro = CatacombsIntro.new()
	_intro.name = "CatacombsIntro"
	add_child(_intro)
	for light in $"../Yard".find_children("*", "Light3D", true, false):
		light.light_cull_mask &= ~Catacombs.LIGHT_LAYER
	for light in $"../House".get_children():
		if light is Light3D:
			light.light_cull_mask &= ~Catacombs.LIGHT_LAYER


func restart_rescue() -> void:
	remove_child(rescue)
	rescue.queue_free()
	_add_rescue()
	rescue.all_children_escaped.connect(hunt.finish_rescue)


func _add_rescue() -> void:
	rescue = Rescue.new()
	rescue.name = "Rescue"
	add_child(rescue)


func apply_quality(quality: int) -> void:
	_cave.apply_quality(quality)
	hunt.apply_quality(quality)
	var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	_environment.ssao_enabled = forward_plus and quality >= Preset.Quality.HIGH
	_environment.glow_enabled = quality >= Preset.Quality.HIGH
	_environment.glow_intensity = 0.25
	_environment.glow_hdr_threshold = 1.08


func _physics_process(_delta: float) -> void:
	var environment := _environment if player.global_position.y < -0.75 else null
	if camera.environment != environment:
		camera.environment = environment
	_intro.observe_landing()


func action() -> Action:
	if _moving or player.climbing or not player.can_process():
		return Action.NONE
	var feet := player.global_position
	if absf(feet.y - Layout.LOWER_FLOOR) < 0.3 and feet.distance_to(BOTTOM) < 1.19:
		return Action.ASCEND_BLOCKED if hunt.blocks_ladder_escape() else Action.ASCEND
	var point := Vector2(feet.x, feet.z)
	if absf(feet.y - Layout.FLOOR) > 0.24 or not ROOM.grow(-0.02).has_point(point):
		return Action.NONE
	if point.distance_to(HATCH.get_center()) > 1.39:
		return Action.NONE
	var toward := Vector3(HATCH.get_center().x - feet.x, 0, HATCH.get_center().y - feet.z)
	if toward.length() > 0.48 and (-player.camera_yaw.global_basis.z).dot(toward.normalized()) < 0.12:
		return Action.NONE
	if not _open:
		return Action.NONE if HATCH.grow(0.13).has_point(point) else Action.OPEN
	if absf(feet.x - TOP.x) <= 0.46 and feet.z >= HATCH.end.y - 0.08:
		return Action.DESCEND
	if rescue.escape_in_progress():
		return Action.NONE
	return Action.NONE if HATCH.grow(0.05).has_point(point) else Action.CLOSE


func action_text(which: Action) -> String:
	match which:
		Action.OPEN: return "Открыть люк"
		Action.CLOSE: return "Закрыть люк"
		Action.DESCEND: return "Спуститься по лестнице"
		Action.ASCEND: return "Подняться в мастерскую" if _open else "Открыть люк и подняться"
		Action.ASCEND_BLOCKED: return "Лестница · Гена перекрыл выход"
	return ""


func interact(which: Action) -> void:
	match which:
		Action.OPEN, Action.CLOSE:
			_swing_lid(which == Action.OPEN)
		Action.DESCEND, Action.ASCEND:
			var descending := which == Action.DESCEND
			if not _open:
				await _swing_lid(true)
				if action() != Action.ASCEND:
					return
			var top_rung := Vector3(TOP.x, TOP.y, TRACK_Z)
			var bottom_rung := Vector3(TOP.x, BOTTOM.y, TRACK_Z)
			player.climb_ladder(top_rung if descending else bottom_rung,
				bottom_rung if descending else top_rung, BOTTOM if descending else TOP)


func _swing_lid(open: bool) -> void:
	_open = open
	_moving = true
	_lid_shape.set_deferred("disabled", true)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_lid, "rotation:x", deg_to_rad(-103.0) if _open else 0.0, 0.54)
	await tween.finished
	_lid_shape.set_deferred("disabled", _open)
	_moving = false


func ensure_hatch_open() -> void:
	while _moving:
		await get_tree().physics_frame
	if not _open:
		await _swing_lid(true)


func _build_floor() -> void:
	var floor := StaticBody3D.new()
	floor.name = "WorkshopFloor"
	floor.collision_mask = 0
	add_child(floor)
	var strips := [
		Rect2(ROOM.position, Vector2(HATCH.position.x - ROOM.position.x, ROOM.size.y)),
		Rect2(HATCH.end.x, ROOM.position.y, ROOM.end.x - HATCH.end.x, ROOM.size.y),
		Rect2(HATCH.position.x, ROOM.position.y, HATCH.size.x, HATCH.position.y - ROOM.position.y),
		Rect2(HATCH.position.x, HATCH.end.y, HATCH.size.x, ROOM.end.y - HATCH.end.y),
	]
	for area: Rect2 in strips:
		var center := area.get_center()
		_collider(floor, Vector3(center.x, Layout.FLOOR - 0.085, center.y), Vector3(area.size.x, 0.17, area.size.y))


func _build_lid() -> void:
	var oak := Tools._finish("705137")
	oak.albedo_texture = preload("res://assets/dacha/yard_weathered_brown_planks_diff_2k.jpg")
	oak.uv1_triplanar = true
	oak.uv1_scale = Vector3(1.35, 1.35, 1.35)
	var iron := Tools._finish("363634", 0.58)
	var fastener := Tools._finish("8e8d7f", 0.59)
	var collar := Batch.new()
	var center := HATCH.get_center()
	for x in [HATCH.position.x, HATCH.end.x]:
		collar.box(Vector3(x, Layout.FLOOR + 0.005, center.y), Vector3(0.064, 0.074, HATCH.size.y + 0.08), iron)
	for z in [HATCH.position.y, HATCH.end.y]:
		collar.box(Vector3(center.x, Layout.FLOOR + 0.005, z), Vector3(HATCH.size.x + 0.075, 0.074, 0.066), iron)
	collar.mount(self, "IronHatchFrame")
	_lid = Node3D.new()
	_lid.name = "HatchHinge"
	_lid.position = Vector3(center.x, Layout.FLOOR, HATCH.position.y)
	add_child(_lid)
	var body := StaticBody3D.new()
	body.name = "ClosedHatchCollision"
	body.collision_mask = 0
	_lid.add_child(body)
	_lid_shape = _collider(body, Vector3(0, -0.055, HATCH.size.y * 0.5), Vector3(HATCH.size.x, 0.11, HATCH.size.y))
	var lid := Batch.new()
	var board := (HATCH.size.x - 0.067) / 7.0
	for i in 7:
		var x := (i - 3) * board
		lid.box(Vector3(x, -0.034, HATCH.size.y * 0.5), Vector3(board - 0.0045, 0.07, HATCH.size.y - 0.077), oak)
	for x in [-0.34, 0.34]:
		lid.box(Vector3(x, 0.007, HATCH.size.y * 0.5), Vector3(0.108, 0.016, HATCH.size.y - 0.086), iron)
		lid.rod(Vector3(x - 0.072, 0.018, 0.038), Vector3(x + 0.072, 0.018, 0.038), 0.027, iron)
		for i in 5:
			var p := Vector3(x, 0.019, 0.15 + i * 0.245)
			lid.rod(p, p + Vector3.UP * 0.014, 0.013, fastener)
	var grip := Vector3(0, 0.049, HATCH.size.y - 0.23)
	lid.rod(grip - Vector3.RIGHT * 0.11, grip + Vector3.RIGHT * 0.11, 0.019, iron)
	for x in [-0.11, 0.11]:
		lid.rod(Vector3(x, 0.0, grip.z), Vector3(x, grip.y, grip.z), 0.025, iron)
	lid.mount(_lid, "BracedWoodenHatch")


func _collider(body: StaticBody3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	body.add_child(collision)
	return collision
