extends Control
## Leaves a floor in a random mess, the way a confused beginner does, and then lets Dot do every step.
## Each press of DO IT FOR ME has to finish the step it was pressed for.
## args: test doit <floor> <first seed> <seeds>

var lv
var bad := 0
var tag := ""


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var id := a[2].to_int()
	Engine.time_scale = 20.0
	get_tree().create_timer(55.0, true, false, true).timeout.connect(func() -> void:
		print("DOIT %s: TIMEOUT at %s" % [tag, lv.mentor._step if lv else {}])
		get_tree().quit(1))
	var done := 0
	for s in a[4].to_int():
		var nr := a[3].to_int() + s
		tag = "floor %d seed %d" % [id, nr]
		await play(id, nr)
		done += 1
	print("DOIT floor %d: %s, %d messes" % [id, "OK" if bad == 0 else "%d PROBLEMS" % bad, done])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	get_tree().quit(1 if bad else 0)


func fail(what: String) -> void:
	bad += 1
	print("  FAIL %s: %s" % [tag, what])


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func play(id: int, nr: int) -> void:
	if id <= 5:
		Game.job = {"mode": "story", "floor": id}
	else:
		Game.run = {"floor": id, "seed": nr, "money": 100, "complaints": 0, "score": 0}
		Game.job = {"mode": "endless", "floor": id}
	lv = load("res://scenes/level.tscn").instantiate()
	add_child(lv)
	await wait(0.4)
	var rng := RandomNumberGenerator.new()
	rng.seed = nr * 31 + id
	mess(rng, rng.randi_range(0, 9))
	var again := rng.randi_range(4, 20)
	var last := ""
	for i in 90:
		if lv.phase == "done":
			break
		if i == again:
			mess(rng, rng.randi_range(1, 5))
			last = ""
		while lv.mode == "ride" or lv.menus > 0:
			for m in lv.get_children():
				if m is Control and m.get_child_count() >= 2 and m.get_child(0) is ColorRect and not m.is_queued_for_deletion():
					m.queue_free()
			if lv.mode == "ride":
				lv.ride.skip()
			await get_tree().process_frame
		if lv.phase == "done":
			break
		var s := Hints.step(lv)
		if s.is_empty():
			fail("no step, goals %s phase %s" % [lv.goals_ok, lv.phase])
			break
		lv.mentor._step = s
		await lv.mentor._do_it()
		while lv.mode == "ride":
			lv.ride.skip()
			await get_tree().process_frame
		await wait(0.1)
		if lv.phase != "done" and s.do != "test" and not Hints.is_done(lv, s):
			fail("not done: %s | money %d bag %s bays %s" % [s, lv.money, lv.bag, lv.f.bays])
			break
		if s.do == "buy" and not lv.sim.devices.has(s.id) and lv.phase != "done":
			fail("bought but not in place: %s" % s)
			break
		if str(s) == last and s.do != "test":
			fail("the same step again: %s" % s)
			break
		last = str(s)
	if lv.phase != "done" and bad == 0:
		fail("never finished, now %s" % Hints.step(lv))
	lv.queue_free()
	await wait(0.1)


## Things a player can really do: pull, plug, type nonsense, switch off, buy too much, fill the bays.
func mess(rng: RandomNumberGenerator, n: int) -> void:
	var sim: NetSim = lv.sim
	for i in n:
		var ids: Array = sim.devices.keys()
		var d: Dictionary = sim.devices[ids[rng.randi() % ids.size()]]
		match rng.randi() % 9:
			0:
				if not sim.links.is_empty():
					var l: Dictionary = sim.links[rng.randi() % sim.links.size()]
					if l.a != "box1" and l.b != "box1":
						lv.unplug(l.a, l.ap)
			1, 2:
				var ports: Array = lv.all_ports()
				for k in 30:
					var a: Port = ports[rng.randi() % ports.size()]
					var b: Port = ports[rng.randi() % ports.size()]
					if a != b and a.in_panel == b.in_panel and sim.link_at(a.dev, a.idx).is_empty() and sim.can_link(a.dev, a.idx, b.dev, b.idx) == "":
						lv.held = null
						lv.use(a)
						lv.try_connect(b)
						break
			3:
				if d.has("ifaces") and not d.ifaces.is_empty() and d.type != "box":
					d.ifaces[rng.randi() % d.ifaces.size()].ip = ["", "1", "192.168.9.9", "10.0.0.1"][rng.randi() % 4]
			4:
				if d.type in ["pc", "server"]:
					d.gw = ["", "192.168.1.", "192.168.7.1"][rng.randi() % 3]
				if d.type == "router":
					d.routes.append({"net": "", "mask": Floors.M, "via": ""})
			5:
				if d.type in ["switch", "router"]:
					lv.toggle_power(d.id)
			6:
				lv.buy(["switch", "router"][rng.randi() % 2])
			7:
				var bay := -1
				for b in lv.room.bays.size():
					if not lv.f.bays.has(b):
						bay = b
				for g in lv.bag:
					if bay >= 0 and g.type != "ap":
						lv.mount(g.type, bay)
						break
			8:
				if d.type in ["switch", "router", "ap"]:
					for p in d.ports:
						lv.unplug(d.id, p)
					lv.take_out(d.id)
	lv.refresh()
