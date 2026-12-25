class_name Lessons
extends RefCounted
## Everything Dot can teach. No graphics code.
##
## IDEAS: one question per idea. The player answers before anything is explained.
##   seen     what can be observed when a test failed (optional). It never names the cause.
##   ask      the question
##   right    [answer, why it is right]
##   wrong    two of [answer, why not]. The reason points at the right idea, it never scolds.
##   note     the idea in one line, kept in the Notes app
##   pic      three icons with words, shown with the explanation
##
## words(): what to say about the next step, from vague to exact: soft, clue, answer.

const IDEAS := {
	"wall": {
		"seen": "The message never left {dev}.",
		"ask": "{dev} has no cable yet. Where does its cable go first?",
		"right": ["Into the wall socket with its name", "Behind the wall, that socket leads to the big panel, where everything meets."],
		"wrong": [["Straight into another computer", "Then only those two could talk. Everyone else would be left out."],
			["Into the router", "The router comes later. It joins whole networks, not single computers."]],
		"note": "A device plugs into the wall socket with its name. The socket leads to the panel.",
		"pic": [["pc", "{dev}"], ["cable", "CABLE"], ["todo", "WALL SOCKET"]],
	},
	"switch": {
		"ask": "These computers are in the same office. Which box lets them all talk to each other?",
		"right": ["A switch", "A switch has many ports and passes each message to the right one."],
		"wrong": [["A router", "A router joins different networks. These computers are all in the same one."],
			["A server", "A server answers questions. It does not pass messages between computers."]],
		"note": "A switch joins the devices of one network.",
		"pic": [["pc", "PC"], ["switch", "SWITCH"], ["pc", "PC"]],
	},
	"router": {
		"ask": "The computers are in one network, the target is in another. What carries a message across?",
		"right": ["A router", "It has one foot in each network. It is the door between them."],
		"wrong": [["A second switch", "A switch only works inside one network. It cannot cross over."],
			["A longer cable", "A cable joins the plugs, not the networks. The addresses still would not match."]],
		"note": "A router joins different networks. It is the door between them.",
		"pic": [["switch", "NETWORK 1"], ["router", "ROUTER"], ["server", "NETWORK 2"]],
	},
	"uplink": {
		"ask": "How do all these computers reach the router?",
		"right": ["One cable from the switch to the router", "The switch already has everyone. One cable is enough for all of them."],
		"wrong": [["One cable from each computer", "A router port is for a whole network, not for one computer."],
			["They do not need to, only the server does", "A door needs two sides. The computers have to reach it too."]],
		"note": "One cable from the switch to the router serves everybody on that switch.",
		"pic": [["pc", "EVERYONE"], ["switch", "SWITCH"], ["router", "ROUTER"]],
	},
	"address": {
		"ask": "{dev} needs an address. Which one fits?",
		"right": ["{value}", "The first three numbers match its neighbours, and nobody else has the last one."],
		"wrong": [["{taken}", "{owner} already has that one. Two houses with the same number, and the mail gets mixed up."],
			["{other}", "Look at the third number. That is a different network, so its neighbours could not reach it."]],
		"note": "Neighbours share the first three numbers of their address. The last number belongs to one device only.",
		"pic": [["pc", "{value}"], ["switch", "SAME NETWORK"], ["pc", "{taken}"]],
	},
	"gateway": {
		"ask": "{dev} sends a message to another network. Who does it hand the message to first?",
		"right": ["The router. That is its gateway", "The gateway is the door out. For {dev} that is {value}."],
		"wrong": [["The switch", "The switch only knows the local network. It cannot open the door to another one."],
			["The target, directly", "The target is in another network. Somebody has to open the door first."]],
		"note": "The gateway is the router's address on your own side: the door out of your network.",
		"pic": [["pc", "{dev}"], ["router", "{value}"], ["server", "OTHER NETWORK"]],
	},
	"gateway_wrong": {
		"seen": "{dev} called for its gateway, and nobody was there.",
		"ask": "{dev} is {ip}, and its gateway is set to {now}. What is wrong with that?",
		"right": ["The gateway is in another network", "The door has to be in your own street, so the first three numbers must match."],
		"wrong": [["The gateway has too many numbers", "Every address has four numbers. Compare the third one."],
			["Nothing, it only needs more time", "It would wait forever. It is knocking on a door that does not exist."]],
		"note": "A device and its gateway must share the first three numbers.",
		"pic": [["pc", "{ip}"], ["router", "{value}"], ["server", "OTHER NETWORK"]],
	},
	"router_port": {
		"ask": "{dev} needs an address on port {field}. Which one?",
		"right": ["{value}", "A router port lives in the network it is plugged into, with an address of its own."],
		"wrong": [["{taken}", "That is {owner}. Every address can be used only once."],
			["{other}", "That is a different network. The port must match the devices on its side."]],
		"note": "Every router port needs its own address, in the network it is plugged into.",
		"pic": [["switch", "ITS NETWORK"], ["router", "{field} {value}"], ["server", "OTHER NETWORK"]],
	},
	"trace": {
		"ask": "Something broke, and you do not know where. What is the fastest way to find out?",
		"right": ["Send a test and watch where it stops", "The place where the message stops is the place to look."],
		"wrong": [["Pull out all cables and start again", "That also breaks everything that still works."],
			["Buy new gear", "That gets expensive. Most of the time it is one small thing."]],
		"note": "Test first. The place where the message stops is the place to look.",
		"pic": [["pc", "START"], ["packet", "TEST"], ["cross", "STOPS HERE"]],
	},
	"loose": {
		"seen": "The message fell out at {at}. The light there blinks amber.",
		"ask": "What do you try first?",
		"right": ["Push the plug back in", "A loose plug is the most common fault there is. Always check it first."],
		"wrong": [["Change the address", "The message did not get far enough for an address to matter."],
			["Switch everything off and on", "Then nobody can work, and the plug is still loose."]],
		"note": "Blinking amber: check the plug first.",
		"pic": [["warn", "AMBER"], ["cable", "PUSH IT IN"], ["check", "GREEN"]],
	},
	"broken": {
		"seen": "The message stopped at {at}. The plug sits tight, but the light stays amber.",
		"ask": "The plug is fine. So what is wrong?",
		"right": ["The cable is broken inside", "Pull it out and run a new one. Unplugging gives you the credits back."],
		"wrong": [["The device has no power", "Its power light is on. Only this one cable is dead."],
			["The address is wrong", "Addresses never change a light. Amber means the cable carries nothing."]],
		"note": "Amber light, but the plug sits tight: the cable is broken. Replace it.",
		"pic": [["warn", "AMBER"], ["cable", "NEW CABLE"], ["check", "GREEN"]],
	},
	"off": {
		"seen": "The message stopped at {at}. All of its lights are dark.",
		"ask": "What does that tell you?",
		"right": ["{at} has no power", "One dark light is a cable. All of them dark is the power."],
		"wrong": [["One of its cables is loose", "A loose cable changes one light, not all of them."],
			["It is thinking", "A busy device blinks. This one does nothing at all."]],
		"note": "All lights dark: the device has no power.",
		"pic": [["todo", "ALL DARK"], ["power", "POWER"], ["check", "GREEN"]],
	},
	"dead": {
		"seen": "The message stopped at {at}. It is dark, and it smells burnt.",
		"ask": "The power button does nothing. What now?",
		"right": ["Replace it with a new one", "Cables out, old one out, new one in. The Shop refunds the broken one."],
		"wrong": [["Give it a new address", "It cannot even switch on. Settings do not help here."],
			["Run new cables to it", "The cables are fine. There is nobody home at the other end."]],
		"note": "A burnt out device has to be replaced. The Shop refunds it.",
		"pic": [["cross", "BURNT OUT"], ["shop", "SHOP"], ["switch", "NEW ONE"]],
	},
	"swap": {
		"seen": "The message reached the router's side, but the gateway never answered.",
		"ask": "All lights at the router are green, and its addresses are right. What else can it be?",
		"right": ["Its cables are in the wrong ports", "Each port belongs to one network. Swap two cables and nobody finds the door."],
		"wrong": [["The router is too slow", "A slow router still answers, only later. This one stays silent."],
			["The computers are too far away", "Distance is no problem here. The lights are green."]],
		"note": "Green lights only prove the cable. It also has to be in the right router port.",
		"pic": [["switch", "COMPUTERS"], ["router", "P1    P2"], ["server", "SERVER"]],
	},
	"between": {
		"ask": "Each router only knows its own side. How do they reach each other?",
		"right": ["With one cable between the two routers", "That cable is a tiny network of its own, with only the two routers in it."],
		"wrong": [["Through the air", "These routers have no Wi-Fi. No cable, no contact."],
			["Every computer gets two cables", "A computer needs one door. The routers do the rest."]],
		"note": "Two routers meet in a small network of their own.",
		"pic": [["router", "ROUTER"], ["cable", "10.0.0"], ["router", "ROUTER"]],
	},
	"route": {
		"seen": "The message reached {dev}, and there it was dropped.",
		"ask": "A message for network {net} arrives at {dev}, which has no cable to that network. What does {dev} need?",
		"right": ["A route: who to hand it to next", "Like asking for directions. For {net}, give it to {value}. That router knows the way."],
		"wrong": [["A new gateway on every computer", "The computers did their part. The message is already at the router."],
			["The address of the target computer", "{dev} cannot reach it directly. It needs a neighbour who can."]],
		"note": "A route tells a router who to hand a message to when it does not know the network itself.",
		"pic": [["router", "{dev}"], ["map", "FOR {net}"], ["router", "{value}"]],
	},
	"route_back": {
		"seen": "The message arrived, but the answer never came home.",
		"ask": "The answer has to travel back to {net}. What does {dev} need for that?",
		"right": ["A route back to that network", "Every trip needs a way there and a way back."],
		"wrong": [["Nothing, answers find their own way", "An answer is a message like any other. Without a route it gets lost."],
			["A second cable for the way back", "One cable carries both directions."]],
		"note": "Answers need a route too: a way there and a way back.",
		"pic": [["server", "ANSWER"], ["router", "{dev}"], ["pc", "HOME"]],
	},
	"ap": {
		"ask": "Laptops have no cables. What brings them into the network?",
		"right": ["An access point", "It turns a cable into Wi-Fi, so laptops can join through the air."],
		"wrong": [["A switch", "A switch only has ports for cables."],
			["A server", "A server has the answers, but laptops need a way to reach it first."]],
		"note": "An access point turns a cable into Wi-Fi.",
		"pic": [["switch", "CABLE"], ["ap", "ACCESS POINT"], ["laptop", "WI-FI"]],
	},
	"ap_cable": {
		"ask": "The access point hangs on the wall and glows. Does it need a cable?",
		"right": ["Yes, one that leads to the switch", "Only the last bit goes through the air. Behind the access point it is all cable."],
		"wrong": [["No, it is wireless", "The laptops are wireless. The access point still has to reach the server."],
			["Yes, one to each laptop", "Then nobody would need Wi-Fi."]],
		"note": "The access point itself needs a cable to the switch.",
		"pic": [["switch", "SWITCH"], ["cable", "CABLE"], ["ap", "ACCESS POINT"]],
	},
	"ssid": {
		"seen": "{who} looked for its Wi-Fi and did not get in.",
		"ask": "The access point is on. What has to match before a laptop can join?",
		"right": ["The Wi-Fi name and the password, exactly", "Every letter counts, big or small. The address plan has both."],
		"wrong": [["The address of the laptop", "It gets an address after it joins, not before."],
			["The length of the cable", "The laptop has no cable, and the cable to the access point is fine."]],
		"note": "Wi-Fi name and password must match exactly.",
		"pic": [["laptop", "LOOKS FOR A NAME"], ["ap", "SAME NAME"], ["check", "JOINED"]],
	},
	"dhcp": {
		"seen": "{who} joined the Wi-Fi, asked for an address, and nobody replied.",
		"ask": "New guests come in all day. How should every laptop get its address?",
		"right": ["The server hands them out. That is DHCP", "It lends every new device a free address. Nobody has to type."],
		"wrong": [["You type one into every laptop", "That works for three. By lunchtime you would be sorry."],
			["They all use the same one", "The same number twice, and answers go to the wrong laptop."]],
		"note": "DHCP hands out addresses, so nobody has to type them.",
		"pic": [["laptop", "ADDRESS PLEASE"], ["server", "DHCP"], ["check", "HERE YOU GO"]],
	},
	"rogue": {
		"seen": "{who} got the address {ip}. The server is {home}.",
		"ask": "Those numbers do not belong together. Where did the laptop get its address?",
		"right": ["Another device answered first", "Whoever answers first wins. Find the box that nobody ordered and pull its cable."],
		"wrong": [["The laptop made it up", "A laptop asks and takes the first offer. It does not invent one."],
			["The server changed its mind", "The server only gives out addresses like its own. Compare the numbers."]],
		"note": "If an address looks foreign, some other device handed it out.",
		"pic": [["laptop", "ADDRESS PLEASE"], ["box", "UNKNOWN BOX"], ["cross", "WRONG ONE"]],
	},
	"dns": {
		"seen": "{who} has an address and a gateway. Only the name of the website leads nowhere.",
		"ask": "Messages need an address, but people type names. Who turns one into the other?",
		"right": ["A DNS server", "It is the phone book of the network. {dev} only has to know where it is."],
		"wrong": [["The router", "The router reads addresses. It cannot read names."],
			["The web server", "It has the page. But first you need its address."]],
		"note": "DNS is the phone book: it turns a name into an address.",
		"pic": [["laptop", "NAME"], ["notes", "DNS"], ["map", "ADDRESS"]],
	},
	"record": {
		"seen": "{dev} looked in its phone book and did not find the way.",
		"ask": "What has to be written next to {name}?",
		"right": ["The address of the web server", "That is where the page lives, so that is where the name has to point."],
		"wrong": [["The address of the DNS server", "That is the phone book itself. Visitors would end up in the wrong place."],
			["The address of the router", "The router is only the door. The page is not there."]],
		"note": "A DNS record says which address belongs to a name.",
		"pic": [["notes", "{name}"], ["map", "{value}"], ["server", "WEB SERVER"]],
	},
	"service": {
		"seen": "The message arrived at {dev}, but nobody answered.",
		"ask": "The way is fine and {dev} is on. Why is there no answer?",
		"right": ["The program that answers is not running", "The machine is on, but its service is off. Like a shop with nobody at the counter."],
		"wrong": [["The cable is broken", "Then the message would not have arrived at all."],
			["The address is wrong", "The message arrived at the right place, so the address is good."]],
		"note": "A server only answers when the right service is running.",
		"pic": [["packet", "MESSAGE"], ["server", "MACHINE IS ON"], ["cross", "SERVICE IS OFF"]],
	},
}

## Asked after something works: why does it work now? For ideas the player already met.
## idea: [question, [right, why], [wrong, why not], [wrong, why not]]
const AFTER := {
	"switch": ["The computers can talk to each other now. What did the switch do?", ["It passes each message to the right port", "One box in the middle, and everybody can reach everybody in the same network."],
		["It gave them their addresses", "Those came from you. A switch only passes messages on."], ["It made the cables faster", "Speed was never the problem. The cables had nowhere to meet."]],
	"router": ["The message crossed into another network. Who carried it over?", ["The router", "It has one port in each network, so it can hand messages from one to the other."],
		["The switch", "A switch stays inside its own network."], ["The server came to get it", "A server only waits and answers."]],
	"gateway": ["The server is in another network. How did the message know where to go first?", ["It went to its gateway", "The gateway is the router's address on this side. Everything for outside goes there."],
		["It asked every computer", "That would be very noisy. It has one fixed address for the way out."], ["The cable leads straight to the server", "The cable leads to the switch. From there the address decides."]],
	"address": ["Why must no two devices have the same address?", ["Answers would go to the wrong one", "Like two houses with the same number in one street."],
		["The cable would break", "A cable does not care about addresses."], ["It would cost more", "Addresses are free. But each one has to be the only one."]],
	"router_port": ["Why does every port of the router have its own address?", ["Each port is in a different network", "The devices on each side call the port that lives in their own network."],
		["So it looks tidy", "It would not work without. A device can only call an address in its own network."], ["In case one port fails", "It is not a spare. Each port serves its own side."]],
	"trace": ["You found it without guessing. What showed you the place?", ["The spot where the test message stopped", "Everything before that spot works. So the fault is right there."],
		["The age of the computers", "Old or new, a fault can be anywhere. The message shows where."], ["Pure luck", "Not at all. You sent a test and looked where it stopped."]],
	"loose": ["A light blinks amber. What do you check first?", ["The plug", "It is the most common fault, and the quickest one to fix."],
		["The address", "Addresses never change a light."], ["The server", "It could be fine. The light belongs to this one cable."]],
	"ap": ["The laptops are online without a cable. What makes that possible?", ["The access point turns the cable into Wi-Fi", "Up to the access point it is a cable. Only the last bit goes through the air."],
		["Laptops do not need a network", "They do. They only join it in another way."], ["The switch sends through the air", "This switch only has ports for cables."]],
	"ap_cable": ["What would happen if somebody pulled the cable of the access point?", ["The Wi-Fi stays, but it leads nowhere", "The laptops would still see it, and reach nothing."],
		["Nothing, it is wireless", "Only the laptops are wireless. Behind the access point it is all cable."], ["Only one laptop goes offline", "They all share that one cable."]],
	"dhcp": ["Nobody typed an address into the laptops. Where did they get one?", ["The server handed them out", "That is DHCP. A device asks, and the server lends it a free address."],
		["They were born with one", "An address belongs to a network, not to a device. They get one when they join."], ["The switch wrote them", "A switch only passes messages on."]],
	"route": ["What does a route tell a router?", ["Which neighbour to hand a message to", "It does not need to know the whole way. The next step is enough."],
		["How fast to send it", "It is about the direction, not the speed."], ["Who wrote the message", "That is in the message already."]],
	"route_back": ["The message arrived. Why did the second router need a route too?", ["The answer has to find its way back", "Every trip has two directions, and each router has to know its part."],
		["As a spare, if the first one fails", "It is not a spare. Without it, no answer comes home."], ["To make it faster", "Without it there would be no answer at all."]],
	"dns": ["You typed a name, and the page came up. What happened first?", ["The DNS server turned the name into an address", "Messages only travel to addresses. The name is there for people."],
		["The router guessed the address", "A router never guesses. Somebody has to look the name up."], ["The page was already on the computer", "It came from the web server, as soon as its address was known."]],
	"service": ["The machine was on, and still nobody answered. What was missing?", ["The program that answers", "A server is a computer with a program that waits for questions."],
		["A second cable", "One cable was enough. The message did arrive."], ["A bigger screen", "Servers often have none at all."]],
	"record": ["What is one line in the DNS list?", ["A name and the address it leads to", "Like one line in a phone book."],
		["A user and a password", "DNS does not check who you are."], ["A cable and its port", "That is the panel. DNS only knows names."]],
}

const KIND := {"switch": "switch", "router": "router", "ap": "access point"}


## Which idea stands behind a step. "" when there is nothing new to ask.
static func idea(sim: NetSim, s: Dictionary) -> String:
	if s.has("idea"):
		return s.idea
	match s.do:
		"buy":
			return {"switch": "switch", "router": "router", "ap": "ap"}[s.type] if not s.have else ""
		"cable":
			var a: String = sim.devices[s.a].type
			var b: String = sim.devices[s.b].type
			if a == "router" and b == "router":
				return "between"
			if "router" in [a, b] and "switch" in [a, b]:
				return "uplink"
			if s.a == "ap1" or s.b == "ap1" or "j_ap1" in [s.a, s.b]:
				return "ap_cable"
			return "wall" if s.ap == 0 and s.bp == 0 and "jack" in [a, b] else ""
		"set":
			match s.field:
				"IP": return "address"
				"GATEWAY": return "gateway" if s.now == "" else ("gateway_wrong" if NetSim.is_ip(s.now) and s.now.get_slice(".", 2) != s.value.get_slice(".", 2) else "")
				"DNS": return "dns"
				"ROUTE": return "route" if s.dev == "router1" else "route_back"
				"RECORD": return "record"
				"WI-FI NAME", "PASSWORD": return "ssid"
				"SERVICE": return "dhcp" if s.service == "dhcp" else "service"
				_: return "router_port" if s.field.begins_with("P") and s.field.length() == 2 else ""
		"push": return "loose"
		"power": return "off"
		"replace": return "dead"
	return ""


## The question with every {name} filled in: {seen, ask, options: [[text, why, right]], note}.
## Returns {} when it cannot be asked here, for example when no neighbour has an address yet.
static func question(sim: NetSim, f: Dictionary, s: Dictionary, key: String, res := {}) -> Dictionary:
	if not IDEAS.has(key):
		return {}
	var q: Dictionary = IDEAS[key]
	var d: Dictionary = sim.devices.get(s.get("dev", s.get("a", "")), {})
	var fill := {
		"dev": d.get("name", ""), "field": s.get("field", ""), "value": s.get("value", ""), "now": s.get("now", ""),
		"net": s.get("net", ""), "name": s.get("name", ""), "ip": "", "home": "",
		"at": sim.devices[res.at].name if res.has("at") and sim.devices.has(res.at) else d.get("name", ""),
		"who": sim.devices[res.src].name if res.has("src") else "The laptop",
	}
	if fill.at.ends_with("socket"):
		fill.at = "the " + fill.at
	if d.has("ifaces") and not d.ifaces.is_empty():
		fill.ip = d.ifaces[0].ip
	if key == "rogue" and res.has("src"):
		fill.ip = sim.host_config(res.src).get("ip", "?")
		for x in sim.devices.values():
			if x.type == "server":
				fill.home = x.ifaces[0].ip
	if key in ["address", "router_port"]:
		var part: PackedStringArray = String(s.value).split(".")
		var near := "%s.%s.%s." % [part[0], part[1], part[2]]
		for id in f.plan:                 # somebody who already owns an address in the same network
			if not sim.devices.has(id) or id == s.dev:
				continue
			for i in sim.devices[id].get("ifaces", []):
				if i.ip.begins_with(near) and i.ip != s.value and not fill.has("taken"):
					fill.taken = i.ip
					fill.owner = sim.devices[id].name
		if not fill.has("taken"):
			return {}
		fill.other = "%s.%s.%d.%s" % [part[0], part[1], (part[2].to_int() + 5) % 250, part[3]]
	var options := [[q.right[0], q.right[1], true]]
	for w in q.wrong:
		options.append([w[0], w[1], false])
	return {
		"key": key, "again": false, "because": String(q.right[1]).format(fill),
		"pic": q.pic.map(func(p: Array) -> Array: return [p[0], String(p[1]).format(fill)]),
		"ask": q.ask.format(fill), "seen": String(q.get("seen", "The message stopped at {at}.")).format(fill) if not res.is_empty() else "",
		"options": options.map(func(o: Array) -> Array: return [String(o[0]).format(fill), String(o[1]).format(fill), o[2]]),
	}


## The question for after a success, in the same shape as question().
static func after(key: String) -> Dictionary:
	if not AFTER.has(key):
		return {}
	var a: Array = AFTER[key]
	return {"key": key, "again": true, "seen": "", "ask": a[0], "because": a[1][1], "pic": IDEAS[key].pic.map(func(p: Array) -> Array:
			return [p[0], p[1].format({"dev": "THIS ONE", "value": "ADDRESS", "taken": "NEIGHBOUR", "field": "PORT", "net": "THE REST", "name": "NAME"})]),
		"options": [[a[1][0], a[1][1], true], [a[2][0], a[2][1], false], [a[3][0], a[3][1], false]]}


## {soft, clue, answer} for a step. soft says what is missing, clue says where to look, answer says what to do.
static func words(sim: NetSim, s: Dictionary) -> Dictionary:
	if s.is_empty():
		return {"soft": "Everything works.", "clue": "", "answer": "Everything works."}
	var name := func(id: String) -> String: return String(sim.devices[id].name).trim_suffix(" socket") if sim.devices.has(id) else id
	var port := func(id: String, i: int) -> String:
		var d: Dictionary = sim.devices[id]
		if d.type == "jack":
			return "the %s" % d.name
		return "%s port %s%d" % [d.name, "P" if d.type == "router" else "", i + 1] if d.type in ["router", "switch"] else d.name
	var out := func(soft: String, clue: String, answer: String) -> Dictionary: return {"soft": soft, "clue": clue, "answer": Explain.t(answer)}
	match s.do:
		"buy":
			if s.have:
				if s.type == "ap":
					return out.call("You are carrying an access point.", "It hangs high up. Look for the empty bracket on the wall.", "Go to the Wi-Fi bracket on the wall and press {use}.")
				return out.call("You are carrying a %s. It needs a place." % KIND[s.type], "Switches and routers live in the bays of the wall panel.", "Open the wall panel and click an empty bay.")
			match s.type:
				"switch": return out.call("Nothing joins the devices in here yet.", "The box you need has many ports. The Shop on your computer has it.", "Buy a switch in the Shop.")
				"router": return out.call("There is no door to the other network.", "The Shop has the box that joins two networks.", "Buy a router in the Shop.")
			return out.call("The laptops find no Wi-Fi at all.", "Something is missing on that empty wall bracket. Try the Shop.", "Buy an access point in the Shop.")
		"cable":
			var a: String = sim.devices[s.a].type
			var b: String = sim.devices[s.b].type
			if s.ap == 0 and s.bp == 0 and "jack" in [a, b]:
				return out.call("%s has no cable." % name.call(s.a), "It has a port, and the wall next to it has a socket with the same name.", "Run a cable from %s to the wall socket named %s." % [name.call(s.a), name.call(s.b)])
			var full := "On the wall panel, drag a cable from %s to %s." % [port.call(s.a, s.ap) if a in ["router", "jack"] else name.call(s.a), port.call(s.b, s.bp) if b in ["router", "jack"] else name.call(s.b)]
			if a == "router" and b == "router":
				return out.call("The two routers cannot hear each other.", "They meet in the small network that starts with 10. The address plan shows which port has it.", full)
			if "router" in [a, b]:
				var r: String = s.a if a == "router" else s.b
				var x: String = s.b if a == "router" else s.a
				return out.call("%s is not connected to %s." % [name.call(x), name.call(r)], "Each network has its own router port. The address plan says which port is for whom.", full)
			var sock: String = s.a if a == "jack" else s.b
			return out.call("%s is not on the switch yet." % name.call(sock), "On the wall panel, its socket and the switch both have a free port.", full)
		"set":
			var d: String = name.call(s.dev)
			var full := "Open Config, pick %s, and set %s to %s." % [d, s.field, s.value]
			match s.field:
				"IP", "MASK":
					return out.call("%s %s." % [d, "has no address" if s.now == "" else "has the wrong " + ("address" if s.field == "IP" else "mask")], "The address plan in Tickets lists the right one. You type it in Config.", full)
				"GATEWAY":
					return out.call("%s does not know the way out of its network." % d, "Its gateway is the router's address on its own side.", full)
				"DNS":
					return out.call("%s cannot look up names." % d, "It has to know the address of the server that has the phone book.", full)
				"WI-FI NAME":
					return out.call("The laptops look for one Wi-Fi name, and nobody has it.", "The access point can have any name. Which one do the laptops expect?", full)
				"PASSWORD":
					return out.call("The laptops find the Wi-Fi, but do not get in.", "The name matches. Something else has to match too.", full)
				"DHCP":
					return out.call("%s gets its address the wrong way." % d, "One switch at the top of its Config page decides that.", "Open Config, pick %s, and turn DHCP %s." % [d, s.value])
				"ROUTE":
					return out.call("%s does not know where network %s is." % [d, s.net], "It can only hand messages to a neighbour. What is the other router's address on the shared cable?", "Open Config, pick %s, and add a route: network %s, hand to %s." % [d, s.net, s.value])
				"SERVICE":
					if s.service == "dhcp":
						return out.call("Nobody in here hands out addresses.", "The server can do that, but it has to be told to.", "Open Config, pick %s, and turn on DHCP." % d)
					return out.call("%s does not answer." % d, "The machine is on. Is the program that answers running too?", "Open Config, pick %s, and turn on its %s service." % [d, String(s.service).to_upper()])
				"RECORD":
					return out.call("%s does not know %s." % [d, s.name], "Its list needs two things: the name, and the address of the server with the page.", "Open Config, pick %s, and point %s to %s." % [d, s.name, s.value])
			return out.call("%s has no address on port %s." % [d, s.field] if s.now == "" else "%s has the wrong address on port %s." % [d, s.field], "The devices on that side call it their gateway. Compare the address plan.", full)
		"unplug":
			match s.get("why", ""):
				"rogue": return out.call("Somebody else is handing out addresses.", "Look for a box on the panel that nobody can explain.", "Pull the cable of %s with {unplug}." % name.call(s.dev))
				"broken": return out.call("One cable carries nothing.", "Its lights blink amber on both ends, even though the plugs sit tight.", "Pull out the cable at %s with {unplug} and run a new one." % port.call(s.dev, s.port))
				"listener": return out.call("Something is still listening.", "It hums, and it is in the last bay.", "Go to the wall panel, point at the cable in UNIT 5 and press {unplug}.")
			return out.call("A cable is in the wrong port.", "Compare the ports with the address plan. Which network belongs where?", "Pull the cable out of %s with {unplug}." % port.call(s.dev, s.port))
		"push":
			return out.call("A plug is not all the way in.", "Look for a blinking amber light.", "Press {use} on the plug at %s." % port.call(s.dev, s.port))
		"power":
			return out.call("One device is completely dark.", "On the wall panel, look for the one without a power light.", "Press the power button of %s." % name.call(s.dev))
		"replace":
			return out.call("%s is burnt out." % name.call(s.dev), "It has to go. Its cables come out first.", "Unplug everything from %s, take it out with {unplug}, and mount a new one." % name.call(s.dev))
		"test":
			if s.ok:
				return out.call("This part should work now. Prove it.", "Tickets has a TEST button for every request.", "Open Tickets and press TEST at: %s." % s.text)
			return out.call("Something is wrong. Find out where.", "Send a message and follow it. The place where it stops is the place to look.", "Open Tickets and press TEST at: %s." % s.text)
	return out.call(s.get("text", ""), s.get("tip", ""), s.get("tip", ""))
