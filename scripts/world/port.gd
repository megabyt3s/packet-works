class_name Port
extends Interact
## One network port: a socket with a light above it. +Z points out of the wall.

var dev := ""
var idx := 0
var in_panel := false                # true for ports on the wall panel (used with the mouse)

var _led: MeshInstance3D
var _ring: MeshInstance3D
var _cross: Label3D
var _blink := false
var _phase := randf() * TAU
var _led_on: Material
var _led_off: Material


static func create(parent: Node3D, device: String, index: int, pos: Vector3, panel := false) -> Port:
	var p := Port.new()
	p.dev = device
	p.idx = index
	p.in_panel = panel
	p.position = pos
	p.setup("port", Vector3(0.13, 0.17, 0.12))
	parent.add_child(p)
	Kit.box(p, Vector3(0.105, 0.105, 0.03), Vector3(0, -0.01, 0.0), Look.mat(Look.CABINET.lightened(0.12)), 0.008)
	Kit.box(p, Vector3(0.068, 0.056, 0.012), Vector3(0, -0.012, 0.013), Look.mat(Color("04090A")), 0.002)
	Kit.box(p, Vector3(0.03, 0.014, 0.012), Vector3(0, -0.044, 0.0132), Look.mat(Color("04090A")), 0.001)
	for i in 4:                       # gold contacts
		Kit.box(p, Vector3(0.006, 0.014, 0.004), Vector3(-0.0195 + i * 0.013, 0.008, 0.019), Look.mat(Color("C79A3B")), 0.0)
	p._led_off = Look.mat(Color("223031"))
	p._led = Kit.box(p, Vector3(0.036, 0.018, 0.014), Vector3(0, 0.062, 0.008), p._led_off, 0.002)
	p._ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.066
	ring.outer_radius = 0.082
	ring.rings = 4
	ring.ring_segments = 4
	p._ring.mesh = ring
	p._ring.rotation = Vector3(PI / 2, PI / 4, 0)
	p._ring.position.z = 0.03
	p._ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p._ring.visible = false
	p.add_child(p._ring)
	p._cross = Kit.text(p, "X", Vector3(0, -0.01, 0.05), 0.07, Look.RED, true)
	p._cross.visible = false
	return p


func _process(_d: float) -> void:
	if _blink:
		_led.material_override = _led_on if sin(Time.get_ticks_msec() * 0.012 + _phase) > 0.0 else _led_off


## off = nothing plugged in, ok = link is up, bad = something is wrong with the link.
func set_led(state: String) -> void:
	_blink = state == "bad"
	match state:
		"off": _led.material_override = _led_off
		"ok": _led.material_override = Look.mat(Look.GREEN, "", 1.0)
		"bad": _led_on = Look.mat(Look.AMBER, "", 1.1)
	set_process(_blink)


## Shown while a cable is in hand: a ring on ports that fit, a cross on ports that do not.
func mark(state: String) -> void:
	_ring.visible = state in ["valid", "hover"]
	_cross.visible = state == "invalid"
	if _ring.visible:
		_ring.material_override = Look.mat(Look.CYAN if state == "hover" else Look.GREEN, "", 2.2)
		_ring.scale = Vector3.ONE * (1.25 if state == "hover" else 1.0)


func normal() -> Vector3:
	return global_basis.z.normalized()


## Where a plug sits when it is pushed in.
func tip() -> Vector3:
	return global_position + global_basis * Vector3(0, -0.012, 0.02)
