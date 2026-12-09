extends SceneTree
## Renders Juno and Tick in each gameplay pose (after root-motion stripping)
## into shots/views/poses.png, to check the clips read well.
const CharLoader := preload("res://scripts/character.gd")
func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(300, 360)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.2, 0.22, 0.3)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.8)
	var we := WorldEnvironment.new(); we.environment = e; vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); vp.add_child(sun)
	var cam := Camera3D.new(); vp.add_child(cam); cam.current = true
	cam.position = Vector3(2.2, 1.3, 2.6); cam.look_at(Vector3(0, 0.8, 0))
	var holder := Node3D.new(); vp.add_child(holder)
	var c := CharLoader.load_character("res://models/juno.glb", 1.6, holder)
	var ap: AnimationPlayer = c["anim"]
	var poses := [["idle", 1.0], ["walk", 0.6], ["run", 0.3], ["run", 0.9], ["jump", 0.2], ["jump", 0.4], ["lift_heavy", 5.0], ["lift_heavy", 5.4], ["victory_celebration", 1.5], ["scared_01", 1.5]]
	var sheet := Image.create(300 * 5, 360 * 2, false, Image.FORMAT_RGBA8)
	for i in poses.size():
		ap.play(poses[i][0]); ap.seek(poses[i][1], true); ap.pause()
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(im, Rect2i(0, 0, 300, 360), Vector2i((i % 5) * 300, (i / 5) * 360))
	print("speeds walk %.2f run %.2f" % [c["walk_speed"], c["run_speed"]])
	sheet.save_png("res://shots/views/poses.png")
	quit()
