extends StaticBody3D

@export var idle_animation: StringName = &"Idle"


func _ready() -> void:
	var animations: AnimationPlayer = $Model/AnimationPlayer
	animations.play(idle_animation)
	animations.advance(0.0)
