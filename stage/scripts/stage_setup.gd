## Один узел, который собирает всю сцену: задник, траву, свет, тени, туман, светлячков, пост-обработку.
## Добавь Node3D со этим скриптом в сцену боя, заполни экспортные поля. Больше ничего строить не нужно.
class_name StageSetup
extends Node3D

@export_group("Картинка")
@export var bg_texture: Texture2D
@export_range(0.3, 0.98) var seam_row := 0.68

@export_group("Камера в покое")
@export var rest_camera_position := Vector3(0.0, 1.1, 5.9)
@export var camera_fov_deg := 30.0

@export_group("Бойцы")
@export var fighter_a: GeometryInstance3D
@export var fighter_b: GeometryInstance3D
## Камера боя. Если у неё уже есть своя логика следования, оставь пустым и не используй StageCamera.
@export var camera: Camera3D
@export var porch_x := -0.3

@export_group("Эффекты")
@export var enable_grass := true
@export var grass_count := 40000
@export var enable_fog := true
@export var enable_fireflies := true
@export var enable_moon_shadows := true
@export var enable_post := true
## Слой CanvasLayer для пост-обработки. HUD должен быть на слое выше.
@export var post_canvas_layer := 5

const FIGHTER_SHADER := preload("res://stage/shaders/fighter_integrate.gdshader")
const CATCHER_SHADER := preload("res://stage/shaders/shadow_catcher.gdshader")
const POST_SHADER := preload("res://stage/shaders/post_grade.gdshader")

var backdrop: StageBackdrop


func _ready() -> void:
	_build_environment()

	backdrop = StageBackdrop.new()
	backdrop.name = "Backdrop"
	backdrop.bg_texture = bg_texture
	backdrop.seam_row = seam_row
	backdrop.rest_camera_position = rest_camera_position
	backdrop.camera_fov_deg = camera_fov_deg
	add_child(backdrop)
	backdrop.ensure_built()

	var fighters: Array[GeometryInstance3D] = []
	for f in [fighter_a, fighter_b]:
		if f == null:
			continue
		var m := ShaderMaterial.new()
		m.shader = FIGHTER_SHADER
		f.material_override = m
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if f is SpriteBase3D:
			(f as SpriteBase3D).billboard = BaseMaterial3D.BILLBOARD_DISABLED
		fighters.append(f)

	var fl := FighterLighting.new()
	fl.name = "FighterLighting"
	fl.backdrop = backdrop
	fl.fighters = fighters
	fl.porch_x = porch_x
	add_child(fl)

	if enable_grass:
		var grass := GrassField.new()
		grass.name = "Grass"
		grass.backdrop = backdrop
		grass.count = grass_count
		add_child(grass)

	if enable_fog:
		var fog := GroundFogLayer.new()
		fog.name = "GroundFog"
		fog.backdrop = backdrop
		add_child(fog)

	if enable_fireflies:
		var ff := Fireflies.new()
		ff.name = "Fireflies"
		ff.position = Vector3(0.0, 1.0, -2.0)
		add_child(ff)

	if enable_moon_shadows:
		_build_moon()

	if enable_post:
		var cl := CanvasLayer.new()
		cl.name = "PostLayer"
		cl.layer = post_canvas_layer
		add_child(cl)
		var cr := ColorRect.new()
		cr.set_anchors_preset(Control.PRESET_FULL_RECT)
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pm := ShaderMaterial.new()
		pm.shader = POST_SHADER
		cr.material = pm
		cl.add_child(cr)

	if camera:
		camera.position = rest_camera_position
		camera.rotation = Vector3.ZERO
		camera.fov = camera_fov_deg
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		if camera is StageCamera:
			var sc := camera as StageCamera
			sc.rest_position = rest_camera_position
			sc.fov_far = camera_fov_deg
			sc.fighter_a = fighter_a
			sc.fighter_b = fighter_b
			var vs := get_viewport().get_visible_rect().size
			sc.max_pan = backdrop.max_camera_pan(vs.x / vs.y)
			print("StageSetup: wall_z = %.2f, max_pan = %.2f" % [backdrop.wall_z, sc.max_pan])


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.015, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.1, 0.13, 0.22)
	# Linear сохраняет цвета картинки как есть. Filmic/ACES/AgX её перекрасят.
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var we := WorldEnvironment.new()
	we.name = "StageEnvironment"
	we.environment = env
	add_child(we)


func _build_moon() -> void:
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.7, 0.8, 1.0)
	moon.shadow_enabled = true
	moon.shadow_opacity = 1.0
	moon.directional_shadow_max_distance = 30.0
	add_child(moon)
	# Луна сзади-справа-сверху, как на картинке: тени от деревьев идут вперёд-влево.
	moon.look_at_from_position(Vector3.ZERO, Vector3(-0.55, -0.7, 0.55), Vector3.UP)

	var catcher := MeshInstance3D.new()
	catcher.name = "ShadowCatcher"
	var pm := PlaneMesh.new()
	pm.size = Vector2(30.0, 12.0)
	catcher.mesh = pm
	catcher.position = Vector3(0.0, 0.003, -1.0)
	var cm := ShaderMaterial.new()
	cm.shader = CATCHER_SHADER
	catcher.material_override = cm
	catcher.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(catcher)
