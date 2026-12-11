## Задник сцены из одной картинки (референса).
## Строит землю и вертикальный «задник», проецирует на них картинку из точки камеры в покое.
## В покое камера видит картинку один в один. При движении камеры земля даёт честный параллакс.
class_name StageBackdrop
extends Node3D

const PROJECTION_SHADER := preload("res://stage/shaders/stage_projection.gdshader")

@export var bg_texture: Texture2D
## Камера в покое. Должна совпадать с начальной позицией игровой камеры.
@export var rest_camera_position := Vector3(0.0, 1.1, 5.9)
@export var rest_camera_rotation_deg := Vector3(0.0, 0.0, 0.0)
## Вертикальный FOV камеры в покое (Camera3D.fov при keep_aspect = KEEP_HEIGHT).
@export var camera_fov_deg := 30.0
## Строка картинки (0 верх, 1 низ), где газон уходит в задник. Ставь чуть ниже основания ствола сосны.
@export_range(0.3, 0.98) var seam_row := 0.68
@export var ground_front_z := 7.0
@export var stage_half_width := 40.0
@export var wall_height := 40.0
@export var exposure := 1.0
@export var warm_boost := 2.0

var projector_vp: Projection
var wall_z := 0.0
var lawn_luma_low := 0.03
var lawn_luma_high := 0.15

var _image: Image
var _material: ShaderMaterial
var _built := false


func _ready() -> void:
	ensure_built()


func ensure_built() -> void:
	if _built:
		return
	_built = true
	assert(bg_texture != null, "StageBackdrop: не задан bg_texture")
	_compute_projector()
	_build_geometry()
	_load_image()


func rest_transform() -> Transform3D:
	var r := rest_camera_rotation_deg
	var b := Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z)))
	return Transform3D(b, rest_camera_position)


func _compute_projector() -> void:
	var aspect := float(bg_texture.get_width()) / float(bg_texture.get_height())
	var proj := Projection.create_perspective(camera_fov_deg, aspect, 0.05, 1000.0)
	var rt := rest_transform()
	projector_vp = proj * Projection(rt.affine_inverse())

	# Где строка seam_row (по центру кадра) пересекает землю y = 0. Там ставим задник.
	var ndc_y := 1.0 - 2.0 * seam_row
	var t := tan(deg_to_rad(camera_fov_deg) * 0.5)
	var dir := (rt.basis * Vector3(0.0, ndc_y * t, -1.0)).normalized()
	if dir.y > -0.0001:
		push_error("StageBackdrop: seam_row выше горизонта, задник не построить. Увеличь seam_row или опусти камеру.")
		wall_z = rt.origin.z - 15.0
		return
	var dist := -rt.origin.y / dir.y
	wall_z = (rt.origin + dir * dist).z


func _build_geometry() -> void:
	_material = ShaderMaterial.new()
	_material.shader = PROJECTION_SHADER
	_material.set_shader_parameter("bg_tex", bg_texture)
	_material.set_shader_parameter("projector_vp", projector_vp)
	_material.set_shader_parameter("exposure", exposure)
	_material.set_shader_parameter("warm_boost", warm_boost)

	var ground := MeshInstance3D.new()
	ground.name = "BackdropGround"
	var pm := PlaneMesh.new()
	pm.size = Vector2(stage_half_width * 2.0, ground_front_z - wall_z)
	ground.mesh = pm
	ground.position = Vector3(0.0, 0.0, (ground_front_z + wall_z) * 0.5)
	ground.material_override = _material
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)

	var wall := MeshInstance3D.new()
	wall.name = "BackdropWall"
	var qm := QuadMesh.new()
	qm.size = Vector2(stage_half_width * 2.0, wall_height)
	wall.mesh = qm
	wall.position = Vector3(0.0, wall_height * 0.5, wall_z)
	wall.material_override = _material
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wall)


func _load_image() -> void:
	_image = bg_texture.get_image()
	if _image.is_compressed():
		_image.decompress()
	# Диапазон яркости газона: нижняя часть картинки, 10-й и 90-й перцентили.
	var lums: Array[float] = []
	var w := _image.get_width()
	var h := _image.get_height()
	for yi in range(0, 24):
		var y := int(lerp(0.75, 0.97, yi / 23.0) * (h - 1))
		for xi in range(0, 48):
			var x := int(lerp(0.2, 0.8, xi / 47.0) * (w - 1))
			lums.append(_image.get_pixel(x, y).get_luminance())
	lums.sort()
	lawn_luma_low = lums[int(lums.size() * 0.1)]
	lawn_luma_high = lums[int(lums.size() * 0.9)]


## UV картинки для точки мира (0..1, может выйти за пределы).
func world_to_bg_uv(p: Vector3) -> Vector2:
	var clip := projector_vp * Vector4(p.x, p.y, p.z, 1.0)
	return Vector2(clip.x / clip.w * 0.5 + 0.5, 0.5 - clip.y / clip.w * 0.5)


## Средняя яркость картинки вокруг точки на земле (окно 9x9 пикселей).
func sample_luma(p: Vector3) -> float:
	if _image == null:
		return 0.5
	var uv := world_to_bg_uv(p)
	var w := _image.get_width()
	var h := _image.get_height()
	var cx := clampi(int(uv.x * w), 4, w - 5)
	var cy := clampi(int(uv.y * h), 4, h - 5)
	var sum := 0.0
	for dy in range(-4, 5, 2):
		for dx in range(-4, 5, 2):
			sum += _image.get_pixel(cx + dx, cy + dy).get_luminance()
	return sum / 25.0


## Насколько камера может уйти по X, не показав край картинки.
## Если картинку не расширяли по бокам (16:9), вернёт 0: камера должна стоять на месте.
func max_camera_pan(view_aspect := 16.0 / 9.0) -> float:
	var img_aspect := float(bg_texture.get_width()) / float(bg_texture.get_height())
	var dist := rest_camera_position.z - wall_z
	return maxf(0.0, dist * tan(deg_to_rad(camera_fov_deg) * 0.5) * (img_aspect - view_aspect) * 0.9)


## Применить параметры проектора к любому ShaderMaterial с uniform bg_tex и projector_vp.
func apply_projector(mat: ShaderMaterial) -> void:
	ensure_built()
	mat.set_shader_parameter("bg_tex", bg_texture)
	mat.set_shader_parameter("projector_vp", projector_vp)
