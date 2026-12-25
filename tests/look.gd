extends Control
## Renders a few fixed views of a floor to PNG files.  args: test look <floor> <folder>

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var f := Floors.story(a[2].to_int()) if a[2].to_int() < 6 else Endless.make(a[2].to_int(), 3)
	var sim := Floors.build_sim(f)
	Floors.solve_sim(f, sim)
	var view := PixelView.new()
	add_child(view)
	await get_tree().process_frame
	var room := Room.create(view.world, f)
	room.set_mood(1.0)
	var views := {}
	var slot := 0
	for id in sim.devices:
		var d: Dictionary = sim.devices[id]
		var xf: Transform3D
		if room.seats.has(id):
			xf = room.seats[id]
		elif d.type in ["switch", "router", "box"]:
			xf = room.bays[slot].global_transform.translated(Vector3(0, 0, 0.01))
			slot += 1
		else:
			continue
		views[id] = DeviceView.create(view.world, d, xf)
		views[id].set_screen("ok", "ONLINE")
	var port := func(id: String, p: int) -> Port: return room.jack_ports[id][p] if id.begins_with("j_") else views[id].ports[p]
	var n := 0
	for l in sim.links:
		var pa: Port = port.call(l.a, l.ap)
		var pb: Port = port.call(l.b, l.bp)
		var c := Cable.create(view.world, Look.CABLES.values()[n % 4], n)
		c.span(pa.tip(), pa.normal(), pb.tip(), pb.normal())
		pa.set_led("ok")
		pb.set_led("ok")
		n += 1
	var shots := {
		"room": [Vector3(0.6, 1.6, room.d / 2 - 0.8), Vector3(0, 1.25, -room.d / 2), 70.0],
		"panel": [Vector3(0, 1.55, -room.d / 2 + 2.9), Vector3(0, 1.55, -room.d / 2), 45.0],
		"desk": [Vector3(-room.w / 2 + 2.4, 1.55, -room.d / 2 + 1.6), Vector3(-room.w / 2 + 0.4, 0.95, -room.d / 2 + 1.9), 60.0],
		"back": [Vector3(0, 1.7, -room.d / 2 + 1.2), Vector3(0.4, 1.2, room.d / 2), 75.0],
	}
	for s in shots:
		view.cam.position = shots[s][0]
		view.cam.look_at(shots[s][1])
		view.cam.fov = shots[s][2]
		for i in 6:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [a[3], a[2], s])
	print("fps ", Engine.get_frames_per_second())
	get_tree().quit()
