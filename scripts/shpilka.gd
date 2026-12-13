extends "res://scripts/living_room_mirror.gd"

const MIRROR_LAYER := 2048
const INTERACTION_REACH := 1.10
const DANCER_MODEL := "res://assets/shpilka_dancer_nora.glb"

@onready var _player: CharacterBody3D = $Player
@onready var _collision: StaticBody3D = $ClubCollision
@onready var _hint: Control = $Interaction/Hint
@onready var _casino := $CasinoOverlay
@onready var _pause := $PauseMenu
@onready var _machine := $FurnishedModel.find_child("CasinoInteract", true, false) as Node3D


func _ready() -> void:
	var mirror := $FurnishedModel.find_child(mirror_mesh_name, true, false) as MeshInstance3D
	if mirror != null:
		mirror.layers = MIRROR_LAYER
		mirror.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_collision()
	_build_lights()
	_casino.closed.connect(_casino_closed)
	super._ready()
	_start_stage_dance()


func _start_stage_dance() -> void:
	var model: Node
	if ResourceLoader.exists(DANCER_MODEL, "PackedScene"):
		var packed := load(DANCER_MODEL) as PackedScene
		if packed != null:
			model = packed.instantiate()
	elif FileAccess.file_exists(DANCER_MODEL):
		# A direct project launch can precede the editor's first import.
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if document.append_from_file(DANCER_MODEL, state) == OK:
			model = document.generate_scene(state)
	if model == null:
		push_warning("Could not load Nora in Shpilka.")
		return
	model.name = "Нора"
	$StageDancer.add_child(model)
	var dance := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if dance != null and dance.has_animation(&"StageDance"):
		dance.get_animation(&"StageDance").loop_mode = Animation.LOOP_LINEAR
		dance.play(&"StageDance")


func _process(delta: float) -> void:
	super._process(delta)
	_hint.visible = _near_machine()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and _near_machine():
		get_viewport().set_input_as_handled()
		_open_casino()


func _open_casino() -> void:
	if _casino.open() != OK:
		$Interaction/Hint/Panel/Label.text = "Казино не открылось · E / □ — повторить"
		return
	$Interaction/Hint/Panel/Label.text = "E / □   Казино друзей"
	_hint.hide()
	_pause.input_blocked = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _casino_closed() -> void:
	_pause.input_blocked = false
	_pause.resume_game()


func _near_machine() -> bool:
	if _machine == null:
		return false
	var offset := _player.global_position - _machine.global_position
	return offset.x > -.50 and offset.length_squared() <= INTERACTION_REACH * INTERACTION_REACH


func _build_collision() -> void:
	# Positions are authored in metres, aligned with the Blender export.
	for box: Array in [
		[Vector3(0, -.12, 0), Vector3(10, .24, 8)],
		[Vector3(-.74, -.12, 4.70), Vector3(1.72, .24, 1.46)],
		[Vector3(-5.08, 1.625, 0), Vector3(.16, 3.25, 8.16)],
		[Vector3(5.08, 1.625, 0), Vector3(.16, 3.25, 8.16)],
		[Vector3(0, 1.625, -4.08), Vector3(10.32, 3.25, .16)],
		[Vector3(-3.265, 1.625, 4.08), Vector3(3.47, 3.25, .16)],
		[Vector3(2.525, 1.625, 4.08), Vector3(4.95, 3.25, .16)],
		[Vector3(-1.53, 1.37, 4.72), Vector3(.16, 2.74, 1.45)],
		[Vector3(.05, 1.37, 4.72), Vector3(.16, 2.74, 1.45)],
		[Vector3(-.74, 1.37, 5.43), Vector3(1.71, 2.74, .14)],
		[Vector3(-.74, 2.77, 4.08), Vector3(1.58, .96, .16)],
		[Vector3(0, 3.31, 0), Vector3(10.32, .12, 8.32)],
		[Vector3(-4.52, .12, -.04), Vector3(.88, .24, 4.7)],
		[Vector3(3.55, .54, .92), Vector3(.79, 1.10, 5.20)],
		[Vector3(4.71, .94, 3.29), Vector3(.53, 1.88, .71)],
		[Vector3(-4.59, .93, 2.97), Vector3(.65, 1.86, .68)],
		[Vector3(.08, .40, .10), Vector3(.80, .80, 2.27)],
		[Vector3(-2.51, .40, 2.38), Vector3(1.80, .80, .83)],
		[Vector3(-2.68, .40, -1.97), Vector3(1.68, .80, .83)],
		[Vector3(0, .084, -3.184), Vector3(9.64, .192, 1.62)],
	]:
		var shape := BoxShape3D.new()
		shape.size = box[1]
		_add_shape(shape, box[0])
	# The shallow access ramp fits the two visual VIP risers.
	var ramp := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for x in [-1.55, 1.55]:
		points.append(Vector3(x, -.025, -2.13))
		points.append(Vector3(x, 0, -2.13))
		points.append(Vector3(x, -.025, -2.38))
		points.append(Vector3(x, .18, -2.38))
	ramp.points = points
	_add_shape(ramp, Vector3.ZERO)
	_cylinder(Vector3(-2.74, .0465, .14), 1.50, .093)
	_cylinder(Vector3(-2.74, .1745, .14), 1.31, .349)
	_cylinder(Vector3(-2.74, 1.73, .14), .024, 2.77)
	for i in 8:
		_cylinder(Vector3(2.833, .38, 3.15 - i * .64), .198, .76)
	_cylinder(Vector3(-3.98, .38, 3.48), .198, .76)
	for table_at: Vector3 in [Vector3(-.85,.21,1.70), Vector3(-.95,.21,-1.48), Vector3(-3.72,.21,2.00)]:
		_cylinder(table_at, .241, .423)
	for x in [-3.15, 0.0, 3.15]:
		var booth := BoxShape3D.new()
		booth.size = Vector3(2.4,.8,.83)
		_add_shape(booth, Vector3(x,.58,-3.60))
		_cylinder(Vector3(x,.39,-2.89), .31, .423)


func _add_shape(shape: Shape3D, at: Vector3) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	_collision.add_child(collider)


func _cylinder(at: Vector3, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_add_shape(shape, at)


func _build_lights() -> void:
	for props: Array in [
		[Vector3(.4,3.05,.4), Color(1,.17,.29), 1.10, 7.6],
		[Vector3(-.35,2.55,3.55), Color(1,.40,.18), .60, 5.0],
		[Vector3(-2.85,2.87,.14), Color(1,.11,.44), .93, 4.5],
		[Vector3(-3.71,2.66,-1.35), Color(.58,.13,1), .51, 3.9],
		[Vector3(-4.12,1.87,2.97), Color(.68,.23,1), .26, 2.0],
		[Vector3(3.47,1.50,2.45), Color(1,.09,.19), .76, 3.10],
		[Vector3(3.80,2.38,-.20), Color(1,.24,.14), .77, 3.75],
		[Vector3(2.15,2.62,2.84), Color(1,.45,.16), .46, 3.6],
		[Vector3(2.56,2.61,-1.87), Color(1,.37,.15), .42, 3.5],
		[Vector3(1.13,2.13,3.76), Color(1,.023,.26), .34, 2.0],
		[Vector3(2.80,2.13,3.76), Color(1,.026,.29), .36, 2.0],
	]:
		_omni(props[0], props[1], props[2], props[3])
	for x in [-3.15, 0.0, 3.15]:
		_omni(Vector3(x,2.38,-3.03), Color(1,.29,.12), .56, 2.45)
		_omni(Vector3(x,.71,-2.89), Color(1,.44,.17), .12, .98)
	var spot := SpotLight3D.new()
	spot.position = Vector3(-2.12,3.08,.88)
	spot.light_color = Color(1,.16,.41)
	spot.light_energy = 1.45
	spot.spot_range = 4.45
	spot.spot_angle = 33.0
	spot.shadow_enabled = true
	$ClubLights.add_child(spot)
	spot.look_at(Vector3(-2.74,.35,.14))


func _omni(at: Vector3, color: Color, energy: float, radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.light_specular = .23
	lamp.omni_range = radius
	lamp.omni_attenuation = 1.25
	$ClubLights.add_child(lamp)
