class_name Room
extends Node3D
## Builds one floor of the tower from its data: walls, wall panel, sockets, pipes, desks and props.

const H := 3.1
const PANEL_Y := 1.55
const PANEL := Vector2(3.5, 2.1)

var w := 9.0
var d := 8.0
var floor_data := {}
var jack_ports := {}                  # jack id -> {0: room side Port, 1: panel side Port}
var conduits := {}                    # jack id -> points from the room side to the panel side
var seats := {}                       # device id -> Transform3D for its view
var bays: Array[Interact] = []
var ap_spot: Interact
var panel_body: Interact
var spawn := Transform3D()
var lamps: Array[OmniLight3D] = []
## The browser renderer adds lights up brighter, so they shine a bit less there.
var _dim := 0.78 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0
var _bulbs: Array[MeshInstance3D] = []
var _shades := 0
var _middle: Node3D


static func create(parent: Node3D, f: Dictionary) -> Room:
	var r := Room.new()
	r.floor_data = f
	r.w = f.room.x
	r.d = f.room.y
	parent.add_child(r)
	r._shell()
	r._panel()
	r._furnish()
	r._decor()
	r._lights()
	r.spawn = Transform3D(Basis(), Vector3(0.6, 0.05, r.d / 2 - 1.5))
	return r


# ------------------------------------------------------------------ shell

func _shell() -> void:
	var themes := {
		"office": Look.WALL, "lab": Color("24504A"), "split": Color("2A4B52"), "cafe": Color("35504A"), "core": Color("1A3338"),
		"home": Color("3E5148"), "shop": Color("2B4A55"), "clinic": Color("3B5F60"),
	}
	var wall: Color = themes.get(floor_data.theme, Look.WALL)
	var ground: Color = Color("55656A") if floor_data.theme in ["office", "lab", "clinic", "split"] else (Color("6B4C36") if floor_data.theme in ["cafe", "home", "shop"] else Color("2F3B40"))
	var floor_tex := "wood" if floor_data.theme in ["cafe", "home", "shop"] else "floor"
	Kit.box(self, Vector3(w, 0.1, d), Vector3(0, -0.05, 0), Look.mat(ground, floor_tex, 0.0, 0.5), 0.0)
	Kit.box(self, Vector3(w, 0.1, d), Vector3(0, H + 0.05, 0), Look.mat(Color("16292B"), "grime", 0.0, 0.7), 0.0)
	Kit.solid(self, Vector3(w + 2, 0.4, d + 2), Vector3(0, -0.2, 0))
	for side in [[Vector3(0, 0, -d / 2), w, 0.0], [Vector3(0, 0, d / 2), w, PI], [Vector3(-w / 2, 0, 0), d, PI / 2], [Vector3(w / 2, 0, 0), d, -PI / 2]]:
		var n := Node3D.new()
		n.position = side[0]
		n.rotation.y = side[2]
		add_child(n)
		var L: float = side[1]
		Kit.box(n, Vector3(L + 0.2, 1.1, 0.1), Vector3(0, 0.55, -0.05), Look.mat(wall.lightened(0.10), "tile", 0.0, 1.0), 0.0)
		Kit.box(n, Vector3(L + 0.2, H - 1.1, 0.1), Vector3(0, 1.1 + (H - 1.1) / 2, -0.05), Look.mat(wall, "grime", 0.0, 0.8), 0.0)
		Kit.box(n, Vector3(L, 0.07, 0.05), Vector3(0, 1.12, 0.02), Look.mat(wall.darkened(0.35)), 0.01)
		Kit.box(n, Vector3(L, 0.12, 0.04), Vector3(0, 0.06, 0.015), Look.mat(wall.darkened(0.5)), 0.01)
		Kit.box(n, Vector3(L, 0.10, 0.06), Vector3(0, H - 0.05, 0.02), Look.mat(wall.darkened(0.45)), 0.01)
		Kit.solid(n, Vector3(L + 0.4, H, 0.3), Vector3(0, H / 2, -0.14))
	# Ceiling beams and one fat pipe, so looking up is not boring.
	for i in 3:
		Kit.box(self, Vector3(w, 0.14, 0.12), Vector3(0, H - 0.07, -d / 2 + d * (i + 1) / 4.0), Look.mat(Color("122224")), 0.01)
	_pipe([Vector3(-w / 2, H - 0.32, d / 2 - 0.5), Vector3(w / 2, H - 0.32, d / 2 - 0.5)], 0.07, Color("6B4E3A"))


func _pipe(pts: Array, r: float, c: Color) -> void:
	Kit.mesh(self, Kit.tube(PackedVector3Array(pts), r, 8), Vector3.ZERO, Look.mat(c))


# ------------------------------------------------------------------ wall panel

func _panel() -> void:
	var p := Node3D.new()
	p.position = Vector3(0, PANEL_Y, -d / 2 + 0.02)
	add_child(p)
	Kit.box(p, Vector3(PANEL.x + 0.12, PANEL.y + 0.12, 0.06), Vector3(0, 0, 0.0), Look.mat(Look.METAL), 0.03)
	Kit.box(p, Vector3(PANEL.x, PANEL.y, 0.05), Vector3(0, 0, 0.03), Look.mat(Look.WALL_DARK.lightened(0.04), "grime", 0.0, 1.2), 0.01)
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			var s := Kit.cyl(p, 0.03, 0.02, Vector3(x * (PANEL.x / 2 - 0.06), y * (PANEL.y / 2 - 0.06), 0.06), Look.mat(Look.METAL.lightened(0.2)), 6)
			s.rotation.x = PI / 2
	panel_body = Interact.make(p, "panel", Vector3(PANEL.x, PANEL.y, 0.06), Vector3(0, 0, 0.02))
	# Hazard tape along the bottom.
	for i in 22:
		var t := Kit.box(p, Vector3(0.075, 0.03, 0.004), Vector3(-1.58 + i * 0.15, -0.84, 0.056), Look.mat(Look.AMBER.darkened(0.35)), 0.0)
		t.rotation.z = 0.5

	# Row of wall sockets, one for each device in the room.
	var jacks: Array = floor_data.devices.filter(func(x: Dictionary) -> bool: return x.type == "jack")
	var gap := minf(0.46, 3.1 / maxf(jacks.size(), 1))
	Kit.box(p, Vector3(PANEL.x - 0.16, 0.38, 0.03), Vector3(0, 0.79, 0.06), Look.mat(Look.CABINET.lightened(0.03)), 0.012)
	for i in jacks.size():
		var x := (i - (jacks.size() - 1) / 2.0) * gap
		Kit.box(p, Vector3(gap - 0.05, 0.31, 0.03), Vector3(x, 0.79, 0.075), Look.mat(Look.WALL.lightened(0.14)), 0.012)
		Kit.box(p, Vector3(gap - 0.09, 0.075, 0.01), Vector3(x, 0.885, 0.094), Look.mat(Look.PAPER), 0.0)
		var label: String = jacks[i].name.trim_suffix(" socket")
		var l := Kit.text(p, label, Vector3(x, 0.885, 0.1), 0.0333, Look.INK, true)
		var wide := label.length() * 0.030
		if wide > gap - 0.11:
			l.pixel_size *= (gap - 0.11) / wide
		var port := Port.create(p, jacks[i].id, 1, Vector3(x, 0.745, 0.10), true)
		jack_ports[jacks[i].id] = {1: port}

	# Bays for switches and routers.
	var n: int = floor_data.bay_count
	for i in n:
		var pos := Vector3(-0.80 if i % 2 == 0 else 0.80, (0.10 if n == 2 else (0.27 if i < 2 else -0.42)), 0.06)
		Kit.box(p, Vector3(1.52, 0.50, 0.02), pos, Look.mat(Look.CABINET), 0.01)
		for x in [-0.72, 0.72]:
			Kit.box(p, Vector3(0.05, 0.44, 0.03), pos + Vector3(x, 0, 0.01), Look.mat(Look.METAL.darkened(0.3)), 0.006)
		Kit.text(p, "BAY %d" % (i + 1), pos + Vector3(0, 0.0, 0.016), 0.0667, Look.METAL.darkened(0.1))
		bays.append(Interact.make(p, "bay", Vector3(1.5, 0.48, 0.05), pos, {"bay": i}))
	if n == 2:
		_doodles(p)


## Sticky notes and scribbles in the space under the bays.
func _doodles(p: Node3D) -> void:
	var bits := [["CHECK THE\nCABLE FIRST", Look.PAPER, -1.2, 0.06], ["PING =\nHELLO?", Color("F2C76E"), -0.55, -0.05], ["DO NOT\nTOUCH", Color("E88B7A"), 0.75, 0.04], ["TEA 16:00", Color("9FD0B8"), 1.3, -0.06]]
	for b in bits:
		var n := Node3D.new()
		n.position = Vector3(b[2], -0.48, 0.06)
		n.rotation.z = b[3]
		p.add_child(n)
		Kit.box(n, Vector3(0.42, 0.26, 0.006), Vector3.ZERO, Look.mat(b[1]), 0.0)
		Kit.text(n, b[0], Vector3(0, 0, 0.006), 0.0333, Look.INK)


# ------------------------------------------------------------------ desks, racks, sockets, pipes

## Seat names: L/R + number along the side walls, BL/BR racks on the back wall.
func _seat(code: String) -> Transform3D:
	if code == "BR":
		return Transform3D(Basis(), Vector3(minf(2.65, w / 2 - 0.85), 0, -d / 2))
	if code == "BL":
		return Transform3D(Basis(), Vector3(-2.75, 0, -d / 2))
	var i := code.substr(1).to_int()
	var z := -d / 2 + 2.05 + i * 2.3
	if code[0] == "L":
		return Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-w / 2, 0, z))
	return Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(w / 2, 0, z))


func _furnish() -> void:
	var k := 0
	for f in floor_data.devices:
		if not f.has("seat"):
			continue
		var xf := _seat(f.seat)
		var spot := Node3D.new()
		add_child(spot)
		spot.transform = xf
		if f.type == "server":
			seats[f.id] = xf
			_outlet(f.id, spot, Vector3(0.60 if f.seat == "BR" else -0.60, 1.15, 0.03), f.name, k)
		else:
			Kit.prop(spot, "desk", Vector3(0, 0, 0.62), 0.0, 2.0)
			Kit.solid(spot, Vector3(1.46, 0.78, 1.1), Vector3(0, 0.39, 0.6))
			Kit.prop(spot, "chairDesk", Vector3(-0.25, 0, 1.55), PI + 0.5 * sin(k * 2.1), 2.0, {"carpet": [Color("A8503F"), Color("2F6F7A"), Color("8A7A3E")][k % 3]})
			Kit.box(spot, Vector3(0.44, 0.03, 0.16), Vector3(0, 0.785, 0.95), Look.mat(Look.BEIGE), 0.008)
			Kit.box(spot, Vector3(0.40, 0.012, 0.12), Vector3(0, 0.80, 0.95), Look.mat(Look.BEIGE_DARK, "vent", 0.0, 3.0), 0.002)
			if f.type == "laptop":
				seats[f.id] = xf * Transform3D(Basis(), Vector3(0, 0.765, 0.55))
				if k % 2 == 0:
					Kit.prop(spot, "plantSmall1", Vector3(-0.55, 0.765, 0.35), 0.0, 1.3)
			else:
				seats[f.id] = xf * Transform3D(Basis(), Vector3(0, 0.765, 0.46))
				_outlet(f.id, spot, Vector3(1.0, 0.55, 0.03), f.name, k)
				if k % 2 == 1:
					Kit.prop(spot, "books", Vector3(-0.55, 0.765, 0.4), 0.6, 1.4)
				else:
					Kit.prop(spot, "plantSmall2", Vector3(-0.56, 0.765, 0.35), 0.0, 1.3)
		k += 1
	if floor_data.ap_spot != "":
		var spot := Node3D.new()
		add_child(spot)
		spot.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(1.9, 0, d / 2))
		Kit.box(spot, Vector3(0.48, 0.32, 0.03), Vector3(0, 1.85, 0.015), Look.mat(Look.METAL), 0.01)
		Kit.text(spot, "WI-FI MOUNT", Vector3(0, 1.62, 0.03), 0.04, Look.PAPER)
		ap_spot = Interact.make(spot, "apspot", Vector3(0.5, 0.34, 0.12), Vector3(0, 1.85, 0.06))
		seats["ap1"] = spot.transform * Transform3D(Basis(), Vector3(0, 1.85, 0.03))
		_outlet("ap1", spot, Vector3(0.62, 1.45, 0.03), "WI-FI", k)


## Wall socket next to a device, and the pipe that carries its wire to the panel.
func _outlet(dev: String, spot: Node3D, at: Vector3, label: String, lane: int) -> void:
	var jack := "j_" + dev
	Kit.box(spot, Vector3(0.20, 0.27, 0.03), at + Vector3(0, 0.01, -0.015), Look.mat(Look.BEIGE), 0.012)
	Kit.text(spot, label, at + Vector3(0, 0.112, 0.004), 0.021, Look.INK, true)
	var port := Port.create(spot, jack, 0, at)
	jack_ports[jack][0] = port
	var end: Vector3 = spot.transform * at
	var start: Vector3 = jack_ports[jack][1].global_position
	var y := H - 0.20 - 0.065 * _shades
	var off := 0.07
	_shades += 1
	var back := -d / 2 + off
	var pts: Array[Vector3] = []
	pts.append(Vector3(end.x, end.y + 0.1, end.z))
	if absf(end.z + d / 2) < 0.3:                      # on the back wall already
		pts.append(Vector3(end.x, y, back))
	elif absf(end.z - d / 2) < 0.3:                    # front wall: go round the nearer side
		var sx := (w / 2 - off) * signf(end.x)
		pts.append(Vector3(end.x, y, d / 2 - off))
		pts.append(Vector3(sx, y, d / 2 - off))
		pts.append(Vector3(sx, y, back))
	else:
		var sx := (w / 2 - off) * signf(end.x)
		pts.append(Vector3(sx, y, end.z))
		pts.append(Vector3(sx, y, back))
	pts.append(Vector3(start.x, y, back))
	pts.append(Vector3(start.x, PANEL_Y + PANEL.y / 2, back))
	pts[0].x = clampf(pts[0].x, -w / 2 + off, w / 2 - off)
	pts[0].z = clampf(pts[0].z, back, d / 2 - off)
	_pipe(pts, 0.021, [Color("7C8B8A"), Color("8A6B4A"), Color("5E7F7A")][lane % 3])
	for i in range(1, pts.size() - 1):                 # chunky elbows
		Kit.box(self, Vector3.ONE * 0.075, pts[i], Look.mat(Look.METAL.darkened(0.2)), 0.02)
	var full := PackedVector3Array([end])
	full.append_array(PackedVector3Array(pts))
	full.append(start)
	conduits[jack] = full


# ------------------------------------------------------------------ decoration

func _decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(floor_data.title)
	var fl := Vector3(-w / 2 + 0.7, 0, d / 2 - 0.5)
	var fr := Vector3(w / 2 - 0.7, 0, d / 2 - 0.5)
	# Door.
	var door := Node3D.new()
	door.position = Vector3(0.0, 0, d / 2)
	door.rotation.y = PI
	add_child(door)
	Kit.box(door, Vector3(1.15, 2.2, 0.08), Vector3(0, 1.1, 0.02), Look.mat(Look.METAL.darkened(0.35)), 0.02)
	Kit.box(door, Vector3(0.95, 2.05, 0.08), Vector3(0, 1.03, 0.05), Look.mat(Color("7A4A38"), "grime"), 0.02)
	Kit.box(door, Vector3(0.35, 0.5, 0.02), Vector3(0, 1.5, 0.095), Look.mat(Color("F2C76E"), "", 0.7), 0.01)
	Kit.box(door, Vector3(0.14, 0.04, 0.06), Vector3(0.36, 1.0, 0.11), Look.mat(Look.AMBER.darkened(0.2)), 0.01)
	Kit.box(door, Vector3(0.62, 0.20, 0.06), Vector3(0, 2.45, 0.04), Look.mat(Color("123A25")), 0.01)
	Kit.text(door, "EXIT", Vector3(0, 2.45, 0.075), 0.09, Look.GREEN, true)
	# Night windows on the side walls, between the desks.
	for s in [-1.0, 1.0]:
		if d > 7.5:
			_window(Vector3(s * w / 2, 1.95, -d / 2 + 3.2), PI / 2 * -s)
	var posters := [["PING FIRST\nPANIC LATER", Color("C9743C")], ["LABEL\nYOUR\nCABLES", Color("3F7F86")], ["IS IT\nPLUGGED IN?", Color("B5483E")], ["KEEP CALM\nCHECK P1", Color("5C7A3F")]]
	var pick: Array = posters[rng.randi() % 4]
	_poster(Vector3(-2.2 if floor_data.ap_spot == "" else -1.6, 1.8, d / 2), PI, pick[0], pick[1])
	if floor_data.theme != "split":
		var other: Array = posters[(rng.randi() + 2) % 4]
		_poster(Vector3(-w / 2, 1.9, d / 2 - 1.1), PI / 2, other[0], other[1])
	match floor_data.theme:
		"cafe", "home":
			Kit.prop(self, "loungeSofa", fl + Vector3(0.5, 0, 0.0), PI, 2.0)
			Kit.solid(self, Vector3(2.0, 0.9, 0.9), fl + Vector3(0.5, 0.45, 0))
			Kit.prop(self, "sideTableDrawers", fr + Vector3(0.1, 0, 0), PI, 2.0)
			Kit.prop(self, "kitchenCoffeeMachine" if floor_data.theme == "cafe" else "televisionVintage", fr + Vector3(0.1, 0.72, 0.05), PI, 1.6)
			Kit.solid(self, Vector3(0.9, 1.0, 0.8), fr + Vector3(0.1, 0.5, 0))
			Kit.prop(self, "rugRound", Vector3(0, 0.005, 0.8), 0, 2.4)
		"shop":
			for i in 2:
				Kit.prop(self, "bookcaseOpen", fl + Vector3(i * 0.9, 0, 0.1), PI, 2.0)
			Kit.solid(self, Vector3(1.8, 1.8, 0.6), fl + Vector3(0.45, 0.9, 0.1))
			Kit.prop(self, "cardboardBoxClosed", fr, 0.4, 2.0)
			Kit.prop(self, "cardboardBoxOpen", fr + Vector3(-0.5, 0, 0.1), 0.1, 2.0)
			Kit.solid(self, Vector3(1.0, 0.6, 0.6), fr + Vector3(-0.2, 0.3, 0))
		"core":
			for x in [fl.x, fl.x + 0.95, fr.x]:
				var n := Node3D.new()
				n.position = Vector3(x, 0, d / 2)
				n.rotation.y = PI
				add_child(n)
				_dummy_rack(n, rng)
		_:
			Kit.prop(self, "bookcaseClosedDoors", fl + Vector3(0, 0, 0.1), PI, 2.0)
			Kit.solid(self, Vector3(0.9, 1.8, 0.6), fl + Vector3(0, 0.9, 0.1))
			Kit.prop(self, "pottedPlant", fr, 0, 2.0)
			Kit.solid(self, Vector3(0.5, 1.0, 0.5), fr + Vector3(0, 0.5, 0))
			Kit.prop(self, "trashcan", fl + Vector3(0.95, 0, 0.1), 0, 0.7)
			if floor_data.theme != "split":
				Kit.prop(self, "rugRectangle", Vector3(0, 0.005, 0.6), 0, 1.9, {"carpet": Color("2F5F62"), "carpetDarker": Color("234749")})
	Kit.prop(self, "cardboardBoxClosed", Vector3(-1.45, 0, -d / 2 + 0.45), 0.3, 1.5)
	if floor_data.zones.size() == 2:
		_divider()
	# A note from the last technician, taped up next to the panel.
	if not floor_data.notes.is_empty():
		var note := Interact.make(self, "note", Vector3(0.28, 0.34, 0.06), Vector3(-2.06, 1.5, -d / 2 + 0.02), {"text": floor_data.notes[0]})
		note.rotation.z = 0.08
		Kit.box(note, Vector3(0.22, 0.28, 0.008), Vector3.ZERO, Look.mat(Color("F2D98A")), 0.0)
		Kit.box(note, Vector3(0.10, 0.035, 0.01), Vector3(0, 0.14, 0.003), Look.mat(Look.BEIGE_DARK), 0.0)
		for i in 5:
			Kit.box(note, Vector3(0.15 - 0.02 * (i % 3), 0.008, 0.004), Vector3(-0.01, 0.07 - i * 0.035, 0.005), Look.mat(Look.INK), 0.0)


func _window(pos: Vector3, turn: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = turn
	add_child(n)
	Kit.box(n, Vector3(1.4, 0.95, 0.06), Vector3(0, 0, 0.0), Look.mat(Color("3B2C22")), 0.02)
	Kit.box(n, Vector3(1.26, 0.81, 0.02), Vector3(0, 0, 0.03), Look.mat(Color("0A1424")), 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(pos)
	for i in 9:                          # skyline with a few lit windows
		var h := rng.randf_range(0.18, 0.55)
		var x := -0.56 + i * 0.14
		Kit.box(n, Vector3(0.13, h, 0.004), Vector3(x, -0.4 + h / 2, 0.042), Look.mat(Color("13243A")), 0.0)
		for k in 3:
			if rng.randf() < 0.7:
				Kit.box(n, Vector3(0.022, 0.03, 0.004), Vector3(x + rng.randf_range(-0.04, 0.04), -0.36 + rng.randf() * (h - 0.08), 0.045), Look.mat([Look.AMBER, Look.CYAN][rng.randi() % 2], "", 1.2), 0.0)
	Kit.cyl(n, 0.06, 0.004, Vector3(0.36, 0.24, 0.042), Look.mat(Color("F4EFD0"), "", 1.2), 10).rotation.x = PI / 2
	Kit.box(n, Vector3(0.035, 0.81, 0.03), Vector3(0, 0, 0.05), Look.mat(Color("3B2C22")), 0.004)
	Kit.box(n, Vector3(1.26, 0.035, 0.03), Vector3(0, 0, 0.05), Look.mat(Color("3B2C22")), 0.004)


func _poster(pos: Vector3, turn: float, words: String, c: Color) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = turn
	add_child(n)
	Kit.box(n, Vector3(0.62, 0.84, 0.01), Vector3(0, 0, 0.008), Look.mat(Look.PAPER), 0.0)
	Kit.box(n, Vector3(0.56, 0.78, 0.01), Vector3(0, 0, 0.011), Look.mat(c), 0.0)
	var longest := 1
	for part in words.split("\n"):
		longest = maxi(longest, part.length())
	Kit.text(n, words, Vector3(0, 0.12, 0.02), minf(0.062, 0.46 / longest), Look.PAPER, true)
	Kit.box(n, Vector3(0.18, 0.13, 0.01), Vector3(0, -0.23, 0.014), Look.mat(Look.PAPER), 0.0)
	Kit.box(n, Vector3(0.12, 0.07, 0.01), Vector3(0, -0.225, 0.017), Look.mat(c.darkened(0.5)), 0.0)


func _dummy_rack(n: Node3D, rng: RandomNumberGenerator) -> void:
	Kit.box(n, Vector3(0.8, 2.1, 0.6), Vector3(0, 1.05, 0.3), Look.mat(Look.CABINET.lightened(0.05), "grime"), 0.02)
	for i in 9:
		Kit.box(n, Vector3(0.66, 0.17, 0.03), Vector3(0, 0.22 + i * 0.2, 0.61), Look.mat(Color("2A3A3C") if i % 2 == 0 else Color("33474A"), "vent" if i % 3 == 0 else ""), 0.01)
		for k in 4:
			if rng.randf() < 0.6:
				Kit.box(n, Vector3(0.02, 0.014, 0.01), Vector3(0.08 + k * 0.05, 0.25 + i * 0.2, 0.63), Look.mat([Look.GREEN, Look.CYAN, Look.AMBER][rng.randi() % 3], "", 1.8), 0.0)
	Kit.solid(n, Vector3(0.8, 2.1, 0.6), Vector3(0, 1.05, 0.3))


func _divider() -> void:
	var z0 := -d / 2 + 3.4
	var z1 := d / 2 - 2.4
	var mid := (z0 + z1) / 2
	Kit.box(self, Vector3(0.10, 1.0, z1 - z0), Vector3(0, 0.5, mid), Look.mat(Color("5F412D"), "wood"), 0.02)
	Kit.box(self, Vector3(0.12, 0.05, z1 - z0 + 0.04), Vector3(0, 1.02, mid), Look.mat(Look.METAL), 0.01)
	Kit.solid(self, Vector3(0.2, 1.2, z1 - z0), Vector3(0, 0.6, mid))
	for s in [-1.0, 1.0]:
		var n := Node3D.new()
		n.position = Vector3(s * (w / 2 - 0.02), 2.35, d / 2 - 3.0)
		n.rotation.y = -s * PI / 2
		add_child(n)
		Kit.box(n, Vector3(1.3, 0.30, 0.04), Vector3.ZERO, Look.mat(Color("8A3B3B") if s < 0 else Color("2F6F7A")), 0.01)
		Kit.text(n, floor_data.zones[0 if s < 0 else 1], Vector3(0, 0, 0.025), 0.13, Look.PAPER, true)
		Kit.prop(self, "rugRectangle", Vector3(s * w * 0.26, 0.005, 0.4), PI / 2, 1.5, {"carpet": Color("7C382F") if s < 0 else Color("2F5F62"), "carpetDarker": Color("5E2A24") if s < 0 else Color("234749")})


# ------------------------------------------------------------------ lamps

func _lights() -> void:
	var spots := [Vector3(-w * 0.27, 0, d * 0.16), Vector3(w * 0.27, 0, d * 0.16), Vector3(0, 0, -d * 0.22)]
	for i in spots.size():
		var p: Vector3 = spots[i]
		p.y = H - 0.62
		var shade := Node3D.new()
		add_child(shade)
		if i == 2:
			_middle = shade
		Kit.cyl(shade, 0.012, 0.5, p + Vector3(0, 0.36, 0), Look.mat(Look.CABINET), 5)
		Kit.cyl(shade, 0.24, 0.17, p + Vector3(0, 0.05, 0), Look.mat(Color("2F6B66")), 10, 0.07)
		_bulbs.append(Kit.cyl(shade, 0.10, 0.05, p + Vector3(0, -0.04, 0), Look.mat(Color("FFE2AE"), "", 2.0), 8))
		var l := OmniLight3D.new()
		l.position = p + Vector3(0, -0.12, 0)
		l.light_color = Color("FFCF96")
		l.omni_range = 7.5
		l.omni_attenuation = 1.1
		l.light_specular = 0.0
		l.shadow_enabled = i == 2
		l.shadow_bias = 0.06
		add_child(l)
		lamps.append(l)
	# Small work light that always shines on the panel.
	var s := SpotLight3D.new()
	s.position = Vector3(0, 2.9, -d / 2 + 1.7)
	s.rotation.x = deg_to_rad(-42)
	s.spot_range = 5.0
	s.spot_angle = 52.0
	s.light_energy = 2.4 * _dim
	s.light_color = Color("D8FFF6")
	s.light_specular = 0.0
	add_child(s)
	set_mood(0.42)


## 0.4 = trouble, 1.0 = everything works.
func set_mood(v: float) -> void:
	for i in lamps.size():
		set_lamp(i, v)


func set_lamp(i: int, v: float) -> void:
	lamps[i].light_energy = 2.1 * v * _dim
	_bulbs[i].material_override = Look.mat(Color("FFE2AE") if v > 0.2 else Color("5A4A34"), "", 2.2 if v > 0.7 else (0.9 if v > 0.2 else 0.0))


## The lamp in front of the panel would block the view while working on it.
func show_middle_lamp(on: bool) -> void:
	_middle.visible = on


func flicker() -> void:
	if Game.settings.reduced_motion:
		set_mood(0.42)
		return
	var t := create_tween()
	for v in [0.1, 0.8, 0.05, 0.5, 0.0, 0.42]:
		t.tween_callback(set_mood.bind(v))
		t.tween_interval(0.09)
