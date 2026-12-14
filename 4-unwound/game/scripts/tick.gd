extends Node3D
## Tick, Juno's little clockwork companion. Walks at her side (on the side
## away from the camera's line of sight, so he never blocks the view), pops
## back to her if left behind, and cheers when she lands a Perfect wind.

const CharLoader := preload("res://scripts/character.gd")
const B := preload("res://scripts/build.gd")
const HEIGHT := 1.6 * 0.62

var player: CharacterBody3D
var rig: Node3D
var anim: AnimationPlayer
var walk_speed := 1.0
var run_speed := 2.4
var anim_name := ""
var greeting := 0.0
var _vel := Vector3.ZERO


func _ready() -> void:
	var c := CharLoader.load_character("res://models/tick.glb", HEIGHT, self)
	anim = c["anim"]
	walk_speed = c["walk_speed"]
	run_speed = c["run_speed"]
	_play("idle")


func _play(n: String, blend := 0.15) -> void:
	if anim_name == n:
		return
	anim_name = n
	anim.play(n, blend)


func greet() -> void:
	greeting = 2.6
	anim_name = "greet_04"
	anim.play("greet_04", 0.12)
	anim.speed_scale = 1.0


func snap_to_player() -> void:
	global_position = _goal()
	_vel = Vector3.ZERO
	reset_physics_interpolation()


func _goal() -> Vector3:
	# beside Juno, on the camera's right and slightly ahead of her, so he is
	# never between the camera and her
	var r: Vector3 = rig.right()
	var f: Vector3 = rig.forward()
	return player.global_position + r * 1.05 + f * 0.35


func _physics_process(delta: float) -> void:
	if player == null or not visible:
		return
	var pp := player.global_position
	if greeting > 0.0:
		greeting -= delta
		var to_j := pp - global_position
		rotation.y = lerp_angle(rotation.y, atan2(to_j.x, to_j.z), 1.0 - exp(-10.0 * delta))
		if greeting <= 0.0:
			anim_name = ""
		_ground(delta)
		return
	var goal := _goal()
	var flat := Vector3(goal.x - global_position.x, 0, goal.z - global_position.z)
	var dist := flat.length()
	# far behind, or Juno changed level (lift, jump up a ledge): pop to her side
	# between the camera and Juno (behind her, near the line of sight): step aside at once
	var rel := global_position - pp
	rel.y = 0
	var f: Vector3 = rig.forward()
	var behind := rel.dot(f) < -0.15
	var lateral := absf(rel.dot(rig.right()))
	var blocking := behind and lateral < 0.45
	if dist > 6.0 or blocking or (absf(pp.y - global_position.y) > 0.9 and player.is_on_floor()):
		global_position = goal
		reset_physics_interpolation()
		dist = 0.0
	var top := maxf(5.5, Vector3(player.velocity.x, 0, player.velocity.z).length() * 1.15)
	if behind and lateral < 1.0:
		top *= 2.0
	var want := Vector3.ZERO
	if dist > 0.25:
		want = flat.normalized() * clampf(dist * 4.0, 0.0, top)
	_vel = _vel.lerp(want, 1.0 - exp(-12.0 * delta))
	global_position += _vel * delta
	var spd := _vel.length()
	if spd > 0.4:
		rotation.y = lerp_angle(rotation.y, atan2(_vel.x, _vel.z), 1.0 - exp(-14.0 * delta))
		if spd > 2.6:
			_play("run", 0.1)
			anim.speed_scale = clampf(spd / run_speed, 0.8, 2.2)
		else:
			_play("walk", 0.12)
			anim.speed_scale = clampf(spd / walk_speed, 0.6, 3.0)
	else:
		_play("idle")
		anim.speed_scale = 1.0
	_ground(delta)


## Stand on whatever is under him (ground, dock, lift deck, plank).
func _ground(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var from := Vector3(global_position.x, player.global_position.y + 1.2, global_position.z)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -5.0, 0), B.LAYER_WORLD)
	var hit := space.intersect_ray(q)
	var gy: float = hit.position.y if hit else player.global_position.y
	global_position.y = lerpf(global_position.y, gy, 1.0 - exp(-18.0 * delta))
