extends Node3D
## Brass Junction: sky, ground, buildings and the frozen clutter of the square.
## Every prop is its own named Node3D so it can be swapped for real art.

const B := preload("res://scripts/build.gd")

const C_SAND := Color(0.78, 0.62, 0.42)
const C_ADOBE := Color(0.82, 0.5, 0.34)
const C_WOOD := Color(0.55, 0.34, 0.2)
const C_RED := Color(0.75, 0.22, 0.18)
const C_TEAL := Color(0.18, 0.62, 0.62)
const C_BRASS := Color(0.86, 0.64, 0.28)
const C_IRON := Color(0.32, 0.33, 0.36)
const C_CACTUS := Color(0.3, 0.55, 0.32)
const MOON_ROT := Vector3(-34, 32, 0)


func _ready() -> void:
	_build_sky()
	_build_ground()
	_build_buildings()
	_build_dock_and_rails()
	_build_props()


func _prop(prop_name: String, pos: Vector3, yaw_deg := 0.0) -> Node3D:
	var n := Node3D.new()
	n.name = prop_name
	n.position = pos
	n.rotation_degrees.y = yaw_deg
	add_child(n)
	return n


# ---------------------------------------------------------------- sky

func _build_sky() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.02, 0.03, 0.09)
	sky_mat.sky_horizon_color = Color(0.13, 0.14, 0.26)
	sky_mat.ground_horizon_color = Color(0.1, 0.1, 0.17)
	sky_mat.ground_bottom_color = Color(0.03, 0.03, 0.06)
	sky_mat.sun_angle_max = 1.0
	sky_mat.sun_curve = 0.05
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.4, 0.68)
	env.ambient_light_energy = 0.26
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.13, 0.24)
	env.fog_density = 0.017
	env.fog_sky_affect = 0.25
	env.fog_height = 1.5
	env.fog_height_density = 0.06
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.05
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.name = "Moonlight"
	moon.light_color = Color(0.6, 0.7, 1.0)
	moon.light_energy = 0.95
	moon.rotation_degrees = MOON_ROT
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 50.0
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(moon)

	# the moon itself, a halo, and stars
	var dir := moon.global_transform.basis.z.normalized()
	var moon_mat := StandardMaterial3D.new()
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.albedo_color = Color(0.95, 0.96, 1.0)
	moon_mat.emission_enabled = true
	moon_mat.emission = Color(0.85, 0.9, 1.0)
	moon_mat.emission_energy_multiplier = 1.6
	moon_mat.disable_fog = true
	var m := B.sphere(self, 9.0, dir * 260.0, moon_mat)
	m.name = "Moon"
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(70, 70)
	halo.mesh = q
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(0.6, 0.7, 1.0, 0.45))
	g.set_color(1, Color(0.6, 0.7, 1.0, 0.0))
	gt.gradient = g
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hm.albedo_texture = gt
	hm.disable_fog = true
	halo.material_override = hm
	halo.position = dir * 255.0
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)

	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.albedo_color = Color(0.85, 0.9, 1.0)
	star_mat.disable_fog = true
	var star_mesh := SphereMesh.new()
	star_mesh.radius = 1.0
	star_mesh.height = 2.0
	star_mesh.radial_segments = 6
	star_mesh.rings = 3
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = star_mesh
	mm.instance_count = 420
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in mm.instance_count:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.08, 1.0), rng.randf_range(-1, 1)).normalized()
		var s := rng.randf_range(0.18, 0.55) * (2.2 if rng.randf() < 0.05 else 1.0)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * s), d * 230.0))
	var stars := MultiMeshInstance3D.new()
	stars.name = "Stars"
	stars.multimesh = mm
	stars.material_override = star_mat
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stars)


# ---------------------------------------------------------------- ground and buildings

func _build_ground() -> void:
	var sand := B.toon(C_SAND)
	sand.set_shader_parameter("grain", 0.16)
	B.box(_prop("Ground", Vector3.ZERO), Vector3(46, 6, 33), Vector3(0, -3, 7.5), sand)
	B.box(_prop("CuttingFloor", Vector3.ZERO), Vector3(46, 1, 4.2), Vector3(0, -6.5, -11), B.toon(Color(0.25, 0.2, 0.2)))
	# a worn track across the square
	var track := B.toon(Color(0.62, 0.48, 0.34))
	track.set_shader_parameter("grain", 0.2)
	B.box(_prop("Track", Vector3.ZERO), Vector3(3.5, 0.02, 20), Vector3(0.5, 0.01, 8), track, false)


func _build_buildings() -> void:
	var adobe := B.toon(C_ADOBE)
	var wood := B.toon(C_WOOD)
	var teal := B.toon(C_TEAL)
	var red := B.toon(C_RED)
	var dark := B.toon(Color(0.12, 0.1, 0.12))
	_building("HouseNW", Vector3(-11, 0, 10), Vector3(6, 4, 6), adobe, red, dark, "")
	_building("Hotel", Vector3(-11.5, 0, 2), Vector3(5, 5.5, 5), wood, teal, dark, "HOTEL")
	_building("Store", Vector3(-14, 0, -4.5), Vector3(5, 3.5, 5), adobe, wood, dark, "")
	_building("Diner", Vector3(10, 0, 5.5), Vector3(6, 3.6, 7), B.toon(Color(0.92, 0.85, 0.72)), red, dark, "DINER")
	var counter := _prop("DinerCounter", Vector3(6.4, 0, 5.5))
	B.box(counter, Vector3(0.9, 1.05, 4.6), Vector3(0, 0.525, 0), red)
	B.box(counter, Vector3(1.1, 0.08, 4.8), Vector3(-0.05, 1.09, 0), B.toon(Color(0.9, 0.9, 0.86)), false)
	for i in 4:
		var z := -1.7 + i * 1.15
		B.cyl(counter, 0.06, 0.7, Vector3(-0.9, 0.35, z), B.toon(C_IRON))
		B.cyl(counter, 0.24, 0.1, Vector3(-0.9, 0.75, z), red)
	B.cyl(counter, 0.12, 0.25, Vector3(-0.05, 1.25, -0.9), B.toon(C_IRON))
	B.cyl(counter, 0.06, 0.1, Vector3(-0.1, 1.18, 0.5), B.toon(Color(0.95, 0.95, 0.9)))
	_building("HouseSE", Vector3(12, 0, 15), Vector3(5, 3, 5), wood, adobe, dark, "")
	_building("HouseSW", Vector3(-10, 0, 17.9), Vector3(5, 3.2, 4), adobe, teal, dark, "")
	_building("Station", Vector3(-3, 0, -0.5), Vector3(10, 4.5, 4), B.toon(Color(0.7, 0.42, 0.3)), teal, dark, "BRASS JUNCTION")

	var tower := _prop("WaterTower", Vector3(11, 0, -5))
	var tw := B.toon(C_WOOD)
	for p in [Vector2(-1.3, -1.3), Vector2(1.3, -1.3), Vector2(-1.3, 1.3), Vector2(1.3, 1.3)]:
		B.cyl(tower, 0.14, 6.2, Vector3(p.x, 3.1, p.y), tw, true)
	B.cyl(tower, 2.1, 3.2, Vector3(0, 7.8, 0), B.toon(Color(0.6, 0.4, 0.26)))
	B.cyl(tower, 2.25, 0.9, Vector3(0, 9.8, 0), B.toon(C_IRON), false, 0.2)
	B.cyl(tower, 0.12, 2.0, Vector3(-1.6, 6.0, 0), B.toon(C_IRON))


func _building(n: String, base: Vector3, size: Vector3, wall: Material, trim: Material, dark: Material, sign_text: String) -> void:
	var root := _prop(n, base)
	B.box(root, size, Vector3(0, size.y * 0.5, 0), wall)
	B.box(root, Vector3(size.x + 0.4, 0.25, size.z + 0.4), Vector3(0, size.y + 0.12, 0), trim, false)
	# door and windows on the side facing the street (towards x = 0), or south for wide ones
	var face := Vector3(-signf(base.x), 0, 0) if absf(base.x) > 6.0 else Vector3(0, 0, 1)
	var half := size * 0.5
	var front := Vector3(face.x * (half.x + 0.03), 0, face.z * (half.z + 0.03))
	var along := Vector3(0, 0, 1) if face.x != 0.0 else Vector3(1, 0, 0)
	var span := size.z if face.x != 0.0 else size.x
	var thin := Vector3(0.06, 0, 0.06) * Vector3(absf(face.x), 0, absf(face.z)) + along * 1.0
	B.box(root, Vector3(maxf(thin.x, 0.06), 2.0, maxf(thin.z, 0.06)), front + Vector3(0, 1.0, 0), dark, false)
	for s in [-1.0, 1.0]:
		var wp: Vector3 = front + along * s * span * 0.3 + Vector3(0, minf(size.y - 1.0, 2.1), 0)
		B.box(root, Vector3(maxf(thin.x * 0.8, 0.06), 0.8, maxf(thin.z * 0.8, 0.06)), wp, dark, false)
	if sign_text != "":
		var l := B.label3d(root, sign_text, front + face * 0.05 + Vector3(0, size.y - 0.55, 0), 64, Color(0.72, 0.76, 0.86))
		l.look_at(l.global_position + face, Vector3.UP)
		l.rotate_object_local(Vector3.UP, PI)


func _build_dock_and_rails() -> void:
	var dock := _prop("LoadingDock", Vector3(-3, 0, -5.75))
	B.box(dock, Vector3(10, 3, 6.5), Vector3(0, 1.5, 0), B.toon(Color(0.6, 0.47, 0.36)))
	B.box(dock, Vector3(10.2, 0.15, 6.7), Vector3(0, 3.0, 0), B.toon(C_WOOD), false)
	var rails := _prop("RailBed", Vector3(0, 0, -17.5))
	B.box(rails, Vector3(46, 9, 9), Vector3(0, -1.5, 0), B.toon(Color(0.55, 0.48, 0.42)))
	var iron := B.toon(C_IRON)
	for dz in [-0.72, 0.72]:
		B.box(rails, Vector3(46, 0.12, 0.12), Vector3(0, 3.1, dz), iron, false)
	var sleeper := B.toon(C_WOOD)
	for i in 31:
		B.box(rails, Vector3(0.3, 0.08, 2.2), Vector3(-22 + i * 1.45, 3.02, 0), sleeper, false)
	var red := B.toon(C_RED)
	for x in [-1.2, -4.8]:
		B.cyl(rails, 0.06, 1.0, Vector3(x, 3.5, 4.2), red)


# ---------------------------------------------------------------- props: cover, jumps, dressing

func _crate(parent: Node3D, size: Vector3, pos: Vector3, yaw := 0.0) -> MeshInstance3D:
	var c := B.box(parent, size, pos + Vector3(0, size.y * 0.5, 0), B.toon(Color(0.58, 0.4, 0.24)))
	c.rotation_degrees.y = yaw
	# slats
	var slat := B.toon(Color(0.42, 0.28, 0.16))
	B.box(c, Vector3(size.x + 0.02, 0.08, size.z + 0.02), Vector3(0, size.y * 0.32, 0), slat, false)
	B.box(c, Vector3(size.x + 0.02, 0.08, size.z + 0.02), Vector3(0, -size.y * 0.32, 0), slat, false)
	return c


func _build_props() -> void:
	# start area: a staircase of crates to hop up (jump practice) and a stack to hide behind
	var steps := _prop("CrateSteps", Vector3(3.2, 0, 15.6))
	_crate(steps, Vector3(1.2, 0.6, 1.2), Vector3(-1.2, 0, 0))
	_crate(steps, Vector3(1.2, 1.2, 1.2), Vector3(0, 0, 0))
	_crate(steps, Vector3(1.2, 1.8, 1.2), Vector3(1.2, 0, 0))
	_crate(steps, Vector3(1.2, 2.4, 1.6), Vector3(2.4, 0, 0.2))
	var stack := _prop("CrateStackStart", Vector3(-2.3, 0, 13.8))
	_crate(stack, Vector3(1.1, 1.1, 1.1), Vector3(0, 0, 0), 8)
	_crate(stack, Vector3(0.9, 0.8, 0.9), Vector3(0.05, 1.1, 0.0), 30)
	_crate(stack, Vector3(1.0, 1.0, 1.0), Vector3(1.05, 0, 0.2), -10)

	# a frozen wagon: tall cover on the west side of the square
	var wagon := _prop("Wagon", Vector3(-5.3, 0, 10.4))
	var wood := B.toon(C_WOOD)
	var canvas := B.toon(Color(0.86, 0.8, 0.66))
	B.box(wagon, Vector3(1.9, 0.9, 3.4), Vector3(0, 1.05, 0), wood)
	var top := B.cyl(wagon, 1.0, 3.3, Vector3(0, 1.55, 0), canvas)
	top.rotation_degrees.x = 90
	top.scale = Vector3(1.0, 1.0, 0.85)
	B.collider(wagon, _box_shape(Vector3(1.9, 1.5, 3.3)), Vector3(0, 1.85, 0))
	for z in [-1.2, 1.2]:
		for x in [-1.0, 1.0]:
			B.cyl(wagon, 0.55, 0.1, Vector3(x, 0.55, z), B.toon(C_IRON)).rotation_degrees.z = 90
	B.box(wagon, Vector3(0.1, 0.1, 2.0), Vector3(0, 0.55, 2.6), wood, false)

	var stack2 := _prop("CrateStackLamp", Vector3(-5.9, 0, 7.3))
	_crate(stack2, Vector3(1.2, 1.2, 1.2), Vector3(0, 0, 0), 5)
	_crate(stack2, Vector3(1.0, 0.8, 1.0), Vector3(0.0, 1.2, 0.05), -12)
	_crate(stack2, Vector3(0.9, 0.9, 0.9), Vector3(0.1, 0, 1.15), 20)

	var trough := _prop("WaterTrough", Vector3(-0.6, 0, 8.6), 10)
	B.box(trough, Vector3(2.4, 0.6, 0.8), Vector3(0, 0.3, 0), B.toon(Color(0.45, 0.35, 0.25)))
	B.box(trough, Vector3(2.2, 0.04, 0.6), Vector3(0, 0.55, 0), B.toon(Color(0.3, 0.5, 0.7)), false)

	var barrels := _prop("Barrels", Vector3(3.4, 0, 8.2))
	var bm := B.toon(Color(0.5, 0.3, 0.2))
	for p in [Vector3(0, 0, 0), Vector3(0.75, 0, 0.25), Vector3(0.3, 0, -0.7)]:
		B.cyl(barrels, 0.36, 1.1, p + Vector3(0, 0.55, 0), bm, true)
	B.cyl(barrels, 0.36, 1.1, Vector3(0.35, 1.65, -0.2), bm, true)

	# crates by the lift: extra cover for the way round the back
	var lift_crates := _prop("CratesByLift", Vector3(5.6, 0, -2.6))
	_crate(lift_crates, Vector3(1.2, 1.2, 1.2), Vector3(0, 0, 0), 12)
	_crate(lift_crates, Vector3(1.0, 1.0, 1.0), Vector3(0.1, 1.2, 0), -6)
	_crate(lift_crates, Vector3(1.1, 1.0, 1.1), Vector3(0.2, 0, -1.3), 25)

	# street lamps: frozen and dark
	for i in 3:
		var p: Vector3 = [Vector3(-4.8, 0, 17.8), Vector3(4.8, 0, 11.6), Vector3(-1.2, 0, 3.4)][i]
		var lampn := _prop("StreetLamp%d" % i, p)
		B.cyl(lampn, 0.07, 3.4, Vector3(0, 1.7, 0), B.toon(C_IRON), true)
		B.cyl(lampn, 0.03, 0.6, Vector3(0.25, 3.35, 0), B.toon(C_IRON)).rotation_degrees.z = 90
		B.sphere(lampn, 0.2, Vector3(0.5, 3.25, 0), B.toon(Color(1, 0.9, 0.6)))

	var cactus := B.toon(C_CACTUS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var ci := 0
	for p in [Vector2(-17, 13), Vector2(-6, 21), Vector2(6, 21), Vector2(17, 9), Vector2(17, -2),
			Vector2(-18, -6), Vector2(16, 20), Vector2(-17, 5), Vector2(7.5, -7.5)]:
		var c := _prop("Cactus%d" % ci, Vector3(p.x, 0, p.y))
		ci += 1
		var h := rng.randf_range(1.6, 3.0)
		B.cyl(c, 0.28, h, Vector3(0, h * 0.5, 0), cactus, true)
		B.sphere(c, 0.28, Vector3(0, h, 0), cactus)
		for side in [-1, 1]:
			if rng.randf() < 0.75:
				var ah := h * rng.randf_range(0.45, 0.7)
				B.cyl(c, 0.16, 0.5, Vector3(side * 0.42, ah - 0.05, 0), cactus).rotation_degrees.z = 90
				B.cyl(c, 0.17, 0.8, Vector3(side * 0.6, ah + 0.35, 0), cactus)
				B.sphere(c, 0.17, Vector3(side * 0.6, ah + 0.75, 0), cactus)


func _box_shape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s
