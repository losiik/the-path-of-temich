extends Area3D

signal collected(pickup_id: String, amount: int)

@export_range(1, 1000) var amount: int = 100

@onready var visual: Node3D = $Visual

var _hover_time: float = 0.0
var _collected := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_hover_time += delta
	visual.rotation.y = fposmod(_hover_time * 1.8, TAU)
	visual.position.y = sin(_hover_time * 2.8) * 0.07


func _on_body_entered(body: Node3D) -> void:
	if _collected or not (body is CharacterBody3D):
		return

	_collected = true
	collected.emit(String(name), amount)
	queue_free()
