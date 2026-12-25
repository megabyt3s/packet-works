class_name StageSet
extends RefCounted
## Dresses a room with working devices and cables, for the title screen and the story panels.

static func build(view: PixelView, f: Dictionary, tangled := false) -> Dictionary:
	var sim := Floors.build_sim(f)
	Floors.solve_sim(f, sim)
	var room := Room.create(view.world, f)
	var views := {}
	var bay := 0
	for id in sim.devices:
		var d: Dictionary = sim.devices[id]
		if d.type == "jack":
			continue
		var xf: Transform3D
		if room.seats.has(id):
			xf = room.seats[id]
		else:
			while f.bays.has(bay) and f.bays[bay] != id and not f.bays.values().has(id):
				bay += 1
			var at := bay
			for b in f.bays:
				if f.bays[b] == id:
					at = b
			if not f.bays.values().has(id):
				f.bays[at] = id
			xf = room.bays[at].global_transform.translated(Vector3(0, 0, 0.01))
		views[id] = DeviceView.create(view.world, d, xf)
		views[id].set_screen("warn" if tangled else "ok", "OFFLINE" if tangled else "ONLINE")
	var ports := []
	for l in sim.links:
		var ends := []
		for e in [[l.a, l.ap], [l.b, l.bp]]:
			ends.append(room.jack_ports[e[0]][e[1]] if room.jack_ports.has(e[0]) else views[e[0]].ports[e[1]])
		if tangled and ends[0].in_panel:
			ports.append_array(ends)
			continue
		if f.get("unplugged", "") in [l.a, l.b]:
			views[f.unplugged].set_power(false)
			continue
		_cable(view, ends[0], ends[1], Look.CABLES.values()[l.id % 4], l.id % 7)
	if tangled:                          # the same plugs, joined to all the wrong partners
		for v in views.values():
			for p in v.ports.values():
				if p.in_panel and not p in ports:
					ports.append(p)
		var half := ports.size() / 2
		for i in half:
			_cable(view, ports[i], ports[ports.size() - 1 - (i * 3) % half], Look.CABLES.values()[i % 5], i)
	return {"room": room, "views": views, "sim": sim}


static func _cable(view: PixelView, a: Port, b: Port, c: Color, lane: int) -> void:
	var k := Cable.create(view.world, c, lane)
	k.span(a.tip(), a.normal(), b.tip(), b.normal())
	a.set_led("ok")
	b.set_led("ok")
