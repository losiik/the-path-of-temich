extends Node3D

const VEGETATION := preload("res://assets/minigames/night_yard/vegetation.glb")
const NIGHT_TINT := Color(0.73, 0.83, 0.87)


func _ready() -> void:
	var library := VEGETATION.instantiate()
	var night_materials: Dictionary[StandardMaterial3D, StandardMaterial3D] = {}
	# Each foreground mesh uses the corresponding plant from the original yard library.
	for plant: MeshInstance3D in find_children("*", "MeshInstance3D", false, false):
		var source := library.find_child(plant.name, true, false) as MeshInstance3D
		if source == null:
			push_warning("Missing foreground plant in vegetation library: %s" % plant.name)
			continue
		plant.mesh = source.mesh
		for surface in plant.mesh.get_surface_count():
			var material := plant.mesh.surface_get_material(surface) as StandardMaterial3D
			if material == null:
				continue
			if not night_materials.has(material):
				var night := material.duplicate() as StandardMaterial3D
				night.albedo_color *= NIGHT_TINT
				# A little blue-green fill preserves the leaf detail on the shadowed side.
				night.emission_enabled = true
				night.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				night.emission = Color(0.30, 0.52, 0.63)
				night.emission_energy_multiplier = 0.24
				night.emission_texture = material.albedo_texture
				night_materials[material] = night
			plant.set_surface_override_material(surface, night_materials[material])
	library.free()
