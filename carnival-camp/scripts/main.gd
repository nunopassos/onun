extends Node3D
## The Last Carnival: Gather the troupe before dawn.
## The troupe has wandered off into the dark field around the camp. Find each of
## them with your lantern and lead them back to the fire before the sun comes up.
## Everything is built here from the lists below.

const A := "res://assets/"
const DAWN_SECONDS := 480.0  # 8 minutes from 3:00 to 6:00

# The cleaned Tripo models face down their local +X, so every model gets BASE_YAW.
const BASE_YAW := -90.0
const FACE_FIX := {}

# Wagons and rides in a ring: [name, angle (deg), distance (m)]. The gap at 205 is the entrance.
const WAGONS := [
	["moon_theatre", 0.0, 31.0],
	["carousel", 55.0, 30.0],
	["fortune_wagon", 108.0, 28.0],
	["calliope_engine", 158.0, 28.0],
	["caravan", 252.0, 28.0],
	["ferris_caravan", 305.0, 31.0],
]
# Openings in the ring (deg), used by the automatic test to walk home.
const GAPS := [27.5, 81.5, 133.0, 205.0, 278.5, 332.5]

# The troupe: [model, home x, z, facing (deg), clips at home, prop, grip, prop yaw, name]
const TROUPE := [
	["ringmaster", 0.0, 17.5, 180.0, ["swagger", "laugh_01", "wave_goodbye_01", "idle"], "megaphone", 0.15, 90.0, "The Ringmaster"],
	["strongman", 12.0, 9.0, 235.0, ["lift_heavy", "idle", "victory_celebration", "swagger"], "barbell", 0.5, 0.0, "The Strongman"],
	["moon_dancer", 9.0, -9.0, 315.0, ["victory_celebration", "swagger", "idle"], "tambourine", 0.5, 90.0, "The Moon Dancer"],
	["bell_dancer", 5.0, -12.5, 330.0, ["turn", "swagger", "victory_celebration"], "", 0.0, 0.0, "The Bell Dancer"],
	["skirt_dancer", 12.5, -4.5, 290.0, ["turn", "wave_goodbye_02", "victory_celebration"], "", 0.0, 0.0, "The Skirt Dancer"],
	["acrobat", -6.0, 9.0, 140.0, ["victory_celebration", "jump", "swagger"], "", 0.0, 0.0, "The Acrobat"],
	["harlequin", -10.0, 4.0, 110.0, ["laugh_01", "swagger", "look_around"], "", 0.0, 0.0, "The Harlequin"],
	["puppet_doctor", -15.5, -6.0, 70.0, ["look_around", "laugh_01", "idle"], "", 0.0, 0.0, "The Puppet Doctor"],
	["marionette", -14.0, -8.0, 50.0, ["wave_goodbye_01", "laugh_01", "idle"], "", 0.0, 0.0, "The Marionette"],
	["seamstress", -9.5, -14.0, 30.0, ["idle", "look_around", "laugh_01"], "", 0.0, 0.0, "The Seamstress"],
	["mechanic", 4.0, 14.0, 200.0, ["look_around", "lift_heavy", "idle"], "", 0.0, 0.0, "The Mechanic"],
]

const PROPS := [["dress_form", -11.5, -15.0, 40.0]]

var shots_dir := ""
var autotest := ""
var player: CharacterBody3D
var troupe: Array = []
var playing := false
var finished := false
var clock := 0.0
var home_count := 0
var found_count := 0
var t := 0.0
var rng := RandomNumberGenerator.new()

var env: Environment
var sky_mat: ShaderMaterial
var moon: DirectionalLight3D
var fire_light: OmniLight3D
var balloon: Node3D
var airship: Node3D
var wagon_nodes: Array = []
var wagon_lights: Array = []  # per wagon: [lights]
var wagon_lit: Array = []  # 0..1 per wagon
var bulb_mats: Array = []
var lost_spots: Array = []
var hud: CanvasLayer
var hud_count: Label
var hud_clock: Label
var hud_bar: ProgressBar
var hud_toast: Label
var toast_time := 0.0
var hud_center: Label
var chime: AudioStreamPlayer
var chime_home: AudioStreamPlayer


func _ready() -> void:
	rng.seed = 1977
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.trim_prefix("--shots=")
		elif a.begins_with("--autotest"):
			autotest = a
		elif a == "--fps":
			add_child(load("res://scripts/fps_probe.gd").new())
	_build_environment()
	_build_ground()
	_build_wagons()
	_pick_lost_spots()
	_build_trees_and_rocks()
	_build_grass()
	_build_clutter()
	_build_string_lights()
	_build_fire()
	_build_sky_rides()
	_build_player()
	_build_troupe()
	_build_hud()
	_build_sounds()
	_set_dawn(0.0)
	if shots_dir != "":
		_take_shots()
	elif autotest != "":
		_run_autotest()
	else:
		_show_intro()


# ---------------------------------------------------------------- game

func _show_intro() -> void:
	hud_center.text = "THE LAST CARNIVAL\n\nThe troupe has wandered off into the dark.\nFind each of them with your lantern and lead them back to the fire before dawn.\nFollow the faint blue lights.\n\nWASD to walk   Shift to run   Mouse to look\n\nClick to begin"
	hud_center.visible = true


func _start() -> void:
	playing = true
	hud_center.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_toast("Bring all %d home before 6:00" % troupe.size())


func _unhandled_input(event: InputEvent) -> void:
	if not playing and not finished and autotest == "" and shots_dir == "":
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed and event.keycode != KEY_ESCAPE):
			_start()
	elif finished and event is InputEventKey and event.pressed and event.keycode == KEY_R:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().reload_current_scene()


func followers_count() -> int:
	var n := 0
	for p in troupe:
		if p.state == p.FOLLOW:
			n += 1
	return n - 1  # the one asking is already following


func troupe_found(p) -> void:
	found_count += 1
	chime.play()
	_toast("%s joins you" % p.title)


func troupe_arrived(p) -> void:
	home_count += 1
	chime_home.play()
	if p.wagon >= 0:
		wagon_lit[p.wagon] = min(1.0, wagon_lit[p.wagon] + 0.5)
	# the followers behind close up the line
	var k := 0
	for q in troupe:
		if q.state == q.FOLLOW:
			q.order = k
			k += 1
	if home_count == troupe.size():
		_finish(true)
	else:
		_toast("%s is home   (%d of %d)" % [p.title, home_count, troupe.size()])


func _finish(won: bool) -> void:
	if finished:
		return
	finished = true
	playing = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if won:
		var left := DAWN_SECONDS - clock
		hud_center.text = "THE WHOLE TROUPE IS HOME\n\nThe show goes on, with %s to spare before dawn.\n\nPress R to play again" % _fmt_spare(left)
	else:
		hud_center.text = "DAWN\n\nThe sun came up with %d of %d home.\n\nPress R to try again" % [home_count, troupe.size()]
	hud_center.visible = true
	print("GAME OVER won=%s home=%d" % [won, home_count])


func _fmt_spare(s: float) -> String:
	var m := int(s) / 60
	return "%d min %02d s" % [m, int(s) % 60]


func _process(delta: float) -> void:
	t += delta
	if playing:
		clock += delta
		if clock >= DAWN_SECONDS:
			clock = DAWN_SECONDS
			_finish(false)
	_set_dawn(clock / DAWN_SECONDS)
	_update_hud(delta)
	if fire_light:
		fire_light.light_energy = 4.5 + sin(t * 13.0) * 0.5 + sin(t * 7.3) * 0.6 + sin(t * 23.0) * 0.3
	if balloon:
		balloon.position.y = 16.0 + sin(t * 0.4) * 0.6
		balloon.rotation.y = sin(t * 0.15) * 0.3 + _yaw("")
	if airship:
		var a := t * 0.02
		airship.position = Vector3(sin(a) * 60.0, 34.0 + sin(t * 0.3) * 0.8, cos(a) * 60.0)
		airship.rotation.y = a + PI * 0.5 + _yaw("")
	# the camp lights come up as the troupe returns
	var frac := float(home_count) / troupe.size()
	for i in wagon_lit.size():
		var lit: float = wagon_lit[i]
		for l in wagon_lights[i]:
			var ol := l as OmniLight3D
			ol.light_energy = lerp(ol.light_energy, lerp(0.35, float(ol.get_meta("full")), lit), clamp(delta * 2.0, 0.0, 1.0))
	for m in bulb_mats:
		var mat := m as StandardMaterial3D
		mat.emission_energy_multiplier = lerp(mat.emission_energy_multiplier, lerp(0.25, 4.0, frac), clamp(delta * 2.0, 0.0, 1.0))


func _set_dawn(d: float) -> void:
	var d2 := d * d
	sky_mat.set_shader_parameter("dawn", d)
	env.ambient_light_color = Color(0.22, 0.24, 0.42).lerp(Color(0.75, 0.62, 0.55), d2)
	env.ambient_light_energy = lerp(0.35, 0.9, d2)
	env.fog_light_color = Color(0.04, 0.035, 0.08).lerp(Color(0.6, 0.42, 0.35), d2)
	moon.light_color = Color(0.6, 0.68, 1.0).lerp(Color(1.0, 0.7, 0.5), d2)
	moon.light_energy = lerp(0.45, 1.1, d2)


# ---------------------------------------------------------------- helpers

func _yaw(name: String) -> float:
	return deg_to_rad(BASE_YAW + FACE_FIX.get(name, 0.0))


func _load(name: String) -> Node3D:
	var scene: PackedScene = load(A + name + ".glb")
	return scene.instantiate()


func _local_aabb(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var inv := root.global_transform.affine_inverse()
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
		if first:
			box = b
			first = false
		else:
			box = box.merge(b)
	return box


func _face_center(pos: Vector3) -> float:
	return atan2(-pos.x, -pos.z)


func _anim_player(n: Node) -> AnimationPlayer:
	var list := n.find_children("*", "AnimationPlayer", true, false)
	return list[0] as AnimationPlayer if list.size() > 0 else null


func _loop_all(ap: AnimationPlayer) -> void:
	for lib_name in ap.get_animation_library_list():
		var lib := ap.get_animation_library(lib_name)
		for an in lib.get_animation_list():
			lib.get_animation(an).loop_mode = Animation.LOOP_LINEAR


func _mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _multimesh(mesh: Mesh, xforms: Array, shadows := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


func _static_cylinder(pos: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	body.add_child(cs)
	body.position = pos + Vector3(0, height * 0.5, 0)
	add_child(body)


# ---------------------------------------------------------------- world

func _build_environment() -> void:
	env = Environment.new()
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://scripts/sky.gdshader")
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.2
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_density = 0.012
	env.fog_sky_affect = 0.0
	env.ssao_enabled = true
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	moon = DirectionalLight3D.new()
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 70.0
	add_child(moon)
	moon.look_at_from_position(Vector3(0.45, 0.42, -0.79) * 50.0, Vector3.ZERO, Vector3.UP)


func _build_ground() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	mi.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/ground.gdshader")
	mi.material_override = mat
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)
	# invisible edge of the world, hidden in the tree line
	for i in 48:
		var a := TAU * i / 48.0
		var wall := StaticBody3D.new()
		var ws := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(13.0, 6.0, 1.0)
		ws.shape = box
		wall.add_child(ws)
		wall.position = Vector3(sin(a), 0.0, cos(a)) * 92.0 + Vector3(0, 3, 0)
		wall.rotation.y = a
		add_child(wall)


func _build_wagons() -> void:
	for w in WAGONS:
		var a := deg_to_rad(w[1])
		var pos := Vector3(sin(a), 0.0, cos(a)) * float(w[2])
		var node := _load(w[0])
		add_child(node)
		node.position = pos
		node.rotation.y = _face_center(pos) + _yaw(w[0])
		wagon_nodes.append(node)
		_add_box_collider(node)
		var lights := []
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.68, 0.36)
		l.set_meta("full", 3.2)
		l.light_energy = 0.35
		l.omni_range = 14.0
		l.omni_attenuation = 1.2
		add_child(l)
		l.position = pos * 0.86 + Vector3(0, 3.2, 0)
		lights.append(l)
		var top := OmniLight3D.new()
		top.light_color = Color(1.0, 0.78, 0.45)
		top.set_meta("full", 1.8)
		top.light_energy = 0.35
		top.omni_range = 10.0
		add_child(top)
		top.position = pos + Vector3(0, 6.0, 0)
		lights.append(top)
		wagon_lights.append(lights)
		wagon_lit.append(0.0)


func _add_box_collider(node: Node3D) -> void:
	var box := _local_aabb(node)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(box.size.x * 0.85, box.size.y, box.size.z * 0.85)
	cs.shape = shape
	cs.position = box.get_center()
	body.add_child(cs)
	node.add_child(body)


func _pick_lost_spots() -> void:
	# spread around the compass, out in the dark, a few far away
	var n := TROUPE.size()
	var offset := rng.randf() * TAU
	for i in n:
		var a := offset + TAU * i / n + rng.randf_range(-0.18, 0.18)
		var r := rng.randf_range(42.0, 78.0)
		lost_spots.append(Vector3(sin(a) * r, 0, cos(a) * r))
	lost_spots.shuffle()


func _near_lost(p: Vector3, d: float) -> bool:
	for s in lost_spots:
		if (s as Vector3).distance_to(p) < d:
			return true
	return false


func _build_trees_and_rocks() -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.3
	trunk.height = 3.0
	trunk.radial_segments = 6
	trunk.material = _mat(Color(0.12, 0.08, 0.05))
	var cones: Array = []
	for k in 3:
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 2.6 - k * 0.7
		c.height = 3.6 - k * 0.6
		c.radial_segments = 7
		c.rings = 1
		c.material = _mat(Color(0.03, 0.06 + k * 0.01, 0.04))
		cones.append(c)
	var xf_trunk := []
	var xf_cone := [[], [], []]
	var entrance := Vector3(sin(deg_to_rad(205.0)), 0, cos(deg_to_rad(205.0)))
	var count := 0
	var tries := 0
	while count < 260 and tries < 4000:
		tries += 1
		var a := rng.randf() * TAU
		# dense forest edge, plus loose clumps out in the field
		var r := rng.randf_range(84.0, 130.0) if rng.randf() < 0.7 else rng.randf_range(48.0, 84.0)
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		if r < 84.0 and _near_lost(p, 6.0):
			continue
		if r < 84.0 and p.dot(entrance) > 0.0 and (p - entrance * p.dot(entrance)).length() < 6.0:
			continue
		var s := rng.randf_range(0.8, 1.6)
		var yaw := rng.randf() * TAU
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(s, s * rng.randf_range(0.9, 1.3), s))
		xf_trunk.append(Transform3D(basis, p + basis * Vector3(0, 1.5, 0)))
		for k in 3:
			xf_cone[k].append(Transform3D(basis, p + basis * Vector3(0, 3.2 + k * 1.6, 0)))
		if r < 92.0:
			_static_cylinder(p, 0.35 * s, 3.0)
		count += 1
	_multimesh(trunk, xf_trunk)
	for k in 3:
		_multimesh(cones[k], xf_cone[k])
	var rock := SphereMesh.new()
	rock.radius = 0.5
	rock.height = 0.7
	rock.radial_segments = 7
	rock.rings = 4
	rock.material = _mat(Color(0.2, 0.2, 0.2))
	var xr := []
	for i in 140:
		var a := rng.randf() * TAU
		var r := rng.randf_range(24.0, 100.0)
		var p := Vector3(sin(a) * r, -0.1, cos(a) * r)
		var s := rng.randf_range(0.4, 1.6)
		xr.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * rng.randf_range(0.8, 1.5), s, s)), p))
	_multimesh(rock, xr)


func _grass_clump() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for b in 7:
		var a := r.randf() * TAU
		var off := Vector3(r.randf_range(-0.2, 0.2), 0, r.randf_range(-0.2, 0.2))
		var side := Vector3(cos(a), 0, sin(a)) * 0.035
		var hgt := r.randf_range(0.35, 0.65)
		var lean := Vector3(sin(a + 1.0), 0, cos(a + 1.0)) * r.randf_range(0.05, 0.15)
		var tone := r.randf()
		st.set_color(Color(tone, 0, 0))
		st.set_uv(Vector2(0, 0))
		st.add_vertex(off - side)
		st.set_color(Color(tone, 0, 0))
		st.set_uv(Vector2(1, 0))
		st.add_vertex(off + side)
		st.set_color(Color(tone, 0, 0))
		st.set_uv(Vector2(0.5, 1))
		st.add_vertex(off + lean + Vector3(0, hgt, 0))
	var mesh := st.commit()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/grass.gdshader")
	mesh.surface_set_material(0, sm)
	return mesh


func _build_grass() -> void:
	var xs := []
	for n in 26000:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf_range(20.0 * 20.0, 95.0 * 95.0))
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		var s := rng.randf_range(0.7, 1.5)
		xs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
	var mmi := _multimesh(_grass_clump(), xs, false)
	mmi.visibility_range_end = 120.0


func _build_clutter() -> void:
	# crates, barrels and hay beside each wagon so the ring feels lived in
	var crate := BoxMesh.new()
	crate.size = Vector3(0.8, 0.8, 0.8)
	crate.material = _mat(Color(0.35, 0.24, 0.14))
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.35
	barrel.bottom_radius = 0.35
	barrel.height = 0.95
	barrel.radial_segments = 10
	barrel.material = _mat(Color(0.3, 0.18, 0.1))
	var hay := CylinderMesh.new()
	hay.top_radius = 0.55
	hay.bottom_radius = 0.55
	hay.height = 1.1
	hay.radial_segments = 12
	hay.material = _mat(Color(0.55, 0.45, 0.22))
	var xc := []
	var xb := []
	var xh := []
	for w in WAGONS:
		var a := deg_to_rad(w[1])
		var radial := Vector3(sin(a), 0, cos(a))
		var center := radial * (float(w[2]) - 5.5)
		var tangent := Vector3(cos(a), 0, -sin(a))
		for k in 3:
			var side := 1.0 if k % 2 == 0 else -1.0
			var p := center + tangent * side * rng.randf_range(4.0, 7.0) + radial * rng.randf_range(-1.0, 1.0)
			var yaw := rng.randf() * TAU
			match k:
				0:
					xc.append(Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 0.4, 0)))
					xc.append(Transform3D(Basis(Vector3.UP, yaw + 0.4), p + Vector3(0, 1.2, 0)))
					_static_cylinder(p, 0.55, 1.6)
				1:
					xb.append(Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 0.475, 0)))
					xb.append(Transform3D(Basis(Vector3.UP, yaw), p + tangent * 0.75 + Vector3(0, 0.475, 0)))
					_static_cylinder(p + tangent * 0.37, 0.7, 1.0)
				2:
					xh.append(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5), p + Vector3(0, 0.55, 0)))
					_static_cylinder(p, 0.6, 1.1)
	_multimesh(crate, xc)
	_multimesh(barrel, xb)
	_multimesh(hay, xh)
	# log benches round the fire
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.22
	log_mesh.bottom_radius = 0.24
	log_mesh.height = 2.2
	log_mesh.radial_segments = 8
	log_mesh.material = _mat(Color(0.22, 0.14, 0.08))
	var xl := []
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var p := Vector3(sin(a), 0, cos(a)) * 4.2
		xl.append(Transform3D(Basis(Vector3.UP, a + PI * 0.5) * Basis(Vector3.FORWARD, PI * 0.5), p + Vector3(0, 0.22, 0)))
	_multimesh(log_mesh, xl)


func _build_string_lights() -> void:
	var poles: Array[Vector3] = []
	var n := 12
	for i in n:
		var a := TAU * (i + 0.5) / n
		poles.append(Vector3(sin(a), 0.0, cos(a)) * 21.0)
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.07
	pole_mesh.bottom_radius = 0.09
	pole_mesh.height = 5.0
	pole_mesh.material = _mat(Color(0.45, 0.32, 0.18), 0.5)
	var xp := []
	for p in poles:
		xp.append(Transform3D(Basis(), p + Vector3(0, 2.5, 0)))
		_static_cylinder(p, 0.12, 5.0)
	_multimesh(pole_mesh, xp)
	var colours := [Color(1.0, 0.75, 0.35), Color(1.0, 0.35, 0.25), Color(1.0, 0.9, 0.6)]
	var spots: Array = [[], [], []]
	var k := 0
	for i in n:
		var p0 := poles[i] + Vector3(0, 4.9, 0)
		var p1 := poles[(i + 1) % n] + Vector3(0, 4.9, 0)
		for s in 14:
			var f := float(s) / 14.0
			var p := p0.lerp(p1, f)
			p.y -= sin(f * PI) * 1.1
			spots[k % 3].append(Transform3D(Basis(), p))
			k += 1
	for ci in 3:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = colours[ci]
		mat.emission_enabled = true
		mat.emission = colours[ci]
		mat.emission_energy_multiplier = 0.25
		bulb_mats.append(mat)
		var bulb := SphereMesh.new()
		bulb.radius = 0.08
		bulb.height = 0.16
		bulb.radial_segments = 8
		bulb.rings = 4
		bulb.material = mat
		_multimesh(bulb, spots[ci], false)


func _build_fire() -> void:
	var log_mat := _mat(Color(0.25, 0.16, 0.1), 1.0)
	for i in 5:
		var lg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.12
		cm.bottom_radius = 0.14
		cm.height = 1.5
		lg.mesh = cm
		lg.material_override = log_mat
		lg.rotation = Vector3(deg_to_rad(65), TAU * i / 5.0, 0)
		lg.position = Vector3(0, 0.35, 0)
		add_child(lg)
	var stone := SphereMesh.new()
	stone.radius = 0.25
	stone.height = 0.32
	stone.material = _mat(Color(0.3, 0.29, 0.28))
	var xs := []
	for i in 12:
		var a := TAU * i / 12.0
		xs.append(Transform3D(Basis(), Vector3(sin(a) * 1.05, 0.1, cos(a) * 1.05)))
	_multimesh(stone, xs)
	_static_cylinder(Vector3.ZERO, 1.3, 1.0)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flame_mat.vertex_color_use_as_albedo = true
	flame_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var sg := Gradient.new()
	sg.set_color(0, Color(1, 1, 1, 1))
	sg.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = sg
	flame_mat.albedo_texture = soft
	var quad := QuadMesh.new()
	quad.size = Vector2(0.8, 0.8)
	quad.material = flame_mat
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.35
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.0
	pm.gravity = Vector3(0, 0.6, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.4, 1.0))
	grad.add_point(0.4, Color(1.0, 0.45, 0.1, 0.8))
	grad.set_color(grad.get_point_count() - 1, Color(0.4, 0.05, 0.0, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0.1))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var fire := GPUParticles3D.new()
	fire.amount = 80
	fire.lifetime = 0.9
	fire.process_material = pm
	fire.draw_pass_1 = quad
	fire.position = Vector3(0, 0.4, 0)
	add_child(fire)
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3.UP
	spm.spread = 25.0
	spm.initial_velocity_min = 2.0
	spm.initial_velocity_max = 4.5
	spm.gravity = Vector3(0, 0.3, 0)
	spm.turbulence_enabled = true
	spm.turbulence_noise_strength = 2.0
	spm.scale_min = 0.05
	spm.scale_max = 0.1
	spm.color = Color(1.0, 0.6, 0.2)
	var sq := QuadMesh.new()
	sq.size = Vector2(0.6, 0.6)
	sq.material = flame_mat
	var sparks := GPUParticles3D.new()
	sparks.amount = 30
	sparks.lifetime = 2.5
	sparks.process_material = spm
	sparks.draw_pass_1 = sq
	sparks.position = Vector3(0, 1.0, 0)
	add_child(sparks)
	fire_light = OmniLight3D.new()
	fire_light.light_color = Color(1.0, 0.55, 0.22)
	fire_light.omni_range = 18.0
	fire_light.shadow_enabled = true
	fire_light.position = Vector3(0, 1.4, 0)
	add_child(fire_light)


func _build_troupe() -> void:
	var performer_script := preload("res://scripts/performer.gd")
	for i in TROUPE.size():
		var info: Array = TROUPE[i]
		var p: CharacterBody3D = performer_script.new()
		add_child(p)
		p.setup(self, info, lost_spots[i])
		p.order = i
		# nearest wagon becomes theirs: it lights up when they come home
		var best := 1e9
		for w in wagon_nodes.size():
			var d: float = (wagon_nodes[w] as Node3D).position.distance_to(p.home)
			if d < best:
				best = d
				p.wagon = w
		troupe.append(p)
		if info[5] != "":
			_attach_prop(p.model, info[5], info[6], info[7])
	for s in PROPS:
		var node := _load(s[0])
		add_child(node)
		node.position = Vector3(s[1], 0, s[2])
		node.rotation.y = deg_to_rad(s[3]) + _yaw(s[0])
		_static_cylinder(node.position, 0.4, 1.8)


func _attach_prop(person: Node3D, prop_name: String, grip_frac: float, yaw_deg: float) -> void:
	var skels := person.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var sk := skels[0] as Skeleton3D
	if sk.find_bone("R_Hand") < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = "R_Hand"
	sk.add_child(att)
	var prop := _load(prop_name)
	add_child(prop)
	var box := _local_aabb(prop)
	var grip := Vector3(box.get_center().x, box.position.y + box.size.y * grip_frac, box.get_center().z)
	await get_tree().process_frame
	await get_tree().process_frame
	var hand := att.global_transform.origin
	var basis := Basis(Vector3.UP, person.global_rotation.y - _yaw("") + deg_to_rad(yaw_deg))
	prop.global_transform = Transform3D(basis, hand) * Transform3D(Basis(), -grip)
	prop.reparent(att, true)


func _build_sky_rides() -> void:
	balloon = _load("balloon")
	add_child(balloon)
	balloon.position = Vector3(-24.0, 16.0, 34.0)
	var rope := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 0.03
	cm.height = 16.0
	rope.mesh = cm
	rope.material_override = _mat(Color(0.5, 0.42, 0.3))
	rope.position = Vector3(-24.0, 8.0, 34.0)
	add_child(rope)
	var bl := OmniLight3D.new()
	bl.light_color = Color(1.0, 0.7, 0.4)
	bl.light_energy = 2.0
	bl.omni_range = 8.0
	balloon.add_child(bl)
	bl.position = Vector3(0, 2.0, 0)
	airship = _load("airship_stage")
	add_child(airship)
	var al := OmniLight3D.new()
	al.light_color = Color(1.0, 0.72, 0.42)
	al.light_energy = 3.0
	al.omni_range = 14.0
	airship.add_child(al)
	al.position = Vector3(0, 3.0, 0)


func _build_player() -> void:
	player = preload("res://scripts/player.gd").new()
	add_child(player)
	var a := deg_to_rad(205.0)
	player.global_position = Vector3(sin(a), 0.0, cos(a)) * 16.0
	# start by the fire, facing out through the entrance into the dark
	player.setup(self, _face_center(player.global_position) + PI)


# ---------------------------------------------------------------- HUD and sound

func _label(size: int, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1.0, 0.92, 0.78))
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = align
	return l


func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var box := VBoxContainer.new()
	box.position = Vector2(28, 22)
	hud.add_child(box)
	hud_count = _label(30, HORIZONTAL_ALIGNMENT_LEFT)
	box.add_child(hud_count)
	hud_clock = _label(22, HORIZONTAL_ALIGNMENT_LEFT)
	box.add_child(hud_clock)
	hud_bar = ProgressBar.new()
	hud_bar.custom_minimum_size = Vector2(260, 10)
	hud_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.1, 0.2, 0.6)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color(1.0, 0.65, 0.35)
	hud_bar.add_theme_stylebox_override("background", bg)
	hud_bar.add_theme_stylebox_override("fill", fg)
	box.add_child(hud_bar)
	hud_toast = _label(30, HORIZONTAL_ALIGNMENT_CENTER)
	hud_toast.anchor_left = 0.0
	hud_toast.anchor_right = 1.0
	hud_toast.anchor_top = 1.0
	hud_toast.anchor_bottom = 1.0
	hud_toast.offset_top = -130
	hud_toast.offset_bottom = -80
	hud.add_child(hud_toast)
	hud_center = _label(30, HORIZONTAL_ALIGNMENT_CENTER)
	hud_center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_center.visible = false
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color(0.0, 0.0, 0.02, 0.55)
	hud_center.add_theme_stylebox_override("normal", shade)
	hud.add_child(hud_center)


func _toast(s: String) -> void:
	hud_toast.text = s
	toast_time = 3.5


func _update_hud(delta: float) -> void:
	hud_count.text = "Troupe home: %d / %d" % [home_count, troupe.size()]
	var following := 0
	for p in troupe:
		if p.state == p.FOLLOW:
			following += 1
	if following > 0:
		hud_count.text += "    following you: %d" % following
	var mins := 180.0 * clock / DAWN_SECONDS
	hud_clock.text = "%d:%02d   dawn at 6:00" % [3 + int(mins) / 60, int(mins) % 60]
	hud_bar.value = 100.0 * clock / DAWN_SECONDS
	toast_time -= delta
	hud_toast.modulate.a = clamp(toast_time, 0.0, 1.0)


func _tone(freqs: Array, length: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var tt := float(i) / rate
		var v := 0.0
		for k in freqs.size():
			var start: float = k * 0.09
			if tt >= start:
				var lt := tt - start
				v += sin(TAU * freqs[k] * lt) * exp(-lt * 5.0) * 0.25
				v += sin(TAU * freqs[k] * 2.0 * lt) * exp(-lt * 9.0) * 0.08
		data.encode_s16(i * 2, int(clamp(v, -1.0, 1.0) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


func _build_sounds() -> void:
	chime = AudioStreamPlayer.new()
	chime.stream = _tone([659.3, 784.0], 1.4)
	chime.volume_db = -6
	add_child(chime)
	chime_home = AudioStreamPlayer.new()
	chime_home.stream = _tone([523.3, 659.3, 784.0, 1046.5], 1.8)
	chime_home.volume_db = -6
	add_child(chime_home)


# ---------------------------------------------------------------- tests

func _walk_to(target: Vector3, timeout: float) -> bool:
	var left := timeout
	var last := player.global_position
	var stuck := 0.0
	while left > 0.0:
		var to := target - player.global_position
		to.y = 0
		if to.length() < 1.5:
			player.autopilot = Vector3.ZERO
			return true
		var dir := to.normalized()
		if stuck > 0.4:  # sidestep round a tree
			dir = (dir + Vector3(dir.z, 0, -dir.x) * 1.5).normalized()
		player.autopilot = dir
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		left -= dt
		if player.global_position.distance_to(last) < 2.0 * dt:
			stuck += dt
		else:
			stuck = max(0.0, stuck - dt * 0.5)
		last = player.global_position
	player.autopilot = Vector3.ZERO
	return false


func _gap_toward(p: Vector3) -> float:
	var ang := atan2(p.x, p.z)
	var best := 0.0
	var bd := 999.0
	for g in GAPS:
		var d := absf(angle_difference(ang, deg_to_rad(g)))
		if d < bd:
			bd = d
			best = deg_to_rad(g)
	return best


func _run_autotest() -> void:
	for i in 20:
		await get_tree().process_frame
	if autotest == "--autotest-dawn":
		_start()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		clock = DAWN_SECONDS - 1.0
		await get_tree().create_timer(2.0).timeout
		print("AUTOTEST DAWN %s" % ("OK" if finished and home_count == 0 else "FAIL"))
		get_tree().quit()
		return
	Engine.time_scale = 3.0
	get_tree().create_timer(400.0, true, false, true).timeout.connect(func(): print("AUTOTEST TIMEOUT home=%d" % home_count); get_tree().quit())
	_start()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# fetch them two at a time: out through the nearest gap, back the same way
	var i := 0
	while i < troupe.size():
		var batch := troupe.slice(i, i + 2)
		for p in batch:
			var g := _gap_toward(p.global_position)
			if player.global_position.length() < 30.0:
				await _walk_to(Vector3(sin(g), 0, cos(g)) * 36.0, 30.0)
			await _walk_to(p.global_position, 40.0)
			for k in 30:
				await get_tree().physics_frame
			if p.state == p.LOST:
				print("AUTOTEST could not reach ", p.title)
		var g2 := _gap_toward(player.global_position)
		await _walk_to(Vector3(sin(g2), 0, cos(g2)) * 36.0, 30.0)
		await _walk_to(Vector3(sin(g2), 0, cos(g2)) * 8.0, 30.0)
		for k in 240:
			await get_tree().physics_frame
		print("AUTOTEST home=%d found=%d clock=%.0f" % [home_count, found_count, clock])
		i += 2
	for k in 300:
		await get_tree().physics_frame
	var performing := 0
	for p in troupe:
		if p.state == p.PERFORM:
			performing += 1
	print("AUTOTEST home=%d performing=%d finished=%s clock=%.0f of %.0f" % [home_count, performing, finished, clock, DAWN_SECONDS])
	print("AUTOTEST OK" if finished and home_count == troupe.size() else "AUTOTEST FAIL")
	Engine.time_scale = 1.0
	get_tree().quit()


func _take_shots() -> void:
	DirAccess.make_dir_recursive_absolute(shots_dir)
	for i in 60:
		await get_tree().process_frame
	playing = true
	# start of the game, behind the explorer
	await _shot("00_start")
	# out in the field next to a lost performer
	var p = troupe[0]
	var away: Vector3 = p.global_position.normalized()
	_place_player(p.global_position + away * 5.0, atan2(away.x, away.z))
	await _shot("01_lost")
	# looking back at the camp from the dark
	_place_player(p.global_position - away * 3.0, atan2(away.x, away.z))
	await _shot("02_back_to_camp")
	# the camp fully alive, nearer dawn
	for q in troupe:
		q.global_position = q.home
		q.state = q.PERFORM
		if is_instance_valid(q.wisp):
			q.wisp.queue_free()
		q.label.visible = false
		q._face(q.home_yaw)
		q._next_clip()
	home_count = troupe.size()
	for w in wagon_lit.size():
		wagon_lit[w] = 1.0
	clock = DAWN_SECONDS * 0.55
	for i in 90:
		await get_tree().process_frame
	var a := deg_to_rad(205.0)
	_place_player(Vector3(sin(a), 0, cos(a)) * 12.0, a)
	await _shot("03_camp_alive")
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(-30, 32, 62)
	cam.look_at(Vector3(0, 0, 0), Vector3.UP)
	cam.make_current()
	await _shot("04_overview")
	print("SHOTS saved to ", shots_dir)
	get_tree().quit()


func _place_player(pos: Vector3, cam_yaw: float) -> void:
	player.global_position = pos
	player.cam_yaw = cam_yaw
	player.pivot.global_position = pos + Vector3(0, 1.6, 0)


func _shot(name: String) -> void:
	for i in 20:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(name + ".png"))
