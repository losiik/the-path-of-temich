extends StaticBody3D


func _ready() -> void:
	var animations: AnimationPlayer = $Model/AnimationPlayer
	animations.play(&"Idle")
	animations.advance(0.0)
