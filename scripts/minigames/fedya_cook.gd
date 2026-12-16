extends Node3D

const Rules := preload("res://scripts/minigames/fedya_rules.gd")
const Hud := preload("res://scripts/minigames/fedya_hud.gd")
const Audio := preload("res://scripts/minigames/fedya_audio.gd")
const Controls := preload("res://scripts/minigames/duel_controls.gd")
const Camp := preload("res://scripts/minigames/fedya_camp.gd")
const Batch := preload("res://scripts/dacha_mesh_batch.gd")
const Preset := preload("res://scripts/dacha_preset.gd")
const Player := preload("res://scripts/dacha_player.gd")

const BENCH := Vector3(-0.74, 0.525, -26.56)
const SEATED := Vector3(-0.83, 0.515, -26.26)
const ARRIVAL_POSITION := Vector3(0.35, 0.11, -24.17)
const COOK_POSITION := Vector3(2.07, 0.07, -24.63)
const APPROACH_RADIUS := 2.6
const INTRO_TIMES := [0.0, 2.75, 5.85]
const INTRO_LINES := [
	["Тёмыч", "Федь, ты живой?"],
	["Федя", "Мясо переверни. Меня потом"],
	["ПолЖ", "Ты крути. Я жар держу"],
]
const INTRO_END := 8.8
const TASTING_REPLIES := {
	"fed": ["Накормили своих", "Вот это шашлык. Несите своим. Один мне оставьте"],
	"salvage": ["Есть что спасти", "Эти — своим. Эти — тому, кто спросит, сколько ещё ждать"],
	"fail_burnt": ["Провал с горелым мясом", "Этой партией теперь можно топить следующую"],
	"fail_raw": ["Провал с сырым мясом", "Это мясо ещё не поняло, что его готовят"],
}

enum Stage { IDLE, INTRO, COOKING, PAUSED, TASTING, RESULTS }

@onready var _player: Player = get_node("../Player")
@onready var _pause_menu: Node = get_node("../PauseMenu")
var _camp := Camp.new()
var _rules := Rules.new()
var _hud: Hud
var _controls: Controls
var _stage := Stage.IDLE
var _quality := Preset.Quality.LOW
var _previous_camera: Camera3D
var _cameras: Array[Camera3D] = []
var _cam_play: Camera3D
var _cam_taste: Camera3D
var _camera_move: Tween
var _fedya: Node3D
var _polzh: Node3D
var _fan: Node3D
var _fedya_motion: Tween
var _cooldown := 0.0
var _intro_time := 0.0
var _intro_shot := 0
static var _intro_seen := false
var _tasting_time := 0.0
var _tasting_reply: Array
var _selected := 0
var _zone := 1
var _tray_slots := 0
var _hint_left := 0.0
var _message := ""
var _message_left := 0.0
var _comment := ""
var _comment_left := 0.0
var _fedya_said := false
var _polzh_said := false
var _hot_for := 0.0
var _cold_for := 0.0
var _flash := ""
var _flash_left := 0.0
var _waiting_for_pad := false
var _hud_update_in := 0.0
var _previous_vsync := DisplayServer.VSYNC_ENABLED
var _owns_vsync := false
var _repeat_direction: Array[int] = [0, 0]
var _repeat_left: Array[float] = [0.0, 0.0]
var _clink: AudioStreamPlayer
var _damper: AudioStreamPlayer
var _crackle: AudioStreamPlayer
var _flare: AudioStreamPlayer
var _sizzle: AudioStreamPlayer3D


func _ready() -> void:
	_quality = Preset.read_quality()
	_hide_old_fire_area()
	_camp.name = "BrickFireArea"
	add_child(_camp)
	_build_table()
	_load_cast()
	_build_cameras()
	_build_interface()
	_build_audio()
	_camp.apply_quality(_quality)


func is_active() -> bool:
	return _stage != Stage.IDLE


func _exit_tree() -> void:
	_restore_vsync()


func apply_quality(quality: int) -> void:
	var change_cast := (quality >= Preset.Quality.HIGH) != (_quality >= Preset.Quality.HIGH)
	_quality = quality
	_camp.apply_quality(quality)
	_set_camera_distances()
	if change_cast:
		_load_cast()


func _hide_old_fire_area() -> void:
	for node in get_node("../Yard").get_children():
		var label := String(node.name)
		if label.begins_with("Очаг ·") or label.begins_with("Скамья-бревно"):
			node.hide()
		elif node is MeshInstance3D and node.position.distance_to(Vector3(3.865, 0.053, -25.014)) < 0.18:
			node.hide()
		elif node is OmniLight3D and label.begins_with("Огонь"):
			node.hide()


func _load_cast() -> void:
	if is_instance_valid(_fedya):
		remove_child(_fedya)
		_fedya.queue_free()
	if is_instance_valid(_polzh):
		remove_child(_polzh)
		_polzh.queue_free()
	_fedya = _actor("funduk", "Fedya", 1.73)
	_pose_fedya(_stage in [Stage.TASTING, Stage.RESULTS], false)
	_polj_at_fire()


func _actor(asset: String, title: String, height_scale: float) -> Node3D:
	var tier := "high" if _quality >= Preset.Quality.HIGH else "low"
	var model := (load("res://assets/dacha/fedya_%s_%s.scn" % [asset, tier]) as PackedScene).instantiate() as Node3D
	model.name = title
	model.scale = Vector3.ONE * height_scale
	add_child(model)
	return model


func _pose_fedya(seated: bool, animate: bool) -> void:
	if _fedya_motion != null:
		_fedya_motion.kill()
	var destination := SEATED if seated else BENCH
	var heading := 0.12 if seated else PI * 0.5
	var animation := _fedya.get_node("AnimationPlayer") as AnimationPlayer
	animation.play(&"Sit" if seated else &"Lie", 0.46 if animate else 0.0)
	animation.advance(0.0)
	if animate:
		_fedya_motion = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		_fedya_motion.tween_property(_fedya, "position", destination, 0.47)
		_fedya_motion.tween_property(_fedya, "rotation:y", heading, 0.47)
	else:
		_fedya.position = destination
		_fedya.rotation = Vector3(0, heading, 0)


func _polj_at_fire() -> void:
	_polzh = _actor("polj", "Polj", 1.76)
	_polzh.position = _camp.to_global(Vector3(1.05, 0.06, -0.12))
	_polzh.rotation.y = PI
	_polzh.get_node("AnimationPlayer").play(&"Idle")
	var skeleton: Skeleton3D = _polzh.find_children("*", "Skeleton3D", true, false)[0]
	var grip := BoneAttachment3D.new()
	grip.bone_name = "RightHand"
	skeleton.add_child(grip)
	_fan = Node3D.new()
	_fan.scale = Vector3.ONE / 1.76
	_fan.rotation = Vector3(0, 0, PI * 0.18)
	grip.add_child(_fan)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#805531")
	wood.roughness = 0.83
	var paddle := Batch.new()
	paddle.rod(Vector3(0, -0.12, 0), Vector3(0, 0.16, 0), 0.011, wood)
	paddle.profile(PackedVector2Array([Vector2(-0.033, 0.10), Vector2(-0.12, 0.20),
		Vector2(-0.096, 0.32), Vector2(0.09, 0.33), Vector2(0.12, 0.21), Vector2(0.035, 0.10)]),
		Vector3.ZERO, 0.008, wood)
	paddle.mount(_fan, "WoodenFan")


func _build_table() -> void:
	var batch := Batch.new()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("#8f8b80")
	steel.metallic = 0.65
	steel.roughness = 0.48
	var ceramic := StandardMaterial3D.new()
	ceramic.albedo_color = Color("#574532")
	ceramic.roughness = 0.68
	var tray := Camp.TABLE + Vector3(0.06, 0.018, 0.03)
	batch.box(tray, Vector3(1.04, 0.018, 0.43), steel)
	for side in [-1, 1]:
		batch.rod(tray + Vector3(-0.51, 0.019, side * 0.211), tray + Vector3(0.51, 0.019, side * 0.211), 0.012, steel)
		batch.rod(tray + Vector3(side * 0.51, 0.019, -0.21), tray + Vector3(side * 0.51, 0.019, 0.21), 0.012, steel)
	batch.oval(Camp.TABLE + Vector3(-0.77, 0.07, 0.03), Vector3(0.32, 0.12, 0.29), ceramic)
	batch.mount(self, "ServingTrayAndMarinade")
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-1.3, 1.65, -25.69)
	lamp.light_color = Color("#ffd097")
	lamp.omni_range = 2.15
	lamp.light_energy = 0.64
	add_child(lamp)


func _build_cameras() -> void:
	_cameras = [
		_camera("GazeboArrival", Vector3(1.11, 1.70, -21.89), Vector3(0.55, 0.78, -25.66), 58.0),
		_camera("FedyaClose", Vector3(-1.57, 1.57, -24.97), Vector3(-1.39, 0.72, -26.56), 40.0),
		_camera("FireAndSkewers", _camp.to_global(Vector3(-0.84, 0.88, 1.03)),
			_camp.to_global(Vector3(0.03, 0.38, -0.06)), 49.0),
	]
	_cam_play = _camera("Cooking", _camp.to_global(Vector3(0.06, 1.94, 1.15)),
		_camp.to_global(Vector3(0, 0.31, 0.01)), 51.0)
	_cam_taste = _camera("Tasting", Vector3(-0.10, 1.65, -24.86), Vector3(-0.92, 0.99, -25.99), 49.0)
	_set_camera_distances()


func _set_camera_distances() -> void:
	var minimal := _quality == Preset.Quality.MINIMAL
	var distance := 19.0 if minimal else 75.0
	for camera in _cameras + [_cam_play, _cam_taste]:
		camera.far = distance
	_cam_play.cull_mask = Camp.COOK_LAYER if minimal else (1 << 20) - 1
	if minimal:
		for name in [&"Беседка · настил", &"Беседка · обвязка настила", &"Беседка · шесть стоек"]:
			var gazebo_part := get_node_or_null("../Yard/" + String(name)) as MeshInstance3D
			if gazebo_part != null:
				gazebo_part.layers |= Camp.COOK_LAYER
		var sunlight := get_node_or_null("../Yard/Солнце • низкий боковой свет") as DirectionalLight3D
		if sunlight != null:
			sunlight.layers |= Camp.COOK_LAYER


func _camera(title: String, at: Vector3, target: Vector3, fov: float) -> Camera3D:
	var camera := Camera3D.new()
	camera.name = title
	camera.near = 0.05
	camera.far = 75.0
	camera.fov = fov
	add_child(camera)
	camera.position = at
	camera.look_at(target)
	return camera


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	layer.name = "FedyaHud"
	layer.layer = 6
	add_child(layer)
	_hud = Hud.new()
	layer.add_child(_hud)
	_hud.again_pressed.connect(_start_cooking)
	_hud.yard_pressed.connect(_close)
	_controls = Controls.new()
	add_child(_controls)
	_controls.disconnected.connect(_on_pad_disconnected)


func _build_audio() -> void:
	_clink = _cue(Audio.clink(), -8.0)
	_damper = _cue(Audio.damper(), -13.0)
	_crackle = _cue(Audio.crackle(), -4.0)
	_flare = _cue(Audio.fire(), -5.0)
	_sizzle = AudioStreamPlayer3D.new()
	_sizzle.position = Camp.ORIGIN + Vector3.UP * 0.24
	_sizzle.stream = Audio.sizzle()
	_sizzle.volume_db = -20.0
	_sizzle.max_distance = 6.0
	add_child(_sizzle)
	_sizzle.play()


func _cue(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var cue := AudioStreamPlayer.new()
	cue.stream = stream
	cue.volume_db = volume
	add_child(cue)
	return cue


func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	match _stage:
		Stage.IDLE:
			if _can_approach():
				_hud.show_prompt()
			else:
				_hud.hide_prompt()
		Stage.INTRO:
			_update_intro(delta)
		Stage.COOKING:
			_update_cooking(delta)
		Stage.TASTING:
			_tasting_time += delta
			if _tasting_time >= 3.7:
				_show_results()
	if _stage != Stage.PAUSED and (is_active() or _player.global_position.distance_squared_to(Camp.ORIGIN) < 121.0):
		_camp.update_fire(delta, _rules, _zone if _stage == Stage.COOKING else -1)


func _can_approach() -> bool:
	var gap := _player.global_position - Camp.ORIGIN
	return (_cooldown <= 0.0 and _player.can_process() and not _player.climbing
		and absf(gap.y) < 0.8 and Vector2(gap.x, gap.z).length() < APPROACH_RADIUS)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	var accept := event.is_action_pressed(&"ui_accept")
	var interact := event.is_action_pressed(&"interact")
	var escape: bool = event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE
	var pause: bool = escape or event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")
	match _stage:
		Stage.IDLE:
			if not interact or not _can_approach():
				return
			_start_intro()
		Stage.INTRO:
			if not (accept or interact) or not _intro_seen or _intro_time < 0.45:
				return
			_start_cooking()
		Stage.COOKING:
			if pause:
				_set_paused(true)
			else:
				_cook_input(event)
				return
		Stage.PAUSED:
			if pause:
				_waiting_for_pad = false
				_set_paused(false)
			elif accept:
				_close()
			else:
				return
		Stage.RESULTS:
			if not event.is_action_pressed(&"ui_cancel"):
				return
			_close()
		_:
			return
	get_viewport().set_input_as_handled()


func _cook_input(event: InputEvent) -> void:
	if _selected < 0 or not event.is_pressed():
		return
	var keyboard := event is InputEventKey
	var first_pad := event is InputEventJoypadButton and _controls.slot_for(event) == 0
	if not keyboard and not first_pad:
		return
	var code: int = event.physical_keycode if keyboard else event.button_index
	var skewer := _camp.skewers[_selected]
	if code == (KEY_E if keyboard else JOY_BUTTON_X):
		if not skewer.is_busy() and _rules.flip(_selected):
			skewer.turn()
			_clink.play()
	elif code == (KEY_SPACE if keyboard else JOY_BUTTON_A):
		if not skewer.is_busy():
			_take_selected()
	else:
		return
	get_viewport().set_input_as_handled()


func _start_intro() -> void:
	_stage = Stage.INTRO
	_use_minimal_frame_pacing()
	_previous_camera = get_viewport().get_camera_3d()
	_pause_menu.input_blocked = true
	var chapter_hint := get_node_or_null("../Controls") as CanvasLayer
	if chapter_hint != null:
		chapter_hint.hide()
	_player.velocity = Vector3.ZERO
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_player.global_position = ARRIVAL_POSITION
	_player.visual.rotation.y = PI * -0.80
	_player.animations.play(&"Idle")
	_player.animations.advance(0.0)
	_player.reset_physics_interpolation()
	_polzh.hide()
	_intro_time = 0.0
	_intro_shot = 0
	_show_intro_shot(0)


func _show_intro_shot(index: int) -> void:
	_cameras[index].make_current()
	var line: Array = INTRO_LINES[index]
	_hud.show_intro(line[0], "«%s»" % line[1], _roles_text(), _intro_seen)
	if index == 1:
		_fedya_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_fedya_motion.tween_property(_fedya, "rotation:x", 0.11, 0.38)
		_fedya_motion.tween_interval(1.05)
		_fedya_motion.tween_property(_fedya, "rotation:x", 0.0, 0.50)
	elif index == 2:
		_stage_at_fire()


func _stage_at_fire() -> void:
	_player.global_position = COOK_POSITION
	_player.visual.rotation.y = PI * -0.86
	_player.reset_physics_interpolation()
	_polzh.show()


func _update_intro(delta: float) -> void:
	_intro_time += delta
	if _intro_time >= INTRO_END:
		_intro_seen = true
		_start_cooking()
	elif _intro_shot < _cameras.size() - 1 and _intro_time >= INTRO_TIMES[_intro_shot + 1]:
		_intro_shot += 1
		_show_intro_shot(_intro_shot)


func _start_cooking() -> void:
	_stage = Stage.COOKING
	_rules.start()
	_pose_fedya(false, false)
	_selected = 0
	_zone = 1
	_tray_slots = 0
	_hint_left = 8.0
	_message = ""
	_message_left = 0.0
	_comment = ""
	_comment_left = 0.0
	_flash = ""
	_flash_left = 0.0
	_fedya_said = false
	_polzh_said = false
	_hot_for = 0.0
	_cold_for = 0.0
	_waiting_for_pad = false
	_hud_update_in = 0.0
	_repeat_direction.fill(0)
	for i in Rules.SKEWER_COUNT:
		_camp.skewers[i].reset(_camp.slots[i], i < Rules.FIRST_BATCH)
	_stage_at_fire()
	_cam_play.make_current()
	_hud.show_round_layer()
	_hud.set_roles(_roles_text())
	_refresh_round()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _update_cooking(delta: float) -> void:
	var move0 := _repeat_step(0, _controls.horizontal(0, KEY_A, KEY_D), delta)
	var move1 := _repeat_step(1, _controls.horizontal(1, KEY_LEFT, KEY_RIGHT), delta)
	if move0 != 0:
		_selected = _rules.next_selectable(_selected, move0)
		_damper.play()
	if move1 != 0:
		_zone = posmod(_zone + move1, Rules.ZONE_COUNT)
		_damper.play()
	var fan := _intensity(KEY_UP, JOY_AXIS_TRIGGER_RIGHT)
	var vent := _intensity(KEY_DOWN, JOY_AXIS_TRIGGER_LEFT)
	_rules.step(delta, _zone, fan, vent)
	_fan.rotation.x = move_toward(_fan.rotation.x, (fan - vent) * sin(_rules.elapsed() * 12.0) * 0.65, delta * 6.0)
	_hint_left = maxf(0.0, _hint_left - delta)
	_message_left = maxf(0.0, _message_left - delta)
	_comment_left = maxf(0.0, _comment_left - delta)
	_flash_left = maxf(0.0, _flash_left - delta)
	_handle_events()
	_update_comments(delta)
	_hud_update_in -= delta
	if _hud_update_in <= 0.0:
		_hud_update_in = 0.05
		_refresh_round()
	_sizzle.volume_db = lerpf(-31.0, -13.0, _rules.sizzle_level())
	if _rules.finished:
		_refresh_round()
		_start_tasting()


func _repeat_step(slot: int, axis: float, delta: float) -> int:
	if absf(axis) < 0.5:
		_repeat_direction[slot] = 0
		return 0
	var direction := 1 if axis > 0 else -1
	if _repeat_direction[slot] != direction:
		_repeat_direction[slot] = direction
		_repeat_left[slot] = 0.30
		return direction
	_repeat_left[slot] -= delta
	if _repeat_left[slot] > 0.0:
		return 0
	_repeat_left[slot] = 0.13
	return direction


func _intensity(key: Key, axis: JoyAxis) -> float:
	if Input.is_physical_key_pressed(key):
		return 1.0
	var pad := _controls.device(1)
	return clampf(Input.get_joy_axis(pad, axis), 0.0, 1.0) if pad >= 0 else 0.0


func _roles_text() -> String:
	var cook := "Тёмыч · Стик / □ / ✕" if _controls.has_pad(0) else "Тёмыч · A/D / E / Пробел"
	var heat := "ПолЖ · Стик / R2 / L2" if _controls.has_pad(1) else "ПолЖ · ←/→ / ↑ / ↓"
	return cook + "         " + heat


func _refresh_round() -> void:
	for i in Rules.SKEWER_COUNT:
		var skewer := _camp.skewers[i]
		var item := _rules.skewers[i]
		skewer.select(i == _selected and item.on_grill)
		skewer.set_cook(item.sides[0], item.sides[1])
	var tip := "Выбери шампур, переверни, сними готовый    ·    Выбери зону, раздуй или сбавь жар"
	var message := _message if _message_left > 0.0 else (tip if _hint_left > 0.0 else "")
	_hud.update_round(_rules, _selected, _zone, _hint_left, message,
		_comment if _comment_left > 0.0 else "", _flash if _flash_left > 0.0 else "")


func _take_selected() -> void:
	var index := _selected
	var label := _rules.take(index)
	if label.is_empty():
		return
	_clink.play()
	_message = label
	_message_left = 1.3
	_place_on_tray(index, 0.60)
	_selected = _rules.next_selectable(index, 1)


func _place_on_tray(index: int, duration: float) -> void:
	var skewer := _camp.skewers[index]
	var target := Camp.TABLE + Vector3(0.052, 0.058 + 0.096 * floori(_tray_slots / 3.0),
		0.02 + (_tray_slots % 3 - 1) * 0.131)
	if duration == 0.0:
		skewer.global_position = target
		skewer.rotation.y = PI
	else:
		skewer.move_between(skewer.global_position, target, duration, PI)
	_tray_slots += 1


func _handle_events() -> void:
	for event in _rules.events:
		match event["type"]:
			"second_batch":
				_message = "Вторая тройка над углями"
				_message_left = 1.7
				for i in range(Rules.FIRST_BATCH, Rules.SKEWER_COUNT):
					_camp.skewers[i].move_between(COOK_POSITION + Vector3(0, 0.77, -0.08 * (i - 3)),
						_camp.to_global(_camp.slots[i]), 0.42, 0.0)
				if _selected < 0:
					_selected = _rules.next_selectable(-1, 1)
			"flash_warning":
				var zone: int = event["zone"]
				_crackle.play()
				_camp.warn(zone)
				_flash = "Треск углей · %s" % Rules.ZONE_NAMES[zone]
				_flash_left = 1.0
			"flash":
				_flare.play()
				_flash = "Жир вспыхнул!"
				_flash_left = 1.6
				if not _polzh_said:
					_polj_said_at(int(event["zone"]))
			"fizzle":
				_flash = "Жар сброшен"
				_flash_left = 1.1


func _polj_said_at(zone: int) -> void:
	_polzh_said = true
	_message = "ПолЖ · «%s»" % ["Слева разошлось!", "Жир вспыхнул!", "Справа разошлось!"][zone]
	_message_left = 2.1


func _update_comments(delta: float) -> void:
	if _fedya_said:
		return
	_hot_for = _hot_for + delta if _rules.zones.any(func(zone): return zone.heat > 84.0) else 0.0
	_cold_for = _cold_for + delta if _rules.zones.any(func(zone): return zone.heat < 32.0) else 0.0
	if _hot_for > 1.8:
		_comment = "Федя · «Я отсюда вижу, как оно чернеет»"
	elif _cold_for > 5.0:
		_comment = "Федя · «Это угли или вы мясу рот греете?»"
	else:
		return
	_fedya_said = true
	_comment_left = 3.3


func _start_tasting() -> void:
	_stage = Stage.TASTING
	_tasting_time = 0.0
	_tasting_reply = TASTING_REPLIES[_rules.outcome()]
	_sizzle.volume_db = -21.0
	_fan.rotation.x = 0.0
	for i in Rules.SKEWER_COUNT:
		if _rules.skewers[i].on_grill:
			_place_on_tray(i, 0.60)
		_camp.skewers[i].select(false)
	_pose_fedya(true, true)
	var rest := _cam_taste.transform
	_cam_taste.transform = _cam_play.transform
	_cam_taste.make_current()
	_camera_move = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_camera_move.tween_property(_cam_taste, "transform", rest, 0.83)
	_hud.show_intro("Федя", "«%s»" % _tasting_reply[1], "", false)


func _show_results() -> void:
	_stage = Stage.RESULTS
	var tally := _rules.results()
	var totals := "Готово %d из %d · Сырых %d · Подгорело %d" % [
		tally.success, Rules.SKEWER_COUNT, tally.raw, tally.burnt]
	_hud.show_results(_tasting_reply[0], totals, "Федя · «%s»" % _tasting_reply[1])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_pad_disconnected() -> void:
	if _stage == Stage.COOKING:
		_waiting_for_pad = true
		_set_paused(true)


func _set_paused(paused: bool) -> void:
	_stage = Stage.PAUSED if paused else Stage.COOKING
	_hud.show_pause(paused, _waiting_for_pad)
	if paused:
		_sizzle.volume_db = -32.0
	else:
		_hud.set_roles(_roles_text())
		_repeat_direction.fill(0)


func _close() -> void:
	_stage = Stage.IDLE
	_restore_vsync()
	_cooldown = 1.0
	_hud.reset()
	_pose_fedya(false, false)
	_sizzle.volume_db = -20.0
	for i in Rules.SKEWER_COUNT:
		_camp.skewers[i].reset(_camp.slots[i], i < Rules.FIRST_BATCH)
	_player.global_position = Camp.EXIT
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	_pause_menu.input_blocked = false
	var chapter_hint := get_node_or_null("../Controls") as CanvasLayer
	if chapter_hint != null:
		chapter_hint.show()
	if is_instance_valid(_previous_camera):
		_previous_camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _use_minimal_frame_pacing() -> void:
	if (_quality != Preset.Quality.MINIMAL or DisplayServer.get_name() == "headless"
			or RenderingServer.get_current_rendering_method() != "gl_compatibility"):
		return
	# The Dacha preset already caps the frame rate at 60. The fullscreen
	# OpenGL swap interval can halve it on Iris Xe after a single missed frame.
	_previous_vsync = DisplayServer.window_get_vsync_mode()
	_owns_vsync = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


func _restore_vsync() -> void:
	if _owns_vsync:
		DisplayServer.window_set_vsync_mode(_previous_vsync)
		_owns_vsync = false
