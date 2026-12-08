extends Control
## The survey map: ink on cream paper. Places appear as Lumen scans them.

var main: Node  # main.gd, which owns the game state

const WORLD_X := Vector2(-48.0, 14.0)
const WORLD_Z := Vector2(-72.0, 10.0)
const PAPER := Color(0.96, 0.92, 0.8)
const INK := Color(0.22, 0.16, 0.1)
const FILL := Color(0.86, 0.78, 0.6)
const FOG := Color(0.88, 0.84, 0.72)
const AMBER := Color(0.95, 0.6, 0.2)
const NAMES := ["The Alcove", "The Old Square", "The Archive", "The Glowcap Caves", "The Lighthouse"]
const LABEL_AT := [Vector2(0, 0), Vector2(0, -22), Vector2(-34, -28), Vector2(-34, -56), Vector2(2, -52)]

var paper_rect: Rect2
var scale_px := 1.0


func _to_map(x: float, z: float) -> Vector2:
	return paper_rect.position + Vector2(40, 80) + Vector2((x - WORLD_X.x) * scale_px, (z - WORLD_Z.x) * scale_px)


func _rect(x0: float, x1: float, z0: float, z1: float) -> Rect2:
	var a := _to_map(x0, z0)
	var b := _to_map(x1, z1)
	return Rect2(a, b - a)


func _draw() -> void:
	if main == null:
		return
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	var h: float = min(size.y - 40.0, 680.0)
	var w := h * 0.82
	paper_rect = Rect2((size - Vector2(w, h)) / 2.0, Vector2(w, h))
	scale_px = min((w - 80.0) / (WORLD_X.y - WORLD_X.x), (h - 140.0) / (WORLD_Z.y - WORLD_Z.x))
	draw_rect(paper_rect, PAPER)
	draw_rect(paper_rect.grow(-8), INK, false, 2.0)
	draw_string(font, paper_rect.position + Vector2(0, 48), "The Hollow  -  Survey Map", HORIZONTAL_ALIGNMENT_CENTER, w, 26, INK)

	var revealed: Array = main.scanned_regions
	# Fog over unmapped places first, then the mapped ones on top.
	for f in main.FLOORS:
		if not revealed[f[6]]:
			draw_rect(_rect(f[0], f[1], f[2], f[3]), FOG)
	for r in main.RAMPS:
		if not revealed[r[5]]:
			var rr: Array = r[4]
			draw_rect(_rect(rr[0], rr[1], rr[2], rr[3]), FOG)
	for f in main.FLOORS:
		if revealed[f[6]]:
			var rect := _rect(f[0], f[1], f[2], f[3])
			draw_rect(rect, FILL)
			draw_rect(rect, INK, false, 2.0)
	for r in main.RAMPS:
		if revealed[r[5]]:
			var rr: Array = r[4]
			var rect := _rect(rr[0], rr[1], rr[2], rr[3])
			draw_rect(rect, FILL)
			draw_rect(rect, INK, false, 2.0)
			for i in 4:
				var x := rect.position.x + rect.size.x * (i + 0.5) / 4.0
				draw_line(Vector2(x, rect.position.y + 3), Vector2(x, rect.end.y - 3), INK, 1.0)

	for i in 5:
		var at: Vector2 = LABEL_AT[i]
		var p := _to_map(at.x, at.y)
		if revealed[i]:
			draw_string(font, p - Vector2(80, 0), NAMES[i], HORIZONTAL_ALIGNMENT_CENTER, 160, 15, INK)
		elif i < 4:
			draw_string(font, p - Vector2(20, 0), "?", HORIZONTAL_ALIGNMENT_CENTER, 40, 22, Color(INK, 0.35))

	# Scanned markers: little brass stars.
	for m in main.markers:
		if m["scanned"]:
			var pos: Vector3 = m["node"].global_position
			_star(_to_map(pos.x, pos.z), 7.0, AMBER)

	# The Lighthouse, once the torn page in the Archive shows where it is.
	if main.lighthouse_known or revealed[4]:
		var t := _to_map(main.TOWER_POS.x, main.TOWER_POS.z)
		draw_rect(Rect2(t - Vector2(5, 14), Vector2(10, 18)), INK)
		draw_colored_polygon(PackedVector2Array([t + Vector2(-8, -14), t + Vector2(8, -14), t + Vector2(0, -24)]), INK)
		if not revealed[4]:
			draw_string(font, t + Vector2(-60, 22), "the Lighthouse", HORIZONTAL_ALIGNMENT_CENTER, 120, 14, INK)

	# Lumen, as a little egg with an amber eye.
	var pp: Vector3 = main.player.global_position
	_lumen(_to_map(pp.x, pp.z))

	if main.ended:
		# The distant light that answered, with a dotted path already sketched toward it.
		var start := _to_map(main.BEACON_PAD.x, main.BEACON_PAD.z)
		var goal := Vector2(paper_rect.end.x - 50, paper_rect.position.y + 90)
		var steps := 18
		for i in steps:
			if i % 2 == 0:
				draw_line(start.lerp(goal, float(i) / steps), start.lerp(goal, float(i + 1) / steps), INK, 2.0)
		_star(goal, 12.0, AMBER)
		draw_string(font, goal + Vector2(-170, -6), "someone answered", HORIZONTAL_ALIGNMENT_RIGHT, 150, 15, INK)

	draw_string(font, Vector2(paper_rect.position.x, paper_rect.end.y - 22), "M / Tab: close the map", HORIZONTAL_ALIGNMENT_CENTER, w, 14, Color(INK, 0.6))


func _star(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		var rad := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, color)
	pts.append(pts[0])
	draw_polyline(pts, INK, 1.0)


func _lumen(c: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := i * TAU / 20.0
		pts.append(c + Vector2(cos(a) * 6.0, sin(a) * 8.0 + (2.0 if sin(a) > 0 else 0.0)))
	draw_colored_polygon(pts, Color(0.98, 0.96, 0.9))
	pts.append(pts[0])
	draw_polyline(pts, INK, 1.5)
	draw_circle(c + Vector2(0, -2), 2.5, AMBER)
