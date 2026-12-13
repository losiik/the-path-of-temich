extends CanvasLayer

signal closed

const Round := preload("res://scripts/casino_round.gd")
const Reel := preload("res://scripts/casino_reel.gd")
const Coins := preload("res://scripts/casino_coins.gd")
const Save := preload("res://scripts/game_save.gd")
const Chapters := preload("res://scripts/chapter_catalog.gd")
const PHOTO_SHADER := preload("res://scenes/ui/casino_tile.gdshader")
const GARDEN := preload("res://assets/casino/garden.png")
const FACES := [
	preload("res://assets/casino/faces/friend-01.png"), preload("res://assets/casino/faces/friend-02.png"),
	preload("res://assets/casino/faces/friend-03.png"), preload("res://assets/casino/faces/friend-04.png"),
	preload("res://assets/casino/faces/friend-05.png"), preload("res://assets/casino/faces/friend-06.png"),
	preload("res://assets/casino/faces/friend-07.png"), preload("res://assets/casino/faces/friend-08.png"),
	preload("res://assets/casino/faces/friend-09.png"), preload("res://assets/casino/faces/Докик.png"),
	preload("res://assets/casino/faces/Серёга.png"),
]
const DIANA := preload("res://assets/casino/faces/diana.png")
const SONG := preload("res://assets/casino/audio/casino-loop.wav")
const DIANA_FIRST := preload("res://assets/casino/audio/diana-first.wav")
const DIANA_SECOND := preload("res://assets/casino/audio/diana-second.wav")
const VICTORY := preload("res://assets/casino/audio/victory.wav")
const SECTION := "casino_round"
const OLD_HOST_SAVE := "user://shpilka_casino.txt"
const CELEBRATION_TIME := 6.0
const GOLD := Color("ffe6a8")
const IVORY := Color("fff2d4")
const LABEL_GOLD := Color("edb976")
const DESIGN := Vector2(1130, 1010)

@export var finale: VideoStream

var save_path := Save.path_for(Chapters.SHPILKA)
var _round := Round.new()
var _visual_random := RandomNumberGenerator.new()
var _reels: Array[Reel] = []
var _screen := Control.new()
var _layout := Control.new()
var _round_view := Control.new()
var _final_view := Control.new()
var _coins := Coins.new()
var _music := AudioStreamPlayer.new()
var _effect := AudioStreamPlayer.new()
var _video := VideoStreamPlayer.new()
var _sans := SystemFont.new()
var _serif := SystemFont.new()
var _title: Label
var _balance: Label
var _status: Label
var _volume_text: Label
var _final_title: Label
var _final_action: Button
var _spin_button: Button
var _back: Button
var _times := PackedFloat32Array()
var _elapsed := 0.0
var _stopped := 0
var _hits := 0
var _celebrating := false
var _opened := false
var _volume := .75


func _ready() -> void:
	_sans.font_names = PackedStringArray(["Segoe UI", "Arial", "DejaVu Sans"])
	_sans.font_weight = 600
	_serif.font_names = PackedStringArray(["Georgia", "DejaVu Serif"])
	_serif.font_weight = 700
	_build_screen()
	_music.stream = SONG
	add_child(_music)
	add_child(_effect)
	_music.finished.connect(_play_music)
	_set_volume(_volume)
	hide()
	set_process(false)


func open() -> Error:
	if _opened:
		return ERR_ALREADY_IN_USE
	_load_round()
	_opened = true
	show()
	_show_board()
	if _round.finished():
		_show_final(false)
	else:
		_play_music()
		_spin_button.grab_focus()
	return OK


func close() -> void:
	if not _opened:
		return
	_opened = false
	_celebrating = false
	set_process(false)
	for reel in _reels:
		reel.stop_effects()
	_coins.hide()
	_music.stop()
	_effect.stop()
	_video.stop()
	hide()
	closed.emit()


func _input(event: InputEvent) -> void:
	if _opened and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		close()


func _spin() -> void:
	if not _opened or _round.finished() or is_processing():
		return
	var previous := _round.symbols.duplicate()
	_round.spin(FACES.size())
	if _save_round() != OK:
		_round.spins -= 1
		_round.symbols = previous
		_status.text = "Не удалось сохранить ставку."
		return
	_spin_button.disabled = true
	_back.disabled = true
	_balance.text = "%d ₽" % _round.balance()
	_status.text = "Барабаны крутятся…"
	_elapsed = 0
	_stopped = 0
	_hits = 0
	_times.clear()
	var delay := .90
	var matches := 0
	for column in Round.REELS:
		_times.append(delay)
		var index := column * Round.ROWS
		var faces := _round.symbols.slice(index, index + Round.ROWS)
		_reels[column].begin_roll(faces, delay, _visual_random)
		for symbol in faces:
			matches += int(symbol == Round.DIANA)
		delay += 3.0 if matches >= 2 else .24
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	if _celebrating:
		if _elapsed >= CELEBRATION_TIME:
			_show_final(true)
			return
		for reel in _reels:
			reel.celebrate(_elapsed)
		_coins.advance(_elapsed)
		return
	while _stopped < Round.REELS and _elapsed >= _times[_stopped]:
		_stop_reel(_stopped)
		_stopped += 1
	for column in range(_stopped, Round.REELS):
		_reels[column].advance_roll(_elapsed)
	if _stopped < Round.REELS:
		return
	if _round.finished():
		_show_jackpot()
	else:
		set_process(false)
		_status.text = ""
		_spin_button.disabled = false
		_back.disabled = false
		_spin_button.grab_focus()


func _stop_reel(column: int) -> void:
	var reel := _reels[column]
	reel.end_roll()
	for row in Round.ROWS:
		var symbol := _round.symbols[column * Round.ROWS + row]
		reel.show_stop(row, symbol)
		if symbol == Round.DIANA:
			_hits += 1
			if _hits == 1:
				_play_effect(DIANA_FIRST, .82)
			elif _hits == 2:
				_play_effect(DIANA_SECOND, .85)
				_status.text = "Две Дианы! Ждём третью…"
			elif _hits == 3:
				_music.stop()
				_play_effect(VICTORY, .91)
	if _hits >= 2 and column + 1 < Round.REELS:
		_reels[column + 1].show_fire()


func _show_board() -> void:
	_final_view.hide()
	_round_view.show()
	_title.text = "КАЗИНО ДРУЗЕЙ"
	_title.add_theme_font_size_override("font_size", 34)
	_balance.text = "%d ₽" % _round.balance()
	_status.text = ""
	_back.disabled = false
	_spin_button.disabled = false
	for column in Round.REELS:
		for row in Round.ROWS:
			var i := column * Round.ROWS + row
			_reels[column].show_stop(row, _round.symbols[i] if _round.spins > 0 else (row * Round.REELS + column) % FACES.size())


func _show_jackpot() -> void:
	_title.text = "БОЛЬШОЙ ВЫИГРЫШ!"
	_title.add_theme_font_size_override("font_size", 28)
	_status.text = "Три Дианы!"
	_balance.text = "10 000 ₽"
	for reel in _reels:
		reel.mark_winners()
	_elapsed = 0
	_celebrating = true
	_coins.start(_visual_random)


func _show_final(autoplay: bool) -> void:
	set_process(false)
	_celebrating = false
	for reel in _reels:
		reel.stop_effects()
	_coins.hide()
	_round_view.hide()
	_final_view.show()
	_music.stop()
	_video.hide()
	if finale == null and ResourceLoader.exists("res://assets/casino/finale.ogv"):
		finale = load("res://assets/casino/finale.ogv") as VideoStream
	_final_title.text = "Финальное видео появится позже" if finale == null else "Финальное видео"
	_final_action.text = "Завершить раунд" if finale == null else "Запустить видео"
	_final_action.disabled = false
	_final_action.grab_focus()
	if autoplay and finale != null:
		_finish_round()


func _finish_round() -> void:
	if not _round.finished():
		return
	if finale == null:
		_complete_round()
	else:
		_video.stream = finale
		_video.show()
		_video.play()
		_final_action.disabled = true


func _complete_round() -> void:
	var finished := _round
	_round = Round.new()
	if _save_round() != OK:
		_round = finished
		_video.hide()
		_final_title.text = "Не удалось завершить раунд."
		_final_action.disabled = false
		return
	close()


func _play_music() -> void:
	if _opened and _round_view.visible:
		_music.play()


func _play_effect(stream: AudioStream, gain: float) -> void:
	_effect.stream = stream
	_effect.volume_db = linear_to_db(maxf(_volume * gain, .0001))
	_effect.play()


func _set_volume(value: float) -> void:
	_volume = value
	_volume_text.text = "%d%%" % roundi(value * 100)
	_music.volume_db = linear_to_db(maxf(.34 * value, .0001))
	_effect.volume_db = linear_to_db(maxf(value, .0001))


func _load_round() -> void:
	_round = Round.new()
	var save := ConfigFile.new()
	save.load(save_path)
	var spins: Variant = save.get_value(SECTION, "spins", 0)
	var symbols: Variant = save.get_value(SECTION, "symbols", PackedInt32Array())
	if not save.get_value(SECTION, "native_layout", false):
		if FileAccess.file_exists(OLD_HOST_SAVE):
			var legacy := FileAccess.open(OLD_HOST_SAVE, FileAccess.READ)
			if legacy != null:
				spins = legacy.get_line().trim_prefix("\ufeff").to_int()
				symbols = PackedInt32Array()
				for token in legacy.get_line().split(",", false):
					symbols.append(token.to_int() if token.is_valid_int() else -2)
		elif symbols is PackedInt32Array:
			for i in symbols.size():
				if symbols[i] == 9 or symbols[i] == 10:
					symbols[i] = 19 - symbols[i]
	if not (spins is int and spins > 0 and spins <= Round.TOTAL_SPINS and symbols is PackedInt32Array):
		return
	if symbols.size() != Round.REELS * Round.ROWS:
		return
	for symbol: int in symbols:
		if symbol < Round.DIANA or symbol >= FACES.size():
			return
	_round.spins = spins
	_round.symbols = symbols


func _save_round() -> Error:
	var save := ConfigFile.new()
	var result := save.load(save_path)
	if result != OK and result != ERR_FILE_NOT_FOUND:
		return result
	save.set_value(Save.CHECKPOINT, "started", true)
	save.set_value(SECTION, "native_layout", true)
	save.set_value(SECTION, "spins", _round.spins)
	save.set_value(SECTION, "symbols", _round.symbols)
	return Save.write(save, save_path)


func _build_screen() -> void:
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.clip_contents = true
	var garden := TextureRect.new()
	garden.texture = GARDEN
	garden.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	garden.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	garden.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(garden)
	garden.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tint := ColorRect.new()
	tint.color = Color(0, .031, .094, .149)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(tint)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_place(_screen, _layout, Rect2(Vector2.ZERO, DESIGN))
	_place(_layout, _round_view, Rect2(Vector2.ZERO, DESIGN))
	_place(_layout, _final_view, Rect2(Vector2.ZERO, DESIGN))
	_build_board()
	_build_final()
	_place(_layout, _coins, Rect2(0, 0, DESIGN.x, DESIGN.y))
	_coins.hide()
	_screen.resized.connect(_fit_screen)
	_fit_screen()


func _fit_screen() -> void:
	var gui_scale := minf(_screen.size.y / 1038.0, _screen.size.x / 1238.0)
	_layout.scale = Vector2.ONE * gui_scale
	_layout.position = (_screen.size - DESIGN * gui_scale) * .5


func _build_board() -> void:
	var title_rect := Rect2(347, 0, 436, 53)
	_gradient(_round_view, title_rect, [Color("2c5867"), Color("16283d")], [0.0, 1.0],
		Color("fff0b6"), 14, false)
	_title = _label(_round_view, "КАЗИНО ДРУЗЕЙ", Rect2(383, 0, 364, 53), 34, GOLD, true, true)
	_label(_round_view, "✦", Rect2(360, 0, 42, 53), 18, Color("f5ae59"), true)
	_label(_round_view, "✦", Rect2(728, 0, 42, 53), 18, Color("f5ae59"), true)
	_back = _button(_round_view, "←  В Шпильку", Rect2(0, 8, 118, 38), 14)
	_back.pressed.connect(close)
	var frame := Rect2(0, 60, 1130, 858)
	_gradient(_round_view, frame,
		[Color("ffecb0"),Color("e89e51"),Color("9e5b34"),Color("ffd085"),Color("c27b43")],
		[0.0,.26,.52,.79,1.0], Color("683b24"), 15, true)
	_panel(_round_view, Rect2(10, 70, 1110, 838), Color("132638"), Color("49261e"), 9)
	var photos: Array[Texture2D] = []
	photos.assign(FACES)
	for i in Round.REELS:
		var reel := Reel.new()
		_place(_round_view, reel, Rect2(20 + i * 219, 72, 213, 829))
		reel.configure(i, photos, DIANA)
		_reels.append(reel)
	_panel(_round_view, Rect2(12, 924, 1106, 92), Color("142838f0"), Color("dc9d56"), 14)
	_label(_round_view, "БАЛАНС", Rect2(30, 941, 119, 26), 12, LABEL_GOLD)
	_balance = _label(_round_view, "100 ₽", Rect2(30, 965, 119, 35), 25, IVORY)
	_panel(_round_view, Rect2(155, 945, 1, 50), Color("ae7c46"), Color.TRANSPARENT, 0, 0)
	_label(_round_view, "СТАВКА", Rect2(174, 941, 119, 26), 12, LABEL_GOLD)
	_label(_round_view, "10 ₽", Rect2(174, 965, 119, 35), 25, IVORY)
	_status = _label(_round_view, "", Rect2(298, 933, 558, 73), 17, Color("ffe2a4"), true)
	_label(_round_view, "ЗВУК", Rect2(880, 947, 60, 25), 12, LABEL_GOLD)
	_volume_text = _label(_round_view, "75%", Rect2(972, 947, 36, 25), 12, IVORY)
	_volume_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := HSlider.new()
	slider.focus_mode = Control.FOCUS_ALL
	slider.min_value = 0
	slider.max_value = 1
	slider.step = .01
	slider.value = _volume
	slider.add_theme_stylebox_override("slider", _style(Color("566b76"), Color.TRANSPARENT, 3, 0))
	slider.add_theme_stylebox_override("grabber_area", _style(Color("d59b57"), Color.TRANSPARENT, 3, 0))
	slider.add_theme_stylebox_override("grabber_area_highlight", _style(Color("ffd679"), Color.TRANSPARENT, 3, 0))
	var grabber := _slider_grabber()
	slider.add_theme_icon_override("grabber", grabber)
	slider.add_theme_icon_override("grabber_highlight", grabber)
	slider.add_theme_constant_override("grabber_offset", 0)
	_place(_round_view, slider, Rect2(880, 969, 128, 24))
	slider.value_changed.connect(_set_volume)
	_spin_button = _button(_round_view, "", Rect2(1025, 930, 82, 82), 14, true)
	_spin_button.accessibility_name = "Крутить барабаны"
	_spin_button.tooltip_text = "Крутить барабаны"
	_panel(_spin_button, Rect2(5, 5, 72, 72), Color.TRANSPARENT, Color("ffe4a0"), 36, 2)
	_label(_spin_button, "⟳", Rect2(0, 8, 82, 49), 36, GOLD, true)
	_label(_spin_button, "КРУТИТЬ", Rect2(0, 55, 82, 18), 10, GOLD, true)
	_spin_button.pressed.connect(_spin)
	_spin_button.focus_neighbor_left = _spin_button.get_path_to(slider)
	_spin_button.focus_neighbor_top = _spin_button.get_path_to(_back)
	slider.focus_neighbor_top = slider.get_path_to(_back)
	slider.focus_neighbor_bottom = slider.get_path_to(_spin_button)
	_back.focus_neighbor_bottom = _back.get_path_to(_spin_button)


func _build_final() -> void:
	_panel(_final_view, Rect2(0, 0, DESIGN.x, DESIGN.y), Color("1b131e"), Color.TRANSPARENT, 14, 0)
	var back := _button(_final_view, "←  В Шпильку", Rect2(15, 13, 130, 39), 14)
	back.pressed.connect(close)
	_label(_final_view, "Финал", Rect2(200, 8, 730, 54), 34, IVORY, true, true)
	_panel(_final_view, Rect2(15, 70, DESIGN.x - 30, 850), Color("100c13"), Color("654250"), 16, 1)
	_label(_final_view, "✦", Rect2(140, 337, 850, 76), 44, GOLD, true)
	_final_title = _label(_final_view, "", Rect2(140, 420, 850, 122), 33, IVORY, true, true)
	_video.expand = true
	_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_final_view, _video, Rect2(23, 78, DESIGN.x - 46, 834))
	_video.finished.connect(_complete_round)
	_final_action = _button(_final_view, "Завершить раунд", Rect2(15, 940, 202, 48), 17)
	_final_action.pressed.connect(_finish_round)
	_final_action.focus_neighbor_top = _final_action.get_path_to(back)
	back.focus_neighbor_bottom = back.get_path_to(_final_action)


func _place(parent: Control, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	child.position = rect.position
	child.size = rect.size


func _label(parent: Control, text: String, rect: Rect2, font_size: int, color: Color,
		centered: bool = false, serif: bool = false) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", _serif if serif else _sans)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	_place(parent, label, rect)
	return label


func _button(parent: Control, text: String, rect: Rect2, font_size: int, round_button: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _sans)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", IVORY)
	var radius := 41 if round_button else 11
	var rim := Color("ffbc6b") if round_button else Color("86563f")
	var stroke := 3 if round_button else 1
	button.add_theme_stylebox_override("normal", _style(Color("133749"), rim, radius, stroke))
	button.add_theme_stylebox_override("hover", _style(Color("285e72"), rim, radius, stroke))
	button.add_theme_stylebox_override("pressed", _style(Color("122b3b"), rim, radius, stroke))
	button.add_theme_stylebox_override("disabled", _style(Color("172c37"), Color("a98456"), radius, stroke))
	var focus := _style(Color.TRANSPARENT, Color("fff0b6"), radius, 2)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	_place(parent, button, rect)
	return button


func _panel(parent: Control, rect: Rect2, fill: Color, rim: Color, radius: int, stroke: int = 2) -> void:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(fill, rim, radius, stroke))
	_place(parent, panel, rect)


func _style(fill: Color, rim: Color, radius: int, stroke: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_corner_radius_all(radius)
	style.set_border_width_all(stroke)
	return style


func _gradient(parent: Control, rect: Rect2, colors: Array, stops: Array, rim: Color,
		radius: int, diagonal: bool) -> void:
	var palette := Gradient.new()
	palette.colors = PackedColorArray(colors)
	palette.offsets = PackedFloat32Array(stops)
	var texture := GradientTexture2D.new()
	texture.gradient = palette
	texture.fill_to = Vector2.ONE if diagonal else Vector2.DOWN
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := ShaderMaterial.new()
	shader.shader = PHOTO_SHADER
	shader.set_shader_parameter("tile_size", rect.size)
	shader.set_shader_parameter("rim", rim)
	shader.set_shader_parameter("radius", float(radius))
	image.material = shader
	_place(parent, image, rect)


func _slider_grabber() -> Texture2D:
	var palette := Gradient.new()
	palette.colors = PackedColorArray([Color("ffe0a2"),Color("ffcf7e"),Color("e79660"),Color("e7966000")])
	palette.offsets = PackedFloat32Array([0.0,.77,.91,1.0])
	var texture := GradientTexture2D.new()
	texture.width = 15
	texture.height = 15
	texture.gradient = palette
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5,.5)
	texture.fill_to = Vector2(.5,0)
	return texture
