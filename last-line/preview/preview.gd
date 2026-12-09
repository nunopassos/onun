extends Node3D
# Renders review shots of the character GLBs in ../models.
# Run windowed:  Godot --path last-line/preview            (all characters)
#                Godot --path last-line/preview -- --only=juno --yaw=90
# Loads the GLBs at runtime (no import step), so the models folder stays untouched.

const MODELS := ["juno", "tick"]
const VIEWS := [["front", 0.0], ["threequarter", 45.0], ["side", 90.0], ["back", 180.0]]
const CAM_DIST := 3.4
const FOV := 26.0

var yaw_fix := -90.0  # extra turn so the character's face points at the "front" camera
var only := ""

var cam: Camera3D
var pivot: Node3D

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--yaw="): yaw_fix = float(arg.substr(6))
		elif arg.begins_with("--only="): only = arg.substr(7)
	_setup_stage()
	await _run()
	get_tree().quit()

func _setup_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.86, 0.86, 0.87)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# soft key + fill + rim, all fixed to the camera rig so every angle is lit the same
	pivot = Node3D.new()
	add_child(pivot)
	cam = Camera3D.new()
	cam.fov = FOV
	pivot.add_child(cam)
	for l in [[Vector3(-35, -30, 0), 0.9, true], [Vector3(-15, 40, 0), 0.45, false], [Vector3(-30, 170, 0), 0.35, false]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_energy = l[1]
		d.shadow_enabled = l[2]
		d.shadow_blur = 2.5
		pivot.add_child(d)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.25, 0.25, 0.3)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.shadow_to_opacity = true
	pm.material = fm
	floor.mesh = pm
	add_child(floor)

func _load(name: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var path := ProjectSettings.globalize_path("res://").path_join("../models/%s.glb" % name).simplify_path()
	var err := doc.append_from_file(path, state)
	if err != OK:
		push_error("could not load " + path)
		return null
	return doc.generate_scene(state)

func _find(n: Node, cls: String) -> Array:
	var out := []
	if n.is_class(cls): out.append(n)
	for c in n.get_children(): out.append_array(_find(c, cls))
	return out

func _run() -> void:
	var outdir := ProjectSettings.globalize_path("res://").path_join("../previews").simplify_path()
	DirAccess.make_dir_recursive_absolute(outdir)
	for m in MODELS:
		if only != "" and m != only: continue
		var model := _load(m)
		if model == null: continue
		add_child(model)
		model.rotation_degrees.y = yaw_fix
		var ap: AnimationPlayer = _find(model, "AnimationPlayer")[0]
		var skel: Skeleton3D = _find(model, "Skeleton3D")[0]
		var meshes := _find(model, "MeshInstance3D")
		# --- facts for the report
		var tris := 0
		for mi in meshes:
			for s in mi.mesh.get_surface_count():
				var arr = mi.mesh.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				tris += (idx.size() if idx != null else arr[Mesh.ARRAY_VERTEX].size()) / 3
		ap.play("idle")
		ap.seek(0.0, true)
		await _frames(2)
		var top := _bone_extent(skel)
		var aabb: AABB = meshes[0].get_aabb()
		print("MODEL %s  anims=%s  tris=%d  mesh_height=%.3f  (bbox %s)  idle_top_bone=%.3f" % [m, ap.get_animation_list(), tris, aabb.size.y, aabb.size, top])
		# --- idle shots
		var center_y := aabb.size.y * 0.5 + aabb.position.y
		var shots := []
		for v in VIEWS:
			_place_cam(v[1], center_y, aabb.size.y)
			await _frames(3)
			shots.append(await _shot(outdir, "%s_%s" % [m, v[0]]))
		# --- walk: pick the frame where the feet are furthest apart
		var walk_t := _widest_stride(ap, skel)
		ap.play("walk")
		ap.seek(walk_t, true)
		ap.pause()
		_place_cam(60.0, center_y, aabb.size.y)
		var hip := _root_xz(skel)
		pivot.position = Vector3(hip.x, 0, hip.z)
		cam.look_at(pivot.global_transform * Vector3(0, center_y, 0), Vector3.UP)
		await _frames(3)
		shots.append(await _shot(outdir, "%s_walk" % m))
		print("MODEL %s  walk frame t=%.2fs of %.2fs" % [m, walk_t, ap.get_animation("walk").length])
		pivot.position = Vector3.ZERO
		_sheet(shots, outdir.path_join("%s_sheet.png" % m))
		model.queue_free()
		await _frames(2)

func _place_cam(deg: float, cy: float, h: float) -> void:
	pivot.rotation_degrees.y = deg
	var dist := h / (2.0 * tan(deg_to_rad(FOV * 0.5))) * 1.25
	cam.position = Vector3(0, cy + h * 0.05, dist)
	cam.look_at(pivot.global_transform * Vector3(0, cy, 0) , Vector3.UP)

func _bone_extent(skel: Skeleton3D) -> float:
	var top := -INF
	for i in skel.get_bone_count():
		top = max(top, (skel.global_transform * skel.get_bone_global_pose(i)).origin.y)
	return top

func _widest_stride(ap: AnimationPlayer, skel: Skeleton3D) -> float:
	var feet := []
	for i in skel.get_bone_count():
		var bn := skel.get_bone_name(i).to_lower()
		if ("foot" in bn or "ankle" in bn) and not ("end" in bn or "toe" in bn): feet.append(i)
	var len := ap.get_animation("walk").length
	if feet.size() < 2:
		print("  (no foot bones found: %s) using t=len/4" % [range(skel.get_bone_count()).map(func(i): return skel.get_bone_name(i))])
		return len * 0.25
	ap.play("walk")
	var best := 0.0
	var best_t := 0.0
	var t := 0.0
	while t < len:
		ap.seek(t, true)
		var a := skel.get_bone_global_pose(feet[0]).origin
		var b := skel.get_bone_global_pose(feet[1]).origin
		var d := Vector2(a.x - b.x, a.z - b.z).length()
		if d > best:
			best = d
			best_t = t
		t += 0.02
	return best_t

func _frames(n: int) -> void:
	for i in n: await RenderingServer.frame_post_draw

func _shot(dir: String, name: String) -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name + ".png"))
	return img

func _sheet(imgs: Array, path: String) -> void:
	var w: int = imgs[0].get_width()
	var h: int = imgs[0].get_height()
	var sheet := Image.create(w * imgs.size(), h, false, imgs[0].get_format())
	for i in imgs.size():
		sheet.blit_rect(imgs[i], Rect2i(0, 0, w, h), Vector2i(w * i, 0))
	sheet.resize(sheet.get_width() / 2, h / 2, Image.INTERPOLATE_LANCZOS)
	sheet.save_png(path)

# where the character currently stands (walk clips can carry root motion)
func _root_xz(skel: Skeleton3D) -> Vector3:
	var hips := 0
	for i in skel.get_bone_count():
		if skel.get_bone_parent(i) == -1 or "hip" in skel.get_bone_name(i).to_lower() or "pelvis" in skel.get_bone_name(i).to_lower():
			hips = i
			if "hip" in skel.get_bone_name(i).to_lower() or "pelvis" in skel.get_bone_name(i).to_lower(): break
	return skel.global_transform * skel.get_bone_global_pose(hips).origin
