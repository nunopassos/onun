extends RefCounted
## Loads a Tripo character (Juno or Tick), swaps its materials to the toon
## shader and prepares its animations.

const B := preload("res://scripts/build.gd")
const MODEL_YAW := -90.0   # the models face +X in the file


## Returns {"anim": AnimationPlayer, "model": Node3D, "walk_speed": m/s the walk clip covers at speed 1}.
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
	var walk_speed := 1.1
	for n in ap.get_animation_list():
		var a := ap.get_animation(n)
		var drift := _strip_root_motion(a)
		if n == "walk" and a.length > 0.0:
			walk_speed = clampf(drift * height / a.length, 0.6, 2.5)
		a.loop_mode = Animation.LOOP_LINEAR if n in ["idle", "walk", "look_around"] else Animation.LOOP_NONE
	return {"anim": ap, "model": model, "walk_speed": walk_speed}


## The clips carry root motion on the hip; remove the steady drift so the
## character walks on the spot and code moves it instead. Returns the drift
## distance (model units) so we can match playback speed to ground speed.
static func _strip_root_motion(a: Animation) -> float:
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
		return drift.length()
	return 0.0
