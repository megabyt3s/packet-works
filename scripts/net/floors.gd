class_name Floors
extends RefCounted
## Data for the training room and the five story floors.
##
## devices : what is in the building at the start. "seat" is where it stands in the room.
## bays    : panel bay index -> device id already mounted there.
## buy     : gear the player has to buy, in the order it gets named.
## plan    : the correct settings. Hints, faults and the automatic tests read this.
## wires   : cables already in place, as [a, port, b, port, state].
## solve   : cables the player still has to run.
## goals   : what the client asked for.
## level   : 0 easy, 1 medium, 2 hard. Decides how much Dot helps without being asked.
## order   : the order in which the floor teaches things. See Hints.
## trace   : true when nothing has to be built, so the player starts by testing.

const M := "255.255.255.0"
const LAST_STORY := 5


static func story(id: int, replay := false) -> Dictionary:
	var f: Dictionary
	match id:
		0: f = _training()
		1: f = _first_day()
		2: f = _the_lab(replay)
		3: f = _no_signal()
		4: f = _cut_off()
		_: f = _the_core()
	f.id = id
	f.level = [0, 0, 0, 1, 1, 2][clampi(id, 0, 5)]
	return finish(f)


## Adds a wall socket for every seated device and fills in defaults.
static func finish(f: Dictionary) -> Dictionary:
	var defaults := {"bays": {}, "buy": [], "wires": [], "solve": [], "faults": [], "fault_count": 1, "pre_faults": 0,
		"notes": [], "clue": "", "bay_count": 4, "zones": [], "ap_spot": "", "order": [], "trace": false, "level": 2}
	for k in defaults:
		if not f.has(k):
			f[k] = defaults[k]
	var jacks := []
	for d in f.devices:
		if d.has("seat") and d.type != "laptop":
			jacks.append({"id": "j_" + d.id, "type": "jack", "name": "%s socket" % d.name, "cfg": {"serves": d.type}, "for": d.id})
	if f.ap_spot != "":
		jacks.append({"id": "j_ap1", "type": "jack", "name": "WI-FI socket", "cfg": {"serves": "ap"}, "for": "ap1"})
	f.devices.append_array(jacks)
	return f


## Creates the simulation at the moment the player walks in.
static func build_sim(f: Dictionary) -> NetSim:
	var sim := NetSim.new()
	for d in f.devices:
		sim.add_device(d.id, d.type, d.name, d.get("cfg", {}))
	for w in f.wires:
		sim.add_link(w[0], w[1], w[2], w[3], w[4] if w.size() > 4 else "ok")
	return sim


## The finished network, with nothing wrong. Used by tests and by the fault maker.
static func solve_sim(f: Dictionary, sim: NetSim) -> void:
	for b in f.buy:
		if not sim.devices.has(b.id):
			sim.add_device(b.id, b.type, b.name)
	for id in sim.devices:
		var d: Dictionary = sim.devices[id]
		d.power = true
		d.dead = false
		if f.plan.has(id):
			sim.configure(d, f.plan[id])
	sim.links.clear()
	for w in f.get("right_wires", f.wires) + f.solve:
		sim.add_link(w[0], w[1], w[2], w[3])


static func host(ip: String, gw := "", dns := "") -> Dictionary:
	return {"ip": ip, "mask": M, "gw": gw, "dns": dns, "dhcp": false}


static func ports(ips: Array) -> Array:
	return ips.map(func(ip: String) -> Dictionary: return {"ip": ip, "mask": M})


# ------------------------------------------------------------------ the floors

## Everything Floor 1 asks for, once: cables, a switch, an address, a router and repairs.
static func _training() -> Dictionary:
	return {
		"title": "Training", "client": "Packet Works", "theme": "office", "room": Vector2(9, 8), "bay_count": 2,
		"brief": "Learn the job step by step. Follow the yellow arrows and the card at the bottom.",
		"devices": [
			{"id": "pc1", "type": "pc", "name": "PC-1", "seat": "L0", "cfg": host("192.168.1.10", "192.168.1.1")},
			{"id": "pc2", "type": "pc", "name": "PC-2", "seat": "L1", "cfg": host("", "192.168.1.1")},
			{"id": "server1", "type": "server", "name": "SERVER", "seat": "BR", "cfg": host("192.168.2.10", "192.168.2.1")},
			{"id": "switch1", "type": "switch", "name": "SWITCH-1"},
		],
		"bays": {0: "switch1"},
		"buy": [{"id": "router1", "type": "router", "name": "ROUTER-1"}],
		"plan": {
			"pc1": host("192.168.1.10", "192.168.1.1"), "pc2": host("192.168.1.11", "192.168.1.1"),
			"server1": host("192.168.2.10", "192.168.2.1"), "router1": {"ifaces": ports(["192.168.1.1", "192.168.2.1"])},
		},
		"wires": [["pc2", 0, "j_pc2", 0], ["server1", 0, "j_server1", 0]],
		"solve": [["pc1", 0, "j_pc1", 0], ["j_pc1", 1, "switch1", 0], ["j_pc2", 1, "switch1", 1],
			["switch1", 7, "router1", 0], ["router1", 1, "j_server1", 1]],
		"goals": [
			{"src": "pc1", "target": "192.168.1.11", "service": "", "text": "PC-1 reaches PC-2"},
			{"src": "pc1", "target": "192.168.2.10", "service": "", "text": "PC-1 reaches SERVER"},
			{"src": "pc2", "target": "192.168.2.10", "service": "", "text": "PC-2 reaches SERVER"},
		],
		"fault_count": 0,
		"lesson": "Computer to wall, wall to switch, switch to router, router to server. Every device needs its own address, and amber lights show you where to look.",
	}


static func _first_day() -> Dictionary:
	return {
		"title": "First Day", "client": "Marrow & Finch, Accounting", "theme": "office", "room": Vector2(9, 8), "bay_count": 2,
		"brief": "It is payday, and nobody can open the salary list. The last technician left halfway through the job.",
		"devices": [
			{"id": "pc1", "type": "pc", "name": "PC-1", "seat": "L0", "cfg": {}},
			{"id": "pc2", "type": "pc", "name": "PC-2", "seat": "L1", "cfg": host("192.168.1.11", "192.168.1.1")},
			{"id": "pc3", "type": "pc", "name": "PC-3", "seat": "R1", "cfg": host("192.168.1.12", "192.168.1.1")},
			{"id": "server1", "type": "server", "name": "SERVER", "seat": "BR", "cfg": host("192.168.2.10", "192.168.2.1")},
		],
		"buy": [{"id": "switch1", "type": "switch", "name": "SWITCH-1"}, {"id": "router1", "type": "router", "name": "ROUTER-1"}],
		"plan": {
			"pc1": host("192.168.1.10", "192.168.1.1"), "pc2": host("192.168.1.11", "192.168.1.1"),
			"pc3": host("192.168.1.12", "192.168.1.1"), "server1": host("192.168.2.10", "192.168.2.1"),
			"router1": {"ifaces": ports(["192.168.1.1", "192.168.2.1"])},
		},
		"wires": [["pc2", 0, "j_pc2", 0], ["pc3", 0, "j_pc3", 0], ["server1", 0, "j_server1", 0]],
		"solve": [["pc1", 0, "j_pc1", 0], ["j_pc1", 1, "switch1", 0], ["j_pc2", 1, "switch1", 1], ["j_pc3", 1, "switch1", 2],
			["switch1", 7, "router1", 0], ["router1", 1, "j_server1", 1]],
		"goals": [
			{"src": "pc1", "target": "192.168.2.10", "service": "", "text": "PC-1 reaches SERVER"},
			{"src": "pc2", "target": "192.168.2.10", "service": "", "text": "PC-2 reaches SERVER"},
			{"src": "pc3", "target": "192.168.2.10", "service": "", "text": "PC-3 reaches SERVER"},
		],
		"order": [["cable", "pc1", 0, "j_pc1", 0], ["buy", "switch1"], ["cable", "j_pc1", 1, "switch1", 0], ["cable", "j_pc2", 1, "switch1", 1],
			["cable", "j_pc3", 1, "switch1", 2], ["set", "pc1", "IP"], ["buy", "router1"], ["cable", "switch1", 7, "router1", 0],
			["cable", "router1", 1, "j_server1", 1], ["set", "router1"], ["set", "pc1"]],
		"faults": ["loose", "broken", "power_off"],
		"notes": ["It won't stay fixed.\n\nBefore you wire anything, ask who it helps.\n\n- R."],
		"clue": "A note in your predecessor's handwriting: \"It won't stay fixed.\"",
		"lesson": "The switch joins devices in one network. To leave that network, a computer hands its message to the gateway: the router.",
	}


static func _the_lab(replay: bool) -> Dictionary:
	var f := {
		"title": "The Lab", "client": "Night School Computer Lab", "theme": "lab", "room": Vector2(11, 9), "bay_count": 4,
		"trace": true, "fault_count": 0,
		"brief": "The final exam starts in an hour and six computers are offline. Everything is here, but someone has been at the cables.",
		"devices": [
			{"id": "server1", "type": "server", "name": "SERVER", "seat": "BR", "cfg": host("192.168.2.10", "192.168.2.1")},
			{"id": "switch1", "type": "switch", "name": "SWITCH-1"}, {"id": "switch2", "type": "switch", "name": "SWITCH-2"},
			{"id": "router1", "type": "router", "name": "ROUTER-1", "cfg": {"ifaces": ports(["192.168.1.1", "192.168.2.1"])}},
		],
		"bays": {0: "switch1", 1: "switch2", 2: "router1"},
		"plan": {"server1": host("192.168.2.10", "192.168.2.1"), "router1": {"ifaces": ports(["192.168.1.1", "192.168.2.1"])}},
		"wires": [["server1", 0, "j_server1", 0], ["switch1", 6, "switch2", 7]],
		"goals": [],
		"faults": ["loose", "broken", "bad_host_ip", "bad_gateway", "power_off", "router_swap", "dead_switch"],
		"notes": ["Uplinks go P1 to the lab, P2 to the server.\n\nSwapped them myself. Twice.\n\n- R."],
		"clue": "The cables were swapped on purpose, and labelled in the same handwriting as the first note.",
		"lesson": "Troubleshoot along the path: cable, switch, router, server. The place where the message stops is where to look.",
	}
	var seats := ["L0", "L1", "L2", "R0", "R1", "R2"]
	for i in 6:
		var id := "pc%d" % (i + 1)
		var cfg := host("192.168.1.%d" % (11 + i), "192.168.1.1")
		f.plan[id] = cfg.duplicate()
		f.devices.append({"id": id, "type": "pc", "name": "PC-%d" % (i + 1), "seat": seats[i], "cfg": cfg})
		f.wires.append([id, 0, "j_" + id, 0])
		f.wires.append(["j_" + id, 1, "switch1" if i < 3 else "switch2", i % 3])
		f.goals.append({"src": id, "target": "192.168.2.10", "service": "", "text": "PC-%d reaches SERVER" % (i + 1)})
	f.right_wires = f.wires + [["switch1", 7, "router1", 0], ["router1", 1, "j_server1", 1]]
	if replay:
		f.wires = f.right_wires.duplicate(true)
		f.pre_faults = 4
	else:
		# First visit: the sabotage is always the same, so the clue makes sense.
		f.wires = f.wires.duplicate(true) + [["switch1", 7, "router1", 1], ["router1", 0, "j_server1", 1]]
		for w in f.wires:
			if w[0] == "pc2":
				w.append("loose")
			elif w[0] == "j_pc5":
				w.append("broken")
		for d in f.devices:
			if d.id == "pc4":
				d.cfg.gw = "192.168.7.1"
			elif d.id == "switch2":
				d.cfg = {"power": false}
	return f


static func _no_signal() -> Dictionary:
	var pool := {"start": "192.168.4.100", "mask": M, "gw": "192.168.4.1", "dns": ""}
	var srv := host("192.168.4.10", "192.168.4.1")
	var f := {
		"title": "No Signal", "client": "Lantern Cafe", "theme": "cafe", "room": Vector2(10, 9), "bay_count": 2, "ap_spot": "F",
		"brief": "Poetry night is streamed live, and the Wi-Fi is dead. The wall has an empty bracket, and the rack has one box too many.",
		"devices": [
			{"id": "server1", "type": "server", "name": "SERVER", "seat": "BR",
				"cfg": srv.merged({"services": {"dhcp": false}, "pool": pool})},
			{"id": "switch1", "type": "switch", "name": "SWITCH-1"},
			{"id": "box1", "type": "box", "name": "???", "cfg": host("10.66.6.6").merged({"services": {"dhcp": true},
				"pool": {"start": "10.66.6.100", "mask": M, "gw": "10.66.6.6", "dns": "10.66.6.6"}})},
		],
		"bays": {0: "switch1", 1: "box1"},
		"buy": [{"id": "ap1", "type": "ap", "name": "WI-FI-1"}],
		"plan": {
			"server1": srv.merged({"services": {"dhcp": true}, "pool": pool}),
			"ap1": {"ssid": "LANTERN", "key": "hotcocoa"},
		},
		"wires": [["server1", 0, "j_server1", 0], ["j_server1", 1, "switch1", 0], ["box1", 0, "switch1", 5]],
		"right_wires": [["server1", 0, "j_server1", 0], ["j_server1", 1, "switch1", 0]],
		"solve": [["ap1", 0, "j_ap1", 0], ["j_ap1", 1, "switch1", 1]],
		"goals": [],
		"order": [["buy", "ap1"], ["cable", "ap1", 0, "j_ap1", 0], ["cable", "j_ap1", 1, "switch1", 1], ["set", "ap1"], ["set", "server1"]],
		"faults": ["loose", "broken", "power_off", "wifi_renamed", "dhcp_off"],
		"notes": ["Unit 4 of 5.\n\nIt answers before the real server does. Pull it and it goes quiet for a while.\n\n- R."],
		"clue": "The box had no brand and no owner. Only a sticker: \"UNIT 4 OF 5\".",
		"lesson": "An access point joins Wi-Fi to the cabled network, and DHCP hands out addresses so nobody has to type them.",
	}
	for i in 3:
		var id := "lap%d" % (i + 1)
		f.devices.append({"id": id, "type": "laptop", "name": "LAPTOP-%d" % (i + 1), "seat": ["L0", "L1", "R1"][i],
			"cfg": {"dhcp": true, "ssid": "LANTERN", "key": "hotcocoa"}})
		f.plan[id] = {"dhcp": true}
		f.goals.append({"src": id, "target": "192.168.4.10", "service": "", "text": "LAPTOP-%d reaches SERVER" % (i + 1)})
	return f


static func _cut_off() -> Dictionary:
	var r1 := {"ifaces": ports(["192.168.1.1", "10.0.0.1"]), "routes": [{"net": "192.168.3.0", "mask": M, "via": "10.0.0.2"}]}
	var r2 := {"ifaces": ports(["192.168.3.1", "10.0.0.2"]), "routes": [{"net": "192.168.1.0", "mask": M, "via": "10.0.0.1"}]}
	var r1_now := r1.duplicate(true)
	r1_now.routes[0].via = "10.0.0.99"
	return {
		"title": "Cut Off", "client": "Halden Print, Sales and Design", "theme": "split", "room": Vector2(11, 9),
		"zones": ["SALES", "DESIGN"],
		"brief": "The festival posters go to print at midnight, but Sales and Design cannot reach each other. One router is missing, and the other forgot the way.",
		"devices": [
			{"id": "pc1", "type": "pc", "name": "SALES-1", "seat": "L0", "cfg": host("192.168.1.10", "192.168.1.1")},
			{"id": "pc2", "type": "pc", "name": "SALES-2", "seat": "L1", "cfg": host("192.168.1.11", "192.168.1.1")},
			{"id": "pc3", "type": "pc", "name": "DESIGN-1", "seat": "R1", "cfg": host("192.168.3.10", "192.168.3.1")},
			{"id": "server1", "type": "server", "name": "FILES", "seat": "BR",
				"cfg": host("192.168.3.20", "192.168.3.1").merged({"services": {"file": true}})},
			{"id": "switch1", "type": "switch", "name": "SWITCH-1"}, {"id": "switch2", "type": "switch", "name": "SWITCH-2"},
			{"id": "router1", "type": "router", "name": "ROUTER-1", "cfg": r1_now},
		],
		"bays": {0: "switch1", 1: "switch2", 2: "router1"},
		"buy": [{"id": "router2", "type": "router", "name": "ROUTER-2"}],
		"plan": {
			"pc1": host("192.168.1.10", "192.168.1.1"), "pc2": host("192.168.1.11", "192.168.1.1"),
			"pc3": host("192.168.3.10", "192.168.3.1"),
			"server1": host("192.168.3.20", "192.168.3.1").merged({"services": {"file": true}}),
			"router1": r1, "router2": r2,
		},
		"wires": [["pc1", 0, "j_pc1", 0], ["pc2", 0, "j_pc2", 0], ["pc3", 0, "j_pc3", 0], ["server1", 0, "j_server1", 0],
			["j_pc1", 1, "switch1", 0], ["j_pc2", 1, "switch1", 1], ["switch1", 7, "router1", 0],
			["j_pc3", 1, "switch2", 0], ["j_server1", 1, "switch2", 1]],
		"solve": [["switch2", 7, "router2", 0], ["router1", 1, "router2", 1]],
		"goals": [
			{"src": "pc1", "target": "192.168.3.20", "service": "file", "text": "SALES-1 opens FILES"},
			{"src": "pc2", "target": "192.168.3.10", "service": "", "text": "SALES-2 reaches DESIGN-1"},
			{"src": "pc3", "target": "192.168.1.10", "service": "", "text": "DESIGN-1 reaches SALES-1"},
		],
		"order": [["buy", "router2"], ["cable", "switch2", 7, "router2", 0], ["cable", "router1", 1, "router2", 1],
			["set", "router2", "P1"], ["set", "router2", "P2"], ["set", "router1"], ["set", "router2"]],
		"faults": ["loose", "broken", "bad_route", "bad_gateway", "power_off", "service_off"],
		"notes": ["Router log, 03:12\nroute 192.168.3.0 changed\nuser: rook\n\nThat account was closed a month ago."],
		"clue": "The route was changed at 03:12 at night, by an account that should have been closed.",
		"lesson": "Each router only knows its own networks. A route tells it who to hand a message to next, and the way back needs one too.",
	}


static func _the_core() -> Dictionary:
	var site := "www.packetworks.net"
	var web := host("192.168.2.10", "192.168.2.1")
	var dns := host("192.168.2.20", "192.168.2.1")
	return {
		"title": "The Core", "client": "Packet Works", "theme": "core", "room": Vector2(10, 9), "listener": "box1",
		"brief": "Our own website is down, so nobody in the tower can call for help. The router is gone, the name server is blank, and something in the last bay is humming.",
		"devices": [
			{"id": "pc1", "type": "pc", "name": "DESK-1", "seat": "L0", "cfg": host("192.168.1.10", "192.168.1.1", "192.168.2.20")},
			{"id": "pc2", "type": "pc", "name": "DESK-2", "seat": "R1", "cfg": host("192.168.1.11", "192.168.1.1")},
			{"id": "server1", "type": "server", "name": "WEB", "seat": "BR", "cfg": web.merged({"services": {"web": false}})},
			{"id": "server2", "type": "server", "name": "DNS", "seat": "BL", "cfg": dns.merged({"services": {"dns": true}, "records": {}})},
			{"id": "switch1", "type": "switch", "name": "SWITCH-1"}, {"id": "switch2", "type": "switch", "name": "SWITCH-2"},
			{"id": "box1", "type": "box", "name": "UNIT 5", "cfg": host("192.168.2.66", "192.168.2.1")},
		],
		"bays": {0: "switch1", 1: "switch2", 3: "box1"},
		"buy": [{"id": "router1", "type": "router", "name": "ROUTER-1"}],
		"plan": {
			"pc1": host("192.168.1.10", "192.168.1.1", "192.168.2.20"), "pc2": host("192.168.1.11", "192.168.1.1", "192.168.2.20"),
			"server1": web.merged({"services": {"web": true}}),
			"server2": dns.merged({"services": {"dns": true}, "records": {site: "192.168.2.10"}}),
			"router1": {"ifaces": ports(["192.168.1.1", "192.168.2.1"])},
		},
		"wires": [["pc1", 0, "j_pc1", 0], ["pc2", 0, "j_pc2", 0], ["server1", 0, "j_server1", 0], ["server2", 0, "j_server2", 0],
			["j_pc1", 1, "switch1", 0], ["j_pc2", 1, "switch1", 1], ["j_server1", 1, "switch2", 0], ["j_server2", 1, "switch2", 1],
			["box1", 0, "switch2", 4]],
		"solve": [["switch1", 7, "router1", 0], ["router1", 1, "switch2", 7]],
		"goals": [
			{"src": "pc1", "target": site, "service": "web", "text": "DESK-1 opens www.packetworks.net"},
			{"src": "pc2", "target": site, "service": "web", "text": "DESK-2 opens www.packetworks.net"},
		],
		"order": [["buy", "router1"], ["cable", "switch1", 7, "router1", 0], ["cable", "router1", 1, "switch2", 7], ["set", "router1"],
			["set", "pc2"], ["set", "server2"], ["set", "server1"]],
		"faults": ["loose", "broken", "power_off", "bad_record", "service_off", "bad_gateway"], "fault_count": 2,
		"notes": ["If you got this far, you are good.\n\nSorry I made it hard. It had to be hard.\n\n- Rook"],
		"clue": "Rook broke the network to starve the Listener. Every repair you made fed it, until you pulled Unit 5.",
		"lesson": "DNS turns a name into an address. Only then can the browser ask the web server for the page.",
	}
