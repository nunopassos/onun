extends Node3D
## The Last Carnival: walkable night camp.
## Everything is built here from the lists below, so the layout is easy to change.

const A := "res://assets/"

# Model facing: the cleaned Tripo models face down their local +X, so every model
# gets BASE_YAW. If one model faces another way, add an extra yaw (degrees) here.
const BASE_YAW := -90.0
const FACE_FIX := {}

# Wagons and rides in a ring around the clearing: [name, angle (deg), distance (m)].
# The gap around 205 degrees is the entrance, where the player starts.
const WAGONS := [
	["moon_theatre", 0.0, 31.0],
	["carousel", 55.0, 30.0],
	["fortune_wagon", 108.0, 28.0],
	["calliope_engine", 158.0, 28.0],
	["caravan", 252.0, 28.0],
	["ferris_caravan", 305.0, 31.0],
]

# The troupe: [name, position x, z, facing (deg, 0 = toward +Z), clips to cycle,
#              prop or "", prop grip height (0-1), prop yaw (deg)]
const TROUPE := [
	["ringmaster", 0.0, 17.5, 180.0, ["swagger", "laugh_01", "wave_goodbye_01", "idle"], "megaphone", 0.15, 90.0],
	["strongman", 12.0, 9.0, 235.0, ["lift_heavy", "idle", "victory_celebration", "swagger"], "barbell", 0.5, 0.0],
	["moon_dancer", 9.0, -9.0, 315.0, ["victory_celebration", "swagger", "idle"], "tambourine", 0.5, 90.0],
	["bell_dancer", 5.0, -12.5, 330.0, ["turn", "swagger", "victory_celebration"], "", 0.0, 0.0],
	["skirt_dancer", 12.5, -4.5, 290.0, ["turn", "wave_goodbye_02", "victory_celebration"], "", 0.0, 0.0],
	["acrobat", -6.0, 9.0, 140.0, ["victory_celebration", "jump", "swagger"], "", 0.0, 0.0],
	["harlequin", -10.0, 4.0, 110.0, ["laugh_01", "swagger", "look_around"], "", 0.0, 0.0],
	["puppet_doctor", -15.5, -6.0, 70.0, ["look_around", "laugh_01", "idle"], "", 0.0, 0.0],
	["marionette", -14.0, -8.0, 50.0, ["wave_goodbye_01", "laugh_01", "idle"], "", 0.0, 0.0],
	["seamstress", -9.5, -14.0, 30.0, ["idle", "look_around", "laugh_01"], "", 0.0, 0.0],
	["mechanic", 4.0, 14.0, 200.0, ["look_around", "lift_heavy", "idle"], "", 0.0, 0.0],
]

# Static props: [name, x, z, facing]
const PROPS := [
	["dress_form", -11.5, -15.0, 40.0],
]

var shots_dir := ""
var autotest := false
var player: CharacterBody3D
var wagon_spots: Array[Vector3] = []
var fire_light: OmniLight3D
var balloon: Node3D
var airship: Node3D
var t := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.trim_prefix("--shots=")
		elif a == "--autotest":
			autotest = true
	_build_environment()
	_build_ground()
	_build_wagons()
	_build_string_lights()
	_build_fire()
	_build_troupe()
	_build_sky_rides()
	_build_player()
	if shots_dir != "":
		_take_shots()
	elif autotest:
		_run_autotest()


func _process(delta: float) -> void:
	t += delta
	if fire_light:
		fire_light.light_energy = 4.0 + sin(t * 13.0) * 0.5 + sin(t * 7.3) * 0.6 + sin(t * 23.0) * 0.3
	if balloon:
		balloon.position.y = 14.0 + sin(t * 0.4) * 0.6
		balloon.rotation.y = sin(t * 0.15) * 0.3
	if airship:
		var a := t * 0.025
		airship.position = Vector3(sin(a) * 48.0, 30.0 + sin(t * 0.3) * 0.8, cos(a) * 48.0)
		airship.rotation.y = a + PI * 0.5 + _yaw("airship_stage")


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


# ---------------------------------------------------------------- world

func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/sky.gdshader")
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.27, 0.45)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.85
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.045, 0.09)
	env.fog_density = 0.006
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.7, 1.0)
	moon.light_energy = 0.55
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 90.0
	add_child(moon)
	moon.look_at_from_position(Vector3(0.45, 0.42, -0.79) * 50.0, Vector3.ZERO, Vector3.UP)


func _build_ground() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 260)
	pm.subdivide_width = 4
	pm.subdivide_depth = 4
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
	# soft invisible fence so you can't wander into the dark forever
	for i in 24:
		var a := TAU * i / 24.0
		var wall := StaticBody3D.new()
		var ws := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(13.0, 6.0, 1.0)
		ws.shape = box
		wall.add_child(ws)
		wall.position = Vector3(sin(a), 0.0, cos(a)) * 46.0 + Vector3(0, 3, 0)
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
		wagon_spots.append(pos)
		_add_box_collider(node)
		# warm light spilling from the wagon toward the clearing
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.68, 0.36)
		l.light_energy = 3.0
		l.omni_range = 14.0
		l.omni_attenuation = 1.2
		add_child(l)
		l.position = pos * 0.86 + Vector3(0, 3.2, 0)
		var top := OmniLight3D.new()
		top.light_color = Color(1.0, 0.78, 0.45)
		top.light_energy = 1.6
		top.omni_range = 9.0
		add_child(top)
		top.position = pos + Vector3(0, 6.0, 0)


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


func _build_string_lights() -> void:
	var poles: Array[Vector3] = []
	var n := 12
	for i in n:
		var a := TAU * (i + 0.5) / n
		poles.append(Vector3(sin(a), 0.0, cos(a)) * 21.0)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.55, 0.4, 0.2)
	pole_mat.metallic = 0.6
	pole_mat.roughness = 0.4
	for p in poles:
		var pole := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.07
		cm.bottom_radius = 0.09
		cm.height = 5.0
		pole.mesh = cm
		pole.material_override = pole_mat
		pole.position = p + Vector3(0, 2.5, 0)
		add_child(pole)
		var knob := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.14
		sm.height = 0.28
		knob.mesh = sm
		knob.material_override = pole_mat
		knob.position = p + Vector3(0, 5.05, 0)
		add_child(knob)

	# bulbs: one multimesh per colour
	var colours := [Color(1.0, 0.75, 0.35), Color(1.0, 0.35, 0.25), Color(1.0, 0.9, 0.6)]
	var spots: Array = [[], [], []]
	var k := 0
	for i in n:
		var p0 := poles[i] + Vector3(0, 4.9, 0)
		var p1 := poles[(i + 1) % n] + Vector3(0, 4.9, 0)
		var steps := 14
		for s in steps:
			var f := float(s) / steps
			var p := p0.lerp(p1, f)
			p.y -= sin(f * PI) * 1.1
			spots[k % 3].append(p)
			k += 1
		if false:
			var c := Vector3(0, 8.0, 0)
			for s in 18:
				var f := float(s) / 18.0
				var p := p0.lerp(c, f)
				p.y -= sin(f * PI) * 1.4
				spots[k % 3].append(p)
				k += 1
	for ci in 3:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = colours[ci]
		mat.emission_enabled = true
		mat.emission = colours[ci]
		mat.emission_energy_multiplier = 4.0
		var bulb := SphereMesh.new()
		bulb.radius = 0.08
		bulb.height = 0.16
		bulb.radial_segments = 8
		bulb.rings = 4
		bulb.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bulb
		mm.instance_count = spots[ci].size()
		for j in spots[ci].size():
			mm.set_instance_transform(j, Transform3D(Basis(), spots[ci][j]))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _build_fire() -> void:
	var log_mat := StandardMaterial3D.new()
	log_mat.albedo_color = Color(0.25, 0.16, 0.1)
	log_mat.roughness = 1.0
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
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.35, 0.33, 0.32)
	for i in 12:
		var st := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.25
		sm.height = 0.32
		st.mesh = sm
		st.material_override = ring_mat
		var a := TAU * i / 12.0
		st.position = Vector3(sin(a) * 1.05, 0.1, cos(a) * 1.05)
		add_child(st)
	# flames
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
	quad.size = Vector2(0.7, 0.7)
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
	fire.amount = 70
	fire.lifetime = 0.9
	fire.process_material = pm
	fire.draw_pass_1 = quad
	fire.position = Vector3(0, 0.4, 0)
	add_child(fire)
	fire_light = OmniLight3D.new()
	fire_light.light_color = Color(1.0, 0.55, 0.22)
	fire_light.light_energy = 4.0
	fire_light.omni_range = 16.0
	fire_light.shadow_enabled = true
	fire_light.position = Vector3(0, 1.4, 0)
	add_child(fire_light)


func _build_troupe() -> void:
	for p in TROUPE:
		var node := _load(p[0])
		add_child(node)
		node.position = Vector3(p[1], 0, p[2])
		node.rotation.y = deg_to_rad(p[3]) + _yaw(p[0])
		var ap := _anim_player(node)
		if ap:
			_loop_all(ap)
			var clips: Array = p[4]
			var perf := Performer.new()
			perf.ap = ap
			perf.clips = clips.filter(func(c): return ap.has_animation(c))
			node.add_child(perf)
		_add_person_collider(node)
		if p[5] != "":
			_attach_prop(node, p[5], p[6], p[7])
	for s in PROPS:
		var node := _load(s[0])
		add_child(node)
		node.position = Vector3(s[1], 0, s[2])
		node.rotation.y = deg_to_rad(s[3]) + _yaw(s[0])
		_add_person_collider(node)


func _add_person_collider(node: Node3D) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CylinderShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	body.add_child(cs)
	node.add_child(body)


func _attach_prop(person: Node3D, prop_name: String, grip_frac: float, yaw_deg: float) -> void:
	var skels := person.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var sk := skels[0] as Skeleton3D
	var bone := sk.find_bone("R_Hand")
	if bone < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = "R_Hand"
	sk.add_child(att)
	var prop := _load(prop_name)
	add_child(prop)  # placed in world first, then re-parented to the hand
	var box := _local_aabb(prop)
	var grip := Vector3(box.get_center().x, box.position.y + box.size.y * grip_frac, box.get_center().z)
	# wait for the first animated pose so the hand is where it will be
	await get_tree().process_frame
	await get_tree().process_frame
	var hand := att.global_transform.origin
	var basis := Basis(Vector3.UP, person.rotation.y + deg_to_rad(yaw_deg))
	prop.global_transform = Transform3D(basis, hand) * Transform3D(Basis(), -grip)
	prop.reparent(att, true)


func _build_sky_rides() -> void:
	balloon = _load("balloon")
	add_child(balloon)
	balloon.position = Vector3(-24.0, 14.0, 34.0)
	var tether_mat := StandardMaterial3D.new()
	tether_mat.albedo_color = Color(0.5, 0.42, 0.3)
	var rope := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 0.03
	cm.height = 14.0
	rope.mesh = cm
	rope.material_override = tether_mat
	rope.position = Vector3(-24.0, 7.0, 34.0)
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
	player.global_position = Vector3(sin(a), 0.0, cos(a)) * 30.0
	player.setup(self, _face_center(player.global_position))


# ---------------------------------------------------------------- tests

func _run_autotest() -> void:
	for i in 30:
		await get_tree().process_frame
	player.autopilot = Vector2(0, -1)  # walk forward
	var start := player.global_position
	for i in 180:
		await get_tree().physics_frame
	var moved := player.global_position.distance_to(start)
	var meshes := find_children("*", "MeshInstance3D", true, false).size()
	print("AUTOTEST wagons=%d troupe=%d meshes=%d moved=%.1f" % [WAGONS.size(), TROUPE.size(), meshes, moved])
	print("AUTOTEST OK" if moved > 3.0 else "AUTOTEST FAIL")
	get_tree().quit()


func _take_shots() -> void:
	DirAccess.make_dir_recursive_absolute(shots_dir)
	for i in 90:
		await get_tree().process_frame
	var cam := Camera3D.new()
	add_child(cam)
	var views := [
		["01_overview", Vector3(-10, 30, 52), Vector3(0, 2, 0)],
		["02_entrance", Vector3(-15, 3.2, -30), Vector3(0, 2.5, 5)],
		["03_fire", Vector3(-4, 2.4, 8), Vector3(6, 1.5, -6)],
		["04_troupe_west", Vector3(-2, 2.0, -4), Vector3(-13, 1.2, -8)],
		["05_ringmaster", Vector3(4, 1.9, 12), Vector3(0, 1.3, 17.5)],
		["06_sky", Vector3(0, 1.7, 0), Vector3(-24, 16, 34)],
	]
	for v in views:
		cam.position = v[1]
		cam.look_at(v[2], Vector3.UP)
		cam.make_current()
		for i in 20:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png(shots_dir.path_join(v[0] + ".png"))
	# the game view: behind the player
	player.get_camera().make_current()
	for i in 20:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join("00_player.png"))
	print("SHOTS saved to ", shots_dir)
	get_tree().quit()


class Performer extends Node:
	var ap: AnimationPlayer
	var clips: Array = []
	var timer := 0.0

	func _ready() -> void:
		if clips.is_empty():
			return
		timer = randf_range(5.0, 9.0)
		var c: String = clips[0]
		ap.play(c)
		ap.seek(randf() * ap.get_animation(c).length, true)

	func _process(delta: float) -> void:
		if clips.size() < 2:
			return
		timer -= delta
		if timer <= 0.0:
			timer = randf_range(6.0, 11.0)
			ap.play(clips[randi() % clips.size()], 0.4)
