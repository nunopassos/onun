extends SceneTree
## Measures Juno's movement feel: time to run speed, stopping time, turn time,
## jump height, and that she can hop onto a 1 m crate.
## Run: Godot --headless --path . --fixed-fps 60 -s tests/feel_test.gd

const B := preload("res://scripts/build.gd")
const PlayerScript := preload("res://scripts/player.gd")

var p: CharacterBody3D
var rig: Node3D
var fails := 0


class FakeRig extends Node3D:
	var yaw := 0.0


func _initialize() -> void:
	var world := Node3D.new()
	root.add_child(world)
	B.box(world, Vector3(80, 1, 80), Vector3(0, -0.5, 0), B.toon(Color.WHITE))
	B.box(world, Vector3(2, 1.0, 2), Vector3(0, 0.5, -12), B.toon(Color.WHITE))
	rig = FakeRig.new()
	world.add_child(rig)
	p = PlayerScript.new()
	p.ai = true
	p.rig = rig
	world.add_child(p)
	_run()


func _step(n := 1) -> void:
	for i in n:
		await physics_frame


func _check(what: String, ok: bool, detail: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what + ": " + detail)
	if not ok:
		fails += 1


func _run() -> void:
	await process_frame
	p.teleport(Vector3(0, 0.05, 0))
	await _step(20)
	# accelerate north
	var t := 0.0
	p.ai_dir = Vector3(0, 0, -1)
	while Vector2(p.velocity.x, p.velocity.z).length() < 4.95 and t < 1.0:
		await _step()
		t += 1.0 / 60.0
	_check("0 -> run speed", t <= 0.12, "%.3f s" % t)
	await _step(30)
	# stop
	p.ai_dir = Vector3.ZERO
	t = 0.0
	while Vector2(p.velocity.x, p.velocity.z).length() > 0.05 and t < 1.0:
		await _step()
		t += 1.0 / 60.0
	_check("run speed -> stop", t <= 0.1, "%.3f s" % t)
	# about-turn: facing south from north
	p.ai_dir = Vector3(0, 0, 1)
	t = 0.0
	while absf(angle_difference(p.visual.rotation.y, 0.0)) > 0.05 and t < 1.0:
		await _step()
		t += 1.0 / 60.0
	_check("180 degree turn", t <= 0.15, "%.3f s" % t)
	p.ai_dir = Vector3.ZERO
	await _step(30)
	# sprint
	p.ai_dir = Vector3(1, 0, 0)
	p.ai_sprint = true
	await _step(30)
	var sp := Vector2(p.velocity.x, p.velocity.z).length()
	_check("sprint speed", absf(sp - 8.0) < 0.1, "%.2f m/s" % sp)
	p.ai_sprint = false
	p.ai_dir = Vector3.ZERO
	await _step(30)
	# jump height
	var y0 := p.global_position.y
	var top := y0
	p.ai_jump = true
	for i in 90:
		await _step()
		top = maxf(top, p.global_position.y)
	_check("jump height", absf(top - y0 - 1.15) < 0.1, "%.2f m" % (top - y0))
	# jump buffering: press jump just before landing
	p.ai_jump = true
	await _step()
	while p.velocity.y > -1.0:
		await _step()
	while p.global_position.y > y0 + 0.25:
		await _step()
	p.ai_jump = true   # pressed ~0.1 s before touching down
	var buffered := false
	for i in 20:
		await _step()
		if p.velocity.y > 3.0:
			buffered = true
			break
	_check("jump buffering", buffered, "jump pressed before landing fires on touchdown")
	await _step(90)
	# coyote time: run off the crate edge and jump a few frames late
	p.teleport(Vector3(0, 1.05, -12))
	await _step(10)
	p.ai_dir = Vector3(0, 0, -1)
	while p.is_on_floor():
		await _step()
	await _step(4)
	p.ai_jump = true
	await _step(2)
	_check("coyote time", p.velocity.y > 3.0, "jumped 4 frames after leaving the edge")
	p.ai_dir = Vector3.ZERO
	await _step(90)
	# hop onto the 1 m crate
	p.teleport(Vector3(0, 0.05, -8))
	await _step(10)
	p.ai_dir = Vector3(0, 0, -1)
	await _step(12)
	p.ai_jump = true
	await _step(40)
	p.ai_dir = Vector3.ZERO
	await _step(30)
	_check("hop onto a 1 m crate", p.global_position.y > 0.95, "standing at y %.2f" % p.global_position.y)
	print("FEEL TEST " + ("OK" if fails == 0 else "FAILED (%d)" % fails))
	quit(0 if fails == 0 else 1)
