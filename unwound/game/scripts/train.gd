extends Node3D
## The Persistence: Juno's escape. It's warm and alive (never frozen).

const B := preload("res://scripts/build.gd")
const C_AMBER := Color(1.0, 0.62, 0.18)

var speed := 0.0
var leaving := false


func _ready() -> void:
	if get_node_or_null("Visual") == null:
		var v := Node3D.new()
		v.name = "Visual"
		add_child(v)
		_build(v)


func _build(v: Node3D) -> void:
	var brass := B.toon(Color(0.86, 0.64, 0.28), 0.0)
	var dark_brass := B.toon(Color(0.55, 0.36, 0.16), 0.0)
	var iron := B.toon(Color(0.2, 0.2, 0.24), 0.0)
	var win := B.toon(Color(0.2, 0.3, 0.35), 0.0)
	win.set_shader_parameter("glow", Color(1.0, 0.7, 0.35))
	win.set_shader_parameter("glow_energy", 1.4)
	for m in [brass, dark_brass, iron, win]:
		m.set_shader_parameter("rim_color", Color(1.0, 0.7, 0.35))
		m.set_shader_parameter("rim_strength", 0.25)
	B.box(v, Vector3(5.2, 2.0, 2.6), Vector3(0, 1.5, 0), brass, true).name = "CabBody"
	B.cyl(v, 1.3, 5.2, Vector3(0, 2.5, 0), brass).rotation_degrees.z = 90
	var nose := B.cyl(v, 1.3, 2.0, Vector3(-2.6, 1.5, 0), brass)
	nose.scale = Vector3(0.6, 1.0, 1.0)
	B.sphere(v, 1.3, Vector3(-2.6, 2.5, 0), brass).scale = Vector3(0.6, 1.0, 1.0)
	B.box(v, Vector3(5.4, 0.3, 2.8), Vector3(0, 0.45, 0), dark_brass, false)
	for x in [-1.8, 0.0, 1.8]:
		for z in [-1.32, 1.32]:
			B.cyl(v, 0.42, 0.15, Vector3(x, 0.42, z), iron).rotation_degrees.x = 90
	for x in [-0.6, 1.2]:
		B.box(v, Vector3(1.1, 0.8, 0.06), Vector3(x, 2.2, 1.31), win, false)
	B.box(v, Vector3(0.9, 1.7, 0.06), Vector3(2.1, 1.5, 1.31), dark_brass, false)  # door
	B.cyl(v, 0.18, 0.9, Vector3(-1.6, 4.0, 0), iron)  # chimney
	var lampm := B.toon(Color(1.0, 0.85, 0.5), 0.0)
	lampm.set_shader_parameter("glow", C_AMBER)
	lampm.set_shader_parameter("glow_energy", 6.0)
	B.sphere(v, 0.3, Vector3(-3.4, 2.1, 0), lampm)
	B.cyl(v, 0.36, 0.2, Vector3(-3.3, 2.1, 0), dark_brass).rotation_degrees.z = 90
	var spot := SpotLight3D.new()
	spot.light_color = C_AMBER
	spot.light_energy = 8.0
	spot.spot_range = 25.0
	spot.spot_angle = 28.0
	spot.position = Vector3(-3.5, 2.1, 0)
	spot.rotation_degrees = Vector3(-6, 90, 0)
	v.add_child(spot)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.72, 0.4)
	glow.light_energy = 1.6
	glow.omni_range = 7.0
	glow.position = Vector3(0, 2.0, 3.0)
	v.add_child(glow)
	B.label3d(v, "THE PERSISTENCE", Vector3(0, 4.3, 0), 72, Color(1, 0.8, 0.45)).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y


func depart() -> void:
	leaving = true


func _physics_process(delta: float) -> void:
	if leaving:
		speed = minf(speed + 2.5 * delta, 14.0)
		position.x -= speed * delta
