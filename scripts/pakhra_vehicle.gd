extends MeshInstance3D

const Body := preload("res://scripts/pakhra_body.gd")
const Kind := Body.Kind

# Lateral position, height and inset from the bumper at the lens.
const HEADLIGHTS := {
	Kind.SEDAN: Vector3(0.65, 0.80, 0.12),
	Kind.HATCH: Vector3(0.67, 0.76, 0.12),
	Kind.SUV: Vector3(0.68, 1.02, 0.17),
	Kind.VAN: Vector3(0.79, 1.18, 0.09),
}
const TAIL_LIGHTS := {
	Kind.SEDAN: Vector3(0.67, 0.96, 0.09),
	Kind.SUV: Vector3(0.68, 1.15, 0.15),
	Kind.TRUCK: Vector3(0.91, 0.93, 0.13),
	Kind.TRACTOR: Vector3(0.78, 2.08, 0.19),
}

var _wheels: Array[Node3D] = []
var rear_offset: float


func _init(kind: int, approaching: bool, shadow: MeshInstance3D, impact_depth: float = 0.0) -> void:
	mesh = Body.new().build(kind, self)
	for child in get_children():
		_wheels.append(child)
	var bounds := mesh.get_aabb()
	# Keep the rear bumper at the original point of impact, including on the long truck.
	rear_offset = maxf(0.0, -bounds.position.z - impact_depth)
	var contact := MeshInstance3D.new()
	contact.mesh = shadow.mesh
	contact.material_override = shadow.material_override
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contact.position.y = 0.015
	contact.scale = Vector3(bounds.size.x * 0.66, 1, bounds.size.z * 0.5)
	add_child(contact)
	var pos: Vector3 = HEADLIGHTS[kind] if approaching else TAIL_LIGHTS[kind]
	var front := bounds.end.z - pos.z if approaching else bounds.position.z + pos.z
	for side: int in [-1, 1]:
		_lamp(Vector3(side * pos.x, pos.y, front), approaching)
	if kind == Kind.TRACTOR:
		_beacon()


func roll(metres: float) -> void:
	for wheel in _wheels:
		wheel.rotation.x += metres / wheel.position.y


func fade_after_pass(gap: float, impact_depth: float) -> void:
	# After clearing the collision zone a tall truck could pass through the chase camera.
	var fade := smoothstep(impact_depth, impact_depth + 1.8, -gap)
	if fade == transparency:
		return
	transparency = fade
	for part: MeshInstance3D in get_children():
		part.transparency = fade


func _lamp(pos: Vector3, approaching: bool) -> void:
	var lens := MeshInstance3D.new()
	var globe := SphereMesh.new()
	globe.radial_segments = 12
	globe.rings = 5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#fff9e8") if approaching else Color("#ff3020")
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 2.0 if approaching else 0.5
	globe.material = mat
	lens.mesh = globe
	lens.scale = Vector3(0.21, 0.07, 0.15) if approaching else Vector3(0.15, 0.059, 0.12)
	lens.position = pos
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lens)


func _beacon() -> void:
	var light := MeshInstance3D.new()
	var cap := CylinderMesh.new()
	cap.height = 0.17
	cap.top_radius = 0.06
	cap.bottom_radius = 0.08
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color("#ff790c")
	amber.emission_enabled = true
	amber.emission = Color("#ed5305")
	cap.material = amber
	light.mesh = cap
	light.position = Vector3(0.52, mesh.get_aabb().end.y + 0.08, -0.77)
	add_child(light)
