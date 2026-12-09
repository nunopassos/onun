extends "res://scripts/machine.gd"
## Dock crane. Wound, it swings its plank over the rail cutting; when it runs
## down the plank swings back. Its control lever is at the far end of the dock,
## so Juno has to run (sprint!) to cross in time.

const SWING_SPEED := deg_to_rad(110.0)
const PLANK_OFFSET := Vector3(3.0, -0.15, -3.2)  # plank centre from the pivot when it bridges the gap
const PLANK_SIZE := Vector3(1.6, 0.3, 6.6)
const SCALE := 6.5          # crane model: metres per model unit
const BASE_Z := 0.14        # model's base centre (model units)
const HOOK_Y := 0.38        # model's hook height (model units)
const KEY_Y := 0.72         # Juno's hand height in the crank pose

@export var lever_offset := Vector3(7.2, 0.0, 4.4)

var arm: Node3D
var plank: AnimatableBody3D
var lever_handle: Node3D
var angle := PI * 0.5   # 0 = bridging the gap
var whir: AudioStreamPlayer3D


func _init() -> void:
	display_name = "Crane"
	flood_radius = 9.0
	flood_slot = 2
	ring_height = 2.4
	run_scale = 0.55


func _build_visual() -> void:
	var iron := toon(Color(0.32, 0.33, 0.36))
	var yellow := toon(Color(0.95, 0.72, 0.2))
	var plankc := toon(Color(0.6, 0.38, 0.2))
	var red := toon(Color(0.75, 0.22, 0.18))
	var brass := toon(Color(0.86, 0.64, 0.28))
	B.collider(visual, B.cyl_shape(0.95, 2.4), Vector3(0, 1.2, 0))
	arm = Node3D.new()
	arm.name = "Arm"
	visual.add_child(arm)
	# the crane model: its boom points along -Z, its base centre sits at
	# z = BASE_Z; turn it so the boom reaches over the plank
	var off := Vector3(PLANK_OFFSET.x, 0, PLANK_OFFSET.z)
	var yaw := atan2(-off.x, -off.z)
	var base := Vector3(0, 0, -BASE_Z * SCALE).rotated(Vector3.UP, yaw)
	B.model(arm, "crane", Vector3.ONE * SCALE, base, rad_to_deg(yaw))
	# hoist cables from the hook down to the plank ends
	var hook := off.normalized() * (off.length() - 0.2) + Vector3(0, HOOK_Y * SCALE, 0)
	for s in [-1.0, 1.0]:
		var end := off + Vector3(0, 0.3, s * 2.9)
		var c := B.cyl(arm, 0.025, (end - hook).length(), (hook + end) * 0.5, iron)
		c.look_at_from_position((hook + end) * 0.5, end, Vector3.UP)
		c.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	plank = AnimatableBody3D.new()
	plank.name = "Plank"
	plank.sync_to_physics = true
	plank.collision_layer = B.LAYER_WORLD
	plank.collision_mask = 0
	plank.top_level = true
	visual.add_child(plank)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = PLANK_SIZE
	cs.shape = sh
	plank.add_child(cs)
	B.box(plank, PLANK_SIZE, Vector3.ZERO, plankc, false)
	for s in [-1, 1]:
		B.box(plank, Vector3(0.06, 0.5, PLANK_SIZE.z), Vector3(s * 0.78, 0.4, 0), red, false)
	# control lever at the far end of the dock, with a pipe running to the crane
	var lever := Node3D.new()
	lever.name = "Lever"
	lever.position = lever_offset
	visual.add_child(lever)
	B.box(lever, Vector3(0.7, 1.0, 0.5), Vector3(0, 0.5, 0), yellow, true)
	B.cyl(lever, 0.14, 0.1, Vector3(0, KEY_Y, -0.27), brass).rotation_degrees.x = 90
	lever_handle = B.box(lever, Vector3(0.08, 0.7, 0.08), Vector3(0.2, 1.3, 0), red, false)
	B.label3d(lever, "CRANE", Vector3(0, 0.6, 0.27), 28, Color(0.95, 0.9, 0.8))
	var pipe_len := Vector2(lever_offset.x, lever_offset.z).length()
	var pipe := B.box(visual, Vector3(0.12, 0.12, pipe_len), lever_offset * 0.5 + Vector3(0, 0.06, 0), iron, false)
	pipe.look_at_from_position(pipe.position, lever_offset + Vector3(0, 0.06, 0), Vector3.UP)


func _ready() -> void:
	super()
	if arm == null:
		arm = visual.find_child("Arm") as Node3D
		plank = visual.find_child("Plank") as AnimatableBody3D
	_place_plank()


func key_point() -> Vector3:
	return global_transform * (lever_offset + Vector3(0, 0, -0.35))


func flood_center() -> Vector3:
	return global_position + lever_offset * 0.45 + Vector3(0, 1.0, -0.8)


func ring_anchor() -> Vector3:
	return global_transform * (lever_offset + Vector3(0, ring_height, 0))


func plank_bridging() -> bool:
	return angle < 0.02


func _place_plank() -> void:
	arm.rotation.y = angle
	var b := Basis(Vector3.UP, angle)
	plank.global_transform = Transform3D(b, global_position + b * PLANK_OFFSET)


func _machine_physics(delta: float) -> void:
	var target := 0.0 if state == "running" else PI * 0.5
	var na := move_toward(angle, target, SWING_SPEED * delta)
	var moving := na != angle
	angle = na
	_place_plank()
	if lever_handle:
		lever_handle.rotation.x = lerpf(lever_handle.rotation.x, -0.6 if state == "running" else 0.4, 8.0 * delta)
	if sfx:
		if whir == null:
			whir = sfx.loop_3d("whir", arm, -8.0)
		if moving and not whir.playing:
			whir.play()
		elif not moving and whir.playing:
			whir.stop()


func key_mount() -> Vector3:
	return global_transform * (lever_offset + Vector3(0, KEY_Y, -0.3))


func key_axis() -> Vector3:
	return -global_transform.basis.z
