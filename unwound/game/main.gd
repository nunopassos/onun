extends Node3D
## Unwound: wind-up key greybox.
## The whole of Brass Junction is frozen. Juno winds a frozen machine with her key
## and it runs for a few seconds, then freezes again.
##
## Controls: WASD/arrows move, mouse (click to capture) or Z/C orbit the camera,
## E winds the machine in front of you, R restarts, Esc frees the mouse.
##
## Test mode:  Godot --headless --path . -- --autoplay
##   Juno plays the whole solution by herself and prints AUTOPLAY OK.
## Screenshots (needs a window):  Godot --path . -- --shots
##   Same run, saving 4 PNGs to ./shots (or --shots=/some/folder).

const TOON := preload("res://toon.gdshader")
const RING := preload("res://ring.gdshader")
const JUNO_PATH := "res://models/juno.glb"
const TICK_PATH := "res://models/tick.glb"
const JUNO_HEIGHT := 1.6
const TICK_HEIGHT := JUNO_HEIGHT * 0.72
const MODEL_YAW := -90.0   # the models face +X in the file

const SPEED := 3.4
const GRAVITY := 18.0
const WIND_TIME := 1.1     # Juno's wind pose
const RUN_TIME := 6.5      # how long a wound machine runs
const FADE_TIME := 0.9     # colour draining back out
const WIND_RANGE := 2.1

const START_POS := Vector3(0, 0, 14)
const RESPAWN_POS := Vector3(3.2, 0.1, -3.2)    # just in front of the lift
const LAMP_POS := Vector3(2.5, 0, 6.0)
const LIFT_XZ := Vector2(3.2, -6.0)
const LIFT_TOP := 3.0
const CRANE_PIVOT := Vector3(-6.0, 3.0, -7.8)
const PLANK_OFFSET := Vector3(3.0, -0.15, -3.2)  # plank centre from the pivot when it bridges the gap
const PLANK_SIZE := Vector3(1.6, 0.3, 6.4)
const CAB_POS := Vector3(-3.0, 3.0, -17.5)

const HINT := "Lift's round the back, kid. Be quick about it."

# colours (their real, wound-up colours)
const C_SAND := Color(0.78, 0.62, 0.42)
const C_ADOBE := Color(0.82, 0.5, 0.34)
const C_WOOD := Color(0.55, 0.34, 0.2)
const C_RED := Color(0.75, 0.22, 0.18)
const C_TEAL := Color(0.18, 0.62, 0.62)
const C_BRASS := Color(0.86, 0.64, 0.28)
const C_IRON := Color(0.32, 0.33, 0.36)
const C_CACTUS := Color(0.3, 0.55, 0.32)
const C_AMBER := Color(1.0, 0.62, 0.18)
const C_TEAL_FLASH := Color(0.2, 0.95, 0.9)

var player: CharacterBody3D
var juno_pivot: Node3D
var juno_anim: AnimationPlayer
var tick: Node3D
var tick_anim: AnimationPlayer
var tick_greeting := 0.0
var cam_pivot: Node3D
var spring: SpringArm3D
var camera: Camera3D
var cam_yaw := 0.0
var cam_pitch := -0.33
var juno_anim_name := ""
var tick_anim_name := ""

var machines: Array = []   # Array of Dictionary
var lamp: Dictionary
var lift: Dictionary
var crane: Dictionary
var lift_body: AnimatableBody3D
var lift_y := 0.0
var plank_body: AnimatableBody3D
var crane_arm: Node3D
var crane_angle := PI * 0.5   # 0 = bridging the gap
var lamp_head: Node3D
var lamp_light: OmniLight3D
var lamp_speech: Label3D
var cab: Node3D
var cab_speed := 0.0

var busy := false
var ended := false
var falls := 0
var hud_top: Label
var hud_prompt: Label
var end_panel: PanelContainer

# test modes
var autoplay := false
var shot_dir := ""
var route_i := 0
var route_timer := 0.0
var route_wait := 0.0
var wait_for := ""
var shots_taken := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--autoplay":
			autoplay = true
		elif arg == "--shots":
			shot_dir = ProjectSettings.globalize_path("res://shots")
			autoplay = true
		elif arg.begins_with("--shots="):
			shot_dir = arg.substr(8)
			autoplay = true
	if shot_dir != "":
		DirAccess.make_dir_recursive_absolute(shot_dir)
	elif autoplay:
		Engine.time_scale = 2.0
	_setup_input()
	_build_environment()
	_build_town()
	_build_platforms()
	_build_lamp_robot()
	_build_lift()
	_build_crane()
	_build_train()
	_build_player()
	_build_tick()
	_build_camera()
	_build_ui()
	if shot_dir != "":
		_overview_shot()


# ---------------------------------------------------------------- input

func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"cam_left": [KEY_Z], "cam_right": [KEY_C],
		"wind": [KEY_E], "restart": [KEY_R], "release_mouse": [KEY_ESCAPE],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not ended:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= event.relative.x * 0.005
		cam_pitch = clamp(cam_pitch - event.relative.y * 0.004, -1.1, 0.2)
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("restart"):
		_restart()
	elif event.is_action_pressed("wind") and not autoplay:
		_try_wind()


func _restart() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


# ---------------------------------------------------------------- building blocks

func _toon(color: Color, frozen := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("frozen", frozen)
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, solid := true, parent: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if solid:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


func _cyl(radius: float, height: float, pos: Vector3, mat: Material, solid := false, parent: Node = self, top_radius := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = radius if top_radius < 0.0 else top_radius
	cm.height = height
	cm.radial_segments = 16
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if solid:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = radius
		sh.height = height
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


func _sphere(radius: float, pos: Vector3, mat: Material, parent: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _label3d(text: String, pos: Vector3, size: int, color: Color, parent: Node = self) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 10
	l.modulate = color
	l.outline_modulate = Color(0.05, 0.06, 0.1)
	l.position = pos
	parent.add_child(l)
	return l


func _new_machine(name: String, pos_fn: Callable, ring_offset: Vector3) -> Dictionary:
	var ring := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.9, 0.9)
	ring.mesh = qm
	var rm := ShaderMaterial.new()
	rm.shader = RING
	ring.material_override = rm
	ring.visible = false
	add_child(ring)
	var m := {
		"name": name, "pos": pos_fn, "mats": [], "frozen": 1.0, "flash": 0.0,
		"state": "frozen", "t": 0.0, "ring": ring, "ring_mat": rm, "ring_offset": ring_offset,
	}
	machines.append(m)
	return m


func _machine_mat(m: Dictionary, color: Color) -> ShaderMaterial:
	var mat := _toon(color, 1.0)
	m["mats"].append(mat)
	return mat


# ---------------------------------------------------------------- world

func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.03, 0.05, 0.13)
	sky_mat.sky_horizon_color = Color(0.2, 0.2, 0.33)
	sky_mat.ground_horizon_color = Color(0.14, 0.13, 0.2)
	sky_mat.ground_bottom_color = Color(0.04, 0.04, 0.07)
	sky_mat.sun_angle_max = 4.0
	sky_mat.sun_curve = 0.3
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.46, 0.7)
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.18, 0.3)
	env.fog_density = 0.012
	env.fog_sky_affect = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.72, 1.0)
	moon.light_energy = 1.05
	moon.rotation_degrees = Vector3(-38, 35, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 45.0
	add_child(moon)

	# a few stars: tiny unshaded dots on a dome
	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.albedo_color = Color(0.85, 0.9, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 140:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.12, 1.0), rng.randf_range(-1, 1)).normalized()
		var s := _sphere(rng.randf_range(0.15, 0.35), dir * 180.0, star_mat)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_town() -> void:
	var sand := _toon(C_SAND)
	sand.set_shader_parameter("grain", 0.14)
	# ground south of the rail cutting, and the cutting floor far below
	_box(Vector3(44, 6, 31), Vector3(0, -3, 6.5), sand)
	_box(Vector3(44, 1, 4.2), Vector3(0, -6.5, -11), _toon(Color(0.25, 0.2, 0.2)))

	# the main street: buildings either side
	var adobe := _toon(C_ADOBE)
	var wood := _toon(C_WOOD)
	var teal := _toon(C_TEAL)
	var red := _toon(C_RED)
	var dark := _toon(Color(0.12, 0.1, 0.12))
	# west side
	_building(Vector3(-11, 0, 10), Vector3(6, 4, 6), adobe, red, dark, "")
	_building(Vector3(-11.5, 0, 2), Vector3(5, 5.5, 5), wood, teal, dark, "HOTEL")
	_building(Vector3(-14, 0, -4.5), Vector3(5, 3.5, 5), adobe, wood, dark, "")
	# east side: the diner and its outdoor counter
	_building(Vector3(10, 0, 5.5), Vector3(6, 3.6, 7), _toon(Color(0.92, 0.85, 0.72)), red, dark, "DINER")
	var counter := _box(Vector3(0.9, 1.05, 4.6), Vector3(6.4, 0.525, 5.5), red)
	_box(Vector3(1.1, 0.08, 4.8), Vector3(6.35, 1.09, 5.5), _toon(Color(0.9, 0.9, 0.86)), false)
	for i in 4:
		var z := 3.8 + i * 1.15
		_cyl(0.06, 0.7, Vector3(5.5, 0.35, z), _toon(C_IRON))
		_cyl(0.24, 0.1, Vector3(5.5, 0.75, z), red)
	counter.name = "DinerCounter"
	# a coffee pot and cups left mid-pour
	_cyl(0.12, 0.25, Vector3(6.35, 1.25, 4.6), _toon(C_IRON))
	_cyl(0.06, 0.1, Vector3(6.3, 1.18, 6.0), _toon(Color(0.95, 0.95, 0.9)))
	_building(Vector3(12, 0, 15), Vector3(5, 3, 5), wood, adobe, dark, "")
	_building(Vector3(-10, 0, 17), Vector3(5, 3.2, 4), adobe, teal, dark, "")

	# the station house in front of the raised loading dock
	_building(Vector3(-3, 0, -0.5), Vector3(10, 4.5, 4), _toon(Color(0.7, 0.42, 0.3)), teal, dark, "BRASS JUNCTION")

	# water tower
	var tw := _toon(C_WOOD)
	for p in [Vector2(-1.3, -1.3), Vector2(1.3, -1.3), Vector2(-1.3, 1.3), Vector2(1.3, 1.3)]:
		_cyl(0.14, 6.2, Vector3(11 + p.x, 3.1, -5 + p.y), tw, true)
	_cyl(2.1, 3.2, Vector3(11, 7.8, -5), _toon(Color(0.6, 0.4, 0.26)), false)
	_cyl(2.25, 0.9, Vector3(11, 9.8, -5), _toon(C_IRON), false, self, 0.2)
	_cyl(0.12, 2.0, Vector3(9.4, 6.0, -5), _toon(C_IRON))

	# street lamps (frozen, so only a faint glow)
	for p in [Vector3(-4.5, 0, 9), Vector3(4.5, 0, 12), Vector3(-5, 0, 3.2)]:
		_cyl(0.07, 3.4, p + Vector3(0, 1.7, 0), _toon(C_IRON), true)
		var bulb := _toon(Color(1, 0.9, 0.6), 0.6)
		bulb.set_shader_parameter("glow", C_AMBER)
		bulb.set_shader_parameter("glow_energy", 2.0)
		_sphere(0.2, p + Vector3(0, 3.5, 0), bulb)
		var ol := OmniLight3D.new()
		ol.light_color = Color(1.0, 0.75, 0.45)
		ol.light_energy = 0.55
		ol.omni_range = 7.0
		ol.position = p + Vector3(0, 3.3, 0)
		add_child(ol)

	# cacti around the edges
	var cactus := _toon(C_CACTUS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for p in [Vector2(-17, 13), Vector2(-6, 19), Vector2(5, 19), Vector2(17, 9), Vector2(17, -2),
			Vector2(-18, -6), Vector2(16, 19), Vector2(-17, 5), Vector2(7, -7.5)]:
		var h := rng.randf_range(1.6, 3.0)
		_cyl(0.28, h, Vector3(p.x, h * 0.5, p.y), cactus, true)
		_sphere(0.28, Vector3(p.x, h, p.y), cactus)
		for side in [-1, 1]:
			if rng.randf() < 0.75:
				var ah := h * rng.randf_range(0.45, 0.7)
				_cyl(0.16, 0.5, Vector3(p.x + side * 0.42, ah - 0.05, p.y), cactus).rotation_degrees.z = 90
				_cyl(0.17, 0.8, Vector3(p.x + side * 0.6, ah + 0.35, p.y), cactus)
				_sphere(0.17, Vector3(p.x + side * 0.6, ah + 0.75, p.y), cactus)
	# a few rocks and crates
	_box(Vector3(1, 1, 1), Vector3(-6, 0.5, 13), wood).rotation_degrees.y = 20
	_box(Vector3(0.8, 0.8, 0.8), Vector3(-6.2, 1.4, 13.1), wood).rotation_degrees.y = 50
	_box(Vector3(1.2, 0.9, 1.0), Vector3(6.5, 0.45, -1.5), wood).rotation_degrees.y = -12


func _building(base: Vector3, size: Vector3, wall: Material, trim: Material, dark: Material, sign: String) -> void:
	_box(size, base + Vector3(0, size.y * 0.5, 0), wall)
	_box(Vector3(size.x + 0.4, 0.25, size.z + 0.4), base + Vector3(0, size.y + 0.12, 0), trim, false)
	# door and windows on the side facing the street (towards x = 0), or south for wide ones
	var face := Vector3(-signf(base.x), 0, 0) if absf(base.x) > 6.0 else Vector3(0, 0, 1)
	var half := size * 0.5
	var front := base + Vector3(face.x * (half.x + 0.03), 0, face.z * (half.z + 0.03))
	var along := Vector3(0, 0, 1) if face.x != 0.0 else Vector3(1, 0, 0)
	var span := size.z if face.x != 0.0 else size.x
	var thin := Vector3(0.06, 0, 0.06) * Vector3(absf(face.x), 0, absf(face.z)) + along * 1.0
	_box(Vector3(maxf(thin.x, 0.06), 2.0, maxf(thin.z, 0.06)), front + Vector3(0, 1.0, 0), dark, false)
	for s in [-1.0, 1.0]:
		var wp: Vector3 = front + along * s * span * 0.3 + Vector3(0, minf(size.y - 1.0, 2.1), 0)
		_box(Vector3(maxf(thin.x * 0.8, 0.06), 0.8, maxf(thin.z * 0.8, 0.06)), wp, dark, false)
	if sign != "":
		var l := _label3d(sign, front + face * 0.05 + Vector3(0, size.y - 0.55, 0), 64, Color(0.75, 0.78, 0.86))
		l.look_at(l.global_position + face, Vector3.UP)
		l.rotate_object_local(Vector3.UP, PI)


func _build_platforms() -> void:
	var dock := _toon(Color(0.6, 0.47, 0.36))
	var stone := _toon(Color(0.55, 0.48, 0.42))
	# raised loading dock behind the station house (top at 3 m)
	_box(Vector3(10, 3, 6.5), Vector3(-3, 1.5, -5.75), dock)
	_box(Vector3(10.2, 0.15, 6.7), Vector3(-3, 3.0, -5.75), _toon(C_WOOD), false)
	# far side of the rail cutting: the rail bed, top at 3 m
	_box(Vector3(44, 9, 9), Vector3(0, -1.5, -17.5), stone)
	var iron := _toon(C_IRON)
	for dz in [-0.72, 0.72]:
		_box(Vector3(44, 0.12, 0.12), Vector3(0, 3.1, -17.5 + dz), iron, false)
	for i in 30:
		_box(Vector3(0.3, 0.08, 2.2), Vector3(-21 + i * 1.45, 3.02, -17.5), _toon(C_WOOD), false)
	# warning posts at the edges of the cutting
	var red := _toon(C_RED)
	for x in [-1.2, -4.8]:
		_cyl(0.06, 1.0, Vector3(x, 3.5, -13.3), red)
	_label3d("THE PERSISTENCE", Vector3(-3, 6.4, -17.5), 72, Color(1, 0.8, 0.45))


func _build_lamp_robot() -> void:
	var root := Node3D.new()
	root.position = LAMP_POS
	add_child(root)
	lamp = _new_machine("lamp", func() -> Vector3: return LAMP_POS, Vector3(0, 3.3, 0))
	var body := _machine_mat(lamp, Color(0.2, 0.5, 0.55))
	var brass := _machine_mat(lamp, C_BRASS)
	var iron := _machine_mat(lamp, C_IRON)
	var glass := _machine_mat(lamp, Color(1.0, 0.85, 0.5))
	glass.set_shader_parameter("glow", C_AMBER)
	glass.set_shader_parameter("glow_energy", 4.0)
	_cyl(0.42, 0.25, Vector3(0, 0.12, 0), iron, false, root)
	_cyl(0.12, 0.6, Vector3(0, 0.55, 0), iron, false, root)
	var torso := _box(Vector3(0.8, 0.9, 0.55), Vector3(0, 1.25, 0), body, false, root)
	torso.name = "Torso"
	var col := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.45
	sh.height = 2.6
	cs.shape = sh
	cs.position.y = 1.3
	col.add_child(cs)
	root.add_child(col)
	_cyl(0.12, 0.25, Vector3(0, 1.0, 0.3), brass, false, root).rotation_degrees.x = 90  # key hole
	for s in [-1, 1]:
		var arm := _cyl(0.08, 0.75, Vector3(s * 0.5, 1.15, 0.05), iron, false, root)
		arm.rotation_degrees.z = s * 15
	lamp_head = Node3D.new()
	lamp_head.position = Vector3(0, 1.75, 0)
	root.add_child(lamp_head)
	_cyl(0.07, 0.3, Vector3(0, 0.15, 0), iron, false, lamp_head)
	_sphere(0.32, Vector3(0, 0.55, 0), glass, lamp_head)
	_cyl(0.38, 0.12, Vector3(0, 0.88, 0), brass, false, lamp_head, 0.1)
	for s in [-1, 1]:
		_sphere(0.05, Vector3(s * 0.12, 0.6, 0.29), iron, lamp_head)
	lamp_light = OmniLight3D.new()
	lamp_light.light_color = C_AMBER
	lamp_light.light_energy = 0.0
	lamp_light.omni_range = 9.0
	lamp_light.shadow_enabled = true
	lamp_light.position = Vector3(0, 0.55, 0.2)
	lamp_head.add_child(lamp_light)
	lamp_speech = _label3d(HINT, Vector3(0, 2.75, 0), 40, Color(1, 0.92, 0.75), root)
	lamp_speech.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lamp_speech.no_depth_test = true
	lamp_speech.width = 700
	lamp_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lamp_speech.pixel_size = 0.006
	lamp_speech.visible = false


func _build_lift() -> void:
	lift = _new_machine("lift", func() -> Vector3: return Vector3(LIFT_XZ.x, lift_y, LIFT_XZ.y), Vector3(0, 2.6, 0))
	var iron := _machine_mat(lift, C_IRON)
	var deck := _machine_mat(lift, Color(0.62, 0.4, 0.22))
	var brass := _machine_mat(lift, C_BRASS)
	var red := _machine_mat(lift, C_RED)
	# guide posts and a gear at the top
	for p in [Vector2(-1.25, -1.25), Vector2(1.25, -1.25), Vector2(1.25, 1.25)]:
		_cyl(0.09, 4.6, Vector3(LIFT_XZ.x + p.x, 2.3, LIFT_XZ.y + p.y), iron, true)
	_box(Vector3(0.18, 0.18, 2.7), Vector3(LIFT_XZ.x + 1.25, 4.6, LIFT_XZ.y), iron, false)
	var gear := _cyl(0.55, 0.15, Vector3(LIFT_XZ.x + 1.25, 4.6, LIFT_XZ.y), brass)
	gear.rotation_degrees.z = 90
	gear.name = "LiftGear"
	lift["gear"] = gear

	lift_body = AnimatableBody3D.new()
	lift_body.sync_to_physics = true
	lift_body.position = Vector3(LIFT_XZ.x, 0, LIFT_XZ.y)
	add_child(lift_body)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.2, 0.3, 2.2)
	cs.shape = sh
	cs.position.y = -0.15
	lift_body.add_child(cs)
	_box(Vector3(2.2, 0.3, 2.2), Vector3(0, -0.15, 0), deck, false, lift_body)
	for s in [-1, 1]:
		_box(Vector3(2.2, 0.06, 0.08), Vector3(0, 0.03, s * 1.05), iron, false, lift_body)
	# the crank post Juno winds, with a railing on the open sides
	_cyl(0.1, 1.0, Vector3(0.8, 0.5, -0.8), iron, false, lift_body)
	_cyl(0.15, 0.2, Vector3(0.8, 1.0, -0.8), brass, false, lift_body)
	_box(Vector3(0.06, 0.06, 1.8), Vector3(1.05, 0.95, 0.1), red, false, lift_body)
	_cyl(0.04, 0.95, Vector3(1.05, 0.47, 1.0), red, false, lift_body)
	_label3d("LIFT", Vector3(1.12, 0.7, 0.2), 32, Color(0.9, 0.85, 0.75), lift_body).rotation_degrees.y = 90


func _build_crane() -> void:
	crane = _new_machine("crane", func() -> Vector3: return CRANE_PIVOT, Vector3(0, 5.2, 0))
	var iron := _machine_mat(crane, C_IRON)
	var yellow := _machine_mat(crane, Color(0.95, 0.72, 0.2))
	var plankc := _machine_mat(crane, Color(0.6, 0.38, 0.2))
	var red := _machine_mat(crane, C_RED)
	_cyl(0.6, 0.4, CRANE_PIVOT + Vector3(0, 0.2, 0), iron, true)
	crane_arm = Node3D.new()
	crane_arm.position = CRANE_PIVOT
	add_child(crane_arm)
	_cyl(0.18, 4.4, Vector3(0, 2.4, 0), yellow, false, crane_arm)
	_box(Vector3(0.7, 0.7, 0.7), Vector3(0, 0.75, 0), yellow, false, crane_arm)
	_cyl(0.2, 0.3, Vector3(0, 0.75, 0.42), _machine_mat(crane, C_BRASS), false, crane_arm).rotation_degrees.x = 90
	# boom from the mast top out over the plank's centre, plus a counterweight
	var off := Vector3(PLANK_OFFSET.x, 0, PLANK_OFFSET.z)
	var boom := _box(Vector3(0.25, 0.25, off.length() + 0.6), off * 0.5 + Vector3(0, 4.5, 0), yellow, false, crane_arm)
	boom.look_at_from_position(boom.position, off + Vector3(0, 4.5, 0), Vector3.UP)
	_box(Vector3(0.8, 0.6, 0.8), -off.normalized() * 1.0 + Vector3(0, 4.4, 0), iron, false, crane_arm)
	var tip := off + Vector3(0, 4.5, 0)
	for s in [-1.0, 1.0]:
		var end := off + Vector3(0, 0.3, s * 2.8)
		var c := _cyl(0.025, (end - tip).length(), Vector3.ZERO, iron, false, crane_arm)
		c.look_at_from_position(CRANE_PIVOT + (tip + end) * 0.5, CRANE_PIVOT + end, Vector3.RIGHT)
		c.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	plank_body = AnimatableBody3D.new()
	plank_body.sync_to_physics = true
	plank_body.top_level = true
	add_child(plank_body)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = PLANK_SIZE
	cs.shape = sh
	plank_body.add_child(cs)
	_box(PLANK_SIZE, Vector3.ZERO, plankc, false, plank_body)
	for s in [-1, 1]:
		_box(Vector3(0.06, 0.5, PLANK_SIZE.z), Vector3(s * 0.78, 0.4, 0), red, false, plank_body)
	_place_plank()


func _place_plank() -> void:
	crane_arm.rotation.y = crane_angle
	var b := Basis(Vector3.UP, crane_angle)
	plank_body.global_transform = Transform3D(b, CRANE_PIVOT + b * PLANK_OFFSET)


func _build_train() -> void:
	cab = Node3D.new()
	cab.position = CAB_POS
	add_child(cab)
	var brass := _toon(C_BRASS, 0.0)
	var dark_brass := _toon(Color(0.55, 0.36, 0.16), 0.0)
	var iron := _toon(Color(0.2, 0.2, 0.24), 0.0)
	var win := _toon(Color(0.2, 0.3, 0.35), 0.0)
	win.set_shader_parameter("glow", Color(1.0, 0.7, 0.35))
	win.set_shader_parameter("glow_energy", 0.8)
	for m in [brass, dark_brass, iron, win]:
		m.set_shader_parameter("rim_color", Color(1.0, 0.7, 0.35))
		m.set_shader_parameter("rim_strength", 0.25)
	# body: a box with a rounded roof (half buried cylinder) and rounded nose
	var body := _box(Vector3(5.2, 2.0, 2.6), Vector3(0, 1.5, 0), brass, true, cab)
	body.name = "CabBody"
	var roof := _cyl(1.3, 5.2, Vector3(0, 2.5, 0), brass, false, cab)
	roof.rotation_degrees.z = 90
	var nose := _cyl(1.3, 2.0, Vector3(-2.6, 1.5, 0), brass, false, cab)
	nose.rotation_degrees.z = 0
	nose.scale = Vector3(0.6, 1.0, 1.0)
	_sphere(1.3, Vector3(-2.6, 2.5, 0), brass, cab).scale = Vector3(0.6, 1.0, 1.0)
	_box(Vector3(5.4, 0.3, 2.8), Vector3(0, 0.45, 0), dark_brass, false, cab)
	for x in [-1.8, 0.0, 1.8]:
		for z in [-1.32, 1.32]:
			_cyl(0.42, 0.15, Vector3(x, 0.42, z), iron, false, cab).rotation_degrees.x = 90
	for x in [-0.6, 1.2]:
		_box(Vector3(1.1, 0.8, 0.06), Vector3(x, 2.2, 1.31), win, false, cab)
	_box(Vector3(0.9, 1.7, 0.06), Vector3(2.1, 1.5, 1.31), dark_brass, false, cab)  # door
	_cyl(0.18, 0.9, Vector3(-1.6, 4.0, 0), iron, false, cab)  # chimney
	# amber headlamp on the nose, facing west along the rails
	var lampm := _toon(Color(1.0, 0.85, 0.5), 0.0)
	lampm.set_shader_parameter("glow", C_AMBER)
	lampm.set_shader_parameter("glow_energy", 6.0)
	_sphere(0.3, Vector3(-3.4, 2.1, 0), lampm, cab)
	_cyl(0.36, 0.2, Vector3(-3.3, 2.1, 0), dark_brass, false, cab).rotation_degrees.z = 90
	var spot := SpotLight3D.new()
	spot.light_color = C_AMBER
	spot.light_energy = 8.0
	spot.spot_range = 25.0
	spot.spot_angle = 28.0
	spot.position = Vector3(-3.5, 2.1, 0)
	spot.rotation_degrees.y = 90
	spot.rotation_degrees.x = -6
	cab.add_child(spot)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.72, 0.4)
	glow.light_energy = 1.0
	glow.omni_range = 6.0
	glow.position = Vector3(0, 2.0, 3.0)
	cab.add_child(glow)


# ---------------------------------------------------------------- characters

func _load_character(path: String, height: float, parent: Node3D) -> AnimationPlayer:
	var model: Node3D = (load(path) as PackedScene).instantiate()
	model.rotation_degrees.y = MODEL_YAW
	model.scale = Vector3.ONE * height
	parent.add_child(model)
	# swap every surface to the toon shader, keeping the base-colour texture
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		for s in mesh.get_surface_count():
			var src := mesh.surface_get_material(s)
			var tm := _toon(Color.WHITE, 0.0)
			tm.set_shader_parameter("grain", 0.03)
			tm.set_shader_parameter("rim_strength", 0.1)
			tm.set_shader_parameter("rim_color", Color(0.45, 0.85, 0.95))
			if src is BaseMaterial3D and src.albedo_texture:
				tm.set_shader_parameter("albedo_tex", src.albedo_texture)
				tm.set_shader_parameter("use_tex", true)
				tm.set_shader_parameter("albedo", src.albedo_color)
			mi.set_surface_override_material(s, tm)
	var ap: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	for n in ap.get_animation_list():
		var a := ap.get_animation(n)
		_strip_root_motion(a)
		a.loop_mode = Animation.LOOP_LINEAR if n in ["idle", "walk", "look_around"] else Animation.LOOP_NONE
	return ap


# The clips carry root motion on the hip; remove the steady drift so the
# character walks on the spot and code moves it instead.
func _strip_root_motion(a: Animation) -> void:
	for t in a.get_track_count():
		if a.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if not str(a.track_get_path(t)).ends_with(":Hip"):
			continue
		var n := a.track_get_key_count(t)
		if n < 2:
			continue
		var first: Vector3 = a.track_get_key_value(t, 0)
		var last: Vector3 = a.track_get_key_value(t, n - 1)
		var t0 := a.track_get_key_time(t, 0)
		var t1 := a.track_get_key_time(t, n - 1)
		if t1 <= t0:
			continue
		var drift := last - first
		for k in n:
			var f := (a.track_get_key_time(t, k) - t0) / (t1 - t0)
			a.track_set_key_value(t, k, a.track_get_key_value(t, k) - drift * f)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.position = START_POS
	player.floor_snap_length = 0.4
	player.floor_max_angle = deg_to_rad(50)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.5
	cs.shape = cap
	cs.position.y = 0.75
	player.add_child(cs)
	add_child(player)
	juno_pivot = Node3D.new()
	juno_pivot.rotation.y = PI
	player.add_child(juno_pivot)
	juno_anim = _load_character(JUNO_PATH, JUNO_HEIGHT, juno_pivot)
	_juno_play("idle")


func _build_tick() -> void:
	tick = Node3D.new()
	tick.position = START_POS + Vector3(1.0, 0, 1.4)
	tick.rotation.y = PI
	add_child(tick)
	tick_anim = _load_character(TICK_PATH, TICK_HEIGHT, tick)
	_tick_play("idle")


func _juno_play(n: String, blend := 0.2) -> void:
	if juno_anim_name == n:
		return
	juno_anim_name = n
	juno_anim.play(n, blend)
	juno_anim.speed_scale = 1.45 if n == "walk" else 1.0


func _tick_play(n: String, blend := 0.2) -> void:
	if tick_anim_name == n:
		return
	tick_anim_name = n
	tick_anim.play(n, blend)
	tick_anim.speed_scale = 1.6 if n == "walk" else 1.0


func _build_camera() -> void:
	cam_pivot = Node3D.new()
	add_child(cam_pivot)
	spring = SpringArm3D.new()
	spring.spring_length = 4.6
	spring.margin = 0.3
	spring.add_excluded_object(player.get_rid())
	cam_pivot.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 62
	camera.far = 400
	spring.add_child(camera)
	cam_pivot.global_position = player.global_position + Vector3(0, 1.3, 0)
	# soft cool fill so the characters read at night
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.8, 0.85, 1.0)
	fill.light_energy = 0.7
	fill.omni_range = 4.5
	fill.position = Vector3(0, 0.4, -1.2)
	camera.add_child(fill)


# ---------------------------------------------------------------- frame update

func _physics_process(delta: float) -> void:
	# machines that move things
	var lift_target := LIFT_TOP if lift["state"] == "running" else 0.0
	lift_y = move_toward(lift_y, lift_target, 1.35 * delta)
	lift_body.position.y = lift_y
	(lift["gear"] as Node3D).rotation.x += (1.35 * delta * 3.0) if absf(lift_y - lift_target) > 0.001 else 0.0
	var crane_target := 0.0 if crane["state"] == "running" else PI * 0.5
	crane_angle = move_toward(crane_angle, crane_target, deg_to_rad(80) * delta)
	_place_plank()

	if ended:
		cab_speed = minf(cab_speed + 2.5 * delta, 14.0)
		cab.position.x -= cab_speed * delta
		return

	var dir := Vector3.ZERO
	if not busy:
		if autoplay:
			dir = _autopilot(delta)
		else:
			var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
			dir = Vector3(input.x, 0, input.y).rotated(Vector3.UP, cam_yaw)
	if dir.length() > 1.0:
		dir = dir.normalized()
	player.velocity.x = dir.x * SPEED
	player.velocity.z = dir.z * SPEED
	if player.is_on_floor():
		player.velocity.y = -0.5
	else:
		player.velocity.y -= GRAVITY * delta
	player.move_and_slide()

	var walking := dir.length() > 0.05
	if walking:
		juno_pivot.rotation.y = lerp_angle(juno_pivot.rotation.y, atan2(dir.x, dir.z), 12.0 * delta)
	if not busy:
		_juno_play("walk" if walking else "idle")

	if player.global_position.y < -2.0:
		_respawn()
	_check_goal()


func _respawn() -> void:
	falls += 1
	player.global_position = RESPAWN_POS
	player.velocity = Vector3.ZERO
	juno_pivot.rotation.y = PI
	tick.global_position = RESPAWN_POS + Vector3(1.0, 0, 1.2)
	hud_prompt.text = "Juno climbs back out of the cutting."
	if autoplay:
		push_error("AUTOPLAY FAIL: Juno fell into the gap")
		get_tree().quit(1)


func _check_goal() -> void:
	var p := player.global_position
	if p.y > 2.5 and p.z < CAB_POS.z + 2.25 and absf(p.x - CAB_POS.x) < 3.4:
		_win()


func _win() -> void:
	ended = true
	busy = true
	player.visible = false
	tick.visible = false
	hud_prompt.text = ""
	end_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("Juno reached the Persistence (falls: %d)" % falls)
	if autoplay:
		await get_tree().create_timer(1.0).timeout
		if shot_dir != "":
			await _shot("5_ending")
		print("AUTOPLAY OK")
		get_tree().quit(0)


func _process(delta: float) -> void:
	# camera
	if Input.is_action_pressed("cam_left"):
		cam_yaw += 2.2 * delta
	if Input.is_action_pressed("cam_right"):
		cam_yaw -= 2.2 * delta
	var target := player.global_position + Vector3(0, 1.3, 0)
	cam_pivot.global_position = cam_pivot.global_position.lerp(target, minf(1.0, 10.0 * delta))
	cam_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)

	_update_machines(delta)
	_update_tick(delta)
	_update_prompt()


func _update_machines(delta: float) -> void:
	for m in machines:
		match m["state"]:
			"winding":
				m["frozen"] = move_toward(m["frozen"], 0.0, delta / WIND_TIME)
			"running":
				m["frozen"] = 0.0
				m["t"] -= delta
				if m["t"] <= 1.5:
					# running down: teal flicker
					m["flash"] = 0.5 if fmod(m["t"], 0.3) < 0.15 else 0.0
					m["flash_color"] = C_TEAL_FLASH
				if m["t"] <= 0.0:
					m["state"] = "fading"
					m["flash"] = 0.0
			"fading":
				m["frozen"] = move_toward(m["frozen"], 1.0, delta / FADE_TIME)
				if m["frozen"] >= 1.0:
					m["state"] = "frozen"
		if m["state"] != "running":
			m["flash"] = maxf(0.0, m["flash"] - delta * 1.5)
		for mat in m["mats"]:
			mat.set_shader_parameter("frozen", m["frozen"])
			mat.set_shader_parameter("flash", m["flash"])
			mat.set_shader_parameter("flash_color", m.get("flash_color", C_AMBER))
		var ring: MeshInstance3D = m["ring"]
		ring.visible = m["state"] == "running"
		if ring.visible:
			ring.global_position = (m["pos"] as Callable).call() + m["ring_offset"]
			m["ring_mat"].set_shader_parameter("progress", clampf(m["t"] / RUN_TIME, 0.0, 1.0))
			m["ring_mat"].set_shader_parameter("color", C_AMBER if m["t"] > 1.5 else C_TEAL_FLASH)
	# lamp robot: light, a little head bob, and the hint while it runs
	var lamp_on := 1.0 - float(lamp["frozen"])
	lamp_light.light_energy = lamp_on * 3.0
	lamp_speech.visible = lamp["state"] == "running"
	if lamp["state"] == "running":
		lamp_head.rotation.z = sin(Time.get_ticks_msec() * 0.006) * 0.12
	else:
		lamp_head.rotation.z = lerpf(lamp_head.rotation.z, 0.0, 5.0 * delta)


func _update_tick(delta: float) -> void:
	if not tick.visible:
		return
	if tick_greeting > 0.0 and absf(player.global_position.y - tick.global_position.y) > 0.6:
		tick_greeting = 0.0
		tick_anim_name = ""
	if tick_greeting > 0.0:
		tick_greeting -= delta
		var to_j := player.global_position - tick.global_position
		tick.rotation.y = lerp_angle(tick.rotation.y, atan2(to_j.x, to_j.z), 8.0 * delta)
		if tick_greeting <= 0.0:
			tick_anim_name = ""
		else:
			return
	# trail behind Juno and a little to her right
	var fwd := Vector3(sin(juno_pivot.rotation.y), 0, cos(juno_pivot.rotation.y))
	var right := Vector3(-fwd.z, 0, fwd.x)
	var goal := player.global_position - fwd * 1.0 - right * 1.15
	# on the lift deck, stay right beside her so he rides it too
	var pp := player.global_position
	if absf(pp.x - LIFT_XZ.x) < 1.1 and absf(pp.z - LIFT_XZ.y) < 1.1 and pp.y > 0.3:
		goal = Vector3(LIFT_XZ.x - 0.6, pp.y, LIFT_XZ.y + 0.55)
	var flat := Vector3(goal.x - tick.global_position.x, 0, goal.z - tick.global_position.z)
	var dist := flat.length()
	# left behind (e.g. Juno took the lift): hop to her side
	if absf(player.global_position.y - tick.global_position.y) > 0.6 and player.is_on_floor():
		goal = player.global_position - right * 0.6
		tick.global_position = goal
		dist = 0.0
	elif dist > 7.0:
		tick.global_position = goal
		dist = 0.0
	var moving := dist > 0.35
	if moving:
		var spd := clampf(dist * 2.2, 1.5, SPEED * 1.15)
		tick.global_position += flat.normalized() * minf(spd * delta, dist)
		tick.rotation.y = lerp_angle(tick.rotation.y, atan2(flat.x, flat.z), 10.0 * delta)
	# stand on whatever is under him (ground, dock, lift deck, plank)
	var space := get_world_3d().direct_space_state
	var from := Vector3(tick.global_position.x, player.global_position.y + 1.2, tick.global_position.z)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -4.0, 0))
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	var gy: float = hit.position.y if hit else player.global_position.y
	tick.global_position.y = lerpf(tick.global_position.y, gy, minf(1.0, 15.0 * delta))
	_tick_play("walk" if moving else "idle")


func _nearest_machine() -> Dictionary:
	var best := {}
	var best_d := WIND_RANGE
	var p := player.global_position
	for m in machines:
		if m["state"] == "running" or m["state"] == "winding":
			continue
		var mp: Vector3 = (m["pos"] as Callable).call()
		if absf(mp.y - p.y) > 1.3:
			continue
		var d := Vector2(mp.x - p.x, mp.z - p.z).length()
		if d < best_d:
			best_d = d
			best = m
	return best


func _update_prompt() -> void:
	if ended:
		return
	if busy:
		hud_prompt.text = "Winding..."
		return
	var m := _nearest_machine()
	if m.is_empty():
		if not hud_prompt.text.begins_with("Juno climbs"):
			hud_prompt.text = ""
	else:
		hud_prompt.text = "E: Wind"


func _try_wind() -> bool:
	if busy or ended:
		return false
	var m := _nearest_machine()
	if m.is_empty():
		return false
	_wind(m)
	return true


func _wind(m: Dictionary) -> void:
	busy = true
	m["state"] = "winding"
	m["flash"] = 1.2
	m["flash_color"] = C_AMBER
	var mp: Vector3 = (m["pos"] as Callable).call()
	var to := mp - player.global_position
	juno_pivot.rotation.y = atan2(to.x, to.z)
	juno_anim_name = "lift_heavy"
	juno_anim.play("lift_heavy", 0.15)
	juno_anim.speed_scale = 1.0
	juno_anim.seek(1.0, true)
	tick_greeting = 2.8
	tick_anim_name = "greet_04"
	tick_anim.play("greet_04", 0.15)
	print("Juno winds the %s" % m["name"])
	await get_tree().create_timer(WIND_TIME).timeout
	m["state"] = "running"
	m["t"] = RUN_TIME
	m["frozen"] = 0.0
	busy = false


# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_top = Label.new()
	hud_top.text = "Wind frozen machines with E. They only run for a few seconds."
	hud_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hud_top.offset_top = 14
	hud_top.add_theme_font_size_override("font_size", 20)
	hud_top.add_theme_color_override("font_color", Color(0.92, 0.88, 0.8))
	hud_top.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08))
	hud_top.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud_top)
	var help := Label.new()
	help.text = "WASD move   mouse / Z C camera   E wind   R restart"
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	help.offset_left = 14
	help.offset_top = -34
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", Color(0.7, 0.72, 0.8, 0.8))
	layer.add_child(help)
	hud_prompt = Label.new()
	hud_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hud_prompt.offset_left = -300
	hud_prompt.offset_right = 300
	hud_prompt.offset_top = -120
	hud_prompt.add_theme_font_size_override("font_size", 30)
	hud_prompt.add_theme_color_override("font_color", Color(1.0, 0.78, 0.4))
	hud_prompt.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
	hud_prompt.add_theme_constant_override("outline_size", 8)
	layer.add_child(hud_prompt)

	end_panel = PanelContainer.new()
	end_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	end_panel.custom_minimum_size = Vector2(560, 180)
	end_panel.offset_left = -280
	end_panel.offset_right = 280
	end_panel.offset_top = -90
	end_panel.offset_bottom = 90
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.07, 0.12, 0.88)
	sb.border_color = C_AMBER
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(22)
	end_panel.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	end_panel.add_child(vb)
	var msg := Label.new()
	msg.text = "The Persistence is moving.\nJuno escapes Brass Junction."
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.add_theme_font_size_override("font_size", 26)
	msg.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
	vb.add_child(msg)
	var btn := Button.new()
	btn.text = "Restart"
	btn.custom_minimum_size = Vector2(160, 44)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(_restart)
	vb.add_child(btn)
	end_panel.visible = false
	layer.add_child(end_panel)


# ---------------------------------------------------------------- autoplay test

# [x, z, action]: walk to the point, then do the action
const ROUTE := [
	[2.5, 7.7, "wind_lamp"],
	[4.8, 1.5, ""],
	[3.2, -3.4, ""],
	[3.2, -6.0, "wind_lift"],
	[0.8, -6.2, ""],
	[-4.6, -6.6, "wind_crane"],
	[-3.0, -8.3, ""],
	[-3.0, -12.0, "bridge_shot"],
	[-3.0, -14.6, ""],
	[-3.0, -15.8, ""],
]


func _autopilot(delta: float) -> Vector3:
	if wait_for != "":
		if wait_for == "lift_up" and lift_y >= LIFT_TOP - 0.01 and player.global_position.y > LIFT_TOP - 0.2:
			wait_for = ""
		elif wait_for == "bridge" and crane_angle < 0.01:
			wait_for = ""
		route_timer += delta
		if route_timer > 12.0:
			_fail("waited too long for %s" % wait_for)
		return Vector3.ZERO
	if route_wait > 0.0:
		route_wait -= delta
		return Vector3.ZERO
	if route_i >= ROUTE.size():
		route_timer += delta
		if route_timer > 3.0:
			_fail("route finished but Juno is not at the train")
		return Vector3.ZERO
	var step: Array = ROUTE[route_i]
	var target := Vector3(step[0], player.global_position.y, step[1])
	var to := target - player.global_position
	route_timer += delta
	if route_timer > 15.0:
		_fail("stuck going to waypoint %d %s, Juno is at %s" % [route_i, str(step), str(player.global_position)])
		return Vector3.ZERO
	# camera trails behind the direction of travel
	if to.length() > 0.5:
		cam_yaw = lerp_angle(cam_yaw, atan2(-to.x, -to.z), 3.0 * delta)
	if to.length() > 0.3:
		return to.normalized()
	route_i += 1
	route_timer = 0.0
	var action: String = step[2]
	if action.begins_with("wind_"):
		var m: Dictionary = _nearest_machine()
		if m.is_empty() or m["name"] != action.substr(5):
			_fail("%s: machine not in reach at %s" % [action, str(player.global_position)])
			return Vector3.ZERO
		_wind(m)
		match action:
			"wind_lamp":
				route_wait = 2.2
				if shot_dir != "":
					_lamp_shot()
			"wind_lift":
				wait_for = "lift_up"
				if shot_dir != "":
					_lift_shot()
			"wind_crane":
				wait_for = "bridge"
	elif action == "bridge_shot" and shot_dir != "":
		_bridge_shot()
	return Vector3.ZERO


func _fail(why: String) -> void:
	push_error("AUTOPLAY FAIL: " + why)
	get_tree().quit(1)


# ---------------------------------------------------------------- screenshots

func _overview_shot() -> void:
	route_wait = 3.0
	var cam := Camera3D.new()
	cam.fov = 55
	cam.far = 400
	add_child(cam)
	cam.look_at_from_position(Vector3(19, 17, 21), Vector3(-1.5, 0.5, -3.0))
	cam.current = true
	await get_tree().create_timer(1.5).timeout
	await _shot("1_overview")
	camera.current = true
	cam.queue_free()


func _lamp_shot() -> void:
	cam_yaw = -0.75
	cam_pitch = -0.42
	await get_tree().create_timer(0.6).timeout
	await _shot("2_wind_lamp_robot")
	await get_tree().create_timer(1.0).timeout
	await _shot("2b_lamp_robot_running")
	cam_pitch = -0.33


func _lift_shot() -> void:
	await get_tree().create_timer(WIND_TIME + 1.3).timeout
	cam_yaw = PI * 0.25
	cam_pitch = -0.55
	spring.spring_length = 7.0
	await get_tree().create_timer(0.25).timeout
	await _shot("3_riding_lift")
	cam_pitch = -0.33
	spring.spring_length = 4.6


func _bridge_shot() -> void:
	cam_yaw = 0.35
	await get_tree().create_timer(0.2).timeout
	await _shot("4_crossing_bridge")


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_dir.path_join(name + ".png"))
	print("saved " + shot_dir.path_join(name + ".png"))
