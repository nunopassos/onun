extends SceneTree
# Renders each prop from +X, +Z, -X, -Z (camera placed on that axis looking at origin).
var names := ["diner","water_tower","lamp_robot","persistence","depot","lift","crane","drone","waitress","car","cactus","crates","billboard","juno","tick"]
func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(320, 320)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.25, 0.27, 0.3)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.7)
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.current = true
	DirAccess.make_dir_recursive_absolute("res://shots/views")
	for n in names:
		var s: Node3D = load("res://models/%s.glb" % n).instantiate()
		vp.add_child(s)
		var img := Image.create(1280, 320, false, Image.FORMAT_RGBA8)
		var dirs := [Vector3(1,0,0), Vector3(0,0,1), Vector3(-1,0,0), Vector3(0,0,-1)]
		for i in 4:
			var d: Vector3 = dirs[i]
			cam.fov = 40.0; cam.position = d * 1.75 + Vector3(0, 0.75, 0)
			cam.look_at(Vector3(0, 0.4, 0))
			for k in 4: await process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			img.blit_rect(im, Rect2i(0,0,320,320), Vector2i(320*i, 0))
		img.save_png("res://shots/views/%s.png" % n)
		s.queue_free()
		await process_frame
	quit()
