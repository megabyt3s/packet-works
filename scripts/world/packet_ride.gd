class_name PacketRide
extends Node3D
## Moves a glowing packet along the real cables while the camera rides behind it.

signal hop(text: String, leg: String, index: int)
signal finished

const COLORS := {"request": Color("4FD6E8"), "reply": Color("5CE08A"), "dns": Color("FFB547")}

var cam: Camera3D
var room: Room
var hurry := false                    # held by the player to go faster

var _segments: Array = []             # {pts, step, leg, speed}
var _packet := Node3D.new()
var _shell: MeshInstance3D
var _letter: Node3D
var _bob := 0.0
var _trail: CPUParticles3D
var _i := -1
var _along := 0.0
var _length := 0.0
var _look := Vector3.ZERO
var _going := false
var _wait := 0.0


func _ready() -> void:
	add_child(_packet)
	# An envelope: colored paper, a dark rim and a folded flap. It always faces the camera.
	_letter = Node3D.new()
	_packet.add_child(_letter)
	Kit.box(_letter, Vector3(0.226, 0.156, 0.03), Vector3(0, 0, -0.004), Look.mat(Color("071214")), 0.004)
	_shell = Kit.box(_letter, Vector3(0.20, 0.13, 0.034), Vector3.ZERO, Look.mat(Look.CYAN, "", 0.55), 0.004)
	for s in [-1.0, 1.0]:
		var fold := Kit.box(_letter, Vector3(0.122, 0.014, 0.012), Vector3(s * 0.05, 0.026, 0.017), Look.mat(Color("071214")), 0.0)
		fold.rotation.z = s * 0.66
	_trail = CPUParticles3D.new()
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.022
	_trail.mesh = m
	_trail.amount = 26
	_trail.lifetime = 0.6
	_trail.gravity = Vector3.ZERO
	_trail.spread = 180.0
	_trail.initial_velocity_min = 0.02
	_trail.initial_velocity_max = 0.12
	_trail.local_coords = false
	_packet.add_child(_trail)
	var l := OmniLight3D.new()
	l.omni_range = 2.4
	l.light_energy = 1.5
	l.light_color = Look.CYAN
	l.light_specular = 0.0
	_packet.add_child(l)
	_packet.visible = false
	set_process(false)


## `path_of` gives the points of the cable for one step, from sender to receiver.
func start(res: Dictionary, path_of: Callable, start_at: Vector3) -> void:
	_segments.clear()
	var steps: Array = res.steps
	var last_step := steps.size() - 1
	for i in steps.size():
		var s: Dictionary = steps[i]
		var pts: PackedVector3Array = path_of.call(s)
		var stops_here: bool = i == last_step and res.code.begins_with("cable_")
		if stops_here:
			pts = _half(pts)
		if not _segments.is_empty():
			var prev: PackedVector3Array = _segments[-1].pts
			if room.conduits.has(s.from):          # through the wall, along the pipe
				var c: PackedVector3Array = room.conduits[s.from].duplicate()
				if s.fp == 0:
					c.reverse()
				_segments.append({"pts": c, "step": i - 1, "leg": s.leg, "speed": 6.5})
			elif prev[-1].distance_to(pts[0]) > 0.02:   # across the front of a switch or router
				_segments.append({"pts": _arc(prev[-1], pts[0]), "step": i - 1, "leg": s.leg, "speed": 2.2})
		_segments.append({"pts": pts, "step": i, "leg": s.leg, "speed": 2.6 if s.link != 0 else 3.4})
	_look = start_at
	_i = -1
	_going = true
	_packet.visible = true
	_packet.global_position = start_at
	_wait = 0.35
	set_process(true)
	if _segments.is_empty():
		_wait = 0.8
	Sfx.play("launch")


func skip() -> void:
	if _going:
		if not _segments.is_empty():
			_packet.global_position = _segments[-1].pts[-1]
		_end()


func _half(p: PackedVector3Array) -> PackedVector3Array:
	return p.slice(0, maxi(2, p.size() / 2))


func _arc(a: Vector3, b: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var lift := Vector3(0, 0, 0.10 + a.distance_to(b) * 0.12)
	for i in 9:
		var t := i / 8.0
		out.append(a.lerp(b, t) + lift * sin(t * PI))
	return out


func _process(d: float) -> void:
	if not _going:
		return
	if _wait > 0.0:
		_wait -= d
		_follow(d)
		if _wait <= 0.0:
			_next()
		return
	var seg: Dictionary = _segments[_i]
	var v: float = seg.speed * (1.7 if seg.leg != "request" else 1.0) * (4.0 if hurry else 1.0)
	_along += v * d
	var at := _point(seg.pts, _along)
	_packet.global_position = at
	_bob += d
	_follow(d)
	_letter.global_basis = cam.global_basis * Basis(Vector3.BACK, 0.0 if Game.settings.reduced_motion else sin(_bob * 7.0) * 0.14)
	_letter.position = cam.global_basis.z * 0.07
	if _along >= _length:
		_next()


func _next() -> void:
	if _i >= 0 and _i < _segments.size():
		var s: Dictionary = _segments[_i]
		if _i + 1 >= _segments.size() or _segments[_i + 1].step != s.step:
			hop.emit("", s.leg, s.step)
	_i += 1
	if _i >= _segments.size():
		_end()
		return
	var seg: Dictionary = _segments[_i]
	_along = 0.0
	_length = 0.0
	for k in range(1, seg.pts.size()):
		_length += seg.pts[k - 1].distance_to(seg.pts[k])
	var c: Color = COLORS[seg.leg]
	_shell.material_override = Look.mat(c, "", 0.55)
	(_trail.mesh as BoxMesh).material = Look.mat(c, "", 0.9)
	if Game.settings.reduced_motion:
		_place(1.0)


func _end() -> void:
	_going = false
	set_process(false)
	finished.emit()


func done() -> void:
	_packet.visible = false
	_trail.emitting = false


func here() -> Vector3:
	return _packet.global_position


func _point(pts: PackedVector3Array, dist: float) -> Vector3:
	for k in range(1, pts.size()):
		var l := pts[k - 1].distance_to(pts[k])
		if dist <= l and l > 0.0:
			return pts[k - 1].lerp(pts[k], dist / l)
		dist -= l
	return pts[-1]


func _follow(d: float) -> void:
	_trail.emitting = true
	if not Game.settings.reduced_motion:
		_place(1.0 - exp(-5.5 * d))


## Camera stands back from the nearest wall, looking at the packet.
func _place(k: float) -> void:
	var p := _packet.global_position
	var gaps := {Vector3.RIGHT: p.x + room.w / 2, Vector3.LEFT: room.w / 2 - p.x, Vector3.BACK: p.z + room.d / 2, Vector3.FORWARD: room.d / 2 - p.z}
	var out := Vector3.ZERO
	for n in gaps:
		out += n / maxf(gaps[n], 0.08)
	out = out.normalized()
	var want := p + out * 1.35 + Vector3(0, 0.12, 0)
	want.x = clampf(want.x, -room.w / 2 + 0.4, room.w / 2 - 0.4)
	want.z = clampf(want.z, -room.d / 2 + 0.4, room.d / 2 - 0.4)
	want.y = clampf(want.y, 0.35, Room.H - 0.3)
	cam.global_position = cam.global_position.lerp(want, k)
	_look = _look.lerp(p, minf(k * 1.8, 1.0))
	if cam.global_position.distance_to(_look) > 0.05:
		cam.global_basis = Basis.looking_at(_look - cam.global_position, Vector3.UP)
