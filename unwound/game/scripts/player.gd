extends CharacterBody3D
## Juno. Snappy camera-relative movement, sprint, jump with coyote time and
## jump buffering, near-instant turning, landing squash and dust.
##
## Why the old prototype felt laggy in some directions: the camera eased after
## Juno with a 10/s lerp while she moved in 60 Hz physics and the camera in
## render frames (no interpolation), so running away from / towards the camera
## stuttered and trailed; she also turned with a slow 12/s slerp (a 180° turn
## took ~0.3 s) and had no acceleration model at all. Now physics
## interpolation is on, the camera reads her interpolated transform every
## frame, input is rotated by the camera yaw at the moment it is read, and
## turning is a fixed fast rate.

signal jumped
signal landed(impact: float)
signal footstep(sprinting: bool)

const CharLoader := preload("res://scripts/character.gd")
const B := preload("res://scripts/build.gd")

const HEIGHT := 1.6
const RUN_SPEED := 5.0
const SPRINT_SPEED := 8.0
const ACCEL_TIME := 0.08     # 0 -> run speed
const DECEL_TIME := 0.06     # run speed -> 0
const AIR_CONTROL := 0.65
const TURN_RATE := 26.0      # rad/s: a full about-turn in ~0.12 s
const JUMP_HEIGHT := 1.15
const GRAVITY_UP := 26.0
const GRAVITY_DOWN := 42.0   # falls faster than it rises: less floaty
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.14

var rig: Node3D                # camera rig: we read its yaw for input
var visual: Node3D             # turns to face movement
var squash_node: Node3D
var anim: AnimationPlayer
var walk_speed := 1.1
var run_speed := 3.8
var anim_name := ""
var pose := ""                 # "", "crank", "victory", "scared": a pose overrides locomotion
var _air_t := 0.0
var _land_t := 0.0
var _crank_dir := 1.0
var crank_target := Vector3.ZERO   # where her hands should hold the key (cranking)
var crank_axis := Vector3.FORWARD

var locked := false            # cranking, caught, ended
var ai := false                # autoplay drives these instead of the keyboard
var ai_dir := Vector3.ZERO
var ai_sprint := false
var ai_jump := false

var sprinting := false
var _coyote := 0.0
var _buffer := 0.0
var _was_on_floor := true
var _prev_vy := 0.0
var _squash := Vector3.ONE
var _step := 0.0
var _crank_pose := false
var skeleton: Skeleton3D
var _hand_l := -1
var _hand_r := -1
var dust_land: CPUParticles3D
var dust_run: CPUParticles3D


func _ready() -> void:
	collision_layer = B.LAYER_PLAYER
	collision_mask = B.LAYER_WORLD
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50)
	floor_constant_speed = true
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.5
	cs.shape = cap
	cs.position.y = 0.75
	add_child(cs)
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	squash_node = Node3D.new()
	visual.add_child(squash_node)
	var c := CharLoader.load_character("res://models/juno.glb", HEIGHT, squash_node)
	anim = c["anim"]
	walk_speed = c["walk_speed"]
	run_speed = c["run_speed"]
	play_anim("idle")
	skeleton = c["model"].find_children("*", "Skeleton3D", true, false)[0]
	_hand_l = skeleton.find_bone("L_Hand")
	_hand_r = skeleton.find_bone("R_Hand")
	jumped.connect(_on_jumped)
	dust_land = B.particles(self, Color(0.55, 0.55, 0.68, 0.45), 14, 0.55, 0.13)
	dust_land.one_shot = true
	dust_land.explosiveness = 0.95
	dust_land.direction = Vector3(0, 0.25, 0)
	dust_land.spread = 180
	dust_land.flatness = 0.8
	dust_land.initial_velocity_min = 1.6
	dust_land.initial_velocity_max = 2.6
	dust_land.gravity = Vector3(0, -1.0, 0)
	dust_land.damping_min = 3.0
	dust_land.damping_max = 4.0
	dust_land.position.y = 0.08
	dust_run = B.particles(self, Color(0.55, 0.55, 0.68, 0.3), 16, 0.5, 0.1)
	dust_run.direction = Vector3(0, 1, 0)
	dust_run.spread = 35
	dust_run.initial_velocity_min = 0.4
	dust_run.initial_velocity_max = 0.9
	dust_run.gravity = Vector3(0, 0.2, 0)
	dust_run.position.y = 0.08
	dust_run.local_coords = false


func play_anim(n: String, blend := 0.1, from := -1.0) -> void:
	if anim_name == n:
		return
	anim_name = n
	anim.play(n, blend)
	if from >= 0.0:
		anim.seek(from, true)


## Where her hands are now (world space): the midpoint of both hand bones.
func hands_point() -> Vector3:
	var g := skeleton.global_transform
	return g * ((skeleton.get_bone_global_pose(_hand_l).origin + skeleton.get_bone_global_pose(_hand_r).origin) * 0.5)


## Victory dance at the end of the level.
func play_victory() -> void:
	locked = true
	_crank_pose = false
	pose = "victory"
	anim_name = "victory_celebration"
	anim.play("victory_celebration", 0.2)
	anim.speed_scale = 1.0


## Caught in the searchlight: flinch.
func play_scared() -> void:
	locked = true
	_crank_pose = false
	pose = "scared"
	anim_name = "scared_01"
	anim.play("scared_01", 0.08)
	anim.speed_scale = 1.3


func clear_pose() -> void:
	pose = ""
	anim_name = ""
	anim.speed_scale = 1.0


func _on_jumped() -> void:
	_air_t = 0.0
	anim_name = "jump"
	anim.play("jump", 0.06)
	anim.seek(0.04, true)
	anim.speed_scale = 1.5


func facing() -> float:
	return visual.rotation.y


func face(point: Vector3) -> void:
	var to := point - global_position
	visual.rotation.y = atan2(to.x, to.z)


func teleport(pos: Vector3, yaw := PI) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	visual.rotation.y = yaw
	_squash = Vector3.ONE
	reset_physics_interpolation()


## Crank pose while winding: the moment of the heavy-lift clip where she has
## just heaved the load up to her waist, rocked back and forth. She steps
## beside the key so her hands close on its bow (see _place_for_crank).
const CRANK_A := 4.95
const CRANK_B := 5.45

func set_crank_pose(on: bool, target := Vector3.ZERO, axis := Vector3.FORWARD) -> void:
	_crank_pose = on
	crank_target = target
	crank_axis = Vector3(axis.x, 0, axis.z).normalized()
	if on:
		pose = "crank"
		anim_name = "lift_heavy"
		anim.play("lift_heavy", 0.1)
		anim.seek(CRANK_A + 0.25, true)
		anim.speed_scale = 0.8
		_crank_dir = 1.0
		_place_for_crank(1.0)
	else:
		pose = ""
		anim_name = ""
		anim.speed_scale = 1.0


## Turn so the key is at her hands' side and slide so her hands are on it.
func _place_for_crank(k: float) -> void:
	if skeleton == null:
		return
	# hand offset in her own frame (x = her left/right, z = forward)
	var hp := hands_point()
	var inv := visual.global_transform.basis.orthonormalized().inverse()
	var off: Vector3 = inv * (hp - global_position)
	off.y = 0
	if off.length() < 0.02:
		return
	# yaw so that the hands sit between her and the machine, on the key's axis
	var want := -crank_axis   # direction from her body to the key
	var yaw := atan2(want.x, want.z) - atan2(off.x, off.z)
	visual.rotation.y = lerp_angle(visual.rotation.y, yaw, k)
	var world_off := visual.global_transform.basis.orthonormalized() * off
	var goal := crank_target - world_off
	goal.y = global_position.y
	global_position = global_position.lerp(goal, k)


func crank_click() -> void:
	_squash = Vector3(1.04, 0.95, 1.04)


func _physics_process(delta: float) -> void:
	var dir := Vector3.ZERO
	var want_sprint := false
	var jump_now := false
	var jump_held := true
	if not locked:
		if ai:
			dir = ai_dir
			want_sprint = ai_sprint
			jump_now = ai_jump
			ai_jump = false
		else:
			var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
			var yaw: float = rig.yaw if rig else 0.0
			dir = Vector3(iv.x, 0, iv.y).rotated(Vector3.UP, yaw)
			want_sprint = Input.is_action_pressed("sprint")
			jump_now = Input.is_action_just_pressed("jump")
			jump_held = Input.is_action_pressed("jump")
	if dir.length() > 1.0:
		dir = dir.normalized()

	var on_floor := is_on_floor()
	_coyote = COYOTE_TIME if on_floor else _coyote - delta
	_buffer = JUMP_BUFFER if jump_now else _buffer - delta

	# horizontal: fast linear acceleration / deceleration towards the target
	var top := SPRINT_SPEED if want_sprint else RUN_SPEED
	var hv := Vector3(velocity.x, 0, velocity.z)
	var target := dir * top
	var rate := (top / ACCEL_TIME) if dir.length() > 0.01 else (RUN_SPEED / DECEL_TIME)
	if hv.dot(target) < 0.0:
		rate = maxf(rate, SPRINT_SPEED / DECEL_TIME)   # reversing: brake hard
	if not on_floor:
		rate *= AIR_CONTROL
	hv = hv.move_toward(target, rate * delta)
	sprinting = want_sprint and hv.length() > RUN_SPEED + 0.5

	# vertical
	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = sqrt(2.0 * GRAVITY_UP * JUMP_HEIGHT)
		_buffer = 0.0
		_coyote = 0.0
		_squash = Vector3(0.86, 1.16, 0.86)
		jumped.emit()
	elif not on_floor:
		var g := GRAVITY_UP if (velocity.y > 0.0 and jump_held) else GRAVITY_DOWN
		velocity.y = maxf(velocity.y - g * delta, -30.0)
	velocity.x = hv.x
	velocity.z = hv.z
	_prev_vy = velocity.y
	move_and_slide()

	var now_floor := is_on_floor()
	if now_floor and not _was_on_floor:
		var impact := -_prev_vy
		if impact > 2.0:
			var k := clampf((impact - 2.0) / 8.0, 0.2, 1.0)
			_squash = Vector3(1.0 + 0.22 * k, 1.0 - 0.28 * k, 1.0 + 0.22 * k)
			dust_land.amount = int(8 + 14 * k)
			dust_land.restart()
			landed.emit(impact)
	_was_on_floor = now_floor

	# facing: turn towards the input direction at a fixed, very fast rate
	if dir.length() > 0.1 and not locked:
		visual.rotation.y = rotate_toward(visual.rotation.y, atan2(dir.x, dir.z), TURN_RATE * delta)

	_animate(delta, hv.length(), now_floor)


func _animate(delta: float, speed: float, on_floor: bool) -> void:
	# squash and stretch springs back to normal
	_squash = _squash.lerp(Vector3.ONE, 1.0 - exp(-13.0 * delta))
	squash_node.scale = _squash
	# lean into the run
	var lean := clampf(speed / SPRINT_SPEED, 0.0, 1.0) * 0.16 if on_floor else 0.05
	squash_node.rotation.x = lerpf(squash_node.rotation.x, lean, 1.0 - exp(-10.0 * delta))
	dust_run.emitting = on_floor and sprinting
	if _crank_pose:
		# rock between two frames of the heave: a steady winding rhythm
		var pos := anim.current_animation_position
		if pos >= CRANK_B and _crank_dir > 0.0:
			_crank_dir = -1.0
		elif pos <= CRANK_A and _crank_dir < 0.0:
			_crank_dir = 1.0
		anim.speed_scale = 0.8 * _crank_dir
		_place_for_crank(1.0 - exp(-14.0 * delta))
		return
	if pose != "":
		return
	if not on_floor:
		_air_t += delta
		_land_t = 0.0
		if anim_name != "jump":
			# walked off a ledge: straight into the airborne pose
			anim_name = "jump"
			anim.play("jump", 0.12)
			anim.seek(0.18, true)
		# hold the top of the hop while airborne
		var ap := anim.current_animation_position
		anim.speed_scale = 0.0 if ap >= 0.2 else 1.5
		return
	if anim_name == "jump" and _land_t <= 0.0 and _air_t > 0.0:
		# touch down: the landing dip of the jump clip, unless already running on
		_air_t = 0.0
		if speed < 3.0:
			_land_t = 0.2
			anim.seek(0.3, true)
			anim.speed_scale = 1.0
	if _land_t > 0.0:
		_land_t -= delta
		if speed < 3.0:
			return
		_land_t = 0.0
	if speed > 3.4:
		play_anim("run", 0.1)
		anim.speed_scale = clampf(speed / run_speed, 0.85, 1.9)
		_step += delta * anim.speed_scale * 2.0 / anim.current_animation_length
	elif speed > 0.35:
		play_anim("walk", 0.12)
		anim.speed_scale = clampf(speed / walk_speed, 0.6, 3.0)
		_step += delta * anim.speed_scale * 2.0 / anim.current_animation_length
	else:
		play_anim("idle", 0.15)
		anim.speed_scale = 1.0
		_step = 0.6
	if _step >= 1.0:
		_step -= 1.0
		footstep.emit(sprinting)
