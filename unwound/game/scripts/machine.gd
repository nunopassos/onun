extends Node3D
## A frozen machine Juno can wind.
##
## Hold E next to its key: the spring winds up in ratchet clicks (the meter
## fills). Release to set it running; run time scales with how far you wound.
## Releasing inside the gold sweet spot is a "Perfect wind" (+3 s). Winding past
## it into the red overwinds the spring: the machine jams for 3 s with sparks.
## While it runs, colour floods back into the world around it.
##
## Subclasses build their look in _build_visual() under the "Visual" child (or
## an art scene can provide "Visual" already) and react in _machine_physics().

signal started(perfect: bool)
signal stopped
signal jammed
signal clicked(fill: float)

const B := preload("res://scripts/build.gd")
const RING := preload("res://ring.gdshader")

const SWEET_LO := 0.78
const SWEET_HI := 0.88
const MIN_FILL := 0.1
const CLICK_STEP := 0.05
const BASE_RUN := 1.5
const MAX_RUN := 7.5          # run time at the bottom of the sweet spot
const PERFECT_BONUS := 3.0
const JAM_TIME := 3.0
const RAMP_DOWN := 1.5        # last seconds: faster ticking, flicker

const C_AMBER := Color(1.0, 0.62, 0.18)
const C_GOLD := Color(1.0, 0.82, 0.3)
const C_TEAL := Color(0.25, 0.95, 0.88)
const C_RED := Color(1.0, 0.25, 0.12)

@export var display_name := "machine"
@export var run_scale := 1.0
@export var flood_radius := 7.0
@export var flood_slot := 0
@export var ring_height := 2.6
@export var wind_range := 1.9
@export var attracts_drone := false   # its light lures the Lamplighter
@export var hum_db := -10.0

var sfx: Node
var state := "frozen"   # frozen, cranking, running, jammed
var fill := 0.0
var t := 0.0
var run_total := 1.0
var jam_t := 0.0
var flood_r := 0.0
var flash := 0.0
var flash_color := C_AMBER
var last_result := ""
var mats: Array[ShaderMaterial] = []
var visual: Node3D
var ring: MeshInstance3D
var ring_mat: ShaderMaterial
var warm_light: OmniLight3D
var steam: CPUParticles3D
var burst: CPUParticles3D
var jam_sparks: CPUParticles3D
var hum: AudioStreamPlayer3D
var key_node: Node3D
var key_angle := 0.0
var _key_shown := 0.0
var _notch := 0
var _tick_acc := 0.0
var _clock := 0.0


func _ready() -> void:
	visual = get_node_or_null("Visual")
	if visual == null:
		visual = Node3D.new()
		visual.name = "Visual"
		add_child(visual)
		_build_visual()
	for m in B.toon_materials(visual):
		if not mats.has(m):
			mats.append(m)
	ring = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.95, 0.95)
	ring.mesh = qm
	ring_mat = ShaderMaterial.new()
	ring_mat.shader = RING
	ring.material_override = ring_mat
	ring.visible = false
	ring.top_level = true
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	warm_light = OmniLight3D.new()
	warm_light.light_color = Color(1.0, 0.66, 0.32)
	warm_light.light_energy = 0.0
	warm_light.omni_range = flood_radius * 1.15
	warm_light.top_level = true
	add_child(warm_light)
	steam = B.particles(self, Color(0.85, 0.95, 1.0, 0.28), 18, 1.4, 0.11)
	steam.direction = Vector3(0, 1, 0)
	steam.spread = 18
	steam.initial_velocity_min = 0.8
	steam.initial_velocity_max = 1.4
	steam.gravity = Vector3(0.15, 0.25, 0)
	steam.damping_min = 0.4
	steam.damping_max = 0.6
	steam.local_coords = false
	burst = B.particles(self, C_TEAL, 40, 0.8, 0.04, 4.0)
	burst.one_shot = true
	burst.explosiveness = 0.9
	burst.direction = Vector3(0, 1, 0)
	burst.spread = 75
	burst.initial_velocity_min = 2.5
	burst.initial_velocity_max = 5.0
	burst.gravity = Vector3(0, -6.0, 0)
	jam_sparks = B.particles(self, Color(1.0, 0.55, 0.15), 30, 0.5, 0.03, 5.0)
	jam_sparks.direction = Vector3(0, 1, 0)
	jam_sparks.spread = 60
	jam_sparks.initial_velocity_min = 2.0
	jam_sparks.initial_velocity_max = 4.0
	jam_sparks.gravity = Vector3(0, -9.0, 0)
	jam_sparks.local_coords = false
	_build_key()
	_place_fx()


## The big brass wind-up key: always warm gold, so you can spot what is windable.
func _build_key() -> void:
	key_node = Node3D.new()
	key_node.name = "Key"
	key_node.top_level = true
	add_child(key_node)
	var brass := B.toon(Color(0.95, 0.72, 0.3), 0.0)
	brass.set_shader_parameter("rim_color", Color(1.0, 0.8, 0.4))
	brass.set_shader_parameter("rim_strength", 0.6)
	brass.set_shader_parameter("glow", Color(1.0, 0.6, 0.2))
	brass.set_shader_parameter("glow_energy", 0.25)
	var shaft := B.cyl(key_node, 0.035, 0.26, Vector3(0, 0, -0.13), brass)
	shaft.rotation_degrees.x = 90
	for s in [-1.0, 1.0]:
		var bow := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.07
		tm.outer_radius = 0.12
		bow.mesh = tm
		bow.material_override = brass
		bow.position = Vector3(s * 0.1, 0, -0.3)
		bow.rotation_degrees.z = 90
		key_node.add_child(bow)


## Override: build placeholder geometry under `visual`, register materials via toon().
func _build_visual() -> void:
	pass


## Override for moving machines.
func _machine_physics(_delta: float) -> void:
	pass


## A toon material whose colour comes back when the machine runs.
func toon(color: Color) -> ShaderMaterial:
	var m := B.toon(color, 1.0)
	mats.append(m)
	return m


## Where Juno winds it (the key hole).
func key_point() -> Vector3:
	return global_position


## Where the brass key sticks out of the machine, and the way it points.
func key_mount() -> Vector3:
	return key_point() + Vector3(0, 0.5, 0)


func key_axis() -> Vector3:
	var a := key_point() - global_position
	a.y = 0
	return a.normalized() if a.length() > 0.01 else Vector3.FORWARD


## Where Juno's hands close on the key: its bow, at the end of the shaft.
func key_grip() -> Vector3:
	return key_mount() + key_axis() * 0.3


## Centre of the colour flood and its warm light.
func flood_center() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)


func ring_anchor() -> Vector3:
	return global_position + Vector3(0, ring_height, 0)


## Where the drone looks when it investigates.
func light_point() -> Vector3:
	return global_position + Vector3(0, 1.5, 0)


func is_running() -> bool:
	return state == "running"


func can_wind() -> bool:
	return state == "frozen"


func begin_wind() -> void:
	state = "cranking"
	fill = 0.0
	_notch = 0
	last_result = ""


## Called every physics frame while E is held. Returns true if it just jammed.
func crank(delta: float) -> bool:
	if state != "cranking":
		return false
	# the spring gets stiffer near the top
	var rate := 0.55 if fill < 0.6 else 0.34
	fill = minf(1.0, fill + rate * delta)
	var n := int(fill / CLICK_STEP + 0.0001)
	if n > _notch:
		_notch = n
		clicked.emit(fill)
		key_angle += TAU / 10.0
		if sfx:
			sfx.play_at("click", key_point(), -2.0, 0.85 + fill * 0.55)
	if fill >= 1.0:
		_jam()
		return true
	return false


## E released. Returns "fizzle", "jam", "perfect" or "ok".
func release() -> String:
	if state != "cranking":
		return ""
	if fill < MIN_FILL:
		state = "frozen"
		fill = 0.0
		last_result = "fizzle"
		if sfx:
			sfx.play_at("fizzle", key_point(), -4.0)
		return last_result
	if fill > SWEET_HI:
		_jam()
		return last_result
	var perfect := fill >= SWEET_LO
	var run := lerpf(BASE_RUN, MAX_RUN, clampf(fill / SWEET_LO, 0.0, 1.0))
	if perfect:
		run += PERFECT_BONUS
	start(run * run_scale, perfect)
	return last_result


func cancel_wind() -> void:
	if state == "cranking":
		state = "frozen"
		fill = 0.0


func start(run: float, perfect := false) -> void:
	state = "running"
	t = run
	run_total = run
	_tick_acc = 0.0
	last_result = "perfect" if perfect else "ok"
	flash = 0.9 if perfect else 0.6
	flash_color = C_GOLD if perfect else C_AMBER
	burst.color_ramp.set_color(0, C_GOLD if perfect else C_TEAL)
	burst.color_ramp.set_color(1, Color(C_TEAL.r, C_TEAL.g, C_TEAL.b, 0.0))
	burst.amount = 70 if perfect else 40
	burst.restart()
	steam.emitting = true
	if sfx:
		sfx.play_at("release", key_point(), 0.0)
		if perfect:
			sfx.play("perfect", -3.0)
	if hum == null and sfx:
		hum = sfx.loop_3d("hum", self, hum_db)
	if hum:
		hum.play()
	started.emit(perfect)


func _jam() -> void:
	state = "jammed"
	jam_t = JAM_TIME
	fill = 0.0
	flash = 1.2
	flash_color = C_RED
	last_result = "jam"
	jam_sparks.emitting = true
	if sfx:
		sfx.play_at("jam", key_point(), 0.0)
	jammed.emit()


func _stop() -> void:
	state = "frozen"
	steam.emitting = false
	if hum:
		hum.stop()
	if sfx:
		sfx.play_at("fizzle", key_point(), -6.0, 0.7)
	stopped.emit()


func _place_fx() -> void:
	if key_node:
		var km := key_mount()
		key_node.look_at_from_position(km, km + key_axis(), Vector3.UP)
		key_node.rotate_object_local(Vector3.FORWARD, _key_shown)
	var c := flood_center()
	warm_light.global_position = c + Vector3(0, 2.4, 0)
	steam.global_position = ring_anchor() - Vector3(0, 0.9, 0)
	burst.global_position = key_point() + Vector3(0, 0.9, 0)
	jam_sparks.global_position = key_point() + Vector3(0, 0.9, 0)


func _physics_process(delta: float) -> void:
	_clock += delta
	match state:
		"running":
			t -= delta
			if t <= RAMP_DOWN:
				# running down: faster ticks and a teal flicker
				var interval := lerpf(0.09, 0.28, clampf(t / RAMP_DOWN, 0.0, 1.0))
				_tick_acc += delta
				if _tick_acc >= interval:
					_tick_acc = 0.0
					if sfx:
						sfx.play_at("tick", ring_anchor(), -4.0, 1.2)
					flash = 0.55
					flash_color = C_TEAL
			else:
				_tick_acc += delta
				if _tick_acc >= 0.5:
					_tick_acc = 0.0
					if sfx:
						sfx.play_at("tick", ring_anchor(), -14.0)
			if t <= 0.0:
				_stop()
		"jammed":
			jam_t -= delta
			if fmod(jam_t, 0.4) < 0.05:
				flash = 0.8
				flash_color = C_RED
			if jam_t <= 0.0:
				state = "frozen"
				jam_sparks.emitting = false
	if state == "running":
		key_angle -= delta * 2.2   # the spring unwinding
	_key_shown = lerpf(_key_shown, key_angle, 1.0 - exp(-25.0 * delta))
	_machine_physics(delta)
	_place_fx()

	# colour flood: grows quickly from the machine, drains back slowly
	var target_r := 0.0
	if state == "running":
		target_r = flood_radius
	elif state == "cranking":
		target_r = fill * 1.6
	elif state == "jammed":
		target_r = 0.6
	var speed := flood_radius / 0.75 if target_r > flood_r else flood_radius / 1.4
	flood_r = move_toward(flood_r, target_r, speed * delta)
	var c := flood_center()
	RenderingServer.global_shader_parameter_set("flood%d" % flood_slot, Vector4(c.x, c.y, c.z, flood_r))

	flash = maxf(0.0, flash - delta * 2.2)
	for m in mats:
		m.set_shader_parameter("flash", flash)
		m.set_shader_parameter("flash_color", flash_color)
	var on := flood_r / flood_radius
	warm_light.light_energy = on * 1.1
	if state == "jammed":
		warm_light.light_color = Color(1.0, 0.35, 0.15)
		warm_light.light_energy = 1.2 if fmod(_clock, 0.2) < 0.1 else 0.4
	else:
		warm_light.light_color = Color(1.0, 0.66, 0.32)

	ring.visible = state == "running"
	if ring.visible:
		ring.global_position = ring_anchor()
		ring_mat.set_shader_parameter("progress", clampf(t / run_total, 0.0, 1.0))
		var low := t <= RAMP_DOWN
		ring_mat.set_shader_parameter("color", C_TEAL if low else (C_GOLD if last_result == "perfect" else C_AMBER))
		ring_mat.set_shader_parameter("alpha", (1.0 if fmod(t, 0.2) < 0.12 else 0.25) if low else 1.0)
		var pulse := 1.0 + (0.12 * absf(sin(t * 12.0)) if low else 0.0)
		ring.scale = Vector3.ONE * pulse
