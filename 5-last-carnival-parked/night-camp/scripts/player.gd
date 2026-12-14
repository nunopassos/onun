extends CharacterBody3D
## The explorer. WASD / arrows to move, Shift to run, mouse to look.

const WALK := 3.2
const RUN := 7.0
const ACCEL := 14.0
const DECEL := 18.0
const TURN := 12.0

var main: Node
var model: Node3D
var ap: AnimationPlayer
var pivot: Node3D
var arm: SpringArm3D
var cam: Camera3D
var cam_yaw := 0.0
var cam_pitch := -0.22
var yaw_vel := 0.0
var current := ""
var autopilot := Vector3.ZERO  # world direction, used by the automatic test
var lantern_light: OmniLight3D
var facing := Vector3.FORWARD


func setup(m: Node, face: float) -> void:
	main = m
	collision_layer = 1
	collision_mask = 1
	floor_snap_length = 0.4
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	col.shape = cap
	col.position = Vector3(0, 0.85, 0)
	add_child(col)

	model = main._load("lantern_explorer")
	add_child(model)
	model.rotation.y = face + main._yaw("")
	facing = Vector3(sin(face), 0, cos(face))
	ap = main._anim_player(model)
	if ap:
		main._loop_all(ap)
		_play("idle")

	# camera rig is top-level so it can trail smoothly behind
	pivot = Node3D.new()
	pivot.top_level = true
	add_child(pivot)
	pivot.global_position = global_position + Vector3(0, 1.6, 0)
	arm = SpringArm3D.new()
	arm.spring_length = 4.6
	arm.margin = 0.4
	arm.collision_mask = 1
	arm.add_excluded_object(get_rid())
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	arm.shape = probe
	pivot.add_child(arm)
	cam = Camera3D.new()
	cam.fov = 64.0
	cam.far = 500.0
	arm.add_child(cam)
	cam_yaw = face + PI
	_update_camera()
	cam.make_current()

	_attach_lantern()


func get_camera() -> Camera3D:
	return cam


func get_facing() -> Vector3:
	return facing


func _attach_lantern() -> void:
	var skels := model.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var sk := skels[0] as Skeleton3D
	var att := BoneAttachment3D.new()
	att.bone_name = "R_Hand"
	sk.add_child(att)
	var lantern: Node3D = main._load("lantern")
	main.add_child(lantern)
	var box: AABB = main._local_aabb(lantern)
	var grip := Vector3(box.get_center().x, box.position.y + box.size.y * 0.95, box.get_center().z)
	lantern_light = OmniLight3D.new()
	lantern_light.light_color = Color(1.0, 0.72, 0.38)
	lantern_light.light_energy = 2.6
	lantern_light.omni_range = 9.0
	lantern_light.omni_attenuation = 1.4
	lantern_light.shadow_enabled = true
	lantern.add_child(lantern_light)
	lantern_light.position = box.get_center()
	await get_tree().process_frame
	await get_tree().process_frame
	var hand := att.global_transform.origin
	lantern.global_transform = Transform3D(Basis(Vector3.UP, model.global_rotation.y), hand) * Transform3D(Basis(), -grip)
	lantern.reparent(att, true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and main.playing:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= event.relative.x * 0.0035
		cam_pitch = clamp(cam_pitch - event.relative.y * 0.0028, -0.85, 0.3)


func _update_camera() -> void:
	pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)


func _process(delta: float) -> void:
	# keys turn the camera with a little easing
	var turn := 0.0
	if Input.is_key_pressed(KEY_Q):
		turn += 1.0
	if Input.is_key_pressed(KEY_E):
		turn -= 1.0
	yaw_vel = lerp(yaw_vel, turn * 2.2, clamp(8.0 * delta, 0.0, 1.0))
	cam_yaw += yaw_vel * delta
	# smooth follow
	var target := global_position + Vector3(0, 1.6, 0)
	pivot.global_position = pivot.global_position.lerp(target, clamp(10.0 * delta, 0.0, 1.0))
	_update_camera()


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if main.playing:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var running := Input.is_action_pressed("run")
	var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var dir := right * input.x - fwd * input.y
	if autopilot != Vector3.ZERO:
		dir = autopilot
		running = true
	if dir.length() > 1.0:
		dir = dir.normalized()
	var want := dir * (RUN if running else WALK)
	var rate := ACCEL if want.length() > 0.1 else DECEL
	velocity.x = move_toward(velocity.x, want.x, rate * delta)
	velocity.z = move_toward(velocity.z, want.z, rate * delta)
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = -0.5
	move_and_slide()

	var sp := Vector2(velocity.x, velocity.z).length()
	if sp > 0.25:
		facing = Vector3(velocity.x, 0, velocity.z).normalized()
		var target: float = atan2(velocity.x, velocity.z) + main._yaw("")
		model.rotation.y = lerp_angle(model.rotation.y, target, clamp(TURN * delta, 0.0, 1.0))
	if not ap:
		return
	if sp > 4.6:
		_play("run")
		ap.speed_scale = clamp(sp / 6.0, 0.8, 1.25)
	elif sp > 0.25:
		_play("walk")
		ap.speed_scale = clamp(sp / 2.8, 0.5, 1.4)
	else:
		_play("idle")
		ap.speed_scale = 1.0


func _play(clip: String) -> void:
	if ap and clip != current and ap.has_animation(clip):
		current = clip
		ap.play(clip, 0.25)
