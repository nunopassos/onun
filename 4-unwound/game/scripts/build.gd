extends RefCounted
## Small static helpers that build placeholder geometry with the toon shader.
## Every prop builds its look under a child called "Visual", so a later art pass
## can drop in a real model there instead.

const TOON := preload("res://toon.gdshader")

## Slightly different cold tints for frozen things, so the frozen town is not
## all one flat blue.
const FROZEN_TINTS := [
	Color(0.46, 0.55, 0.78), Color(0.55, 0.52, 0.76), Color(0.42, 0.6, 0.7),
	Color(0.6, 0.56, 0.72), Color(0.48, 0.58, 0.66), Color(0.52, 0.5, 0.68),
]

const LAYER_WORLD := 1
const LAYER_PLAYER := 2

static var _tint_i := 0


static func toon(color: Color, frozen := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("frozen", frozen)
	m.set_shader_parameter("frozen_tint", FROZEN_TINTS[_tint_i % FROZEN_TINTS.size()])
	_tint_i += 1
	return m


static func collider(parent: Node3D, shape: Shape3D, pos := Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = LAYER_WORLD
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


static func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, solid := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if solid:
		var sh := BoxShape3D.new()
		sh.size = size
		collider(mi, sh)
	return mi


static func cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, solid := false, top_radius := -1.0) -> MeshInstance3D:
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
		var sh := CylinderShape3D.new()
		sh.radius = radius
		sh.height = height
		collider(mi, sh)
	return mi


static func sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func label3d(parent: Node3D, text: String, pos: Vector3, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 10
	l.modulate = color
	l.outline_modulate = Color(0.05, 0.06, 0.1)
	l.position = pos
	parent.add_child(l)
	return l


## Soft round particles (dust, steam) or bright sparks.
static func particles(parent: Node3D, color: Color, amount: int, lifetime: float, size: float, glow := 0.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	mesh.material = mat
	p.mesh = mesh
	p.amount = amount
	p.lifetime = lifetime
	p.emitting = false
	var g := Gradient.new()
	g.set_color(0, color)
	g.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = g
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.6))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1, 0.7))
	p.scale_amount_curve = sc
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


## Collects every toon material under a node (for props whose art was swapped in).
static func toon_materials(root: Node) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var list: Array = [mi.material_override]
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				list.append(mi.get_surface_override_material(s))
		for m in list:
			if m is ShaderMaterial and (m as ShaderMaterial).shader == TOON and not out.has(m):
				out.append(m)
	return out


# ---------------------------------------------------------------- real models

static var _aabbs := {}


## Size of a model file in its own units (Tripo props sit on y = 0, centred).
static func model_aabb(model_name: String) -> AABB:
	if _aabbs.has(model_name):
		return _aabbs[model_name]
	var s: Node3D = (load("res://models/%s.glb" % model_name) as PackedScene).instantiate()
	var box := AABB()
	var first := true
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D()
		var p: Node = mi
		while p != null and p != s:
			if p is Node3D:
				t = (p as Node3D).transform * t
			p = p.get_parent()
		var a: AABB = t * (mi as MeshInstance3D).get_aabb()
		box = a if first else box.merge(a)
		first = false
	s.free()
	_aabbs[model_name] = box
	return box


## Places a model with an explicit scale (world metres per model unit, per
## axis) and gives every surface the toon shader with its own texture.
## frozen = 1: drained of colour until a machine's flood reaches it.
static func model(parent: Node3D, model_name: String, scale: Vector3, pos := Vector3.ZERO, yaw_deg := 0.0, frozen := 1.0) -> Node3D:
	var m: Node3D = (load("res://models/%s.glb" % model_name) as PackedScene).instantiate()
	m.name = "Model_" + model_name
	m.position = pos
	m.rotation_degrees.y = yaw_deg
	m.scale = scale
	parent.add_child(m)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		for s in mesh.get_surface_count():
			var src := mesh.surface_get_material(s)
			var tm := toon(Color.WHITE, frozen)
			tm.set_shader_parameter("grain", 0.05)
			tm.set_shader_parameter("rim_strength", 0.18)
			if src is BaseMaterial3D and src.albedo_texture:
				tm.set_shader_parameter("albedo_tex", src.albedo_texture)
				tm.set_shader_parameter("use_tex", true)
			if mesh.get_surface_count() == 1:
				mi.material_override = tm
			else:
				mi.set_surface_override_material(s, tm)
	return m


## Uniform scale so the model is `height` metres tall.
static func model_h(parent: Node3D, model_name: String, height: float, pos := Vector3.ZERO, yaw_deg := 0.0, frozen := 1.0) -> Node3D:
	var a := model_aabb(model_name)
	return model(parent, model_name, Vector3.ONE * (height / maxf(a.size.y, 0.001)), pos, yaw_deg, frozen)


## Stretch to an exact box (x, y, z in the model's own axes, metres).
static func model_box(parent: Node3D, model_name: String, size: Vector3, pos := Vector3.ZERO, yaw_deg := 0.0, frozen := 1.0) -> Node3D:
	var a := model_aabb(model_name)
	return model(parent, model_name, size / a.size, pos, yaw_deg, frozen)


static func box_shape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


static func cyl_shape(radius: float, height: float) -> CylinderShape3D:
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = height
	return s
