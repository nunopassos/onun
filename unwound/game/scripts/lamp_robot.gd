extends "res://scripts/machine.gd"
## A frozen street-lamp robot. Wound, its lamp blazes amber and the Lamplighter
## drone can't help investigating it: a distraction.

var head: Node3D
var lamp: OmniLight3D


func _init() -> void:
	display_name = "Lamp Robot"
	flood_radius = 6.5
	flood_slot = 0
	ring_height = 3.4
	attracts_drone = true


func _build_visual() -> void:
	var body := toon(Color(0.2, 0.5, 0.55))
	var brass := toon(Color(0.86, 0.64, 0.28))
	var iron := toon(Color(0.32, 0.33, 0.36))
	var glass := toon(Color(1.0, 0.85, 0.5))
	glass.set_shader_parameter("glow", C_AMBER)
	glass.set_shader_parameter("glow_energy", 5.0)
	B.cyl(visual, 0.45, 0.25, Vector3(0, 0.12, 0), iron)
	B.cyl(visual, 0.12, 0.6, Vector3(0, 0.55, 0), iron)
	B.box(visual, Vector3(0.8, 0.9, 0.55), Vector3(0, 1.25, 0), body, false)
	B.collider(visual, _capsule_shape(), Vector3(0, 1.3, 0))
	B.box(visual, Vector3(0.36, 0.36, 0.3), Vector3(0, 0.5, -0.12), iron, false)  # key box at its base
	B.cyl(visual, 0.12, 0.1, Vector3(0, 0.5, -0.29), brass).rotation_degrees.x = 90
	for s in [-1, 1]:
		var arm := B.cyl(visual, 0.08, 0.75, Vector3(s * 0.5, 1.15, 0.05), iron)
		arm.rotation_degrees.z = s * 15
	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.75, 0)
	visual.add_child(head)
	B.cyl(head, 0.07, 0.3, Vector3(0, 0.15, 0), iron)
	B.sphere(head, 0.32, Vector3(0, 0.55, 0), glass)
	B.cyl(head, 0.38, 0.12, Vector3(0, 0.88, 0), brass, false, 0.1)
	for s in [-1, 1]:
		B.sphere(head, 0.05, Vector3(s * 0.12, 0.6, 0.29), iron)
	lamp = OmniLight3D.new()
	lamp.light_color = C_AMBER
	lamp.light_energy = 0.0
	lamp.omni_range = 10.0
	lamp.shadow_enabled = true
	lamp.position = Vector3(0, 0.55, 0.0)
	head.add_child(lamp)


func _capsule_shape() -> Shape3D:
	var sh := CylinderShape3D.new()
	sh.radius = 0.45
	sh.height = 2.6
	return sh


func key_point() -> Vector3:
	return global_transform * Vector3(0, 0, -0.35)


func light_point() -> Vector3:
	return global_position + Vector3(0, 2.3, 0)


func _machine_physics(delta: float) -> void:
	if head == null:
		return
	var on := flood_r / flood_radius
	lamp.light_energy = on * 2.0 * (0.6 if (state == "running" and t < RAMP_DOWN and fmod(t, 0.2) < 0.1) else 1.0)
	if state == "running":
		head.rotation.z = sin(_clock * 6.0) * 0.12
		head.rotation.y += delta * 1.5
	else:
		head.rotation.z = lerpf(head.rotation.z, 0.0, 5.0 * delta)


func key_mount() -> Vector3:
	return global_transform * Vector3(0, 0.5, -0.33)
