class_name Cable
extends Node3D
## A thick sagging cable with a plug on each end.

const STEPS := 22
const RADIUS := 0.0175

var link_id := 0
var points := PackedVector3Array()    # from end A to end B
var color := Color.WHITE
var lane := 0.0

var _tube := MeshInstance3D.new()
var _plugs: Array[Node3D] = []
var _spark: CPUParticles3D


static func create(parent: Node3D, c: Color, lane_index := 0) -> Cable:
	var k := Cable.new()
	k.color = c
	k.lane = lane_index * 0.022
	parent.add_child(k)
	k.add_child(k._tube)
	k._tube.material_override = Look.mat(c.darkened(0.12), "", 0.12)
	for i in 2:
		var plug := Node3D.new()
		k.add_child(plug)
		Kit.box(plug, Vector3(0.056, 0.048, 0.07), Vector3(0, 0, 0.018), Look.mat(c.lerp(Color.WHITE, 0.55)), 0.008)
		Kit.box(plug, Vector3(0.044, 0.044, 0.05), Vector3(0, 0, 0.068), Look.mat(c.darkened(0.35)), 0.012)
		k._plugs.append(plug)
	return k


## Moves both ends. `loose` pulls the first plug halfway out so the fault can be seen.
func span(a: Vector3, na: Vector3, b: Vector3, nb: Vector3, loose := false) -> void:
	if loose:
		a += na * 0.055 + Vector3.DOWN * 0.012
	_seat(_plugs[0], a, na, 0.35 if loose else 0.0)
	_seat(_plugs[1], b, nb, 0.0)
	var from := a + na * 0.09
	var to := b + nb * 0.09
	var d := from.distance_to(to)
	var sag := 0.10 + 0.24 * d
	var out := 0.10 + lane
	var c0 := from + na * out + Vector3.DOWN * sag
	var c1 := to + nb * out + Vector3.DOWN * sag
	points.resize(STEPS + 2)
	points[0] = a + na * 0.05
	for i in STEPS:
		var t := float(i) / (STEPS - 1)
		var p := from.bezier_interpolate(c0, c1, to, t)
		p.y = maxf(p.y, RADIUS + 0.012)
		points[i + 1] = p
	points[STEPS + 1] = b + nb * 0.05
	points.resize(STEPS + 2)
	_tube.mesh = Kit.tube(points, RADIUS)


func _seat(plug: Node3D, pos: Vector3, n: Vector3, droop: float) -> void:
	plug.global_position = pos
	plug.global_basis = Basis.looking_at(-n, Vector3.UP).rotated(Vector3.UP.cross(n).normalized(), droop)


## A cable that is broken inside gives off a spark now and then.
func set_broken(on: bool) -> void:
	if on and _spark == null:
		_spark = sparks(self, points[points.size() / 2], false)
		_spark.lifetime = 0.5
		_spark.explosiveness = 0.9
		_spark.amount = 4
		_spark.emitting = true
	elif not on and _spark:
		_spark.queue_free()
		_spark = null


static func sparks(parent: Node3D, at: Vector3, once := true, c := Look.AMBER) -> CPUParticles3D:
	var s := CPUParticles3D.new()
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.014
	m.material = Look.mat(c, "", 4.0)
	s.mesh = m
	s.amount = 26
	s.lifetime = 0.55
	s.one_shot = once
	s.explosiveness = 0.95
	s.direction = Vector3(0, 0.6, 1)
	s.spread = 70.0
	s.initial_velocity_min = 0.7
	s.initial_velocity_max = 2.2
	s.gravity = Vector3(0, -6, 0)
	s.emitting = false
	parent.add_child(s)
	s.global_position = at
	if once:
		s.emitting = true
		s.finished.connect(s.queue_free)
	return s
