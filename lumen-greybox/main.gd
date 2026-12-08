extends Node3D
## Lumen greybox: the whole loop of the concept with simple blocks.
## Walk, find the four brass survey markers, scan them (Space), watch the
## lantern grow brighter and the thorns curl away, then carry the finished
## map up to the Lighthouse.
##
## Everything is built from code so the layout is easy to read and change.
## Test mode: run with `-- --autoplay` to let Lumen walk the route by itself
## (add `--shots=/some/folder` to save screenshots along the way).

const MapView := preload("res://map_view.gd")

const MODEL_PATH := "res://models/lumen.glb"
const MODEL_YAW := -90.0
# The v2 model is 1.0 tall. Shown bigger than the old one so its design reads on screen.
const MODEL_SCALE := 1.4
# Animation names inside lumen.glb.
const ANIM_IDLE := "idle"
const ANIM_WALK := "walk"
const ANIM_LOOK := "look_around"
const ANIM_WAVE := "wave_goodbye_01"
const SPEED := 4.0
const GRAVITY := 18.0
const SCAN_RANGE := 3.0
const SCAN_TIME := 1.6

# Lantern brightness per number of places mapped (0..4).
const LIGHT_RANGE := [5.0, 7.5, 10.5, 14.0, 20.0]
const LIGHT_ENERGY := [0.9, 1.3, 1.7, 2.1, 2.6]

# Sky per number of places mapped: golden dusk -> blue twilight -> night.
const SKY_TOP := [Color(0.36, 0.46, 0.72), Color(0.26, 0.31, 0.6), Color(0.12, 0.16, 0.4), Color(0.04, 0.06, 0.17), Color(0.015, 0.025, 0.08)]
const SKY_HORIZON := [Color(1.0, 0.66, 0.42), Color(0.86, 0.52, 0.48), Color(0.42, 0.36, 0.56), Color(0.12, 0.14, 0.28), Color(0.06, 0.07, 0.16)]
const SUN_ENERGY := [1.1, 0.75, 0.4, 0.16, 0.08]
const SUN_COLOR := [Color(1.0, 0.72, 0.46), Color(1.0, 0.62, 0.5), Color(0.6, 0.62, 0.9), Color(0.5, 0.55, 0.85), Color(0.5, 0.55, 0.85)]
const AMBIENT := [0.75, 0.55, 0.38, 0.22, 0.16]

const C_GROUND := Color(0.32, 0.44, 0.36)
const C_SQUARE := Color(0.5, 0.5, 0.44)
const C_ARCHIVE := Color(0.46, 0.41, 0.35)
const C_CAVE := Color(0.17, 0.19, 0.23)
const C_HILL := Color(0.27, 0.36, 0.31)
const C_CLIFF := Color(0.33, 0.39, 0.43)
const C_CAVE_WALL := Color(0.14, 0.15, 0.19)
const C_BRASS := Color(0.86, 0.6, 0.24)
const C_THORN := Color(0.2, 0.08, 0.17)
const C_LANTERN := Color(1.0, 0.68, 0.32)

# Tripo world models. Each one is 1.0 tall and centred on its origin.
const M_POST := "res://models/world/survey_post.glb"
const M_LIGHTHOUSE := "res://models/world/lighthouse.glb"
const M_TREE := "res://models/world/tree.glb"
const M_ARCH := "res://models/world/ruined_arch.glb"
const POST_HEIGHT := 1.3
const LIGHTHOUSE_HEIGHT := 12.3   # puts the lantern room at about 10.5 m
# Decorative ruined arches: position, yaw (degrees), height, span (width).
# The model's opening faces its own X axis, so yaw 90 makes it span east-west.
const ARCHES := [
	[Vector3(0, 0, -5.3), 90.0, 7.0, 11.0],     # over the Alcove exit
	[Vector3(0, 0, -16.6), 90.0, 7.0, 11.0],    # Old Square entrance
	[Vector3(-4.5, 0, -39.3), 90.0, 6.0, 6.5],  # Old Square, against the back wall
	[Vector3(11.2, 0, -27.2), 0.0, 5.5, 5.0],  # Old Square, against the east wall
]

# Walkable floors: x0, x1, z0, z1, top height, colour, map region.
# Regions: 0 Alcove, 1 Old Square, 2 Archive, 3 Glowcap Caves, 4 Lighthouse.
const FLOORS := [
	[-6, 6, -6, 6, 0, C_GROUND, 0],
	[-3, 3, -16, -6, 0, C_GROUND, 0],
	[-12, 12, -40, -16, 0, C_SQUARE, 1],
	[-20, -12, -31, -25, 0, C_GROUND, 1],
	[-42, -26, -36, -20, 2, C_ARCHIVE, 2],
	[-37, -31, -46, -36, 2, C_ARCHIVE, 2],
	[-44, -24, -66, -46, 2, C_CAVE, 3],
	[-24, -18, -61, -55, 2, C_CAVE, 3],
	[-6, 10, -68, -48, 6, C_HILL, 4],
]
# Ramps: low end, high end, width, colour, map rect (x0, x1, z0, z1), region.
const RAMPS := [
	[Vector3(-20, 0, -28), Vector3(-26, 2, -28), 6.0, C_GROUND, [-26, -20, -31, -25], 1],
	[Vector3(-18, 2, -58), Vector3(-6, 6, -58), 6.0, C_HILL, [-18, -6, -61, -55], 3],
]
# Walls: from (x, z), to (x, z), base height, wall height, colour.
const WALLS := [
	# Alcove
	[Vector2(-6, 6), Vector2(6, 6), 0, 4, C_CLIFF],
	[Vector2(-6, 6), Vector2(-6, -6), 0, 4, C_CLIFF],
	[Vector2(6, 6), Vector2(6, -6), 0, 4, C_CLIFF],
	[Vector2(-6, -6), Vector2(-3, -6), 0, 4, C_CLIFF],
	[Vector2(3, -6), Vector2(6, -6), 0, 4, C_CLIFF],
	[Vector2(-3, -6), Vector2(-3, -16), 0, 4, C_CLIFF],
	[Vector2(3, -6), Vector2(3, -16), 0, 4, C_CLIFF],
	# Old Square
	[Vector2(-12, -16), Vector2(-3, -16), 0, 4, C_CLIFF],
	[Vector2(3, -16), Vector2(12, -16), 0, 4, C_CLIFF],
	[Vector2(12, -16), Vector2(12, -40), 0, 4, C_CLIFF],
	[Vector2(-12, -40), Vector2(12, -40), 0, 4, C_CLIFF],
	[Vector2(-12, -16), Vector2(-12, -25), 0, 4, C_CLIFF],
	[Vector2(-12, -31), Vector2(-12, -40), 0, 4, C_CLIFF],
	[Vector2(-12, -25), Vector2(-26, -25), 0, 6, C_CLIFF],
	[Vector2(-12, -31), Vector2(-26, -31), 0, 6, C_CLIFF],
	# Archive
	[Vector2(-26, -20), Vector2(-26, -25), 2, 4, C_CLIFF],
	[Vector2(-26, -31), Vector2(-26, -36), 2, 4, C_CLIFF],
	[Vector2(-42, -20), Vector2(-26, -20), 2, 4, C_CLIFF],
	[Vector2(-42, -20), Vector2(-42, -36), 2, 4, C_CLIFF],
	[Vector2(-42, -36), Vector2(-37, -36), 2, 4, C_CLIFF],
	[Vector2(-31, -36), Vector2(-26, -36), 2, 4, C_CLIFF],
	[Vector2(-37, -36), Vector2(-37, -46), 2, 4, C_CAVE_WALL],
	[Vector2(-31, -36), Vector2(-31, -46), 2, 4, C_CAVE_WALL],
	# Glowcap Caves
	[Vector2(-44, -46), Vector2(-37, -46), 2, 5, C_CAVE_WALL],
	[Vector2(-31, -46), Vector2(-24, -46), 2, 5, C_CAVE_WALL],
	[Vector2(-44, -46), Vector2(-44, -66), 2, 5, C_CAVE_WALL],
	[Vector2(-44, -66), Vector2(-24, -66), 2, 5, C_CAVE_WALL],
	[Vector2(-24, -46), Vector2(-24, -55), 2, 5, C_CAVE_WALL],
	[Vector2(-24, -61), Vector2(-24, -66), 2, 5, C_CAVE_WALL],
	[Vector2(-24, -55), Vector2(-6, -55), 2, 6, C_CLIFF],
	[Vector2(-24, -61), Vector2(-6, -61), 2, 6, C_CLIFF],
	# Lighthouse hill: a low fence so the night view stays open
	[Vector2(-6, -48), Vector2(-6, -55), 6, 1, C_CLIFF],
	[Vector2(-6, -61), Vector2(-6, -68), 6, 1, C_CLIFF],
	[Vector2(-6, -48), Vector2(10, -48), 6, 1, C_CLIFF],
	[Vector2(10, -48), Vector2(10, -68), 6, 1, C_CLIFF],
	[Vector2(-6, -68), Vector2(10, -68), 6, 1, C_CLIFF],
]
const MARKERS := [
	{"pos": Vector3(-1.8, 0, -10.5), "name": "The Alcove", "region": 0},
	{"pos": Vector3(7, 0, -38.3), "name": "The Old Square", "region": 1},
	{"pos": Vector3(-39, 2, -23.5), "name": "The Archive", "region": 2},
	{"pos": Vector3(-41, 2, -63), "name": "The Glowcap Caves", "region": 3},
]
# Thorn gates: centre, size, light level needed.
const GATES := [
	{"pos": Vector3(-15, 0, -28), "size": Vector3(1.6, 3.2, 6), "need": 2},
	{"pos": Vector3(-34, 2, -40), "size": Vector3(6, 3.2, 1.6), "need": 3},
	{"pos": Vector3(-21, 2, -58), "size": Vector3(1.6, 3.2, 6), "need": 4},
]
const BEACON_PAD := Vector3(2, 6, -59)
const TOWER_POS := Vector3(2, 6, -64)
const ANSWER_POS := Vector3(60, 14, -150)
const START_POS := Vector3(0, 0.2, 2.5)

# Route for the autoplay test: [x, z, action].
const ROUTE := [
	[-0.5, -9, "scan"],
	[0, -18, ""], [-5, -26, ""], [-5, -33, ""], [0, -37.5, ""], [5.4, -38.2, "scan"],
	[-8, -28, ""], [-14, -28, ""], [-19, -28, ""], [-27, -28, ""], [-37.6, -24.2, "scan"],
	[-34, -32, ""], [-34, -38, ""], [-34, -44, ""], [-34, -52, ""], [-39.6, -61.8, "scan"],
	[-30, -58, ""], [-21, -58, ""], [-12, -58, ""], [-3, -58, ""], [2, -59, "end"],
]

var player: CharacterBody3D
var model_pivot: Node3D
var anim_player: AnimationPlayer
var lantern: OmniLight3D
var firefly: MeshInstance3D
var cam_pivot: Node3D
var spring: SpringArm3D
var fill_light: OmniLight3D
var camera: Camera3D
var cam_yaw := 0.0
var cam_pitch := -0.32

var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D

var markers: Array = []      # {node, light, mat, scanned, data}
var gates: Array = []        # {body, visual, open, data}
var glowcaps: Array = []     # {mat, pos}
var level := 0
var scanned_regions: Array = [false, false, false, false, false]
var lighthouse_known := false
var ended := false
var busy := false            # scanning or ending: no walking
var walking := false
var last_safe := START_POS
var time := 0.0
var flicker := 1.0

var hud_goal: Label
var hud_prompt: Label
var hud_message: Label
var hud_help: Label
var map_view: Control
var audio: AudioStreamPlayer
var beacon_light: OmniLight3D
var beam: MeshInstance3D
var answer_light: OmniLight3D
var answer_orb: MeshInstance3D
var answer_beam: MeshInstance3D

# Autoplay test state
var autoplay := false
var shot_dir := ""
var gallery_dir := ""
var route_i := 0
var route_timer := 0.0
var route_wait := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--autoplay":
			autoplay = true
		elif arg.begins_with("--gallery="):
			gallery_dir = arg.substr(10)
		elif arg.begins_with("--shots="):
			shot_dir = arg.substr(8)
			autoplay = true
	if autoplay:
		Engine.time_scale = 2.5
	_setup_input()
	_build_environment()
	_build_world()
	_build_player()
	_build_camera()
	_build_ui()
	_apply_sky(0, 0.01)
	audio = AudioStreamPlayer.new()
	audio.volume_db = -6.0
	add_child(audio)
	_show_message("Lumen wakes up.\n\"Survey the valley. Bring the map to the Lighthouse.\"", 5.0)
	_update_goal()
	if shot_dir != "":
		_front_shot()
	if gallery_dir != "":
		_gallery()


# ---------------------------------------------------------------- input

func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"cam_left": [KEY_Q], "cam_right": [KEY_E],
		"scan": [KEY_SPACE], "map": [KEY_M, KEY_TAB], "restart": [KEY_R],
		"release_mouse": [KEY_ESCAPE],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= event.relative.x * 0.005
		cam_pitch = clamp(cam_pitch - event.relative.y * 0.004, -1.1, 0.15)
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("map"):
		map_view.visible = not map_view.visible
		map_view.queue_redraw()
	elif event.is_action_pressed("restart"):
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()
	elif event.is_action_pressed("scan") and not busy:
		_try_scan()


# ---------------------------------------------------------------- world

func _mat(color: Color, emission := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m


# Subtle procedural texture for floors, ramps and walls, in the same colour.
# kind: "grass", "cobble" or "stone". World triplanar, so neighbouring blocks line up.
var _tex_cache := {}

func _noise_tex(kind: String) -> NoiseTexture2D:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var n := FastNoiseLite.new()
	var grad := Gradient.new()
	match kind:
		"cobble":
			n.noise_type = FastNoiseLite.TYPE_CELLULAR
			n.frequency = 0.06
			n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
			grad.set_color(0, Color(0.68, 0.68, 0.68))
			grad.set_color(1, Color(1, 1, 1))
			grad.set_offset(1, 0.35)
		"stone":
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX
			n.frequency = 0.02
			n.fractal_octaves = 5
			grad.set_color(0, Color(0.7, 0.7, 0.72))
			grad.set_color(1, Color(1, 1, 1))
		_:
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX
			n.frequency = 0.03
			n.fractal_octaves = 4
			grad.set_color(0, Color(0.76, 0.82, 0.72))
			grad.set_color(1, Color(1, 1, 0.95))
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.noise = n
	t.color_ramp = grad
	_tex_cache[kind] = t
	return t


func _tex_mat(color: Color, kind: String, scale := 0.25) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color.lightened(0.12)
	m.albedo_texture = _noise_tex(kind)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 0.95
	return m


func _surface_mat(color: Color) -> StandardMaterial3D:
	if color == C_SQUARE or color == C_ARCHIVE:
		return _tex_mat(color, "cobble", 0.35)
	if color == C_CLIFF or color == C_CAVE_WALL or color == C_CAVE:
		return _tex_mat(color, "stone", 0.18)
	return _tex_mat(color, "grass", 0.2)


# Load a Tripo model, scaled to a height (and optionally a different width along its Z),
# with its base sitting on y = 0 of the returned node.
func _model(path: String, pos: Vector3, height: float, yaw_deg := 0.0, span := -1.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	var m: Node3D = load(path).instantiate()
	var sz := span / 0.98 if span > 0.0 else height
	m.scale = Vector3(height, height, sz)
	m.position.y = height * 0.5
	root.add_child(m)
	return root


func _box(size: Vector3, pos: Vector3, mat: Material, solid := true, parent: Node = self) -> Node3D:
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mesh.mesh = bm
	if not solid:
		mesh.position = pos
		parent.add_child(mesh)
		return mesh
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	body.add_child(mesh)
	parent.add_child(body)
	return body


func _cylinder(radius: float, height: float, pos: Vector3, mat: Material, solid := true) -> Node3D:
	var mesh := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.material = mat
	mesh.mesh = cm
	if not solid:
		mesh.position = pos
		add_child(mesh)
		return mesh
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius
	cs.height = height
	shape.shape = cs
	body.add_child(shape)
	body.add_child(mesh)
	add_child(body)
	return body


func _sphere(radius: float, pos: Vector3, mat: Material, squash := 1.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0 * squash
	sm.material = mat
	mesh.mesh = sm
	mesh.position = pos
	add_child(mesh)
	return mesh


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.ground_bottom_color = Color(0.08, 0.12, 0.1)
	sky_mat.ground_horizon_color = Color(0.2, 0.25, 0.25)
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.fog_enabled = true
	env.fog_density = 0.006
	env.fog_sky_affect = 0.3
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-22, -60, 0)
	sun.shadow_enabled = true
	add_child(sun)


func _apply_sky(stage: int, seconds := 3.0) -> void:
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	t.tween_property(sky_mat, "sky_top_color", SKY_TOP[stage], seconds)
	t.tween_property(sky_mat, "sky_horizon_color", SKY_HORIZON[stage], seconds)
	t.tween_property(sky_mat, "ground_horizon_color", SKY_HORIZON[stage].darkened(0.4), seconds)
	t.tween_property(env, "fog_light_color", SKY_HORIZON[stage].darkened(0.2), seconds)
	t.tween_property(env, "ambient_light_energy", AMBIENT[stage], seconds)
	t.tween_property(sun, "light_energy", SUN_ENERGY[stage], seconds)
	t.tween_property(sun, "light_color", SUN_COLOR[stage], seconds)
	t.tween_property(sun, "rotation_degrees:x", -22.0 + stage * 8.0, seconds)


func _build_world() -> void:
	# A wide valley floor below everything, so the view never ends in a void.
	_box(Vector3(400, 1, 400), Vector3(0, -1.5, -60), _tex_mat(Color(0.16, 0.24, 0.2), "grass", 0.08), false)
	for f in FLOORS:
		var w: float = f[1] - f[0]
		var d: float = f[3] - f[2]
		var top: float = f[4]
		_box(Vector3(w + 0.05, 1, d + 0.05), Vector3((f[0] + f[1]) / 2.0, top - 0.5, (f[2] + f[3]) / 2.0), _surface_mat(f[5]))
	for r in RAMPS:
		_build_ramp(r[0], r[1], r[2], _surface_mat(r[3]))
	for w in WALLS:
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var h: float = w[3]
		var size := Vector3(abs(b.x - a.x) + 1.0, h, abs(b.y - a.y) + 1.0)
		_box(size, Vector3((a.x + b.x) / 2.0, w[2] + h / 2.0, (a.y + b.y) / 2.0), _surface_mat(w[4]))
	_build_props()
	_build_markers()
	_build_gates()
	_build_glowcaps()
	_build_lighthouse()
	_build_distance()


func _build_ramp(a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	var d := b - a
	var length := d.length()
	var dir := d / length
	var side := Vector3.UP.cross(dir).normalized()
	var up := dir.cross(side).normalized()
	if up.y < 0:
		up = -up
	var basis := Basis(dir, up, dir.cross(up))
	var thick := 0.5
	var extra := 0.4  # tuck the low end under the floor before it
	var body := StaticBody3D.new()
	body.transform = Transform3D(basis, (a + b) / 2.0 - up * (thick / 2.0) - dir * (extra / 2.0))
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(length + extra, thick, width)
	shape.shape = bs
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	bm.material = mat
	mesh.mesh = bm
	body.add_child(mesh)
	add_child(body)


var _tree_rng := RandomNumberGenerator.new()

func _tree(x: float, z: float, base := 0.0, s := 1.0) -> void:
	# Invisible trunk collider, then the Tripo tree with a little random size and turn.
	var body := StaticBody3D.new()
	body.position = Vector3(x, base + 1.2 * s, z)
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.3 * s
	cs.height = 2.4 * s
	shape.shape = cs
	body.add_child(shape)
	add_child(body)
	var h := 4.8 * s * _tree_rng.randf_range(0.88, 1.12)
	_model(M_TREE, Vector3(x, base, z), h, _tree_rng.randf_range(-180.0, 180.0))


func _build_props() -> void:
	_tree_rng.seed = 11
	for a in ARCHES:
		_model(M_ARCH, a[0], a[2], a[1], a[3])
	# The charging alcove Lumen wakes up in.
	_box(Vector3(3, 3, 1), Vector3(0, 1.5, 5.3), _mat(Color(0.55, 0.5, 0.42)))
	_box(Vector3(2.2, 2.2, 0.2), Vector3(0, 1.4, 4.75), _mat(C_BRASS, C_BRASS, 0.3), false)
	_tree(-4, 2)
	_tree(4.2, -3, 0, 0.8)
	# Old Square: cracked fountain, a statue hiding the marker, trees.
	_cylinder(2.5, 0.7, Vector3(0, 0.35, -28), _mat(Color(0.6, 0.6, 0.55)))
	_cylinder(0.5, 2.0, Vector3(0, 1.0, -28), _mat(Color(0.62, 0.62, 0.58)))
	_box(Vector3(2, 0.8, 1.5), Vector3(7, 0.4, -35), _mat(Color(0.55, 0.55, 0.5)))
	_box(Vector3(1.2, 3.0, 1.0), Vector3(7, 2.3, -35), _mat(Color(0.66, 0.66, 0.6)))
	_sphere(0.6, Vector3(7, 4.2, -35), _mat(Color(0.66, 0.66, 0.6)))
	for p in [Vector2(10, -18), Vector2(-10, -18), Vector2(10, -24), Vector2(-10, -38), Vector2(10, -30.5)]:
		_tree(p.x, p.y)
	# Archive: rows of shelves and a table with the torn page showing the Lighthouse.
	for p in [Vector2(-39, -20.9), Vector2(-35, -20.9), Vector2(-31, -20.9), Vector2(-28, -20.9)]:
		_box(Vector3(3, 3, 0.8), Vector3(p.x, 3.5, p.y), _mat(Color(0.38, 0.28, 0.2)))
	for p in [Vector2(-40, -30), Vector2(-29, -30)]:
		_box(Vector3(3, 2.6, 0.8), Vector3(p.x, 3.3, p.y), _mat(Color(0.38, 0.28, 0.2)))
	_box(Vector3(1.6, 0.9, 1.0), Vector3(-40, 2.45, -33.5), _mat(Color(0.4, 0.3, 0.22)))
	_box(Vector3(0.6, 0.02, 0.8), Vector3(-40, 2.91, -33.5), _mat(Color(0.95, 0.9, 0.75), Color(1, 0.9, 0.7), 0.4), false)
	# Caves: a few rock pillars.
	for p in [Vector2(-28, -50), Vector2(-42, -50), Vector2(-27, -64), Vector2(-37.5, -56)]:
		_box(Vector3(2, 5, 2), Vector3(p.x, 4.5, p.y), _mat(C_CAVE_WALL))
	# Lighthouse hill trees.
	for p in [Vector2(-3, -50), Vector2(-4, -53.2), Vector2(8, -66), Vector2(-4, -66)]:
		_tree(p.x, p.y, 6.0, 0.9)


func _build_markers() -> void:
	for data in MARKERS:
		var pos: Vector3 = data["pos"]
		var root := Node3D.new()
		root.position = pos
		add_child(root)
		var post := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.25
		cyl.height = 1.2
		cs.shape = cyl
		cs.position.y = 0.6
		post.add_child(cs)
		root.add_child(post)
		# The Tripo post, dial turned toward where Lumen walks up to scan it.
		var face := _marker_approach(markers.size()) - pos
		var post_model: Node3D = load(M_POST).instantiate()
		post_model.scale = Vector3.ONE * POST_HEIGHT
		post_model.position.y = POST_HEIGHT * 0.5
		post_model.rotation.y = atan2(-face.z, face.x)
		root.add_child(post_model)
		# Glowing brass ring on the ground and a small glowing knob on the cap:
		# bright and pulsing until scanned, dim afterwards.
		var mat := _mat(C_BRASS, C_LANTERN, 1.6)
		var disc := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.42
		tm.outer_radius = 0.5
		tm.material = mat
		disc.mesh = tm
		disc.scale = Vector3(1, 0.4, 1)
		disc.position.y = 0.03
		root.add_child(disc)
		var knob := MeshInstance3D.new()
		var km := SphereMesh.new()
		km.radius = 0.06
		km.height = 0.12
		km.material = mat
		knob.mesh = km
		knob.position.y = POST_HEIGHT + 0.03
		root.add_child(knob)
		var light := OmniLight3D.new()
		light.light_color = C_LANTERN
		light.omni_range = 3.0
		light.light_energy = 0.8
		light.position.y = 1.3
		root.add_child(light)
		markers.append({"node": root, "disc": disc, "light": light, "mat": mat, "scanned": false, "data": data})


# Where the autoplay route stands to scan marker i (falls back to straight ahead).
func _marker_approach(i: int) -> Vector3:
	var n := 0
	for step in ROUTE:
		if step[2] == "scan":
			if n == i:
				return Vector3(step[0], 0, step[1])
			n += 1
	return MARKERS[i]["pos"] + Vector3(0, 0, 2)


func _build_gates() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for data in GATES:
		var pos: Vector3 = data["pos"]
		var size: Vector3 = data["size"]
		var body := StaticBody3D.new()
		body.position = pos + Vector3(0, size.y / 2.0, 0)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		add_child(body)
		var visual := Node3D.new()
		visual.position = pos
		add_child(visual)
		var mat := _mat(C_THORN, Color(0.35, 0.05, 0.25), 0.25)
		for i in 26:
			var thorn := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.35, rng.randf_range(1.0, 2.4), 0.35)
			pm.material = mat
			thorn.mesh = pm
			thorn.position = Vector3(rng.randf_range(-size.x / 2, size.x / 2), rng.randf_range(0.4, size.y - 0.4), rng.randf_range(-size.z / 2, size.z / 2))
			thorn.rotation = Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(0, TAU), rng.randf_range(-1.2, 1.2))
			visual.add_child(thorn)
		for i in 6:
			var vine := MeshInstance3D.new()
			var vm := BoxMesh.new()
			vm.size = Vector3(0.25, 0.25, max(size.x, size.z))
			vm.material = mat
			vine.mesh = vm
			vine.position = Vector3(0, rng.randf_range(0.3, size.y - 0.3), 0)
			vine.rotation.y = (0.0 if size.z > size.x else PI / 2) + rng.randf_range(-0.3, 0.3)
			vine.rotation.x = rng.randf_range(-0.4, 0.4)
			visual.add_child(vine)
		gates.append({"body": body, "visual": visual, "open": false, "data": data})


func _build_glowcaps() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var spots := [
		Vector2(-43, -48), Vector2(-42.5, -53), Vector2(-43, -58), Vector2(-42.8, -61), Vector2(-43, -65),
		Vector2(-39, -65.2), Vector2(-35, -65), Vector2(-31, -65.3), Vector2(-26, -65), Vector2(-25, -62),
		Vector2(-25, -52), Vector2(-25, -48), Vector2(-29, -47), Vector2(-40, -47), Vector2(-38, -54),
		Vector2(-36.5, -57.5), Vector2(-29, -51), Vector2(-27, -63), Vector2(-42, -63.5), Vector2(-39.8, -64.6),
		Vector2(-30, -61.8), Vector2(-33, -47.2),
	]
	for p in spots:
		var s := rng.randf_range(0.6, 1.3)
		var base := Vector3(p.x, 2.0, p.y)
		_cylinder(0.08 * s, 0.6 * s, base + Vector3(0, 0.3 * s, 0), _mat(Color(0.8, 0.85, 0.8)), false)
		var mat := _mat(Color(0.3, 0.7, 0.75), Color(0.3, 0.95, 0.9), 0.05)
		_sphere(0.32 * s, base + Vector3(0, 0.62 * s, 0), mat, 0.5)
		glowcaps.append({"mat": mat, "pos": base})


func _build_lighthouse() -> void:
	# Collision for the tower body; the Tripo lighthouse is the visual.
	var body := StaticBody3D.new()
	body.position = TOWER_POS + Vector3(0, 4.5, 0)
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 1.9
	cs.height = 9.0
	shape.shape = cs
	body.add_child(shape)
	add_child(body)
	_model(M_LIGHTHOUSE, TOWER_POS, LIGHTHOUSE_HEIGHT, 0.0)
	# The cradle where Lumen places the map.
	_cylinder(1.2, 0.2, BEACON_PAD + Vector3(0, 0.1, 0), _mat(C_BRASS, C_LANTERN, 0.6), false)
	beacon_light = OmniLight3D.new()
	beacon_light.position = TOWER_POS + Vector3(0, 10.5, 0)
	beacon_light.light_color = C_LANTERN
	beacon_light.omni_range = 50.0
	beacon_light.light_energy = 0.0
	add_child(beacon_light)
	beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.4
	cm.bottom_radius = 0.6
	cm.height = 60.0
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1.0, 0.75, 0.4, 0.35)
	bm.emission_enabled = true
	bm.emission = C_LANTERN
	bm.emission_energy_multiplier = 2.0
	cm.material = bm
	beam.mesh = cm
	beam.position = TOWER_POS + Vector3(0, 40.5, 0)
	beam.scale = Vector3(1, 0.001, 1)
	beam.visible = false
	add_child(beam)


func _build_distance() -> void:
	# Far hills, and the far light that answers the beacon at the end.
	var hill_mat := _mat(Color(0.12, 0.17, 0.17))
	for h in [[Vector3(40, -8, -120), 26.0], [Vector3(-30, -10, -140), 32.0], [Vector3(60, -12, -150), 24.0], [Vector3(100, -10, -110), 30.0], [Vector3(-80, -10, -90), 30.0]]:
		_sphere(h[1], h[0], hill_mat, 0.7)
	answer_orb = _sphere(3.0, ANSWER_POS, _mat(Color(1, 0.8, 0.5), Color(1.0, 0.8, 0.5), 12.0))
	answer_orb.visible = false
	answer_beam = MeshInstance3D.new()
	var abm := CylinderMesh.new()
	abm.top_radius = 0.9
	abm.bottom_radius = 0.4
	abm.height = 30.0
	var abmat := StandardMaterial3D.new()
	abmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	abmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	abmat.albedo_color = Color(1.0, 0.85, 0.6, 0.3)
	abm.material = abmat
	answer_beam.mesh = abm
	answer_beam.position = ANSWER_POS + Vector3(0, 15, 0)
	answer_beam.visible = false
	add_child(answer_beam)
	answer_light = OmniLight3D.new()
	answer_light.position = ANSWER_POS
	answer_light.light_color = Color(1.0, 0.82, 0.55)
	answer_light.omni_range = 30.0
	answer_light.light_energy = 0.0
	add_child(answer_light)


# ---------------------------------------------------------------- player and camera

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.position = START_POS
	player.floor_snap_length = 0.4
	player.floor_max_angle = deg_to_rad(50)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.3
	cs.shape = cap
	cs.position.y = 0.65
	player.add_child(cs)
	add_child(player)

	model_pivot = Node3D.new()
	player.add_child(model_pivot)
	if ResourceLoader.exists(MODEL_PATH):
		var model: Node3D = (load(MODEL_PATH) as PackedScene).instantiate()
		model.rotation_degrees.y = MODEL_YAW
		model.scale = Vector3.ONE * MODEL_SCALE
		model_pivot.add_child(model)
		anim_player = _find_animation_player(model)
		if anim_player:
			for n in anim_player.get_animation_list():
				if n != ANIM_WAVE:
					anim_player.get_animation(n).loop_mode = Animation.LOOP_LINEAR
			if anim_player.has_animation(ANIM_IDLE):
				anim_player.play(ANIM_IDLE)
	else:
		var body := MeshInstance3D.new()
		body.mesh = CapsuleMesh.new()
		body.scale = Vector3(0.5, 0.45, 0.5)
		body.position.y = 0.45
		model_pivot.add_child(body)
	model_pivot.rotation.y = PI  # face up the valley

	lantern = OmniLight3D.new()
	lantern.light_color = C_LANTERN
	lantern.position = Vector3(0, 1.6, 0)
	lantern.shadow_enabled = true
	lantern.omni_range = LIGHT_RANGE[0]
	lantern.light_energy = LIGHT_ENERGY[0]
	player.add_child(lantern)

	firefly = MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.06
	fm.height = 0.12
	fm.material = _mat(Color(1, 0.85, 0.5), Color(1.0, 0.8, 0.4), 8.0)
	firefly.mesh = fm
	firefly.top_level = true
	player.add_child(firefly)
	firefly.global_position = player.global_position + Vector3(0, 1.6, 0)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null


func _build_camera() -> void:
	cam_pivot = Node3D.new()
	add_child(cam_pivot)
	spring = SpringArm3D.new()
	spring.spring_length = 3.6
	spring.margin = 0.3
	spring.add_excluded_object(player.get_rid())
	cam_pivot.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 65
	camera.far = 600
	spring.add_child(camera)
	cam_pivot.global_position = player.global_position + Vector3(0, 1.1, 0)
	# Soft neutral fill so Lumen's cream shell, red stripe and map symbols read
	# even against the warm dusk light. It sits between Lumen and the camera.
	fill_light = OmniLight3D.new()
	fill_light.light_color = Color(0.95, 0.96, 1.0)
	fill_light.light_energy = 0.55
	fill_light.omni_range = 3.2
	fill_light.omni_attenuation = 1.5
	fill_light.shadow_enabled = false
	fill_light.light_specular = 0.2
	add_child(fill_light)


func _physics_process(delta: float) -> void:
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

	var now_walking := dir.length() > 0.05
	if now_walking:
		model_pivot.rotation.y = lerp_angle(model_pivot.rotation.y, atan2(dir.x, dir.z), 12.0 * delta)
	if anim_player and now_walking != walking and anim_player.has_animation(ANIM_WALK):
		anim_player.play(ANIM_WALK if now_walking else ANIM_IDLE, 0.2)
		anim_player.speed_scale = 1.6 if now_walking else 1.0
	walking = now_walking

	if player.is_on_floor():
		last_safe = player.global_position
	if player.global_position.y < -4.0:
		player.global_position = last_safe + Vector3(0, 0.5, 0)
		player.velocity = Vector3.ZERO


func _process(delta: float) -> void:
	time += delta
	var cam_turn := Input.get_axis("cam_right", "cam_left")
	cam_yaw += cam_turn * 2.2 * delta
	cam_pivot.global_position = cam_pivot.global_position.lerp(player.global_position + Vector3(0, 1.1, 0), 1.0 - exp(-8.0 * delta))
	cam_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)
	var to_cam := camera.global_position - player.global_position
	to_cam.y = 0
	fill_light.global_position = player.global_position + Vector3(0, 1.0, 0) + to_cam.normalized() * 1.6 + Vector3(0, 0.6, 0)

	_update_lantern(delta)
	_update_gates()
	_update_glowcaps()
	_update_prompt()
	for m in markers:
		if not m["scanned"]:
			m["mat"].emission_energy_multiplier = 1.2 + 0.8 * sin(time * 3.0)
	if map_view.visible:
		map_view.queue_redraw()


# ---------------------------------------------------------------- lantern, gates, glowcaps

func _nearest_unscanned() -> Dictionary:
	var best := {}
	var best_d := INF
	for m in markers:
		if m["scanned"]:
			continue
		var d := player.global_position.distance_to(m["node"].global_position)
		if d < best_d:
			best_d = d
			best = m
	return best


func _update_lantern(delta: float) -> void:
	var base_energy: float = LIGHT_ENERGY[level]
	# Sleepy flicker before the first scan.
	if level == 0:
		flicker = lerp(flicker, randf_range(0.6, 1.1), 10.0 * delta)
	else:
		flicker = lerp(flicker, 1.0, 2.0 * delta)
	# The lantern pulses when a survey marker is close: it is the hint system.
	var pulse := 0.0
	var target := _nearest_unscanned()
	if not target.is_empty() and not busy:
		var d := player.global_position.distance_to(target["node"].global_position)
		if d < 12.0:
			var close := 1.0 - d / 12.0
			pulse = (0.5 + 0.5 * sin(time * (3.0 + close * 9.0))) * close * 1.2
	if not busy:
		lantern.light_energy = base_energy * flicker + pulse
		lantern.omni_range = lerp(lantern.omni_range, float(LIGHT_RANGE[level]), 3.0 * delta)

	# The firefly hovers by the lantern and, once bright, darts toward secrets.
	var home := player.global_position + Vector3(0.35 * sin(time * 2.1), 1.7 + 0.1 * sin(time * 3.3), 0.35 * cos(time * 2.1))
	if level >= 2 and not target.is_empty() and not busy:
		var to: Vector3 = target["node"].global_position - player.global_position
		to.y = 0
		if to.length() > 2.0:
			var dart := 0.5 + 0.5 * sin(time * 1.3)
			home += to.normalized() * (1.2 + 0.8 * level) * dart
	firefly.global_position = firefly.global_position.lerp(home, 1.0 - exp(-4.0 * delta))


func _update_gates() -> void:
	for g in gates:
		if g["open"]:
			continue
		var data: Dictionary = g["data"]
		var d := player.global_position.distance_to(data["pos"])
		if level >= data["need"] and d < float(LIGHT_RANGE[level]) * 0.8:
			_open_gate(g)


func _open_gate(g: Dictionary) -> void:
	g["open"] = true
	g["body"].process_mode = Node.PROCESS_MODE_DISABLED
	g["body"].get_child(0).disabled = true
	var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_property(g["visual"], "scale", Vector3(0.05, 0.05, 0.05), 1.4)
	t.tween_callback(g["visual"].hide)
	_show_message("The thorns curl away from Lumen's light!", 2.5)
	_play_notes([392.0, 523.25], 0.1)


func _update_glowcaps() -> void:
	var r: float = lantern.omni_range
	for c in glowcaps:
		var d := player.global_position.distance_to(c["pos"])
		var target: float = 2.5 * clamp(1.0 - d / r, 0.0, 1.0) + 0.05
		c["mat"].emission_energy_multiplier = lerp(c["mat"].emission_energy_multiplier, target, 0.08)


# ---------------------------------------------------------------- scanning

func _try_scan() -> void:
	if ended:
		return
	var m := _nearest_unscanned()
	if not m.is_empty() and player.global_position.distance_to(m["node"].global_position) < SCAN_RANGE:
		_scan(m)
		return
	if level == 4 and player.global_position.distance_to(BEACON_PAD) < 2.5:
		_start_ending()


func _scan(m: Dictionary) -> void:
	busy = true
	m["scanned"] = true
	var data: Dictionary = m["data"]
	var pos: Vector3 = m["node"].global_position
	# Face the marker and tilt the head: the scan.
	var to := pos - player.global_position
	model_pivot.rotation.y = atan2(to.x, to.z)
	if anim_player:
		anim_player.speed_scale = 1.0
		anim_player.play(ANIM_LOOK if anim_player.has_animation(ANIM_LOOK) else ANIM_IDLE, 0.15)
	walking = false
	hud_prompt.text = "Scanning..."
	# Expanding brass rings around the marker.
	for i in 3:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.45
		tm.outer_radius = 0.55
		var rm := _mat(C_BRASS, C_LANTERN, 3.0)
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.material = rm
		ring.mesh = tm
		ring.position = pos + Vector3(0, 0.1, 0)
		add_child(ring)
		var rt := create_tween()
		rt.tween_interval(i * 0.4)
		rt.tween_property(ring, "scale", Vector3(7, 1, 7), 1.2).set_ease(Tween.EASE_OUT)
		rt.parallel().tween_property(rm, "albedo_color:a", 0.0, 1.2)
		rt.tween_callback(ring.queue_free)
	var lt := create_tween()
	lt.tween_property(lantern, "light_energy", 5.0, SCAN_TIME * 0.6)
	lt.tween_property(lantern, "light_energy", float(LIGHT_ENERGY[min(level + 1, 4)]), SCAN_TIME * 0.4)
	_play_notes(_scan_notes(level), 0.14)
	await get_tree().create_timer(SCAN_TIME).timeout

	level += 1
	scanned_regions[data["region"]] = true
	if data["region"] == 2:
		lighthouse_known = true
	m["mat"].emission_energy_multiplier = 0.35
	m["light"].light_energy = 0.25
	_spawn_fireflies(pos + Vector3(0, 1.0, 0), 10, 3.0)
	# The happy spin.
	var st := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	st.tween_property(model_pivot, "rotation:y", model_pivot.rotation.y + TAU, 0.7)
	_apply_sky(level)
	var extra := ""
	if data["region"] == 2:
		extra = "\nA torn page on the table shows the Lighthouse."
	if level == 4:
		extra = "\nThe map is finished! Carry it up to the Lighthouse."
	_show_message("Mapped: %s!  (%d of 4)\nThe lantern grows brighter.%s" % [data["name"], level, extra], 4.0)
	_update_goal()
	await get_tree().create_timer(0.7).timeout
	if anim_player and not walking and anim_player.has_animation(ANIM_IDLE):
		anim_player.play(ANIM_IDLE, 0.3)
	busy = false
	hud_prompt.text = ""
	if shot_dir != "":
		await _screenshot("scan_%d" % level)


func _scan_notes(i: int) -> Array:
	var sets := [[523.25, 659.25, 783.99], [587.33, 739.99, 880.0], [659.25, 783.99, 987.77], [698.46, 880.0, 1046.5, 1318.5]]
	return sets[clamp(i, 0, 3)]


func _spawn_fireflies(pos: Vector3, amount: int, lifetime: float, spread := 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.material = _mat(Color(1, 0.85, 0.5), Color(1.0, 0.8, 0.4), 6.0)
	p.mesh = sm
	p.amount = amount
	p.lifetime = lifetime
	p.position = pos
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0, 0.25, 0)
	add_child(p)
	return p


# ---------------------------------------------------------------- ending

func _start_ending() -> void:
	if ended:
		return
	ended = true
	busy = true
	scanned_regions[4] = true
	hud_prompt.text = ""
	hud_goal.text = ""
	if anim_player:
		anim_player.speed_scale = 1.0
		if anim_player.has_animation(ANIM_WAVE):
			# Lumen waves to the answering light, then settles back to idle.
			anim_player.play(ANIM_WAVE, 0.2)
			anim_player.queue(ANIM_IDLE)
		elif anim_player.has_animation(ANIM_IDLE):
			anim_player.play(ANIM_IDLE, 0.2)
	var to := TOWER_POS - player.global_position
	model_pivot.rotation.y = atan2(to.x, to.z)
	_show_message("Lumen places the map in the beacon...", 3.0)
	_play_notes([261.63, 329.63, 392.0, 523.25, 659.25, 783.99, 1046.5], 0.22)
	await get_tree().create_timer(1.2).timeout
	beam.visible = true
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	t.tween_property(beacon_light, "light_energy", 9.0, 2.0)
	t.tween_property(beam, "scale", Vector3.ONE, 1.6)
	t.tween_property(lantern, "light_energy", 3.5, 2.0)
	# A film camera takes over: first a wide shot of the beam.
	var film := Camera3D.new()
	film.fov = 65
	film.far = 600
	add_child(film)
	film.global_transform = camera.global_transform
	film.current = true
	var shot_a := Transform3D(Basis(), Vector3(16, 8.5, -46)).looking_at(Vector3(1, 15, -64), Vector3.UP)
	var ft := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	ft.tween_property(film, "global_transform", shot_a, 3.0)
	await get_tree().create_timer(1.5).timeout
	for m in markers:
		_spawn_fireflies(m["node"].global_position + Vector3(0, 1.0, 0), 40, 9.0, 2.5)
	_spawn_fireflies(BEACON_PAD + Vector3(0, 1.0, 0), 60, 8.0, 6.0)
	_show_message("Fireflies rise from every place Lumen mapped.", 3.5)
	if shot_dir != "":
		_screenshot("ending_beam")
	await get_tree().create_timer(3.0).timeout
	# Then over Lumen's shoulder, toward the far hills.
	var shot_b := Transform3D(Basis(), Vector3(6, 9.5, -50)).looking_at(ANSWER_POS + Vector3(-60, -8, 0), Vector3.UP)
	var ct := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	ct.tween_property(film, "global_transform", shot_b, 3.5)
	await get_tree().create_timer(3.5).timeout
	# A light answers: a few uncertain flickers, then steady.
	answer_orb.visible = true
	answer_beam.visible = true
	var at := create_tween()
	for e in [2.0, 0.0, 3.0, 0.5, 6.0]:
		at.tween_property(answer_light, "light_energy", e, 0.25)
	_play_notes([783.99, 1046.5], 0.3)
	_show_message("Far across the hills, a second light flickers on.\nSomeone saw it.", 5.0)
	if shot_dir != "":
		await get_tree().create_timer(1.5).timeout
		_screenshot("ending_answer")
	await get_tree().create_timer(5.5).timeout
	map_view.visible = true
	map_view.queue_redraw()
	_show_message("", 0.1)
	hud_goal.text = "The end of the greybox. Thank you for playing Lumen!\nPress R to play again."
	if shot_dir != "":
		await _screenshot("ending_map")
		map_view.visible = false
		await get_tree().process_frame
		await _screenshot("ending_view")
	if autoplay:
		print("AUTOPLAY OK: reached the ending in %.1f game seconds" % time)
		get_tree().quit(0)


# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_goal = Label.new()
	hud_goal.position = Vector2(20, 16)
	hud_goal.add_theme_font_size_override("font_size", 20)
	hud_goal.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	hud_goal.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud_goal)

	hud_message = Label.new()
	hud_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	hud_message.offset_top = 90
	hud_message.offset_left = -500
	hud_message.offset_right = 500
	hud_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_message.add_theme_font_size_override("font_size", 28)
	hud_message.add_theme_color_override("font_color", Color(1.0, 0.9, 0.7))
	hud_message.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	hud_message.add_theme_constant_override("outline_size", 8)
	layer.add_child(hud_message)

	hud_prompt = Label.new()
	hud_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hud_prompt.offset_top = -120
	hud_prompt.offset_bottom = -80
	hud_prompt.offset_left = -500
	hud_prompt.offset_right = 500
	hud_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_prompt.add_theme_font_size_override("font_size", 24)
	hud_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	hud_prompt.add_theme_constant_override("outline_size", 8)
	layer.add_child(hud_prompt)

	hud_help = Label.new()
	hud_help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hud_help.offset_top = -40
	hud_help.offset_left = 20
	hud_help.text = "WASD / arrows: walk    Mouse (click first) or Q / E: turn camera    Space: scan    M / Tab: map    R: restart"
	hud_help.add_theme_font_size_override("font_size", 15)
	hud_help.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	hud_help.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	hud_help.add_theme_constant_override("outline_size", 5)
	layer.add_child(hud_help)

	map_view = MapView.new()
	map_view.main = self
	map_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_view.visible = false
	layer.add_child(map_view)


var _message_id := 0

func _show_message(text: String, seconds: float) -> void:
	_message_id += 1
	var my_id := _message_id
	hud_message.text = text
	hud_message.modulate.a = 1.0
	await get_tree().create_timer(seconds).timeout
	if my_id == _message_id:
		var t := create_tween()
		t.tween_property(hud_message, "modulate:a", 0.0, 0.8)


func _update_goal() -> void:
	if level == 0:
		hud_goal.text = "Find the glowing brass survey marker.   Places mapped: 0 / 4"
	elif level < 4:
		hud_goal.text = "Follow the warm light. Your lantern pulses near a marker.   Places mapped: %d / 4" % level
	else:
		hud_goal.text = "Carry the finished map up to the Lighthouse.   Places mapped: 4 / 4"


func _update_prompt() -> void:
	if busy:
		return
	var text := ""
	var m := _nearest_unscanned()
	if not m.is_empty() and player.global_position.distance_to(m["node"].global_position) < SCAN_RANGE:
		text = "Press Space to scan the survey marker"
	elif level == 4 and player.global_position.distance_to(BEACON_PAD) < 2.5:
		text = "Press Space to place the map in the beacon"
	else:
		for g in gates:
			if not g["open"] and player.global_position.distance_to(g["data"]["pos"]) < 4.0:
				text = "Thick thorns. They shrink from bright light: map more places first."
	hud_prompt.text = text


# ---------------------------------------------------------------- sound

func _play_notes(freqs: Array, spacing: float) -> void:
	var rate := 22050
	var note_len := 1.4
	var total := int(rate * (spacing * freqs.size() + note_len))
	var samples := PackedFloat32Array()
	samples.resize(total)
	for n in freqs.size():
		var start := int(rate * spacing * n)
		var f: float = freqs[n]
		for i in int(rate * note_len):
			var idx := start + i
			if idx >= total:
				break
			var t := float(i) / rate
			var env_amp: float = exp(-t * 3.5) * min(1.0, t * 200.0)
			# Music-box tone: a sine plus a soft octave.
			samples[idx] += (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t)) * env_amp * 0.25
	var data := PackedByteArray()
	data.resize(total * 2)
	for i in total:
		data.encode_s16(i * 2, int(clamp(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	audio.stream = wav
	audio.play()


# ---------------------------------------------------------------- autoplay test

func _autopilot(delta: float) -> Vector3:
	if route_i >= ROUTE.size():
		return Vector3.ZERO
	if route_wait > 0.0:
		route_wait -= delta
		return Vector3.ZERO
	var step: Array = ROUTE[route_i]
	var target := Vector3(step[0], player.global_position.y, step[1])
	var to := target - player.global_position
	route_timer += delta
	if route_timer > 20.0:
		push_error("AUTOPLAY FAIL: stuck going to waypoint %d %s, Lumen is at %s" % [route_i, str(step), str(player.global_position)])
		get_tree().quit(1)
		return Vector3.ZERO
	if to.length() < 0.35:
		route_i += 1
		route_timer = 0.0
		match step[2]:
			"scan":
				_try_scan()
				if not busy:
					push_error("AUTOPLAY FAIL: no marker in range at waypoint %s" % str(step))
					get_tree().quit(1)
				route_wait = 0.5
			"end":
				_try_scan()
				if not ended:
					push_error("AUTOPLAY FAIL: beacon did not start at %s (level %d)" % [str(step), level])
					get_tree().quit(1)
		return Vector3.ZERO
	return to.normalized()


# Turn the camera round for one portrait of Lumen at the start, then carry on.
func _front_shot() -> void:
	route_wait = 5.0
	cam_yaw = PI
	cam_pitch = -0.08
	spring.spring_length = 2.1
	for l in [hud_goal, hud_prompt, hud_message, hud_help]:
		l.visible = false
	await get_tree().create_timer(2.0).timeout
	await _screenshot("lumen_front")
	for l in [hud_goal, hud_prompt, hud_message, hud_help]:
		l.visible = true
	spring.spring_length = 3.6
	cam_yaw = 0.0
	cam_pitch = -0.32
	await get_tree().create_timer(1.5).timeout
	await _screenshot("lumen_behind")


# Posed screenshots of the world for reviews: run windowed with -- --gallery=/some/folder
func _gallery() -> void:
	busy = true
	for l in [hud_goal, hud_prompt, hud_message, hud_help]:
		l.visible = false
	var cam := Camera3D.new()
	cam.fov = 60
	cam.far = 600
	add_child(cam)
	cam.current = true
	# [name, camera, look at, Lumen position, Lumen faces]
	var shots := [
		["world_alcove", Vector3(3.4, 2.0, 5.0), Vector3(-0.6, 2.2, -8), Vector3(0, 0.2, 1.5), Vector3(0, 0, -6)],
		["world_survey_post", Vector3(0.2, 1.25, -8.3), Vector3(-1.8, 0.85, -10.5), Vector3(0.1, 0.2, -10.6), Vector3(-1.8, 0, -10.5)],
		["world_old_square", Vector3(1.5, 2.6, -18.5), Vector3(-1, 1.6, -34), Vector3(-1.5, 0.2, -23), Vector3(0, 0, -28)],
	]
	for sh in shots:
		player.global_position = sh[3]
		var to: Vector3 = sh[4] - sh[3]
		model_pivot.rotation.y = atan2(to.x, to.z)
		cam.look_at_from_position(sh[1], sh[2])
		await get_tree().create_timer(1.0).timeout
		await _shot_to(gallery_dir, sh[0])
	# The Lighthouse at the ending: night sky, beacon lit, the answering light on.
	level = 4
	_apply_sky(4, 0.01)
	for m in markers:
		m["mat"].emission_energy_multiplier = 0.35
		m["light"].light_energy = 0.25
	player.global_position = BEACON_PAD + Vector3(0, 0.2, 0)
	var tt := TOWER_POS - BEACON_PAD
	model_pivot.rotation.y = atan2(tt.x, tt.z)
	beam.visible = true
	beam.scale = Vector3.ONE
	beacon_light.light_energy = 9.0
	answer_orb.visible = true
	answer_beam.visible = true
	answer_light.light_energy = 6.0
	_spawn_fireflies(BEACON_PAD + Vector3(0, 1.0, 0), 60, 8.0, 6.0)
	cam.look_at_from_position(Vector3(15, 9.0, -46), Vector3(1, 12, -63))
	await get_tree().create_timer(3.0).timeout
	await _shot_to(gallery_dir, "world_lighthouse_ending")
	print("GALLERY OK")
	get_tree().quit(0)


func _shot_to(dir: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))


func _screenshot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_dir.path_join(name + ".png"))
