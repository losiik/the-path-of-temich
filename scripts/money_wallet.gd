extends Node3D

const Save := preload("res://scripts/game_save.gd")
const COLLECTED_SECTION := Save.COLLECTED

@export_range(1, 1000000) var goal: int = 1000
@export var chapter_id: StringName
var save_path := ""

@onready var balance_label: Label = %Balance
@onready var progress: ProgressBar = %Progress

var balance: int = 0
var _ledger := ConfigFile.new()
var _fill_tween: Tween


func load_checkpoint() -> Dictionary:
	return {
		"position": _ledger.get_value(Save.CHECKPOINT, "position", false),
		"angles": _ledger.get_value(Save.CHECKPOINT, "angles", false),
	}


func save_checkpoint(checkpoint: Dictionary) -> Error:
	_ledger.set_value(Save.CHECKPOINT, "started", true)
	_ledger.set_value(Save.CHECKPOINT, "position", checkpoint["position"])
	_ledger.set_value(Save.CHECKPOINT, "angles", checkpoint["angles"])
	return _save_wallet()


func _ready() -> void:
	if save_path.is_empty():
		save_path = Save.path_for(chapter_id if chapter_id != &"" else GameSession.active_chapter)
	_load_wallet()
	for pickup in $Pickups.get_children():
		if _ledger.has_section_key(COLLECTED_SECTION, String(pickup.name)):
			pickup.queue_free()
		else:
			pickup.connect(&"collected", _on_cash_collected)

	progress.max_value = goal
	progress.value = balance
	_update_balance_label()


func _on_cash_collected(pickup_id: String, amount: int) -> void:
	if amount <= 0 or _ledger.has_section_key(COLLECTED_SECTION, pickup_id):
		return

	_ledger.set_value(COLLECTED_SECTION, pickup_id, amount)
	balance += amount
	_save_wallet()
	_update_balance_label()
	if _fill_tween:
		_fill_tween.kill()
	_fill_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fill_tween.tween_property(progress, "value", float(mini(balance, goal)), 0.28)


func _load_wallet() -> void:
	var result := _ledger.load(save_path)
	if result == ERR_FILE_NOT_FOUND:
		return
	if result != OK:
		push_warning("Could not load money: %s" % error_string(result))
		_ledger.clear()
		return

	if _ledger.has_section(COLLECTED_SECTION):
		for pickup_id in _ledger.get_section_keys(COLLECTED_SECTION):
			var amount: Variant = _ledger.get_value(COLLECTED_SECTION, pickup_id)
			if amount is int and amount > 0:
				balance += amount
			else:
				_ledger.erase_section_key(COLLECTED_SECTION, pickup_id)


func _save_wallet() -> Error:
	var result := Save.write(_ledger, save_path)
	if result != OK:
		push_warning("Could not save money: %s" % error_string(result))
	return result


func _update_balance_label() -> void:
	balance_label.text = "%s / %s ₽" % [_format_amount(balance), _format_amount(goal)]


func _format_amount(amount: int) -> String:
	var digits := str(amount)
	for offset in range(digits.length() - 3, 0, -3):
		digits = digits.insert(offset, " ")
	return digits
