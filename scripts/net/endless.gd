class_name Endless
extends RefCounted
## Builds random floors from floor 6 up. Starts from a network that works, then takes parts away.
## The same seed always gives the same floor.

const CLIENTS := {
	"home": ["The Okafor Flat", "Apartment 6C", "The Lindqvist Family"],
	"shop": ["Pixel & Pine Records", "Corner Hardware", "Mimi's Bakery"],
	"clinic": ["Northside Dental", "Paws Vet Clinic", "Eastgate Eye Care"],
	"office": ["Brightside Travel", "Tallow Architects", "Quill Legal"],
}
const BRIEFS := {
	"files": "They need every computer to open the file server.",
	"internet": "They want every computer online.",
	"website": "Their website has to open by name, from every desk.",
	"wifi": "They want Wi-Fi in the whole room, and nobody wants to type addresses.",
}
const LESSONS := {
	"files": "Devices with the same first three numbers are neighbours: a switch is all they need.",
	"internet": "The internet is just more networks. The gateway is the first step out of yours.",
	"website": "Opening a website is two trips: one to DNS for the address, one to the web server for the page.",
	"wifi": "Wi-Fi name, Wi-Fi password, cable to the switch, DHCP: four things, checked in that order.",
}
const M := "255.255.255.0"


static func make(n: int, run_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([n, run_seed])
	var level := n - 6                                   # 0 on the first endless floor
	var themes: Array = CLIENTS.keys()
	var theme: String = themes[rng.randi() % themes.size()]
	var asks := ["files", "internet"] if level < 1 else ["files", "internet", "website", "wifi"]
	var ask: String = asks[rng.randi() % asks.size()]
	var f := {
		"id": n, "title": "Floor %d" % n, "client": CLIENTS[theme][rng.randi() % 3], "theme": theme, "endless": true,
		"brief": BRIEFS[ask], "lesson": LESSONS[ask], "ask": ask,
		"room": Vector2(rng.randi_range(9, 12), rng.randi_range(8, 10)), "bay_count": 4,
		"devices": [], "bays": {}, "buy": [], "plan": {}, "wires": [], "solve": [], "goals": [],
		"fault_count": mini(1 + level / 3, 3),
	}
	var count := clampi(2 + rng.randi_range(0, 1) + level / 3, 2, 6)
	var a := rng.randi_range(10, 90)
	match ask:
		"files": _files(f, count, a)
		"internet": _internet(f, count, a)
		"website": _website(f, count, a)
		"wifi": _wifi(f, mini(count, 5), a)
	# Take things away. More goes missing the higher you climb.
	var gear: Array = f.devices.filter(func(d: Dictionary) -> bool: return d.type in ["switch", "router", "ap"])
	f.right_wires = f.wires.duplicate(true)
	var missing := []
	for d in gear:
		var budget_left: bool = missing.size() < (1 if level < 2 else 2)
		if budget_left and (d.type == "ap" or rng.randf() < 0.6):
			missing.append(d.id)
			f.devices.erase(d)
			for b in f.bays.keys():
				if f.bays[b] == d.id:
					f.bays.erase(b)
			f.buy.append({"id": d.id, "type": d.type, "name": d.name})
	var kept := []
	for w in f.wires:
		if w[0] in missing or w[2] in missing or rng.randf() < 0.25:
			f.solve.append(w)
		else:
			kept.append(w)
	f.wires = kept
	f.right_wires = kept
	var blanks := 0
	for d in f.devices:
		if d.type == "pc" and blanks < 1 + level / 3 and rng.randf() < 0.5:
			d.cfg = {}
			blanks += 1
		elif d.type == "server" and d.cfg.has("services") and rng.randf() < 0.35:
			for k in d.cfg.services:
				d.cfg.services[k] = false
	f.pre_faults = mini(level / 2, 2) if f.buy.is_empty() and f.solve.is_empty() else 0
	return Floors.finish(f)


static func _seat(i: int) -> String:
	return ["L0", "R1", "L1", "R0", "L2", "R2"][i]


static func _add(f: Dictionary, id: String, type: String, label: String, cfg: Dictionary, seat := "") -> void:
	var d := {"id": id, "type": type, "name": label, "cfg": cfg.duplicate(true)}
	if seat != "":
		d.seat = seat
	f.devices.append(d)
	f.plan[id] = cfg.duplicate(true)


static func _pcs(f: Dictionary, count: int, a: int, gw: String, dns: String, target: String, service: String, goal: String) -> void:
	_add(f, "switch1", "switch", "SWITCH-1", {})
	f.bays[0] = "switch1"
	for i in count:
		var id := "pc%d" % (i + 1)
		_add(f, id, "pc", "PC-%d" % (i + 1), Floors.host("192.168.%d.%d" % [a, 10 + i], gw, dns), _seat(i))
		f.wires.append([id, 0, "j_" + id, 0])
		f.wires.append(["j_" + id, 1, "switch1", i])
		f.goals.append({"src": id, "target": target, "service": service, "text": "PC-%d %s" % [i + 1, goal]})


static func _files(f: Dictionary, count: int, a: int) -> void:
	var ip := "192.168.%d.200" % a
	_pcs(f, count, a, "", "", ip, "file", "opens FILES")
	_add(f, "server1", "server", "FILES", Floors.host(ip).merged({"services": {"file": true}}), "BR")
	f.wires.append_array([["server1", 0, "j_server1", 0], ["j_server1", 1, "switch1", 7]])
	f.faults = ["loose", "broken", "power_off", "dead_switch", "service_off"]


static func _internet(f: Dictionary, count: int, a: int) -> void:
	_pcs(f, count, a, "192.168.%d.1" % a, "", "203.0.113.10", "", "reaches INTERNET")
	_add(f, "server1", "server", "INTERNET", Floors.host("203.0.113.10", "203.0.113.1"), "BR")
	_add(f, "router1", "router", "ROUTER-1", {"ifaces": Floors.ports(["192.168.%d.1" % a, "203.0.113.1"])})
	f.bays[1] = "router1"
	f.wires.append_array([["switch1", 7, "router1", 0], ["server1", 0, "j_server1", 0], ["router1", 1, "j_server1", 1]])
	f.faults = ["loose", "broken", "power_off", "dead_switch", "bad_host_ip", "bad_gateway", "router_swap"]


static func _website(f: Dictionary, count: int, a: int) -> void:
	var b := a + 100
	var site: String = "www.%s.net" % ["pixelpine", "eastgate", "brightside", "mimis"][a % 4]
	_pcs(f, mini(count, 4), a, "192.168.%d.1" % a, "192.168.%d.20" % b, site, "web", "opens " + site)
	_add(f, "server1", "server", "WEB", Floors.host("192.168.%d.10" % b, "192.168.%d.1" % b).merged({"services": {"web": true}}), "BR")
	_add(f, "server2", "server", "DNS", Floors.host("192.168.%d.20" % b, "192.168.%d.1" % b).merged(
		{"services": {"dns": true}, "records": {site: "192.168.%d.10" % b}}), "BL")
	_add(f, "switch2", "switch", "SWITCH-2", {})
	_add(f, "router1", "router", "ROUTER-1", {"ifaces": Floors.ports(["192.168.%d.1" % a, "192.168.%d.1" % b])})
	f.bays[1] = "switch2"
	f.bays[2] = "router1"
	f.wires.append_array([["switch1", 7, "router1", 0], ["router1", 1, "switch2", 7], ["server1", 0, "j_server1", 0],
		["server2", 0, "j_server2", 0], ["j_server1", 1, "switch2", 0], ["j_server2", 1, "switch2", 1]])
	f.faults = ["loose", "broken", "power_off", "dead_switch", "bad_gateway", "bad_record", "service_off", "router_swap"]


static func _wifi(f: Dictionary, count: int, a: int) -> void:
	var srv := "192.168.%d.10" % a
	var ssid: String = ["GUEST", "UPSTAIRS", "BACKROOM", "FRONTDESK"][a % 4]
	var key: String = ["tangerine", "moonlight", "paperclip", "bluebird"][(a / 4) % 4]
	_add(f, "switch1", "switch", "SWITCH-1", {})
	f.bays[0] = "switch1"
	_add(f, "server1", "server", "SERVER", Floors.host(srv).merged({"services": {"dhcp": true},
		"pool": {"start": "192.168.%d.100" % a, "mask": M, "gw": "192.168.%d.1" % a, "dns": ""}}), "BR")
	_add(f, "ap1", "ap", "WI-FI-1", {"ssid": ssid, "key": key})
	f.ap_spot = "F"
	f.wires.append_array([["server1", 0, "j_server1", 0], ["j_server1", 1, "switch1", 7], ["ap1", 0, "j_ap1", 0], ["j_ap1", 1, "switch1", 0]])
	for i in count:
		var id := "lap%d" % (i + 1)
		_add(f, id, "laptop", "LAPTOP-%d" % (i + 1), {"dhcp": true, "ssid": ssid, "key": key}, _seat(i))
		f.goals.append({"src": id, "target": srv, "service": "", "text": "LAPTOP-%d reaches SERVER" % (i + 1)})
	f.faults = ["loose", "broken", "power_off", "dead_switch", "wifi_renamed", "dhcp_off"]
