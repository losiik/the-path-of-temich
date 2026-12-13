@tool
extends EditorScenePostImport

# The working Blender game export contains proxy crowns. The chapter uses a
# separate grove taken from the Cycles scene, including the original trunks.
func _post_import(scene: Node) -> Object:
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		if node.mesh != null and node.mesh.resource_name.contains("Игровая крона"):
			node.free()
	# Avoid the physical glTF light intensities in the editor preview as well.
	for light in scene.find_children("*", "Light3D", true, false):
		if light is DirectionalLight3D:
			light.light_energy = 3.25
			light.shadow_enabled = true
		elif light is OmniLight3D:
			light.light_energy = clampf(light.light_energy * 0.001, 0.21, 1.35)
			light.omni_range = 2.8
	return scene
