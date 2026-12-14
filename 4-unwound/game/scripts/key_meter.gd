extends Control
## The wind meter: a big wind-up key. Its ring fills clockwise in ratchet
## clicks. The gold band is the sweet spot ("Perfect wind"), the red band past
## it overwinds the spring and jams the machine.

const SWEET_LO := 0.78
const SWEET_HI := 0.88
const R := 52.0
const C_BG := Color(0.06, 0.07, 0.11, 0.85)
const C_AMBER := Color(1.0, 0.62, 0.18)
const C_GOLD := Color(1.0, 0.86, 0.3)
const C_RED := Color(1.0, 0.25, 0.15)
const C_BRASS := Color(0.78, 0.6, 0.3)

var fill := 0.0
var pop := 0.0
var result := ""       # shown briefly after release
var notches := 20


func click() -> void:
	pop = 1.0


func _process(delta: float) -> void:
	pop = maxf(0.0, pop - delta * 7.0)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5 + Vector2(0, -40)
	var s := 1.0 + pop * 0.06
	var r := R * s
	var a0 := -PI * 0.5
	# key shaft and teeth below the bow
	draw_rect(Rect2(c + Vector2(-8, r + 4), Vector2(16, 86) * s), C_BRASS.darkened(0.25))
	draw_rect(Rect2(c + Vector2(-5, r + 4), Vector2(10, 86) * s), C_BRASS)
	draw_rect(Rect2(c + Vector2(5, r + 58 * s), Vector2(22, 10) * s), C_BRASS)
	draw_rect(Rect2(c + Vector2(5, r + 76 * s), Vector2(16, 10) * s), C_BRASS)
	# bow: dark ring, zones, fill
	draw_circle(c, r + 16, C_BG)
	draw_arc(c, r, 0, TAU, 72, Color(0.2, 0.22, 0.3), 16, true)
	draw_arc(c, r + 13, a0 + SWEET_LO * TAU, a0 + SWEET_HI * TAU, 16, C_GOLD, 7, true)
	draw_arc(c, r + 13, a0 + SWEET_HI * TAU, a0 + TAU, 16, C_RED.darkened(0.15), 7, true)
	var col := C_AMBER
	if fill >= SWEET_HI:
		col = C_RED
	elif fill >= SWEET_LO:
		col = C_GOLD
	if fill > 0.0:
		draw_arc(c, r, a0, a0 + fill * TAU, 72, col, 16, true)
	# ratchet notches
	for i in notches:
		var a := a0 + float(i) / notches * TAU
		var d := Vector2(cos(a), sin(a))
		draw_line(c + d * (r - 8), c + d * (r + 8), Color(0.04, 0.05, 0.08, 0.9), 2.0)
	# pawl: a little tooth riding on the ratchet at the fill point
	var pa := a0 + fill * TAU
	var pd := Vector2(cos(pa), sin(pa))
	draw_circle(c + pd * (r + 13), 5.5, Color(1, 1, 1))
	# hub
	draw_circle(c, r - 14, Color(0.1, 0.11, 0.16, 0.9))
	var font := get_theme_default_font()
	var txt := "%d%%" % int(round(fill * 100.0))
	var tcol := Color(1, 0.95, 0.85)
	if result == "perfect" or (result == "" and fill >= SWEET_LO and fill < SWEET_HI):
		txt = "NOW!" if result == "" else "PERFECT"
		tcol = C_GOLD
	elif result == "jam" or fill >= SWEET_HI:
		txt = "JAM!" if result == "jam" else "TOO FAR"
		tcol = C_RED
	var fs := 20
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	draw_string_outline(font, c + Vector2(-w * 0.5, 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.8))
	draw_string(font, c + Vector2(-w * 0.5, 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tcol)
