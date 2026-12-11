extends Node3D

const FOLIAGE_SHADER := preload("res://scenes/minigames/night_yard_foliage.gdshader")

@export var plant_library: PackedScene
@onready var large_trees: Node3D = $LargeTrees
@onready var bushes: Node3D = $Bushes
@onready var grass_layer: Node3D = $Grass
@onready var flowers: Node3D = $Flowers
@onready var details: Node3D = $Details

var rng := RandomNumberGenerator.new()
var meshes: Dictionary[String, Mesh] = {}


func _ready() -> void:
	rng.seed = 69287
	var library := plant_library.instantiate()
	for plant in library.find_children("*", "MeshInstance3D", true, false):
		meshes[String(plant.name)] = plant.mesh
	library.free()
	var crown := $LargeTrees/ScotsPine/PineCrown as MeshInstance3D
	var pine_mat := ShaderMaterial.new()
	pine_mat.shader = FOLIAGE_SHADER
	pine_mat.set_shader_parameter("foliage", crown.mesh.surface_get_material(0).albedo_texture)
	pine_mat.set_shader_parameter("grass", 0.0)
	pine_mat.set_shader_parameter("cutout", true)
	crown.material_override = pine_mat
	_plant_trees(pine_mat)
	_plant_beds()
	_scatter_grass()
	_scatter_clover()


func _plant(name_of_mesh: String, group: Node3D, at: Vector3, proportions: Vector3, yaw: float, shade := Color.WHITE) -> void:
	var plant := MeshInstance3D.new()
	plant.mesh = meshes[name_of_mesh]
	plant.position = at
	plant.scale = proportions
	plant.rotation.y = yaw
	plant.lod_bias = 0.85
	plant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shade != Color.WHITE:
		for i in plant.mesh.get_surface_count():
			var source := plant.mesh.surface_get_material(i) as StandardMaterial3D
			if source:
				var colored := source.duplicate() as StandardMaterial3D
				colored.albedo_color *= shade
				plant.set_surface_override_material(i, colored)
	group.add_child(plant)


func _plant_trees(pine_mat: ShaderMaterial) -> void:
	# Tight silhouettes by the house. Photographic sprays fill out the
	# silhouettes between the sculpted branches of the three fir variants.
	_plant("Fir01", large_trees, Vector3(-5.88, 0, -3.37), Vector3(1.86, 3.15, 1.88), 1.4, Color("#bbc7a4"))
	_plant("Fir02", large_trees, Vector3(-4.63, 0, -3.19), Vector3(1.98, 3.59, 1.69), 3.2, Color("#a6b699"))
	_plant("Fir03", large_trees, Vector3(-7.07, 0, -3.64), Vector3(2.46, 5.05, 2.31), 0.4, Color("#a8b598"))
	_plant("Fir02", large_trees, Vector3(-8.33, 0, -4.25), Vector3(2.43, 3.22, 2.64), 2.8, Color("#8c9c7a"))
	var needles := pine_mat.duplicate() as ShaderMaterial
	needles.set_shader_parameter("foliage_tint", Vector3(0.81, 1.16, 0.68))
	_crown_volume(Vector3(-5.88, 0.06, -3.37), 3.78, 0.78, needles)
	_crown_volume(Vector3(-4.63, 0.09, -3.19), 3.36, 0.82, needles)
	_crown_volume(Vector3(-7.07, 0.13, -3.64), 3.52, 0.72, needles)
	_crown_volume(Vector3(-8.33, 0.11, -4.25), 3.17, 0.79, needles)

	var grove := [
		Vector3(6.6,0,-10.9), Vector3(10.2,0,-15.0), Vector3(1.3,0,-17.1),
		Vector3(5.5,0,-19.3), Vector3(12.1,0,-9.6), Vector3(15.1,0,-16.3),
		Vector3(17.2,0,-21.4), Vector3(-3.9,0,-18.7), Vector3(-9.0,0,-14.5),
		Vector3(7.5,0,-6.9), Vector3(13.5,0,-5.7), Vector3(19.2,0,-12.1),
	]
	for i in grove.size():
		var s := rng.randf_range(3.3, 5.9)
		_plant("Conifer%02d" % (i % 3 + 1), large_trees, grove[i],
			Vector3(s*0.87, s * rng.randf_range(1.45, 1.87), s),
			rng.randf_range(0, TAU), Color("#829181"))
	for i in 5:
		var at: Vector3 = [Vector3(3.21,0,-12.1),Vector3(-.25,0,-10.7),Vector3(8.82,0,-8.7),
			Vector3(14.55,0,-13.1),Vector3(3.26,0,-19.2),Vector3(-8.8,0,-14.5)][i]
		_plant("Deciduous01", large_trees, at, Vector3.ONE*rng.randf_range(0.90,1.58),
			rng.randf_range(0.0,TAU), Color("#859987"))


func _crown_volume(at: Vector3, height: float, width: float, material: ShaderMaterial) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for _spray in 410:
		var level := rng.randf_range(0.07, 0.99)
		var angle := rng.randf_range(0.0, TAU)
		var radius := width * pow(1.0-level, 0.64) * rng.randf_range(0.55, 1.16)
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var center := outward * radius + Vector3(rng.randf_range(-.075,.075), level*height, 0.0)
		var reach := rng.randf_range(0.36,0.69) * pow(1.06-level,0.40)
		var tip := center + outward*reach*0.68 + Vector3.UP*reach
		var bend := tip-center
		var cross := bend.cross(Vector3.UP).normalized().rotated(bend.normalized(),rng.randf_range(-1.3,1.3))
		var wide := cross*reach*.35
		var shade := Color(0.81,0.88,0.75).lerp(Color(1.12,1.06,0.87), rng.randf())
		var points := [center-wide, center+wide, tip+wide, tip-wide]
		var coords := [Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]
		for i: int in [0,1,2,0,2,3]:
			surface.set_uv(coords[i])
			surface.set_color(shade)
			surface.add_vertex(points[i])
	surface.generate_normals()
	var patch := MeshInstance3D.new()
	patch.mesh = surface.commit()
	patch.material_override = material
	patch.position = at
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	large_trees.add_child(patch)


func _plant_beds() -> void:
	const BEDS := [
		Vector3(-6.7,0,-2.16),Vector3(-5.22,0,-2.51),Vector3(-3.97,0,-4.05),
		Vector3(0.78,0,-4.11),Vector3(1.38,0,-4.80),Vector3(2.29,0,-5.83),
		Vector3(3.2,0,-6.45),Vector3(4.5,0,-7.0),Vector3(5.7,0,-7.25),
		Vector3(6.92,0,-5.46),Vector3(7.72,0,-4.93),Vector3(8.13,0,-6.02),
		Vector3(9.58,0,-4.47),Vector3(11.9,0,-4.07),Vector3(13.2,0,-3.94),
		Vector3(12.7,0,-1.2),Vector3(15.3,0,-1.7),Vector3(-9.9,0,-2.7),
		Vector3(2.3,0,-9.0),Vector3(7.2,0,-9.5),Vector3(4.4,0,-11.2),
		Vector3(9.6,0,-8.2),Vector3(14.5,0,-7.0),Vector3(11.5,0,-9.7),
	]
	for i in BEDS.size():
		var at: Vector3 = BEDS[i]
		var s := rng.randf_range(1.50, 3.70)
		if i >= 6:
			s *= 1.45
		for offset in 2:
			var spread := Vector3(rng.randf_range(-.48,.48), 0, rng.randf_range(-.63,.63))
			_plant("Shrub%02d" % ((i+offset)%5+1), bushes, at+spread,
				Vector3(s*1.15,s,s), rng.randf_range(0,TAU), Color("#a8b195"))
	for i in 14:
		var at: Vector3 = BEDS[i] + Vector3(rng.randf_range(-0.9,0.9), 0, .35)
		_plant("Fern%02d" % (i%4+1), details, at, Vector3.ONE*rng.randf_range(.62,1.15),
			rng.randf_range(0,TAU), Color("#b7c8a9"))
	for at: Vector3 in [Vector3(-4.5,0,3.8), Vector3(5.38,0,3.2), Vector3(2.47,0,-1.72), Vector3(-1.4,0,-2.57), Vector3(6.8,0,-.8)]:
		_plant("Rock01", details, at-Vector3.UP*.021, Vector3.ONE*rng.randf_range(.59,1.19), rng.randf_range(0,TAU))


func _scatter_grass() -> void:
	for index in 6:
		var source := meshes["Grass%02d" % (4+index)]
		var grass_material := ShaderMaterial.new()
		grass_material.shader = FOLIAGE_SHADER
		grass_material.set_shader_parameter("foliage", source.surface_get_material(0).albedo_texture)
		grass_material.set_shader_parameter("cutout", true)
		var transforms: Array[Transform3D] = []
		var shades: Array[Color] = []
		for _point in 1750:
			var x := rng.randf_range(-13.0, 15.0)
			var z := rng.randf_range(-8.6, 8.0)
			if x < .55 and z < -3.0:
				continue
			var fight := absf(x) < 5.2 and absf(z-1.2) < 1.25
			var path := absf(x+.21-.22*sin(z*1.1)) < .42 and z < .5
			if (fight or path) and rng.randf() < .49:
				continue
			var tall := rng.randf_range(.46, .74) if fight else rng.randf_range(.79, 1.58)
			var width := rng.randf_range(.83, 1.55)
			var basis := Basis(Vector3.UP, rng.randf_range(0,TAU)).scaled(Vector3(width,tall,width))
			transforms.append(Transform3D(basis,Vector3(x,-.018,z)))
			shades.append(Color("#a4a78a").lerp(Color("#ebeac4"),rng.randf()))
		_multimesh(grass_layer, source, grass_material, transforms, shades)


func _scatter_clover() -> void:
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Small three-leaf forms, each around a shared stem, and a white blossom head.
	for j in 3:
		var a := j * TAU / 3.0
		var along := Vector3(sin(a),0,cos(a))
		var across := Vector3(-along.z,0,along.x)
		var center := Vector3(0,.036,0) + along * .019
		_triangle(geometry, center-along*.016, center+across*.012, center+along*.016, Color("#697f47"))
		_triangle(geometry, center-along*.016, center+along*.016, center-across*.012, Color("#697f47"))
	var apex := Vector3(.012,.076,.008)
	for i in 9:
		var a := i*TAU/9.0
		var b := (i+1)*TAU/9.0
		var edge := apex+Vector3(sin(a)*.015,-.008,cos(a)*.015)
		var next := apex+Vector3(sin(b)*.015,-.008,cos(b)*.015)
		_triangle(geometry, apex, edge, next, Color("#e0dbc1"))
		_triangle(geometry, apex-Vector3.UP*.021, next, edge, Color("#b6a78e"))
	_triangle(geometry, Vector3.ZERO, apex-Vector3.UP*.008, Vector3(.008,0,0), Color("#577134"))
	geometry.generate_normals()
	var surface := StandardMaterial3D.new()
	surface.vertex_color_use_as_albedo = true
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.roughness = 0.9
	var transforms: Array[Transform3D] = []
	var shades: Array[Color] = []
	for patch: Vector3 in [Vector3(-3.2,0,3.9),Vector3(-5.3,0,2.4),Vector3(3.8,0,3.4),Vector3(5.15,0,-.65),Vector3(-2.2,0,-1.24),Vector3(.68,0,-2.76),Vector3(2.9,0,2.7),Vector3(-7.6,0,1.5)]:
		for _plant_index in rng.randi_range(10,25):
			var spread := Vector3(rng.randfn(0,.49),-.016,rng.randfn(0,.35))
			var size := rng.randf_range(.7, 1.40)
			transforms.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*size), patch+spread))
			shades.append(Color.WHITE.lerp(Color("#ddc9aa"),rng.randf()))
	_multimesh(flowers, geometry.commit(), surface, transforms, shades)


func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_color(color)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)


func _multimesh(layer: Node3D, mesh: Mesh, surface: Material, transforms: Array[Transform3D], shades: Array[Color]) -> void:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = mesh
	instances.instance_count = transforms.size()
	for i in transforms.size():
		instances.set_instance_transform(i, transforms[i])
		instances.set_instance_color(i, shades[i])
	var patch := MultiMeshInstance3D.new()
	patch.multimesh = instances
	patch.material_override = surface
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.add_child(patch)
