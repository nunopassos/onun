extends Node3D
## A little brass lantern on a post. Walk past it and it lights: if you're
## caught or fall, you come back here.

const B := preload("res://scripts/build.gd")

@export var index := 0
@export var radius := 2.2

var reached := false
var _bulb: ShaderMaterial
var _light: OmniLight3D


func _ready() -> void:
	if get_node_or_null("Visual") == null:
		var v := Node3D.new()
		v.name = "Visual"
		add_child(v)
		var iron := B.toon(Color(0.3, 0.3, 0.34), 0.0)
		B.cyl(v, 0.05, 1.2, Vector3(0, 0.6, 0), iron)
		B.box(v, Vector3(0.24, 0.3, 0.24), Vector3(0, 1.35, 0), iron, false)
		_bulb = B.toon(Color(0.6, 0.65, 0.8), 0.0)
		B.sphere(v, 0.1, Vector3(0, 1.35, 0), _bulb)
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.7, 0.35)
		_light.light_energy = 0.0
		_light.omni_range = 3.5
		_light.position = Vector3(0, 1.4, 0)
		v.add_child(_light)


func light_up() -> void:
	reached = true
	if _bulb:
		_bulb.set_shader_parameter("albedo", Color(1.0, 0.85, 0.5))
		_bulb.set_shader_parameter("glow", Color(1.0, 0.6, 0.2))
		_bulb.set_shader_parameter("glow_energy", 4.0)
		_light.light_energy = 0.8


func spawn_point() -> Vector3:
	return global_position + global_transform.basis.z * 0.8 + Vector3(0, 0.05, 0)
