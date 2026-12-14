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


const SCALE := 7.0   # metres per model unit: a 7 m locomotive


func _build(v: Node3D) -> void:
	# the model faces +X; the Persistence leaves towards -X
	var m := B.model(v, "persistence", Vector3.ONE * SCALE, Vector3.ZERO, 180.0, 0.0)
	for mat in B.toon_materials(m):
		mat.set_shader_parameter("rim_color", Color(1.0, 0.7, 0.35))
		mat.set_shader_parameter("rim_strength", 0.25)
	B.collider(v, B.box_shape(Vector3(6.6, 3.4, 2.6)), Vector3(0, 1.7, 0))
	var lampm := B.toon(Color(1.0, 0.85, 0.5), 0.0)
	lampm.set_shader_parameter("glow", C_AMBER)
	lampm.set_shader_parameter("glow_energy", 6.0)
	B.sphere(v, 0.32, Vector3(-3.45, 0.47 * SCALE, 0), lampm)
	var spot := SpotLight3D.new()
	spot.light_color = C_AMBER
	spot.light_energy = 8.0
	spot.spot_range = 25.0
	spot.spot_angle = 28.0
	spot.position = Vector3(-3.7, 0.47 * SCALE, 0)
	spot.rotation_degrees = Vector3(-6, 90, 0)
	v.add_child(spot)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.72, 0.4)
	glow.light_energy = 1.6
	glow.omni_range = 7.0
	glow.position = Vector3(1.5, 2.6, 3.0)
	v.add_child(glow)
	B.label3d(v, "THE PERSISTENCE", Vector3(0, 6.2, 0), 72, Color(1, 0.8, 0.45)).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y


## Where Juno stands to ride away: the cab's back step.
func ride_point() -> Vector3:
	return Vector3(3.65, 0.5, 0.45)


func depart() -> void:
	leaving = true


func _physics_process(delta: float) -> void:
	if leaving:
		speed = minf(speed + 2.5 * delta, 14.0)
		position.x -= speed * delta
