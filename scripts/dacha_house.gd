extends StaticBody3D

const Layout := preload("res://scripts/dacha_layout.gd")
const Door := preload("res://scripts/sanitary_door.gd")
const Workshop := preload("res://scripts/dacha_workshop.gd")
const Rescue := preload("res://scripts/dacha_rescue.gd")
const Hunt := preload("res://scripts/dacha_hunt.gd")
const REACH := 1.55
const TIMBER := preload("res://scenes/dacha_timber.gdshader")
const WOODS := {
	"Interior • Honey pine": "cf9862",
	"Interior • Cedar": "a36b40",
	"Interior • Birch boards": "e1b987",
	"Interior • Walnut": "74432c",
	"Interior • Floorboards": "9e6d50",
}

@onready var player := $"../Player" as CharacterBody3D
@onready var yaw := $"../Player/CameraYaw" as Node3D
@onready var prompt: Label = $Interaction/Prompt
@onready var workshop: Workshop = $"../Workshop"
var doors: Array[Door] = []
var selected: Door
var _moving_time := 0.0


func _ready() -> void:
	for box in Layout.BOXES:
		var shape := BoxShape3D.new()
		shape.size = Vector3(box[3], box[4], box[5])
		var center := Vector3(box[0], box[1], box[2])
		_add_shape(shape, center)
		_occlude(center, shape.size)
	for points in Layout.RAMPS:
		var verts := PackedVector3Array()
		for p in points:
			verts.append(Vector3(p[0], p[1], p[2]))
		var shape := ConvexPolygonShape3D.new()
		shape.points = verts
		_add_shape(shape, Vector3.ZERO)
	_tint_boards()
	for spec in Layout.DOORS:
		_mount_door(spec)
	for lamp in Layout.LAMPS:
		var light := OmniLight3D.new()
		light.position = Vector3(lamp[0], lamp[1], lamp[2])
		light.light_energy = lamp[3] * 1.15
		light.omni_range = lamp[4]
		light.light_color = Color(lamp[5])
		light.light_specular = 0.35
		light.shadow_enabled = lamp[6]
		light.shadow_bias = 0.04
		light.shadow_normal_bias = 0.33
		light.distance_fade_enabled = true
		light.distance_fade_begin = 21.0
		light.distance_fade_length = 9.0
		light.distance_fade_shadow = 20.0
		add_child(light)


# Inset opaque wall runs and floor slabs only. The thin glass, doorways,
# stairs and full rectangular physics proxies for the gables stay open.
func _occlude(center: Vector3, size: Vector3) -> void:
	var wall := (center.y < 1.8 and size.y > 1.9 and minf(size.x, size.z) > 0.08
			and minf(size.x, size.z) < 0.14 and maxf(size.x, size.z) > 0.45)
	var slab := size.y < 0.2 and size.y > 0.08 and center.y > 2.0 and minf(size.x, size.z) > 0.8
	if not wall and not slab:
		return
	var box := BoxOccluder3D.new()
	box.size = size - Vector3.ONE * 0.065
	var panel := OccluderInstance3D.new()
	panel.occluder = box
	panel.position = center
	add_child(panel)


func _tint_boards() -> void:
	var finishes := {}
	for part in $"../Yard".get_children():
		if not part is MeshInstance3D or not (part.name.begins_with("Floor01 ") or
				part.name.begins_with("Floor02 ") or
				part.name.begins_with("Door_") or part.name.begins_with("Frame_")):
			continue
		for i in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as StandardMaterial3D
			if not source or not WOODS.has(source.resource_name):
				continue
			if not finishes.has(source):
				var pine := ShaderMaterial.new()
				pine.shader = TIMBER
				pine.set_shader_parameter("boards", source.albedo_texture)
				pine.set_shader_parameter("pine", Color(WOODS[source.resource_name]))
				finishes[source] = pine
			part.set_surface_override_material(i, finishes[source])


func _add_shape(shape: Shape3D, at: Vector3) -> void:
	var collider := CollisionShape3D.new()
	collider.position = at
	collider.shape = shape
	add_child(collider)


func _mount_door(spec: Array) -> void:
	var leaf := $"../Yard".get_node("Door_" + spec[0]) as MeshInstance3D
	var door := Door.new()
	door.name = spec[0]
	door.set_meta(&"label", spec[1])
	door.open_angle_degrees = 90.0
	door.collision_mask = 0
	var extent := Vector3(0, spec[4], spec[3]) if spec[2] else Vector3(spec[3], spec[4], 0)
	var shape := BoxShape3D.new()
	shape.size = extent.abs() + (Vector3(0.06, 0, 0) if spec[2] else Vector3(0, 0, 0.06))
	var collider := CollisionShape3D.new()
	collider.name = "CollisionShape3D"
	collider.shape = shape
	collider.position = extent * 0.5
	door.add_child(collider)
	# Set the pose before sync_to_physics takes ownership of the body.
	door.transform = leaf.transform
	add_child(door)
	door.mount_leaf(leaf)
	doors.append(door)


func _target_door() -> Door:
	var best: Door
	var best_score := INF
	var eye := player.global_position + Vector3.UP * 1.05
	var forward := -yaw.global_basis.z
	var space := get_world_3d().direct_space_state
	for door in doors:
		# Doors on the other floor can share exactly the same plan coordinates.
		if absf(door.doorway_center.y - eye.y) > 0.88:
			continue
		# Consider the doorway and the leaf so a door can be pulled shut from either side.
		for point: Vector3 in [door.doorway_center, door.leaf_collision.global_position]:
			point.y = eye.y
			var offset := point - eye
			var distance := offset.length()
			if distance > REACH:
				continue
			var facing := forward.dot(offset.normalized())
			if facing < 0.25 and distance > 0.47:
				continue
			var score := distance + (1.0 - facing) * 1.25
			if score >= best_score:
				continue
			var ray := PhysicsRayQueryParameters3D.create(eye, point, 1)
			var hit := space.intersect_ray(ray)
			if not hit.is_empty() and hit.collider != door:
				continue
			best_score = score
			best = door
	return best


func _physics_process(delta: float) -> void:
	if (not player.can_process() or player.climbing or workshop.hunt.traps.is_trapped()
			or workshop.hunt.power.is_qte_active()):
		selected = null
		prompt.hide()
		return
	var rescue_target := workshop.rescue.target()
	if rescue_target != Rescue.NO_TARGET:
		selected = null
		prompt.text = "□ / E    " + workshop.rescue.action_text(rescue_target)
		prompt.show()
		return
	var hunt_target := workshop.hunt.target()
	if hunt_target != Hunt.NO_TARGET:
		selected = null
		prompt.text = "□ / E    " + workshop.hunt.action_text(hunt_target)
		prompt.show()
		return
	if workshop.hunt.power.occupies_player():
		selected = null
		prompt.hide()
		return
	var workshop_action := workshop.action()
	if workshop_action != Workshop.Action.NONE:
		selected = null
		prompt.text = "□ / E    " + workshop.action_text(workshop_action)
		prompt.show()
		return
	var candidate := _target_door()
	if selected != candidate:
		_moving_time = 0.0
	selected = candidate
	prompt.visible = selected != null
	if not selected:
		return
	_moving_time = _moving_time + delta if selected.is_physics_processing() else 0.0
	var action := "Закрыть" if selected._open else "Открыть"
	prompt.text = "□ / E    %s    ·    %s" % [action, selected.get_meta(&"label")]
	if _moving_time > 0.63:
		prompt.text = "Отойди на шаг, чтобы дверь могла повернуться"


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"interact") or not player.can_process() or player.climbing:
		return
	if workshop.hunt.power.is_qte_active():
		workshop.hunt.power.attempt_qte()
		get_viewport().set_input_as_handled()
		return
	if workshop.hunt.traps.is_trapped():
		workshop.hunt.traps.attempt_release()
		get_viewport().set_input_as_handled()
		return
	var rescue_target := workshop.rescue.target()
	if rescue_target != Rescue.NO_TARGET:
		workshop.rescue.interact(rescue_target)
		get_viewport().set_input_as_handled()
		return
	var hunt_target := workshop.hunt.target()
	if hunt_target != Hunt.NO_TARGET:
		workshop.hunt.interact(hunt_target)
		get_viewport().set_input_as_handled()
		return
	if workshop.hunt.power.occupies_player():
		get_viewport().set_input_as_handled()
		return
	var workshop_action := workshop.action()
	if workshop_action != Workshop.Action.NONE:
		workshop.interact(workshop_action)
		get_viewport().set_input_as_handled()
		return
	if not selected:
		return
	if selected.name == &"GardenRoom" or selected.name == &"GateRoom":
		# Keep both door swings clear of the stair landing.
		selected.open_angle_degrees = 90.0 if selected.name == &"GardenRoom" else -90.0
	elif not selected._open and is_zero_approx(selected.rotation.y):
		var to_player := player.global_position - selected.global_position
		to_player.y = 0
		var panel := selected.doorway_center - selected.global_position
		panel.y = 0
		# In the small vestibule, push the leaf away if standing in its normal arc.
		var in_sweep := panel.rotated(Vector3.UP, PI / 2).dot(to_player) > 0.0
		in_sweep = in_sweep and to_player.length() < panel.length() * 2.0 + 0.23
		var inward := -162.0 if selected.name == &"Porch" else -90.0
		selected.open_angle_degrees = inward if in_sweep else 90.0
	selected.toggle()
	_moving_time = 0.0
	get_viewport().set_input_as_handled()
