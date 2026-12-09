extends Node3D
# Renders review shots of Juno and Tick from ../models into ../previews.
# Run windowed:  ~/Applications/Godot.app/Contents/MacOS/Godot --path unwound/preview
# Options:       -- --yaw=-90   (Tripo models face +X in the file; -90 turns them to camera)
#                -- --tick=0.72 (Tick's height as a fraction of Juno's)
# Loads the GLBs at runtime (no import step), so the models folder stays untouched.

const FOV := 24.0
const WALK_FRAMES := 5

var yaw_fix := -90.0
var tick_scale := 0.72  # Tick stands about Juno's chest height

var cam: Camera3D
var pivot: Node3D
var outdir := ""

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--yaw="): yaw_fix = float(arg.substr(6))
		elif arg.begins_with("--tick="): tick_scale = float(arg.substr(7))
	outdir = ProjectSettings.globalize_path("res://").path_join("../previews").simplify_path()
	DirAccess.make_dir_recursive_absolute(outdir)
	_setup_stage()
	await _run()
	get_tree().quit()

func _setup_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.62, 0.63)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	pivot = Node3D.new()
	add_child(pivot)
	cam = Camera3D.new()
	cam.fov = FOV
	pivot.add_child(cam)
	# soft key + fill + rim, fixed to the camera rig so every angle is lit the same
	for l in [[Vector3(-35, -30, 0), 0.95, true], [Vector3(-15, 40, 0), 0.4, false], [Vector3(-30, 170, 0), 0.35, false]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_energy = l[1]
		d.shadow_enabled = l[2]
		d.shadow_blur = 3.0
		pivot.add_child(d)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.2, 0.2, 0.22)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.shadow_to_opacity = true
	pm.material = fm
	floor.mesh = pm
	add_child(floor)

func _load(name: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var path := ProjectSettings.globalize_path("res://").path_join("../models/%s.glb" % name).simplify_path()
	if doc.append_from_file(path, state) != OK:
		push_error("could not load " + path)
		return null
	return doc.generate_scene(state)

func _find(n: Node, cls: String) -> Array:
	var out := []
	if n.is_class(cls): out.append(n)
	for c in n.get_children(): out.append_array(_find(c, cls))
	return out

func _facts(name: String, model: Node3D) -> void:
	var ap: AnimationPlayer = _find(model, "AnimationPlayer")[0]
	var tris := 0
	var meshes := _find(model, "MeshInstance3D")
	for mi in meshes:
		for s in mi.mesh.get_surface_count():
			var arr = mi.mesh.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			tris += (idx.size() if idx != null else arr[Mesh.ARRAY_VERTEX].size()) / 3
	var aabb: AABB = meshes[0].get_aabb()
	var lens = Array(ap.get_animation_list()).map(func(a): return "%s(%.2fs)" % [a, ap.get_animation(a).length])
	print("MODEL %s  tris=%d  bbox=%s  anims=%s" % [name, tris, aabb.size, lens])

func _run() -> void:
	var juno := _load("juno")
	var tick := _load("tick")
	for m in [[juno, "juno"], [tick, "tick"]]:
		add_child(m[0])
		_facts(m[1], m[0])
		m[0].rotation_degrees.y = yaw_fix
		var ap: AnimationPlayer = _find(m[0], "AnimationPlayer")[0]
		ap.play("idle")
		ap.seek(0.0, true)
		ap.pause()
	tick.scale = Vector3.ONE * tick_scale
	juno.position.x = -0.32
	tick.position.x = 0.32
	await _frames(3)
	# --- lineup
	for v in [["front", 0.0], ["side", 90.0], ["back", 180.0]]:
		# side view: stand them apart along the camera's horizontal axis so they don't overlap
		var side: bool = v[0] == "side"
		juno.position = Vector3(0, 0, 0.3) if side else Vector3(-0.3, 0, 0)
		tick.position = Vector3(0, 0, -0.3) if side else Vector3(0.3, 0, 0)
		_place_cam(v[1], Vector3(0, 0.5, 0), 1.0, 1.3)
		await _frames(3)
		await _shot("lineup_" + v[0])
	# --- walk strips, one character at a time
	for m in [[juno, "juno", tick], [tick, "tick", juno]]:
		var node: Node3D = m[0]
		m[2].visible = false
		node.position = Vector3.ZERO
		var h := node.scale.y
		var ap: AnimationPlayer = _find(node, "AnimationPlayer")[0]
		var skel: Skeleton3D = _find(node, "Skeleton3D")[0]
		ap.play("walk")
		var length := ap.get_animation("walk").length
		var imgs := []
		for i in WALK_FRAMES:
			ap.seek(length * i / WALK_FRAMES, true)
			ap.pause()
			await _frames(1)
			var hip := _root_pos(skel)
			_place_cam(80.0, Vector3(hip.x, h * 0.5, hip.z), h, 1.45)
			await _frames(3)
			imgs.append(get_viewport().get_texture().get_image())
		_strip(imgs, outdir.path_join("%s_walk.png" % m[1]))
		print("WALK %s  %d frames across %.2fs" % [m[1], WALK_FRAMES, length])
		m[2].visible = true

# frame a subject of height h centred at c; `pad` widens the shot
func _place_cam(deg: float, c: Vector3, h: float, pad: float) -> void:
	pivot.position = Vector3(c.x, 0, c.z)
	pivot.rotation_degrees.y = deg
	var dist := h / (2.0 * tan(deg_to_rad(FOV * 0.5))) * pad
	cam.position = Vector3(0, c.y + h * 0.05, dist)
	cam.look_at(pivot.global_transform * Vector3(0, c.y, 0), Vector3.UP)

func _frames(n: int) -> void:
	for i in n: await RenderingServer.frame_post_draw

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(outdir.path_join(name + ".png"))

# crop the middle of each frame and lay them side by side into one 1600x900 strip
func _strip(imgs: Array, path: String) -> void:
	var w: int = imgs[0].get_width()
	var h: int = imgs[0].get_height()
	var cw := w / imgs.size()
	var strip := Image.create(w, h, false, imgs[0].get_format())
	for i in imgs.size():
		strip.blit_rect(imgs[i], Rect2i((w - cw) / 2, 0, cw, h), Vector2i(cw * i, 0))
	strip.save_png(path)

# where the character currently stands (walk clips can carry root motion)
func _root_pos(skel: Skeleton3D) -> Vector3:
	var hips := 0
	for i in skel.get_bone_count():
		var bn := skel.get_bone_name(i).to_lower()
		if "hip" in bn or "pelvis" in bn:
			hips = i
			break
	return skel.global_transform * skel.get_bone_global_pose(hips).origin
