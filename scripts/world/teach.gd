class_name Teach
extends RefCounted
## A small lesson for one step, for a player who gives up on it. The player still does it, but every
## click is explained: first the idea with a picture, then the parts one by one, then what to remember.
##
## plan() returns {title, idea, pic, parts, recap}. Each part is {text, why, done: Callable}.
## The mentor shows the first part that is not done and points at the exact spot.

const GEAR := {
	"switch": ["a switch", "A switch joins the devices of one network. Everything you plug into it can talk to each other.", [["pc", "PC"], ["switch", "SWITCH"], ["server", "SERVER"]],
		"Same network, many devices: you need a switch."],
	"router": ["a router", "A router is the door between two networks. Without it, a message can never leave its own network.", [["pc", "NETWORK 1"], ["router", "ROUTER"], ["server", "NETWORK 2"]],
		"Two networks that have to talk: you need a router."],
	"ap": ["an access point", "Laptops have no cable. An access point turns the cabled network into Wi-Fi, so they can join through the air.", [["laptop", "LAPTOP"], ["ap", "ACCESS POINT"], ["switch", "SWITCH"]],
		"No cable? Then an access point has to bring the network to the device."],
}
## field: [title, idea, picture, where the value comes from, recap]
const FIELDS := {
	"IP": ["GIVE IT AN ADDRESS", "An IP address works like a house number. The first three numbers are the street, and everybody in the same network shares them. The last number is the house, and nobody else may have it.",
		[["pc", "SAME STREET"], ["switch", "SWITCH"], ["server", "OTHER HOUSE"]], "The address plan in Tickets has one address for every device.", "Same first three numbers as the neighbours, and a last number of its own."],
	"MASK": ["SET THE MASK", "The mask tells a device which part of an address is the street. 255.255.255.0 means: the first three numbers are the street, the last one is the house.",
		[["config", "255.255.255"], ["map", "STREET"], ["pc", "HOUSE"]], "It is the same mask for every device in this building.", "The mask here is always 255.255.255.0."],
	"GATEWAY": ["SHOW IT THE WAY OUT", "A device can only reach its own network. Messages for anywhere else go to the gateway. That is the router's address on this side.",
		[["pc", "DEVICE"], ["router", "GATEWAY"], ["server", "ELSEWHERE"]], "It is the address of the router port on this network.", "Gateway means the router's address on your own network."],
	"DNS": ["TELL IT WHO KNOWS THE NAMES", "People use names like www.shop.net, but messages need numbers. A DNS server is the phone book that turns a name into an address.",
		[["pc", "WHERE IS WWW?"], ["guide", "DNS"], ["server", "THE PAGE"]], "It is the address of the server that has the phone book.", "Names only work when a device knows its DNS server."],
	"WI-FI NAME": ["GIVE THE WI-FI ITS NAME", "Laptops look for one certain Wi-Fi name. The access point has to use exactly that name, letter by letter.",
		[["laptop", "LOOKS FOR IT"], ["ap", "SAME NAME"], ["check", "JOINED"]], "It is the name the laptops are looking for.", "The name has to match exactly on both sides."],
	"PASSWORD": ["SET THE WI-FI PASSWORD", "The laptops already know a password. They only get in when the access point has the same one.",
		[["laptop", "KNOWS IT"], ["lock", "SAME"], ["ap", "ACCESS POINT"]], "It is the password the laptops already use.", "Name and password both have to match."],
}


static func plan(lv, s: Dictionary) -> Dictionary:
	if s.is_empty():
		return {}
	var sim: NetSim = lv.sim
	var name := func(id: String) -> String: return String(sim.devices[id].name).trim_suffix(" socket") if sim.devices.has(id) else id
	var finished := func() -> bool: return Hints.is_done(lv, s)
	var open_computer := _part("Open your computer.", "Settings, shop and tests are all in there. It works from anywhere in the room.", func() -> bool: return lv.tablet.is_open or finished.call())
	var page := func(app: String, why: String) -> Dictionary:
		return _part("Go to %s." % app.capitalize(), why, func() -> bool: return (lv.tablet.is_open and lv.tablet.app == app) or finished.call())
	var panel := _part("Open the wall panel.", "Every socket in the room ends there. Switches and routers live there too.",
		func() -> bool: return (lv.mode == "panel" and not lv.tablet.is_open) or finished.call())
	match s.do:
		"buy":
			var g: Array = GEAR[s.type]
			var got := func() -> bool: return Hints._have(lv, s.type) or sim.devices.has(s.id)
			var up := func() -> bool: return sim.devices.has(s.id)
			var parts := [
				_part(open_computer.text, open_computer.why, func() -> bool: return lv.tablet.is_open or got.call()),
				_part("Go to Shop.", "Everything you can build with is sold there.", func() -> bool: return (lv.tablet.is_open and lv.tablet.app == "shop") or got.call()),
				_part("Buy %s." % g[0], "Bought by mistake? You can return it for the full price.", got),
			]
			if s.type == "ap":
				parts.append(_part("Hang it on the empty bracket on the wall.", "Up there its signal reaches the whole room.", up))
			else:
				parts.append(_part(panel.text, "Gear like this goes into the panel, close to all the sockets.", func() -> bool: return (lv.mode == "panel" and not lv.tablet.is_open and got.call()) or up.call()))
				parts.append(_part("Click an empty bay.", "A bay is a free place for one box. It gets its power there too.", up))
			return _made("ADD %s" % String(g[0]).to_upper(), g[1], g[2], parts, g[3])
		"cable":
			var a: String = name.call(s.a)
			var b: String = name.call(s.b)
			var kinds := [sim.devices[s.a].type, sim.devices[s.b].type]
			if s.ap == 0 and s.bp == 0 and "jack" in kinds:
				var dev: String = s.b if kinds[0] == "jack" else s.a
				return _made("PLUG IT INTO THE WALL", "A computer can only talk through a cable. In the wall next to it is a socket with the same name. Behind the wall, that socket leads to the big panel.",
					[["pc", a], ["cable", "CABLE"], ["todo", "WALL SOCKET"]], [
					_part("Click the port of %s." % name.call(dev), "The port is the small hole for the network plug. Now you hold one end of a cable.",
						func() -> bool: return (lv.held != null and lv.held.dev in [s.a, s.b]) or finished.call()),
					_part("Click the wall socket named %s." % name.call(dev), "The names match, so on the panel you can tell which socket belongs to whom.", finished),
				], "Every device goes into the wall socket with its own name.")
			var idea := "Each socket on the panel is one device in the room. A switch joins them, so every socket needs its own cable to the switch."
			var why := "Any free port on the switch is fine. They are all the same."
			var recap := "Every device that should talk needs a cable to the switch."
			var pic := [["todo", a], ["cable", "CABLE"], ["switch" if "switch" in kinds else "router", b]]
			if kinds == ["router", "router"]:
				idea = "Two routers pass messages to each other over their own cable. That cable is a tiny network with only two members."
				why = "Both ends have to be the ports with an address from that tiny network. The address plan lists them."
				recap = "Routers need a cable between them, on the ports that share a network."
				pic = [["router", a], ["cable", "CABLE"], ["router", b]]
			elif "router" in kinds:
				idea = "Each port of a router belongs to one network. The port only understands addresses from that network, so it matters which one you use."
				why = "The address plan says which port has which network."
				recap = "On a router the port matters. On a switch it does not."
			return _made("CONNECT THEM ON THE PANEL", idea, pic, [panel, _part("Hold the mouse on %s, drag to %s, and let go." % [a, b], why, finished)], recap)
		"set":
			return _setting(lv, s, name.call(s.dev), open_computer, page, finished)
		"unplug":
			var why: String = {"broken": "A cable can break inside. Both plugs sit tight, but nothing gets through, so the lights blink amber.",
				"rogue": "Somebody plugged in a box that also hands out addresses. The devices listen to it and end up in the wrong network.",
				"listener": "This box belongs to nobody, and it hears every message. Without its cable it hears nothing."}.get(s.get("why", ""), "This cable sits in a port that belongs to another network. The device behind it cannot be understood there.")
			var parts := [_part("Right-click the plug to pull it out.", "You get the price of the cable back.", finished)]
			if lv.port_of(s.dev, s.port).in_panel:
				parts.push_front(panel)
			return _made("PULL THE CABLE OUT", why, [["cable", "CABLE"], ["cross", "NOT LIKE THIS"], ["check", "OUT"]], parts, "When a link is wrong or broken, take it out first. Then make a new one.")
		"push":
			var parts := [_part("Click the plug to push it back in.", "The light next to it turns green when both ends hear each other.", finished)]
			if lv.port_of(s.dev, s.port).in_panel:
				parts.push_front(panel)
			return _made("A PLUG CAME LOOSE", "A plug that is only half in carries nothing. You can see it from the light: it blinks amber.",
				[["warn", "AMBER"], ["cable", "PUSH IN"], ["check", "GREEN"]], parts, "Amber light? Look at the plug first. It is the most common fault in real life too.")
		"power":
			return _made("SWITCH IT ON", "Without power a device is just a box. Everything that is plugged into it is cut off too.",
				[["warn", "DARK"], ["power", "BUTTON"], ["check", "RUNNING"]], [panel, _part("Click the power button of %s." % name.call(s.dev), "It is the small red button on the right side of the box.", finished)],
				"No lights at all? Check the power before anything else.")
		"replace":
			var bare := func() -> bool: return not sim.links.any(func(l: Dictionary) -> bool: return s.dev in [l.a, l.b]) or finished.call()
			return _made("SWAP THE BROKEN BOX", "This one is burnt out and cannot be repaired. Take it out, then put a new one in its place. The cables come out first.",
				[["cross", "BURNT OUT"], ["shop", "NEW ONE"], ["check", "RUNNING"]], [panel,
				_part("Right-click every plug on %s." % name.call(s.dev), "You will plug them into the new one later.", bare),
				_part("Right-click its name to take it out.", "Now the bay is free for the new one.", finished)], "Dead hardware is replaced: cables out, box out, new box in.")
		"read":
			return _made("COMPARE IT WITH THE PLAN", "The client gave you an address plan. It lists every device with its settings. When something is wrong and you cannot see it, compare, one device after the other.",
				[["tickets", "THE PLAN"], ["config", "SETTINGS"], ["check", "THE SAME"]], [open_computer,
				_part("Compare Tickets and Config.", String(s.get("tip", "")), finished)], "No idea where to look? Compare with the plan, line by line.")
		"test":
			var pic := [["pc", "SENDER"], ["packet", "MESSAGE"], ["server", "TARGET"]]
			var go := [open_computer, page.call("tickets", "The requests of the client are listed there, each with its own TEST button.")]
			if s.ok:
				go.append(_part("Press TEST at: %s." % s.text, "A message now travels the whole way and back.", finished))
				return _made("PROVE THAT IT WORKS", "A technician never says \"it should work\". You send a message and see if the answer comes back.", pic, go, "Build it, then test it.")
			go.append(_part("Press TEST at: %s." % s.text, "Watch where the message stops. The fault is right there.", finished))
			return _made("FIND THE PLACE WHERE IT STOPS", "You do not have to guess what is broken. Send a message and follow it. It travels until something stops it, and that is where you look.", pic, go,
				"Do not guess. Test, and look where the message stops.")
	return {}


## Everything that is set in Config.
static func _setting(lv, s: Dictionary, dev: String, open_computer: Dictionary, page: Callable, finished: Callable) -> Dictionary:
	var parts := [open_computer, page.call("config", "Every device can be set up from there."),
		_part("Choose %s." % dev, "Each device has its own page with its own settings.", func() -> bool: return (lv.tablet.is_open and lv.tablet.picked == s.dev) or finished.call())]
	match s.field:
		"DHCP":
			parts.append(_part("Turn DHCP %s." % s.value, "It is the switch at the top of the page.", finished))
			return _made("WHO PICKS THE ADDRESS?", "A device can have a typed address, or ask for one by itself. Asking is called DHCP. It is what your phone does when it joins a Wi-Fi.",
				[["laptop", "ADDRESS?"], ["server", "DHCP"], ["check", "HERE YOU GO"]], parts, "DHCP on: the device asks. DHCP off: you type.")
		"SERVICE":
			var what: String = String(s.service).to_upper()
			parts.append(_part("Turn on %s." % what, "The list is below the addresses.", finished))
			return _made("START THE SERVICE", "A server is a computer with programs that answer others. When the program is off, the message arrives, but nobody answers it.",
				[["packet", "MESSAGE"], ["server", what], ["check", "ANSWER"]], parts, "The way can be fine and still nobody answers. Then check the service.")
		"ROUTE":
			parts.append(_part("Add a route: network %s, hand to %s." % [s.net, s.value], "In words: everything for %s goes to the neighbour %s. That is the other router, on the shared cable." % [s.net, s.value], finished))
			return _made("PUT UP A SIGNPOST", "A router only knows the networks it touches. For any other network it needs a signpost: which neighbour should get the message? That signpost is called a route.",
				[["router", dev], ["map", "THAT WAY"], ["router", "NEIGHBOUR"]], parts, "A route says: for this network, hand it to that neighbour.")
		"RECORD":
			parts.append(_part("Point %s to %s." % [s.name, s.value], "On the left the name, on the right the address of the server that has the page.", finished))
			return _made("ADD A NAME TO THE PHONE BOOK", "The DNS server turns names into addresses. It can only do that for names that are in its list.",
				[["pc", "NAME?"], ["guide", "DNS"], ["server", "ADDRESS"]], parts, "A new website needs an entry: its name and its address.")
	if FIELDS.has(s.field):
		var f: Array = FIELDS[s.field]
		parts.append(_part("Type %s." % s.value, f[3], finished))
		return _made(f[0], f[1], f[2], parts, f[4])
	parts.append(_part("Type %s at port %s." % [s.value, s.field], "The devices on that side use this address as their gateway.", finished))
	return _made("GIVE THE ROUTER PORT AN ADDRESS", "A router lives in several networks at once, so each of its ports needs an address from the network it is plugged into.",
		[["pc", "THIS NETWORK"], ["router", "PORT " + s.field], ["server", "OTHER NETWORK"]], parts, "One router port, one network, one address.")


static func _part(text: String, why: String, done: Callable) -> Dictionary:
	return {"text": text, "why": why, "done": done}


static func _made(title: String, idea: String, pic: Array, parts: Array, recap: String) -> Dictionary:
	return {"title": title, "idea": idea, "pic": pic, "parts": parts, "recap": recap}


## The part the player is at. The last one when all are done.
static func at(p: Dictionary) -> int:
	for i in p.parts.size():
		if not p.parts[i].done.call():
			return i
	return p.parts.size() - 1


## Buying and mounting are one lesson, even though they are two steps for the hints.
static func same(a: Dictionary, b: Dictionary) -> bool:
	return a.get("do", "") == "buy" and b.get("do", "") == "buy" and a.id == b.id
