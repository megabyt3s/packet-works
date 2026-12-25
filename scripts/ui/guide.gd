class_name Guide
extends RefCounted
## The in-game guide: every tool, device and command in plain words.

const PAGES := {
	"DEVICES": [
		["cable", "Ethernet cable", "Joins two ports. Drag it from port to port.", "Carries data as tiny electric pulses."],
		["pc", "Computer", "Sends test messages. Needs an address first.", "Any device a person works on."],
		["switch", "Switch", "Joins devices in one room. Needs no settings.", "Passes data inside a local network by remembering who is on which port."],
		["router", "Router", "Joins two networks. Each port needs its own address.", "Passes data between networks. The box from your internet provider is one."],
		["server", "Server", "Usually the place your message has to reach.", "A computer that provides a service: files, websites, names."],
		["ap", "Access point", "Mount it on the bracket, cable it, set a name and password.", "Joins Wi-Fi devices to the cabled network."],
		["computer", "Your computer", "Sets addresses, runs tests, sells gear and keeps notes.", "A technician's laptop."],
	],
	"WORDS": [
		["config", "IP address", "Every device needs its own. Copy it from the address plan.", "Like a house number, so data knows where to go."],
		["map", "Subnet mask", "Always 255.255.255.0 here.", "Tells which part of the address is the street and which is the house."],
		["router", "Gateway", "The router's address on your own network.", "The door out of your street."],
		["map", "Route", "Tells a router which neighbour to hand a message to.", "A signpost: that way for that network."],
		["ap", "DHCP", "Hands out addresses, so laptops need no typing.", "What happens when your phone joins Wi-Fi."],
		["notes", "DNS", "Turns a website name into an address.", "The phone book of the internet."],
		["packet", "Ping", "Checks whether a device answers.", "The most basic connection test there is."],
	],
	"COMMANDS": [
		["terminal", "ping 192.168.2.10", "Sends a message and waits for the answer.", "Works the same on a real computer."],
		["terminal", "tracert 192.168.2.10", "Lists the routers on the way.", "Shows where a long trip gets stuck."],
		["terminal", "ipconfig", "Shows the address of this computer.", "On Mac and Linux it is ip or ifconfig."],
		["terminal", "help", "Lists the commands.", "Always worth a try."],
	],
	"LIGHTS": [
		["check", "Steady green", "The link works.", "Both ends are powered and hear each other."],
		["warn", "Blinking amber", "Something is wrong with this link: loose, broken, or the other end is off.", "Real ports blink too, but for traffic."],
		["todo", "Dark", "Nothing is plugged in.", "Same on real hardware."],
	],
}


static func fill(into: Control, page := "DEVICES") -> void:
	UI.clear(into)
	var tabs := UI.hbox(6)
	into.add_child(tabs)
	for p in PAGES.keys() + ["CONTROLS"]:
		var b := UI.button(p, func() -> void: fill(into, p))
		b.toggle_mode = true
		b.button_pressed = p == page
		b.focus_mode = Control.FOCUS_NONE
		tabs.add_child(b)
	var v := UI.vbox(8)
	into.add_child(UI.scroll(v))
	if page == "CONTROLS":
		for a in Game.ACTIONS:
			var h := UI.hbox(12)
			var cap := Hud.keycap(Game.key_name(a))
			var hold := UI.hbox(0)
			hold.custom_minimum_size.x = 96
			hold.add_child(cap)
			h.add_child(hold)
			h.add_child(UI.label(Game.ACTION_NAMES[a], "Body"))
			v.add_child(h)
		v.add_child(UI.label("With the mouse: click things to use them, right-click a plug to pull it out, click the floor to walk there, hold and drag to look around.", "Body", Look.MUTED, true))
		v.add_child(UI.label("At the wall panel, hold the left mouse button on a port and drag. The right button unplugs.", "Body", Look.MUTED, true))
		return
	for e in PAGES[page]:
		var box := UI.panel("Inset")
		v.add_child(box)
		var h := UI.hbox(14)
		box.add_child(h)
		h.add_child(Icon.rect(e[0], Look.CYAN, 3))
		var t := UI.vbox(2)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		t.add_child(UI.label(e[1], "BodyBold", Look.AMBER))
		t.add_child(UI.label(e[2], "Body", Color.TRANSPARENT, true))
		var real := UI.hbox(6)
		var k := UI.label("In real life:", "Small", Look.CYAN)
		k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		real.add_child(k)
		real.add_child(UI.label(e[3], "Small", Color.TRANSPARENT, true))
		t.add_child(real)


## The guide as a card of its own, for the title screen and the pause menu.
static func open(parent: Control, page := "DEVICES") -> Control:
	var m := UI.modal(parent, 760)
	var top := UI.hbox()
	top.add_child(UI.label("GUIDE", "Head", Look.CYAN))
	top.add_child(UI.fill())
	top.add_child(UI.button("DONE", func() -> void: UI.close(m.root), "check", "Primary"))
	m.box.add_child(top)
	var body := UI.vbox(8)
	body.custom_minimum_size.y = 520
	m.box.add_child(body)
	fill(body, page)
	var esc := EscCloser.new()
	esc.root = m.root
	m.root.add_child(esc)
	return m.root
