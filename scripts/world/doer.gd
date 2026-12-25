class_name Doer
extends Node
## DO IT FOR ME: Dot carries out one whole step while the player watches. The view goes to where it
## happens, the subtitle says what she does, and at the end what to remember.
## A click or a key makes her hurry. The step itself is always finished.

var level
var mentor
var working := false

var _hurry := false
var _shield: Control


func run(s: Dictionary) -> void:
	if working:
		return
	working = true
	_hurry = false
	var sim: NetSim = level.sim
	var said := Lessons.words(sim, s)
	var plan := Teach.plan(level, s)
	var was := {"mode": level.mode, "open": level.tablet.is_open, "app": level.tablet.app, "picked": level.tablet.picked}
	level.drop_cable()
	get_viewport().gui_release_focus()
	level._enter_menu()                   # the player's hands are off while Dot works
	_cover()
	_say("Watch. " + said.answer)
	match s.do:
		"buy": await _buy(s)
		"cable": await _cable(s)
		"set": await _set_it(s)
		"unplug", "push":
			var p: Port = level.port_of(s.dev, s.port)
			await _go_to(p)
			if s.do == "unplug":
				level.unplug(s.dev, s.port)
			else:
				level.use(p)
		"power":
			await _to_panel()
			level.toggle_power(s.dev)
		"replace":
			await _to_panel()
			for i in sim.devices[s.dev].ports:
				if not sim.link_at(s.dev, i).is_empty():
					level.unplug(s.dev, i)
					await _pause(0.25)
			level.take_out(s.dev)
			level.sell(level.bag.size() - 1)
		"test":
			level.tablet.open("tickets")
			await _pause(1.4)
		"read": _put_right()
	if not is_inside_tree():
		return
	if s.do != "test":
		_say("Done. " + String(plan.get("recap", "Everything matches the address plan now.")))
		await _pause(2.6 if level.phase != "done" else 0.0)
		if not is_inside_tree():
			return
		if level.phase != "done":
			_go_back(was)
	_shield.queue_free()
	level.subtitle.forced = false
	level._leave_menu()
	working = false
	if s.do == "test":
		level.tablet.app = was.app
		var g: Dictionary = level.f.goals[s.goal]
		await level.test_and_ride(g.src, g.target, g.service)


# ------------------------------------------------------------------ the kinds of steps

## Buys it and puts it in place. Only half of that would look as if nothing had happened.
func _buy(s: Dictionary) -> void:
	if not Hints._have(level, s.type):
		level.tablet.open("shop")
		await _pause(1.3)
		_afford(Game.price(s.type))
		level.buy(s.type)
		await _pause(0.8)
	_say("Now it needs its place on the wall." if s.type == "ap" else "Now it gets a place on the wall panel.")
	if s.type == "ap":
		await _go_to(level.room.ap_spot)
		level.mount("ap")
		return
	await _to_panel()
	# The number on the box is the first free one. If an earlier box is missing too, that comes back first.
	for i in 4:
		if level.sim.devices.has(s.id):
			break
		var bay := empty_bay()
		if bay < 0:
			break
		if not Hints._have(level, s.type):
			_afford(Game.price(s.type))
			level.buy(s.type)
		level.mount(s.type, bay)
		await _pause(0.4)


func _cable(s: Dictionary) -> void:
	var ends := []
	for e in [[s.a, s.ap], [s.b, s.bp]]:
		ends.append(level.port_of(e[0], mentor._free_port(e[0], e[1]) if level.sim.devices[e[0]].type == "switch" else e[1]))
	await _go_to(ends[0])
	_afford(level.cable_price(ends[0], ends[1]))
	level.use(ends[0])
	var t := 0.0
	while t < 0.7 and not _fast() and level.held:   # the cable travels from one end to the other
		t += get_process_delta_time()
		var k := smoothstep(0.0, 0.7, t)
		var n: Vector3 = ends[0].normal().lerp(ends[1].normal(), k).normalized()
		level._hand.span(ends[0].tip(), ends[0].normal(), ends[0].tip().lerp(ends[1].tip(), k) + n * 0.12 * sin(k * PI), n)
		await get_tree().process_frame
	level.try_connect(ends[1])


## Opens the right page and types the value, so the player sees where it belongs.
func _set_it(s: Dictionary) -> void:
	level.tablet.open("config", s.dev)
	await _pause(1.2)
	var e: Variant = level.tablet.spots.get("field:" + s.field)
	if e is LineEdit:
		mentor._scroll_to(e)
		for i in String(s.value).length():
			if _fast() or not is_instance_valid(e):
				break
			e.text = String(s.value).left(i + 1)
			Sfx.play("type")
			await _pause(0.06)
	Hints.apply_setting(level.sim, s)
	Sfx.play("good")
	level.refresh()


## Last way out when no single step can be named: everything goes back to the client's plan.
func _put_right() -> void:
	var sim: NetSim = level.sim
	for id in level.f.plan:
		if sim.devices.has(id):
			sim.configure(sim.devices[id], level.f.plan[id])
	for l in sim.links.duplicate():
		if not Hints.wanted(sim, level.f, l):
			level.unplug(l.a, l.ap)
	level.refresh()


## A free bay. When all are taken, gear that this floor does not need goes back to the shop.
func empty_bay() -> int:
	if level.f.bays.size() >= level.room.bays.size():
		var extra: String = mentor._extra()
		if extra != "":
			for i in level.sim.devices[extra].ports:
				level.unplug(extra, i)
			level.take_out(extra)
			level.sell(level.bag.size() - 1)
	for b in level.room.bays.size():
		if not level.f.bays.has(b):
			return b
	return -1


## Never fails for lack of money: gear nobody needs is returned first, the rest is on Dot.
func _afford(cost: int) -> void:
	for i in range(level.bag.size() - 1, -1, -1):
		if level.money < cost:
			level.sell(i)
	level.money = maxi(level.money, cost)


# ------------------------------------------------------------------ where to look

func _go_to(t: Node3D) -> void:
	if t is Port and t.in_panel:
		await _to_panel()
		return
	level.tablet.close()
	if level.mode == "panel":
		level.leave_panel()
	var pl: Player = level.player
	var to := t.global_position - (pl.global_position + Vector3(0, Player.EYE, 0))
	pl.stop()
	pl.yaw = atan2(-to.x, -to.z)
	pl.pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.2, 1.2)
	level._start_glide()
	await _pause(1.2)


func _to_panel() -> void:
	level.tablet.close()
	level.enter_panel()
	await _pause(1.2)


func _go_back(was: Dictionary) -> void:
	if was.open:
		level.tablet.open(was.app, was.picked)
	else:
		level.tablet.close()
		level.tablet.app = was.app
		level.tablet.picked = was.picked
	if level.mode == "panel" and was.mode == "walk":
		level.leave_panel()
	elif level.mode == "walk" and was.mode == "panel":
		level.enter_panel()


# ------------------------------------------------------------------ time

func _say(text: String) -> void:
	level.subtitle.forced = true
	level.subtitle.cancel()
	level.subtitle.say(text)


func _fast() -> bool:
	return _hurry or Game.testing


func _pause(t: float) -> void:
	while t > 0.0 and is_inside_tree():
		if _fast():
			t = minf(t, 0.05)
		await get_tree().process_frame
		if is_inside_tree():
			t -= get_process_delta_time()


## An invisible sheet over the screen. It keeps clicks away from the game and lets them hurry Dot.
func _cover() -> void:
	_shield = Control.new()
	level.add_child(_shield)
	UI.full(_shield)
	_shield.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_hurry = true)


func _input(e: InputEvent) -> void:
	if working and e is InputEventKey and e.pressed and not e.is_echo():
		get_viewport().set_input_as_handled()
		_hurry = true
