extends Node3D
## Robot viewer: loads res://models/robot.glb, lets you walk it around with WASD
## and plays its animations. Press Space to cycle through animations.

const MODEL_PATH := "res://models/robot.glb"
const SPEED := 1.5
const TURN_SPEED := 10.0
# Lumen is about 0.9 m tall, so keep the camera close.
const CAM_OFFSET := Vector3(0, 1.1, 2.2)
const LOOK_OFFSET := Vector3(0, 0.45, 0)
const MODEL_YAW := -90.0

var robot: Node3D
var anim_player: AnimationPlayer
var anim_names: PackedStringArray = []
var anim_index := 0
var label: Label
var moving := false


func _ready() -> void:
	_build_world()
	_build_ui()
	_load_robot()


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.sky_material = ProceduralSkyMaterial.new()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.42, 0.38)
	plane.material = mat
	ground.mesh = plane
	add_child(ground)

	var cam := Camera3D.new()
	cam.name = "Camera"
	cam.position = CAM_OFFSET
	add_child(cam)
	cam.look_at(LOOK_OFFSET)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	label = Label.new()
	label.position = Vector2(16, 16)
	layer.add_child(label)
	add_child(layer)


func _load_robot() -> void:
	if ResourceLoader.exists(MODEL_PATH):
		var scene: PackedScene = load(MODEL_PATH)
		# The Tripo model faces sideways, so turn it inside a pivot to face +Z
		# (the direction the movement code treats as "forward").
		var model: Node3D = scene.instantiate()
		model.rotation_degrees.y = MODEL_YAW
		robot = Node3D.new()
		robot.add_child(model)
	else:
		# Placeholder capsule until the Tripo model is added.
		robot = Node3D.new()
		var body := MeshInstance3D.new()
		body.mesh = CapsuleMesh.new()
		body.position.y = 1.0
		robot.add_child(body)
		label.text = "No models/robot.glb yet: showing a placeholder.\n"
	add_child(robot)

	anim_player = _find_animation_player(robot)
	if anim_player:
		anim_names = anim_player.get_animation_list()
		# Tripo exports clips without looping; loop them so idle/walk keep playing.
		for n in anim_names:
			anim_player.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		if anim_names.size() > 0:
			anim_player.play(anim_names[0])
	_update_label()


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null


func _update_label() -> void:
	var text := label.text.split("\n")[0] + "\n" if label.text.begins_with("No ") else ""
	text += "WASD: move   Space: next animation\n"
	if anim_names.size() > 0:
		text += "Animation: %s (%d of %d)" % [anim_names[anim_index], anim_index + 1, anim_names.size()]
	else:
		text += "No animations found in the model"
	label.text = text


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and anim_names.size() > 0:
		anim_index = (anim_index + 1) % anim_names.size()
		anim_player.play(anim_names[anim_index])
		_update_label()


func _process(delta: float) -> void:
	if robot == null:
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3(input.x, 0, input.y)
	var now_moving := dir.length() > 0.01
	if now_moving:
		robot.position += dir * SPEED * delta
		var target_yaw := atan2(dir.x, dir.z)
		robot.rotation.y = lerp_angle(robot.rotation.y, target_yaw, TURN_SPEED * delta)
	# Play "walk" while moving, then go back to the chosen animation.
	if anim_player and now_moving != moving and anim_names.has("walk"):
		anim_player.play("walk" if now_moving else anim_names[anim_index], 0.2)
	moving = now_moving
	var cam: Camera3D = $Camera
	cam.position = cam.position.lerp(robot.position + CAM_OFFSET, 4 * delta)
	cam.look_at(robot.position + LOOK_OFFSET)
