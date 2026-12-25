class_name Pointer
extends Node
## Shows the player where things are. The training and the mentor both build on this.
##
## Every guide function answers one question: "what is the very next click for this?" It returns
## {do, keys, value, at, from, ui, label, walk}. It looks at the situation, so it also covers
## "close your computer" or "that is the wrong port". Coach draws the result.

var level
var coach := Coach.new()
var has_reel := false                  # the training starts without cable

var _reel: Node3D
var _trail: Array[Node3D] = []
var _t := 0.0
var _shown_ui: Control

## What happened on this floor so far, oldest first. Each entry:
##   {kind: "call" | "lesson" | "step" | "question", title, text, why, button, redo: Callable}
##   steps also have snap: the floor as it was when the step began
var history: Array = []
var looking := -1                      # the entry on the card, -1 is the present


func setup() -> void:
	_make_trail()
	coach.level = level
	level.add_child(coach)
	level.move_child(coach, level.tablet.get_index() + 1)


func _scroll_to(c: Variant) -> void:
	if c == null or not is_instance_valid(c) or c == _shown_ui:
		return
	_shown_ui = c
	var up: Node = c.get_parent()
	while up and not up is ScrollContainer:
		up = up.get_parent()
	if up:
		await get_tree().process_frame
		if is_instance_valid(c) and is_instance_valid(up):
			up.ensure_control_visible(c)


# ------------------------------------------------------------------ looking back

func remember(e: Dictionary) -> void:
	history.append(e)
	looking = -1                        # something new happened, so the card returns to the present
	level.changed.emit()


func earlier() -> void:
	if history.is_empty() or looking == 0:
		Sfx.play("error", 1.3)
		return
	look_at_entry((history.size() if looking < 0 else looking) - 1)


func later() -> void:
	if looking < 0:
		return
	look_at_entry(looking + 1)


## Shows one entry on the card. Past the last one is the present.
func look_at_entry(i: int) -> void:
	looking = i if i < history.size() else -1
	Sfx.play("hop", 0.9 if looking >= 0 else 1.2)


## Repeats the entry on the card: hear the call, answer the question, or do the step once more.
func again() -> void:
	if looking < 0:
		return
	var i := looking
	var e: Dictionary = history[i]
	if e.kind != "step":
		e.redo.call()
		return
	level.open_menu(Cards.go_back.bind(level, e, history.size() - 1 - i, func() -> void:
		history.resize(i)
		looking = -1
		level.go_back_to(e.snap)
		_went_back(e, i)
		level.hud.toast("You are back at this step.", e.text, "info", 5.0)))


## Lets the training and the mentor reset what they remember themselves.
func _went_back(_e: Dictionary, _i: int) -> void:
	pass


## Draws the entry instead of the present. Returns false when there is nothing to look back at.
func _show_past() -> bool:
	if looking < 0 or looking >= history.size():
		looking = -1
		return false
	var e: Dictionary = history[looking]
	coach.show_past(e, looking + 1, history.size())
	_show_trail(null)
	return true


# ------------------------------------------------------------------ guides

## Use something in the room: a port, the reel.
func _point(what: String, target: Node3D, key: String, label: String) -> Dictionary:
	if level.tablet.is_open:
		return _close_tablet()
	if level.mode == "panel":
		return {"do": "Step back from the panel first.", "keys": ["MOUSE"], "ui": level.hud.dock.menu, "label": "STEP BACK"}
	if target is Port and level.held == null and not has_reel:
		return _point("Pick up the cable reel from the table.", _reel, "use", "CABLE REEL")
	var aimed: bool = level._aim == target
	var g := {"do": what, "keys": [key], "at": target.global_position, "label": "" if aimed else label}   # aimed: the key prompt is there
	if target is Port:
		g.below = level.sim.devices[target.dev].type == "jack"
		# The trail leads to where the port can be seen.
		g.walk = target.global_position + target.normal() * 1.1
	return g


func _close_tablet() -> Dictionary:
	return {"do": "Close your computer.", "keys": ["MOUSE"], "ui": level.tablet.spots.get("close")}


func _to_panel() -> Dictionary:
	if level.tablet.is_open:
		return _close_tablet()
	var p: Node3D = level.room.panel_body
	return {"do": "Walk to the wall panel and open it.", "keys": ["use"], "at": p.global_position,
		"label": "" if level._aim == p else "WALL PANEL"}


func _panel_click(what: String, target: Node3D, keys: Array, label: String) -> Dictionary:
	if level.mode != "panel" or level.tablet.is_open:
		return _to_panel()
	if level.held:
		return _let_go()
	return {"do": what, "keys": keys, "at": target.global_position if target else null, "label": label,
		"below": target is Port and level.sim.devices[target.dev].type == "jack"}


func _let_go() -> Dictionary:
	return {"do": "Not that port. Let go of the cable and try again.", "keys": ["pause"]}


## A cable in the room, from a device to the wall socket with the same name.
func _room_cable(dev: String) -> Dictionary:
	var jack := "j_" + dev
	var name: String = level.sim.devices[jack].name.trim_suffix(" socket")
	for id in [dev, jack]:
		if not level.sim.link_at(id, 0).is_empty():
			return _point("This cable is in the wrong place. Pull it out.", level.port_of(id, 0), "unplug", "WRONG PORT")
	if level.held == null:
		return _point("Start a cable at the port on the side of PC-1." if dev == "pc1" else "Start a cable at the port of %s." % name, level.port_of(dev, 0), "use", name + " PORT")
	if level.held == level.port_of(dev, 0):
		return _point("Plug the other end into the wall socket named %s." % name, level.port_of(jack, 0), "use", "PLUG IN HERE")
	if level.held == level.port_of(jack, 0):
		return _point("Plug the other end into %s." % name, level.port_of(dev, 0), "use", "PLUG IN HERE")
	return _let_go()


## A cable on the panel. Port -1 on a switch means any free port.
func _cable(what: String, a: String, ap: int, b: String, bp: int) -> Dictionary:
	if level.mode != "panel" or level.tablet.is_open:
		return _to_panel()
	if level.held == null and level.money < Game.price("cable") and not level.bag.is_empty():
		return _shop_guide("cable")
	# Something else is plugged in where this cable has to go.
	for e in [[a, ap], [b, bp]]:
		if e[1] >= 0 and not level.sim.link_at(e[0], e[1]).is_empty():
			return {"do": "This cable is in the wrong place. Point at it and pull it out.", "keys": ["unplug"], "at": level.port_of(e[0], e[1]).global_position, "label": "WRONG PORT"}
	var pa: Port = level.port_of(a, ap if ap >= 0 else _free_port(a, 6))
	var pb: Port = level.port_of(b, bp if bp >= 0 else _free_port(b, 0))
	if level.held:
		if level.held.dev == a and (ap < 0 or level.held.idx == ap):
			pa = level.held
		elif level.held.dev == b and (bp < 0 or level.held.idx == bp):
			var other := pa
			pa = level.held
			pb = other
		else:
			return _let_go()
	return {"do": what, "keys": ["MOUSE"], "from": pa.global_position, "at": pb.global_position}


func _app(app: String) -> Dictionary:
	if not level.tablet.is_open:
		if level.clicking():
			return {"do": "Click the computer icon.", "keys": ["MOUSE"], "ui": level.hud.dock.computer, "label": "COMPUTER"}
		return {"do": "Open your computer.", "keys": ["tablet"]}
	if level.tablet.app != app:
		return {"do": "Go to %s." % app.capitalize(), "keys": ["MOUSE"], "ui": level.tablet.spots.get("app:" + app), "label": app.to_upper()}
	return {}


## A setting in Config. With a `label` it is a button. `exact` means `field` already names the spot.
func _type(dev: String, field: String, value: String, what: String, label := "", exact := false) -> Dictionary:
	var g := _app("config")
	if not g.is_empty():
		return g
	if level.tablet.picked != dev:
		var name: String = level.sim.devices[dev].name
		return {"do": "Choose %s." % name, "keys": ["MOUSE"], "ui": level.tablet.spots.get("dev:" + dev), "label": name}
	if label != "":
		return {"do": what, "keys": ["MOUSE"], "value": value, "ui": level.tablet.spots.get(field), "label": label}
	var e: Control = level.tablet.spots.get(field if exact else "field:" + field)
	var typing: bool = e != null and is_instance_valid(e) and e.has_focus()
	return {"do": what, "keys": [] if typing else ["MOUSE"], "value": value, "ui": e, "label": "TYPE IT" if typing else "CLICK HERE"}


func _shop_guide(type := "router") -> Dictionary:
	var g := _app("shop")
	if not g.is_empty():
		return g
	if level.money < Game.price(type):
		return {"do": "Not enough credits. Return what you do not need.", "keys": ["MOUSE"], "ui": level.tablet.spots.get("return")}
	return {"do": "Buy %s." % {"switch": "a switch", "router": "a router", "ap": "an access point"}[type], "keys": ["MOUSE"], "ui": level.tablet.spots.get("buy:" + type)}


func _mount_guide(type := "router") -> Dictionary:
	for b in level.room.bays.size():
		if not level.f.bays.has(b):
			return _panel_click("Click the empty bay to mount the %s." % type, level.room.bays[b], ["MOUSE"], "MOUNT IT HERE")
	# All bays are taken, so one of them holds something this floor does not need.
	var extra := _extra()
	if extra == "":
		return {"do": "Every bay is taken.", "keys": []}
	return _take_out(extra, "The bays are full.")


## Something in a bay that this floor does not need.
func _extra() -> String:
	for id in level.f.bays.values():
		if not (level.f.devices + level.f.buy).any(func(d: Dictionary) -> bool: return d.id == id):
			return id
	return ""


## Cables first, then the device itself.
func _take_out(id: String, reason: String) -> Dictionary:
	var name: String = level.sim.devices[id].name
	for l in level.sim.links:
		if id in [l.a, l.b]:
			return _panel_click("%s First pull the cables out of %s." % [reason, name], level.port_of(id, l.ap if l.a == id else l.bp), ["unplug"], "PULL IT OUT")
	var g := _panel_click("%s Point at the name %s and take it out." % [reason, name], _device(id), ["unplug"], "TAKE OUT")
	if level.mode == "panel" and g.get("at") is Vector3:
		g.at += Vector3(-0.36, 0.125, 0.15)     # the name label: the middle is full of ports
	return g


# ------------------------------------------------------------------ looking at the room

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _held(dev: String) -> bool:
	return level.held != null and level.held.dev == dev


func _have(type: String) -> bool:
	return level.bag.any(func(x: Dictionary) -> bool: return x.type == type and not x.dead)


## Is there a cable between a and b? `bp` asks for one certain port on b.
func _linked(a: String, b: String, bp := -1) -> bool:
	return not _link(a, b, bp).is_empty()


func _link(a: String, b: String, bp := -1) -> Dictionary:
	for l in level.sim.links:
		if (l.a == a and l.b == b and (bp < 0 or l.bp == bp)) or (l.b == a and l.a == b and (bp < 0 or l.ap == bp)):
			return l
	return {}


func _free_port(dev: String, first: int) -> int:
	var n: int = level.sim.devices[dev].ports
	for k in n:
		var i := (first + k) % n
		if level.sim.link_at(dev, i).is_empty():
			return i
	return 0


func _device(id: String) -> Node3D:
	return level.views.get(id)


func _power_button(dev: String) -> Node3D:
	for n in level.view.world.find_children("*", "StaticBody3D", true, false):
		if n is Interact and n.kind == "power" and n.data.dev == dev:
			return n
	return null


# ------------------------------------------------------------------ the trail on the floor

## Yellow chevrons on the floor that run from the player to the target.
func _make_trail() -> void:
	for i in 9:
		var n := Node3D.new()
		level.view.world.add_child(n)
		for s in [-1.0, 1.0]:
			var b := Kit.box(n, Vector3(0.24, 0.012, 0.07), Vector3(s * 0.075, 0, 0), Look.mat(Look.AMBER, "", 1.6), 0.0)
			b.rotation.y = s * -0.7
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		_trail.append(n)


func _show_trail(target: Variant) -> void:
	var from: Vector3 = level.player.global_position
	var far := 0.0
	var dir := Vector3.ZERO
	if target is Vector3:
		dir = Vector3(target.x - from.x, 0, target.z - from.z)
		far = dir.length()
		dir = dir.normalized()
	for i in _trail.size():
		var move := 0.0 if Game.settings.reduced_motion else fmod(_t * 0.8, 0.5)
		var at := 1.8 + i * 0.5 + move       # closer than this is below the view
		_trail[i].visible = far > 1.0 and at < far - 0.1
		if _trail[i].visible:
			_trail[i].global_position = Vector3(from.x, 0.02, from.z) + dir * at
			_trail[i].rotation.y = atan2(-dir.x, -dir.z)
