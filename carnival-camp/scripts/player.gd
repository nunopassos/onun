extends CharacterBody3D
## The explorer: walk with WASD or arrows, hold Shift to run.
## Move the mouse to look around (click the window first); Esc frees the mouse.
## Q and E also turn the camera.

const WALK := 2.2
const RUN := 5.5
const TURN := 10.0

var model: Node3D
var ap: AnimationPlayer
var pivot: Node3D
var arm: SpringArm3D
var cam: Camera3D
var cam_yaw := 0.0
var cam_pitch := -0.18
var current := ""
var autopilot := Vector2.ZERO  # used by the automatic test


func setup(main: Node, face: float) -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	col.shape = cap
	col.position = Vector3(0, 0.85, 0)
	add_child(col)

	model = main._load("lantern_explorer")
	add_child(model)
	model.rotation.y = face + main._yaw("lantern_explorer")
	ap = main._anim_player(model)
	if ap:
		main._loop_all(ap)
		_play("idle")

	pivot = Node3D.new()
	pivot.position = Vector3(0, 1.5, 0)
	add_child(pivot)
	arm = SpringArm3D.new()
	arm.spring_length = 4.2
	arm.margin = 0.3
	arm.add_excluded_object(get_rid())
	pivot.add_child(arm)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.far = 400.0
	arm.add_child(cam)
	cam_yaw = face + PI
	_update_camera()
	cam.make_current()

	_attach_lantern(main)


func get_camera() -> Camera3D:
	return cam


func _attach_lantern(main: Node) -> void:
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
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.7, 0.35)
	glow.light_energy = 2.2
	glow.omni_range = 7.0
	glow.shadow_enabled = true
	lantern.add_child(glow)
	glow.position = box.get_center()
	await get_tree().process_frame
	await get_tree().process_frame
	var hand := att.global_transform.origin
	lantern.global_transform = Transform3D(Basis(Vector3.UP, model.global_rotation.y), hand) * Transform3D(Basis(), -grip)
	lantern.reparent(att, true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= event.relative.x * 0.004
		cam_pitch = clamp(cam_pitch - event.relative.y * 0.003, -0.9, 0.35)
		_update_camera()


func _update_camera() -> void:
	if pivot:
		pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)


func _physics_process(delta: float) -> void:
	if Input.is_key_pressed(KEY_Q):
		cam_yaw += delta * 1.8
		_update_camera()
	if Input.is_key_pressed(KEY_E):
		cam_yaw -= delta * 1.8
		_update_camera()

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if autopilot != Vector2.ZERO:
		input = autopilot
	var running := Input.is_action_pressed("run")
	# camera-relative direction (camera looks down -Z of the pivot)
	var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var dir := (right * input.x - fwd * input.y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	var speed := RUN if running else WALK
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.5
	move_and_slide()

	if dir.length() > 0.1:
		var target := atan2(dir.x, dir.z)
		model.rotation.y = lerp_angle(model.rotation.y, target, clamp(TURN * delta, 0.0, 1.0))
		_play("run" if running else "walk")
	else:
		_play("idle")


func _play(clip: String) -> void:
	if ap and clip != current and ap.has_animation(clip):
		current = clip
		ap.play(clip, 0.25)
