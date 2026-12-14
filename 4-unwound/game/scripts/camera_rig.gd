extends Node3D
## Third-person camera: a SpringArm on a yaw/pitch pivot that follows Juno.
## Mouse (captured), right stick or Z / C orbit it. The pivot follows Juno's
## interpolated position every rendered frame, so there is no lag between
## input, character and camera. Vertical follow is a little soft so jumps don't
## jerk the view; there is a small look-ahead in the direction she is running.

const MOUSE_SENS := 0.0045
const STICK_SPEED := 2.8
const KEY_SPEED := 2.4
const PITCH_MIN := -1.15
const PITCH_MAX := 0.35
const ARM_LENGTH := 4.4
const HEIGHT := 1.35

var target: CharacterBody3D
var yaw := 0.0
var pitch := -0.32
var arm_length := ARM_LENGTH
var spring: SpringArm3D
var camera: Camera3D
var look_ahead := Vector3.ZERO
var shake := 0.0
var auto := false   # autoplay drives yaw/pitch itself
var _shake_t := 0.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	spring = SpringArm3D.new()
	spring.spring_length = ARM_LENGTH
	spring.margin = 0.25
	spring.collision_mask = 1
	var s := SphereShape3D.new()
	s.radius = 0.22
	spring.shape = s
	add_child(spring)
	camera = Camera3D.new()
	camera.fov = 64
	camera.far = 500
	spring.add_child(camera)
	# soft cool fill so the characters read at night
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.75, 0.82, 1.0)
	fill.light_energy = 0.55
	fill.omni_range = 4.5
	fill.position = Vector3(0, 0.4, -1.2)
	camera.add_child(fill)
	if target:
		global_position = target.global_position + Vector3(0, HEIGHT, 0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not auto:
		yaw -= event.relative.x * MOUSE_SENS
		pitch = clampf(pitch - event.relative.y * MOUSE_SENS * 0.85, PITCH_MIN, PITCH_MAX)


func add_shake(amount: float) -> void:
	shake = minf(shake + amount, 0.6)


func _process(delta: float) -> void:
	if not auto:
		var sx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		var sy := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
		if absf(sx) > 0.15:
			yaw -= sx * STICK_SPEED * delta
		if absf(sy) > 0.15:
			pitch = clampf(pitch - sy * STICK_SPEED * 0.7 * delta, PITCH_MIN, PITCH_MAX)
		if Input.is_action_pressed("cam_left"):
			yaw += KEY_SPEED * delta
		if Input.is_action_pressed("cam_right"):
			yaw -= KEY_SPEED * delta
	if target == null:
		return
	var tp := target.get_global_transform_interpolated().origin
	var hv := Vector3(target.velocity.x, 0, target.velocity.z)
	var ahead := hv * 0.11
	if ahead.length() > 0.8:
		ahead = ahead.normalized() * 0.8
	look_ahead = look_ahead.lerp(ahead, 1.0 - exp(-5.0 * delta))
	var goal := tp + Vector3(0, HEIGHT, 0) + look_ahead
	var p := global_position
	p.x = goal.x
	p.z = goal.z
	p.y = lerpf(p.y, goal.y, 1.0 - exp(-9.0 * delta))
	if absf(p.y - goal.y) > 2.5:
		p.y = goal.y
	global_position = p
	rotation = Vector3(pitch, yaw, 0)
	spring.spring_length = lerpf(spring.spring_length, arm_length, 1.0 - exp(-6.0 * delta))
	# shake
	_shake_t += delta * 40.0
	shake = maxf(0.0, shake - delta * 2.2)
	var s2 := shake * shake
	camera.h_offset = sin(_shake_t * 1.3) * s2 * 0.25
	camera.v_offset = cos(_shake_t * 1.7) * s2 * 0.25


## Forward direction on the ground (where W walks).
func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func right() -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))
