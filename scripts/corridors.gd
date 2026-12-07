extends "res://scripts/living_room_mirror.gd"

const CORRIDOR_LAYER := 512
const MIRROR_LAYER := 1024
const SPOT_POSITIONS: Array[Vector3] = [
	Vector3(-2.315, 2.615, -1.37),
	Vector3(-2.315, 2.615, -0.67),
	Vector3(-2.315, 2.615, 0.041),
	Vector3(-2.95, 2.615, 1.557),
	Vector3(-2.40, 2.615, 1.646),
	Vector3(-1.834, 2.615, 1.736),
	Vector3(-0.78, 2.615, 1.67),
	Vector3(0.29, 2.615, 1.67),
	Vector3(1.35, 2.615, 1.67),
]
const BOUNCE_POSITIONS: Array[Vector3] = [
	Vector3(-2.315, 2.52, -0.67),
	Vector3(-2.40, 2.52, 1.646),
	Vector3(0.29, 2.52, 1.67),
]


func _ready() -> void:
	for node in $FurnishedModel.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.name == mirror_mesh_name:
			mesh.layers = MIRROR_LAYER
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mesh.layers = CORRIDOR_LAYER

	for point in SPOT_POSITIONS:
		var spot := SpotLight3D.new()
		spot.position = point
		spot.rotation_degrees.x = -90.0
		spot.light_color = Color(1.0, 0.88, 0.73)
		spot.light_energy = 0.67
		spot.light_specular = 0.26
		spot.light_cull_mask = CORRIDOR_LAYER
		spot.spot_angle = 53.0
		spot.spot_range = 3.65
		spot.spot_angle_attenuation = 0.7
		spot.shadow_enabled = true
		$CeilingLights.add_child(spot)

	for point in BOUNCE_POSITIONS:
		var bounce := OmniLight3D.new()
		bounce.position = point
		bounce.light_color = Color(1.0, 0.92, 0.81)
		bounce.light_energy = 0.4
		bounce.light_specular = 0.1
		bounce.light_cull_mask = CORRIDOR_LAYER
		bounce.omni_range = 3.35
		bounce.omni_attenuation = 1.35
		$CeilingLights.add_child(bounce)

	super._ready()
