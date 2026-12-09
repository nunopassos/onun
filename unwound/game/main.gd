extends Node3D
## Unwound: Brass Junction.
## The whole town is frozen. Juno winds frozen machines with her key: hold E to
## crank, let go in the gold for a Perfect wind. Colour floods back around a
## running machine for a few seconds. The capital's Lamplighter drone patrols
## the square; stay out of its light.
##
## Route: sneak past the drone to the lamp robot by the hotel and wind it (the
## drone goes to look at the light), run round the back of the station to the
## cargo lift and wind it (Perfect wind reaches the top; otherwise jump off near
## the top), wind the crane at the end of the dock, then sprint across the plank
## to the Persistence before it swings back.
##
## Test:  Godot --headless --path . --fixed-fps 60 -- --autoplay
##   Juno plays the whole route by herself and prints AUTOPLAY OK.
## Screenshots (needs a window):  Godot --path . --fixed-fps 60 -- --shots
## Gameplay video:  Godot --path . --write-movie shots/gameplay.avi -- --capture

const B := preload("res://scripts/build.gd")
const PlayerScript := preload("res://scripts/player.gd")
const RigScript := preload("res://scripts/camera_rig.gd")
const TickScript := preload("res://scripts/tick.gd")
const SfxScript := preload("res://scripts/sfx.gd")
const HudScript := preload("res://scripts/hud.gd")

const C_GOLD := Color(1.0, 0.85, 0.3)
const C_AMBER := Color(1.0, 0.68, 0.3)
const C_RED := Color(1.0, 0.35, 0.22)
const C_GREY := Color(0.75, 0.78, 0.85)

const OBJECTIVES := [
	"Sneak past the Lamplighter's light to the frozen lamp robot in the lane behind the wagon.",
	"The drone is distracted! Run round the back of the station to the cargo lift.",
	"Wind the crane at the end of the dock, then sprint across the plank to the Persistence.",
]

@onready var lamp: Node3D = $LampRobot
@onready var lift: Node3D = $CargoLift
@onready var crane: Node3D = $Crane
@onready var drone: Node3D = $Drone
@onready var train: Node3D = $Persistence
@onready var checkpoints: Array = [$Checkpoint0, $Checkpoint1, $Checkpoint2]

var player: CharacterBody3D
var rig: Node3D
var tick: Node3D
var sfx: Node
var hud: CanvasLayer
var machines: Array = []
var winding: Node3D = null
var _wind_latch := false
var checkpoint := 0
var stage := 0
var ended := false
var respawning := false
var caught_count := 0
var falls := 0
var perfects := 0
var jams := 0
var _lamp_hint := false
var _moved := false

# test modes
var autoplay := false
var alt_route := false   # normal (not Perfect) lift wind, jump off near the top
var shots := false
var capture := false
var shot_dir := ""
var ai_wind := false
var route_i := 0
var route_t := 0.0
var _step_started := false
var _cam_override := false
var _sneak_shot_done := false
var _plank_shot_done := false
var _frame_i := 0
var _frame_t := 0.0
var _game_time := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--autoplay":
			autoplay = true
		elif arg == "--autoplay-alt":
			autoplay = true
			alt_route = true
		elif arg == "--shots":
			shots = true
			autoplay = true
			shot_dir = ProjectSettings.globalize_path("res://shots")
		elif arg.begins_with("--shots="):
			shots = true
			autoplay = true
			shot_dir = arg.substr(8)
		elif arg == "--capture":
			capture = true
			autoplay = true
			shot_dir = ProjectSettings.globalize_path("res://shots")
	if shot_dir != "":
		DirAccess.make_dir_recursive_absolute(shot_dir)
	_setup_input()

	sfx = SfxScript.new()
	sfx.name = "Sfx"
	add_child(sfx)
	hud = HudScript.new()
	hud.name = "Hud"
	add_child(hud)
	hud.restart_pressed.connect(_restart)

	machines = [lamp, lift, crane]
	for m in machines:
		m.sfx = sfx
		m.started.connect(_on_machine_started.bind(m))
		m.clicked.connect(_on_click)

	player = PlayerScript.new()
	player.name = "Juno"
	add_child(player)
	player.teleport(checkpoints[0].spawn_point(), PI)
	player.ai = autoplay
	player.footstep.connect(func(sprint: bool) -> void:
		sfx.play_at("step", player.global_position, -8.0 if sprint else -11.0, randf_range(0.85, 1.15)))
	player.jumped.connect(func() -> void: sfx.play_at("jump", player.global_position, -8.0, randf_range(0.95, 1.1)))
	player.landed.connect(func(impact: float) -> void:
		sfx.play_at("land", player.global_position, -6.0 + minf(impact, 10.0) * 0.4, randf_range(0.9, 1.05))
		rig.add_shake(clampf((impact - 4.0) * 0.04, 0.0, 0.25)))

	rig = RigScript.new()
	rig.name = "CameraRig"
	rig.target = player
	rig.auto = autoplay
	add_child(rig)
	player.rig = rig
	rig.yaw = 0.0
	rig.camera.current = true

	tick = TickScript.new()
	tick.name = "Tick"
	tick.player = player
	tick.rig = rig
	add_child(tick)
	tick.snap_to_player()

	drone.player = player
	drone.machines = machines
	drone.sfx = sfx
	drone.caught.connect(_on_caught)
	drone.spotted_changed.connect(hud.set_spotted)

	checkpoints[0].light_up()
	hud.objective.text = OBJECTIVES[0]
	var wind_loop: AudioStreamPlayer = sfx.loop_2d("wind", -15.0)
	wind_loop.play()
	if autoplay:
		hud.hide_controls_soon()
	if shots:
		_overview_shot()


# ---------------------------------------------------------------- input

func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"sprint": [KEY_SHIFT], "jump": [KEY_SPACE], "wind": [KEY_E],
		"cam_left": [KEY_Z], "cam_right": [KEY_C],
		"restart": [KEY_R], "release_mouse": [KEY_ESCAPE], "toggle_help": [KEY_H],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	# gamepad: left stick moves, A jumps, X winds, right bumper sprints
	var axes := {"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0]}
	for action in axes:
		var ja := InputEventJoypadMotion.new()
		ja.axis = axes[action][0]
		ja.axis_value = axes[action][1]
		InputMap.action_add_event(action, ja)
	for pair in [["jump", JOY_BUTTON_A], ["wind", JOY_BUTTON_X], ["sprint", JOY_BUTTON_RIGHT_SHOULDER], ["restart", JOY_BUTTON_BACK]]:
		var jb := InputEventJoypadButton.new()
		jb.button_index = pair[1]
		InputMap.action_add_event(pair[0], jb)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not ended and not autoplay:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("restart"):
		_restart()
	elif event.is_action_pressed("toggle_help"):
		hud.toggle_controls()


func _restart() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


# ---------------------------------------------------------------- frame update

func _physics_process(delta: float) -> void:
	if ended:
		return
	if autoplay:
		_autopilot(delta)
	elif not _moved and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.3:
		_moved = true
		hud.hide_controls_soon()
	_update_winding(delta)
	_update_checkpoints()
	if player.global_position.y < -2.5 and not respawning:
		falls += 1
		if autoplay:
			_fail("Juno fell into the cutting at %s" % str(player.global_position))
			return
		_respawn("Juno tumbles into the cutting...", C_GREY)
	_check_goal()
	_update_prompt()


func _nearest_machine() -> Node3D:
	var best: Node3D = null
	var best_d := 99.0
	var p := player.global_position
	for m in machines:
		var kp: Vector3 = m.key_point()
		if absf(kp.y - p.y) > 1.3:
			continue
		var d := Vector2(kp.x - p.x, kp.z - p.z).length()
		if d < m.wind_range and d < best_d:
			best_d = d
			best = m
	return best


func _update_winding(delta: float) -> void:
	var held := ai_wind if autoplay else Input.is_action_pressed("wind")
	if not held:
		_wind_latch = false
	if winding == null:
		if not held or _wind_latch or respawning:
			return
		var m := _nearest_machine()
		if m == null or not m.can_wind() or not player.is_on_floor():
			return
		winding = m
		m.begin_wind()
		player.locked = true
		player.velocity = Vector3(0, player.velocity.y, 0)
		player.set_crank_pose(true, m.key_grip(), m.key_axis())
		hud.set_meter(0.0, true)
		return
	if not _cam_override:
		# frame the crank: swing the camera round to look past Juno at the key,
		# from the open side of the machine (the key's axis points away from it)
		var ax: Vector3 = winding.key_axis()
		var want_yaw := atan2(ax.x, ax.z) + 0.55
		rig.yaw = lerp_angle(rig.yaw, want_yaw, 1.0 - exp(-4.0 * delta))
		rig.pitch = lerpf(rig.pitch, -0.32, 1.0 - exp(-4.0 * delta))
	if held and winding.state == "cranking":
		if winding.crank(delta):
			_end_wind("jam")
		else:
			hud.set_meter(winding.fill, true)
	else:
		_end_wind(winding.release())


func _end_wind(result: String) -> void:
	var m := winding
	winding = null
	_wind_latch = true
	player.locked = false
	player.set_crank_pose(false)
	hud.set_meter(m.fill if m else 0.0, false, result if result != "" else "ok")
	match result:
		"perfect":
			perfects += 1
			hud.show_toast("Perfect wind!  +3 s", C_GOLD, 1.8)
			hud.gold_flash()
			rig.add_shake(0.35)
			tick.greet()
		"ok":
			hud.show_toast("Wound: %.1f s" % m.t, C_AMBER, 1.2)
		"jam":
			jams += 1
			hud.show_toast("Overwound!  Jammed", C_RED, 1.8)
			rig.add_shake(0.55)
		"fizzle":
			hud.show_toast("Not enough wind", C_GREY, 1.0)


func _on_click(fill: float) -> void:
	rig.add_shake(0.14 + fill * 0.12)
	hud.meter_click()
	player.crank_click()


func _on_machine_started(_perfect: bool, m: Node3D) -> void:
	# winding is noisy: the Lamplighter turns to look
	drone.hear(m.flood_center())
	if m == lamp:
		if stage < 1:
			stage = 1
			hud.objective.text = OBJECTIVES[1]
		if not _lamp_hint:
			_lamp_hint = true
			hud.say("Lamp Robot: \"Bright lights draw that Lamplighter like a moth, kid. Go! The lift's round the back of the station.\"", 6.0)


func _update_checkpoints() -> void:
	var p := player.global_position
	for cp in checkpoints:
		if cp.index <= checkpoint:
			continue
		var d := Vector2(cp.global_position.x - p.x, cp.global_position.z - p.z).length()
		if d < cp.radius and absf(cp.global_position.y - p.y) < 1.5:
			checkpoint = cp.index
			cp.light_up()
			sfx.play("checkpoint", -4.0)
			hud.show_toast("Checkpoint", Color(0.95, 0.85, 0.6), 1.2)
			if checkpoint == 2:
				stage = 2
				hud.objective.text = OBJECTIVES[2]


func _update_prompt() -> void:
	if respawning:
		hud.prompt.text = ""
		return
	if winding:
		hud.prompt.text = "Let go of E in the gold!"
		return
	var m := _nearest_machine()
	if m == null:
		hud.prompt.text = ""
	elif m.state == "jammed":
		hud.prompt.text = "%s is jammed... %.1f s" % [m.display_name, maxf(m.jam_t, 0.0)]
	elif m.state == "running":
		hud.prompt.text = ""
	elif not player.is_on_floor():
		hud.prompt.text = ""
	else:
		hud.prompt.text = "Hold E to wind the %s" % m.display_name


func _on_caught() -> void:
	if respawning or ended:
		return
	caught_count += 1
	sfx.play("alarm", -4.0)
	if autoplay:
		_fail("the Lamplighter caught Juno at %s" % str(player.global_position))
		return
	player.play_scared()
	_respawn("Caught by the Lamplighter!", C_RED, 0.9)


func _respawn(msg: String, color: Color, linger := 0.0) -> void:
	respawning = true
	if winding:
		winding.cancel_wind()
		winding = null
		player.set_crank_pose(false)
	player.locked = true
	hud.show_toast(msg, color, 1.6)
	if linger > 0.0:
		await get_tree().create_timer(linger).timeout
	var tw := create_tween()
	tw.tween_property(hud.fade_rect, "color:a", 1.0, 0.35)
	await tw.finished
	player.teleport(checkpoints[checkpoint].spawn_point(), checkpoints[checkpoint].rotation.y)
	rig.yaw = checkpoints[checkpoint].rotation.y + PI
	player.clear_pose()
	tick.snap_to_player()
	drone.after_catch()
	await get_tree().create_timer(0.25).timeout
	player.locked = false
	respawning = false
	var tw2 := create_tween()
	tw2.tween_property(hud.fade_rect, "color:a", 0.0, 0.4)


func _check_goal() -> void:
	var p := player.global_position
	var cab: Vector3 = train.global_position
	if p.y > 2.5 and p.z < cab.z + 2.25 and absf(p.x - cab.x) < 3.4:
		_win()


func _win() -> void:
	ended = true
	player.locked = true
	drone.enabled = false
	# Juno and Tick hop onto the back of the Persistence and celebrate as it leaves
	player.set_physics_process(false)
	tick.set_physics_process(false)
	player.reparent(train)
	tick.reparent(train)
	player.position = train.ride_point()
	tick.position = train.ride_point() + Vector3(0.0, 0, 0.75)
	player.visual.rotation.y = 0.0
	tick.rotation.y = -0.5
	player.reset_physics_interpolation()
	tick.reset_physics_interpolation()
	player.play_victory()
	tick.greet()
	train.depart()
	hud.prompt.text = ""
	hud.objective.text = ""
	rig.arm_length = 9.0
	rig.pitch = -0.3
	hud.show_end("The Persistence pulls out of Brass Junction.\nPerfect winds: %d     Times caught: %d" % [perfects, caught_count])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("Juno reached the Persistence after %.1f s (perfect winds %d, jams %d, caught %d, falls %d)" % [Time.get_ticks_msec() / 1000.0 if not autoplay else _game_time, perfects, jams, caught_count, falls])
	if autoplay:
		await get_tree().create_timer(1.2).timeout
		if shots:
			var pp := player.global_position
			await _free_cam_shot("8_ending", pp + Vector3(3.5, 1.4, 6.5), pp + Vector3(-2.2, 1.4, 0), 0.0)
		if perfects < (1 if alt_route else 2):
			_fail("expected Perfect winds on the lamp robot and the lift, got %d" % perfects)
			return
		if jams < 1:
			_fail("expected the crane overwind test to jam it")
			return
		print("AUTOPLAY OK")
		_quit(0)


# ---------------------------------------------------------------- autoplay test

# Each step: [kind, args...]
#   go x z sprint      walk (or sprint) to a point
#   clear r            wait until the drone's light is at least r metres away
#   wind name fill     hold E until the meter reaches fill, then let go (fill > 1: until it jams)
#   frozen name        wait until that machine is frozen again (after a jam)
#   lift_top           wait for the lift to reach the dock
#   plank              wait for the crane's plank to bridge the gap
#   wait s             wait
const ROUTE := [
	["clear", 8.0],
	["go", -3.6, 16.2, false],
	["clear", 7.0],
	["go", -6.4, 15.4, false],
	["shot", "sneak"],
	["go", -8.2, 15.0, false],
	["wind", "lamp", 0.83],
	["go", -7.5, 12.7, true],
	["go", -7.2, 8.0, true],
	["go", -6.0, 2.6, true],
	["go", 3.8, 2.6, true],
	["go", 3.9, -4.0, true],
	["go", 3.5, -6.2, false],
	["wind", "lift", 0.83],
	["lift_top"],
	["go", 1.0, -6.4, false],
	["go", 1.2, -4.3, false],
	["wind", "crane", 2.0],
	["frozen", "crane"],
	["wind", "crane", 0.62],
	["go", -2.9, -7.4, true],
	["plank"],
	["go", -3.0, -13.6, true],
	["go", -3.0, -15.8, true],
]


## The alternative lift: a normal wind runs out before the top, so Juno hops
## onto the crate on the deck and jumps across to the dock.
func route() -> Array:
	if not alt_route:
		return ROUTE
	var r := []
	for s in ROUTE:
		if s[0] == "wind" and s[1] == "lift":
			r.append(["wind", "lift", 0.7])
			r.append(["go", 2.95, -6.35, false])
			r.append(["lift_peak"])
			r.append(["jump"])
			r.append(["go", 1.0, -6.4, false])
		elif s[0] == "lift_top":
			continue
		elif s[0] == "go" and s[1] == 1.0 and s[2] == -6.4:
			continue
		else:
			r.append(s)
	return r


func _machine(n: String) -> Node3D:
	return {"lamp": lamp, "lift": lift, "crane": crane}[n]


func _autopilot(delta: float) -> void:
	_game_time += delta
	player.ai_dir = Vector3.ZERO
	player.ai_sprint = false
	if capture:
		_capture_frames(delta)
	if route_i >= route().size():
		route_t += delta
		if route_t > 3.0:
			_fail("route finished but Juno is not on the Persistence (at %s)" % str(player.global_position))
		return
	var step: Array = route()[route_i]
	route_t += delta
	if route_t > 25.0:
		_fail("stuck on step %d %s, Juno is at %s" % [route_i, str(step), str(player.global_position)])
		return
	var first := not _step_started
	_step_started = true
	match step[0]:
		"go":
			var target := Vector3(step[1], player.global_position.y, step[2])
			var to := target - player.global_position
			if to.length() > 0.25:
				player.ai_dir = to.normalized() if to.length() > 0.6 else to / 0.6
				player.ai_sprint = step[3]
				if not _cam_override and to.length() > 0.5:
					rig.yaw = lerp_angle(rig.yaw, atan2(-to.x, -to.z), 1.0 - exp(-2.5 * delta))
					rig.pitch = lerpf(rig.pitch, -0.36, 1.0 - exp(-2.0 * delta))
			else:
				_next_step(step)
		"clear":
			var f: Vector3 = drone.focus
			var dd := Vector2(f.x - player.global_position.x, f.z - player.global_position.z).length()
			if dd > step[1] and drone.state == "patrol" and _drone_heading_away():
				_next_step(step)
		"wind":
			var m := _machine(step[1])
			if first:
				ai_wind = true
				if shots and step[1] == "lamp":
					_crank_shots()
			if ai_wind and winding == null and m.state == "frozen" and route_t > 0.1:
				_fail("could not start winding the %s from %s" % [step[1], str(player.global_position)])
				return
			if winding == m and m.fill >= step[2]:
				ai_wind = false
			if ai_wind and winding == null and m.state == "jammed":
				ai_wind = false
			if not ai_wind and winding == null and route_t > 0.1:
				if step[2] > 1.0:
					if m.state != "jammed":
						_fail("overwinding the %s did not jam it" % step[1])
						return
					if shots:
						_jam_shot()
				elif m.state != "running":
					_fail("the %s is not running after winding (state %s)" % [step[1], m.state])
					return
				elif step[2] >= m.SWEET_LO and m.last_result != "perfect":
					_fail("expected a Perfect wind on the %s" % step[1])
					return
				if shots and step[1] == "lamp":
					_flood_shot()
				if shots and step[1] == "lift":
					_lift_shot()
				_next_step(step)
		"frozen":
			if _machine(step[1]).state == "frozen":
				_next_step(step)
		"lift_peak":
			if lift.state != "running" and lift.lift_y > 1.5:
				_next_step(step)
		"jump":
			player.ai_jump = true
			_next_step(step)
		"lift_top":
			if lift.lift_y >= lift.TOP - 0.01 and player.global_position.y > lift.TOP - 0.2:
				_next_step(step)
		"plank":
			if crane.plank_bridging():
				_next_step(step)
		"wait":
			if route_t >= step[1]:
				_next_step(step)
		"shot":
			if shots:
				_sneak_shot()
			_next_step(step)
	if shots and not _plank_shot_done and player.global_position.z < -10.0 and player.global_position.y > 2.5:
		_plank_shot_done = true
		_plank_shot()


func _drone_heading_away() -> bool:
	var to_me := player.global_position - drone.global_position
	to_me.y = 0
	var v: Vector3 = drone.patrol[drone._i] - drone.global_position
	v.y = 0
	return v.length() < 0.5 or to_me.dot(v) < 0.0


func _next_step(_step: Array) -> void:
	route_i += 1
	route_t = 0.0
	_step_started = false


func _fail(why: String) -> void:
	print("  drone %s at %s focus %s seen %.2f | lamp %s t=%.1f | step %d t=%.1f" % [drone.state, str(drone.global_position), str(drone.focus), drone.seen, lamp.state, lamp.t, route_i, route_t])
	push_error("AUTOPLAY FAIL: " + why)
	print("AUTOPLAY FAIL: " + why)
	_quit(1)


## Stop every sound first so nothing is left playing (and leaking) at exit.
func _quit(code: int) -> void:
	set_physics_process(false)
	for p in find_children("*", "AudioStreamPlayer", true, false) + find_children("*", "AudioStreamPlayer3D", true, false):
		p.stop()
		p.stream = null
	sfx.muted = true
	for i in 4:
		await get_tree().process_frame
		OS.delay_msec(60)   # let the audio thread drop its playbacks
	get_tree().quit(code)


# ---------------------------------------------------------------- screenshots

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_dir.path_join(n + ".png"))
	print("saved " + shot_dir.path_join(n + ".png"))


## A showcase camera placed by hand, so walls don't squash the view.
func _free_cam_shot(n: String, from: Vector3, at: Vector3, settle := 0.15) -> void:
	var cam := Camera3D.new()
	cam.fov = 60
	cam.far = 500
	add_child(cam)
	cam.look_at_from_position(from, at)
	cam.current = true
	await get_tree().create_timer(settle).timeout
	await _shot(n)
	rig.camera.current = true
	cam.queue_free()


func _overview_shot() -> void:
	hud.controls.visible = false
	player.locked = true
	await _free_cam_shot("1_overview", Vector3(4.0, 17.0, 32.0), Vector3(-1.0, 0.0, 5.0), 0.8)
	player.locked = false


func _sneak_shot() -> void:
	var p := player.global_position
	var mid := p.lerp(Vector3(drone.focus.x, 0, drone.focus.z), 0.45) + Vector3(0, 1.0, 0)
	await _free_cam_shot("2_sneaking_past_drone", p + Vector3(2.2, 3.4, 6.5), mid, 0.05)


func _crank_shots() -> void:
	_cam_override = true
	rig.yaw = -PI * 0.5
	rig.pitch = -0.55
	rig.arm_length = 4.2
	while winding == null or winding.fill < 0.62:
		await get_tree().physics_frame
	var p := player.global_position
	await _free_cam_shot("3_cranking_meter", Vector3(p.x - 0.9, 2.1, p.z + 3.1), Vector3(p.x + 0.35, 0.95, p.z - 0.2), 0.0)


func _flood_shot() -> void:
	rig.arm_length = rig.ARM_LENGTH
	_cam_override = false
	await get_tree().create_timer(0.7).timeout
	await _free_cam_shot("4_perfect_wind_colour_flood", Vector3(-1.0, 6.5, 21.4), Vector3(-7.0, 0.8, 14.0))


func _lift_shot() -> void:
	await get_tree().create_timer(4.5).timeout
	await _free_cam_shot("5_riding_the_lift", Vector3(9.5, 5.0, -1.0), Vector3(3.2, lift.lift_y + 1.0, -6.0))


func _jam_shot() -> void:
	_cam_override = true
	rig.yaw = PI * 0.15
	rig.pitch = -0.3
	await get_tree().create_timer(0.3).timeout
	await _shot("6_overwound_jam")
	_cam_override = false


func _plank_shot() -> void:
	var p := player.global_position
	await _free_cam_shot("7_crossing_the_plank", p + Vector3(5.5, 3.0, 2.5), p + Vector3(-0.5, 0.2, -2.5), 0.02)


## --capture: also save a 10-frame strip of the run (one frame every 2.5 s).
func _capture_frames(delta: float) -> void:
	_frame_t += delta
	if _frame_t >= 2.5 and _frame_i < 10:
		_frame_t = 0.0
		_frame_i += 1
		var n := "gameplay_%02d" % _frame_i
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_jpg(shot_dir.path_join(n + ".jpg"), 0.85)
