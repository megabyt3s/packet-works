class_name Training
extends Pointer
## The guided course in the training room: five lessons, one small step at a time.
##
## Each step has
##   lesson  index into LESSONS
##   why     one line that explains the idea behind it
##   done    Callable, true when the step is finished
##   guide   Callable, what to do right now: {do, keys, value, at, from, ui, label}. It looks at the
##           current situation, so it also covers "walk back to the panel" or "wrong port, pull it out".
##   live    true when the step must stay true (a cable). If the player undoes it, it comes back.
##   start   optional Callable, runs once when the step begins (the repair lesson breaks things here)

const LESSONS := [
	["CABLES", [["pc", "PC"], ["cable", "CABLE"], ["todo", "WALL"]],
		"A computer talks through a cable.\nThe cable goes from the port on the computer to a socket in the wall.",
		"Follow the yellow arrow. It always shows what to use next."],
	["THE SWITCH", [["pc", "PC-1"], ["switch", "SWITCH"], ["pc", "PC-2"]],
		"Behind the wall, every socket runs to the big panel.\nThere, a switch joins devices. Everything plugged into the same switch can talk.",
		"On the panel you drag cables with the mouse."],
	["ADDRESSES", [["pc", "192.168.1.10"], ["packet", "MESSAGE"], ["pc", "192.168.1.11"]],
		"Every device needs its own number, like a house number.\nWithout one, nobody knows where to send the answer.",
		"The address plan in Tickets tells you which number goes where."],
	["THE ROUTER", [["pc", "192.168.1.10"], ["router", "ROUTER"], ["server", "192.168.2.10"]],
		"Look at the third number: 1 and 2. These are two different networks.\nA switch cannot cross over. A router is the door between them.",
		"You will buy one, mount it and connect both sides."],
	["REPAIRS", [["check", "GREEN"], ["warn", "AMBER"], ["todo", "DARK"]],
		"Every port has a light.\nGreen: it works. Blinking amber: something is wrong. Dark: nothing is plugged in.",
		"Things break on every floor. Now you learn to fix them."],
]

var free := false                      # automatic tests set this to play without the lessons

var _steps: Array = []
var _at := -1                          # the step on screen
var _best := 0                         # furthest step so far, so the number never counts down
var _lesson := -1
var _signs: Array[Node3D] = []
var _spot := Vector3(-0.6, 0, -0.6)
var _snap := {}                        # the room when the current step began


func _ready() -> void:
	_place_reel()
	_place_signs()
	setup()
	level.hud.coached(true)
	_steps = _course()
	var call: Array = level.f.talk.start
	history.append({"kind": "call", "title": "THE CALL", "text": call[0][1], "why": "", "button": "HEAR IT AGAIN",
		"redo": func() -> void: level.open_menu(Talk.open.bind(level, "start", true))})


# ------------------------------------------------------------------ the course

func _course() -> Array:
	return [
		# --- cables
		{"lesson": 0, "say": "Walk to the yellow arrow.", "why": "Click the floor to walk there, or use the keys. Hold the mouse button and drag to look around." if level.pointing() else "Move with the keys, look around with the mouse.",
			"done": func() -> bool: return _flat(level.player.global_position, _spot) < 0.8 or has_reel,
			"guide": func() -> Dictionary: return {"do": "Walk to the yellow arrow.", "keys": (["CLICK"] if level.pointing() else ["forward", "left", "back", "right"]), "at": _spot + Vector3(0, 0.1, 0), "label": "WALK HERE"}},
		{"lesson": 0, "say": "Pick up the cable reel from the table.", "why": "You need cable to connect anything.",
			"done": func() -> bool: return has_reel,
			"guide": func() -> Dictionary: return _point("Pick up the cable reel from the table.", _reel, "use", "CABLE REEL")},
		{"lesson": 0, "say": "Start a cable at the port of PC-1.", "live": true, "why": "This hole is a network port. Every device has one.",
			"done": func() -> bool: return _held("pc1") or _linked("pc1", "j_pc1"),
			"guide": func() -> Dictionary: return _room_cable("pc1")},
		{"lesson": 0, "say": "Plug the other end into the wall socket named PC-1.", "live": true, "why": "The socket says PC-1. Its wire runs up the wall to the panel.",
			"done": func() -> bool: return _linked("pc1", "j_pc1"),
			"guide": func() -> Dictionary: return _room_cable("pc1")},
		# --- switch
		{"lesson": 1, "say": "Walk to the wall panel and open it.", "why": "Every socket in this room ends at the panel.",
			"done": func() -> bool: return level.mode == "panel",
			"guide": _to_panel},
		{"lesson": 1, "say": "Drag a cable from the PC-1 socket to SWITCH-1.", "live": true, "why": "The name above each socket tells you which device is behind it.",
			"done": func() -> bool: return _linked("j_pc1", "switch1"),
			"guide": func() -> Dictionary: return _cable("Drag a cable from the PC-1 socket to SWITCH-1.", "j_pc1", 1, "switch1", -1)},
		{"lesson": 1, "say": "Drag a cable from the PC-2 socket to SWITCH-1.", "live": true, "why": "Any free switch port is fine. Now both computers share one switch.",
			"done": func() -> bool: return _linked("j_pc2", "switch1"),
			"guide": func() -> Dictionary: return _cable("Do the same for PC-2: its socket to SWITCH-1.", "j_pc2", 1, "switch1", -1)},
		# --- addresses
		{"lesson": 2, "say": "Type the IP of PC-2: 192.168.1.11", "live": true, "why": "PC-2 has no address yet. The first three numbers match PC-1: they are neighbours.",
			"done": func() -> bool: return level.sim.devices.pc2.ifaces[0].ip == "192.168.1.11",
			"guide": func() -> Dictionary: return _type("pc2", "IP", "192.168.1.11", "Type the IP of PC-2:")},
		{"lesson": 2, "say": "Test: send a message from PC-1 to PC-2.", "why": "A test sends a small message. If the answer comes back, it works.",
			"done": func() -> bool: return level.goals_ok[0],
			"guide": func() -> Dictionary: return _test(0, "Send a message from PC-1 to PC-2. Press TEST.")},
		# --- router
		{"lesson": 3, "say": "Buy a router in the Shop.", "live": true, "why": "The Shop sells switches and routers. You get the money back when you return them.",
			"done": func() -> bool: return _have("router") or level.sim.devices.has("router1"),
			"guide": _shop_guide},
		{"lesson": 3, "say": "Mount the router in the empty bay.", "live": true, "why": "Switches and routers live in the bays of the panel.",
			"done": func() -> bool: return level.sim.devices.has("router1"),
			"guide": _mount_guide},
		{"lesson": 3, "say": "Drag a cable from SWITCH-1 to port P1 of ROUTER-1.", "live": true, "why": "P1 is the side of the computers. One cable from the switch is enough for all of them.",
			"done": func() -> bool: return _linked("switch1", "router1", 0),
			"guide": func() -> Dictionary: return _cable("Drag a cable from SWITCH-1 to port P1 of ROUTER-1.", "switch1", -1, "router1", 0)},
		{"lesson": 3, "say": "Drag a cable from the SERVER socket to port P2.", "live": true, "why": "P2 is the side of the server.",
			"done": func() -> bool: return _linked("j_server1", "router1", 1),
			"guide": func() -> Dictionary: return _cable("Drag a cable from the SERVER socket to port P2.", "j_server1", 1, "router1", 1)},
		{"lesson": 3, "say": "Give port P1 the address 192.168.1.1", "live": true, "why": "This is the gateway of the computers: the door they leave by.",
			"done": func() -> bool: return _router_ip(0) == "192.168.1.1",
			"guide": func() -> Dictionary: return _type("router1", "P1", "192.168.1.1", "Give port P1 an address:")},
		{"lesson": 3, "say": "Give port P2 the address 192.168.2.1", "live": true, "why": "Look at the third number: 2, the network of the server.",
			"done": func() -> bool: return _router_ip(1) == "192.168.2.1",
			"guide": func() -> Dictionary: return _type("router1", "P2", "192.168.2.1", "And port P2:")},
		{"lesson": 3, "say": "Test: send a message to the SERVER.", "why": "Watch the message: computer, switch, router, server, and back.",
			"done": func() -> bool: return level.goals_ok[1],
			"guide": func() -> Dictionary: return _test(1, "Now send a message to the SERVER. Press TEST.")},
		# --- repairs
		{"lesson": 4, "say": "Switch SWITCH-1 on again.", "why": "Without power, every light on it goes dark or amber.",
			"start": func() -> void: level.sim.devices.switch1.power = false,
			"done": func() -> bool: return level.sim.devices.switch1.power,
			"guide": func() -> Dictionary: return _panel_click("SWITCH-1 is off. Click its red power button.", _power_button("switch1"), ["MOUSE"], "POWER")},
		{"lesson": 4, "say": "Push the loose plug back in.", "why": "Blinking amber on both ends: look at that cable.",
			"start": func() -> void: _spoil("j_pc2", "switch1", "loose"),
			"done": func() -> bool: return _spoiled("loose").is_empty(),
			"guide": func() -> Dictionary: return _panel_click("A plug came loose. Click it to push it back in.", _end_of(_spoiled("loose")), ["MOUSE"], "LOOSE PLUG")},
		{"lesson": 4, "say": "Pull the broken cable out.", "why": "It looks fine but the light stays amber, so it is broken inside.",
			"start": func() -> void: _spoil("switch1", "router1", "broken"),
			"done": func() -> bool: return _spoiled("broken").is_empty(),
			"guide": func() -> Dictionary: return _panel_click("This cable is broken. Point at the plug and pull it out.", _end_of(_spoiled("broken")), ["unplug"], "PULL IT OUT")},
		{"lesson": 4, "say": "Test the repair: PC-2 to SERVER.", "why": "Always test after a repair. The test tells you where a message stops.",
			"start": func() -> void: level.goals_ok[2] = false,
			"done": func() -> bool: return level.goals_ok[2],
			"guide": func() -> Dictionary: return _test(2, "Prove that it works: test PC-2 to SERVER.")},
	]


## True when only the last test was left, so the floor may end.
func ready_to_finish() -> bool:
	return free or _at == _steps.size() - 1


# ------------------------------------------------------------------ running it

func _process(d: float) -> void:
	if free or level.phase == "done":
		coach.hide_card()
		_show_trail(null)
		return
	_t += d
	for s in _signs:
		s.visible = level.mode == "walk"
	if level.mode == "ride" or level.menus > 0 or not level.is_node_ready():
		_show_trail(null)
		return
	var now := _find_step()
	if now < 0:
		coach.hide_card()
		return
	if now != _at:
		if now > _at and _at >= 0:
			Sfx.play("good")
			remember({"kind": "step", "title": "DONE", "text": _steps[_at].say, "why": _steps[_at].why, "button": "DO THIS AGAIN", "snap": _snap, "step": _at})
		if now > _at:                     # a step back is only a cable that was pulled out again
			_snap = level.take_snapshot()
			_snap.reel = has_reel
			_snap.steps = _steps.map(func(x: Dictionary) -> Array: return [x.get("ok", false), x.get("begun", false)])
		_at = now
		_best = maxi(_best, now)
	var s: Dictionary = _steps[_at]
	if s.lesson > _lesson:
		_lesson = s.lesson
		var nr := _lesson
		remember({"kind": "lesson", "title": "LESSON %d" % (nr + 1), "text": LESSONS[nr][2].get_slice("\n", 0), "why": LESSONS[nr][2].get_slice("\n", 1), "button": "SHOW IT AGAIN",
			"redo": func() -> void: level.open_menu(Cards.lesson.bind(level, nr))})
		if not Game.testing:
			level.open_menu(Cards.lesson.bind(level, _lesson))
			return
	if _show_past():
		level.hud.lift(coach.card_height())
		return
	var why: String = s.why
	var g := _mend()
	if g.is_empty():
		g = s.guide.call()
	else:
		why = "This worked before. Put it back and the lesson goes on."
	coach.show_step("Lesson %d  -  %d / %d" % [_lesson + 1, _best + 1, _steps.size()], why, g)
	level.hud.lift(coach.card_height())
	_show_trail(g.get("walk", g.get("at")) if level.mode == "walk" and not level.tablet.is_open else null)
	_scroll_to(g.get("ui"))


func _went_back(e: Dictionary, _i: int) -> void:
	for i in _steps.size():
		_steps[i].ok = e.snap.steps[i][0]
		_steps[i].begun = e.snap.steps[i][1]
	has_reel = e.snap.reel
	_reel.visible = not has_reel
	_reel.collision_layer = 0 if has_reel else 2
	_at = e.step
	_best = _at
	_lesson = _steps[_at].lesson
	_snap = e.snap
	if _at == 0:                          # this one is about walking
		level.player.transform = level.room.spawn


## The first step that is not finished. Cables and settings are checked again every time.
func _find_step() -> int:
	for i in _steps.size():
		var s: Dictionary = _steps[i]
		if s.get("ok", false):
			if not s.get("live", false) or s.done.call():
				continue
			return i
		if s.has("start") and not s.get("begun", false):
			s.begun = true
			s.start.call()
			level.refresh()
		if not s.done.call():
			return i
		s.ok = true
	return -1


# ------------------------------------------------------------------ guides

## Players also undo things that no lesson is about: they take SWITCH-1 out, pull a cable that was
## there from the start, or change the address of PC-1. This finds it and leads the way back.
func _mend() -> Dictionary:
	var sim: NetSim = level.sim
	if not sim.devices.has("switch1"):
		if not _have("switch"):
			return _shop_guide("switch")
		return _mount_guide("switch")
	if has_reel:
		for dev in ["pc2", "server1"]:
			if not _linked(dev, "j_" + dev):
				return _room_cable(dev)
	for dev in ["switch1", "router1"]:
		if sim.devices.has(dev) and not sim.devices[dev].power:
			return _panel_click("%s is off. Click its red power button." % sim.devices[dev].name, _power_button(dev), ["MOUSE"], "POWER") if dev == "router1" or _lesson < 4 else {}
	for dev in ["pc1", "pc2", "server1"]:
		var want: Dictionary = level.f.plan[dev]
		var d: Dictionary = sim.devices[dev]
		if d.dhcp:
			return _type(dev, "dhcp", "", "Turn DHCP off again. We type the address ourselves.", "CLICK HERE")
		for k in [["IP", d.ifaces[0].ip, want.ip], ["MASK", d.ifaces[0].mask, want.mask], ["GATEWAY", d.gw, want.gw]]:
			# The address of PC-2 is a lesson of its own.
			if k[1] != k[2] and not (dev == "pc2" and k[0] == "IP"):
				return _type(dev, k[0], k[2], "Set the %s of %s back to:" % [k[0], d.name])
	return {}


func _test(goal: int, what: String) -> Dictionary:
	# Safety net: when the test cannot succeed, say what is wrong instead of asking for it again.
	var want: Dictionary = level.f.goals[goal]
	var r: Dictionary = level.sim.ping(want.src, want.target, want.service)
	if not r.ok:
		return {"do": Lessons.words(level.sim, Hints.repair(level.sim, level.f, r)).answer, "keys": []}
	var g := _app("tickets")
	if not g.is_empty():
		return g
	return {"do": what, "keys": ["MOUSE"], "ui": level.tablet.spots.get("test:%d" % goal)}


# ------------------------------------------------------------------ looking at the room

func _router_ip(i: int) -> String:
	return level.sim.devices.router1.ifaces[i].ip if level.sim.devices.has("router1") else ""


func _spoil(a: String, b: String, how: String) -> void:
	var l := _link(a, b)
	if not l.is_empty():
		l.state = how
		Sfx.play("glitch")


func _spoiled(how: String) -> Dictionary:
	for l in level.sim.links:
		if l.state == how:
			return l
	return {}


func _end_of(l: Dictionary) -> Node3D:
	return level.port_of(l.a, l.ap) if not l.is_empty() else null


## The strip at the top: which parts exist, and how the link to the next one is doing.
func path_state() -> Array:
	var sim: NetSim = level.sim
	var state := func(l: Dictionary) -> String:
		if l.is_empty():
			return ""
		return "ok" if l.state == "ok" and sim.is_up(l.a) and sim.is_up(l.b) else "bad"
	return [
		{"icon": "pc", "name": "PC-1", "there": true, "link": state.call(_link("pc1", "j_pc1"))},
		{"icon": "todo", "name": "WALL", "there": true, "link": state.call(_link("j_pc1", "switch1"))},
		{"icon": "switch", "name": "SWITCH", "there": true, "link": state.call(_link("switch1", "router1", 0))},
		{"icon": "router", "name": "ROUTER", "there": sim.devices.has("router1"), "link": state.call(_link("j_server1", "router1", 1))},
		{"icon": "server", "name": "SERVER", "there": true, "link": ""},
	]


# ------------------------------------------------------------------ things in the room

func _place_reel() -> void:
	var at := Vector3(1.9, 0, 0.2)
	Kit.prop(level.view.world, "table", at, 0.0, 1.6)
	Kit.solid(level.view.world, Vector3(1.35, 0.55, 0.75), at + Vector3(0, 0.27, 0))
	var i := Interact.make(level.view.world, "reel", Vector3(0.42, 0.42, 0.42), at + Vector3(0, 0.72, 0))
	for x in [-0.1, 0.1]:
		Kit.cyl(i, 0.17, 0.03, Vector3(x, 0, 0), Look.mat(Color("8C6242"), "wood"), 10).rotation.z = PI / 2
	Kit.cyl(i, 0.12, 0.18, Vector3.ZERO, Look.mat(Look.CYAN.darkened(0.15), "vent", 0.0, 4.0), 10).rotation.z = PI / 2
	_reel = i


func take_reel(i: Node) -> void:
	has_reel = true
	i.visible = false                     # it comes back when the player repeats this step
	i.collision_layer = 0
	Sfx.play("pickup")


## Painted boards that name each thing and say what it does.
func _place_signs() -> void:
	var room: Room = level.room
	for id in ["pc1", "pc2"]:
		var xf: Transform3D = room.seats[id]
		var n := "PC-1" if id == "pc1" else "PC-2"
		_sign(xf * Transform3D(Basis(), Vector3(0, 1.18, -0.38)), n, "SENDS MESSAGES", 1.4)
		var s: Port = room.jack_ports["j_" + id][0]
		_sign(s.global_transform * Transform3D(Basis(), Vector3(0, 0.40, 0.02)), "WALL SOCKET", "LEADS TO THE PANEL", 0.98, 0.6)
	_sign(room.seats["server1"] * Transform3D(Basis(), Vector3(0, 2.42, 0.62)), "SERVER", "SENDS ANSWERS", 1.2)
	_sign(Transform3D(Basis(), Vector3(-1.5, 2.84, -room.d / 2 + 0.30)), "WALL PANEL", "ALL SOCKETS MEET HERE", 1.75)


func _sign(xf: Transform3D, title: String, sub: String, wide: float, zoom := 1.0) -> void:
	var n := Node3D.new()
	level.view.world.add_child(n)
	n.global_transform = xf
	Kit.box(n, Vector3(wide, 0.40 * zoom, 0.03), Vector3.ZERO, Look.mat(Look.AMBER.darkened(0.25)), 0.01)
	Kit.box(n, Vector3(wide - 0.05, 0.40 * zoom - 0.05, 0.03), Vector3(0, 0, 0.004), Look.mat(Color("14282B")), 0.008)
	Kit.text(n, title, Vector3(0, 0.075 * zoom, 0.024), 0.125 * zoom, Look.AMBER, true)
	Kit.text(n, sub, Vector3(0, -0.095 * zoom, 0.024), 0.085 * zoom, Look.PAPER)
	_signs.append(n)


