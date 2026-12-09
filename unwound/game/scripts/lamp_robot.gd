extends "res://scripts/machine.gd"
## A frozen clockwork street lamp with a wind-up key in its column. Wound, it
## blazes amber and sways as if waking up, and the Lamplighter drone can't
## help investigating it: a distraction.

const HEIGHT := 3.6
const KEY_Y := 0.72          # Juno's hand height in the crank pose

var lamp: OmniLight3D
var glow_sprite: MeshInstance3D
var glow_mat: StandardMaterial3D
var body: Node3D


func _init() -> void:
	display_name = "Lamp Robot"
	flood_radius = 6.5
	flood_slot = 0
	ring_height = 4.2
	attracts_drone = true


func _build_visual() -> void:
	body = Node3D.new()
	body.name = "Body"
	visual.add_child(body)
	B.model_h(body, "lamp_robot", HEIGHT, Vector3.ZERO, 90.0)
	B.collider(visual, B.cyl_shape(0.38, HEIGHT), Vector3(0, HEIGHT * 0.5, 0))
	# a little brass key box on the column, facing the key side (-Z)
	var iron := toon(Color(0.3, 0.32, 0.34))
	B.box(body, Vector3(0.3, 0.32, 0.22), Vector3(0, KEY_Y, -0.14), iron, false)
	# the glowing lantern: a soft additive halo plus a real light
	glow_mat = StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.75, 0.35, 1.0))
	g.set_color(1, Color(1.0, 0.5, 0.15, 0.0))
	gt.gradient = g
	glow_mat.albedo_texture = gt
	glow_mat.albedo_color = Color(1, 1, 1, 0)
	glow_sprite = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	glow_sprite.mesh = q
	glow_sprite.material_override = glow_mat
	glow_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow_sprite.position = Vector3(0, HEIGHT * 0.86, 0)
	body.add_child(glow_sprite)
	lamp = OmniLight3D.new()
	lamp.light_color = C_AMBER
	lamp.light_energy = 0.0
	lamp.omni_range = 10.0
	lamp.shadow_enabled = true
	lamp.position = Vector3(0, HEIGHT * 0.86, 0.35)
	body.add_child(lamp)


func key_point() -> Vector3:
	return global_transform * Vector3(0, 0, -0.55)


func key_mount() -> Vector3:
	return global_transform * Vector3(0, KEY_Y, -0.25)


func key_axis() -> Vector3:
	return -global_transform.basis.z


func light_point() -> Vector3:
	return global_position + Vector3(0, HEIGHT * 0.86, 0)


func _machine_physics(delta: float) -> void:
	if body == null:
		return
	var on := flood_r / flood_radius
	var flick := 0.6 if (state == "running" and t < RAMP_DOWN and fmod(t, 0.2) < 0.1) else 1.0
	lamp.light_energy = on * 2.0 * flick
	glow_mat.albedo_color.a = on * 0.85 * flick
	if state == "running":
		# a sleepy sway, as if the lamp is stretching awake
		body.rotation.z = sin(_clock * 3.0) * 0.035
		body.rotation.x = sin(_clock * 2.3 + 1.0) * 0.025
	else:
		body.rotation.z = lerpf(body.rotation.z, 0.0, 5.0 * delta)
		body.rotation.x = lerpf(body.rotation.x, 0.0, 5.0 * delta)
