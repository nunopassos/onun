extends SceneTree
func _aabb(n: Node, xf: Transform3D, acc: Array) -> void:
	var t := xf
	if n is Node3D: t = xf * (n as Node3D).transform
	if n is MeshInstance3D:
		var a: AABB = t * (n as MeshInstance3D).get_aabb()
		acc[0] = a if acc[0] == null else acc[0].merge(a)
		acc[1] += (n as MeshInstance3D).mesh.get_surface_count()
	for c in n.get_children(): _aabb(c, t, acc)
func _init() -> void:
	for n in ["juno","tick","diner","water_tower","lamp_robot","persistence","depot","lift","crane","drone","waitress","car","cactus","crates","billboard"]:
		var s: Node = load("res://models/%s.glb" % n).instantiate()
		var acc := [null, 0]
		_aabb(s, Transform3D(), acc)
		var ap: AnimationPlayer = s.find_child("AnimationPlayer", true, false)
		var anims := []
		if ap:
			for a in ap.get_animation_list(): anims.append("%s(%.2f)" % [a, ap.get_animation(a).length])
		print(n, " aabb=", acc[0], " surf=", acc[1], " ", anims)
		s.free()
	quit()
