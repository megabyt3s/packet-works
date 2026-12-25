class_name NetSim
extends RefCounted
## The network rules. No graphics code in here, so it can be tested on its own.
##
## It is a teaching model, not a real protocol stack. It answers one question:
## "If this device sends a message there, which way does it go and where does it stop?"
##
## Device types: pc, laptop, server, box (the unknown device), switch, router, ap,
## jack (a wall socket: two ports that are the same wire).

const HOSTS := ["pc", "laptop", "server", "box"]
const BRIDGES := ["switch", "ap", "jack"]
const PORTS := {"pc": 1, "laptop": 0, "server": 1, "box": 1, "switch": 8, "router": 4, "ap": 1, "jack": 2}
const MAX_HOPS := 16

var devices := {}
var links: Array = []
var _next_link := 1
var _leases := {}          # DHCP answers, remembered only while one ping is being worked out
var _in_ping := false


# ------------------------------------------------------------------ building

func add_device(id: String, type: String, label: String, cfg := {}) -> Dictionary:
	var d := {
		"id": id, "type": type, "name": label, "ports": PORTS[type], "power": true, "dead": false,
		"ifaces": [], "gw": "", "dns": "", "dhcp": false, "routes": [],
		"services": {}, "records": {}, "pool": {}, "ssid": "", "key": "",
	}
	if type in HOSTS:
		d.ifaces = [{"ip": "", "mask": "255.255.255.0"}]
	elif type == "router":
		for i in PORTS[type]:
			d.ifaces.append({"ip": "", "mask": "255.255.255.0"})
	configure(d, cfg)
	devices[id] = d
	return d


## Writes a config dictionary onto a device. "ip"/"mask" are shorthands for the first address.
func configure(d: Dictionary, cfg: Dictionary) -> void:
	for k in cfg:
		if k == "ip" or k == "mask":
			d.ifaces[0][k] = cfg[k]
		elif k == "ifaces":
			for i in cfg.ifaces.size():
				d.ifaces[i] = cfg.ifaces[i].duplicate()
		elif cfg[k] is Dictionary or cfg[k] is Array:
			d[k] = cfg[k].duplicate(true)
		else:
			d[k] = cfg[k]


func remove_device(id: String) -> void:
	links = links.filter(func(l): return l.a != id and l.b != id)
	devices.erase(id)


func link_at(dev: String, port: int) -> Dictionary:
	for l in links:
		if (l.a == dev and l.ap == port) or (l.b == dev and l.bp == port):
			return l
	return {}


func add_link(a: String, ap: int, b: String, bp: int, state := "ok") -> Dictionary:
	var l := {"id": _next_link, "a": a, "ap": ap, "b": b, "bp": bp, "state": state}
	_next_link += 1
	links.append(l)
	return l


func remove_link(id: int) -> void:
	links = links.filter(func(l): return l.id != id)


func snapshot() -> Dictionary:
	return {"devices": devices.duplicate(true), "links": links.duplicate(true), "next": _next_link}


func restore(s: Dictionary) -> void:
	devices = s.devices.duplicate(true)
	links = s.links.duplicate(true)
	_next_link = s.next


# ------------------------------------------------------------------ addresses

static func ip_to_int(ip: String) -> int:
	var parts := ip.strip_edges().split(".")
	if parts.size() != 4:
		return -1
	var n := 0
	for p in parts:
		if not p.is_valid_int() or p.length() > 3 or p.begins_with("-") or p.begins_with("+"):
			return -1
		var v := p.to_int()
		if v > 255:
			return -1
		n = n * 256 + v
	return n


static func int_to_ip(n: int) -> String:
	return "%d.%d.%d.%d" % [(n >> 24) & 255, (n >> 16) & 255, (n >> 8) & 255, n & 255]


static func is_ip(ip: String) -> bool:
	return ip_to_int(ip) >= 0


static func is_mask(mask: String) -> bool:
	var n := ip_to_int(mask)
	if n <= 0:
		return false
	var inv := (~n) & 0xFFFFFFFF
	return (inv & (inv + 1)) == 0


static func same_net(a: String, b: String, mask: String) -> bool:
	var x := ip_to_int(a)
	var y := ip_to_int(b)
	var m := ip_to_int(mask)
	return x >= 0 and y >= 0 and m >= 0 and (x & m) == (y & m)


static func network_of(ip: String, mask: String) -> String:
	if not is_ip(ip) or not is_ip(mask):
		return "?"
	return int_to_ip(ip_to_int(ip) & ip_to_int(mask))


# ------------------------------------------------------------------ cabling rules

## Returns "" when the cable is allowed, or a reason code (see Explain.WRONG).
func can_link(a: String, ap: int, b: String, bp: int) -> String:
	if a == b:
		return "same_device"
	if not link_at(a, ap).is_empty() or not link_at(b, bp).is_empty():
		return "port_taken"
	var ta: String = devices[a].type
	var tb: String = devices[b].type
	var side_a := _panel_side(a, ap)
	var side_b := _panel_side(b, bp)
	if ta == "jack" and tb == "jack":
		return "jack_to_jack"
	# Sockets on the panel lead to a computer or server somewhere in the room.
	var end_a := _far_type(a) if side_a else ta
	var end_b := _far_type(b) if side_b else tb
	if end_a in HOSTS and end_b in HOSTS and ta != "jack" and tb != "jack":
		return "host_to_host"
	if (end_a == "pc" and tb == "router") or (end_b == "pc" and ta == "router"):
		return "pc_to_router"
	if ta in ["switch", "ap", "jack"] and tb in ["switch", "ap", "jack"] and _bridged(a, b):
		return "loop"
	return ""


func _panel_side(dev: String, port: int) -> bool:
	return devices[dev].type == "jack" and port == 1


func _far_type(jack: String) -> String:
	return devices[jack].get("serves", "")


## True when two bridging devices already share one local network (a second cable would make a loop).
func _bridged(a: String, b: String) -> bool:
	var seen := {a: true}
	var todo := [a]
	while not todo.is_empty():
		var cur: String = todo.pop_back()
		if cur == b:
			return true
		if not devices[cur].type in BRIDGES:
			continue
		for n in _neighbours(cur):
			if not seen.has(n.to):
				seen[n.to] = true
				todo.append(n.to)
	return false


# ------------------------------------------------------------------ local delivery

func _neighbours(id: String) -> Array:
	var out := []
	for l in links:
		if l.a == id:
			out.append({"to": l.b, "out": l.ap, "in": l.bp, "link": l.id, "state": l.state})
		elif l.b == id:
			out.append({"to": l.a, "out": l.bp, "in": l.ap, "link": l.id, "state": l.state})
	var d: Dictionary = devices[id]
	if d.type == "laptop":
		for o in devices.values():
			if o.type == "ap" and o.ssid == d.ssid and o.key == d.key and o.ssid != "":
				out.append({"to": o.id, "out": 0, "in": -1, "link": 0, "state": "ok"})
				break
	elif d.type == "ap":
		for o in devices.values():
			if o.type == "laptop" and o.ssid == d.ssid and o.key == d.key and d.ssid != "":
				out.append({"to": o.id, "out": -1, "in": 0, "link": 0, "state": "ok"})
	return out


## Breadth-first walk of one local network, starting out of one port.
## `accept` gets (device id, in-port) for every end device it reaches.
func _walk(from: String, port: int, healthy_only: bool, accept: Callable) -> Array:
	var prev := {from: null}
	var todo: Array = [from]
	while not todo.is_empty():
		var cur: String = todo.pop_front()
		if cur != from and not devices[cur].type in BRIDGES:
			continue
		for n in _neighbours(cur):
			if cur == from and devices[from].type == "router" and n.out != port:
				continue
			if prev.has(n.to):
				continue
			if healthy_only and (n.state != "ok" or not is_up(n.to)):
				continue
			prev[n.to] = {"from": cur, "to": n.to, "link": n.link, "fp": n.out, "tp": n["in"], "state": n.state}
			if accept.call(n.to, n["in"]):
				var path := []
				var at: String = n.to
				while prev[at] != null:
					path.push_front(prev[at])
					at = prev[at].from
				return path
			todo.append(n.to)
	return []


func is_up(id: String) -> bool:
	return devices[id].power and not devices[id].dead


func _iface_ip(id: String, port: int) -> String:
	var d: Dictionary = devices[id]
	if d.type == "router":
		return d.ifaces[port].ip if port >= 0 else ""
	if d.type in HOSTS:
		return host_config(id).get("ip", "")
	return ""


## Tries to reach `ip` inside the local network. {steps, code, at}
func _local_find(from: String, port: int, ip: String) -> Dictionary:
	var match_ip := func(id: String, p: int) -> bool: return _iface_ip(id, p) == ip and ip != ""
	var path := _walk(from, port, true, match_ip)
	if not path.is_empty():
		return {"steps": path, "code": "", "at": path[-1].to}
	# Not reachable. Look again ignoring faults, to find out what is in the way.
	path = _walk(from, port, false, match_ip)
	if not path.is_empty():
		return _cut_at_fault(path)
	# Nobody has that address. The message still travels to the nearest switch, access point or router.
	for healthy in [true, false]:
		path = _walk(from, port, healthy, func(id: String, _p: int) -> bool: return devices[id].type != "jack")
		if path.is_empty():
			continue
		if healthy:
			return {"steps": path, "code": "no_answer", "at": path[-1].to}
		return _cut_at_fault(path)
	# The cable may end in a wall socket with nothing behind it.
	path = _walk(from, port, true, func(id: String, _p: int) -> bool: return devices[id].type == "jack")
	if not path.is_empty():
		return {"steps": path, "code": "socket_empty", "at": path[-1].to}
	return {"steps": [], "code": "no_cable", "at": from}


func _cut_at_fault(path: Array) -> Dictionary:
	var done := []
	for s in path:
		if s.state != "ok":
			done.append(s)
			return {"steps": done, "code": "cable_" + s.state, "at": s.from, "link": s.link}
		done.append(s)
		if not is_up(s.to):
			return {"steps": done, "code": "device_dead" if devices[s.to].dead else "device_off", "at": s.to}
	return {"steps": done, "code": "no_answer", "at": path[-1].to}


# ------------------------------------------------------------------ host settings

## The address a computer really uses: typed in by hand, or handed out by DHCP.
func host_config(id: String) -> Dictionary:
	var d: Dictionary = devices[id]
	if not d.type in HOSTS:
		return {}
	if not d.dhcp:
		return {"ip": d.ifaces[0].ip, "mask": d.ifaces[0].mask, "gw": d.gw, "dns": d.dns}
	if not _in_ping:
		return dhcp_lease(id)
	if not _leases.has(id):
		_leases[id] = dhcp_lease(id)
	return _leases[id]


## Asks the local network for an address. The unknown device answers fastest, so it wins.
func dhcp_lease(id: String) -> Dictionary:
	if not is_up(id):
		return {}
	var best := {}
	for type in ["box", "server"]:
		var is_dhcp := func(o: String, _p: int) -> bool:
			return devices[o].type == type and devices[o].services.get("dhcp", false)
		var path := _walk(id, 0, true, is_dhcp)
		if not path.is_empty():
			best = devices[path[-1].to]
			break
	if best.is_empty():
		return {}
	var clients := []
	for o in devices.values():
		if o.dhcp:
			clients.append(o.id)
	clients.sort()
	var start := ip_to_int(best.pool.get("start", ""))
	if start < 0:
		return {}
	return {
		"ip": int_to_ip(start + clients.find(id)), "mask": best.pool.get("mask", "255.255.255.0"),
		"gw": best.pool.get("gw", ""), "dns": best.pool.get("dns", ""), "from": best.id,
	}


## Shows how far a request for an address got, and blames a fault on the way if there is one.
func _lost_dhcp(id: String) -> Dictionary:
	var is_dhcp := func(o: String, _p: int) -> bool:
		return devices[o].type == "server" and devices[o].services.get("dhcp", false)
	var path := _walk(id, 0, false, is_dhcp)
	if not path.is_empty():
		return _cut_at_fault(path)
	var hop := _local_find(id, 0, "0.0.0.0")
	if hop.code == "no_answer":
		hop.code = "dhcp_silent"
	return hop


# ------------------------------------------------------------------ routing

## Sends one message one way. {ok, steps, code, at, ...}
func route(src: String, dst_ip: String) -> Dictionary:
	var out := {"ok": false, "steps": [], "code": "", "at": src, "dst": ""}
	var cur := src
	var next_ip := ""
	var port := 0
	if not is_up(src):
		out.code = "device_dead" if devices[src].dead else "device_off"
		return out
	if devices[src].type in HOSTS:
		var problem := _host_problem(src, dst_ip)
		if problem == "dhcp_silent":
			var ask := _lost_dhcp(src)
			out.steps = ask.steps
			out.at = ask.at
			out.link = ask.get("link", 0)
			problem = ask.code
		if problem != "":
			out.code = problem
			return out
		var cfg := host_config(src)
		# An address handed out by the unknown device leads nowhere.
		if cfg.has("from") and devices[cfg.from].type == "box":
			var trap := _walk(src, 0, true, func(o: String, _p: int) -> bool: return o == cfg.from)
			out.steps = trap
			out.at = cfg.from
			out.code = "rogue_address"
			return out
		if cfg.ip == dst_ip:
			out.ok = true
			out.dst = src
			return out
		var via_gateway := not same_net(cfg.ip, dst_ip, cfg.mask)
		next_ip = cfg.gw if via_gateway else dst_ip
		var hop := _local_find(src, 0, next_ip)
		out.steps.append_array(hop.steps)
		if hop.code != "":
			out.at = hop.at
			out.link = hop.get("link", 0)
			out.code = "gateway_silent" if via_gateway and hop.code == "no_answer" else hop.code
			return out
		cur = hop.at
		port = hop.steps[-1].tp
	for _i in MAX_HOPS:
		var d: Dictionary = devices[cur]
		if d.type != "router":
			out.at = cur
			out.dst = cur
			out.ok = _iface_ip(cur, 0) == dst_ip
			if not out.ok:
				out.code = "not_a_router"
			return out
		for i in d.ifaces.size():
			if d.ifaces[i].ip == dst_ip:
				out.ok = true
				out.at = cur
				out.dst = cur
				return out
		var pick := _pick_route(d, dst_ip)
		if pick.code != "":
			out.at = cur
			out.code = pick.code
			return out
		port = pick.port
		var hop := _local_find(cur, port, pick.next)
		if hop.code == "no_cable":
			hop.code = "router_port_empty"
		out.steps.append_array(hop.steps)
		if hop.code != "":
			out.at = hop.at
			out.link = hop.get("link", 0)
			out.port = port
			out.code = hop.code
			return out
		cur = hop.at
	out.at = cur
	out.code = "going_in_circles"
	return out


func _host_problem(id: String, dst_ip: String) -> String:
	var d: Dictionary = devices[id]
	if d.type == "laptop":
		if _neighbours(id).is_empty():
			for o in devices.values():
				if o.type == "ap":
					return "wifi_name" if o.ssid != d.ssid else "wifi_key"
			return "wifi_none"
	elif link_at(id, 0).is_empty():
		return "no_cable"
	var cfg := host_config(id)
	if cfg.is_empty():
		return "dhcp_silent"
	if cfg.ip == "":
		return "no_ip"
	if not is_ip(cfg.ip):
		return "bad_ip"
	if not is_mask(cfg.mask):
		return "bad_mask"
	var twin := _walk(id, 0, true, func(o: String, p: int) -> bool: return _iface_ip(o, p) == cfg.ip)
	if not twin.is_empty():
		return "same_ip"
	if not same_net(cfg.ip, dst_ip, cfg.mask):
		if cfg.gw == "":
			return "no_gateway"
		if not is_ip(cfg.gw) or not same_net(cfg.ip, cfg.gw, cfg.mask):
			return "gateway_outside"
	return ""


## Longest matching route wins; directly connected networks win over typed-in routes.
func _pick_route(d: Dictionary, dst_ip: String) -> Dictionary:
	for i in d.ifaces.size():
		if d.ifaces[i].ip != "" and same_net(d.ifaces[i].ip, dst_ip, d.ifaces[i].mask):
			return {"code": "", "port": i, "next": dst_ip}
	var best := {}
	var best_mask := -1
	for r in d.routes:
		if is_ip(r.net) and is_ip(r.mask) and same_net(r.net, dst_ip, r.mask) and ip_to_int(r.mask) > best_mask:
			best = r
			best_mask = ip_to_int(r.mask)
	if best.is_empty():
		return {"code": "no_route"}
	for i in d.ifaces.size():
		if d.ifaces[i].ip != "" and same_net(d.ifaces[i].ip, best.via, d.ifaces[i].mask):
			return {"code": "", "port": i, "next": best.via}
	return {"code": "bad_route"}


# ------------------------------------------------------------------ full tests

## There and back again: the answer has to find its way home too.
## Steps carry a "leg": dns, request or reply.
func ping(src: String, target: String, service := "") -> Dictionary:
	_leases = {}
	_in_ping = true
	var out := _ping(src, target, service)
	_in_ping = false
	return out


func _ping(src: String, target: String, service: String) -> Dictionary:
	var out := {"ok": false, "src": src, "target": target, "service": service, "ip": target,
		"steps": [], "code": "", "at": src, "leg": "request", "dst": ""}
	if not is_ip(target):
		var ans := resolve(src, target)
		out.steps.append_array(ans.steps)
		if ans.code != "":
			out.code = ans.code
			out.at = ans.at
			out.leg = "dns"
			out.link = ans.get("link", 0)
			return out
		out.ip = ans.ip
	var there := route(src, out.ip)
	_take(out, there, "request")
	if not there.ok:
		return out
	out.dst = there.dst
	if service != "" and not devices[there.dst].services.get(service, false):
		out.code = "service_off"
		out.at = there.dst
		return out
	var home: String = host_config(src).get("ip", "")
	if devices[src].type == "router":
		out.ok = true
		return out
	var back := route(there.dst, home)
	_take(out, back, "reply")
	out.ok = back.ok
	return out


func _take(out: Dictionary, part: Dictionary, leg: String) -> void:
	for s in part.steps:
		var c: Dictionary = s.duplicate()
		c.leg = leg
		out.steps.append(c)
	out.leg = leg
	out.code = part.code
	out.at = part.at
	out.link = part.get("link", 0)
	if part.has("port"):
		out.port = part.port


## Turns a name such as www.packetworks.net into an address by asking the DNS server.
func resolve(src: String, name: String) -> Dictionary:
	var out := {"ip": "", "steps": [], "code": "", "at": src}
	name = name.to_lower().strip_edges()
	var problem := _host_problem(src, "0.0.0.0")
	if not problem in ["", "no_gateway", "gateway_outside"]:
		var why := route(src, "0.0.0.0")
		out.code = why.code
		out.at = why.at
		out.link = why.get("link", 0)
		out.steps = why.steps.map(func(x: Dictionary) -> Dictionary: return x.merged({"leg": "dns"}))
		return out
	var dns: String = host_config(src).get("dns", "")
	if dns == "":
		out.code = "no_dns"
		return out
	var res := route(src, dns)
	for s in res.steps:
		var c: Dictionary = s.duplicate()
		c.leg = "dns"
		out.steps.append(c)
	if not res.ok:
		out.code = "dns_unreachable" if res.code in ["no_answer", "bad_ip"] else res.code
		out.at = res.at
		out.link = res.get("link", 0)
		return out
	out.at = res.dst
	if not devices[res.dst].services.get("dns", false):
		out.code = "dns_off"
		return out
	var ip: String = devices[res.dst].records.get(name, "")
	if ip == "":
		out.code = "dns_no_record"
		return out
	var back := route(res.dst, host_config(src).ip)
	for s in back.steps:
		var c: Dictionary = s.duplicate()
		c.leg = "dns"
		out.steps.append(c)
	if not back.ok:
		out.code = back.code
		out.at = back.at
		out.link = back.get("link", 0)
		return out
	out.ip = ip
	return out


## The list of routers and the final stop, for the tracert command.
func trace(src: String, target: String) -> Array:
	var res := ping(src, target)
	var stops := []
	for s in res.steps:
		if s.leg == "request" and not devices[s.to].type in BRIDGES:
			stops.append({"name": devices[s.to].name, "ip": _iface_ip(s.to, max(s.tp, 0))})
	return stops
