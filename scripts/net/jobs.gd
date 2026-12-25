class_name Jobs
extends RefCounted
## The plan for every floor, in plain words. Shown on the work order and in Tickets.
##   why    what is really wrong
##   plan   how it gets fixed, in big steps. Shorter on the higher floors, where the player knows more
##   open   the first thing Dot says after the work order
##   ask    new ideas she asks about here. Everything else is only asked again when it was shaky
##   after  what she asks about after the first success, the best one first

const JOBS := {
	1: {
		"why": "The three computers and the server have no connection to each other yet.",
		"plan": ["Connect the computers with each other.", "Give everybody an address.", "Open the way to the server's network.", "Test it. If something breaks, find out where."],
		"open": "Three computers cannot reach the server. Let us see first if they are even connected.",
		"ask": ["switch", "address", "router"], "after": ["gateway", "switch", "router"],
	},
	2: {
		"why": "Everything is built already, but somebody changed things. There is more than one fault.",
		"plan": ["Send a test from one computer.", "Watch where the message stops.", "Fix that one thing, then test again.", "Go on until all six work."],
		"open": "Nothing is missing in here, so do not build. Find out where the messages get stuck.",
		"ask": ["trace", "gateway_wrong", "swap"], "after": ["trace", "loose", "gateway"],
	},
	3: {
		"why": "The Wi-Fi box is gone, so the laptops have no network to join.",
		"plan": ["Bring Wi-Fi into the room.", "Make sure every laptop gets an address.", "Test it, and take a close look at the addresses."],
		"open": "Three laptops and not one cable. First question, as always: how do they get connected?",
		"ask": ["ap", "ssid", "dhcp", "rogue"], "after": ["dhcp", "ap_cable", "ap"],
	},
	4: {
		"why": "Each office is a network of its own. A message only crosses over when the routers know the way.",
		"plan": ["Give Design a router of its own.", "Let the two routers meet.", "Show each router the way to the other side."],
		"open": "Both offices are wired, and everybody has an address. So this one is all about the way between them.",
		"ask": ["between", "router_port", "route"], "after": ["route_back", "route", "gateway"],
	},
	5: {
		"why": "A website needs a name that leads to an address, a way to get there, and a server that answers.",
		"plan": ["You know the four checks: connected, address, way, answer. Take them in order."],
		"open": "You know the four checks by now. Take them in order, and tell me where it stops.",
		"ask": ["dns", "record", "service"], "after": ["dns", "service", "record"],
	},
}
const ENDLESS := {
	"why": "A new client every time, and always the same four checks.",
	"plan": ["Connected? Right address? Does it know the way? Does the other side answer?"],
	"open": "New floor, same four checks. Start with the first one.", "ask": [], "after": [],
}


static func of(f: Dictionary) -> Dictionary:
	return ENDLESS if f.has("endless") else JOBS.get(int(f.id), ENDLESS)
