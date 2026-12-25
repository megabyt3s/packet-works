extends Control
## The play scene. Joins the network rules, the 3D room, the HUD and the tablet.
##
## mode:  walk   first person. Point and click with a free mouse, or look around with a captured one
##        panel  camera locked flat on the wall panel, cables dragged with the mouse
##        ride   camera follows a packet
##        over   results are on screen
## phase: build -> fix -> (listener) -> done

signal changed                         # something in the network, money or tickets changed

const PANEL_FOV := 45.0
const WALK_FOV := 72.0
const REACH := 2.6                      # from the eyes. Things further away are walked to first

var f := {}
var sim: NetSim
var room: Room
var player: Player
var view := PixelView.new()
var hud := Hud.new()
var tablet: Tablet
var ride: PacketRide
var training: Training
var subtitle := Subtitle.new()         # what Dot says while the player works
var mentor: Mentor                     # Dot on the phone, on every floor after the training

var mode := "walk"
var phase := "build"
var menus := 0                          # open cards and menus; the game waits while this is above 0
var views := {}
var cables := {}
var held: Port
var bag: Array = []                     # gear bought but not mounted: [{type, dead}]
var money := 0
var goals_ok: Array = []
var last_result := {}
var broken: Array = []                  # faults that were injected, for the results screen

var seconds := 0.0
var mistakes := 0
var hints := 0
var patience := 0.0
var patience_full := 0.0
var rng := RandomNumberGenerator.new()

var test_mouse := Vector2.INF            # automatic tests in a real window put their pointer here
var _hand: Cable
var _aim: Interact
var _press_at := Vector2.ZERO
var _aim_far := false                   # the thing under the mouse is out of reach
var _ground: Variant = null             # floor under the mouse
var _pressed := 0                       # mouse button that is down in the room
var _dragging := false
var _started_cable := false
var _paths: Paths
var _spot: Node3D                       # marks where a click will walk to
var _glide := 1.0
var _glide_from := Transform3D()
var _glide_fov := WALK_FOV
var _lane := 0
var _shake := 0.0


func _ready() -> void:
	theme = Look.theme
	rng.randomize()
	add_child(view)
	move_child(view, 0)
	add_child(hud)
	Game.slim(true)
	tree_exiting.connect(func() -> void: Game.slim(false))
	hud.hint_pressed.connect(use_hint)
	hud.give_up_pressed.connect(func() -> void:
		if mentor and menus == 0:
			mentor.give_up())
	hud.app_pressed.connect(_on_app)
	hud.menu_pressed.connect(func() -> void:
		if menus > 0 or mode == "over":
			return
		if mode == "panel":
			leave_panel()
		elif mode == "walk":
			open_menu(Cards.pause.bind(self)))
	hud.look_back_pressed.connect(func() -> void: guide().earlier())
	hud.skip_pressed.connect(func() -> void:
		if mode == "ride":
			ride.skip())
	Game.settings_changed.connect(func() -> void:
		if tablet:
			hud.mode(mode)
			_update_mouse())
	_load_floor()
	tablet = Tablet.new()
	tablet.level = self
	add_child(tablet)
	hud.mode("walk")
	refresh()
	if f.id == 0:
		training = Training.new()
		training.level = self
		add_child(training)
	else:
		mentor = Mentor.new()
		mentor.level = self
		add_child(mentor)
		subtitle.level = self
		add_child(subtitle)
	_music()
	if not Game.testing:
		_enter_menu()
		await _call("start")
		if not is_inside_tree():
			return
		await Cards.work_order(self).tree_exited
		_leave_menu()


## Plays one part of the floor's story and waits until it is over.
func _call(part: String) -> void:
	var card := Talk.open(self, part)
	if card:
		await card.tree_exited


func _load_floor() -> void:
	var endless: bool = Game.job.mode == "endless"
	var id: int = Game.job.floor
	if endless:
		f = Endless.make(id, int(Game.run.seed))
		money = maxi(int(Game.run.money), int(Game.balance.endless.budget))
		var e: Dictionary = Game.balance.endless
		patience_full = maxf(float(e.patience_min), float(e.patience_first) - float(e.patience_step) * (id - 6))
		if Game.has_upgrade("charm"):
			patience_full *= float(Game.balance.upgrades.charm.patience)
		patience = patience_full
	else:
		f = Floors.story(id, Game.is_done(id))
		money = maxi(int(Game.progress.money), int(Game.balance.floors[str(id)].budget))
	f.talk = Tales.of(f)
	sim = Floors.build_sim(f)
	if f.pre_faults > 0:
		Faults.inject(sim, f, f.pre_faults, rng)
	for g in f.goals:
		goals_ok.append(false)
	room = Room.create(view.world, f)
	for id2 in sim.devices:
		_make_view(id2)
	player = Player.new()
	view.world.add_child(player)
	player.transform = room.spawn
	player.speed = 3.9 if Game.has_upgrade("boots") else 2.9
	ride = PacketRide.new()
	view.world.add_child(ride)
	ride.cam = view.cam
	ride.room = room
	ride.hop.connect(_on_hop)
	view.cam.fov = WALK_FOV
	_make_spot()


func _music() -> void:
	if phase == "fix":
		Sfx.music("urgent", -19.0)
	elif f.id == 5:
		Sfx.music("transmission", -15.0)
	else:
		Sfx.music(["airy", "sector", "pulse"][int(f.id) % 3], -16.0)


# ------------------------------------------------------------------ devices and cables in 3D

func _make_view(id: String) -> void:
	var d: Dictionary = sim.devices[id]
	if d.type == "jack" or views.has(id):
		return
	var xf := Transform3D()
	if room.seats.has(id):
		xf = room.seats[id]
	else:
		for b in f.bays:
			if f.bays[b] == id:
				xf = room.bays[b].global_transform.translated(Vector3(0, 0, 0.01))
				_bay_solid(b, false)
	views[id] = DeviceView.create(view.world, d, xf)


func _bay_solid(b: int, on: bool) -> void:
	room.bays[b].collision_layer = 2 if on else 0


func port_of(dev: String, i: int) -> Port:
	return room.jack_ports[dev][i] if room.jack_ports.has(dev) else views[dev].ports[i]


func all_ports() -> Array:
	var out := []
	for j in room.jack_ports.values():
		out.append_array(j.values())
	for v in views.values():
		out.append_array(v.ports.values())
	return out


static func purpose(s: NetSim, l: Dictionary) -> String:
	var kinds := []
	for id in [l.a, l.b]:
		var d: Dictionary = s.devices[id]
		kinds.append(d.get("serves", d.type) if d.type == "jack" else d.type)
	for pair in [["box", "unknown"], ["server", "server"], ["ap", "wifi"], ["pc", "computer"]]:
		if pair[0] in kinds:
			return pair[1]
	return "uplink"


## Brings every cable, light, screen and list in line with the simulation.
func refresh() -> void:
	var alive := {}
	for l in sim.links:
		alive[l.id] = true
		if not cables.has(l.id):
			_lane = (_lane + 1) % 7
			cables[l.id] = Cable.create(view.world, Look.CABLES[purpose(sim, l)], _lane)
			cables[l.id].link_id = l.id
			cables[l.id].set_meta("state", "")
		var c: Cable = cables[l.id]
		var sig := "%s%d%s%d%s" % [l.a, l.ap, l.b, l.bp, l.state]
		if c.get_meta("state") != sig:
			c.set_meta("state", sig)
			var a := port_of(l.a, l.ap)
			var b := port_of(l.b, l.bp)
			c.span(a.tip(), a.normal(), b.tip(), b.normal(), l.state == "loose")
			c.set_broken(l.state == "broken" and Game.has_upgrade("tester"))
	for id in cables.keys():
		if not alive.has(id):
			cables[id].queue_free()
			cables.erase(id)
	for p in all_ports():
		var l := sim.link_at(p.dev, p.idx)
		if l.is_empty():
			p.set_led("off")
		elif l.state != "ok" or not sim.is_up(l.a) or not sim.is_up(l.b):
			p.set_led("bad")
		else:
			p.set_led("ok")
	for id in views:
		_refresh_screen(id)
	hud.money(money)
	hud.bag(bag.map(func(x: Dictionary) -> String: return x.type))
	show_task()
	changed.emit()


func _refresh_screen(id: String) -> void:
	var d: Dictionary = sim.devices[id]
	var v: DeviceView = views[id]
	if d.type in ["switch", "router"]:
		v.set_power(sim.is_up(id))
	elif d.type == "box":                # goes dark when its cable is pulled
		v.set_power(not sim.link_at(id, 0).is_empty())
	if d.type == "router":
		for i in d.ifaces.size():
			var ip: String = d.ifaces[i].ip
			v.set_plate(i, "." + ".".join(ip.split(".").slice(2)) if ip.count(".") == 3 else "---")
	if not d.type in ["pc", "laptop", "server"]:
		return
	var ok := false
	var asked := false
	for i in f.goals.size():
		if f.goals[i].src == id:
			asked = true
			ok = ok or goals_ok[i]
	var wired: bool = not sim.link_at(id, 0).is_empty() or d.type == "laptop"
	var has_ip: bool = sim.host_config(id).get("ip", "") != ""
	if phase in ["done", "listener"] or ok:
		v.set_screen("ok", tr("ONLINE"))
	elif not wired:
		v.set_screen("warn", tr("NO CABLE"))
	elif d.type == "laptop" and not has_ip:
		v.set_screen("warn", tr("NO WI-FI"))
	elif not has_ip:
		v.set_screen("warn", tr("NO ADDRESS"))
	elif phase == "fix" and asked:
		v.set_screen("bad", tr("OFFLINE"))
	else:
		v.set_screen("link", tr("LINK UP"))


func show_task() -> void:
	if training:
		return
	var items := []
	if phase == "listener":
		items.append({"text": tr("Pull the cable out of UNIT 5"), "ok": false})
	else:
		for i in f.goals.size():
			items.append({"text": f.goals[i].text, "ok": goals_ok[i]})
	var check := Says.title(sim, mentor._step) if mentor and phase in ["build", "fix"] else ""
	if check != "" and not (phase == "fix" and mentor._step.do == "test"):
		hud.task(check, items)
		return
	hud.task({"build": tr("CONNECT, THEN TEST"), "fix": tr("SOMETHING BROKE. FIND IT"), "listener": tr("ONE LAST CABLE"), "done": tr("ALL WORKING")}[phase], items)


# ------------------------------------------------------------------ camera and input

func _cam_goal() -> Transform3D:
	if mode == "panel":
		var back := 2.9
		var x := 0.0
		if tablet.is_open:              # make room for the tablet on the left
			back = 4.4
			x = -1.75
		return Transform3D(Basis(), Vector3(x, Room.PANEL_Y + 0.13, -room.d / 2 + back))
	return player.eyes()


func _set_mode(m: String) -> void:
	mode = m
	_start_glide()
	hud.mode(m)
	player.active = m == "walk" and not blocked()
	room.show_middle_lamp(m != "panel")
	_update_mouse()


func _start_glide() -> void:
	_glide = 0.0
	_glide_from = view.cam.global_transform
	_glide_fov = view.cam.fov


func blocked() -> bool:
	return menus > 0 or tablet.is_open


## Point and click, or the mouse turns the head?
func pointing() -> bool:
	return int(Game.settings.mouse) == 0


## Can the mouse click on things right now?
func clicking() -> bool:
	return pointing() or mode == "panel" or tablet.is_open


func _on_app(app: String) -> void:
	if menus == 0 and mode in ["walk", "panel"] and phase != "done":
		if app == "":
			tablet.toggle()
		else:
			tablet.open(app)


var _was_locked := false               # browser only, see _watch_browser_mouse


func _update_mouse() -> void:
	hud.shift(tablet.is_open)
	hud.bar(clicking() and mode in ["walk", "panel"], tablet.is_open)
	var walk := mode == "walk" and not blocked()
	player.active = walk
	_end_drag()
	if not Game.testing:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if walk and not pointing() else Input.MOUSE_MODE_VISIBLE


## Esc belongs to the browser while the mouse is locked: it only frees the mouse. That counts as
## Pause here, like Esc does everywhere else. A click in the room locks the mouse again.
func _watch_browser_mouse() -> void:
	var wanted := player.active and not pointing()
	var locked := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if wanted and _was_locked and not locked:
		_was_locked = false
		open_menu(Cards.pause.bind(self))
	elif wanted and not locked and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_was_locked = wanted and locked


func _enter_menu() -> void:
	menus += 1
	_update_mouse()


func _leave_menu() -> void:
	menus -= 1
	_update_mouse()


func _process(d: float) -> void:
	if Game.web and not Game.testing:
		_watch_browser_mouse()
	if mode == "walk" or mode == "panel":
		var goal := _cam_goal()
		var fov := PANEL_FOV if mode == "panel" else WALK_FOV
		if _glide < 1.0:
			_glide = minf(_glide + d / Game.motion(0.45), 1.0)
			var k := smoothstep(0.0, 1.0, _glide)
			view.cam.global_transform = _glide_from.interpolate_with(goal, k)
			view.cam.fov = lerpf(_glide_fov, fov, k)
		else:
			view.cam.global_transform = goal
			view.cam.fov = fov
		if menus == 0:
			_point()
		else:
			hud.tag("", "", Vector2.ZERO)
			hud.prompts([])
			_spot.visible = false
	else:
		_spot.visible = false
	if _shake > 0.0:
		_shake = maxf(_shake - d, 0.0)
		if not Game.settings.reduced_motion:
			view.cam.h_offset = randf_range(-1, 1) * _shake * 0.05
			view.cam.v_offset = randf_range(-1, 1) * _shake * 0.05
		if _shake == 0.0:
			view.cam.h_offset = 0.0
			view.cam.v_offset = 0.0
	if menus == 0 and mode in ["walk", "panel"] and phase != "done":
		seconds += d
		hud.clock(seconds)
		if f.has("endless"):
			_run_patience(d)
	if ride:
		ride.hurry = mode == "ride" and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE))


func _unhandled_input(e: InputEvent) -> void:
	if mode == "ride":
		if e.is_action_pressed("pause") or e.is_action_pressed("use"):
			ride.skip()
		return
	if menus > 0 or mode == "over":
		return
	if e.is_action_pressed("pause"):
		if held:
			drop_cable()
		elif tablet.is_open:
			tablet.close()
		elif mode == "panel":
			leave_panel()
		else:
			open_menu(Cards.pause.bind(self))
	elif e.is_action_pressed("guide"):
		tablet.open("guide")
	elif e.is_action_pressed("hint"):
		use_hint()
	elif e.is_action_pressed("earlier"):
		guide().earlier()
	elif e.is_action_pressed("later"):
		guide().later()
	elif e.is_action_pressed("again"):
		guide().again()
	elif e.is_action_pressed("use"):
		if mode == "panel" and _aim == null and held == null:
			leave_panel()
		elif _aim:
			_reach(_aim, use.bind(_aim)) if mode == "walk" else use(_aim)
	elif e.is_action_pressed("unplug"):
		if held and mode == "walk":
			drop_cable()
		elif _aim:
			_reach(_aim, remove.bind(_aim)) if mode == "walk" else remove(_aim)
	elif mode == "walk" and not blocked() and pointing() and e is InputEventMouse:
		_room_mouse(e)
	elif e is InputEventMouseMotion and mode == "walk" and not blocked():
		player.look(e.relative)
	elif e is InputEventMouseButton and mode == "panel":
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_press_at = e.position
				if held == null:
					use(_aim)
				elif not (_aim is Port and _aim != held):
					drop_cable()
			elif held:
				if _aim is Port and _aim != held:
					use(_aim)
				elif e.position.distance_to(_press_at) > 14.0:
					drop_cable()
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			if held:
				drop_cable()
			else:
				remove(_aim)
	elif e is InputEventMouseButton and mode == "walk" and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not blocked():
		use(_aim)


## Point and click in the room. A press that moves becomes looking around, a press that stays is a
## click. A press on a free port starts a cable, which can be dragged or carried to the other end.
func _room_mouse(e: InputEventMouse) -> void:
	if e is InputEventMouseMotion:
		if _pressed == 0 or _started_cable:
			return
		if e.button_mask == 0:            # let go outside of the window or over a button
			_end_drag()
			return
		if not _dragging and e.position.distance_to(_press_at) > 8.0:
			_dragging = true
			player.stop()
			# Browsers show a message every time the mouse is locked, so there it stays free.
			if not Game.web and not Game.testing and DisplayServer.get_name() != "headless" and test_mouse == Vector2.INF:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if _dragging:
			player.look(e.relative)
		return
	if not e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	if e.pressed:
		_pressed = e.button_index
		_press_at = e.position
		_dragging = false
		_started_cable = false
		if _pressed == MOUSE_BUTTON_LEFT and held == null and _aim is Port and not _aim_far and sim.link_at(_aim.dev, _aim.idx).is_empty():
			use(_aim)
			_started_cable = held != null
	elif e.button_index == _pressed:
		var was_drag := _dragging
		var cable := _started_cable
		_end_drag()
		if cable:
			if _aim is Port and _aim != held:
				_click(_aim)
		elif not was_drag:
			if e.button_index == MOUSE_BUTTON_LEFT:
				_click(_aim)
			elif held:
				drop_cable()
			elif _aim:
				_reach(_aim, remove.bind(_aim))


func _end_drag() -> void:
	if _dragging and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Input.warp_mouse(get_viewport().get_screen_transform() * _press_at)
	_dragging = false
	_pressed = 0
	_started_cable = false


func _click(t: Interact) -> void:
	if t:
		_reach(t, use.bind(t))
	elif _ground is Vector3:
		_walk_to(_ground, null, Callable())


## Does `then` at once when the thing is close enough, otherwise walks there first.
func _reach(t: Interact, then: Callable) -> void:
	if not _aim_far:
		player.stop()
		then.call()
		return
	var at := t.global_position
	var out := player.global_position - at
	if t is Port:
		out = t.normal()
	elif t.kind == "panel":
		out = Vector3.BACK
	out.y = 0.0
	_walk_to(at + out.normalized() * (1.5 if t.kind == "panel" else 1.0), at, func() -> void:
		if not is_instance_valid(t):
			return
		if (t.global_position - player.global_position - Vector3(0, Player.EYE, 0)).length() > REACH + 0.5:
			hud.toast("You cannot reach that from here.", "Walk around it, or use the keys.", "info", 3.0)
		else:
			then.call())


func _walk_to(goal: Vector3, face: Variant, then: Callable) -> void:
	if _paths == null:
		_paths = Paths.new(room, view.world.get_world_3d().direct_space_state)
	player.travel(_paths.find(player.global_position, goal), face, then)


## Opens a card, waits until it is closed.
func open_menu(make: Callable) -> void:
	_enter_menu()
	var card: Node = make.call()
	await card.tree_exited
	if is_inside_tree():
		_leave_menu()


func enter_panel() -> void:
	if mode == "panel":
		return
	drop_cable()
	_set_mode("panel")
	Sfx.play("slide")


func leave_panel() -> void:
	drop_cable()
	_set_mode("walk")
	Sfx.play("back")


# ------------------------------------------------------------------ pointing

func _point() -> void:
	var from: Vector3
	var to: Vector3
	var at := get_viewport().get_mouse_position() if test_mouse == Vector2.INF else test_mouse
	if mode == "panel":
		var m := view.to_view(at)
		from = view.cam.project_ray_origin(m)
		to = from + view.cam.project_ray_normal(m) * 7.0
	elif pointing():
		var m := view.to_view(at)
		from = view.cam.project_ray_origin(m)
		to = from + view.cam.project_ray_normal(m) * 16.0
	else:
		at = size / 2
		from = view.cam.global_position
		to = from - view.cam.global_basis.z * REACH
	var over_ui: bool = (tablet.is_open and mode == "walk") or (tablet.is_open and tablet.covers(at)) or _dragging
	if mode == "walk" and pointing() and get_viewport().gui_get_hovered_control() != null:
		over_ui = over_ui or get_viewport().gui_get_hovered_control().mouse_filter == MOUSE_FILTER_STOP
	var hit := {}
	if not over_ui:
		var q := PhysicsRayQueryParameters3D.create(from, to, 3)
		hit = view.world.get_world_3d().direct_space_state.intersect_ray(q)
	var target: Interact = hit.collider if not hit.is_empty() and hit.collider is Interact else null
	var behind := false                     # the port is on the side of its device that faces away
	if mode == "walk" and pointing() and not over_ui and not target is Port:
		var p := _port_near(at, hit)
		if p:
			target = p
			behind = true
	# From a distance the whole panel is one thing you can use.
	if mode == "walk" and target and _on_panel(target):
		target = room.panel_body
	if mode == "panel" and target == room.panel_body:
		target = null
	_aim = target
	_aim_far = target != null and mode == "walk" and (behind or hit.position.distance_to(view.cam.global_position) > REACH)
	_ground = hit.position if mode == "walk" and pointing() and target == null and not hit.is_empty() and hit.normal.y > 0.7 and hit.position.y < 0.1 else null
	_mark_spot()
	if held:
		_update_hand(from, to, hit)
	_describe(at)


## Ports are small, and often on the side of a computer. A click close to one counts, also through
## its own device. The player then walks around to where the port can be seen.
func _port_near(at: Vector2, hit: Dictionary) -> Port:
	var best: Port = null
	var best_off := INF
	var eye := view.cam.global_position
	var scale_1m := size.y / 2 / tan(deg_to_rad(view.cam.fov) / 2)
	for p in all_ports():
		if p.in_panel or view.cam.is_position_behind(p.global_position):
			continue
		var far := eye.distance_to(p.global_position)
		var off := view.from_view(view.cam.unproject_position(p.global_position)).distance_to(at)
		if off > clampf(scale_1m / far * 0.11, 10.0, 40.0):
			continue
		if not hit.is_empty() and hit.position.distance_to(eye) < far - 0.7 and not _belongs(hit.collider, p):
			continue                        # something else is in front of it
		if best == null or off < best_off:
			best = p
			best_off = off
	return best


## A computer can stand in front of the wall socket its own cable goes to.
func _belongs(thing: Object, p: Port) -> bool:
	if not thing is Interact or not thing.data.has("dev"):
		return false
	var l := sim.link_at(p.dev, p.idx)
	return thing.data.dev == p.dev or (not l.is_empty() and thing.data.dev in [l.a, l.b])


## A square on the floor where a click walks to.
func _make_spot() -> void:
	_spot = Node3D.new()
	view.world.add_child(_spot)
	for s in [[Vector3(0, 0, 0.16), Vector3(0.36, 0.01, 0.03)], [Vector3(0, 0, -0.16), Vector3(0.36, 0.01, 0.03)], [Vector3(0.16, 0, 0), Vector3(0.03, 0.01, 0.3)], [Vector3(-0.16, 0, 0), Vector3(0.03, 0.01, 0.3)]]:
		Kit.box(_spot, s[1], s[0], Look.mat(Look.CYAN, "", 1.4), 0.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spot.visible = false


func _mark_spot() -> void:
	_spot.visible = _ground is Vector3 and not _dragging
	if _spot.visible:
		_spot.global_position = Vector3(_ground.x, 0.02, _ground.z)


func _on_panel(i: Interact) -> bool:
	return i.kind in ["bay", "power", "panel"] or (i is Port and i.in_panel) or (i.kind == "device" and sim.devices.has(i.data.dev) and sim.devices[i.data.dev].type in ["switch", "router", "box"])


func _update_hand(from: Vector3, to: Vector3, hit: Dictionary) -> void:
	for p in all_ports():
		if p == held:
			p.mark("hover")
		elif p.in_panel != held.in_panel or not sim.link_at(p.dev, p.idx).is_empty():
			p.mark("")
		else:
			var why := sim.can_link(held.dev, held.idx, p.dev, p.idx)
			p.mark(("hover" if p == _aim else "valid") if why == "" else "invalid")
	var end: Vector3
	var n := Vector3.BACK
	if _aim is Port and _aim != held:
		end = _aim.tip()
		n = _aim.normal()
	elif mode == "panel":
		var z := held.global_position.z + 0.16
		var dir := (to - from).normalized()
		end = from + dir * ((z - from.z) / dir.z) if absf(dir.z) > 0.01 else held.tip()
	elif pointing():                      # the plug follows the mouse
		end = from + (to - from).normalized() * 0.7
		n = -(to - from).normalized()
	else:
		end = view.cam.global_transform * Vector3(0.22, -0.24, -0.62)
		n = -view.cam.global_basis.z
		if not hit.is_empty() and hit.position.distance_to(from) < 0.7:
			end = hit.position
	_hand.span(held.tip(), held.normal(), end, n)


## Name tag and key prompts for whatever is under the crosshair or mouse.
func _describe(at: Vector2) -> void:
	var title := ""
	var sub := ""
	var keys := []
	if _aim is Port:
		var p: Port = _aim
		var d: Dictionary = sim.devices[p.dev]
		var l := sim.link_at(p.dev, p.idx)
		title = d.name if d.type in ["jack", "pc", "server", "ap", "box"] else "%s  %s%d" % [d.name, "P" if d.type == "router" else tr("port "), p.idx + 1]
		if d.type == "router" and d.ifaces[p.idx].ip != "":
			sub = d.ifaces[p.idx].ip
		if l.is_empty():
			if held and held != p:
				var why := sim.can_link(held.dev, held.idx, p.dev, p.idx)
				sub = tr("Fits here") if why == "" else Explain.wrong(why)[0]
				keys.append(["use", tr("Plug in")])
			elif held == p:
				sub = tr("This end of your cable")
			else:
				sub = sub if sub != "" else tr("Copper outlet, empty") if d.type == "jack" else tr("Network port, empty")
				keys.append(["use", tr("Start a cable")])
		else:
			var other: String = l.b if l.a == p.dev else l.a
			sub = tr("Cable to %s") % sim.devices[other].name
			if l.state == "loose":
				sub = tr("The plug is loose")
				keys.append(["use", tr("Push it in")])
			elif l.state == "broken" and Game.has_upgrade("tester"):
				sub += "  -  " + tr("BROKEN INSIDE")
			keys.append(["unplug", tr("Unplug")])
	elif _aim:
		match _aim.kind:
			"device":
				var d: Dictionary = sim.devices.get(_aim.data.dev, {})
				if not d.is_empty():
					title = d.name
					sub = _device_line(d)
					keys.append(["use", tr("Configure")])
					if d.type in ["switch", "router", "ap"]:
						keys.append(["unplug", tr("Take out")])
			"power":
				title = tr("Power button")
				sub = tr("On") if sim.devices[_aim.data.dev].power else tr("Off")
				keys.append(["use", tr("Press")])
			"bay":
				title = tr("Empty bay %d") % (_aim.data.bay + 1)
				sub = tr("Holds a switch or a router")
				if not bag.is_empty():
					keys.append(["use", tr("Mount gear")])
			"apspot":
				title = tr("Wi-Fi bracket")
				sub = tr("Holds an access point")
				if bag.any(func(x: Dictionary) -> bool: return x.type == "ap"):
					keys.append(["use", tr("Mount access point")])
			"panel":
				title = tr("Wall panel")
				sub = tr("Every socket in the room ends here")
				keys.append(["use", tr("Work on the panel")])
			"note":
				title = tr("Handwritten note")
				keys.append(["use", tr("Read")])
			"reel":
				title = tr("Cable reel")
				keys.append(["use", tr("Pick up")])
	if held and clicking() and title == "":
		title = tr("Cable")
		keys = [["unplug", tr("Drop the cable")]]
	hud.tag(title, sub, at, keys if clicking() else [])
	if held and keys.is_empty():
		keys = [["pause", tr("Drop the cable")]]
	hud.prompts([] if clicking() else keys)


func _device_line(d: Dictionary) -> String:
	var kind := tr({"pc": "Computer", "laptop": "Laptop", "server": "Server", "switch": "Switch", "router": "Router", "ap": "Access point", "box": "Unknown device"}[d.type])
	if not d.power:
		return kind + "  -  " + tr("switched off")
	if d.dead:
		return kind + "  -  " + tr("burnt out")
	if Game.has_upgrade("labels") and d.type in ["pc", "laptop", "server"]:
		var ip: String = sim.host_config(d.id).get("ip", "")
		return "%s  -  %s" % [kind, ip if ip != "" else tr("no address")]
	return kind


# ------------------------------------------------------------------ using things

func use(t: Interact) -> void:
	if t == null:
		return
	if t is Port:
		_use_port(t)
		return
	match t.kind:
		"panel": enter_panel()
		"bay": _mount_in_bay(t)
		"apspot": _mount_ap()
		"power": toggle_power(t.data.dev)
		"device": tablet.open("config", t.data.dev)
		"note":
			Sfx.play("note")
			open_menu(Cards.note.bind(self, t.data.text))
		"reel":
			if training:
				training.take_reel(t)


func _use_port(p: Port) -> void:
	var l := sim.link_at(p.dev, p.idx)
	if held and held != p:
		try_connect(p)
	elif held == p:
		return
	elif not l.is_empty():
		if l.state == "loose":
			l.state = "ok"
			Sfx.play("plug")
			Sfx.play("plug_thunk")
			hud.toast(tr("Click. The plug is back in."), "", "ok", 2.0)
			refresh()
		else:
			hud.toast(tr("A cable is already plugged in here."), tr("Pull it out with %s first.") % Explain.keys.unplug, "info", 3.0)
	elif training and not training.has_reel:
		hud.toast(tr("You need a cable first."), tr("Pick up the reel on the table."), "info", 3.0)
	else:
		held = p
		_hand = Cable.create(view.world, Look.CABLES[_hand_purpose(p)], 0)
		Sfx.play("pickup")


func _hand_purpose(p: Port) -> String:
	var d: Dictionary = sim.devices[p.dev]
	var t: String = d.get("serves", d.type) if d.type == "jack" else d.type
	return {"pc": "computer", "server": "server", "ap": "wifi", "box": "unknown"}.get(t, "uplink")


func drop_cable() -> void:
	if held == null:
		return
	held = null
	_hand.queue_free()
	_hand = null
	for p in all_ports():
		p.mark("")
	Sfx.play("unplug", 0.8)


func cable_price(a: Port, b: Port) -> int:
	var c := Game.price("cable")
	if f.has("endless"):
		c += int(ceil(a.global_position.distance_to(b.global_position))) * int(Game.balance.endless_cable_per_metre)
	return c


## Plugs the cable in hand into `p`. Returns true when the connection was made.
func try_connect(p: Port) -> bool:
	var a := held
	var why := sim.can_link(a.dev, a.idx, p.dev, p.idx)
	if why == "" and a.in_panel != p.in_panel:
		why = "port_taken"
	if why != "":
		var words := Explain.wrong(why)
		if why in ["port_taken", "same_device"]:
			Sfx.play("error")
		else:
			mistakes += 1
			Sfx.play("buzz")
			Sfx.play("spark")
			Cable.sparks(view.world, p.tip() + p.normal() * 0.05)
			view.flash(Look.RED)
			_shake = 0.25
			if mentor:
				mentor.slip()
		drop_cable()
		hud.toast(words[0], words[1], "error")
		return false
	var cost := cable_price(a, p)
	if money < cost:
		drop_cable()
		Sfx.play("error")
		hud.toast(tr("Not enough credits for a cable."), tr("Return gear you are not using in the Shop."), "error")
		return false
	money -= cost
	var l := sim.add_link(a.dev, a.idx, p.dev, p.idx)
	l.cost = cost
	drop_cable()
	Sfx.play("plug", 1.0, 0.05)
	Sfx.play("plug_thunk")
	refresh()
	return true


func remove(t: Interact) -> void:
	if t == null or held:
		return
	if t is Port:
		unplug(t.dev, t.idx)
	elif t.kind == "device":
		take_out(t.data.dev)


func unplug(dev: String, i: int) -> void:
	var l := sim.link_at(dev, i)
	if l.is_empty():
		return
	money += int(l.get("cost", Game.price("cable")))
	sim.remove_link(l.id)
	Sfx.play("unplug")
	refresh()
	if phase == "listener" and sim.link_at(f.listener, 0).is_empty():
		_win()


func toggle_power(dev: String) -> void:
	var d: Dictionary = sim.devices[dev]
	Sfx.play("power")
	if d.dead:
		hud.toast(tr("%s does not react. It smells burnt.") % d.name, tr("Unplug its cables, take it out, and return it in the Shop."), "warn")
		return
	d.power = not d.power
	hud.toast(tr("%s is on.") % d.name if d.power else tr("%s is off.") % d.name, "", "info", 2.0)
	refresh()


# ------------------------------------------------------------------ gear

func buy(type: String) -> bool:
	var cost := Game.price(type)
	if money < cost:
		Sfx.play("error")
		hud.toast(tr("Not enough credits."), tr("Return gear you are not using."), "error")
		return false
	money -= cost
	bag.append({"type": type, "dead": false})
	Sfx.play("pay")
	refresh()
	return true


## Unused gear is refunded in full, burnt out gear too (it is under warranty).
func sell(i: int) -> void:
	money += Game.price(bag[i].type)
	bag.remove_at(i)
	Sfx.play("pay", 0.85)
	refresh()


func _mount_in_bay(b: Interact) -> void:
	var fits := bag.filter(func(x: Dictionary) -> bool: return x.type != "ap" and not x.dead)
	if fits.is_empty():
		Sfx.play("error")
		if bag.any(func(x: Dictionary) -> bool: return x.dead):
			hud.toast(tr("That one is burnt out."), tr("Return it in the Shop and buy a new one."), "warn")
		else:
			hud.toast(tr("Nothing to mount."), tr("Buy a switch or a router in the Shop on your computer."), "info")
		return
	var types := {}
	for x in fits:
		types[x.type] = true
	if types.size() == 1:
		mount(fits[0].type, b.data.bay)
	else:
		var at := get_viewport().get_mouse_position() if mode == "panel" else size / 2
		open_menu(Cards.choose_gear.bind(self, types.keys(), b.data.bay, at))


## Puts a bought device into a bay (or on the bracket) and adds it to the network.
func mount(type: String, bay := -1) -> String:
	for i in bag.size():
		if bag[i].type == type and not bag[i].dead:
			bag.remove_at(i)
			break
	var n := 1
	while sim.devices.has("%s%d" % [type, n]):
		n += 1
	var id := "%s%d" % [type, n]
	sim.add_device(id, type, "%s-%d" % [{"switch": "SWITCH", "router": "ROUTER", "ap": "WI-FI"}[type], n])
	if bay >= 0:
		f.bays[bay] = id
	else:
		room.ap_spot.collision_layer = 0
	_make_view(id)
	Sfx.play("mount")
	refresh()
	return id


func _mount_ap() -> void:
	if bag.any(func(x: Dictionary) -> bool: return x.type == "ap"):
		mount("ap")
		hud.toast(tr("Access point mounted."), tr("Cable it to the socket beside it, then set its name and password."), "ok")
	else:
		Sfx.play("error")
		hud.toast(tr("The bracket is empty."), tr("Buy an access point in the Shop."), "info")


func take_out(id: String) -> void:
	if not sim.devices.has(id):
		return
	var d: Dictionary = sim.devices[id]
	if d.type == "box":
		hud.toast(tr("It is bolted in from behind."), tr("You can still pull its cable."), "warn")
		return
	if not d.type in ["switch", "router", "ap"]:
		return
	for l in sim.links:
		if l.a == id or l.b == id:
			Sfx.play("error")
			hud.toast(tr("%s still has cables in it.") % d.name, tr("Unplug them first."), "warn", 3.0)
			return
	bag.append({"type": d.type, "dead": d.dead})
	sim.remove_device(id)
	views[id].queue_free()
	views.erase(id)
	for b in f.bays.keys():
		if f.bays[b] == id:
			f.bays.erase(b)
			_bay_solid(b, true)
	if d.type == "ap":
		room.ap_spot.collision_layer = 2
	Sfx.play("unmount")
	refresh()


# ------------------------------------------------------------------ testing the network

## Sends a ping and rides along. Used by the TEST buttons.
func test_and_ride(src: String, target: String, service := "") -> void:
	if mode == "ride" or phase == "done":
		return
	drop_cable()
	tablet.close()
	var res := sim.ping(src, target, service)
	if not res.ok:
		last_result = res
	var asks: bool = not res.ok and mentor != null and mentor.will_ask(res)
	var before := mode
	_set_mode("ride")
	hud.ride(tr("SENDING"), tr("%s sends a message to %s.") % [sim.devices[src].name, target])
	var start: Vector3 = views[src].global_position + views[src].global_basis * Vector3(0, 0.35, 0.3)
	ride.set_meta("res", res)
	ride.start(res, path_of, start)
	await ride.finished
	if not is_inside_tree():
		return
	if res.ok:
		hud.ride(tr("ANSWER RECEIVED"), tr("%s got its answer. The path works both ways.") % sim.devices[src].name, Look.GREEN)
		Sfx.play("good")
	else:
		var why := Explain.fail(sim, res)
		if asks:                         # Dot asks about it in a moment, so do not name the cause
			why = {"title": tr("IT STOPPED"), "what": tr("The message got as far as %s.") % sim.devices[res.at].name}
		hud.ride(why.title, why.what, Look.RED)
		Sfx.play("fail")
		Cable.sparks(view.world, ride.here(), true, Look.RED)
		view.flash(Look.RED, 0.5)
	await get_tree().create_timer(0.9 if not Game.testing else 0.05).timeout
	if not is_inside_tree():
		return
	ride.done()
	hud.ride("", "")
	_set_mode(before)
	if not res.ok:
		if asks:
			mentor.ask_about(res)
		else:
			open_menu(Cards.failed.bind(self, res))
	got_result(res)


func path_of(step: Dictionary) -> PackedVector3Array:
	if step.link == 0:                  # through the air
		var a := _air_point(step.from)
		var b := _air_point(step.to)
		var pts := PackedVector3Array()
		for i in 13:
			var t := i / 12.0
			pts.append(a.lerp(b, t) + Vector3(0, sin(t * PI) * 0.35, 0))
		return pts
	var c: Cable = cables[step.link]
	var l: Dictionary = sim.links.filter(func(x: Dictionary) -> bool: return x.id == step.link)[0]
	var out := c.points.duplicate()
	if l.a != step.from:
		out.reverse()
	return out


func _air_point(id: String) -> Vector3:
	return views[id].global_position + Vector3(0, 0.28 if sim.devices[id].type == "laptop" else 0.1, 0)


func _on_hop(_t: String, leg: String, i: int) -> void:
	Sfx.play("hop" if leg != "reply" else "hop_reply", 1.0 + 0.04 * i)
	var res := ride_result()
	if i < res.steps.size():
		var titles := {"request": tr("REQUEST"), "reply": tr("ANSWER"), "dns": tr("ASKING FOR THE NAME")}
		hud.ride(titles[leg], Explain.hop(sim, res.steps[i]), PacketRide.COLORS[leg])


func ride_result() -> Dictionary:
	return ride.get_meta("res", {"steps": []})


## Marks requests as answered. Also called by the terminal, which skips the ride.
func got_result(res: Dictionary) -> void:
	last_result = res
	var new_one := false
	if res.ok:
		for i in f.goals.size():
			var g: Dictionary = f.goals[i]
			if g.src != res.src or goals_ok[i]:
				continue
			var same: bool = g.target == res.target or g.target == res.ip
			if same and (g.service == res.service or (g.service in ["file", ""] and _service_fine(res, g.service))):
				goals_ok[i] = true
				new_one = true
				hud.toast(tr("Working: %s") % g.text, "", "ok", 2.5)
	refresh()
	if res.ok:
		_advance()
		if mentor and new_one and phase in ["build", "fix"] and goals_ok.has(false) and goals_ok.has(true):
			mentor.narrator.worked()


func _service_fine(res: Dictionary, service: String) -> bool:
	return service == "" or sim.devices[res.dst].services.get(service, false)


func _advance() -> void:
	if phase in ["done", "listener"] or goals_ok.has(false) or (training and not training.ready_to_finish()):
		return
	# Something the player changed later may have broken an earlier request.
	for i in f.goals.size():
		var g: Dictionary = f.goals[i]
		if not sim.ping(g.src, g.target, g.service).ok:
			goals_ok[i] = false
			hud.toast(tr("It stopped working again: %s") % g.text, tr("Test it to see why."), "warn")
			refresh()
			return
	if phase == "build" and f.fault_count > 0:
		_break_something()
	elif f.has("listener"):
		_listener()
	else:
		_win()


func _break_something() -> void:
	broken = Faults.inject(sim, f, f.fault_count, rng)
	if broken.is_empty():
		_win()
		return
	phase = "fix"
	if f.has("endless"):
		patience = patience_full
	var who := ""
	for i in f.goals.size():
		var g: Dictionary = f.goals[i]
		if not sim.ping(g.src, g.target, g.service).ok:
			goals_ok[i] = false
			if who == "":
				who = sim.devices[g.src].name
	await get_tree().create_timer(0.8 if not Game.testing else 0.05).timeout
	await _quiet()
	if not is_inside_tree():
		return
	room.flicker()
	_shake = 0.5
	Sfx.play("glitch")
	Sfx.play("ticket")
	_music()
	refresh()
	if not Game.testing:
		var line: Array = f.talk.get("broke", ["client", Faults.COMPLAINTS[rng.randi() % Faults.COMPLAINTS.size()]])
		open_menu(Cards.complaint.bind(self, line[0], line[1], who))


## Waits until no card is open, so the story never lands on top of something the player is reading.
func _quiet() -> void:
	while is_inside_tree() and (menus > 0 or mode == "ride") and not Game.testing:
		await get_tree().process_frame


func _listener() -> void:
	phase = "listener"
	refresh()
	Sfx.play("glitch", 0.7)
	if not Game.testing:
		await _quiet()
		if not is_inside_tree():
			return
		await open_menu(Cards.reveal.bind(self))
	if sim.link_at(f.listener, 0).is_empty():
		_win()


func _run_patience(d: float) -> void:
	patience -= d
	var most: int = Game.balance.endless.complaints_max
	if patience <= 0.0:
		Game.run.complaints = int(Game.run.complaints) + 1
		Game.save_game()
		patience = patience_full * 0.6
		Sfx.play("ticket", 0.7)
		view.flash(Look.RED, 0.6)
		if int(Game.run.complaints) >= most:
			hud.patience(0.0, most, most)
			_lose()
			return
		hud.toast(tr("The client filed a complaint."), tr("%d more and your run is over.") % (most - int(Game.run.complaints)), "error", 6.0)
	hud.patience(patience / patience_full, int(Game.run.complaints), most)


# ------------------------------------------------------------------ going back

## Everything the player can change on this floor. Time, mistakes and used answers are not part of it,
## so going back never earns a star.
func take_snapshot() -> Dictionary:
	return {"sim": sim.snapshot(), "bag": bag.duplicate(true), "money": money, "goals": goals_ok.duplicate(),
		"bays": f.bays.duplicate(), "phase": phase, "last": last_result.duplicate(true), "broken": broken.duplicate(true)}


func go_back_to(s: Dictionary) -> void:
	player.stop()
	drop_cable()
	tablet.close()
	sim.restore(s.sim)
	bag = s.bag.duplicate(true)
	money = s.money
	goals_ok = s.goals.duplicate()
	f.bays = s.bays.duplicate()
	last_result = s.last.duplicate(true)
	broken = s.broken.duplicate(true)
	var other: bool = phase != s.phase
	phase = s.phase
	# Gear may sit in another bay now, so all of it is put up again.
	for id in views.keys():
		if views[id].type in ["switch", "router", "ap", "box"] or not sim.devices.has(id):
			view.world.remove_child(views[id])
			views[id].queue_free()
			views.erase(id)
	for b in room.bays.size():
		_bay_solid(b, true)
	if room.ap_spot:
		room.ap_spot.collision_layer = 0 if sim.devices.has("ap1") else 2
	for id in sim.devices:
		_make_view(id)
	for c in cables.values():
		c.set_meta("state", "")
	_aim = null
	if other:
		_music()
	Sfx.play("glitch", 1.3)
	view.flash(Look.CYAN, 0.4)
	refresh()


# ------------------------------------------------------------------ hints

## Whoever explains things on this floor.
func guide() -> Pointer:
	return training if training else mentor


func use_hint() -> void:
	if phase == "done" or mode == "ride" or menus > 0:
		return
	if training:                          # the coach already shows the next step
		return
	mentor.more()


## `hints` counts full answers. Clues are free, and so is everything on the easy floors.
func few_hints() -> bool:
	return hints <= (1 if Game.has_upgrade("mentor") else 0)


func slips_allowed() -> int:
	return int(Game.balance.wrong_connections_allowed[int(f.level)])


func star_count() -> int:
	return 1 + (1 if mistakes <= slips_allowed() else 0) + (1 if few_hints() else 0)


# ------------------------------------------------------------------ the end of a floor

func _win() -> void:
	if phase == "done":
		return
	phase = "done"
	if training:                         # the training refunds gear that was bought by mistake
		while not bag.is_empty():
			money += Game.price(bag.pop_back().type)
	for i in goals_ok.size():
		goals_ok[i] = true
	tablet.close()
	drop_cable()
	if mode == "panel":
		_set_mode("walk")
	refresh()
	Sfx.music("")
	# Lights come on one after the other.
	for i in room.lamps.size():
		await get_tree().create_timer(0.32 if not Game.testing else 0.01).timeout
		if not is_inside_tree():
			return
		room.set_lamp(i, 1.0)
		Sfx.play("lights", 0.9 + i * 0.15)
	Sfx.play("win")
	await get_tree().create_timer(1.1 if not Game.testing else 0.01).timeout
	if not is_inside_tree():
		return
	if not Game.testing:
		_enter_menu()
		await _call("end")
		if not is_inside_tree():
			return
		_leave_menu()
	var n := star_count()
	var res := {}
	if f.has("endless"):
		var e: Dictionary = Game.balance.endless
		var pay := int(e.pay_base) + int(e.pay_per_floor) * (int(f.id) - 6) + int(e.star) * n
		res = {"pay": pay, "record": int(f.id) > int(Game.progress.best_floor), "first": true}
		Game.run.money = money + pay
		Game.run.score = int(Game.run.score) + int(e.score_per_floor) + int(e.score_per_star) * n
		Game.run.floor = int(f.id) + 1
		Game.progress.best_floor = maxi(int(Game.progress.best_floor), int(f.id))
		Game.progress.best_score = maxi(int(Game.progress.best_score), int(Game.run.score))
		Game.save_game()
	else:
		res = Game.finish_floor(f.id, n, seconds, money, f.clue)
	mode = "over"
	hud.mode("over")
	_enter_menu()
	Cards.results(self, n, res)


func _lose() -> void:
	phase = "done"
	mode = "over"
	tablet.close()
	hud.mode("over")
	room.set_mood(0.1)
	Sfx.play("fail", 0.8)
	Sfx.music("")
	_enter_menu()
	Cards.run_over(self, Game.run.duplicate())
	Game.run = {}
	Game.save_game()
