extends CharacterBody3D
## One member of the troupe. Starts LOST out in the dark field, FOLLOWs the
## explorer once she reaches them, then RETURNs to their spot by the fire and
## PERFORMs there.

enum { LOST, FOLLOW, RETURN, PERFORM }

const WALK := 3.0
const RUN := 6.8
const RECRUIT_DIST := 3.2
const HOME_RADIUS := 11.0  # reaching this close to the fire sends them home

var main: Node
var title := ""
var model: Node3D
var ap: AnimationPlayer
var clips: Array = []
var home := Vector3.ZERO
var home_yaw := 0.0
var wagon := -1
var state := LOST
var order := 0  # place in the line behind the explorer
var wisp: Node3D
var label: Label3D
var current := ""
var timer := 0.0
var greet := 0.0


func setup(m: Node, info: Array, lost_pos: Vector3) -> void:
	main = m
	title = info[8]
	home = Vector3(info[1], 0, info[2])
	home_yaw = deg_to_rad(info[3])
	clips = info[4]
	collision_layer = 2
	collision_mask = 1
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	col.shape = cap
	col.position = Vector3(0, 0.85, 0)
	add_child(col)
	model = main._load(info[0])
	add_child(model)
	ap = main._anim_player(model)
	if ap:
		main._loop_all(ap)
	global_position = lost_pos
	_face(randf() * TAU)
	_play("look_around" if ap and ap.has_animation("look_around") else "idle")
	if ap and ap.current_animation != "":
		ap.seek(randf() * ap.get_animation(ap.current_animation).length, true)
	_build_wisp()
	label = Label3D.new()
	label.text = title
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.outline_size = 10
	label.modulate = Color(1.0, 0.9, 0.7)
	label.position = Vector3(0, 2.3, 0)
	label.visible = false
	label.no_depth_test = true
	add_child(label)


func _build_wisp() -> void:
	wisp = Node3D.new()
	add_child(wisp)
	wisp.position = Vector3(0, 2.6, 0)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.7, 0.85, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.6, 0.8, 1.0)
	mat.emission_energy_multiplier = 6.0
	sm.material = mat
	orb.mesh = sm
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wisp.add_child(orb)
	# a faint beam so you can spot them from the camp
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 0.18
	cm.height = 26.0
	cm.radial_segments = 8
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.albedo_color = Color(0.35, 0.5, 0.9, 0.22)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.material = bm
	beam.mesh = cm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(0, 13.0, 0)
	wisp.add_child(beam)
	var l := OmniLight3D.new()
	l.light_color = Color(0.55, 0.7, 1.0)
	l.light_energy = 1.2
	l.omni_range = 4.0
	wisp.add_child(l)


func _physics_process(delta: float) -> void:
	var player = main.player
	var to_player: Vector3 = player.global_position - global_position
	to_player.y = 0
	match state:
		LOST:
			wisp.position.y = 2.6 + sin(Time.get_ticks_msec() * 0.003 + order) * 0.15
			label.visible = to_player.length() < 9.0
			if to_player.length() < RECRUIT_DIST and main.playing:
				_recruit()
			_settle(delta)
		FOLLOW:
			if greet > 0.0:
				greet -= delta
				_settle(delta)
				_face_toward(player.global_position, delta)
				return
			var behind: Vector3 = player.global_position - player.get_facing() * (1.6 + order * 1.3)
			var to := behind - global_position
			to.y = 0
			var dist := to.length()
			var speed := 0.0
			if dist > 0.8:
				speed = RUN if dist > 4.5 else WALK * clamp(dist / 1.5, 0.4, 1.2)
			_move(to.normalized() * speed, delta)
			var from_fire := Vector2(global_position.x, global_position.z).length()
			if from_fire < HOME_RADIUS:
				state = RETURN
				main.troupe_arrived(self)
		RETURN:
			var to := home - global_position
			to.y = 0
			if to.length() < 0.35:
				state = PERFORM
				velocity = Vector3.ZERO
				_face(home_yaw)
				timer = 0.0
				_next_clip()
			else:
				_move(to.normalized() * min(WALK, to.length() * 2.0 + 0.5), delta)
		PERFORM:
			_face_lerp(home_yaw, delta)
			timer -= delta
			if timer <= 0.0:
				_next_clip()


func _recruit() -> void:
	state = FOLLOW
	label.visible = false
	wisp.queue_free()
	greet = 1.2
	order = main.followers_count()
	_play("wave_goodbye_01" if ap.has_animation("wave_goodbye_01") else "wave_goodbye_02")
	main.troupe_found(self)


func _settle(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, 20 * delta)
	velocity.z = move_toward(velocity.z, 0, 20 * delta)
	velocity.y = -1.0
	move_and_slide()
	if state == LOST:
		return
	if greet <= 0.0:
		_play("idle")


func _move(want: Vector3, delta: float) -> void:
	var acc := 12.0
	velocity.x = move_toward(velocity.x, want.x, acc * delta)
	velocity.z = move_toward(velocity.z, want.z, acc * delta)
	velocity.y = -1.0
	move_and_slide()
	var flat := Vector2(velocity.x, velocity.z)
	var sp := flat.length()
	if sp > 0.3:
		_face_lerp(atan2(velocity.x, velocity.z), delta)
		if sp > 4.5 and ap.has_animation("run"):
			_play("run")
			ap.speed_scale = clamp(sp / 5.5, 0.8, 1.3)
		else:
			_play("walk")
			ap.speed_scale = clamp(sp / 2.6, 0.6, 1.5)
	else:
		_play("idle")
		ap.speed_scale = 1.0


func _next_clip() -> void:
	ap.speed_scale = 1.0
	var avail := clips.filter(func(c): return ap.has_animation(c))
	if avail.is_empty():
		avail = ["idle"]
	_play(avail[randi() % avail.size()])
	timer = randf_range(6.0, 10.0)


func _face(yaw: float) -> void:
	model.rotation.y = yaw + main._yaw("")


func _face_lerp(yaw: float, delta: float) -> void:
	model.rotation.y = lerp_angle(model.rotation.y, yaw + main._yaw(""), clamp(8.0 * delta, 0.0, 1.0))


func _face_toward(p: Vector3, delta: float) -> void:
	var d := p - global_position
	_face_lerp(atan2(d.x, d.z), delta)


func _play(clip: String) -> void:
	if ap and clip != current and ap.has_animation(clip):
		current = clip
		ap.play(clip, 0.3)
