extends Control

# Интерфейс мини-игры: таймер, шкалы сторон шампура, жар трёх зон,
# реплики, подсказки, вступление, пауза и дегустация.

signal again_pressed
signal yard_pressed

const Rules := preload("res://scripts/minigames/fedya_rules.gd")
const IVORY := Color("#f6e8d0")
const AMBER := Color("#ffc36b")
const BLUE := Color("#7dcbfa")
const EDGE := Color("#344158")
const INK := Color("#111826")
const GREEN := Color("#9fd08a")
const RED := Color("#f07d62")


class CookBar extends Control:
	const BAR_MAX := 1.42

	var value := 0.0
	var maximum := 1.42
	var mode := "cook"
	var fill := Color("#e8b162")

	func _draw() -> void:
		var area := Rect2(Vector2.ZERO, size)
		draw_rect(area, Color(0.06, 0.07, 0.1, 0.85), true)
		if mode == "heat":
			var band := Rect2(size.x * Rules.NORMAL_MIN / 100.0, 0.0,
				size.x * (Rules.NORMAL_MAX - Rules.NORMAL_MIN) / 100.0, size.y)
			draw_rect(band, Color(0.62, 0.82, 0.54, 0.28), true)
			var hot := Rect2(size.x * Rules.OVERHEAT / 100.0, 0.0,
				size.x * (100.0 - Rules.OVERHEAT) / 100.0, size.y)
			draw_rect(hot, Color(0.94, 0.49, 0.38, 0.26), true)
		elif mode == "cook":
			var window := Rect2(size.x * Rules.READY_MIN / BAR_MAX, 0.0,
				size.x * (Rules.BURNT - Rules.READY_MIN) / BAR_MAX, size.y)
			draw_rect(window, Color(0.62, 0.82, 0.54, 0.30), true)
			var burnt := Rect2(size.x * Rules.BURNT / BAR_MAX, 0.0,
				size.x * (BAR_MAX - Rules.BURNT) / BAR_MAX, size.y)
			draw_rect(burnt, Color(0.94, 0.49, 0.38, 0.30), true)
		var ratio := clampf(value / maximum, 0.0, 1.0)
		var color := fill
		if mode == "cook":
			if value >= Rules.BURNT:
				color = Color("#f07d62")
			elif value >= Rules.READY_MIN:
				color = Color("#9fd08a")
			elif value >= Rules.SEARED:
				color = Color("#ffc36b")
			else:
				color = Color("#d98f8f")
		draw_rect(Rect2(0.0, 0.0, size.x * ratio, size.y), color, true)
		draw_rect(area, Color(0.4, 0.42, 0.48, 0.9), false, 1.0)


var _timer: Label
var _time_bar: CookBar
var _title: Label
var _skewer_panel: Panel
var _skewer_title: Label
var _side_labels: Array[Label] = []
var _side_bars: Array[CookBar] = []
var _skewer_state: Label
var _heat_panel: Panel
var _heat_bars: Array[CookBar] = []
var _heat_states: Array[Label] = []
var _heat_names: Array[Label] = []
var _hint: Label
var _round_subtitle_speaker: Label
var _round_subtitle: Label
var _fedya_line: Label
var _flash: Label
var _round_roles: Label
var _prompt: Label
var _intro: Control
var _intro_speaker: Label
var _intro_line: Label
var _intro_roles: Label
var _intro_skip: Label
var _results: Control
var _result_title: Label
var _result_lines: Label
var _result_fedya: Label
var _again: Button
var _yard: Button
var _pause: Control
var _pause_title: Label
var _pause_instructions: Label
var _round_layer: Control


func _ready() -> void:
	var sans := SystemFont.new()
	sans.font_names = PackedStringArray(["Bahnschrift", "Segoe UI"])
	sans.font_weight = 650
	var shared := Theme.new()
	shared.default_font = sans
	theme = shared
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_round_layer()
	_build_intro()
	_build_results()
	_build_pause()
	reset()


func reset() -> void:
	hide_prompt()
	hide_intro()
	_results.hide()
	_pause.hide()
	_round_layer.hide()
	_flash.text = ""
	_fedya_line.text = ""
	_hint.text = ""
	_round_subtitle.text = ""
	_round_subtitle_speaker.text = ""


func _build_round_layer() -> void:
	_round_layer = Control.new()
	_place(self, _round_layer, Rect2(0, 0, 1280, 720))

	_title = _label(_round_layer, "Федя · Накормить своих", Rect2(20, 12, 460, 30), 20, IVORY)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	_timer = _label(_round_layer, "1:02", Rect2(540, 6, 200, 42), 32, IVORY)
	_time_bar = CookBar.new()
	_time_bar.mode = "plain"
	_time_bar.maximum = Rules.ROUND_SECONDS
	_time_bar.fill = BLUE
	_place(_round_layer, _time_bar, Rect2(450, 52, 380, 10))

	_skewer_panel = _panel(_round_layer, Rect2(20, 486, 372, 188), _style(INK, EDGE, 12, 1))
	_skewer_title = _label(_skewer_panel, "Шампур 1 · Зона «Центр»", Rect2(12, 6, 348, 28), 20, AMBER)
	_skewer_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for i in 2:
		var name_label := _label(_skewer_panel, "Сторона %s" % ["А", "Б"][i],
			Rect2(12, 44 + i * 40, 92, 22), 17, IVORY)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var bar := CookBar.new()
		_place(_skewer_panel, bar, Rect2(108, 46 + i * 40, 248, 16))
		_side_bars.append(bar)
		_side_labels.append(name_label)
	_skewer_state = _label(_skewer_panel, "", Rect2(12, 132, 348, 44), 17, IVORY)
	_skewer_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_skewer_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_heat_panel = _panel(_round_layer, Rect2(888, 486, 372, 188), _style(INK, EDGE, 12, 1))
	var heat_title := _label(_heat_panel, "Жар углей", Rect2(12, 6, 348, 28), 20, AMBER)
	heat_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for i in 3:
		var name_label := _label(_heat_panel, ["Левый", "Центр", "Правый"][i],
			Rect2(12, 44 + i * 44, 76, 24), 17, IVORY)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var bar := CookBar.new()
		bar.mode = "heat"
		bar.maximum = 100.0
		_place(_heat_panel, bar, Rect2(94, 48 + i * 44, 184, 14))
		var state := _label(_heat_panel, "Норма", Rect2(286, 44 + i * 44, 78, 24), 16, IVORY)
		_heat_bars.append(bar)
		_heat_states.append(state)
		_heat_names.append(name_label)

	_hint = _label(_round_layer, "", Rect2(190, 438, 900, 30), 19, IVORY)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_color_override("font_outline_color", INK)

	_round_subtitle_speaker = _label(_round_layer, "", Rect2(240, 384, 800, 28), 19, AMBER)
	_round_subtitle = _label(_round_layer, "", Rect2(240, 408, 800, 34), 22, IVORY)
	_round_subtitle.add_theme_constant_override("outline_size", 6)
	_round_subtitle.add_theme_color_override("font_outline_color", INK)

	_fedya_line = _label(_round_layer, "", Rect2(640, 86, 620, 30), 19, Color("#f3d9a4"))
	_fedya_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fedya_line.add_theme_constant_override("outline_size", 6)
	_fedya_line.add_theme_color_override("font_outline_color", INK)

	_flash = _label(_round_layer, "", Rect2(390, 150, 500, 46), 30, AMBER)
	_flash.add_theme_constant_override("outline_size", 8)
	_flash.add_theme_color_override("font_outline_color", INK)

	_round_roles = _label(_round_layer, "", Rect2(140, 690, 1000, 26), 15, Color("#cbbd9f"))

	_prompt = _label(self, "□ / E    Позвать Федю", Rect2(440, 612, 400, 44), 22, IVORY)
	_prompt.add_theme_stylebox_override("normal", _style(Color(0.04, 0.033, 0.025, 0.78), EDGE, 10, 1))
	_prompt.hide()


func _build_intro() -> void:
	_intro = Control.new()
	_place(self, _intro, Rect2(0, 0, 1280, 720))
	_tint(_intro, Rect2(0, 0, 1280, 96), Color(0, 0, 0, 0.82))
	_tint(_intro, Rect2(0, 624, 1280, 96), Color(0, 0, 0, 0.82))
	_intro_speaker = _label(_intro, "", Rect2(200, 528, 880, 30), 20, AMBER)
	_intro_line = _label(_intro, "", Rect2(200, 558, 880, 60), 24, IVORY)
	_intro_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro_roles = _label(_intro, "", Rect2(80, 648, 1120, 50), 16, Color("#cbbd9f"))
	_intro_roles.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro_skip = _label(_intro, "", Rect2(1000, 28, 260, 30), 17, Color("#cbbd9f"))
	_intro_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_intro.hide()


func _build_results() -> void:
	_results = Control.new()
	_place(self, _results, Rect2(0, 0, 1280, 720))
	_tint(_results, Rect2(0, 0, 1280, 720), Color(0.02, 0.03, 0.05, 0.62))
	var card := _panel(_results, Rect2(296, 118, 688, 484), _style(Color("#131e2d"), Color("#516784"), 18, 2))
	_result_title = _label(card, "", Rect2(24, 22, 640, 58), 40, IVORY)
	_result_lines = _label(card, "", Rect2(24, 92, 640, 220), 21, BLUE)
	_result_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_lines.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_result_fedya = _label(card, "", Rect2(24, 320, 640, 44), 19, AMBER)
	_result_fedya.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_again = _button(card, 372, "Ещё партия", BLUE)
	_yard = _button(card, 428, "Вернуться во двор", EDGE)
	_again.pressed.connect(func() -> void: again_pressed.emit())
	_yard.pressed.connect(func() -> void: yard_pressed.emit())
	_results.hide()


func _build_pause() -> void:
	_pause = Control.new()
	_place(self, _pause, Rect2(0, 0, 1280, 720))
	_tint(_pause, Rect2(0, 0, 1280, 720), Color(0.02, 0.03, 0.05, 0.55))
	var card := _panel(_pause, Rect2(440, 236, 400, 190), _style(Color("#131e2d"), Color("#516784"), 16, 2))
	_pause_title = _label(card, "Пауза", Rect2(20, 18, 360, 50), 27, IVORY)
	_pause_instructions = _label(card, "", Rect2(20, 70, 360, 94), 17, BLUE)
	_pause.hide()


func show_prompt() -> void:
	_prompt.show()


func hide_prompt() -> void:
	_prompt.hide()


func show_intro(speaker: String, line: String, roles: String, skippable: bool) -> void:
	_round_layer.hide()
	_results.hide()
	_pause.hide()
	_prompt.hide()
	_intro.show()
	_intro_speaker.text = speaker
	_intro_line.text = line
	_intro_roles.text = roles
	_intro_skip.text = "E / □  пропустить" if skippable else ""


func hide_intro() -> void:
	_intro.hide()


func show_round_layer() -> void:
	_intro.hide()
	_results.hide()
	_pause.hide()
	_round_layer.show()


func set_roles(text: String) -> void:
	_round_roles.text = text


func update_round(rules: Rules, selected: int, zone: int, hint_left: float, message: String,
		fedya_line: String, flash_text: String) -> void:
	_update_skewer(rules, selected)
	for i in Rules.ZONE_COUNT:
		_heat_bars[i].value = rules.zone_heat(i)
		_heat_bars[i].queue_redraw()
		var heat_state := rules.heat_state(i)
		_heat_states[i].text = heat_state
		_heat_states[i].add_theme_color_override("font_color",
			RED if heat_state == "Перегрев" else (AMBER if heat_state == "Жарко" else (GREEN if heat_state == "Норма" else BLUE)))
		_heat_names[i].add_theme_color_override("font_color", AMBER if i == zone else IVORY)
	_time_bar.value = rules.time_left
	_time_bar.queue_redraw()
	var seconds := int(ceilf(rules.time_left))
	_timer.text = "%d:%02d" % [seconds / 60, seconds % 60]
	_timer.add_theme_color_override("font_color", RED if rules.time_left < 10.0 else IVORY)
	_hint.text = message
	_round_roles.visible = hint_left > 0.0
	_fedya_line.text = fedya_line
	_flash.text = flash_text


func _update_skewer(rules: Rules, selected: int) -> void:
	var active := selected >= 0
	for i in 2:
		_side_bars[i].visible = active
		_side_labels[i].visible = active
	if not active:
		_skewer_title.text = "Свободный очаг"
		_skewer_state.text = "Ждём вторую партию"
		_skewer_state.add_theme_color_override("font_color", IVORY)
		return
	var skewer := rules.skewers[selected]
	_skewer_title.text = "Шампур %d · Зона «%s»" % [Rules.SCREEN_ORDER.find(selected) + 1, rules.zone_name(skewer.zone)]
	for i in 2:
		_side_bars[i].value = skewer.sides[i]
		_side_bars[i].queue_redraw()
	var facing := "к углям — сторона %s" % ["А", "Б"][skewer.facing]
	var state: String = rules.skewer_name(skewer)
	var color := IVORY
	if state == "Готов":
		color = GREEN
	elif state == "Подгорел":
		color = RED
	_skewer_state.text = "%s · %s\nСторона А %.0f%%   ·   Сторона Б %.0f%%" % [
		state, facing, minf(skewer.sides[0] / Rules.BURNT, 1.0) * 100.0,
		minf(skewer.sides[1] / Rules.BURNT, 1.0) * 100.0]
	_skewer_state.add_theme_color_override("font_color", color)


func show_results(title: String, lines: String, fedya: String) -> void:
	_round_layer.hide()
	_intro.hide()
	_pause.hide()
	_results.show()
	_result_title.text = title
	_result_lines.text = lines
	_result_fedya.text = fedya
	_again.grab_focus()


func show_pause(visible: bool, missing_pad: bool) -> void:
	_pause_title.text = "Геймпад отключён" if missing_pad else "Пауза"
	var controller_hint := "Подключите геймпад или играйте с клавиатуры\n" if missing_pad else ""
	_pause_instructions.text = controller_hint + "Esc / Options — продолжить\nEnter / ✕ — выйти во двор"
	_pause.visible = visible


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


func _button(parent: Control, y: float, value: String, accent: Color) -> Button:
	var button := Button.new()
	button.text = value
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_stylebox_override("normal", _style(Color("#20344a"), accent, 10, 2))
	button.add_theme_stylebox_override("hover", _style(Color("#2c4661"), accent, 10, 2))
	button.add_theme_stylebox_override("pressed", _style(Color("#152437"), accent, 10, 2))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, BLUE, 10, 2))
	_place(parent, button, Rect2(144, y, 400, 48))
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	return button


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
