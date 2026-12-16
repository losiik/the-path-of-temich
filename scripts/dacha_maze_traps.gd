extends Node3D

signal sprung(at: Vector3)
signal gena_sprung(at: Vector3)

const Batch := preload("res://scripts/dacha_mesh_batch.gd")
const Catacombs := preload("res://scripts/dacha_catacombs.gd")
const Maze := preload("res://scripts/dacha_maze.gd")
const Player := preload("res://scripts/dacha_player.gd")
const TRAP_CELLS := [
	Vector2i(0, 2), Vector2i(4, 2), Vector2i(0, 4), Vector2i(4, 4),
	Vector2i(0, 7), Vector2i(4, 8), Vector2i(0, 10), Vector2i(4, 10),
]
const AREA_WIDTH := 336.0
const TARGET_RADIUS := 0.092
const HIT_COUNT := 3

class Trap:
	var position: Vector3
	var jaw_open: MeshInstance3D
	var jaw_closed: MeshInstance3D
	var armed := true

var enabled := true
var _player: Player
var _gena: Node3D
var _traps: Array[Trap] = []
var _held: Trap
var _panel: Panel
var _instruction: Label
var _zone: ColorRect
var _cursor: ColorRect
var _phase := 0.0
var _goal := 0.5
var _progress := 0
var _miss := 0.0
var _rust := Catacombs._stone("716052")
var _steel := Catacombs._stone("8d8377")


func setup(maze: Maze, body: Player, guard: Node3D) -> void:
	_player = body
	_gena = guard
	_steel.metallic = 0.45
	for cell: Vector2i in TRAP_CELLS:
		var offset := 0.38 if (cell.x == 0) == (cell.y == 2) else -0.38
		_build_trap(maze.center(cell) + Vector3(offset, 0.035, 0.27))
	_build_ui()


func is_trapped() -> bool:
	return _held != null


func check_gena(running: bool) -> void:
	if not enabled:
		return
	var trigger_radius := 0.46 if running else 0.33
	for trap in _traps:
		if trap.armed and _gena.global_position.distance_squared_to(trap.position) < trigger_radius * trigger_radius:
			_arm(trap, false)
			gena_sprung.emit(trap.position)
			return


func cancel() -> void:
	if not is_trapped():
		return
	_held = null
	_panel.hide()
	_player.release_from_trap()


func reset() -> void:
	cancel()
	enabled = true
	for trap in _traps:
		_arm(trap, true)


func attempt_release() -> void:
	if not is_trapped():
		return
	if absf(_cursor_position() - _goal) <= TARGET_RADIUS:
		_progress += 1
		_miss = 0.0
		if _progress >= HIT_COUNT:
			cancel()
			return
		_pick_goal()
	else:
		_progress = maxi(0, _progress - 1)
		_miss = 0.36
	_update_ui()


func _physics_process(delta: float) -> void:
	if not enabled or not _player.can_process():
		return
	if is_trapped():
		_phase += delta * (0.79 + _progress * 0.09)
		_miss = maxf(0.0, _miss - delta)
		_update_ui()
		return
	if _player.climbing or absf(_player.global_position.y - Maze.CHECKPOINT.y) > 0.21:
		return
	for trap in _traps:
		var distance := _player.global_position.distance_squared_to(trap.position)
		if (not trap.armed and distance > 0.92 * 0.92
				and _gena.global_position.distance_squared_to(trap.position) > 0.92 * 0.92):
			_arm(trap, true)
		if trap.armed and distance < 0.32 * 0.32:
			_spring(trap)
			return


func _spring(trap: Trap) -> void:
	_arm(trap, false)
	_held = trap
	_player.kneel_in_trap(trap.position)
	_phase = 0.0
	_progress = 0
	_miss = 0.0
	_goal = 0.5
	_pick_goal()
	_update_ui()
	_panel.show()
	sprung.emit(trap.position)


func _arm(trap: Trap, armed: bool) -> void:
	trap.armed = armed
	trap.jaw_open.visible = armed
	trap.jaw_closed.visible = not armed


func _pick_goal() -> void:
	_goal = randf_range(0.18, 0.39) if _goal >= 0.5 else randf_range(0.61, 0.82)


func _cursor_position() -> float:
	return 1.0 - absf(fposmod(_phase, 2.0) - 1.0)


func _update_ui() -> void:
	_cursor.position.x = 20.0 + _cursor_position() * AREA_WIDTH - _cursor.size.x / 2.0
	_zone.position.x = 20.0 + (_goal - TARGET_RADIUS) * AREA_WIDTH
	_instruction.text = ("Слишком рано или поздно" if _miss > 0.0
		else "□ / E   Попади в светлую зону   %d/%d" % [_progress, HIT_COUNT])


func _build_ui() -> void:
	var overlay := CanvasLayer.new()
	add_child(overlay)
	_panel = Panel.new()
	overlay.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.offset_left = -188.0
	_panel.offset_right = 188.0
	_panel.offset_top = -126.0
	_panel.offset_bottom = -37.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color("201a16ef")
	style.border_color = Color("97744e")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_instruction = Label.new()
	_instruction.position = Vector2(20, 7)
	_instruction.size.x = AREA_WIDTH
	_instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_instruction.add_theme_color_override("font_color", Color("f6dfc3"))
	_panel.add_child(_instruction)
	_bar(Color("54423a"), Vector2(20, 46), Vector2(AREA_WIDTH, 19))
	_zone = _bar(Color("dcb36e"), Vector2(20, 46), Vector2(AREA_WIDTH * TARGET_RADIUS * 2.0, 19))
	_cursor = _bar(Color("fff4df"), Vector2(20, 41), Vector2(6, 29))
	_panel.hide()


func _bar(color: Color, at: Vector2, dimensions: Vector2) -> ColorRect:
	var bar := ColorRect.new()
	bar.color = color
	bar.position = at
	bar.size = dimensions
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(bar)
	return bar


func _build_trap(at: Vector3) -> void:
	var trap := Trap.new()
	trap.position = at
	var base := Batch.new()
	base.box(at, Vector3(0.49, 0.037, 0.13), _rust)
	base.oval(at + Vector3.UP * 0.025, Vector3(0.17, 0.028, 0.20), _steel)
	_mount(base, "TrapBase")
	trap.jaw_open = _build_jaws(at, false)
	trap.jaw_closed = _build_jaws(at, true)
	_traps.append(trap)
	_arm(trap, true)


func _build_jaws(at: Vector3, closed: bool) -> MeshInstance3D:
	var batch := Batch.new()
	for side in [-1, 1]:
		for i in 7:
			var start := _arc(at, i, side, closed)
			var end := _arc(at, i + 1, side, closed)
			batch.rod(start, end, 0.025, _rust)
			if i in [1, 2, 3, 4, 5]:
				batch.rod(start, start + Vector3(0, 0.029, -side * 0.036), 0.012, _steel)
	return _mount(batch, "ClosedJaws" if closed else "OpenJaws")


func _arc(at: Vector3, index: int, side: int, closed: bool) -> Vector3:
	var angle := PI * index / 7.0
	return at + Vector3(cos(angle) * 0.247, 0.025 + sin(angle) * (0.216 if closed else 0.0),
		sin(angle) * side * (0.041 if closed else 0.223))


func _mount(batch: Batch, title: String) -> MeshInstance3D:
	var mesh := batch.mount(self, title)
	mesh.layers = Catacombs.LIGHT_LAYER
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh
