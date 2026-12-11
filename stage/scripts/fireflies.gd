## Светлячки: медленные тёплые точки, ярче 1.0, чтобы их подхватывал glow.
class_name Fireflies
extends CPUParticles3D

@export var area_extents := Vector3(9.0, 0.9, 3.0)
@export var glow_color := Color(1.6, 1.45, 0.55)


func _ready() -> void:
	amount = 45
	lifetime = 7.0
	preprocess = 7.0
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emission_box_extents = area_extents
	direction = Vector3(1, 0.3, 0)
	spread = 180.0
	gravity = Vector3.ZERO
	initial_velocity_min = 0.05
	initial_velocity_max = 0.2
	angular_velocity_min = 0.0
	scale_amount_min = 0.6
	scale_amount_max = 1.2

	var ramp := Gradient.new()
	ramp.set_color(0, Color(glow_color, 0.0))
	ramp.set_color(1, Color(glow_color, 0.0))
	ramp.add_point(0.2, Color(glow_color, 1.0))
	ramp.add_point(0.35, Color(glow_color, 0.25))
	ramp.add_point(0.55, Color(glow_color, 1.0))
	ramp.add_point(0.8, Color(glow_color, 0.3))
	color_ramp = ramp

	var dot := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	dot.gradient = g
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = dot
	var qm := QuadMesh.new()
	qm.size = Vector2(0.05, 0.05)
	qm.material = mat
	mesh = qm
