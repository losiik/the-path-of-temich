extends Control

signal play_pressed
signal controls_pressed
signal menu_pressed

const COVER := preload("res://assets/pakhra_drive/chapter_cover.png")
const PORTRAIT_RECTS := [Rect2(8, 632, 540, 236), Rect2(574, 634, 521, 234), Rect2(1122, 632, 540, 236)]
const PASSENGERS := ["ГЕНА", "ТЁМЫЧ", "ПОЛЖ"]
const IVORY := Color("#f6e8d0")
const BLUE := Color("#7dcbfa")
const AMBER := Color("#ffc36b")
const EDGE := Color("#344158")
const INK := Color("#111826")
const CURSOR_AREA := Rect2(6, 496, 1268, 188)
const ROAD_VIEW_SIZE := Vector2(1280.0, 495.0)
const NOTICE_PORTRAIT := Rect2(-20, -35, 1320, 790)


class PassengerCursor extends Node2D:
	func _draw() -> void:
		draw_arc(Vector2.ZERO, 12, 0, TAU, 36, Color("#101622"), 5.0, true)
		draw_arc(Vector2.ZERO, 12, 0, TAU, 36, Color("#fff1d2"), 2.0, true)
		draw_circle(Vector2.ZERO, 2.5, Color("#ffc36b"), true, -1.0, true)

var _brother_chip: Panel
var _brother: Label
var _dokik: Label
var _brother_errors: Label
var _dokik_errors: Label
var _location: Label
var _meter: ProgressBar
var _progress: ProgressBar
var _notice: Label
var _hint: Label
var _portraits: Array[TextureRect] = []
var _frames: Array[Panel] = []
var _warnings: Array[Panel] = []
var _warning_keys: Array[Label] = []
var _distractions: Array[Panel] = []
var _cursor := PassengerCursor.new()
var _pedestrian_notice: Control
var _pedestrian_portrait: TextureRect
var _pedestrian_zoom: Tween
var _overlay: Control
var _heading: Label
var _detail: Label
var _summary: Label
var _controls: Label
var _play: Button
var _mode: Button
var _briefing: Control
var _briefing_duration: Label
var _briefing_rounds: Label
var _briefing_controls: Label
var _briefing_ok: Button
var _idle_frame := _style(Color.TRANSPARENT, EDGE, 10, 2)
var _selected_frame := _style(Color.TRANSPARENT, AMBER, 10, 3)
var _active_frame := _style(Color.TRANSPARENT, Color("#df8f48"), 10, 3)
var _sway_fill := _style(BLUE, Color.TRANSPARENT, 4)
var _show_potholes := false
var _show_pedestrians := false


func _ready() -> void:
	var sans := SystemFont.new()
	sans.font_names = PackedStringArray(["Bahnschrift", "Segoe UI"])
	sans.font_weight = 650
	theme = theme.duplicate()
	theme.default_font = sans
	_build_dashboard()
	add_child(_cursor)
	_cursor.hide()
	_build_pedestrian_notice()
	_build_overlay()
	_build_highway_briefing()
	set_scores(0, 0)
	set_errors(0, 0)
	update_round(0.0, 0.0, 1, -1, false, "")


func set_scores(brother: int, dokik: int) -> void:
	_brother.text = str(brother)
	_dokik.text = str(dokik)


func set_errors(departures: int, missed: int, potholes: int = 0, pedestrians: int = 0, traffic_hits: int = 0) -> void:
	var errors := PackedStringArray(["Съезды %d" % departures])
	if _show_potholes:
		errors.append("Ямы %d" % potholes)
	if _show_pedestrians:
		errors.append("Пешеходы %d" % pedestrians)
	elif _show_potholes:
		errors.append("ДТП %d" % traffic_hits)
	_brother_errors.text = " · ".join(errors)
	_dokik_errors.text = "Пропуски %d" % missed


func round_error_summary() -> String:
	return "%s   ·   %s Докика" % [_brother_errors.text, _dokik_errors.text]


func set_round(index: int, total: int, location: String, highway: bool = false, courtyard: bool = false) -> void:
	_location.text = "Раунд %d / %d   ·   %s" % [index, total, location]
	_show_potholes = highway or courtyard
	_show_pedestrians = courtyard
	var extra_width := 66.0 if courtyard else 0.0
	_brother_chip.size.x = 236.0 + extra_width
	_brother.position.x = 172.0 + extra_width
	_brother_errors.size.x = 158.0 + extra_width
	_brother_errors.add_theme_font_size_override("font_size", 14 if highway or courtyard else 16)


func update_round(progress: float, swing: float, selected: int, active: int, outside: bool, message: String, decoy: int = -1) -> void:
	_meter.value = swing
	_sway_fill.bg_color = BLUE.lerp(AMBER, clampf(swing * 1.65, 0.0, 1.0))
	_progress.value = progress
	_notice.text = message
	_notice.visible = not message.is_empty()
	_notice.add_theme_color_override("font_color", AMBER if outside else IVORY)
	var pulse := sin(Time.get_ticks_msec() * 0.014)
	for i in _portraits.size():
		_frames[i].add_theme_stylebox_override("panel",
			_selected_frame if i == selected else (_active_frame if i == active else _idle_frame))
		_warnings[i].visible = i == active
		_distractions[i].visible = i == decoy
		var kick := pulse * (4.0 if i == active else (2.5 if i == decoy else 0.0))
		_portraits[i].position = Vector2(-5.0 + kick, -5.0)
		_portraits[i].rotation = kick * 0.005


func passenger_at(point: Vector2) -> int:
	for i in _frames.size():
		if _frames[i].get_rect().has_point(point):
			return i
	return -1


func passenger_center(index: int) -> Vector2:
	return _frames[index].get_rect().get_center()


func move_cursor(point: Vector2) -> void:
	_cursor.position = point


func clamp_cursor(point: Vector2) -> Vector2:
	return point.clamp(CURSOR_AREA.position, CURSOR_AREA.end)


func show_pedestrian_notice(texture: Texture2D, duration: float, wheel: Vector2) -> void:
	var crop := AtlasTexture.new()
	crop.atlas = texture
	crop.region = Rect2(Vector2.ZERO, texture.get_size() * Vector2(1.0, 0.47))
	crop.filter_clip = true
	_pedestrian_portrait.texture = crop
	_pedestrian_portrait.position = wheel * ROAD_VIEW_SIZE - _pedestrian_portrait.pivot_offset
	_pedestrian_portrait.scale = Vector2.ONE * 0.075
	_pedestrian_notice.show()
	_pedestrian_zoom = create_tween().set_parallel(true)
	var rise := _pedestrian_zoom.tween_property(_pedestrian_portrait, "position", NOTICE_PORTRAIT.position, duration * 0.095)
	rise.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var zoom := _pedestrian_zoom.tween_property(_pedestrian_portrait, "scale", Vector2.ONE, duration * 0.095)
	zoom.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func hide_pedestrian_notice() -> void:
	if _pedestrian_zoom and _pedestrian_zoom.is_valid():
		_pedestrian_zoom.kill()
	_pedestrian_notice.hide()
	_pedestrian_portrait.texture = null


func show_overlay(title: String, detail: String, action: String, controls: String, mode: String, available: bool, summary: String = "") -> void:
	_heading.text = title
	_detail.text = detail
	_summary.text = summary
	_controls.text = controls
	_play.text = action
	_play.disabled = not available
	_mode.text = "Управление  ·  " + mode
	_cursor.hide()
	_briefing.hide()
	_overlay.show()
	var focus := _play if available else _mode
	focus.grab_focus()


func show_highway_briefing(seconds: int, rounds: String, available: bool) -> void:
	_overlay.hide()
	_cursor.hide()
	_briefing_duration.text = "Раунды 3–5 длятся по %d секунд" % seconds
	_briefing_rounds.text = rounds
	_briefing_controls.visible = not available
	_briefing_ok.disabled = not available
	_briefing.show()
	if available:
		_briefing_ok.grab_focus()


func hide_overlay(gamepads: bool) -> void:
	_hint.text = "Брат  левый стик   ·   Докик  стик — навести, × — успокоить" if gamepads else (
		"Брат  A / D   ·   Докик  ← ↑ → и Enter")
	for key_label in _warning_keys:
		key_label.text = "×" if gamepads else "Enter"
	_cursor.visible = gamepads
	_overlay.hide()
	_briefing.hide()


func _build_dashboard() -> void:
	_brother_chip = _score_chip(Vector2(17, 15), "БРАТ", BLUE)
	var right := _score_chip(Vector2(1027, 15), "ДОКИК", AMBER)
	_brother = _label(_brother_chip, "0", Rect2(172, 2, 53, 60), 33, IVORY)
	_dokik = _label(right, "0", Rect2(147, 2, 70, 60), 33, IVORY)
	_brother_errors = _label(_brother_chip, "", Rect2(12, 35, 158, 23), 16, IVORY)
	_brother_errors.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_dokik_errors = _label(right, "", Rect2(12, 35, 122, 23), 16, IVORY)
	var bar_panel := _panel(self, Rect2(446, 15, 388, 52), _style(INK, EDGE, 12, 1))
	_label(bar_panel, "РАСКАЧКА", Rect2(0, 4, 388, 22), 17, IVORY)
	_meter = _bar(bar_panel, Rect2(16, 29, 356, 12), _sway_fill)
	_location = _label(self, "", Rect2(17, 82, 480, 28), 16, IVORY)
	_location.add_theme_constant_override("outline_size", 5)
	_location.add_theme_color_override("font_outline_color", INK)
	_location.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_notice = _label(self, "", Rect2(330, 434, 620, 36), 23, IVORY)
	_notice.add_theme_constant_override("outline_size", 8)
	_notice.add_theme_color_override("font_outline_color", INK)
	_progress = _bar(self, Rect2(12, 487, 1256, 4), _style(BLUE, Color.TRANSPARENT, 2))
	_tint(self, Rect2(0, 495, 1280, 225), INK)
	for i in PASSENGERS.size():
		_build_portrait(i)
	_hint = _label(self, "", Rect2(0, 686, 1280, 31), 17, IVORY)


func _build_pedestrian_notice() -> void:
	_pedestrian_notice = Control.new()
	_pedestrian_notice.clip_contents = true
	_place(self, _pedestrian_notice, Rect2(0, 0, 1280, 720))
	_pedestrian_portrait = TextureRect.new()
	_pedestrian_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pedestrian_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pedestrian_portrait.pivot_offset = NOTICE_PORTRAIT.size * 0.5
	_place(_pedestrian_notice, _pedestrian_portrait, NOTICE_PORTRAIT)
	var score := _panel(_pedestrian_notice, Rect2(490, 631, 300, 55), _style(INK, AMBER, 12, 2))
	_label(score, "Брату +1 ошибка", Rect2(0, 0, 300, 55), 27, IVORY)
	_pedestrian_notice.hide()


func _score_chip(anchor: Vector2, title: String, accent: Color) -> Panel:
	var panel := _panel(self, Rect2(anchor, Vector2(236, 64)), _style(INK, EDGE, 12, 1))
	_label(panel, title, Rect2(12, 3, 122, 36), 25, accent)
	return panel


func _build_portrait(index: int) -> void:
	var rect := Rect2(10.0 + 423.0 * index, 502.0, 413.0, 177.0)
	var clip := Control.new()
	clip.clip_contents = true
	_place(self, clip, rect)
	var atlas := AtlasTexture.new()
	atlas.atlas = COVER
	atlas.region = PORTRAIT_RECTS[index]
	atlas.filter_clip = true
	var face := TextureRect.new()
	face.texture = atlas
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.pivot_offset = rect.size * 0.5
	_place(clip, face, Rect2(-5, -5, 423, 187))
	_portraits.append(face)
	var frame := _panel(self, rect, _idle_frame)
	_frames.append(frame)
	var nameplate := _panel(frame, Rect2(10, 9, 87, 30), _style(INK, EDGE, 8, 1))
	_label(nameplate, PASSENGERS[index], Rect2(0, 0, 87, 30), 19, IVORY)
	var warning := _panel(frame, Rect2(332, 7, 67, 35), _style(AMBER, Color.TRANSPARENT, 9))
	_warning_keys.append(_label(warning, "×", Rect2(0, 0, 67, 35), 23, INK))
	_warnings.append(warning)
	var distraction := _panel(frame, Rect2(347, 8, 52, 33), _style(Color("#303b4e"), EDGE, 9, 1))
	_label(distraction, "…", Rect2(0, 0, 52, 33), 23, IVORY)
	_distractions.append(distraction)


func _build_overlay() -> void:
	_overlay = Control.new()
	_place(self, _overlay, Rect2(0, 0, 1280, 720))
	_tint(_overlay, Rect2(0, 0, 1280, 720), Color(0.035, 0.05, 0.077, 0.58))
	var card := _modal_card(_overlay, Rect2(296, 120, 688, 420))
	_heading = _label(card, "", Rect2(24, 21, 640, 61), 43, IVORY)
	_detail = _label(card, "", Rect2(24, 83, 640, 36), 24, BLUE)
	_summary = _label(card, "", Rect2(24, 123, 640, 30), 22, AMBER)
	_controls = _label(card, "", Rect2(24, 161, 640, 30), 21, IVORY)
	_play = _button(card, 206, "Поехали", BLUE)
	_mode = _button(card, 263, "", EDGE)
	var menu := _button(card, 320, "В главное меню", EDGE)
	_play.pressed.connect(play_pressed.emit)
	_mode.pressed.connect(controls_pressed.emit)
	menu.pressed.connect(menu_pressed.emit)


func _build_highway_briefing() -> void:
	_briefing = Control.new()
	_place(self, _briefing, Rect2(0, 0, 1280, 720))
	_tint(_briefing, Rect2(0, 0, 1280, 720), Color(0.035, 0.05, 0.077, 0.68))
	var card := _modal_card(_briefing, Rect2(208, 64, 864, 592))
	_label(card, "Калужское шоссе", Rect2(36, 20, 792, 60), 43, IVORY)
	_briefing_duration = _label(card, "", Rect2(36, 84, 792, 32), 23, BLUE)
	_briefing_text(card, "Брат · Ямы и попутные машины", 133, 30, 25, BLUE)
	_briefing_text(card, "Объезжай ямы и обгоняй медленные машины по свободной полосе. Наезд или столкновение встряхнёт Пыж и добавит одну ошибку.",
		169, 60, 22, IVORY)
	_briefing_text(card, "Докик · Ложная раскачка", 237, 30, 25, AMBER)
	_briefing_text(card, "Пассажир с «…» отвлекает. Успокаивай того, у кого загорелась жёлтая подсказка × или Enter. Пропустишь настоящую раскачку — получишь одну ошибку.",
		273, 84, 22, IVORY)
	var schedule := _panel(card, Rect2(36, 372, 792, 112), _style(INK, EDGE, 10, 1))
	_briefing_rounds = _label(schedule, "", Rect2(16, 8, 760, 96), 22, IVORY)
	_briefing_rounds.add_theme_constant_override("line_spacing", 5)
	_briefing_ok = _button(card, 505, "ОК", BLUE)
	_briefing_ok.pressed.connect(play_pressed.emit)
	_briefing_controls = _label(card, "Подключи два геймпада или нажми Esc, чтобы сменить управление.",
		Rect2(36, 557, 792, 30), 16, AMBER)
	_briefing.hide()


func _briefing_text(parent: Control, value: String, top: float, height: float, font_size: int, color: Color) -> void:
	var label := _label(parent, "", Rect2(36, top, 792, height), font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.text = value


func _modal_card(parent: Control, rect: Rect2) -> Panel:
	var card_style := _style(Color("#131e2d"), Color("#516784"), 18, 2)
	card_style.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	card_style.shadow_size = 18
	return _panel(parent, rect, card_style)


func _button(parent: Control, y: float, value: String, accent: Color) -> Button:
	var button := Button.new()
	button.text = value
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_stylebox_override("normal", _style(Color("#20344a"), accent, 10, 2))
	button.add_theme_stylebox_override("hover", _style(Color("#2c4661"), accent, 10, 2))
	button.add_theme_stylebox_override("pressed", _style(Color("#152437"), accent, 10, 2))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, BLUE, 10, 2))
	_place(parent, button, Rect2((parent.size.x - 400.0) * 0.5, y, 400, 48))
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	return button


func _bar(parent: Control, rect: Rect2, fill: StyleBoxFlat) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", _style(Color("#303c4d"), Color.TRANSPARENT, 4))
	_place(parent, bar, rect)
	return bar


func _label(parent: Control, value: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	_place(parent, label, rect)
	return label


func _panel(parent: Control, rect: Rect2, style: StyleBoxFlat) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", style)
	_place(parent, panel, rect)
	return panel


func _tint(parent: Control, rect: Rect2, color: Color) -> void:
	var tint := ColorRect.new()
	tint.color = color
	_place(parent, tint, rect)


func _place(parent: Control, child: Control, rect: Rect2) -> void:
	child.position = rect.position
	child.size = rect.size
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(child)


func _style(fill: Color, outline: Color, radius: int, width: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_corner_radius_all(radius)
	style.set_border_width_all(width)
	return style
