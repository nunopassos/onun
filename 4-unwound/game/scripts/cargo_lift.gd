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


const KEY_Y := 0.72          # Juno's hand height in the crank pose
const DECK_FRAC := 0.58      # deck surface height in the lift model's own units


func _build_visual() -> void:
	var iron := toon(Color(0.32, 0.33, 0.36))
	var brass := toon(Color(0.86, 0.64, 0.28))
	deck = AnimatableBody3D.new()
	deck.name = "Deck"
	deck.sync_to_physics = true
	deck.collision_layer = B.LAYER_WORLD
	deck.collision_mask = 0
	visual.add_child(deck)
	var cs := CollisionShape3D.new()
	cs.shape = B.box_shape(Vector3(2.2, 0.3, 2.5))
	cs.position.y = -0.15
	deck.add_child(cs)
	# the lift model rides with the deck: its tall base rises out of the
	# ground (stretched so the base touches down when the deck is at the top)
	var a := B.model_aabb("lift")
	var sy := TOP / DECK_FRAC
	var sxz := Vector2(2.2 / a.size.x, 2.5 / a.size.z)
	B.model(deck, "lift", Vector3(sxz.x, sy, sxz.y), Vector3(0, -DECK_FRAC * sy, 0))
	gear = Node3D.new()   # the model has its own winch wheel; nothing extra to spin
	gear.name = "Gear"
	deck.add_child(gear)
	# the crank post Juno winds
	B.cyl(deck, 0.09, KEY_Y, Vector3(0.8, KEY_Y * 0.5, -0.8), iron)
	B.cyl(deck, 0.15, 0.12, Vector3(0.8, KEY_Y, -0.8), brass)
	# a crate riding on the deck: hop on it for extra height
	var crate := B.model_box(deck, "crates", Vector3(0.75, 0.7, 0.75), Vector3(-0.62, 0, 0.62), 10.0)
	crate.name = "DeckCrate"
	var ccs := CollisionShape3D.new()
	ccs.shape = B.box_shape(Vector3(0.75, 0.7, 0.75))
	ccs.position = Vector3(-0.62, 0.35, 0.62)
	deck.add_child(ccs)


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
	return deck.global_transform * Vector3(0.8, KEY_Y, -0.8)


func key_axis() -> Vector3:
	return deck.global_transform.basis * Vector3(-1, 0, 1).normalized()
