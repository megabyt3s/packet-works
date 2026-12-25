class_name DeviceView
extends Node3D
## The body of one device. Knows its ports, lights and screen, but none of the network rules.

var id := ""
var type := ""
var ports := {}                       # port number -> Port
var body: Interact

var _screen: MeshInstance3D
var _text: Label3D
var _face: Label3D
var _power_led: MeshInstance3D
var _leds: Array[MeshInstance3D] = []
var _plates: Array[Label3D] = []
var _on := true
var _busy := 0.0


static func create(parent: Node3D, device: Dictionary, xf: Transform3D) -> DeviceView:
	var v := DeviceView.new()
	v.id = device.id
	v.type = device.type
	v.name = "View_" + device.id
	parent.add_child(v)
	v.transform = xf
	match v.type:
		"pc": v._make_pc(device.name)
		"laptop": v._make_laptop(device.name)
		"server": v._make_rack(device.name)
		"switch", "router", "box": v._make_panel_unit(device.name)
		"ap": v._make_ap(device.name)
	return v


func _hit(size: Vector3, pos: Vector3, parent: Node3D = self) -> void:
	body = Interact.make(parent, "device", size, pos, {"dev": id})


## A beige desktop from the days when beige was a color. Stands on a desk, local origin on the desk top.
func _make_pc(label: String) -> void:
	var beige := Look.mat(Look.BEIGE, "grime", 0.0, 1.5)
	var dark := Look.mat(Look.BEIGE_DARK)
	Kit.box(self, Vector3(0.52, 0.15, 0.44), Vector3(0, 0.085, 0), beige, 0.018)
	Kit.box(self, Vector3(0.17, 0.018, 0.02), Vector3(-0.13, 0.115, 0.217), Look.mat(Color("1A2020")), 0.003)
	Kit.box(self, Vector3(0.17, 0.03, 0.02), Vector3(-0.13, 0.065, 0.217), dark, 0.004)
	for i in 5:
		Kit.box(self, Vector3(0.012, 0.07, 0.01), Vector3(0.02 + i * 0.024, 0.085, 0.217), dark, 0.0)
	_power_led = Kit.box(self, Vector3(0.022, 0.014, 0.016), Vector3(0.19, 0.12, 0.217), Look.mat(Look.GREEN, "", 1.0), 0.002)
	Kit.box(self, Vector3(0.034, 0.034, 0.02), Vector3(0.19, 0.07, 0.219), dark, 0.006)
	# Monitor: deep tube case, thick frame, glass.
	Kit.cyl(self, 0.13, 0.04, Vector3(0, 0.18, -0.02), dark, 8)
	Kit.box(self, Vector3(0.38, 0.32, 0.26), Vector3(0, 0.375, -0.12), beige, 0.05)
	Kit.box(self, Vector3(0.48, 0.40, 0.14), Vector3(0, 0.395, 0.06), beige, 0.025)
	Kit.box(self, Vector3(0.40, 0.31, 0.02), Vector3(0, 0.405, 0.126), Look.mat(Color("1A2020")), 0.02)
	_screen = Kit.box(self, Vector3(0.36, 0.27, 0.02), Vector3(0, 0.405, 0.131), Look.mat(Color("0A1E20")), 0.02)
	Kit.box(self, Vector3(0.05, 0.012, 0.01), Vector3(-0.17, 0.218, 0.132), Look.mat(Look.CYAN.darkened(0.3)), 0.0)
	_face = Kit.text(self, ":)", Vector3(0, 0.43, 0.144), 0.09, Look.GREEN, true)
	_text = Kit.text(self, "", Vector3(0, 0.325, 0.144), 0.032, Look.GREEN)
	# Name label stuck on the frame.
	Kit.box(self, Vector3(0.17, 0.034, 0.004), Vector3(0.12, 0.219, 0.133), Look.mat(Look.PAPER), 0.0)
	Kit.text(self, label, Vector3(0.12, 0.219, 0.137), 0.021, Look.INK, true)
	# Network port on an angled block, so it can be seen from the room.
	var side := Node3D.new()
	side.position = Vector3(0.285, 0.10, 0.12)
	side.rotation.y = deg_to_rad(38)
	add_child(side)
	Kit.box(side, Vector3(0.15, 0.17, 0.10), Vector3(0, 0, -0.06), dark, 0.012)
	ports[0] = Port.create(side, id, 0, Vector3(0, 0, 0.0))
	_hit(Vector3(0.52, 0.62, 0.46), Vector3(0, 0.31, -0.01))


func _make_laptop(label: String) -> void:
	Kit.box(self, Vector3(0.52, 0.045, 0.36), Vector3(0, 0.03, 0.06), Look.mat(Color("4A5254")), 0.014)
	Kit.box(self, Vector3(0.44, 0.006, 0.17), Vector3(0, 0.054, 0.02), Look.mat(Color("1A2020")), 0.0)
	for r in 3:
		Kit.box(self, Vector3(0.42, 0.006, 0.035), Vector3(0, 0.058, -0.035 + r * 0.05), Look.mat(Color("39464A")), 0.0)
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.055, -0.12)
	lid.rotation.x = deg_to_rad(-14)
	add_child(lid)
	Kit.box(lid, Vector3(0.52, 0.36, 0.03), Vector3(0, 0.18, 0), Look.mat(Color("4A5254")), 0.014)
	_screen = Kit.box(lid, Vector3(0.45, 0.28, 0.01), Vector3(0, 0.19, 0.016), Look.mat(Color("0A1E20")), 0.006)
	_face = Kit.text(lid, ":)", Vector3(0, 0.225, 0.024), 0.08, Look.GREEN, true)
	_text = Kit.text(lid, "", Vector3(0, 0.12, 0.024), 0.03, Look.GREEN)
	Kit.text(lid, label, Vector3(0, 0.03, 0.017), 0.021, Look.PAPER, true)
	_hit(Vector3(0.54, 0.45, 0.42), Vector3(0, 0.22, 0.0))


## Server cabinet, local origin on the floor against the wall.
func _make_rack(label: String) -> void:
	var black := Look.mat(Look.CABINET.lightened(0.05), "grime")
	Kit.box(self, Vector3(0.74, 2.0, 0.62), Vector3(0, 1.0, 0.32), black, 0.025)
	Kit.box(self, Vector3(0.60, 1.72, 0.02), Vector3(0, 0.98, 0.632), Look.mat(Color("05090A")), 0.0)
	for x in [-0.29, 0.29]:
		Kit.box(self, Vector3(0.03, 1.72, 0.03), Vector3(x, 0.98, 0.64), Look.mat(Look.METAL), 0.004)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	for i in 8:
		var y := 0.24 + i * 0.195
		if i == 5:
			continue                     # the network unit goes here
		var kinds := [Color("33474A"), Color("2A3A3C"), Color("3A4A48")]
		Kit.box(self, Vector3(0.54, 0.165, 0.05), Vector3(0, y, 0.64), Look.mat(kinds[rng.randi() % 3], "vent" if i % 3 == 0 else ""), 0.01)
		for k in 5:
			if i % 3 != 0:
				var led := Kit.box(self, Vector3(0.018, 0.012, 0.01), Vector3(0.05 + k * 0.042, y + 0.035, 0.667), Look.mat(Look.GREEN, "", 1.8), 0.0)
				_leds.append(led)
		if i % 3 != 0:
			Kit.box(self, Vector3(0.16, 0.05, 0.02), Vector3(-0.15, y - 0.02, 0.662), Look.mat(Color("141D1E")), 0.004)
	var y5 := 0.24 + 5 * 0.195
	Kit.box(self, Vector3(0.54, 0.18, 0.06), Vector3(0, y5, 0.645), Look.mat(Look.BEIGE_DARK), 0.012)
	ports[0] = Port.create(self, id, 0, Vector3(0.17, y5, 0.685))
	_text = Kit.text(self, "", Vector3(-0.10, y5, 0.68), 0.03, Look.GREEN)
	Kit.box(self, Vector3(0.46, 0.09, 0.02), Vector3(0, 1.90, 0.635), Look.mat(Look.PAPER), 0.004)
	Kit.text(self, label, Vector3(0, 1.90, 0.648), 0.048, Look.INK, true)
	_hit(Vector3(0.74, 2.0, 0.60), Vector3(0, 1.0, 0.31))
	Kit.solid(self, Vector3(0.74, 2.0, 0.64), Vector3(0, 1.0, 0.32))
	Sfx.hum(self, "spaceEngineLow_001", -26.0, 6.0)


## Switch, router or the unknown box: a flat unit for one bay of the wall panel.
func _make_panel_unit(label: String) -> void:
	var tones := {"switch": Color("2F6B66"), "router": Color("9A7B4B"), "box": Color("0A0D0E")}
	var tone: Color = tones[type]
	Kit.box(self, Vector3(1.42, 0.40, 0.14), Vector3(0, 0, 0.07), Look.mat(tone, "grime", 0.0, 2.0), 0.022)
	Kit.box(self, Vector3(1.34, 0.21, 0.02), Vector3(0, -0.045, 0.142), Look.mat(tone.darkened(0.45)), 0.008)
	for x in [-0.675, 0.675]:             # mounting ears and screws
		Kit.box(self, Vector3(0.05, 0.30, 0.03), Vector3(x, 0, 0.135), Look.mat(Look.METAL), 0.006)
		for y in [-0.11, 0.11]:
			Kit.cyl(self, 0.014, 0.012, Vector3(x, y, 0.155), Look.mat(Look.CABINET), 6).rotation.x = PI / 2
	if type == "switch":
		for i in 8:
			ports[i] = Port.create(self, id, i, Vector3(-0.46 + i * 0.128, -0.04, 0.165), true)
			Kit.text(self, str(i + 1), Vector3(-0.46 + i * 0.128, -0.128, 0.156), 0.0333, Look.PAPER)
	elif type == "router":
		for i in 4:
			var x := -0.42 + i * 0.27
			ports[i] = Port.create(self, id, i, Vector3(x, -0.04, 0.165), true)
			Kit.text(self, "P%d" % (i + 1), Vector3(x - 0.085, -0.01, 0.156), 0.0333, Look.PAPER, true)
			_plates.append(Kit.text(self, "", Vector3(x, -0.128, 0.156), 0.0333, Look.CYAN))
	else:
		ports[0] = Port.create(self, id, 0, Vector3(0.36, -0.04, 0.165), true)
		var eye := Kit.cyl(self, 0.045, 0.03, Vector3(-0.38, -0.04, 0.16), Look.mat(Look.RED, "", 1.3), 8)
		eye.rotation.x = PI / 2
		_leds.append(eye)
		Kit.box(self, Vector3(0.46, 0.10, 0.004), Vector3(-0.02, -0.05, 0.155), Look.mat(Look.PAPER), 0.0)
		Kit.text(self, "UNIT 5" if label == "UNIT 5" else "UNIT 4 OF 5", Vector3(-0.02, -0.05, 0.16), 0.0333, Look.INK, true)
	Kit.box(self, Vector3(0.44, 0.075, 0.006), Vector3(-0.36, 0.125, 0.142), Look.mat(Look.PAPER if type != "box" else Color("1A2020")), 0.0)
	Kit.text(self, label, Vector3(-0.36, 0.125, 0.148), 0.0333, Look.INK if type != "box" else Look.RED, true)
	if type != "box":
		_power_led = Kit.box(self, Vector3(0.03, 0.022, 0.014), Vector3(0.46, 0.125, 0.145), Look.mat(Look.GREEN, "", 1.0), 0.003)
		var b := Interact.make(self, "power", Vector3(0.12, 0.09, 0.08), Vector3(0.57, 0.125, 0.16), {"dev": id})
		Kit.box(b, Vector3(0.075, 0.055, 0.03), Vector3(0, 0, -0.01), Look.mat(Color("C4483F")), 0.008)
		Kit.text(b, "I/O", Vector3(0, 0, 0.008), 0.0333, Look.PAPER)
	_hit(Vector3(1.42, 0.40, 0.14), Vector3(0, 0, 0.06))


func _make_ap(label: String) -> void:
	Kit.box(self, Vector3(0.40, 0.24, 0.09), Vector3(0, 0, 0.06), Look.mat(Look.BEIGE, "grime", 0.0, 2.0), 0.03)
	for x in [-0.15, 0.15]:
		Kit.cyl(self, 0.014, 0.30, Vector3(x, 0.24, 0.05), Look.mat(Look.CABINET), 6)
	for i in 3:
		var led := Kit.box(self, Vector3(0.024, 0.016, 0.012), Vector3(-0.12 + i * 0.045, 0.055, 0.108), Look.mat(Look.GREEN, "", 2.2), 0.002)
		_leds.append(led)
	Kit.text(self, label, Vector3(-0.055, -0.045, 0.108), 0.03, Look.INK, true)
	ports[0] = Port.create(self, id, 0, Vector3(0.11, -0.01, 0.115))
	_hit(Vector3(0.42, 0.26, 0.1), Vector3(0, 0, 0.05))


func _process(d: float) -> void:
	# Busy lights on servers, access points and the unknown box.
	_busy -= d
	if _busy > 0.0 or _leds.is_empty():
		return
	_busy = randf_range(0.08, 0.3)
	var led: MeshInstance3D = _leds[randi() % _leds.size()]
	if type == "box":
		led.material_override = Look.mat(Look.RED, "", 1.5 if randf() < 0.7 else 0.3) if _on else Look.mat(Color("2A1414"))
	else:
		led.material_override = Look.mat(Look.GREEN if randf() < 0.85 else Look.AMBER, "", 1.8) if _on and randf() < 0.75 else Look.mat(Color("16302A"))


func set_power(on: bool) -> void:
	_on = on
	if _power_led:
		_power_led.material_override = Look.mat(Look.GREEN, "", 1.0) if on else Look.mat(Color("3A1C1C"))


## state: ok, link, warn or bad. The face and the words say the same thing as the color.
func set_screen(state: String, words: String) -> void:
	var c: Color = {"ok": Look.GREEN, "link": Look.CYAN, "warn": Look.AMBER, "bad": Look.RED}[state]
	if _screen:
		_screen.material_override = Look.mat(c.darkened(0.86), "", 0.8)
		_face.text = {"ok": ":)", "link": ":|", "warn": ":(", "bad": "X_X"}[state]
		_face.modulate = c
	if _text:
		_text.text = words
		_text.modulate = c


func set_plate(i: int, words: String) -> void:
	if i < _plates.size():
		_plates[i].text = words
