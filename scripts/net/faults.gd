class_name Faults
extends RefCounted
## Breaks a working network in ways the player can repair.

const COMPLAINTS := [
	"It worked a minute ago. Now nothing loads.",
	"My screen just says OFFLINE. Did somebody touch something?",
	"The lights flickered and then it stopped.",
	"I can't reach anything. Please hurry, I have a deadline.",
	"It's down again. Is that normal here?",
]

const WIDE := ["power_off", "dead_switch", "router_swap", "bad_record", "service_off", "dhcp_off", "wifi_renamed"]


## Applies `count` different faults. Each one is kept only if it really breaks a goal.
static func inject(sim: NetSim, floor_data: Dictionary, count: int, rng: RandomNumberGenerator) -> Array:
	var done := []
	var pool: Array = floor_data.faults.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	# Faults that stop everybody go last, and only one of them, or they would hide the others.
	var wide := pool.filter(func(k: String) -> bool: return k in WIDE)
	var narrow := pool.filter(func(k: String) -> bool: return not k in WIDE)
	if not wide.is_empty() and rng.randf() < 0.6:
		pool = narrow.slice(0, count - 1) + [wide[0]] + narrow.slice(count - 1)
	else:
		pool = narrow + wide
	for kind in pool:
		if done.size() >= count:
			break
		for _try in 6:
			var before := sim.snapshot()
			var ok_before := passing(sim, floor_data)
			var hit := _apply(sim, floor_data, kind, rng)
			if hit != "" and passing(sim, floor_data) < ok_before:
				done.append({"kind": kind, "at": hit})
				break
			sim.restore(before)
	return done


static func passing(sim: NetSim, f: Dictionary) -> int:
	var n := 0
	for g in f.goals:
		if sim.ping(g.src, g.target, g.service).ok:
			n += 1
	return n


## Returns the id of what was broken, or "" when this fault does not fit the network.
static func _apply(sim: NetSim, f: Dictionary, kind: String, rng: RandomNumberGenerator) -> String:
	match kind:
		"loose", "broken":
			var ok := sim.links.filter(func(l: Dictionary) -> bool: return l.state == "ok" and sim.devices[l.a].type != "box")
			if ok.is_empty():
				return ""
			var l: Dictionary = ok[rng.randi() % ok.size()]
			l.state = kind
			return l.a
		"bad_host_ip", "bad_gateway":
			var d := _pick(sim, rng, func(x: Dictionary) -> bool: return x.type == "pc" and not x.dhcp and x.gw != "")
			if d.is_empty():
				return ""
			var parts: PackedStringArray = (d.ifaces[0].ip if kind == "bad_host_ip" else d.gw).split(".")
			if parts.size() != 4:
				return ""
			parts[2] = str(parts[2].to_int() + rng.randi_range(5, 40))
			if kind == "bad_host_ip":
				d.ifaces[0].ip = ".".join(parts)
			else:
				d.gw = ".".join(parts)
			return d.id
		"power_off", "dead_switch":
			var d := _pick(sim, rng, func(x: Dictionary) -> bool:
				return (x.type == "switch" or (x.type == "router" and kind == "power_off")) and x.power and not x.dead)
			if d.is_empty():
				return ""
			d["power" if kind == "power_off" else "dead"] = kind == "dead_switch"
			return d.id
		"router_swap":
			var r := _pick(sim, rng, func(x: Dictionary) -> bool: return x.type == "router")
			if r.is_empty():
				return ""
			var one := sim.link_at(r.id, 0)
			var two := sim.link_at(r.id, 1)
			if one.is_empty() or two.is_empty():
				return ""
			for pair in [[one, 1], [two, 0]]:
				pair[0]["ap" if pair[0].a == r.id else "bp"] = pair[1]
			return r.id
		"bad_route":
			var r := _pick(sim, rng, func(x: Dictionary) -> bool: return x.type == "router" and not x.routes.is_empty())
			if r.is_empty():
				return ""
			if rng.randf() < 0.5:
				r.routes = []
			else:
				r.routes[0].via = "10.0.0.%d" % rng.randi_range(50, 90)
			return r.id
		"wifi_renamed":
			var ap := _pick(sim, rng, func(x: Dictionary) -> bool: return x.type == "ap")
			if ap.is_empty():
				return ""
			if rng.randf() < 0.5:
				ap.ssid = "FREE_WIFI"
			else:
				ap.key = "password"
			return ap.id
		"dhcp_off", "service_off":
			var s := _pick(sim, rng, func(x: Dictionary) -> bool:
				if kind == "dhcp_off":
					return x.type == "server" and x.services.get("dhcp", false)
				return x.type == "server" and (x.services.get("web", false) or x.services.get("dns", false) or x.services.get("file", false)))
			if s.is_empty():
				return ""
			for k in s.services:
				if kind == "service_off" or k == "dhcp":
					s.services[k] = false
			return s.id
		"bad_record":
			var s := _pick(sim, rng, func(x: Dictionary) -> bool: return not x.records.is_empty())
			if s.is_empty():
				return ""
			var key: String = s.records.keys()[0]
			var parts: PackedStringArray = s.records[key].split(".")
			parts[3] = str(rng.randi_range(100, 200))
			s.records[key] = ".".join(parts)
			return s.id
	return ""


static func _pick(sim: NetSim, rng: RandomNumberGenerator, want: Callable) -> Dictionary:
	var fits := sim.devices.values().filter(want)
	return {} if fits.is_empty() else fits[rng.randi() % fits.size()]
