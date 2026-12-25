class_name TowerModel
extends Node3D
## The Packet Works tower at night, one block per floor. Used by the story and the floor select.

const FH := 1.0                        # height of one floor
const SIZE := Vector3(4.2, 1.0, 3.4)
const COUNT := 9                       # training, five story floors and three endless ones

var _windows: Array = []               # per floor, the window meshes
var _frame: Node3D
var _beacon: MeshInstance3D
var _t := 0.0


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	_city(rng)
	for i in COUNT:
		_floor(i, rng)
	var top := COUNT * FH
	Kit.box(self, Vector3(SIZE.x + 0.3, 0.16, SIZE.z + 0.3), Vector3(0, top + 0.08, 0), Look.mat(Color("22363A")), 0.03)
	Kit.box(self, Vector3(0.9, 0.55, 0.8), Vector3(-1.2, top + 0.42, -0.3), Look.mat(Color("2A4448"), "vent", 0.0, 1.0), 0.03)
	Kit.cyl(self, 0.03, 2.2, Vector3(1.4, top + 1.2, -0.4), Look.mat(Look.METAL), 6)
	for i in 3:
		Kit.box(self, Vector3(0.7 - i * 0.18, 0.03, 0.03), Vector3(1.4, top + 1.1 + i * 0.4, -0.4), Look.mat(Look.METAL), 0.0)
	_beacon = Kit.box(self, Vector3.ONE * 0.12, Vector3(1.4, top + 2.35, -0.4), Look.mat(Look.RED, "", 1.6), 0.02)
	# Roof sign.
	for x in [-1.3, 1.3]:
		Kit.box(self, Vector3(0.05, 0.6, 0.05), Vector3(x, top + 0.4, 1.35), Look.mat(Look.METAL), 0.0)
	Kit.box(self, Vector3(3.5, 0.62, 0.10), Vector3(0, top + 0.75, 1.4), Look.mat(Look.CABINET), 0.02)
	var s := Kit.text(self, "PACKET WORKS", Vector3(0, top + 0.75, 1.46), 0.27, Look.CYAN, true)
	s.modulate = Color(0.45, 1.25, 1.35)
	_frame = Node3D.new()
	add_child(_frame)
	for y in [-0.5, 0.5]:
		Kit.box(_frame, Vector3(SIZE.x + 0.24, 0.06, SIZE.z + 0.24), Vector3(0, y * FH, 0), Look.mat(Look.AMBER, "", 0.9), 0.0)
	_frame.visible = false
	var moon := OmniLight3D.new()
	moon.position = Vector3(-7, 11, 9)
	moon.omni_range = 26
	moon.light_energy = 2.6
	moon.light_color = Color("9CC9E8")
	moon.light_specular = 0.0
	add_child(moon)
	var street := OmniLight3D.new()
	street.position = Vector3(2.6, 1.4, 3.6)
	street.omni_range = 6
	street.light_energy = 1.8
	street.light_color = Color("FFC98A")
	street.light_specular = 0.0
	add_child(street)


func _floor(i: int, rng: RandomNumberGenerator) -> void:
	var y := i * FH + FH / 2
	var tone := Color("2B5557") if i % 2 == 0 else Color("274C50")
	Kit.box(self, Vector3(SIZE.x, FH, SIZE.z), Vector3(0, y, 0), Look.mat(tone, "brick", 0.0, 0.9), 0.0)
	Kit.box(self, Vector3(SIZE.x + 0.12, 0.09, SIZE.z + 0.12), Vector3(0, y + FH / 2 - 0.03, 0), Look.mat(Color("1B3437")), 0.02)
	var list := []
	for k in 5:
		var x := -1.6 + k * 0.8
		if i == 0 and k == 2:
			Kit.box(self, Vector3(0.6, 0.8, 0.06), Vector3(x, 0.4, SIZE.z / 2 + 0.02), Look.mat(Color("7A4A38")), 0.02)
			Kit.box(self, Vector3(1.0, 0.08, 0.5), Vector3(x, 0.88, SIZE.z / 2 + 0.2), Look.mat(Color("A8503F")), 0.02)
			continue
		Kit.box(self, Vector3(0.56, 0.60, 0.04), Vector3(x, y - 0.03, SIZE.z / 2 + 0.01), Look.mat(Color("16292B")), 0.0)
		list.append(Kit.box(self, Vector3(0.48, 0.52, 0.04), Vector3(x, y - 0.03, SIZE.z / 2 + 0.02), Look.mat(Color("0C1A22")), 0.0))
		Kit.box(self, Vector3(0.04, 0.52, 0.03), Vector3(x, y - 0.03, SIZE.z / 2 + 0.04), Look.mat(Color("16292B")), 0.0)
	for k in 4:
		list.append(Kit.box(self, Vector3(0.04, 0.5, 0.46), Vector3(SIZE.x / 2 + 0.01, y - 0.03, -1.2 + k * 0.8), Look.mat(Color("0C1A22")), 0.0))
	if rng.randf() < 0.6:                # an air conditioner here and there
		Kit.box(self, Vector3(0.4, 0.26, 0.2), Vector3(-1.2 + 0.8 * rng.randi_range(0, 3), y - 0.36, SIZE.z / 2 + 0.12), Look.mat(Look.BEIGE_DARK, "vent", 0.0, 2.0), 0.02)
	_windows.append(list)


func _city(rng: RandomNumberGenerator) -> void:
	Kit.box(self, Vector3(60, 0.1, 40), Vector3(0, -0.05, -4), Look.mat(Color("18262A"), "grime", 0.0, 0.5), 0.0)
	Kit.box(self, Vector3(60, 0.04, 2.2), Vector3(0, 0.0, 5.4), Look.mat(Color("101A1D")), 0.0)
	for i in 14:
		Kit.box(self, Vector3(0.7, 0.05, 0.08), Vector3(-13 + i * 2, 0.01, 5.4), Look.mat(Color("8A8258")), 0.0)
	for i in 26:
		var h := rng.randf_range(2.0, 8.5)
		var w := rng.randf_range(1.6, 3.2)
		var p := Vector3(-19 + i * 1.5 + rng.randf(), h / 2, rng.randf_range(-15, -7))
		Kit.box(self, Vector3(w, h, 2.0), p, Look.mat([Color("12222C"), Color("162A34"), Color("0F1D27")][i % 3]), 0.0)
		for k in int(h * 1.6):
			Kit.box(self, Vector3(0.16, 0.2, 0.02), p + Vector3(rng.randf_range(-w / 2 + 0.2, w / 2 - 0.2), rng.randf_range(-h / 2 + 0.3, h / 2 - 0.3), 1.01),
				Look.mat([Color("C9914A"), Color("3E8E9A"), Color("8F7A45")][rng.randi() % 3], "", 0.35), 0.0)
	for i in 40:
		Kit.box(self, Vector3.ONE * 0.07, Vector3(rng.randf_range(-26, 26), rng.randf_range(9, 24), -20), Look.mat(Color("BFD8E0"), "", 0.8), 0.0)
	Kit.cyl(self, 1.1, 0.1, Vector3(-9, 14, -19), Look.mat(Color("F1ECCB"), "", 0.5), 14).rotation.x = PI / 2
	Kit.cyl(self, 0.05, 2.4, Vector3(2.9, 1.2, 3.9), Look.mat(Look.CABINET), 6)
	Kit.box(self, Vector3(0.4, 0.12, 0.2), Vector3(2.75, 2.4, 3.9), Look.mat(Color("FFD79A"), "", 1.4), 0.03)


## state: locked (dark), open (a single lamp) or done (lights on).
func set_floor(i: int, state: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 13 + 1
	for w in _windows[i]:
		var on := state == "done" and rng.randf() < 0.85 or state == "open" and rng.randf() < 0.25
		w.material_override = Look.mat([Color("FFC56E"), Color("FFD694"), Color("F2AE57")][rng.randi() % 3], "", 0.85) if on else Look.mat(Color("0C1A22"))


func select(i: int) -> void:
	_frame.visible = i >= 0
	_frame.position.y = (i + 0.5) * FH


func _process(d: float) -> void:
	_t += d
	_beacon.visible = fmod(_t, 1.6) < 0.8 or Game.settings.reduced_motion


## Slanted rain, for the mood.
func rain() -> void:
	var r := CPUParticles3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.012, 0.3, 0.012)
	m.material = Look.mat(Color("5E8C99"))
	r.mesh = m
	r.amount = 260
	r.lifetime = 1.3
	r.preprocess = 1.5
	r.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	r.emission_box_extents = Vector3(9, 0.5, 4)
	r.position = Vector3(1, 13, 5)
	r.direction = Vector3(-0.1, -1, 0)
	r.spread = 1.0
	r.gravity = Vector3.ZERO
	r.initial_velocity_min = 11.0
	r.initial_velocity_max = 13.0
	add_child(r)
