## Объёмная трава перед задником. Цвет травинок берётся из картинки, поэтому совпадает с газоном.
class_name GrassField
extends MultiMeshInstance3D

const GRASS_SHADER := preload("res://stage/shaders/grass_blades.gdshader")

@export var backdrop: StageBackdrop
@export var count := 40000
@export var x_range := Vector2(-14.0, 14.0)
## Ближний к камере край травы (z). Камера в покое стоит примерно на z = 5.9.
@export var z_near := 3.5
## Насколько не доводить траву до шва задника.
@export var far_margin := 0.5
@export var height_range := Vector2(0.06, 0.16)
@export var blade_width := 0.012
@export var random_seed := 7


func _ready() -> void:
	assert(backdrop != null, "GrassField: не задан backdrop")
	backdrop.ensure_built()
	var mat := ShaderMaterial.new()
	mat.shader = GRASS_SHADER
	backdrop.apply_projector(mat)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var z_far := backdrop.wall_z + far_margin
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _make_blade_mesh()
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	for i in count:
		var x := rng.randf_range(x_range.x, x_range.y)
		# Ближе к камере травы больше: там её видно лучше всего.
		var z := lerpf(z_far, z_near, pow(rng.randf(), 0.6))
		var h := rng.randf_range(height_range.x, height_range.y)
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		b = b * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))
		b = b * Basis.from_scale(Vector3(1.0, h, 1.0))
		mm.set_instance_transform(i, Transform3D(b, Vector3(x, 0.0, z)))
	multimesh = mm


func _make_blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 4
	for i in seg:
		var t0 := float(i) / seg
		var t1 := float(i + 1) / seg
		var w0 := blade_width * 0.5 * (1.0 - t0)
		var w1 := blade_width * 0.5 * (1.0 - t1)
		var z0 := 0.02 * t0 * t0
		var z1 := 0.02 * t1 * t1
		var a := Vector3(-w0, t0, z0)
		var b := Vector3(w0, t0, z0)
		var c := Vector3(w1, t1, z1)
		var d := Vector3(-w1, t1, z1)
		for v in [[a, t0], [b, t0], [c, t1], [a, t0], [c, t1], [d, t1]]:
			st.set_normal(Vector3(0, 0, 1))
			st.set_uv(Vector2(0.5, v[1]))
			st.add_vertex(v[0])
	return st.commit()
