## Каждый кадр подстраивает свет на бойцах под картинку и рисует пятно тени под ногами.
## Бойцам нужен material_override = ShaderMaterial с fighter_integrate.gdshader (у каждого свой экземпляр).
class_name FighterLighting
extends Node

const BLOB_SHADER := preload("res://stage/shaders/blob_shadow.gdshader")

@export var backdrop: StageBackdrop
## Sprite3D или AnimatedSprite3D бойцов.
@export var fighters: Array[GeometryInstance3D] = []
## Сдвиг от нижнего края кадра спрайта до подошв (если внизу кадра есть пустые пиксели).
@export var feet_padding := 0.0
@export var light_min := 0.7
@export var light_max := 1.2
@export var smoothing := 6.0
## X крыльца в мире. Чем ближе боец, тем сильнее тёплый отсвет.
@export var porch_x := 0.0
@export var porch_radius := 6.0
@export var warm_max := 0.3
@export var blob_radius := 0.55
@export var blob_opacity := 0.75

var _levels: Array[float] = []
var _blobs: Array[MeshInstance3D] = []


func _ready() -> void:
	assert(backdrop != null, "FighterLighting: не задан backdrop")
	backdrop.ensure_built()
	var blob_mat := ShaderMaterial.new()
	blob_mat.shader = BLOB_SHADER
	blob_mat.set_shader_parameter("opacity", blob_opacity)
	for f in fighters:
		_levels.append(1.0)
		var blob := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(blob_radius * 2.0, blob_radius * 0.9)
		blob.mesh = pm
		blob.material_override = blob_mat
		blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(blob)
		_blobs.append(blob)


func feet_position(f: GeometryInstance3D) -> Vector3:
	var aabb := f.get_aabb()
	var local_bottom := Vector3(aabb.position.x + aabb.size.x * 0.5, aabb.position.y + feet_padding, 0.0)
	return f.global_transform * local_bottom


func _process(delta: float) -> void:
	var k := 1.0 - exp(-smoothing * delta)
	for i in fighters.size():
		var f := fighters[i]
		if f == null:
			continue
		var feet := feet_position(f)
		var ground := Vector3(feet.x, 0.0, feet.z)

		var luma := backdrop.sample_luma(ground)
		var t := inverse_lerp(backdrop.lawn_luma_low, backdrop.lawn_luma_high, luma)
		var target := lerpf(light_min, light_max, clampf(t, 0.0, 1.0))
		_levels[i] = lerpf(_levels[i], target, k)

		var mat := f.material_override as ShaderMaterial
		if mat:
			# Godot не передаёт кадр спрайта в material_override сам. Передаём вручную каждый кадр.
			mat.set_shader_parameter("texture_albedo", current_texture(f))
			mat.set_shader_parameter("region_uv", current_region_uv(f))
			mat.set_shader_parameter("light_level", _levels[i])
			var warm := clampf(1.0 - absf(feet.x - porch_x) / porch_radius, 0.0, 1.0) * warm_max
			mat.set_shader_parameter("warm_strength", warm)

		# Пятно тени: в прыжке меньше и светлее.
		var air := maxf(feet.y, 0.0)
		var s := 1.0 / (1.0 + air * 0.9)
		var blob := _blobs[i]
		blob.global_position = ground + Vector3(0.0, 0.006, 0.0)
		blob.scale = Vector3(s, 1.0, s)
		blob.transparency = 1.0 - s


## Текущий кадр спрайта как исходная текстура (до распаковки атласа).
static func current_frame(f: GeometryInstance3D) -> Texture2D:
	if f is AnimatedSprite3D:
		var a := f as AnimatedSprite3D
		if a.sprite_frames:
			return a.sprite_frames.get_frame_texture(a.animation, a.frame)
		return null
	if f is Sprite3D:
		return (f as Sprite3D).texture
	return null


## Прямоугольник кадра в атласе в UV (x0, y0, x1, y1). Для обычной текстуры — весь (0, 0, 1, 1).
static func current_region_uv(f: GeometryInstance3D) -> Vector4:
	var t := current_frame(f)
	if t is AtlasTexture:
		var at := t as AtlasTexture
		if at.atlas:
			var size := Vector2(at.atlas.get_width(), at.atlas.get_height())
			var r := at.region
			return Vector4(r.position.x / size.x, r.position.y / size.y, r.end.x / size.x, r.end.y / size.y)
	return Vector4(0.0, 0.0, 1.0, 1.0)


## Текстура, из которой сейчас рисуется спрайт (для атласа — весь атлас: UV спрайт считает сам).
static func current_texture(f: GeometryInstance3D) -> Texture2D:
	var t: Texture2D = null
	if f is AnimatedSprite3D:
		var a := f as AnimatedSprite3D
		if a.sprite_frames:
			t = a.sprite_frames.get_frame_texture(a.animation, a.frame)
	elif f is Sprite3D:
		t = (f as Sprite3D).texture
	if t is AtlasTexture:
		t = (t as AtlasTexture).atlas
	return t
