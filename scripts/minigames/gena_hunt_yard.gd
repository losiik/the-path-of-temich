extends Node2D

# Use the same stepped clock for the flame, its light and the wind. No
# animations run on global shader time while the match is paused.
const FIRELIGHT := [0.95, 1.0, 0.85, 0.89, 0.98, 0.92, 0.83, 0.89, 1.0, 0.94, 0.79, 0.88]

@onready var _stars := $Stars
@onready var _horizon: Sprite2D = $Horizon
@onready var _grove: Sprite2D = $Grove
@onready var _conifers: Sprite2D = $Conifers
@onready var _birch: Sprite2D = $Birch
@onready var _pine: Sprite2D = $PineCrown
@onready var _flame: Sprite2D = $Campfire/Flame
@onready var _glow: Sprite2D = $Campfire/Glow
@onready var _fire_pool: Sprite2D = $Campfire/LightOnGrass
@onready var _lantern: Sprite2D = $Gazebo/Lantern
@onready var _lantern_pool: Sprite2D = $Gazebo/LightOnGrass
@onready var _grass: Sprite2D = %Grass
@onready var _field_grass: Sprite2D = %FieldGrass

var _elapsed := 0.0


func set_field(active: bool, paused: bool) -> void:
	_field_grass.visible = active
	_grass.visible = not active
	set_process(not paused)


func _process(delta: float) -> void:
	_elapsed = fmod(_elapsed + delta, 48.0)
	_stars.advance(delta)
	var wind := int(_elapsed * 3)
	_horizon.frame = wind % _horizon.vframes
	_grove.frame = (wind + 3) % _grove.vframes
	_conifers.frame = (wind + 5) % _conifers.vframes
	_birch.frame = (wind + 2) % _birch.vframes
	_pine.frame = int(_elapsed * 2) % _pine.vframes
	_grass.frame = int(_elapsed * 5) % _grass.vframes
	_field_grass.frame = _grass.frame

	var frame := int(_elapsed * 9) % _flame.vframes
	_flame.frame = frame
	_glow.modulate.a = FIRELIGHT[frame]
	_fire_pool.modulate.a = FIRELIGHT[frame]
	_lantern.modulate.a = 0.91 + 0.07 * sin(_elapsed * TAU / 4.0)
	_lantern_pool.modulate.a = _lantern.modulate.a
