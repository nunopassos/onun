extends Node3D
## The Lamplighter: a capital searchlight drone. Not frozen: it runs on the
## capital's power. It patrols a loop over the square with a cone of light.
## If the light stays on Juno for CATCH_TIME she is caught. Frozen objects
## block the light (raycast), so she can hide behind them.
## It hears machines being wound (turns to look for a few seconds) and can't
## resist investigating a lit lamp robot.

signal caught
signal spotted_changed(amount: float)

const B := preload("res://scripts/build.gd")
const CONE := preload("res://cone.gdshader")

const CATCH_TIME := 0.8
const SPEED := 2.6
const INVESTIGATE_SPEED := 4.5
const FOCUS_SPEED := 7.0
const TRACK_SPEED := 3.2
const SPOT_ANGLE := 21.0         # degrees, half-angle of the beam
const DETECT_ANGLE := 19.0
const RANGE := 24.0
const HEAR_RANGE := 16.0
const HEAR_TIME := 3.5
const LINGER := 2.5              # keeps staring after a distraction ends
const LOOK_AHEAD := 3.6
const C_COLD := Color(0.78, 0.9, 1.0)
const C_ALERT := Color(1.0, 0.42, 0.25)

@export var patrol: PackedVector3Array = PackedVector3Array([
	Vector3(-3, 6, 12), Vector3(6, 6, 12), Vector3(6, 6, 3), Vector3(-3, 6, 3)])
@export var start_index := 1

var player: Node3D
var machines: Array = []
var sfx: Node
var seen := 0.0                  # 0..1, caught at 1
var state := "patrol"            # patrol, investigate
var inv_pos := Vector3.ZERO
var inv_t := 0.0
var inv_light := false
var focus := Vector3.ZERO
var enabled := true
var cooldown := 0.0
var _i := 0
var _vel := Vector3.ZERO
var _clock := 0.0
var _beep := 0.0
var visual: Node3D
var light_pivot: Node3D
var spot: SpotLight3D
var cone: MeshInstance3D
var cone_mat: ShaderMaterial
var eye_mat: StandardMaterial3D
var rotors: Array[Node3D] = []
var hum: AudioStreamPlayer3D


func _ready() -> void:
	visual = get_node_or_null("Visual")
	if visual == null:
		visual = Node3D.new()
		visual.name = "Visual"
		add_child(visual)
		_build_visual()
	light_pivot = Node3D.new()
	light_pivot.name = "LightPivot"
	light_pivot.position = Vector3(0, -0.45, 0)
	add_child(light_pivot)
	spot = SpotLight3D.new()
	spot.light_color = C_COLD
	spot.light_energy = 12.0
	spot.spot_range = RANGE
	spot.spot_angle = SPOT_ANGLE
	spot.spot_angle_attenuation = 0.4
	spot.shadow_enabled = true
	spot.light_volumetric_fog_energy = 2.0
	light_pivot.add_child(spot)
	cone = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = tan(deg_to_rad(SPOT_ANGLE))
	cm.bottom_radius = 0.06
	cm.height = 1.0
	cm.radial_segments = 32
	cm.cap_top = false
	cm.cap_bottom = false
	cone.mesh = cm
	cone_mat = ShaderMaterial.new()
	cone_mat.shader = CONE
	cone.material_override = cone_mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.rotation_degrees.x = -90
	var cone_holder := Node3D.new()
	cone_holder.name = "Beam"
	light_pivot.add_child(cone_holder)
	cone_holder.add_child(cone)
	cone.position = Vector3(0, 0, -0.5)
	reset_to_start()


func _build_visual() -> void:
	var white := B.toon(Color(0.88, 0.9, 0.94), 0.0)
	white.set_shader_parameter("rim_color", Color(0.7, 0.85, 1.0))
	white.set_shader_parameter("rim_strength", 0.5)
	var dark := B.toon(Color(0.12, 0.13, 0.17), 0.0)
	var red := B.toon(Color(0.85, 0.1, 0.12), 0.0)
	red.set_shader_parameter("glow", Color(1.0, 0.15, 0.1))
	red.set_shader_parameter("glow_energy", 3.0)
	var body := B.sphere(visual, 0.55, Vector3.ZERO, white)
	body.scale = Vector3(1.0, 0.55, 1.25)
	B.cyl(visual, 0.42, 0.18, Vector3(0, -0.32, 0), dark)
	B.box(visual, Vector3(1.9, 0.08, 0.18), Vector3(0, 0.05, 0), dark, false)
	B.box(visual, Vector3(0.18, 0.08, 1.9), Vector3(0, 0.05, 0), dark, false)
	for p in [Vector3(0.95, 0.1, 0), Vector3(-0.95, 0.1, 0), Vector3(0, 0.1, 0.95), Vector3(0, 0.1, -0.95)]:
		var rotor := Node3D.new()
		rotor.position = p
		visual.add_child(rotor)
		B.cyl(rotor, 0.42, 0.03, Vector3.ZERO, white)
		B.box(rotor, Vector3(0.8, 0.02, 0.07), Vector3(0, 0.03, 0), dark, false)
		rotors.append(rotor)
	# a red "eye" strip so you can read where it faces
	B.box(visual, Vector3(0.5, 0.08, 0.05), Vector3(0, 0.0, -0.68), red, false)
	# capital insignia: a little brass sun
	var brass := B.toon(Color(0.95, 0.75, 0.35), 0.0)
	B.cyl(visual, 0.16, 0.03, Vector3(0, 0.3, 0), brass)
	var red_light := OmniLight3D.new()
	red_light.light_color = Color(1.0, 0.2, 0.15)
	red_light.light_energy = 0.8
	red_light.omni_range = 2.5
	red_light.position = Vector3(0, 0, -0.8)
	visual.add_child(red_light)


func reset_to_start() -> void:
	_i = start_index
	global_position = patrol[(start_index + patrol.size() - 1) % patrol.size()]
	state = "patrol"
	seen = 0.0
	var dir := (patrol[_i] - global_position).normalized()
	focus = Vector3(global_position.x, 0, global_position.z) + Vector3(dir.x, 0, dir.z) * LOOK_AHEAD
	reset_physics_interpolation()


## After catching Juno: look away and carry on.
func after_catch() -> void:
	seen = 0.0
	cooldown = 2.0
	state = "patrol"
	spotted_changed.emit(0.0)


## Heard a machine being wound.
func hear(pos: Vector3) -> void:
	if state == "investigate" and inv_light:
		return
	if global_position.distance_to(pos) > HEAR_RANGE:
		return
	state = "investigate"
	inv_pos = pos
	inv_t = HEAR_TIME
	inv_light = false


func _physics_process(delta: float) -> void:
	_clock += delta
	if sfx and hum == null:
		hum = sfx.loop_3d("drone", self, -6.0)
		hum.play()
	# a lit lamp robot pulls it in
	for m in machines:
		if m.attracts_drone and m.is_running():
			state = "investigate"
			inv_pos = m.light_point()
			inv_t = LINGER
			inv_light = true

	var goal := global_position
	var speed := SPEED
	var want_focus := focus
	if state == "patrol":
		var target: Vector3 = patrol[_i]
		if global_position.distance_to(target) < 0.3:
			_i = (_i + 1) % patrol.size()
			target = patrol[_i]
		goal = target
		var d := (target - global_position)
		d.y = 0
		if d.length() > 0.01:
			want_focus = Vector3(global_position.x, 0, global_position.z) + d.normalized() * LOOK_AHEAD
	else:
		inv_t -= delta
		# hover beside the point of interest and stare at it
		var away := global_position - inv_pos
		away.y = 0
		if away.length() < 0.01:
			away = Vector3(1, 0, 0)
		goal = inv_pos + away.normalized() * 3.2
		goal.y = patrol[0].y
		speed = INVESTIGATE_SPEED
		want_focus = inv_pos
		if inv_t <= 0.0:
			state = "patrol"
			inv_light = false
	# tracking Juno while she is in the light: the beam drags after her
	var focus_speed := FOCUS_SPEED * (1.8 if inv_light else 1.0)
	if seen > 0.05 and player and not inv_light:
		want_focus = player.global_position + Vector3(0, 0.5, 0)
		focus_speed = TRACK_SPEED
		speed *= 0.3
	var to_goal := goal - global_position
	var step := minf(to_goal.length(), speed * delta)
	var v := to_goal.normalized() * step / maxf(delta, 0.0001) if to_goal.length() > 0.001 else Vector3.ZERO
	_vel = _vel.lerp(v, 1.0 - exp(-4.0 * delta))
	global_position += _vel * delta
	focus = focus.move_toward(want_focus, focus_speed * delta)

	# body: bob, bank into its motion, face the focus
	visual.position.y = sin(_clock * 2.1) * 0.12
	var flat := focus - global_position
	flat.y = 0
	if flat.length() > 0.1:
		var yaw := atan2(-flat.x, -flat.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-3.0 * delta))
	visual.rotation.z = lerpf(visual.rotation.z, -_vel.x * 0.05, 0.1)
	visual.rotation.x = lerpf(visual.rotation.x, _vel.z * 0.05, 0.1)
	for r in rotors:
		r.rotation.y += delta * 30.0
	light_pivot.look_at(focus, Vector3.UP)
	var beam_len := clampf(light_pivot.global_position.distance_to(focus) * 1.25, 2.0, RANGE)
	(light_pivot.get_node("Beam") as Node3D).scale = Vector3.ONE * beam_len

	_detect(delta)
	var alert := clampf(seen * 1.5, 0.0, 1.0)
	var col := C_COLD.lerp(C_ALERT, alert)
	spot.light_color = col
	cone_mat.set_shader_parameter("color", col)
	cone_mat.set_shader_parameter("intensity", 0.2 + alert * 0.2)


func _detect(delta: float) -> void:
	cooldown -= delta
	var visible_now := enabled and cooldown <= 0.0 and player != null and player.visible and _can_see_player()
	var before := seen
	if visible_now:
		seen = minf(1.0, seen + delta / CATCH_TIME)
		_beep -= delta
		if _beep <= 0.0 and sfx:
			_beep = lerpf(0.3, 0.08, seen)
			sfx.play("spotted", -6.0, 1.0 + seen * 0.6)
	else:
		seen = maxf(0.0, seen - delta / (CATCH_TIME * 1.4))
		_beep = 0.0
	if seen != before:
		spotted_changed.emit(seen)
	if seen >= 1.0:
		seen = 0.0
		caught.emit()


func _can_see_player() -> bool:
	var origin := light_pivot.global_position
	var fwd := -light_pivot.global_transform.basis.z
	var space := get_world_3d().direct_space_state
	for h in [0.45, 1.0, 1.45]:
		var p: Vector3 = player.global_position + Vector3(0, h, 0)
		var to := p - origin
		if to.length() > RANGE:
			continue
		if rad_to_deg(fwd.angle_to(to)) > DETECT_ANGLE:
			continue
		var q := PhysicsRayQueryParameters3D.create(origin, p, B.LAYER_WORLD)
		if space.intersect_ray(q).is_empty():
			return true
	return false


## Is a point inside the beam's cone right now (for autoplay planning)?
func beam_covers(p: Vector3, margin_deg := 6.0) -> bool:
	var origin := light_pivot.global_position
	var fwd := -light_pivot.global_transform.basis.z
	return rad_to_deg(fwd.angle_to(p - origin)) < DETECT_ANGLE + margin_deg
