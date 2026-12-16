extends OptionButton

signal quality_changed(quality: int)
signal save_failed

enum Quality { MINIMAL, LOW, MEDIUM, HIGH, ULTRA }
const PROFILES := ["Минимальная", "Низкая", "Средняя", "Высокая", "Ультра"]
const CONFIG := "user://dacha_graphics.cfg"
const Save := preload("res://scripts/game_save.gd")


static func read_quality() -> int:
	var config := ConfigFile.new()
	if config.load(CONFIG) == OK:
		# Existing saves use 0 for Low through 3 for Ultra. Minimal is -1 on disk.
		var saved: Variant = config.get_value("graphics", "quality", null)
		if saved is int and saved >= -1 and saved <= Quality.ULTRA - Quality.LOW:
			return saved + Quality.LOW
	# Some Windows drivers report Iris Xe as a discrete GPU.
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU \
			or "iris" in RenderingServer.get_video_adapter_name().to_lower():
		return Quality.MINIMAL
	return Quality.LOW


func _ready() -> void:
	custom_minimum_size = Vector2(210, 48)
	for label in PROFILES:
		add_item(label)
	for state in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, get_theme_stylebox(state, "Button"))
	var popup := get_popup()
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("211c17")
	panel.border_color = Color("846c4d")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(6)
	panel.set_content_margin_all(7)
	popup.add_theme_stylebox_override("panel", panel)
	popup.add_theme_stylebox_override("hover", get_theme_stylebox("hover", "Button"))
	popup.add_theme_color_override("font_color", Color("f5ead6"))
	popup.add_theme_constant_override("v_separation", 13)
	select(read_quality())
	item_selected.connect(_save)


func _save(index: int) -> void:
	var config := ConfigFile.new()
	config.set_value("graphics", "quality", index - Quality.LOW)
	if Save.write(config, CONFIG) != OK:
		select(read_quality())
		save_failed.emit()
		return
	quality_changed.emit(index)
