extends Node3D

const CELLS := preload("res://assets/dacha/rescue/misha_intro_cells.res")
const POWER := preload("res://assets/dacha/rescue/misha_intro_power.res")
const KEY := preload("res://assets/dacha/rescue/misha_intro_key.res")
const SHOT_HOLD := 1.0

@onready var workshop: Node3D = get_parent()
var _shown := false
var _camera: Camera3D
var _audio: AudioStreamPlayer
var _caption: Label
var _camera_motion: Tween


func _ready() -> void:
	_camera = Camera3D.new()
	_camera.name = "IntroCamera"
	_camera.fov = 63.0
	_camera.near = 0.045
	add_child(_camera)
	_audio = AudioStreamPlayer.new()
	add_child(_audio)
	var overlay := CanvasLayer.new()
	add_child(overlay)
	_caption = Label.new()
	overlay.add_child(_caption)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_caption.offset_top = -126
	_caption.offset_bottom = -63
	_caption.offset_left = 48
	_caption.offset_right = -48
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_size_override("font_size", 23)
	_caption.add_theme_color_override("font_color", Color("fff0d4"))
	_caption.add_theme_color_override("font_outline_color", Color("1a140f"))
	_caption.add_theme_constant_override("outline_size", 8)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.hide()


func observe_landing() -> void:
	if _shown:
		return
	var player: CharacterBody3D = workshop.player
	if (player.can_process() and not player.climbing and player.is_on_floor()
			and absf(player.global_position.y - workshop.Layout.LOWER_FLOOR) < 0.16):
		play_once()


func play_once() -> void:
	if _shown:
		return
	_shown = true
	var player: CharacterBody3D = workshop.player
	var hunt: Node3D = workshop.hunt
	player.velocity = Vector3.ZERO
	player.process_mode = Node.PROCESS_MODE_DISABLED
	hunt.set_physics_process(false)
	hunt._hud.hide()
	workshop.rescue.suspend_voice(true)
	_camera.environment = workshop._environment

	var cages := Vector3(9.86, -2.38, -2.30)
	_shot(Vector3(9.68, -1.87, -0.91), cages, CELLS.get_length(), 0.11)
	_say(CELLS, "Пожалуйста, спаси нас! У клеток электрические замки.")
	await _audio.finished
	await _hold_shot()

	var per_generator := POWER.get_length() / 3.0
	_say(POWER, "Сначала заведи три генератора, чтобы подать питание.")
	for i in 3:
		_shot(hunt.power.patrol_point(i, Vector3(-0.74, 1.51, 1.40)),
			hunt.power.generator_focus(i), per_generator, 0.08)
		if i < 2:
			await get_tree().create_timer(per_generator, false).timeout
	if _audio.playing:
		await _audio.finished
	await _hold_shot()

	hunt._gena.rotation.y = PI
	hunt._gena.reset_physics_interpolation()
	hunt._follow_model()
	var gena: Vector3 = hunt._gena.global_position
	_shot(gena + Vector3(-0.62, 1.20, -1.70), gena + Vector3.UP * 1.10,
		KEY.get_length(), 0.20)
	_say(KEY, "Потом забери у Гены ключ. Без него двери не откроются.")
	await _audio.finished

	_caption.hide()
	workshop.camera.make_current()
	workshop.rescue.suspend_voice(false)
	hunt.set_physics_process(true)
	player.process_mode = Node.PROCESS_MODE_INHERIT


func _hold_shot() -> void:
	_caption.hide()
	_camera_motion.kill()
	await get_tree().create_timer(SHOT_HOLD, false).timeout


func _say(clip: AudioStream, subtitle: String) -> void:
	_caption.text = subtitle
	_caption.show()
	_audio.stream = clip
	_audio.play()


func _shot(from: Vector3, to: Vector3, duration: float, push: float) -> void:
	if _camera_motion != null:
		_camera_motion.kill()
	_camera.global_position = from
	_camera.look_at(to)
	_camera.reset_physics_interpolation()
	_camera.make_current()
	_camera_motion = create_tween().set_trans(Tween.TRANS_SINE)
	_camera_motion.tween_property(_camera, "global_position", from.move_toward(to, push), duration)
