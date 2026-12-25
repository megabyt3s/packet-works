class_name Says
extends RefCounted
## What Dot says at the bottom of the screen while the player works. No graphics code.
##
## She says what is missing and where to look, never the exact answer. For that there is the light bulb.
## Everything follows the same four checks, on every floor, until they are a habit.

const CHECKS := ["is it connected?", "right address?", "knows the way?", "does it answer?"]
const PASSED := ["That part is connected.", "The addresses fit.", "The way is open.", ""]

## kind: [check, what is missing, said when it is done, where to look]
const LINES := {
	"wall": [0, "{dev} has no cable yet. Without one it cannot talk to anybody.", "{dev} has its cable.", "Look at the side of {dev}, and at the wall next to it."],
	"buy_switch": [0, "Every cable ends alone at the wall panel. Something has to join them.", "", "The Shop is on your computer."],
	"buy_ap": [0, "Laptops have no cable. The network has to come to them through the air.", "", "The Shop is on your computer."],
	"buy_router": [2, "The other side is a different network, and there is no door between the two.", "", "The Shop is on your computer."],
	"mount": [0, "That box needs a place, close to all the sockets.", "Good, it has power.", "The wall panel has room for it."],
	"mount_ap": [0, "It should hang high up, where the whole room can hear it.", "Good, up there everybody can hear it.", "Look for the empty bracket on the wall."],
	"to_switch": [0, "{dev} still hangs alone at the panel. The others are waiting for it.", "{dev} is in.", "The wall panel is where everything meets."],
	"ap_wall": [0, "The access point glows, but it is not connected to anything.", "It has its cable.", "There is a socket right beside it."],
	"ap_switch": [0, "Its cable ends at the panel. It still has to meet the others there.", "The Wi-Fi hangs on the network now.", "The wall panel is where everything meets."],
	"ssid": [0, "The laptops look for one certain Wi-Fi name. Ours has to be the same.", "They can see it now.", "The address plan in Tickets has the name."],
	"password": [0, "They see the Wi-Fi, but it does not let them in. One thing still has to match.", "They are in.", "The address plan in Tickets has it."],
	"address": [1, "{dev} is plugged in, but it has no address. Nobody can send it anything.", "Now messages can find {dev}.", "The address plan is in Tickets, the settings are in Config."],
	"address_wrong": [1, "{dev} has an address that does not belong here.", "Now messages can find {dev}.", "Compare {dev} with the address plan in Tickets."],
	"dhcp_off": [1, "{dev} waits for somebody to give it an address. In here it needs a fixed one.", "", "The settings of {dev} are in Config."],
	"dhcp_on": [1, "{dev} should not need a typed address in here.", "Now it asks for its own address.", "The settings of {dev} are in Config."],
	"hand_out": [1, "The laptops are on the Wi-Fi, and nobody gives them an address.", "Now everybody gets an address by asking.", "One of the machines in here can do that. Look through Config."],
	"uplink": [2, "{dev} and the router do not know each other yet.", "One side of the door is open.", "Look at the ports of the router on the wall panel."],
	"to_router": [2, "{dev} is on the other side of the door. The router has to reach it too.", "Both sides are plugged in.", "Look at the ports of the router on the wall panel."],
	"between": [2, "Each router only knows its own side. They have to meet somewhere.", "The routers can hear each other.", "Look at the wall panel. The address plan says which ports they use."],
	"port": [2, "The router has no address on one of its sides. Nobody there can call it.", "That side can call the router now.", "The address plan lists every port of the router."],
	"port_wrong": [2, "The router has the wrong address on one of its sides.", "That side can call the router now.", "The address plan lists every port of the router."],
	"gateway": [2, "{dev} can talk to its neighbours, but it does not know the way out.", "{dev} knows the way out.", "The settings of {dev} are in Config."],
	"route": [2, "{dev} gets messages for the network {net}, and does not know where that is.", "{dev} knows the way now.", "Which neighbour could help? The address plan knows."],
	"route_back": [2, "A message can go there now. But the answer has to come home too.", "There and back. Both ways are known.", "It is the same idea as on the other router."],
	"dns": [2, "{dev} has a name to look for, and nobody to ask.", "{dev} knows who to ask.", "The settings of {dev} are in Config."],
	"record": [2, "People ask for the website by its name, and the name leads nowhere.", "The name leads somewhere now.", "One server in here keeps the list of names."],
	"service": [3, "The way is fine now. But is anybody working at the other end?", "Somebody answers now.", "Look at the settings of {dev}."],
	"swap": [2, "One cable sits in the wrong place.", "It is out. Now, where does it belong?", "Compare the ports on the panel with the address plan."],
	"broken": [0, "The plug sits tight, and still nothing gets through.", "The bad cable is out. That spot needs a new one.", "Follow the amber light."],
	"rogue": [1, "They have addresses, but strange ones. Somebody else is handing them out.", "It is quiet now. Let them ask again.", "Is there a box on the panel that nobody ordered?"],
	"listener": [3, "The website is up. But something in the last bay still hums.", "", "The last bay on the wall panel."],
	"loose": [0, "Something came loose in there.", "It was only a plug. It often is.", "Follow the amber light."],
	"off": [0, "One of the boxes is completely dark.", "It is awake again.", "Look at the lights on the wall panel."],
	"dead": [0, "That box will not wake up again.", "The burnt one is out. Now its place is free.", "Look at the wall panel."],
	"prove": [3, "That should do it. But we do not guess, we test.", "", "Every request in Tickets has a TEST button."],
	"trace": [3, "Something is in the way, and we do not know where yet. Send a message and watch it.", "Now we know where it stops. Look right there.", "Every request in Tickets has a TEST button."],
	"read": [2, "Something still does not match the client's plan.", "", "Compare the panel and the settings with the address plan."],
}

const AGAIN := "The next one works the same way. That one is yours."
const BROKE := "It worked a minute ago, so somebody or something changed it. Send a test and see where it stops."
const STUCK := "No idea? The light bulb has a clue, and the flag lets me show you."


static func kind(sim: NetSim, s: Dictionary) -> String:
	match s.get("do", ""):
		"buy":
			return ("mount_ap" if s.type == "ap" else "mount") if s.have else "buy_" + s.type
		"cable":
			var a: String = sim.devices[s.a].type if sim.devices.has(s.a) else ""
			var b: String = sim.devices[s.b].type if sim.devices.has(s.b) else ""
			if a == "router" and b == "router":
				return "between"
			if "router" in [a, b]:
				return "to_router" if "jack" in [a, b] else "uplink"
			if s.ap == 0 and s.bp == 0 and "jack" in [a, b]:
				return "ap_wall" if "ap" in [a, b] else "wall"
			return "ap_switch" if "j_ap1" in [s.a, s.b] else "to_switch"
		"set":
			match s.field:
				"IP", "MASK": return "address" if s.now == "" else "address_wrong"
				"GATEWAY": return "gateway"
				"DNS": return "dns"
				"DHCP": return "dhcp_" + s.value
				"WI-FI NAME": return "ssid"
				"PASSWORD": return "password"
				"ROUTE": return "route" if s.dev == "router1" else "route_back"
				"RECORD": return "record"
				"SERVICE": return "hand_out" if s.service == "dhcp" else "service"
			return "port" if s.now == "" else "port_wrong"
		"unplug": return s.why
		"push": return "loose"
		"power": return "off"
		"replace": return "dead"
		"test": return "prove" if s.ok else "trace"
		"read": return "read"
	return ""


static func check(sim: NetSim, s: Dictionary) -> int:
	return LINES[kind(sim, s)][0] if LINES.has(kind(sim, s)) else 3


static func _fill(sim: NetSim, s: Dictionary, text: String) -> String:
	var id: String = s.get("dev", s.get("a", ""))
	# For a cable, name the device it is about and not the box it goes to.
	if s.get("do", "") == "cable" and sim.devices.has(s.a) and sim.devices.has(s.b):
		for x in [s.a, s.b]:
			if sim.devices[x].type in ["jack", "pc", "server"]:
				id = x
		if sim.devices[id].type == "router":
			id = s.b if id == s.a else s.a
	var name: String = String(sim.devices[id].name).trim_suffix(" socket") if sim.devices.has(id) else "It"
	return text.format({"dev": name, "net": s.get("net", "")})


static func missing(sim: NetSim, s: Dictionary) -> String:
	return _fill(sim, s, LINES[kind(sim, s)][1]) if LINES.has(kind(sim, s)) else ""


static func done(sim: NetSim, s: Dictionary) -> String:
	return _fill(sim, s, LINES[kind(sim, s)][2]) if LINES.has(kind(sim, s)) else ""


static func where(sim: NetSim, s: Dictionary) -> String:
	return _fill(sim, s, LINES[kind(sim, s)][3]) if LINES.has(kind(sim, s)) else ""


## The title of the task list: which of the four checks the player is at. A fault that has not been
## found yet stays a secret.
static func title(sim: NetSim, s: Dictionary) -> String:
	if s.is_empty():
		return ""
	if s.do == "test":
		return "Now test it" if s.ok else "Find where it stops"
	return "Check %d of 4: %s" % [check(sim, s) + 1, CHECKS[check(sim, s)]]
