extends RefCounted
## Loads a Tripo character (Juno or Tick), swaps its materials to the toon
## shader and prepares its animations.

const B := preload("res://scripts/build.gd")
const MODEL_YAW := -90.0   # the models face +X in the file

## Clips that cycle; everything else plays once.
const LOOPS := ["idle", "walk", "run", "look_around"]
## Travelling clips: remove the steady forward drift but keep the hip sway.
const TRAVEL := ["walk", "run"]


## Returns {"anim", "model", "walk_speed", "run_speed"}: speeds are the m/s the
## walk/run clips cover at speed_scale 1.
static func load_character(path: String, height: float, parent: Node3D) -> Dictionary:
	var model: Node3D = (load(path) as PackedScene).instantiate()
	model.rotation_degrees.y = MODEL_YAW
	model.scale = Vector3.ONE * height
	parent.add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		for s in mesh.get_surface_count():
			var src := mesh.surface_get_material(s)
			var tm := B.toon(Color.WHITE, 0.0)
			tm.set_shader_parameter("grain", 0.03)
			tm.set_shader_parameter("rim_strength", 0.22)
			tm.set_shader_parameter("rim_color", Color(0.45, 0.85, 0.95))
			if src is BaseMaterial3D and src.albedo_texture:
				tm.set_shader_parameter("albedo_tex", src.albedo_texture)
				tm.set_shader_parameter("use_tex", true)
				tm.set_shader_parameter("albedo", src.albedo_color)
			mi.set_surface_override_material(s, tm)
	var ap: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	# hip keys live in the space of the hip's parent bone, which is rotated in
	# these rigs (its "y" is forward): work out that space in model units
	var hip := sk.find_bone("Hip")
	var par := sk.get_bone_parent(hip)
	var to_model := Transform3D()
	var n3: Node = sk
	while n3 != null and n3 != model:
		if n3 is Node3D:
			to_model = (n3 as Node3D).transform * to_model
		n3 = n3.get_parent()
	var space: Basis = to_model.basis * (sk.get_bone_global_rest(par).basis if par >= 0 else Basis())
	var speeds := {"walk": 1.1, "run": 3.8}
	for n in ap.get_animation_list():
		var a := ap.get_animation(n)
		var drift := _strip_root_motion(a, space, n in TRAVEL, n == "jump")
		if n in speeds and a.length > 0.0:
			speeds[n] = clampf(drift * height / a.length, 0.5, 9.0)
		a.loop_mode = Animation.LOOP_LINEAR if n in LOOPS else Animation.LOOP_NONE
	return {"anim": ap, "model": model, "walk_speed": speeds["walk"], "run_speed": speeds["run"]}


## The clips carry root motion on the hip. Travelling clips lose their steady
## horizontal drift (so code moves the character, and the hip still sways);
## every other clip is pinned in place horizontally. The jump clip is also
## pinned vertically: the physics does the jumping. `space` turns hip keys
## into model space (y up). Returns the horizontal drift in model units, so
## playback speed can match ground speed.
static func _strip_root_motion(a: Animation, space: Basis, travel: bool, pin_y: bool) -> float:
	var inv := space.inverse()
	for t in a.get_track_count():
		if a.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if not str(a.track_get_path(t)).ends_with(":Hip"):
			continue
		var n := a.track_get_key_count(t)
		if n < 2:
			continue
		var first: Vector3 = space * (a.track_get_key_value(t, 0) as Vector3)
		var last: Vector3 = space * (a.track_get_key_value(t, n - 1) as Vector3)
		var t0 := a.track_get_key_time(t, 0)
		var t1 := a.track_get_key_time(t, n - 1)
		if t1 <= t0:
			continue
		var drift := Vector3(last.x - first.x, 0, last.z - first.z)
		for k in n:
			var v: Vector3 = space * (a.track_get_key_value(t, k) as Vector3)
			if travel:
				var f := (a.track_get_key_time(t, k) - t0) / (t1 - t0)
				v -= drift * f
			else:
				v.x = first.x
				v.z = first.z
			if pin_y:
				v.y = first.y
			a.track_set_key_value(t, k, inv * v)
		return drift.length()
	return 0.0
