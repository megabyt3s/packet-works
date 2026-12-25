class_name Explain
extends RefCounted
## Plain-language text for everything the network rules can report.
## Every failure says what happened and what to try next.

const WRONG := {
	"same_device": ["Both ends are on the same device.", "Take the other end to a different device."],
	"port_taken": ["Something is already plugged in there.", "Use a free port, or pull that cable first with {unplug}."],
	"jack_to_jack": ["Two wall sockets joined together have nothing to pass messages on.", "Run each socket to the switch instead."],
	"host_to_host": ["Two computers on one cable leave everyone else out.", "Plug each computer into its wall socket."],
	"pc_to_router": ["A router port is for a whole network, not one computer.", "Put the computers on a switch, then one cable from switch to router."],
	"loop": ["These two are already connected. A second cable makes a loop and messages circle forever.", "One path between them is enough."],
}

const FAIL := {
	"no_cable": ["%s has no cable, so the message never left.", "Plug a cable into its port and into the wall socket."],
	"socket_empty": ["The message reached the wall socket, but nothing is plugged in behind it.", "Go to the wall panel and run that socket to the switch."],
	"cable_loose": ["The cable at %s is loose. The message fell out.", "Look for a blinking amber light and press {use} on that port to push the plug back in."],
	"cable_broken": ["The cable at %s is broken inside.", "Pull it out with {unplug} and run a new cable."],
	"device_off": ["%s is switched off.", "Press its power button on the wall panel."],
	"device_dead": ["%s is burnt out. The power button does nothing.", "Take its cables out, remove it and mount a new one. The shop refunds the old one."],
	"no_answer": ["The message got as far as %s, but nobody here has that address.", "Check the address you are looking for, and that its device is plugged in."],
	"gateway_silent": ["The message got as far as %s, but the gateway never answered.", "Check the router's address, and which router port the cable is in."],
	"router_port_empty": ["%s knows which port to use, but nothing is plugged in there.", "Plug a cable into the router port for that network."],
	"not_a_router": ["The message was handed to %s, which is not a router, so it stopped.", "The gateway must be the router's address."],
	"no_ip": ["%s has no IP address, so nobody could answer it.", "Open Config on your computer and type its IP address."],
	"bad_ip": ["The IP address on %s is not valid.", "An address is four numbers from 0 to 255 with dots, like 192.168.1.10."],
	"bad_mask": ["The subnet mask on %s is not valid.", "In this tower the mask is 255.255.255.0."],
	"same_ip": ["%s has the same IP address as another device, so answers get mixed up.", "Give every device its own address."],
	"no_gateway": ["The target is on another network and %s has no gateway to leave by.", "Set the gateway to the router's address on this network."],
	"gateway_outside": ["The gateway on %s belongs to a different network, so it cannot be reached.", "The gateway must start with the same three numbers as the computer's address."],
	"no_route": ["%s does not know the way to that network.", "Add a route on that router: which network, and which router to hand it to."],
	"bad_route": ["%s has a route, but the next router in it is not on any connected network.", "The next hop must be the address of the neighbouring router."],
	"going_in_circles": ["The routers keep passing the message back and forth.", "Check the routes. Each one must point closer to the target."],
	"wifi_none": ["%s is looking for Wi-Fi, but there is no access point.", "Buy an access point and mount it on the bracket."],
	"wifi_name": ["%s cannot find its Wi-Fi network name.", "The network name on the access point must match exactly."],
	"wifi_key": ["%s found the Wi-Fi but the password is wrong.", "The password on the access point must match exactly."],
	"dhcp_silent": ["%s asked for an address and nobody replied.", "Turn on DHCP on the server, and check that the access point is cabled to the switch."],
	"rogue_address": ["%s got its address from a device nobody owns. It leads nowhere.", "Find the unknown device on the panel and pull its cable."],
	"no_dns": ["%s does not know who to ask for website names.", "Set its DNS server address in Config."],
	"dns_unreachable": ["The DNS server on %s cannot be reached at that address.", "Check the DNS address in Config."],
	"dns_off": ["%s was asked for the name, but its DNS service is off.", "Turn on the DNS service in Config."],
	"dns_no_record": ["%s has never heard of that name.", "Add the website's name and address to its DNS list."],
	"service_off": ["The message arrived at %s, but that service is not running there.", "Turn the service on in Config, or check that the name points to the right server."],
}

const TITLES := {
	"no_cable": "NO CABLE", "socket_empty": "EMPTY SOCKET", "cable_loose": "LOOSE CABLE", "cable_broken": "BROKEN CABLE",
	"device_off": "POWER OFF", "device_dead": "BURNT OUT", "no_answer": "NO ANSWER", "gateway_silent": "GATEWAY SILENT",
	"router_port_empty": "EMPTY ROUTER PORT", "not_a_router": "NOT A ROUTER", "no_ip": "NO ADDRESS", "bad_ip": "BAD ADDRESS",
	"bad_mask": "BAD MASK", "same_ip": "SAME ADDRESS TWICE", "no_gateway": "NO GATEWAY", "gateway_outside": "GATEWAY OUT OF REACH",
	"no_route": "NO ROUTE", "bad_route": "BAD ROUTE", "going_in_circles": "GOING IN CIRCLES", "wifi_none": "NO WI-FI",
	"wifi_name": "WI-FI NAME", "wifi_key": "WI-FI PASSWORD", "dhcp_silent": "NO ADDRESS GIVEN", "rogue_address": "UNKNOWN DEVICE",
	"no_dns": "NO DNS SET", "dns_unreachable": "DNS OUT OF REACH", "dns_off": "DNS IS OFF", "dns_no_record": "UNKNOWN NAME",
	"service_off": "SERVICE IS OFF",
}


## The keys named in the texts. The game updates them when the player changes a key.
static var keys := {"use": "E", "unplug": "Q"}


static func t(s: String) -> String:
	return String(TranslationServer.translate(s)).format(keys)


static func wrong(reason: String) -> Array:
	return [t(WRONG[reason][0]), t(WRONG[reason][1])]


## {title, what, tip} for a failed ping.
static func fail(sim: NetSim, res: Dictionary) -> Dictionary:
	var code: String = res.code
	if not FAIL.has(code):
		return {"title": code, "what": code, "tip": ""}
	var who: String = sim.devices[res.at].name if sim.devices.has(res.at) else "?"
	# Address problems belong to the computer that asked.
	if code in ["dhcp_silent", "rogue_address", "dns_unreachable"]:
		who = sim.devices[res.src].name
	var what := t(FAIL[code][0])
	if what.contains("%s"):
		what = what % who
	if res.leg == "reply":
		what = t("The request arrived, but the answer got lost on the way back.") + " " + what
	return {"title": t(TITLES[code]), "what": what, "tip": t(FAIL[code][1])}


## One short line for each hop, shown during the packet ride and in Packet View.
static func hop(sim: NetSim, step: Dictionary) -> String:
	var d: Dictionary = sim.devices[step.to]
	match d.type:
		"jack": return t("Through the wall socket.")
		"switch": return t("%s looks up who is on which port and passes it on.") % d.name
		"router": return t("%s moves it from one network to another.") % d.name
		"ap": return t("%s joins the Wi-Fi to the cables.") % d.name
		"box": return t("Something took a copy of this message.")
		"server":
			return t("%s looks up the name.") % d.name if step.leg == "dns" else t("%s received it.") % d.name
	return t("%s received it.") % d.name
