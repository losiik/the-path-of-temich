extends Node3D

signal all_children_escaped

const Batch := preload("res://scripts/dacha_mesh_batch.gd")
const Tools := preload("res://scripts/dacha_tool_racks.gd")
const Child := preload("res://scripts/dacha_rescued_child.gd")
const Layout := preload("res://scripts/dacha_workshop_layout.gd")
const Catacombs := preload("res://scripts/dacha_catacombs.gd")
const NO_TARGET := -1
const HELP := [
	[
		["Помогите, пожалуйста! Мы здесь!", preload("res://assets/dacha/rescue/anya_help_1.res")],
		["Пожалуйста, откройте дверь, ключ у Гены!", preload("res://assets/dacha/rescue/anya_help_2.res")],
	],
	[
		["Эй, вы нас слышите? Помогите!", preload("res://assets/dacha/rescue/misha_help_1.res")],
		["Пожалуйста, выпустите нас отсюда!", preload("res://assets/dacha/rescue/misha_help_2.res")],
	],
]
const THANKS := [
	["Спасибо! Моё очко больше не будет тревожить кулак Гены. Я побегу наверх!",
		preload("res://assets/dacha/rescue/anya_thanks.res")],
	["Гена нас уже лет пять трахал. Чуть что — бил. Спасибо, что спас нас!",
		preload("res://assets/dacha/rescue/misha_thanks.res")],
]

class Cell:
	var gate: Node3D
	var blocker: CollisionShape3D
	var latch: Vector3
	var child: Child
	var tries := 0
	var opened := false
	var escaped := false

var has_key := false
var _cells: Array[Cell] = []
var _speaker: AudioStreamPlayer3D
var _caption: Label
var _voice_source: Child
var _speaking_thanks := false
var _voice_delay := 1.15
var _next_child := 0
var _escape_count := 0
var _complete := false
var _iron := Tools._finish("3d3b31", 0.39)
var _rust := Tools._finish("73543b", 0.20)
var _straw := Tools._finish("6f6547")

@onready var workshop: Node3D = get_parent()
@onready var player: CharacterBody3D = get_node("../../Player")
@onready var house: Node3D = get_node("../../House")


func _ready() -> void:
	for i in Layout.CELL_CENTERS.size():
		_build_cell(i)
	_speaker = AudioStreamPlayer3D.new()
	_speaker.unit_size = 5.0
	_speaker.max_distance = 20.0
	_speaker.volume_db = 1.0
	add_child(_speaker)
	_speaker.finished.connect(_clear_voice)
	var overlay := CanvasLayer.new()
	add_child(overlay)
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_size_override("font_size", 22)
	_caption.add_theme_color_override("font_color", Color("fff0d4"))
	_caption.add_theme_color_override("font_outline_color", Color("1a140f"))
	_caption.add_theme_constant_override("outline_size", 8)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_caption.position.y = -159.0
	_caption.set_offset(SIDE_TOP, -159.0)
	_caption.set_offset(SIDE_BOTTOM, -123.0)
	_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.hide()
	overlay.add_child(_caption)


func target() -> int:
	if not player.can_process() or player.climbing or absf(player.global_position.y - Layout.LOWER_FLOOR) > 0.31:
		return NO_TARGET
	for i in _cells.size():
		if not _cells[i].opened and _in_reach(_cells[i].latch, 1.10):
			return i
	return NO_TARGET


func action_text(_which: int) -> String:
	return "Открыть клетку" if has_key else "Заперто · Ключ у Гены"


func interact(which: int) -> void:
	if which < 0 or which >= _cells.size() or not has_key or _cells[which].opened:
		return
	var cell := _cells[which]
	cell.opened = true
	cell.blocker.set_deferred("disabled", true)
	cell.child.free_chain()
	var swing := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	swing.tween_property(cell.gate, "rotation:y", 1.54, 0.54)
	_escape_count += 1
	await swing.finished
	_rescue(which)


func escape_in_progress() -> bool:
	return _escape_count > 0


func suspend_voice(suspended: bool) -> void:
	_speaker.stream_paused = suspended
	process_mode = Node.PROCESS_MODE_DISABLED if suspended else Node.PROCESS_MODE_INHERIT
	if suspended:
		_caption.hide()


func _in_reach(point: Vector3, limit: float) -> bool:
	var delta := point - player.global_position
	delta.y = 0.0
	var distance := delta.length()
	return distance <= limit and (distance < 0.38 or (-player.camera_yaw.global_basis.z).dot(delta / distance) >= 0.24)


func _process(delta: float) -> void:
	if _complete:
		return
	if is_instance_valid(_voice_source):
		_speaker.global_position = _voice_source.global_position + Vector3.UP
	if player.global_position.y > -0.6:
		_caption.visible = _speaking_thanks and _speaker.playing
		return
	if _speaker.playing:
		_caption.show()
		return
	_voice_delay -= delta
	if _voice_delay > 0.0 or _escape_count > 0:
		return
	for offset in _cells.size():
		var i := (_next_child + offset) % _cells.size()
		var cell := _cells[i]
		if cell.opened:
			continue
		var lines: Array = HELP[i]
		_speak(cell.child, lines[cell.tries % lines.size()])
		cell.tries += 1
		_next_child = (i + 1) % _cells.size()
		_voice_delay = 4.7
		return


func _speak(child: Child, line: Array, thanks := false) -> void:
	_voice_source = child
	_speaking_thanks = thanks
	_speaker.global_position = child.global_position + Vector3.UP
	_speaker.stream = line[1]
	_speaker.play()
	_caption.text = line[0]
	var half_width := minf(500.0, get_viewport().get_visible_rect().size.x * 0.45)
	_caption.set_offset(SIDE_LEFT, -half_width)
	_caption.set_offset(SIDE_RIGHT, half_width)
	_caption.show()


func _clear_voice() -> void:
	_voice_source = null
	_speaking_thanks = false
	_caption.hide()


func _rescue(index: int) -> void:
	var cell := _cells[index]
	var child := cell.child
	while _speaking_thanks and _speaker.playing:
		await _speaker.finished
	_speak(child, THANKS[index], true)
	await _speaker.finished
	var floor_y := Layout.LOWER_FLOOR + 0.022
	var start_x: float = Layout.CELL_CENTERS[index]
	await child.move_along([
		Vector3(start_x, floor_y, Layout.HOLDING_AISLE_Z),
		Vector3(7.43, floor_y, Layout.HOLDING_AISLE_Z),
		Vector3(6.88, floor_y, -1.58),
		Vector3(5.175, floor_y, -1.73),
		Layout.LADDER_BOTTOM,
	], 2.38)
	await workshop.ensure_hatch_open()
	var foot := Vector3(Layout.LADDER_BOTTOM.x, floor_y, Layout.LADDER_RUNG_Z)
	await child.move_along([foot], 1.27)
	await child.move_along([Vector3(foot.x, Layout.LADDER_TOP.y, foot.z)], 1.37, Child.Motion.CLIMBING)
	for piece in child.find_children("*", "MeshInstance3D", true, false):
		piece.layers = 1
	await child.move_along([Layout.LADDER_TOP, Vector3(5.06, Layout.LADDER_TOP.y, -4.51)], 2.24)
	await _open_exit_door()
	await child.move_along([
		Vector3(5.06, Layout.LADDER_TOP.y, -3.64),
		Vector3(5.71, 0.0, -2.80),
		Vector3(6.65, 0.0, -1.63),
	], 2.6)
	child.queue_free()
	cell.escaped = true
	_escape_count -= 1
	if _cells.all(func(c: Cell): return c.escaped):
		_complete = true
		all_children_escaped.emit()
		_caption.text = "Оба ребёнка выбрались наружу"
		_caption.show()
		await get_tree().create_timer(2.5, false).timeout
		_caption.hide()


func _open_exit_door() -> void:
	var door := house.get_node("Store")
	if not door._open:
		door.open_angle_degrees = 90.0
		door.toggle()
	var remaining := 1.17
	while door.is_physics_processing() and remaining > 0.0:
		await get_tree().physics_frame
		remaining -= get_physics_process_delta_time()


func _build_cell(index: int) -> void:
	var cell := Cell.new()
	var x: float = Layout.CELL_CENTERS[index]
	var z := Layout.CELL_FRONT_Z
	var y := Layout.LOWER_FLOOR
	const HALF := 0.67
	const HEIGHT := 1.84
	var cage := StaticBody3D.new()
	cage.name = "IronCell" + str(index + 1)
	cage.collision_mask = 0
	add_child(cage)
	var frame := Batch.new()
	for side: int in [-1, 1]:
		var edge := x + side * HALF
		for i in 7:
			var start := Vector3(edge, y, z - i * 0.18)
			frame.rod(start, start + Vector3.UP * HEIGHT, 0.022 if i != 0 else 0.04, _iron)
		for height in [0.16, 1.06, HEIGHT]:
			frame.box(Vector3(edge, y + height, z - 0.59), Vector3(0.055, 0.048, 1.22), _iron)
		_collider(cage, Vector3(edge, y + 0.91, z - 0.60), Vector3(0.085, 1.84, 1.21))
	frame.box(Vector3(x, y + HEIGHT, z), Vector3(1.43, 0.09, 0.1), _iron)
	frame.box(Vector3(x, y + 0.035, z), Vector3(1.40, 0.068, 0.085), _rust)
	_collider(cage, Vector3(x, y + HEIGHT + 0.08, z), Vector3(1.43, 0.2, 0.105))
	frame.box(Vector3(x, y + 0.048, z - 0.94), Vector3(0.53, 0.077, 0.35), _straw, Vector3(0, 0.14, 0))
	for i in 12:
		var scrap := Vector3(x - 0.28 + i * 0.047, y + 0.091, z - 0.98 + (i % 3) * 0.065)
		frame.rod(scrap, scrap + Vector3(0.072, 0.014, 0.115), 0.007, _rust)
	_mount(frame, cage, "CageBars")
	var hinge := Node3D.new()
	hinge.position = Vector3(x - HALF + 0.035, y, z + 0.019)
	cage.add_child(hinge)
	cell.gate = hinge
	cell.latch = Vector3(x + 0.41, y + 0.91, z + 0.10)
	var gate := Batch.new()
	for i in 8:
		var start := Vector3(0.035 + i * 0.168, 0.06, 0)
		gate.rod(start, start + Vector3.UP * 1.72, 0.024 if i in [0, 7] else 0.017, _iron)
	for height in [0.08, 0.91, 1.77]:
		gate.box(Vector3(0.627, height, 0), Vector3(1.24, 0.063, 0.06), _iron)
	gate.box(Vector3(1.11, 0.91, 0.041), Vector3(0.158, 0.215, 0.071), _rust)
	gate.box(Vector3(1.11, 0.925, 0.081), Vector3(0.024, 0.066, 0.02), _iron)
	_mount(gate, hinge, "LockedGate")
	cell.blocker = _collider(cage, Vector3(x, y + 0.907, z), Vector3(1.34, 1.79, 0.084))
	var child := Child.new()
	child.name = "Anya" if index == 0 else "Misha"
	child.position = Vector3(x, y + 0.02, z - 0.74)
	add_child(child)
	child.build(index)
	cell.child = child
	_cells.append(cell)


func _mount(batch: Batch, parent: Node3D, title: String) -> MeshInstance3D:
	var mesh := batch.mount(parent, title)
	mesh.layers = Catacombs.LIGHT_LAYER
	return mesh


func _collider(body: StaticBody3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	collider.shape = bounds
	collider.position = at
	body.add_child(collider)
	return collider
