## Несколько карточек стелющегося тумана на разной глубине.
class_name GroundFogLayer
extends Node3D

const FOG_SHADER := preload("res://stage/shaders/ground_fog.gdshader")

@export var backdrop: StageBackdrop
## Глубины карточек (z). Карточки дальше шва задника автоматически подтягиваются вперёд.
@export var depths: PackedFloat32Array = PackedFloat32Array([-1.0, -2.6, -4.2])
@export var width := 34.0
@export var height := 1.1
@export var density := 0.13
@export var fog_color := Color(0.55, 0.66, 0.82)


func _ready() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.006
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	var limit := -1.0e9
	if backdrop:
		backdrop.ensure_built()
		limit = backdrop.wall_z + 0.6
	for i in depths.size():
		var mat := ShaderMaterial.new()
		mat.shader = FOG_SHADER
		mat.set_shader_parameter("noise_tex", tex)
		mat.set_shader_parameter("density", density * (1.0 + 0.25 * i))
		mat.set_shader_parameter("fog_color", fog_color)
		mat.set_shader_parameter("phase", 0.31 * i)
		mat.set_shader_parameter("scroll", Vector2(0.010 + 0.004 * i, 0.0))
		var card := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(width, height)
		card.mesh = qm
		card.material_override = mat
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.position = Vector3(0.0, height * 0.5, maxf(depths[i], limit))
		add_child(card)
