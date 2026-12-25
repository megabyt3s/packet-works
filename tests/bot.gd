extends Control
## Plays one floor in the real scene, using the same functions the mouse and keys trigger.
## args: test bot <floor> [folder for screenshots]
## Floors 0-5 are the story, 6 and up are endless floors.

var lv
var bad := 0
var shots := ""
var id := 0
var at := ""                          # the last screenshot asked for


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	# PW_SET="reduced_motion=1,text_size=3" tries other settings.
	for pair in OS.get_environment("PW_SET").split(",", false):
		var kv := pair.split("=")
		Game.settings[kv[0]] = int(kv[1]) if kv[1].is_valid_int() else kv[1]
	Game.apply_settings()
	id = a[2].to_int()
	shots = a[3] if a.size() > 3 else ""
	if shots == "":
		Engine.time_scale = 16.0
	else:
		Engine.time_scale = 2.5
	if id <= 5:
		Game.job = {"mode": "story", "floor": id}
	else:
		Game.run = {"floor": id, "seed": 77 + id, "money": 100, "complaints": 0, "score": 0}
		Game.job = {"mode": "endless", "floor": id}
	lv = load("res://scenes/level.tscn").instantiate()
	add_child(lv)
	get_tree().create_timer(50.0, true, false, true).timeout.connect(func() -> void:
		print("BOT floor %d: TIMEOUT in phase %s mode %s after shot %s, frames drawn %d of %d, can draw %s, window mode %d" % [id, lv.phase, lv.mode, at,
			Engine.get_frames_drawn(), Engine.get_process_frames(), DisplayServer.window_can_draw(), DisplayServer.window_get_mode()])
		get_tree().quit(1))
	await wait(0.6)
	await shot("start")
	await play()
	print("BOT floor %d: %s  phase=%s stars=%d mistakes=%d money=%d faults=%s" % [id, "OK" if bad == 0 else "%d PROBLEMS" % bad, lv.phase,
		lv.star_count(), lv.mistakes, lv.money, lv.broken.map(func(b: Dictionary) -> String: return b.kind)])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	get_tree().quit(1 if bad > 0 else 0)


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func shot(name: String) -> void:
	if shots == "":
		return
	at = name
	if DisplayServer.window_can_draw():
		await RenderingServer.frame_post_draw
	else:
		RenderingServer.force_draw(false)     # a minimized window draws nothing by itself
	get_viewport().get_texture().get_image().save_png("%s/f%d_%s.png" % [shots, id, name])


func expect(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  BOT floor %d PROBLEM: %s" % [id, what])


func link(w: Array) -> void:
	if lv.training:
		lv.training.has_reel = true
	var a: Port = lv.port_of(w[0], w[1])
	var b: Port = lv.port_of(w[2], w[3])
	lv.held = null
	lv.use(a)
	expect(lv.held == a, "cable starts at %s:%d" % [w[0], w[1]])
	expect(lv.try_connect(b), "cable %s" % [w])


## Puts everything the way the plan says, by plugging, typing and buying.
func repair() -> void:
	var f: Dictionary = lv.f
	for d in lv.sim.devices.values():
		if d.dead:
			for i in d.ports:
				lv.unplug(d.id, i)
			lv.take_out(d.id)
			lv.sell(lv.bag.size() - 1)
			expect(lv.buy(d.type), "buy a replacement")
			lv.mount(d.type, free_bay())
	for b in f.buy:
		if not lv.sim.devices.has(b.id):
			expect(lv.buy(b.type), "buy " + b.type)
			var got: String = lv.mount(b.type, free_bay() if b.type != "ap" else -1)
			expect(got == b.id, "mounted %s as %s" % [b.id, got])
	for d in lv.sim.devices.values():
		if not d.power:
			lv.toggle_power(d.id)
		if f.plan.has(d.id):
			lv.sim.configure(d, f.plan[d.id])
	var want: Array = f.get("right_wires", f.wires) + f.solve
	for l in lv.sim.links.duplicate():
		var fine := want.any(func(w: Array) -> bool: return (w[0] == l.a and w[1] == l.ap and w[2] == l.b and w[3] == l.bp) or (w[0] == l.b and w[1] == l.bp and w[2] == l.a and w[3] == l.ap))
		if l.state == "loose" and fine:
			lv.use(lv.port_of(l.a, l.ap))
		elif not fine or l.state == "broken":
			lv.unplug(l.a, l.ap)
	for w in want:
		if lv.sim.link_at(w[0], w[1]).is_empty():
			link(w)
	lv.refresh()


func free_bay() -> int:
	for b in lv.f.bay_count:
		if not lv.f.bays.has(b):
			return b
	return -1


func test_all(tag: String) -> void:
	for i in lv.f.goals.size():
		if lv.goals_ok[i] or lv.phase in ["done", "listener"]:
			continue
		var g: Dictionary = lv.f.goals[i]
		var before: String = lv.phase
		lv.test_and_ride(g.src, g.target, g.service)
		if shots != "" and i == 0:
			await wait(1.7)
			await shot("ride_" + tag)
			lv.ride.hurry = true
		while lv.mode == "ride":
			await get_tree().process_frame
			lv.ride.hurry = true
		await wait(0.4)
		if lv.phase == before:
			expect(lv.goals_ok[i], "goal %d works: %s" % [i, lv.last_result.code])


func play() -> void:
	if lv.training:
		lv.training.free = true
	expect(Hints.next(lv).length() > 10, "a first hint")
	print("  hint: ", Hints.next(lv))
	if shots != "":
		# A failing ride first, to see the failure card.
		var g: Dictionary = lv.f.goals[0]
		lv.test_and_ride(g.src, g.target, g.service)
		while lv.mode == "ride":
			await get_tree().process_frame
		await wait(0.5)
		await shot("failed")
		for c in lv.get_children():
			if c is Control and c.get_child_count() == 2 and c.get_child(0) is ColorRect:
				c.queue_free()
		await wait(0.3)
	repair()
	expect(lv.money >= 0, "money stays positive")
	if shots != "":
		lv.enter_panel()
		await wait(0.8)
		await shot("panel")
		for a in ["tickets", "shop", "config", "terminal", "map"]:
			lv.tablet.open(a)
			if a == "terminal":
				lv.tablet.command("ping " + lv.f.goals[0].target)
				lv.tablet.open(a)
			await wait(0.5)
			await shot("tab_" + a)
		lv.tablet.close()
		lv.leave_panel()
		await wait(0.6)
	await test_all("build")
	var guard := 0
	while lv.phase == "fix" and guard < 3:
		guard += 1
		await wait(0.8)
		expect(lv.goals_ok.has(false), "the fault stops at least one request")
		if guard == 1:
			print("  fix hint: ", Hints.next(lv))
			await shot("fix")
		repair()
		await test_all("fix")
	await wait(0.5)
	if lv.phase == "listener":
		lv.unplug("box1", 0)
	await wait(1.5)
	expect(lv.phase == "done", "floor finishes, phase is " + lv.phase)
	expect(lv.mistakes == 0, "no wrong connections counted")
	expect(lv.mode == "over", "results are shown, mode is " + lv.mode)
	await wait(1.6)
	await shot("results")
	if id <= 5:
		expect(Game.is_done(id) and Game.stars(id) >= 2, "progress is stored")
		var kept := Game.save_path
		expect(FileAccess.file_exists(kept), "save file exists")
