extends SceneTree
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var imgs := []
	for p in args.slice(1): imgs.append(Image.load_from_file(p))
	var w: int = imgs[0].get_width(); var h: int = imgs[0].get_height()
	var m := Image.create(w, h * imgs.size(), false, Image.FORMAT_RGBA8)
	for i in imgs.size():
		imgs[i].convert(Image.FORMAT_RGBA8)
		m.blit_rect(imgs[i], Rect2i(0,0,w,h), Vector2i(0, h*i))
	m.resize(w*3/4, h*imgs.size()*3/4)
	m.save_png(out)
	quit()
