extends Node

signal disconnected
signal devices_changed

var _pads: Array[int] = [-1, -1]
var _trigger_down := [false, false]
var _had_pair := false


func _ready() -> void:
	_assign(Input.get_connected_joypads())
	Input.joy_connection_changed.connect(_connection_changed)


func _assign(devices: Array[int]) -> void:
	# With one pad the first player keeps the keyboard and mouse.
	_had_pair = devices.size() >= 2
	_pads.fill(-1)
	if _had_pair:
		_pads[0] = devices[0]
		_pads[1] = devices[1]
	elif not devices.is_empty():
		_pads[1] = devices[0]
	_trigger_down.fill(false)


func _connection_changed(device: int, connected: bool) -> void:
	var slot := _pads.find(device)
	if connected:
		if slot >= 0 or -1 not in _pads:
			return
		if not _had_pair and has_pad(1):
			var pair: Array[int] = [_pads[1], device]
			_assign(pair)
		else:
			# Do not move a surviving player to the other side on reconnect.
			slot = 1 if _pads[1] < 0 else 0
			_pads[slot] = device
	elif slot >= 0:
		_pads[slot] = -1
		_trigger_down[slot] = false
		disconnected.emit()
	else:
		return
	devices_changed.emit()


func has_pad(slot: int) -> bool:
	return _pads[slot] >= 0


func device(slot: int) -> int:
	return _pads[slot]


func slot_for(event: InputEvent) -> int:
	if event is InputEventJoypadMotion or event is InputEventJoypadButton:
		return _pads.find(event.device)
	return -1


func trigger_pressed(event: InputEvent, slot: int) -> bool:
	if slot < 0 or event is not InputEventJoypadMotion or event.axis != JOY_AXIS_TRIGGER_RIGHT:
		return false
	if event.axis_value < 0.25:
		_trigger_down[slot] = false
	if _trigger_down[slot] or event.axis_value < 0.5:
		return false
	_trigger_down[slot] = true
	return true


func stick(slot: int, right := false) -> Vector2:
	var device := _pads[slot]
	if device < 0:
		return Vector2.ZERO
	var v := Vector2(
		Input.get_joy_axis(device, JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X),
		Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y if right else JOY_AXIS_LEFT_Y))
	return v.normalized() * clampf((v.length() - 0.2) / 0.8, 0.0, 1.0)


func horizontal(slot: int, left: Key, right: Key) -> float:
	var keys := int(Input.is_physical_key_pressed(right)) - int(Input.is_physical_key_pressed(left))
	var device := _pads[slot]
	if device < 0 or keys != 0:
		return keys
	var dpad := int(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT)) \
			- int(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT))
	return dpad if dpad != 0 else stick(slot).x


func guarding(slot: int) -> bool:
	if Input.is_physical_key_pressed(KEY_S if slot == 0 else KEY_DOWN):
		return true
	var device := _pads[slot]
	return device >= 0 and (Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT) > 0.35 \
			or Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_DOWN) or stick(slot).y > 0.62)
