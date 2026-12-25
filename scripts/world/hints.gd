class_name Hints
extends RefCounted
## Works out the one next thing to do, by asking the network rules what is wrong right now.
## step() returns it as data. Lessons turns it into words, the mentor into arrows.
##
##   {do: "buy", type, id, have}                  have: already bought, only needs mounting
##   {do: "cable", a, ap, b, bp}                  run a cable
##   {do: "set", dev, field, value, now}          type a setting. ROUTE has net, RECORD has name, SERVICE has service
##   {do: "unplug", dev, port, why}               why: swap, broken, rogue or listener
##   {do: "push" | "power" | "replace", dev, port}
##   {do: "test", goal, ok, text}                 ok: it would work now
##   {do: "read", text, tip}                      nothing better to say than the error text
## A step found by looking at a failed test also has seen: true.

## The exact instruction, as one sentence.
static func next(lv) -> String:
	return Lessons.words(lv.sim, step(lv)).answer


static func step(lv) -> Dictionary:
	var sim: NetSim = lv.sim
	var f: Dictionary = lv.f
	if lv.phase == "done":
		return {}
	if lv.phase == "listener":
		return {"do": "unplug", "dev": f.listener, "port": 0, "why": "listener", "idea": ""}
	var open := _open_goal(lv)
	if open < 0:
		return {}
	var all_fine: bool = Faults.passing(sim, f) == f.goals.size()
	# 1. Gear that is missing. Also covers devices the player took out.
	# 2. The order this floor teaches things in, while it is being built.
	if not all_fine:
		if lv.phase == "build":
			for s in f.order:
				var todo := _order_step(lv, s)
				if not todo.is_empty():
					return todo
		var gone := _missing_gear(lv)
		if not gone.is_empty():
			return gone
	# 3. The first request that is still open.
	var g: Dictionary = f.goals[open]
	var r := sim.ping(g.src, g.target, g.service)
	var look: bool = lv.phase == "fix" or f.trace or not f.order.is_empty()
	if r.ok or (look and not _seen_failing(lv, g, r)):
		return {"do": "test", "goal": open, "ok": r.ok, "text": g.text, "idea": "" if r.ok else "trace"}
	return repair(sim, f, r).merged({"seen": _seen_failing(lv, g, r)})


## The request the player is working on: the one that failed last, or else the first open one.
static func _open_goal(lv) -> int:
	var first := -1
	for i in lv.f.goals.size():
		if lv.goals_ok[i]:
			continue
		var g: Dictionary = lv.f.goals[i]
		if first < 0:
			first = i
		var res: Dictionary = lv.last_result
		if not res.is_empty() and not res.ok and res.src == g.src and res.target == g.target:
			return i
	return first


## Has the player watched this request fail in the way it fails now?
static func _seen_failing(lv, g: Dictionary, r: Dictionary) -> bool:
	var res: Dictionary = lv.last_result
	return not res.is_empty() and not res.ok and res.src == g.src and res.target == g.target and res.code == r.code


static func _have(lv, type: String) -> bool:
	return lv.bag.any(func(x: Dictionary) -> bool: return x.type == type and not x.dead)


static func _missing_gear(lv) -> Dictionary:
	for d in lv.f.buy + lv.f.devices:
		if d.type in ["switch", "router", "ap"] and not lv.sim.devices.has(d.id):
			return {"do": "buy", "type": d.type, "id": d.id, "have": _have(lv, d.type)}
	return {}


## One entry of the floor's teaching order: ["buy", id], ["cable", a, port, b, port] or ["set", id, one field].
static func _order_step(lv, s: Array) -> Dictionary:
	var sim: NetSim = lv.sim
	match s[0]:
		"buy":
			if not sim.devices.has(s[1]):
				var type: String = s[1].rstrip("0123456789")
				return {"do": "buy", "type": type, "id": s[1], "have": _have(lv, type)}
		"cable":
			var w := s.slice(1)
			if sim.devices.has(w[0]) and sim.devices.has(w[2]) and not _joined(sim, w):
				return _cable_step(sim, w).merged({"idea": ""}, true) if not _free(sim, w) else _cable_step(sim, w)
		"set":
			var gap := config_gap(sim, lv.f, s[1])
			return gap if s.size() < 3 or gap.get("field", "") == s[2] else {}
	return {}


## What to do about a failed ping.
static func repair(sim: NetSim, f: Dictionary, r: Dictionary) -> Dictionary:
	match r.code:
		"cable_loose", "cable_broken":
			var state := "loose" if r.code == "cable_loose" else "broken"
			var bad := sim.links.filter(func(l: Dictionary) -> bool: return l.state == state)
			bad.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return r.at in [x.a, x.b] and not r.at in [y.a, y.b])
			if not bad.is_empty():
				var l: Dictionary = bad[0]
				var here: bool = l.b == r.at
				var at := {"dev": l.b if here else l.a, "port": l.bp if here else l.ap}
				return at.merged({"do": "push"} if state == "loose" else {"do": "unplug", "why": "broken", "idea": "broken"})
		"device_off":
			return {"do": "power", "dev": r.at}
		"device_dead":
			return {"do": "replace", "dev": r.at}
		"rogue_address":
			for d in sim.devices.values():
				if d.type == "box" and not sim.link_at(d.id, 0).is_empty():
					return {"do": "unplug", "dev": d.id, "port": 0, "why": "rogue", "idea": "rogue"}
	# Devices this message touches come first, then everything else.
	var near := [r.src, r.at]
	for s in r.steps:
		near.append(s.to)
	if r.dst != "":
		near.append(r.dst)
	if r.code in ["no_cable", "socket_empty", "router_port_empty"]:
		var first := _missing_cable(sim, f, near)
		if not first.is_empty():
			return first
	var c := {}
	for group in [near, sim.devices.keys()]:
		for id in group:
			var gap := config_gap(sim, f, id)
			if not gap.is_empty():
				return gap
		if c.is_empty():
			c = _missing_cable(sim, f, near)
		if not c.is_empty():
			return c
	# Nothing is missing, so something is there that should not be: a cable the plan does not have.
	for l in sim.links:
		if not wanted(sim, f, l):
			var turn: bool = sim.devices[l.b].type == "router"
			var at := {"dev": l.b if turn else l.a, "port": l.bp if turn else l.ap}
			return at.merged({"do": "unplug", "why": "swap", "idea": "swap" if "router" in [sim.devices[l.a].type, sim.devices[l.b].type] else ""})
	var why := Explain.fail(sim, r)
	return {"do": "read", "text": why.what, "tip": why.tip}


## Compares one device with the job's address plan. Returns the first difference as a step.
static func config_gap(sim: NetSim, f: Dictionary, id: String) -> Dictionary:
	if not f.plan.has(id) or not sim.devices.has(id):
		return {}
	var want: Dictionary = f.plan[id]
	var d: Dictionary = sim.devices[id]
	var gap := func(field: String, value: String, now: String, more := {}) -> Dictionary:
		return {"do": "set", "dev": id, "field": field, "value": value, "now": now}.merged(more)
	if d.type in ["pc", "laptop"] and d.dhcp != want.get("dhcp", false):
		return gap.call("DHCP", "on" if want.get("dhcp", false) else "off", "")
	if want.has("ip") and not want.get("dhcp", false):
		for k in [["ip", "IP"], ["mask", "MASK"]]:
			if d.ifaces[0][k[0]] != want[k[0]]:
				return gap.call(k[1], want[k[0]], d.ifaces[0][k[0]])
		if d.gw != want.gw and want.gw != "":
			return gap.call("GATEWAY", want.gw, d.gw)
		if d.dns != want.dns and want.dns != "":
			return gap.call("DNS", want.dns, d.dns)
	if want.has("ifaces"):
		for i in want.ifaces.size():
			if d.ifaces[i].ip != want.ifaces[i].ip:
				return gap.call("P%d" % (i + 1), want.ifaces[i].ip, d.ifaces[i].ip)
	if want.has("routes"):
		for r in want.routes:
			if not d.routes.any(func(x: Dictionary) -> bool: return x.net == r.net and x.via == r.via):
				return gap.call("ROUTE", r.via, "", {"net": r.net})
	for k in [["ssid", "WI-FI NAME"], ["key", "PASSWORD"]]:
		if want.has(k[0]) and d.type == "ap" and d[k[0]] != want[k[0]]:
			return gap.call(k[1], want[k[0]], d[k[0]])
	if want.has("services"):
		for s in want.services:
			if want.services[s] and not d.services.get(s, false):
				return gap.call("SERVICE", "on", "", {"service": s})
	if want.has("records"):
		for n in want.records:
			if d.records.get(n, "") != want.records[n]:
				return gap.call("RECORD", want.records[n], "", {"name": n})
	return {}


## Writes a "set" step into the network, as if the player had typed it.
static func apply_setting(sim: NetSim, s: Dictionary) -> void:
	var d: Dictionary = sim.devices[s.dev]
	match s.field:
		"IP": d.ifaces[0].ip = s.value
		"MASK": d.ifaces[0].mask = s.value
		"GATEWAY": d.gw = s.value
		"DNS": d.dns = s.value
		"DHCP": d.dhcp = s.value == "on"
		"WI-FI NAME": d.ssid = s.value
		"PASSWORD": d.key = s.value
		"SERVICE": d.services[s.service] = true
		"RECORD": d.records[s.name] = s.value
		"ROUTE":
			d.routes = d.routes.filter(func(x: Dictionary) -> bool: return x.net != s.net)
			d.routes.append({"net": s.net, "mask": Floors.M, "via": s.value})
		_: d.ifaces[s.field.substr(1).to_int() - 1].ip = s.value


## Has this step been carried out? Steps also change when the player pulls something out, and that
## does not count as done.
static func is_done(lv, s: Dictionary) -> bool:
	var sim: NetSim = lv.sim
	match s.do:
		"buy": return sim.devices.has(s.id) or (not s.have and _have(lv, s.type))
		"cable": return sim.devices.has(s.a) and sim.devices.has(s.b) and _joined(sim, [s.a, s.ap, s.b, s.bp])
		"set":
			var gap := config_gap(sim, lv.f, s.dev)
			return sim.devices.has(s.dev) and (gap.get("field", "") != s.field or gap.get("net", "") != s.get("net", ""))
		"unplug": return sim.link_at(s.dev, s.port).is_empty()
		"push": return not sim.link_at(s.dev, s.port).is_empty() and sim.link_at(s.dev, s.port).state != "loose"
		"power": return sim.devices.has(s.dev) and sim.devices[s.dev].power
		"replace": return not sim.devices.has(s.dev) or not sim.devices[s.dev].dead
		"test":
			var g: Dictionary = lv.f.goals[s.goal]
			return lv.goals_ok[s.goal] if s.ok else (lv.last_result.get("src", "") == g.src and lv.last_result.get("target", "") == g.target)
	return false


static func _missing_cable(sim: NetSim, f: Dictionary, near: Array) -> Dictionary:
	var all: Array = f.get("right_wires", f.wires) + f.solve
	for pass_nr in 2:
		for w in all:
			if not sim.devices.has(w[0]) or not sim.devices.has(w[2]):
				continue
			if pass_nr == 0 and not (w[0] in near or w[2] in near):
				continue
			if not _joined(sim, w):
				return _cable_step(sim, w)
	return {}


static func _free(sim: NetSim, w: Array) -> bool:
	return _cable_step(sim, w).do == "cable"


## Runs a cable, or first pulls out another one that sits in its port.
static func _cable_step(sim: NetSim, w: Array) -> Dictionary:
	for e in [[w[0], w[1]], [w[2], w[3]]]:
		if sim.devices[e[0]].type != "switch" and not sim.link_at(e[0], e[1]).is_empty():
			return {"do": "unplug", "dev": e[0], "port": e[1], "why": "swap", "idea": "swap" if sim.devices[e[0]].type == "router" else ""}
	return {"do": "cable", "a": w[0], "ap": w[1], "b": w[2], "bp": w[3]}


## Does the plan have a cable like this one?
static func wanted(sim: NetSim, f: Dictionary, l: Dictionary) -> bool:
	return (f.get("right_wires", f.wires) + f.solve).any(func(w: Array) -> bool: return sim.devices.has(w[0]) and sim.devices.has(w[2]) and _is(sim, l, w))


## Switch ports are interchangeable, router ports are not.
static func _joined(sim: NetSim, w: Array) -> bool:
	return sim.links.any(func(l: Dictionary) -> bool: return _is(sim, l, w))


static func _is(sim: NetSim, l: Dictionary, w: Array) -> bool:
	for turn in [[l.a, l.ap, l.b, l.bp], [l.b, l.bp, l.a, l.ap]]:
		if turn[0] == w[0] and turn[2] == w[2]:
			var ok_a: bool = sim.devices[w[0]].type != "router" or turn[1] == w[1]
			var ok_b: bool = sim.devices[w[2]].type != "router" or turn[3] == w[3]
			if ok_a and ok_b:
				return true
	return false
