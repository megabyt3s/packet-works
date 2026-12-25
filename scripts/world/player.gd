class_name Player
extends CharacterBody3D
## First-person walking. The level turns `active` off while a panel, tablet or menu is open.

const EYE := 1.6

var active := false
var speed := 2.7
var yaw := 0.0
var pitch := 0.0
var cam: Camera3D
var walked := 0.0                     # total distance, used by the training room

var _route := PackedVector3Array()    # points still to walk to after a click
var _face: Variant = null             # what to turn to on the way
var _then := Callable()
var _stuck := 0.0
var _turning := 0.0
var _bob := 0.0
var _step := 0.0


func _init() -> void:
	collision_layer = 4
	collision_mask = 1
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.24
	s.height = 1.7
	c.shape = s
	c.position.y = 0.85
	add_child(c)


func look(relative: Vector2) -> void:
	var k: float = 0.0022 * Game.settings.sensitivity
	yaw -= relative.x * k
	pitch = clampf(pitch - relative.y * k, -1.35, 1.35)


## Walks along `points` and turns to `face` (a Vector3 or null). Then calls `then`.
func travel(points: PackedVector3Array, face: Variant, then := Callable()) -> void:
	_route = points
	_face = face
	_then = then
	_stuck = 0.0
	_turning = 0.0


func stop() -> void:
	_route = PackedVector3Array()
	_face = null
	_then = Callable()


func travelling() -> bool:
	return not _route.is_empty() or _face != null


func _follow_route(d: float) -> Vector3:
	if _face != null:
		var to: Vector3 = _face - (global_position + Vector3(0, EYE, 0))
		var k := 1.0 - exp(-7.0 * d)
		yaw = lerp_angle(yaw, atan2(-to.x, -to.z), k)
		pitch = lerpf(pitch, clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.35, 1.35), k)
	while not _route.is_empty():
		var way := _route[0] - global_position
		way.y = 0.0
		if way.length() > 0.12 and _stuck < 0.6:
			return way.normalized() * minf(speed, way.length() * 8.0)
		_route.remove_at(0)
		if _stuck >= 0.6:                 # something is in the way: from here it has to do
			_route.clear()
	# There. Finish the turn, then do what the click was for.
	_turning += d
	if _face == null or _turning > 0.35:
		var then := _then
		stop()
		if then.is_valid():
			then.call()
	return Vector3.ZERO


func _physics_process(d: float) -> void:
	var want := Vector3.ZERO
	if active:
		var i := Input.get_vector("left", "right", "forward", "back")
		if i != Vector2.ZERO:
			stop()
		want = Basis(Vector3.UP, yaw) * Vector3(i.x, 0, i.y) * speed
		if travelling():
			want = _follow_route(d)
	elif travelling():
		stop()
	velocity.x = move_toward(velocity.x, want.x, 18.0 * d)
	velocity.z = move_toward(velocity.z, want.z, 18.0 * d)
	velocity.y = velocity.y - 14.0 * d if not is_on_floor() else -0.2
	var before := global_position
	move_and_slide()
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	walked += moved
	_stuck = _stuck + d if not _route.is_empty() and moved < 0.2 * d else 0.0
	_step += moved
	if _step > 1.15:
		_step = 0.0
		Sfx.play("step%d" % (randi() % 4), 1.0, 0.12)
	_bob += moved * 5.4


## The camera pose for the player's eyes.
func eyes() -> Transform3D:
	var up := 0.0 if Game.settings.reduced_motion else sin(_bob) * 0.022
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), global_position + Vector3(0, EYE + up, 0))
