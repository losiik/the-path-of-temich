extends Control

const Round := preload("res://scripts/casino_round.gd")
const Fire := preload("res://scripts/casino_fire.gd")
const PHOTO_SHADER := preload("res://scenes/ui/casino_tile.gdshader")
const ACCELERATION := .16
const DECELERATION := .42
const TILES_PER_SECOND := 8.0
const PORTRAIT_RIM := Color("ae874a")
const DIANA_RIM := Color("ffd678")

var _faces: Array[Texture2D]
var _diana: Texture2D
var _viewport := Control.new()
var _strip := Control.new()
var _fire := Fire.new()
var _tiles: Array[TextureRect] = []
var _tile_fires: Array[Control] = []
var _shown := PackedInt32Array([0, 0, 0])
var _tile_symbols := PackedInt32Array([0, 0, 0, 0])
var _sequence := PackedInt32Array()
var _tile_height := 0.0
var _fraction := 0.0
var _duration := 0.0
var _speed := 0.0
var _steps := 0
var _last_step := -1
var _winners := PackedByteArray()


func configure(index: int, faces: Array[Texture2D], diana: Texture2D) -> void:
	_faces = faces
	_diana = diana
	mouse_filter = MOUSE_FILTER_IGNORE
	var number := Label.new()
	number.text = str(index + 1)
	number.add_theme_color_override("font_color", Color("ffe1a1"))
	number.add_theme_font_size_override("font_size", 13)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.custom_minimum_size = Vector2(0, 24)
	add_child(number)
	number.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_viewport.mouse_filter = MOUSE_FILTER_IGNORE
	_viewport.clip_contents = true
	add_child(_viewport)
	_strip.mouse_filter = MOUSE_FILTER_IGNORE
	_viewport.add_child(_strip)
	for i in Round.ROWS + 1:
		var tile := TextureRect.new()
		tile.mouse_filter = MOUSE_FILTER_IGNORE
		tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tile.stretch_mode = TextureRect.STRETCH_SCALE
		var shader := ShaderMaterial.new()
		shader.shader = PHOTO_SHADER
		tile.material = shader
		_strip.add_child(tile)
		var fire := Fire.new()
		tile.add_child(fire)
		fire.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_tiles.append(tile)
		_tile_fires.append(fire)
	_viewport.add_child(_fire)
	_fire.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tiles[Round.ROWS].hide()
	resized.connect(_resize_strip)
	_resize_strip()


func show_stop(row: int, symbol: int) -> void:
	_shown[row] = symbol
	_show_tile(row, symbol, false)


func begin_roll(result: PackedInt32Array, duration: float, random: RandomNumberGenerator) -> void:
	_duration = duration
	var usable_time := duration - (ACCELERATION + DECELERATION) * .5
	_steps = maxi(Round.ROWS, roundi(usable_time * TILES_PER_SECOND))
	_speed = _steps / usable_time
	_sequence.resize(_steps + Round.ROWS + 1)
	for row in Round.ROWS:
		var reverse := Round.ROWS - 1 - row
		_sequence[reverse] = _shown[row]
		_sequence[_steps + reverse] = result[row]
	for i in range(Round.ROWS, _steps):
		_sequence[i] = random.randi_range(0, _faces.size() - 1)
	_sequence[-1] = random.randi_range(0, _faces.size() - 1)
	_viewport.clip_contents = true
	_tiles[Round.ROWS].show()
	_last_step = -1
	advance_roll(0)


func advance_roll(elapsed: float) -> void:
	var remaining := maxf(0, _duration - elapsed)
	var distance: float
	if elapsed < ACCELERATION:
		distance = _speed * elapsed * elapsed / (2 * ACCELERATION)
	elif remaining < DECELERATION:
		distance = _steps - _speed * remaining * remaining / (2 * DECELERATION)
	else:
		distance = _speed * (elapsed - ACCELERATION * .5)
	var step := clampi(int(distance), 0, _steps)
	if step != _last_step:
		for row in Round.ROWS:
			_show_tile(row, _sequence[step + Round.ROWS - 1 - row], true)
		_show_tile(Round.ROWS, _sequence[step + Round.ROWS], true)
		_last_step = step
	_fraction = distance - step
	_strip.position.y = _fraction * _tile_height


func end_roll() -> void:
	_fraction = 0
	_strip.position.y = 0
	_tiles[Round.ROWS].hide()
	_sequence.clear()
	_fire.show_fire(0)


func show_fire() -> void:
	_fire.show_fire(1.0)


func mark_winners() -> void:
	_winners.clear()
	for row in Round.ROWS:
		var winner := _shown[row] == Round.DIANA
		_winners.append(int(winner))
		if winner:
			_viewport.clip_contents = false
			_tiles[row].z_index = 1


func celebrate(elapsed: float) -> void:
	var t := fposmod(elapsed, 1.20)
	var pulse := .5 - .5 * cos(TAU * t / 1.20)
	var rock: float
	if t <= .30:
		rock = lerpf(0, -.55, _sine(t / .30))
	elif t <= .78:
		rock = lerpf(-.55, .45, _sine((t - .30) / .48))
	else:
		rock = lerpf(.45, 0, _sine((t - .78) / .42))
	for row in Round.ROWS:
		var tile := _tiles[row]
		if _winners[row] == 1:
			tile.scale = Vector2.ONE * (1 + .055 * pulse)
			tile.rotation_degrees = rock
		else:
			tile.modulate.a = lerpf(1, .52, clampf(elapsed / .42, 0, 1))


func stop_effects() -> void:
	end_roll()
	_viewport.clip_contents = true
	for i in _tiles.size():
		_tile_fires[i].show_fire(0)
		_reset_tile(_tiles[i])


func _resize_strip() -> void:
	_viewport.position = Vector2(0, 24)
	_viewport.size = Vector2(size.x, maxf(0, size.y - 24))
	_tile_height = _viewport.size.y / Round.ROWS
	for row in _tiles.size():
		var tile := _tiles[row]
		var slot := -1 if row == Round.ROWS else row
		tile.size = Vector2(_viewport.size.x, maxf(0, _tile_height - 4))
		tile.position = Vector2(0, slot * _tile_height + 2)
		tile.pivot_offset = tile.size * .5
		_set_photo_crop(tile, _tile_symbols[row])
	_strip.position.y = _fraction * _tile_height


func _show_tile(i: int, symbol: int, rolling: bool) -> void:
	_tile_symbols[i] = symbol
	var tile := _tiles[i]
	var diana := symbol == Round.DIANA
	tile.texture = _diana if diana else _faces[symbol]
	_reset_tile(tile)
	_set_photo_crop(tile, symbol)
	var shader := tile.material as ShaderMaterial
	shader.set_shader_parameter("rim", DIANA_RIM if diana and not rolling else PORTRAIT_RIM)
	shader.set_shader_parameter("rim_width", 3.0 if diana and not rolling else 2.0)
	_tile_fires[i].show_fire(.68 if diana and not rolling else 0.0)


func _set_photo_crop(tile: TextureRect, symbol: int) -> void:
	if tile.texture == null or tile.size.x <= 0 or tile.size.y <= 0:
		return
	var initial := Rect2(.09, .097, .82, .88) if symbol == Round.DIANA else Rect2(0, 0, 1, 1)
	var image := tile.texture.get_size() * initial.size
	var ratio := tile.size.aspect() / image.aspect()
	var crop := Vector2(minf(ratio, 1), minf(1.0 / ratio, 1)) * initial.size
	var origin := initial.position + (initial.size - crop) * .5
	if symbol == Round.DIANA:
		origin.y = initial.position.y
	var shader := tile.material as ShaderMaterial
	shader.set_shader_parameter("tile_size", tile.size)
	shader.set_shader_parameter("crop_size", crop)
	shader.set_shader_parameter("crop_origin", origin)


func _reset_tile(tile: TextureRect) -> void:
	tile.modulate = Color.WHITE
	tile.scale = Vector2.ONE
	tile.rotation = 0
	tile.z_index = 0


func _sine(t: float) -> float:
	return .5 - .5 * cos(PI * t)
