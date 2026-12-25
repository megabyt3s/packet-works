extends SceneTree
## Automated tests for the network rules. Run everything with tests/run_all.sh, or one part:
##   godot --headless --path game --script res://tests/test_net.gd -- rules
##   godot --headless --path game --script res://tests/test_net.gd -- endless 0 4   (part 0 of 4)
##   godot --headless --path game --script res://tests/test_net.gd -- help          (does the help lead to the end?)

var passed := 0
var failed := 0
var seen := {}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var started := Time.get_ticks_msec()
	if args.size() == 3 and args[0] == "endless":
		_endless(args[1].to_int(), args[2].to_int())
	elif args.size() == 1 and args[0] == "help":
		_help()
	else:
		_rules()
	print("NET TESTS %s: %d passed, %d failed, %d ms" % [" ".join(args), passed, failed, Time.get_ticks_msec() - started])
	quit(1 if failed > 0 else 0)


func _rules() -> void:
	_addresses()
	_failures()
	_cabling()
	_story_floors()
	var missing := Explain.FAIL.keys().filter(func(c: String) -> bool: return not seen.has(c))
	check(missing.is_empty(), "every failure code is covered, missing: %s" % [missing])


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL  ", what)


func _addresses() -> void:
	check(NetSim.is_ip("192.168.1.1"), "valid ip")
	for bad in ["", "1.2.3", "1.2.3.256", "a.b.c.d", "1.2.3.4.5", "1..2.3", "-1.2.3.4"]:
		check(not NetSim.is_ip(bad), "invalid ip " + bad)
	check(NetSim.is_mask("255.255.255.0") and not NetSim.is_mask("255.0.255.0"), "masks")
	check(NetSim.same_net("10.0.0.1", "10.0.0.9", "255.255.255.0"), "same net")
	check(not NetSim.same_net("10.0.0.1", "10.0.1.9", "255.255.255.0"), "different net")


func solved(id: int) -> NetSim:
	var f := Floors.story(id)
	var sim := Floors.build_sim(f)
	Floors.solve_sim(f, sim)
	return sim


## Break a solved floor with `fn`, then expect this failure code on its first goal.
func expect(id: int, code: String, fn: Callable, goal := 0, leg := "") -> void:
	var f := Floors.story(id)
	var sim := solved(id)
	fn.call(sim)
	var g: Dictionary = f.goals[goal]
	var r := sim.ping(g.src, g.target, g.service)
	check(not r.ok and r.code == code, "floor %d expects %s, got '%s' at %s" % [id, code, r.code, r.at])
	check(leg == "" or r.leg == leg, "%s fails on the %s leg, got %s" % [code, leg, r.leg])
	seen[r.code] = true
	var text := Explain.fail(sim, r)
	check(text.what != "" and text.tip != "" and not text.what.contains("%s"), "text for " + code)
	for s in r.steps:
		check(s.has("leg") and Explain.hop(sim, s) != "", "steps are complete for " + code)


func _failures() -> void:
	var dev := func(s: NetSim, id: String) -> Dictionary: return s.devices[id]
	var cut := func(s: NetSim, id: String, p: int) -> void: s.remove_link(s.link_at(id, p).id)
	expect(1, "no_cable", func(s: NetSim) -> void: cut.call(s, "pc1", 0))
	expect(1, "socket_empty", func(s: NetSim) -> void: cut.call(s, "j_pc1", 1))
	expect(1, "cable_loose", func(s: NetSim) -> void: s.link_at("pc1", 0).state = "loose")
	expect(1, "cable_broken", func(s: NetSim) -> void: s.link_at("switch1", 7).state = "broken")
	expect(1, "device_off", func(s: NetSim) -> void: s.devices.switch1.power = false)
	expect(1, "device_dead", func(s: NetSim) -> void: s.devices.switch1.dead = true)
	expect(1, "no_ip", func(s: NetSim) -> void: s.devices.pc1.ifaces[0].ip = "")
	expect(1, "bad_ip", func(s: NetSim) -> void: s.devices.pc1.ifaces[0].ip = "192.168.1")
	expect(1, "bad_mask", func(s: NetSim) -> void: s.devices.pc1.ifaces[0].mask = "255.0.255.0")
	expect(1, "same_ip", func(s: NetSim) -> void: s.devices.pc1.ifaces[0].ip = "192.168.1.11")
	expect(1, "no_gateway", func(s: NetSim) -> void: s.devices.pc1.gw = "")
	expect(1, "gateway_outside", func(s: NetSim) -> void: s.devices.pc1.gw = "192.168.9.1")
	expect(1, "gateway_silent", func(s: NetSim) -> void: s.devices.pc1.gw = "192.168.1.77")
	expect(1, "not_a_router", func(s: NetSim) -> void: s.devices.pc1.gw = "192.168.1.11")
	expect(1, "router_port_empty", func(s: NetSim) -> void: cut.call(s, "router1", 1))
	expect(1, "no_answer", func(s: NetSim) -> void: s.devices.server1.ifaces[0].ip = "192.168.2.99")
	expect(1, "no_gateway", func(s: NetSim) -> void: s.devices.server1.gw = "", 0, "reply")
	expect(4, "no_route", func(s: NetSim) -> void: s.devices.router1.routes = [])
	expect(4, "bad_route", func(s: NetSim) -> void: s.devices.router1.routes[0].via = "172.16.0.1")
	expect(4, "no_route", func(s: NetSim) -> void: s.devices.router2.routes = [], 0, "reply")
	expect(4, "going_in_circles", func(s: NetSim) -> void:
		s.devices.router2.ifaces[0].ip = ""
		s.devices.router2.routes = [{"net": "192.168.3.0", "mask": Floors.M, "via": "10.0.0.1"}])
	expect(3, "wifi_none", func(s: NetSim) -> void: s.remove_device("ap1"))
	expect(3, "wifi_name", func(s: NetSim) -> void: s.devices.ap1.ssid = "OTHER")
	expect(3, "wifi_key", func(s: NetSim) -> void: s.devices.ap1.key = "nope")
	expect(3, "dhcp_silent", func(s: NetSim) -> void: s.devices.server1.services.dhcp = false)
	expect(3, "cable_broken", func(s: NetSim) -> void: s.link_at("ap1", 0).state = "broken")
	expect(3, "rogue_address", func(s: NetSim) -> void: s.add_link("box1", 0, "switch1", 5))
	expect(5, "no_dns", func(s: NetSim) -> void: s.devices.pc1.dns = "")
	expect(5, "dns_unreachable", func(s: NetSim) -> void: s.devices.pc1.dns = "192.168.2.21")
	expect(5, "dns_off", func(s: NetSim) -> void: s.devices.server2.services.dns = false)
	expect(5, "dns_no_record", func(s: NetSim) -> void: s.devices.server2.records = {})
	expect(5, "service_off", func(s: NetSim) -> void: s.devices.server1.services.web = false)
	expect(5, "device_off", func(s: NetSim) -> void: s.devices.switch2.power = false)


func _cabling() -> void:
	var f := Floors.story(1)
	var s := Floors.build_sim(f)
	for b in f.buy:
		s.add_device(b.id, b.type, b.name)
	s.add_device("switch2", "switch", "SWITCH-2")
	check(s.can_link("pc1", 0, "j_pc1", 0) == "", "pc to its socket is fine")
	check(s.can_link("pc1", 0, "j_pc2", 0) == "port_taken", "taken port")
	check(s.can_link("j_pc1", 1, "j_pc2", 1) == "jack_to_jack", "socket to socket")
	check(s.can_link("j_pc1", 1, "router1", 0) == "pc_to_router", "computer to router")
	check(s.can_link("j_server1", 1, "router1", 1) == "", "server to router is fine")
	check(s.can_link("switch1", 0, "switch1", 1) == "same_device", "same device")
	check(s.can_link("switch1", 0, "switch2", 0) == "", "switch to switch is fine")
	s.add_link("switch1", 0, "switch2", 0)
	check(s.can_link("switch1", 1, "switch2", 1) == "loop", "second cable is a loop")
	for w in ["same_device", "port_taken", "jack_to_jack", "pc_to_router", "loop", "host_to_host"]:
		check(Explain.wrong(w).size() == 2, "wrong text " + w)


func check_floor(f: Dictionary, label: String, rng: RandomNumberGenerator) -> void:
	var sim := Floors.build_sim(f)
	check(Faults.passing(sim, f) < f.goals.size() or f.pre_faults > 0, label + " starts with something to fix")
	Floors.solve_sim(f, sim)
	for g in f.goals:
		var r := sim.ping(g.src, g.target, g.service)
		check(r.ok, "%s solution: %s -> %s gave %s at %s" % [label, g.src, g.target, r.code, r.at])
	# Every solution cable must be one the game allows the player to plug.
	var wired := Floors.build_sim(f)
	for b in f.buy:
		wired.add_device(b.id, b.type, b.name)
	for w in f.solve:
		var why := wired.can_link(w[0], w[1], w[2], w[3])
		check(why == "", "%s can plug %s: %s" % [label, w, why])
		wired.add_link(w[0], w[1], w[2], w[3])
	for kind in f.faults:
		var one := f.duplicate()
		one.faults = [kind]
		var before := sim.snapshot()
		var hit := Faults.inject(sim, one, 1, rng)
		check(not f.id in range(1, 6) or hit.size() == 1, "%s fault %s does something" % [label, kind])
		if hit.size() == 1:
			check(Faults.passing(sim, f) < f.goals.size(), "%s fault %s breaks a goal" % [label, kind])
		sim.restore(before)


func _story_floors() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var prices: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	for id in 6:
		var f := Floors.story(id)
		check_floor(f, "floor %d" % id, rng)
		check(cost(f, prices) + 40 <= prices.floors[str(id)].budget, "floor %d fits its budget" % id)
	var again := Floors.story(2, true)
	var sim := Floors.build_sim(again)
	check(Faults.passing(sim, again) == 6, "lab replay starts from a good network")
	check(Faults.inject(sim, again, 4, rng).size() >= 3, "lab replay gets new faults")


func cost(f: Dictionary, prices: Dictionary) -> int:
	var c: int = f.solve.size() * int(prices.prices.cable)
	for b in f.buy:
		c += int(prices.prices[b.type])
	return c


func _endless(part: int, parts: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var prices: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	var asks := {}
	for i in range(part, 240, parts):
		var n := 6 + i % 24
		var f := Endless.make(n, i * 31 + 7)
		asks[f.ask] = true
		check_floor(f, "endless %d/%d" % [n, i], rng)
		check(cost(f, prices) + 150 <= prices.endless.budget, "endless %d fits its budget: %d" % [n, cost(f, prices)])
		check(str(Endless.make(n, i * 31 + 7)) == str(f), "same seed, same floor")
	check(asks.size() == 4, "all four request types show up")


# ------------------------------------------------------------------ help

## The parts of a level that Hints looks at.
class Fake:
	var sim: NetSim
	var f: Dictionary
	var phase := "build"
	var goals_ok: Array = []
	var last_result := {}
	var bag: Array = []


## A player who only does what the help says has to reach the end of every floor, also after faults
## and after pulling things out. Every text and question on the way has to be complete.
func _help() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var ideas := {}
	for round_nr in 6:
		for id in range(1, 6):
			_follow(Floors.story(id, id == 2 and round_nr % 2 == 1), rng, ideas, round_nr)
	for i in 60:
		_follow(Endless.make(6 + i % 24, i * 17 + 3), rng, ideas, i % 3)
	var never := Lessons.IDEAS.keys().filter(func(k: String) -> bool: return not ideas.has(k))
	check(never.is_empty(), "every question comes up somewhere, missing: %s" % [never])
	for k in Lessons.IDEAS:
		var q: Dictionary = Lessons.IDEAS[k]
		check(q.wrong.size() == 2 and q.pic.size() == 3 and q.note != "", "question %s is complete" % k)
		for p in q.pic:
			check(Icon.ART.has(p[0]), "icon %s for %s" % [p[0], k])
	for k in Lessons.AFTER:
		var q := Lessons.after(k)
		check(q.options.size() == 3 and Lessons.IDEAS.has(k) and not str(q).contains("{dev") and not str(q).contains("{val"), "question after a success: %s" % q)
	for id in Jobs.JOBS:
		var job: Dictionary = Jobs.JOBS[id]
		check(job.ask.all(func(k: String) -> bool: return Lessons.IDEAS.has(k)) and job.after.all(func(k: String) -> bool: return Lessons.AFTER.has(k)), "floor %d asks things that exist" % id)
	for id in 6:
		var tale: Dictionary = Tales.STORY[id]
		check(tale.start.size() >= 3 and tale.end.size() >= 2, "floor %d has a story" % id)
		for l in tale.start + tale.end:
			check(Tales.PEOPLE.has(l[0]) and l[1].length() < 130, "short line on floor %d: %s" % [id, l[1]])


func _follow(f: Dictionary, rng: RandomNumberGenerator, ideas: Dictionary, mess: int) -> void:
	var lv := Fake.new()
	lv.f = f
	lv.sim = Floors.build_sim(f)
	if f.pre_faults > 0:
		Faults.inject(lv.sim, f, f.pre_faults, rng)
	for g in f.goals:
		lv.goals_ok.append(false)
	var label := "floor %s seed %d" % [f.id, mess]
	if not _walk(lv, label + " build", ideas):
		return
	# Something breaks, and on some rounds the player also pulls out random cables.
	lv.phase = "fix"
	Faults.inject(lv.sim, f, 1 + mess % 3, rng)
	if mess % 2 == 1:
		for k in 2:
			var l: Dictionary = lv.sim.links[rng.randi() % lv.sim.links.size()]
			lv.sim.remove_link(l.id)
	for i in f.goals.size():
		lv.goals_ok[i] = lv.sim.ping(f.goals[i].src, f.goals[i].target, f.goals[i].service).ok
	_walk(lv, label + " fix", ideas)


func _walk(lv: Fake, label: String, ideas: Dictionary) -> bool:
	var trail := []
	for n in 90:
		var s := Hints.step(lv)
		if s.is_empty():
			check(not lv.goals_ok.has(false), label + " ends with every request working")
			return true
		var w := Lessons.words(lv.sim, s)
		trail.append(w.answer)
		var whole: bool = w.soft != "" and w.clue != "" and w.answer != ""
		for t in w.values():
			whole = whole and not t.contains("%") and not t.contains("{") and not t.contains("  ")
		check(whole, "%s: words for %s are complete: %s" % [label, s, w])
		var kind := Says.kind(lv.sim, s)
		check(Says.LINES.has(kind), "%s: Dot has a line for %s: %s" % [label, kind, s])
		for t in [Says.missing(lv.sim, s), Says.done(lv.sim, s), Says.where(lv.sim, s), Says.title(lv.sim, s)]:
			check(not t.contains("{") and not t.contains("  ") and not (s.has("value") and t.contains(s.value) and s.value.length() > 3), "%s: the line gives nothing away: %s" % [label, t])
		var idea := Lessons.idea(lv.sim, s)
		if idea != "":
			check(Lessons.IDEAS.has(idea), "idea %s exists" % idea)
			var q := Lessons.question(lv.sim, lv.f, s, idea, lv.last_result if s.get("seen", false) else {})
			if not q.is_empty():
				ideas[idea] = true
				var all := str(q)
				check(not all.contains("{dev") and not all.contains("{value") and not all.contains("{at") and not all.contains("{net") \
					and not all.contains("{taken") and not all.contains("{who") and not all.contains("{ip}") and not all.contains("{name"), "%s: question %s is filled in: %s" % [label, idea, all])
				check(q.options.filter(func(o: Array) -> bool: return o[2]).size() == 1, "%s: one right answer" % idea)
				check(not q.ask.contains("  ") and q.options.all(func(o: Array) -> bool: return o[0] != "" and o[1] != ""), "%s: question %s has no gaps: %s" % [label, idea, all])
		if not _do(lv, s):
			check(false, "%s: cannot do %s" % [label, s])
			return false
		check(Hints.is_done(lv, s), "%s: the step counts as done: %s" % [label, s])
	check(false, "%s never ends. Last: %s" % [label, trail.slice(-6)])
	return false


## Does exactly what a step says, and nothing else.
func _do(lv: Fake, s: Dictionary) -> bool:
	var sim := lv.sim
	match s.do:
		"buy":
			if not s.have:
				lv.bag.append({"type": s.type, "dead": false})
			else:
				lv.bag.pop_back()
				sim.add_device(s.id, s.type, s.id.to_upper())
		"cable":
			var ends := []
			for e in [[s.a, s.ap], [s.b, s.bp]]:
				var i: int = e[1]
				if sim.devices[e[0]].type == "switch" and not sim.link_at(e[0], i).is_empty():
					i = range(8).filter(func(k: int) -> bool: return sim.link_at(e[0], k).is_empty())[0]
				ends.append([e[0], i])
			if sim.can_link(ends[0][0], ends[0][1], ends[1][0], ends[1][1]) != "":
				return false
			sim.add_link(ends[0][0], ends[0][1], ends[1][0], ends[1][1])
		"set": Hints.apply_setting(sim, s)
		"unplug":
			var l := sim.link_at(s.dev, s.port)
			if l.is_empty():
				return false
			sim.remove_link(l.id)
		"push": sim.link_at(s.dev, s.port).state = "ok"
		"power": sim.devices[s.dev].power = true
		"replace": sim.remove_device(s.dev)
		"test":
			var g: Dictionary = lv.f.goals[s.goal]
			var r := sim.ping(g.src, g.target, g.service)
			lv.last_result = r
			if r.ok != s.ok:
				return false
			lv.goals_ok[s.goal] = r.ok
		_: return false
	return true
