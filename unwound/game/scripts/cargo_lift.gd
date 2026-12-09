extends "res://scripts/machine.gd"
## Cargo lift up to the loading dock. It climbs slowly: a normal wind runs out
## before the top (jump off at the last moment), a Perfect wind carries Juno
## all the way up.

const TOP := 3.0
const RISE_TIME := 8.5       # seconds to climb the whole way
const DESCEND_SPEED := 0.9
const HOLD_TIME := 0.5       # pause before it sinks back

var deck: AnimatableBody3D
var gear: Node3D
var lift_y := 0.0
var _hold := 0.0
var whir: AudioStreamPlayer3D


func _init() -> void:
	display_name = "Cargo Lift"
	flood_radius = 6.5
	flood_slot = 1
	ring_height = 2.7
	run_scale = 1.0


func _build_visual() -> void:
	var iron := toon(Color(0.32, 0.33, 0.36))
	var wood := toon(Color(0.62, 0.4, 0.22))
	var brass := toon(Color(0.86, 0.64, 0.28))
	var red := toon(Color(0.75, 0.22, 0.18))
	for p in [Vector2(-1.25, -1.25), Vector2(1.25, -1.25), Vector2(1.25, 1.25)]:
		B.cyl(visual, 0.09, 4.6, Vector3(p.x, 2.3, p.y), iron, true)
	B.box(visual, Vector3(0.18, 0.18, 2.7), Vector3(1.25, 4.6, 0), iron, false)
	gear = B.cyl(visual, 0.55, 0.15, Vector3(1.25, 4.6, 0), brass)
	gear.rotation_degrees.z = 90
	gear.name = "Gear"
	deck = AnimatableBody3D.new()
	deck.name = "Deck"
	deck.sync_to_physics = true
	deck.collision_layer = B.LAYER_WORLD
	deck.collision_mask = 0
	visual.add_child(deck)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.2, 0.3, 2.2)
	cs.shape = sh
	cs.position.y = -0.15
	deck.add_child(cs)
	B.box(deck, Vector3(2.2, 0.3, 2.2), Vector3(0, -0.15, 0), wood, false)
	for s in [-1, 1]:
		B.box(deck, Vector3(2.2, 0.06, 0.08), Vector3(0, 0.03, s * 1.05), iron, false)
	# the crank post Juno winds, and a railing on the open side
	B.cyl(deck, 0.12, 0.5, Vector3(0.8, 0.25, -0.8), iron)
	B.cyl(deck, 0.17, 0.12, Vector3(0.8, 0.5, -0.8), brass)
	B.box(deck, Vector3(0.06, 0.06, 1.8), Vector3(1.05, 0.95, 0.1), red, false)
	B.cyl(deck, 0.04, 0.95, Vector3(1.05, 0.47, 1.0), red)
	B.label3d(deck, "LIFT", Vector3(1.12, 0.7, 0.2), 32, Color(0.9, 0.85, 0.75)).rotation_degrees.y = 90
	# a crate riding on the deck: hop on it for extra height
	var crate := B.box(deck, Vector3(0.75, 0.7, 0.75), Vector3(-0.62, 0.35, 0.62), toon(Color(0.6, 0.42, 0.24)))
	crate.name = "DeckCrate"
	# the hoist cable
	B.box(visual, Vector3(0.05, 4.6, 0.05), Vector3(1.25, 2.3, 0.0), iron, false).name = "Cable"


func _ready() -> void:
	super()
	if deck == null:
		deck = visual.find_child("Deck") as AnimatableBody3D
		gear = visual.find_child("Gear") as Node3D


func key_point() -> Vector3:
	return deck.global_transform * Vector3(0.8, 0, -0.8)


func deck_center() -> Vector3:
	return deck.global_position


func flood_center() -> Vector3:
	return deck.global_position + Vector3(0, 1.0, 0)


func ring_anchor() -> Vector3:
	return deck.global_position + Vector3(0, ring_height, 0)


func _machine_physics(delta: float) -> void:
	var moving := false
	if state == "running":
		var ny := move_toward(lift_y, TOP, TOP / RISE_TIME * delta)
		moving = ny != lift_y
		lift_y = ny
		_hold = HOLD_TIME
	else:
		_hold -= delta
		if _hold <= 0.0:
			var ny := move_toward(lift_y, 0.0, DESCEND_SPEED * delta)
			moving = ny != lift_y
			lift_y = ny
	deck.position.y = lift_y
	if moving:
		gear.rotation.x += delta * 3.0
	if sfx:
		if whir == null:
			whir = sfx.loop_3d("whir", deck, -12.0)
		if moving and not whir.playing:
			whir.play()
		elif not moving and whir.playing:
			whir.stop()


func key_mount() -> Vector3:
	return deck.global_transform * Vector3(0.8, 0.5, -0.8)


func key_axis() -> Vector3:
	return deck.global_transform.basis * Vector3(-1, 0, 1).normalized()
