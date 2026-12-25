extends Node
## Plays with real key and mouse events, through every menu, without calling game functions.
## args: test input <part>    parts: training, mistakes, skip, config, endless, story, fits, floor1 ... floor5, lazy1 ... lazy5
## training, floor1, floor3 and floor5 are played with the mouse alone (keys only to type addresses),
## mistakes, config, floor2 and floor4 with the keyboard and a captured mouse.

var bad := 0
var at := Vector2(640, 360)
var part := ""
var mask := 0                          # mouse buttons that are down


func _ready() -> void:
	part = OS.get_cmdline_user_args()[2]
	Game.settings.mouse = 1 if part in ["mistakes", "config", "floor2", "floor4"] else 0
	for pair in OS.get_environment("PW_SET").split(",", false):   # PW_SET="text_size=3,reduced_motion=1"
		Game.settings[pair.get_slice("=", 0)] = pair.get_slice("=", 1).to_int()
	Game.apply_settings()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	Game.testing = false                  # the real game flow, but still the test save file
	process_mode = PROCESS_MODE_ALWAYS
	var big := OS.get_environment("PW_SIZE").split("x", false)    # PW_SIZE=1920x1080, for parts that start on a floor
	get_tree().root.size = Vector2i(1280, 720) if big.size() < 2 else Vector2i(int(big[0]), int(big[1]))   # the headless window starts at 64x64
	Engine.time_scale = 4.0
	get_tree().create_timer(100.0 if part.begins_with("floor") else 54.0, true, false, true).timeout.connect(func() -> void:
		print("INPUT %s: TIMEOUT" % part)
		get_tree().quit(1))
	await wait(0.2)
	get_tree().current_scene = null       # so changing scenes does not remove this test
	await wait(0.1)
	if part.begins_with("floor"):
		await floor_with_dot(part.substr(5).to_int())
	elif part.begins_with("lazy"):
		await lazy(part.substr(4).to_int())
	else:
		await call(part)
	print("INPUT %s: %s" % [part, "OK" if bad == 0 else "%d PROBLEMS" % bad])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	get_tree().quit(1 if bad else 0)


func expect(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		bad += 1


func wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout


func until(c: Callable, t := 8.0) -> bool:
	var left := t
	while left > 0.0:
		if c.call():
			return true
		await get_tree().process_frame
		left -= get_process_delta_time()
	return false


func scene() -> Node:
	return get_tree().current_scene


# ------------------------------------------------------------------ hands

func press(k: int, down: bool, letter := 0) -> void:
	var e := InputEventKey.new()
	e.keycode = k as Key
	e.physical_keycode = k as Key
	e.unicode = letter
	e.pressed = down
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


func key(k: int, letter := 0) -> void:
	await press(k, true, letter)
	await press(k, false)


func write(s: String) -> void:
	for c in s:
		await key(c.to_upper().unicode_at(0), c.unicode_at(0))


func move(to: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = to
	e.global_position = to
	e.relative = to - at
	e.button_mask = mask
	at = to
	if in_level():
		scene().test_mouse = to
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().process_frame


func button(down: bool, which := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.global_position = at
	e.button_index = which
	mask = (1 << (which - 1)) if down else 0
	e.button_mask = mask
	e.pressed = down
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


func click(to: Vector2) -> void:
	await move(to)
	await button(true)
	await button(false)


func find(text: String) -> BaseButton:
	var all := get_tree().root.find_children("*", "BaseButton", true, false)
	all.reverse()
	for b in all:
		if b.is_visible_in_tree() and b.text == text and not b.is_queued_for_deletion():
			return b
	return null


## Clicks a button by its text, the way a player does: at its place on the screen.
func tap(text: String, t := 8.0) -> bool:
	var ok := await until(func() -> bool: return find(text) != null, t)
	if not ok:
		expect(false, "button %s is on screen" % text)
		return false
	await wait(0.35)
	if OS.has_environment("PW_DEBUG"):
		print("tap ", text, " window ", get_tree().root.size, " view ", get_tree().root.get_visible_rect(), " final ", get_tree().root.get_final_transform(), " at ", find(text).get_global_rect(), " hovered ", get_viewport().gui_get_hovered_control())
	var b := find(text)
	if b == null:
		expect(false, "button %s stayed on screen" % text)
		return false
	await click(b.get_global_transform_with_canvas() * (b.size / 2))
	if OS.has_environment("PW_DEBUG"):
		print("  now over ", get_viewport().gui_get_hovered_control(), " mouse ", get_viewport().get_mouse_position())
	return true


# ------------------------------------------------------------------ legs

## Turns the head with mouse motion until the crosshair sits on `p`.
func look_at_point(p: Vector3) -> void:
	var pl: Player = scene().player
	var to := p - (pl.global_position + Vector3(0, Player.EYE, 0))
	var yaw := atan2(-to.x, -to.z)
	var pitch := atan2(to.y, Vector2(to.x, to.z).length())
	var k: float = 0.0022 * Game.settings.sensitivity
	var e := InputEventMouseMotion.new()
	e.position = at
	e.relative = Vector2(-wrapf(yaw - pl.yaw, -PI, PI) / k, -(pitch - pl.pitch) / k)
	Input.parse_input_event(e)
	for i in 3:
		await get_tree().process_frame


func walk_to(p: Vector3, near: float, t := 6.0) -> void:
	await press(KEY_W, true)
	var ok := await until(func() -> bool:
		look_at_point(p)
		var g: Vector3 = scene().player.global_position
		return Vector2(p.x - g.x, p.z - g.z).length() < near, t)
	await press(KEY_W, false)
	await wait(0.5)                       # the player slides to a stop before aiming
	if not ok:
		expect(false, "walked to %s, stuck at %s" % [p, scene().player.global_position])


func on_screen(p: Port) -> Vector2:
	var lv := scene()
	return lv.view.from_view(lv.view.cam.unproject_position(p.global_position))


func drag(a: Port, b: Port) -> void:
	await move(on_screen(a))
	await button(true)
	await move(on_screen(a).lerp(on_screen(b), 0.5))
	await move(on_screen(b))
	await button(false)


## Holds the right button and drags until `p` is in view, then moves the mouse onto it.
func point_at(p: Vector3) -> void:
	var lv := scene()
	var free := Rect2(60, 130, lv.size.x - 200, lv.size.y - 300)      # clear of the card, the bar and the task list
	for i in 9:                                # the first ones may be lost while the camera still glides
		var s: Vector2 = lv.view.from_view(lv.view.cam.unproject_position(p))
		if not lv.view.cam.is_position_behind(p) and free.has_point(s):
			await move(s)
			await wait(0.1)
			return
		await move(Vector2(lv.size.x / 2, 300))
		await button(true, MOUSE_BUTTON_RIGHT)
		await move(at + Vector2(15, 0))
		var pl: Player = lv.player
		var to := p - (pl.global_position + Vector3(0, Player.EYE, 0))
		var k: float = 0.0022 * Game.settings.sensitivity
		var turn := Vector2(-wrapf(atan2(-to.x, -to.z) - pl.yaw, -PI, PI) / k, -(atan2(to.y, Vector2(to.x, to.z).length()) - pl.pitch) / k)
		await move(at + turn)
		await button(false, MOUSE_BUTTON_RIGHT)
		await wait(0.2)
	expect(false, "can turn to %s from %s, yaw %.2f pitch %.2f, mode %s, menus %d, tablet %s, travelling %s" % [p, lv.player.global_position, lv.player.yaw, lv.player.pitch, lv.mode, lv.menus, lv.tablet.is_open, lv.player.travelling()])


## Skips a phone call if there is one.
func hang_up() -> void:
	await until(func() -> bool: return find("SKIP CALL") != null or find("NEXT") != null, 3.0)
	if find("SKIP CALL"):
		await tap("SKIP CALL")
	for i in 2:                           # the first press shows the whole line, the second ends the call
		if find("NEXT") and find("NEXT").get_viewport() and not find("SKIP CALL"):
			await tap("NEXT")
	await wait(0.3)


func take_job() -> void:
	await until(func() -> bool: return find("SKIP CALL") != null or find("NEXT") != null or find("TAKE THE JOB") != null)
	if find("TAKE THE JOB") == null:
		await hang_up()
	await tap("TAKE THE JOB")


## Keeps Dot from asking, for parts that test something else.
func know_everything() -> void:
	for k in Lessons.IDEAS:
		Game.progress.ideas[k] = "known"


## Answers the question at the bottom of the screen: wrong first, then right. By mouse, or with the
## number keys when the mouse turns the head. Returns false when there is no question.
func answer(lv: Node, name := "") -> bool:
	var sub: Subtitle = lv.subtitle
	if sub.question.is_empty() or not sub.visible:
		return false
	await wait(0.3)
	if name != "":
		await shot(name + "_asked")
	for right in [false, true]:
		var i := 0
		for b in sub._options.get_children():
			i += 1
			if b.get_meta("right") == right and not b.disabled:
				if lv.clicking():
					await click(center(b))
				else:
					await key(KEY_0 + i)
				break
		await wait(0.25)
		if not right and not sub._reply.visible:
			expect(false, "a wrong answer gets its reason: %s" % sub.question.get("ask", "gone"))
		if name != "":
			await shot(name + ("_right" if right else "_wrong"))
	if not sub.question.is_empty():
		expect(false, "the question takes an answer: %s" % sub.question.ask)
		sub.cancel()
	return true


func in_level() -> bool:
	return scene() != null and scene().has_method("test_and_ride")


## Plays the training like somebody who knows nothing: only does what the coach shows on screen.
func follow(lv: Node) -> void:
	var tr_node: Training = lv.training
	var last := ""
	var same := 0
	var pranks := {}
	if part != "mistakes":
		for k in ["pull", "wrong", "switch", "strip", "off"]:
			pranks[k] = true
	for round_nr in 130:
		if lv.phase == "done":
			return
		if lv.mode == "ride":
			await wait(0.3)
			await key(KEY_ESCAPE)
			await wait(1.2)
			continue
		if lv.menus > 0:
			if find("ROUTER") != null:
				await shot("choose")
				print("       (mounts the %s)" % ("router" if pranks.has("mount") else "switch by mistake"))
				await tap("ROUTER" if pranks.has("mount") else "SWITCH")
				pranks.mount = true
				await wait(0.4)
				continue
			if find("SHOW ME") == null:
				await wait(0.3)
				if find("SHOW ME") == null:
					expect(false, "an unexpected card is open: " + last)
					return
			await shot("lesson%d" % tr_node._lesson)
			await tap("SHOW ME")
			await wait(0.4)
			continue
		var g: Dictionary = tr_node.coach.guide
		if g.is_empty():
			await wait(0.2)
			continue
		var line := "%d %s %s %s" % [tr_node._best + 1, g.do, g.get("value", ""), g.get("label", "")]
		if line == last:
			same += 1
			if same > 5:
				expect(false, "stuck at: %s (mode %s, aiming at %s, me %s)" % [line, lv.mode, lv._aim, lv.player.global_position])
				return
		else:
			print("       coach: ", line)
			same = 0
			await wait(0.5)
			await shot("t%02d_%s" % [round_nr, lv.mode])
		last = line
		# Mistakes a beginner makes. The coach has to lead back every time.
		if tr_node._best == 6 and not pranks.has("pull"):
			pranks.pull = true
			var l: Dictionary = tr_node._link("j_pc1", "switch1")
			print("       (pulls the PC-1 cable out again)")
			await move(on_screen(lv.port_of(l.a, l.ap)))
			await key(KEY_Q)
			await wait(0.3)
			expect(tr_node._at == 5, "the coach goes back to the pulled cable")
			continue
		if tr_node._best == 11 and g.has("from") and not pranks.has("wrong"):
			pranks.wrong = true
			print("       (plugs the server into P1 instead of P2)")
			await drag(lv.port_of("j_server1", 1), lv.port_of("router1", 0))
			await wait(0.3)
			expect(tr_node.coach.guide.label == "WRONG PORT", "the coach notices the wrong port")
			await shot("wrong_port")
			continue
		if tr_node._best == 7 and lv.mode == "panel" and not lv.tablet.is_open and not pranks.has("strip"):
			pranks.strip = true
			print("       (takes SWITCH-1 out, unplugs the server and PC-1, changes PC-1's settings)")
			for id in ["j_pc1", "j_pc2"]:
				lv.unplug(id, 1)
			lv.take_out("switch1")
			lv.unplug("server1", 0)
			lv.unplug("pc1", 0)
			lv.sim.devices.pc1.ifaces[0].ip = "10.0.0.7"
			lv.sim.devices.pc2.gw = ""
			lv.sim.devices.server1.ifaces[0].mask = "255.0.0.0"
			lv.sim.devices.pc2.dhcp = true
			lv.refresh()
			await wait(0.3)
			continue
		if tr_node._best == 15 and lv.tablet.is_open and not pranks.has("off"):
			pranks.off = true
			print("       (switches the router off)")
			lv.toggle_power("router1")
			await wait(0.3)
			continue
		if tr_node._best == 9 and lv.tablet.app == "shop" and not pranks.has("switch"):
			pranks.switch = true
			print("       (buys a switch by mistake)")
			var b: Control = lv.tablet.spots["buy:switch"]
			await click(b.get_global_rect().get_center())
			await wait(0.3)
			continue
		await obey(lv, g)
		await wait(0.25)
	expect(false, "training takes too many rounds")


func obey(lv: Node, g: Dictionary) -> void:
	var first: String = g.get("keys", [""])[0] if not g.get("keys", []).is_empty() else ""
	var code: int = Game.ACTIONS.get(first, 0)
	if g.get("ui") is Control and first != "tablet":
		if g.get("label", "") == "TYPE IT":
			await write(g.value)
			if g.do.contains("press Enter"):
				await key(KEY_ENTER)
		else:
			await wait(0.2)
			if is_instance_valid(g.ui):       # a page can be drawn again in the meantime
				await click(g.ui.get_global_rect().get_center())
	elif g.get("from") is Vector3:
		await move(lv.view.from_view(lv.view.cam.unproject_position(g.from)))
		await button(true)
		await wait(0.1)
		await move(lv.view.from_view(lv.view.cam.unproject_position(g.at)))
		await button(false)
	elif g.get("at") is Vector3 and lv.mode == "walk" and lv.pointing():
		await point_at(g.at)
		await shot("look_at_it")
		await button(true, MOUSE_BUTTON_RIGHT if first == "unplug" else MOUSE_BUTTON_LEFT)
		await button(false, MOUSE_BUTTON_RIGHT if first == "unplug" else MOUSE_BUTTON_LEFT)
		await until(func() -> bool: return not lv.player.travelling(), 6.0)
		await wait(0.6)
	elif g.get("at") is Vector3 and lv.mode == "walk":
		await look_at_point(g.at)
		await wait(0.2)
		await shot("look_at_it")
		await walk_to(g.get("walk", g.at), 0.5 if g.has("walk") else (0.4 if first == "forward" else 1.5), 5.0)
		if first != "forward" and lv.mode == "walk":
			await look_at_point(g.at)
			await wait(0.1)
			await key(code)
			await wait(0.6)
	elif g.get("at") is Vector3:
		await move(lv.view.from_view(lv.view.cam.unproject_position(g.at)))
		if first == "MOUSE":
			await button(true)
			await button(false)
		else:
			await key(code)
	elif code != 0:
		await key(code)
		await wait(0.4)


func shot(name: String) -> void:
	var folder := OS.get_environment("PW_SHOTS")
	if folder == "" or DisplayServer.get_name() == "headless":
		return
	if DisplayServer.window_can_draw():
		await RenderingServer.frame_post_draw
	else:
		RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, name])


# ------------------------------------------------------------------ parts

## A whole floor, played by somebody who knows nothing: answers every question wrong first, asks
## for help until nothing is left, gives up, and then does only what Dot teaches.
func floor_with_dot(id: int) -> void:
	Game.progress.story_seen = true
	Game.settings.reduced_motion = true
	for i in id:
		Game.progress.floors[str(i)] = {"stars": 3, "time": 60}
	Game.play_floor(id)
	expect(await until(in_level), "floor %d loads" % id)
	await wait(0.5)
	await shot("f%d_call" % id)
	for i in 8:
		if find("NEXT"):
			await tap("NEXT")
	await wait(0.4)
	await shot("f%d_order" % id)
	await tap("TAKE THE JOB")
	await wait(0.5)
	var lv := scene()
	var last := ""
	var same := 0
	var asked := 0
	var taught := 0
	var slept := 0
	var lines := {}
	for round_nr in 480:
		if lv.phase == "done":
			break
		lines[lv.subtitle.last_line] = true
		if await answer(lv, "f%d_q%d" % [id, asked + 1]):
			asked += 1
			continue
		if lv.mode == "ride":
			await wait(0.2)
			await key(KEY_ESCAPE)
			await wait(1.4)
			continue
		if lv.menus > 0:
			await wait(0.3)
			if true:
				var known := ["FIND IT", "PULL THE PLUG", "GOT IT", "SWITCH", "ROUTER", "TEACH ME STEP BY STEP", "START"].filter(func(t: String) -> bool: return find(t) != null)
				if not known.is_empty() and known[0] in ["TEACH ME STEP BY STEP", "START"]:
					taught += 1
				await shot("f%d_card%d" % [id, round_nr])
				if known.is_empty():
					expect(false, "an unexpected card is open after: %s, buttons: %s" % [last, get_tree().root.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b.is_visible_in_tree()).map(func(b: Node) -> String: return b.text)])
					return
				if known[0] == "SWITCH":          # which box to mount
					known[0] = "ROUTER" if lv.mentor._step.get("type", "") == "router" else "SWITCH"
				await tap(known[0])
			await wait(0.3)
			continue
		var typing := get_viewport().gui_get_focus_owner() is LineEdit
		if typing and lv.mentor.rung < 3:         # Dot frees the keys when the value is right
			slept += 1
			if slept > 40:
				expect(false, "the text field keeps the keyboard after: " + last)
				return
			await wait(0.2)
			continue
		if lv.mentor.rung < 3 and not lv.mentor._step.is_empty() and not typing:
			await wait(0.9)                       # time for a question
			var n: Narrator = lv.mentor.narrator
			if lv.mentor.rung == 0 and (n._want_after or n.wants(Lessons.idea(lv.sim, lv.mentor._step), lv.mentor._step.get("seen", false))):
				await until(func() -> bool: return not lv.subtitle.question.is_empty(), 4.0)
			if not lv.subtitle.question.is_empty():
				continue
			if lv.menus > 0 or lv.mode == "ride":
				continue
			var before: int = lv.mentor.rung
			if round_nr % 4 == 0:
				await shot("f%d_%03d_rung%d" % [id, round_nr, before])
			if lv.pointing():
				var c: Coach = lv.mentor.coach
				await click(center(lv.hud._hint_button if not c.visible else (c._help if c._help.visible else c._flag)))
			else:
				await key(KEY_H)
			slept = 0
			continue
		var g: Dictionary = lv.mentor.coach.guide
		if g.is_empty():
			slept += 1
			if slept > 40:
				expect(false, "Dot is silent after: " + last)
				return
			await wait(0.2)
			continue
		var line := "%s %s %s" % [g.do, g.get("value", ""), g.get("label", "")]
		same = same + 1 if line == last else 0
		if same > 5:
			expect(false, "stuck at: %s (mode %s, aiming at %s, me %s)" % [line, lv.mode, lv._aim, lv.player.global_position])
			await shot("f%d_stuck" % id)
			return
		if same == 0:
			print("       dot: ", line)
		last = line
		await obey(lv, g)
		await wait(0.2)
	expect(lv.phase == "done", "Dot leads to the end of floor %d" % id)
	print("       %d questions, %d full answers, %d wrong connections, real time %d s" % [asked, lv.hints, lv.mistakes, Time.get_ticks_msec() / 1000])
	expect(taught >= 6, "Dot taught the steps: %d cards" % taught)
	expect(asked >= 3 and asked <= Narrator.MOST, "Dot asks three to five things: %d" % asked)
	expect(lines.size() >= 5, "Dot talks along the way: %d lines" % lines.size())
	if id in [1, 4]:
		for l in lines:
			print("       says: ", l)
	expect((lv.hints == 0) == (id <= 2), "full answers are free only on the easy floors")
	expect(Game.progress.ideas.values().has("shaky"), "ideas that took two tries are remembered")
	await wait(0.6)
	await shot("f%d_end" % id)
	await hang_up()
	expect(await until(func() -> bool: return find("CONTINUE") != null, 10.0), "the results are shown")
	await wait(1.0)
	await shot("f%d_results" % id)
	expect(Game.is_done(id), "floor %d is stored" % id)


## A player who cannot do anything: gives up on every step, so Dot does them all.
## On floor 1 this player also looks back, answers a question again and goes back to a step.
func lazy(id: int) -> void:
	Game.progress.story_seen = true
	Game.settings.reduced_motion = true
	know_everything()
	if id == 1:
		Game.progress.ideas.wall = "shaky"
	for i in id:
		Game.progress.floors[str(i)] = {"stars": 3, "time": 60}
	Game.play_floor(id)
	expect(await until(in_level), "floor %d loads" % id)
	await take_job()
	var lv := scene()
	var went_back := id != 1
	if id == 1:
		await until(func() -> bool: return not lv.subtitle.question.is_empty(), 6.0)
		expect(await answer(lv, "b_q"), "Dot asks again about what was shaky")
	var watched := 0
	for round_nr in 400:
		if lv.phase == "done":
			break
		if lv.mode == "ride":
			await wait(0.2)
			if lv.hud._skip.is_visible_in_tree():
				await click(center(lv.hud._skip))
			await wait(0.5)
			continue
		if lv.mentor.doer.working:               # watch the first ones, then hurry her with a click
			watched += 1
			if watched < 14:
				await wait(0.7)
				await shot("w%d_%02d" % [id, watched])
			else:
				await click(Vector2(600, 300))
				await wait(0.1)
			continue
		if await answer(lv):
			continue
		if lv.menus > 0:
			await wait(0.4)
			for t in ["DO IT FOR ME", "FIND IT", "PULL THE PLUG", "GOT IT"]:
				if find(t):
					await tap(t)
					break
			await wait(0.3)
			continue
		if not went_back and lv.mentor.history.size() >= 8:
			went_back = true
			await wait(0.8)                       # the last step has to settle first
			await _look_back(lv)
			continue
		await click(center(lv.mentor.coach._flag if lv.mentor.coach.visible else lv.hud._flag))
		await wait(0.12)
	expect(lv.phase == "done", "Dot can do all of floor %d: %s" % [id, lv.mentor._step])
	print("       %d steps in the history, real time %d s" % [lv.mentor.history.size(), Time.get_ticks_msec() / 1000])


func _look_back(lv: Node) -> void:
	var m: Mentor = lv.mentor
	var coach: Coach = m.coach
	var n := m.history.size()
	await shot("b_now")
	await click(center(coach._earlier))
	await wait(0.2)
	expect(m.looking == n - 1 and coach._do.text == m.history[-1].text, "the arrow shows the last step: " + coach._do.text)
	await shot("b_back1")
	await click(center(coach._earlier))
	await wait(0.1)                       # the card needs a frame or two for a longer text
	await click(center(coach._later))
	expect(m.looking == n - 1, "forward goes one step ahead again: at %d of %d, then %d, question %s, doer %s" % [m.looking, n, m.history.size(), lv.subtitle.question.get("ask", ""), m.doer.working])
	await click(center(coach._later))
	expect(m.looking == -1, "after the last step comes the present")
	# The question from the start.
	for i in n:
		if m.looking < 0 or m.history[m.looking].kind != "question":
			await click(center(coach._earlier))
			await wait(0.4)
	expect(m.history[m.looking].kind == "question", "the question is in the history")
	await wait(0.2)
	print("       ", coach._do.text, " | ", coach._why.text)
	expect(coach._why.text.contains("First you said"), "with the answers the player gave")
	await shot("b_question")
	await click(center(coach._redo))
	await wait(0.4)
	await shot("b_ask_again")
	expect(lv.menus == 1 and find("Into the wall socket with its name") != null, "the question can be asked again")
	await tap("Into the wall socket with its name")
	await tap("LET'S DO IT")
	await wait(0.4)
	# The notes list every step. Clicking one shows it.
	await click(center(lv.hud.dock.computer))
	await wait(0.5)
	expect(lv.tablet.is_open and lv.tablet.app == "config", "the computer icon opens Config")
	await shot("b_config")
	await click(center(lv.tablet.spots["app:notes"]))
	await wait(0.3)
	expect(lv.tablet.app == "notes", "its tab opens Notes")
	await shot("b_notes")
	var i := 0
	while not m.history[i].text.contains("Buy a switch"):
		i += 1
	await click(center(lv.tablet.spots["past:%d" % i]))
	await wait(0.2)
	expect(m.looking == i, "a click on a step in Notes shows it")
	await click(center(lv.tablet.spots.close))
	await wait(0.5)
	expect(not lv.tablet.is_open, "the CLOSE button works")
	var money: int = lv.money
	await click(center(coach._redo))
	await wait(0.4)
	await shot("b_confirm")
	await tap("STAY HERE")
	await wait(0.4)
	expect(lv.sim.devices.has("switch1") and m.history.size() == n, "STAY HERE changes nothing")
	await click(center(coach._redo))
	await wait(0.4)
	await tap("GO BACK")
	await wait(0.6)
	expect(not lv.sim.devices.has("switch1") and lv.bag.is_empty() and lv.money > money, "the switch is not bought yet")
	expect(not lv.sim.link_at("pc1", 0).is_empty(), "the step before it is still done")
	expect(m.history.size() == i and m._step.get("do") == "buy" and m.looking == -1, "Dot is back at that step")
	await shot("b_again")
	# One icon opens the computer, its tabs open every page, the same icon closes it.
	await click(center(lv.hud.dock.computer))
	await wait(0.4)
	for a in Tablet.APPS:
		await click(center(lv.tablet.spots["app:" + a[0]]))
		await wait(0.1)
		expect(lv.tablet.is_open and lv.tablet.app == a[0], "the %s tab works" % a[1])
		await shot("app_" + a[0])
	await click(center(lv.hud.dock.computer))
	await wait(0.4)
	expect(not lv.tablet.is_open, "the computer icon closes it again")
	await _give_up_and_learn(lv)
	await click(center(lv.hud.dock.menu))
	await wait(0.3)
	expect(find("RESUME") != null, "the Menu icon opens the menu")
	await tap("RESUME")
	await wait(0.4)
	lv.enter_panel()
	await wait(0.6)
	await shot("b_panel")
	await click(center(lv.hud.dock.computer))
	await wait(0.5)
	expect(lv.tablet.is_open, "the computer icon works at the panel")
	await shot("b_panel_computer")
	await click(center(lv.hud.dock.computer))
	await wait(0.5)
	await click(center(lv.hud.dock.menu))
	await wait(0.6)
	expect(lv.mode == "walk", "the Back icon leaves the panel")


## Clue, answer, then the flag: Dot teaches how to get a switch. The player clicks only what she shows.
func _give_up_and_learn(lv: Node) -> void:
	var m: Mentor = lv.mentor
	var c: Coach = m.coach
	await click(center(c._help))
	await wait(0.2)
	await shot("g_clue")
	await click(center(c._help))
	await wait(0.2)
	expect(m.rung == 2 and not c._help.visible and c._flag.visible, "after clue and answer only the flag is left")
	await shot("g_answer")
	await click(center(c._flag))
	await wait(0.4)
	await shot("g_give_up")
	await tap("I KEEP TRYING")
	await wait(0.4)
	expect(lv.menus == 0 and m.rung == 2, "nothing changes when the player keeps trying")
	await click(center(c._flag))
	await wait(0.4)
	await tap("TEACH ME STEP BY STEP")
	await wait(0.6)
	await shot("g_teach")
	await tap("START")
	await wait(0.5)
	expect(m.rung == 3 and c._lesson.text == "Dot teaches  1 / 5", "the lesson starts: " + c._lesson.text)
	var seen := []
	for i in 14:
		if lv.sim.devices.has("switch1"):
			break
		if not c._lesson.text in seen:
			seen.append(c._lesson.text)
			print("       ", c._lesson.text, " | ", c._do.text, " | ", c._why.text)
			await shot("g_part%d" % seen.size())
		await obey(lv, c.guide)
		await wait(0.5)
	expect(seen.size() == 5 and lv.sim.devices.has("switch1"), "all five parts, one after the other: %s" % [seen])
	await wait(0.6)
	await shot("g_done")
	expect(m._lesson.is_empty() and m.rung == 0, "the lesson ends with the step")
	expect(m.history[-1].title == "DONE", "the player did it, not Dot")
	lv.leave_panel()
	await wait(0.6)


func center(b: Control) -> Vector2:
	return b.get_global_transform_with_canvas() * (b.size / 2)


## From the first start of the game to the end of the training room.
func training() -> void:
	Game.go("title")
	await wait(1.5)
	await key(KEY_SPACE)                  # skips the start-up text
	await wait(0.8)
	expect(find("CONTINUE").disabled, "nothing to continue on the first start")
	await tap("PLAY")
	await tap("NEXT")
	await tap("SKIP")
	await tap("GO TO THIS FLOOR")
	expect(await until(in_level), "training loads")
	await take_job()
	await wait(0.6)
	var lv := scene()
	await follow(lv)
	expect(lv.phase == "done", "the coach leads to the end of the training")
	await hang_up()
	await tap("CONTINUE", 20.0)
	expect(await until(func() -> bool: return find("GO TO THIS FLOOR") != null), "back at the tower, Floor 1 is open")
	expect(Game.is_done(0), "training is stored")
	# Start again from the file, like the next launch of the game.
	var money: int = Game.progress.money
	Game.progress = Game._fresh()
	Game.load_game()
	expect(Game.is_done(0) and int(Game.progress.money) == money and Game.progress.story_seen, "the save file brings everything back")
	Game.settings.music = 0.25
	Game.save_game()
	Game.settings.music = 0.7
	Game.load_game()
	expect(is_equal_approx(Game.settings.music, 0.25), "saving over an older file works")


## The same course, played by somebody who undoes and breaks things on the way.
func mistakes() -> void:
	Game.progress.story_seen = true
	Game.play_floor(0)
	expect(await until(in_level), "training loads")
	await take_job()
	await wait(0.6)
	await follow(scene())
	expect(scene().phase == "done", "the coach leads to the end after every mistake")


## Players who know all this already can leave the training from the pause menu.
func skip() -> void:
	Game.progress.story_seen = true
	Game.play_floor(0)
	expect(await until(in_level), "training loads")
	await take_job()
	await wait(0.6)
	await tap("SHOW ME")
	await wait(0.4)
	await key(KEY_ESCAPE)
	await wait(0.4)
	await shot("pause")
	await tap("SKIP TRAINING")
	expect(await until(func() -> bool: return find("GO TO THIS FLOOR") != null), "back at the tower")
	expect(Game.is_done(0) and Game.is_open(1), "Floor 1 is open after skipping")
	await wait(0.6)
	await shot("tower")


## Floor 1: pause, settings, new keys, typing an address, wrong cable, hint, restart.
func config() -> void:
	know_everything()
	Game.progress.story_seen = true
	Game.progress.floors = {"0": {"stars": 3, "time": 60}}
	Game.go("title")
	await wait(1.5)
	await key(KEY_SPACE)
	await wait(0.6)
	await tap("CONTINUE")
	expect(await until(in_level), "CONTINUE goes to the first unfinished floor")
	await hang_up()
	await until(func() -> bool: return find("TAKE THE JOB") != null)
	await wait(0.3)
	await key(KEY_ENTER)                  # the focused button is TAKE THE JOB
	await wait(0.6)
	var lv := scene()
	expect(lv.f.id == 1 and lv.menus == 0, "Enter accepts the job")
	await key(KEY_ESCAPE)
	await wait(0.4)
	expect(find("RESUME") != null, "Esc pauses")
	var t: float = lv.seconds
	await wait(0.6)
	expect(is_equal_approx(t, lv.seconds), "the clock stands still")
	await tap("SETTINGS")
	await wait(0.4)
	expect(find("Filipino") == null and tr("PAUSED") == "PAUSED", "the game is in English only")
	find("Reduced motion (no shake, flicker or camera swings)").grab_focus()      # scrolls it into view
	await wait(0.3)
	await tap("Reduced motion (no shake, flicker or camera swings)")
	expect(Game.settings.reduced_motion, "reduced motion turns on")
	var boxes := get_tree().root.find_children("*", "KeyButton", true, false)
	if boxes.is_empty():
		boxes = get_tree().root.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b is KeyButton)
	var kb: KeyButton
	for b in boxes:
		if b.action == "use":
			kb = b
	kb.grab_focus()                       # scrolls it into view
	await wait(0.3)
	await click(kb.get_global_transform_with_canvas() * (kb.size / 2))
	await key(KEY_Q)
	await wait(1.2)
	expect(Game.key_name("use") == "E", "a key that is taken is refused")
	await click(kb.get_global_transform_with_canvas() * (kb.size / 2))
	await key(KEY_F)
	expect(Game.key_name("use") == "F", "F is the new use key")
	expect(Explain.fail(lv.sim, {"code": "cable_loose", "at": "pc1", "leg": "ask", "src": "pc1"}).tip.contains("press F "), "help texts name the new key")
	await key(KEY_ESCAPE)
	await wait(0.4)
	expect(find("RESUME") != null, "Esc closes the settings, not the pause menu")
	await key(KEY_ESCAPE)
	await wait(0.4)
	expect(lv.menus == 0 and lv.player.active, "Esc again goes back to the room")
	await key(KEY_G)
	await wait(0.4)
	expect(lv.tablet.is_open and lv.tablet.app == "guide", "G opens the guide")
	lv.tablet.open("config", "pc1")       # the app buttons only have icons
	await wait(0.4)
	var e: LineEdit = lv.tablet.find_children("*", "LineEdit", true, false)[0]
	await click(e.get_global_transform_with_canvas() * (e.size / 2))
	await key(KEY_H, "h".unicode_at(0))
	expect(lv.mentor.rung == 1 and e.text == "", "H asks Dot while an address field is active")
	await write("192.168.1.77")
	await key(KEY_ENTER)
	expect(lv.sim.devices.pc1.ifaces[0].ip == "192.168.1.77", "typed address arrives: " + str(lv.sim.devices.pc1.ifaces[0].ip))
	expect(lv.tablet.is_open, "typing does not trigger game keys")
	lv.tablet.open("terminal")
	await wait(0.3)
	var line: LineEdit = lv.tablet.find_children("*", "LineEdit", true, false)[0]
	await click(line.get_global_transform_with_canvas() * (line.size / 2))
	await write("ipconfig")
	await key(KEY_ENTER)
	await wait(0.2)
	expect(str(lv.tablet._log).contains("192.168.1.77"), "ipconfig answers in the terminal")
	await key(KEY_TAB)
	await wait(0.4)
	expect(not lv.tablet.is_open, "Tab closes the tablet")
	for i in 3:
		await key(KEY_H)
	expect(lv.mentor.rung == 2 and lv.hints == 0, "help is free on an easy floor")
	await wait(0.3)
	expect(find("DO IT FOR ME") != null, "after the answer, H offers to teach or to do it")
	await key(KEY_ESCAPE)
	await wait(0.4)
	expect(lv.menus == 0 and not lv.tablet.is_open, "Esc closes the offer")
	var panel: Vector3 = lv.room.panel_body.global_position
	await walk_to(panel + Vector3(0, 0, 1.8), 0.4)
	await look_at_point(Vector3(panel.x, 1.6, panel.z))
	await wait(0.1)
	await key(KEY_F)
	expect(lv.mode == "panel", "the new key opens the panel")
	await wait(0.6)
	var socks: Array = lv.all_ports().filter(func(p: Port) -> bool: return p.in_panel and lv.sim.devices[p.dev].type == "jack" and lv.sim.link_at(p.dev, p.idx).is_empty())
	await drag(socks[0], socks[1])
	expect(lv.mistakes == 1 and lv.held == null, "two sockets joined count as a mistake")
	await key(KEY_ESCAPE)
	await wait(0.5)
	expect(lv.mode == "walk", "Esc leaves the panel")
	await key(KEY_ESCAPE)
	await tap("RESTART FLOOR")
	await until(func() -> bool: return in_level() and scene() != lv)
	await take_job()
	expect(scene().mistakes == 0 and scene().f.id == 1, "the floor starts over")
	await key(KEY_ESCAPE)
	await tap("MAIN MENU")
	expect(await until(func() -> bool: return find("QUIT") != null), "back on the title screen")
	await tap("SETTINGS")
	await wait(0.4)
	var er := find("ERASE PROGRESS")
	er.grab_focus()
	await wait(0.2)
	await click(er.get_global_transform_with_canvas() * (er.size / 2))
	expect(Game.has_progress(), "one click erases nothing")
	await click(er.get_global_transform_with_canvas() * (er.size / 2))
	expect(not Game.has_progress(), "the second click erases the progress")


## Endless: complaints end the run, a new run starts, leaving and continuing keeps it.
func endless() -> void:
	know_everything()
	Game.progress.story_seen = true
	for i in 6:
		Game.progress.floors[str(i)] = {"stars": 3, "time": 60}
	Game.go("tower")
	await tap("NEW RUN")
	expect(await until(in_level), "an endless floor loads")
	await take_job()
	var lv := scene()
	expect(lv.patience > 10.0, "the client has patience: %d s" % int(lv.patience))
	for i in 3:
		lv.patience = 0.05
		await wait(0.4)
	expect(lv.mode == "over" and Game.run.is_empty(), "three complaints end the run")
	await tap("NEW RUN")
	expect(await until(func() -> bool: return in_level() and scene() != lv), "a new run starts")
	await take_job()
	lv = scene()
	lv.patience = 0.05
	await wait(0.4)
	await key(KEY_ESCAPE)
	await tap("MAIN MENU")
	await wait(1.0)
	Game.run = {}
	Game.load_game()
	expect(int(Game.run.get("complaints", 0)) == 1, "the run and its complaint are in the save file")
	await key(KEY_SPACE)
	await wait(0.6)
	await tap("CONTINUE")
	expect(await until(in_level), "CONTINUE goes back to the run")
	expect(scene().f.has("endless") and int(Game.run.complaints) == 1, "with the complaint still counted")


## Floor 5 from the repair to the ending, with the message from Rook.
func story() -> void:
	know_everything()
	Game.progress.story_seen = true
	for i in 5:
		Game.progress.floors[str(i)] = {"stars": 3, "time": 60}
	Game.go("tower")
	await tap("GO TO THIS FLOOR")
	expect(await until(in_level), "Floor 5 loads")
	await take_job()
	var lv := scene()
	var bot: Node = load("res://tests/bot.gd").new()     # only its repair function is used
	bot.lv = lv
	bot.repair()
	for i in lv.f.goals.size():
		lv.goals_ok[i] = i > 0
	var g: Dictionary = lv.f.goals[0]
	lv.test_and_ride(g.src, g.target, g.service)
	await wait(0.2)
	await key(KEY_ESCAPE)
	expect(await until(func() -> bool: return find("PULL THE PLUG") != null or find("FIND IT") != null, 10.0), "something happens after the last request")
	if find("FIND IT"):
		await tap("FIND IT")
		bot.repair()
		for i in lv.f.goals.size():
			if not lv.goals_ok[i]:
				g = lv.f.goals[i]
				await wait(1.5)
				lv.test_and_ride(g.src, g.target, g.service)
				await wait(0.3)
				await key(KEY_ESCAPE)
				await wait(1.6)
	await tap("PULL THE PLUG")
	await wait(0.5)
	expect(lv.phase == "listener" and lv.mode != "ride", "waiting for the last cable")
	lv.enter_panel()
	await wait(0.8)
	await move(on_screen(lv.port_of("box1", 0)))
	await key(KEY_Q)
	expect(lv.sim.link_at("box1", 0).is_empty(), "Q pulls the cable of UNIT 5")
	await hang_up()
	await tap("CONTINUE", 12.0)
	expect(await until(func() -> bool: return scene() != lv and find("SKIP") != null), "the ending plays")
	await tap("SKIP")
	expect(await until(func() -> bool: return find("NEW RUN") != null), "the endless floors are open")
	expect(Game.progress.ending_seen, "the ending is stored")


## At the largest text size every card has to stay on the screen, with its button.
func fits() -> void:
	know_everything()
	Game.settings.text_size = 3
	Game.settings.reduced_motion = true
	Game.apply_settings()
	Game.run = {"floor": 9, "seed": 5, "money": 400, "complaints": 0, "score": 0}
	for id in [0, 1, 2, 3, 4, 5, 8, 17, 29]:
		Game.job = {"mode": "story" if id < 6 else "endless", "floor": id}
		Game.testing = true                # no cards on their own
		var lv: Control = load("res://scenes/level.tscn").instantiate()
		add_child(lv)
		await wait(0.3)
		var cards := {"work order": func() -> Control: return Cards.work_order(lv), "call": func() -> Control: return Talk.open(lv, "end")}
		if id > 0:
			cards.complaint = func() -> Control: return Cards.complaint(lv, lv.f.talk.start[0][0], "It worked for a minute! Then the lights flickered and the payments stopped halfway.", "PC-1")
		if id > 0:
			cards["give up"] = func() -> Control: return Cards.give_up(lv, "PC-1 does not know the way out of its network.", true, false, Callable(), Callable())
		if id == 5:
			for s in _all_steps(lv):
				var p := Teach.plan(lv, s)
				if p.is_empty() or p.parts.is_empty():
					expect(false, "Dot can teach %s %s" % [s.do, s.get("field", s.get("why", s.get("type", "")))])
				cards["lesson %s %s" % [s.do, s.get("field", s.get("why", s.get("type", "")))]] = func() -> Control: return Cards.teach(lv, p)
			for k in Lessons.IDEAS:
				var s := {"dev": "server1", "value": "192.168.2.20", "field": "IP", "net": "192.168.3.0", "now": "192.168.32.1", "name": "www.packetworks.net"}
				var q := Lessons.question(lv.sim, lv.f, s, k, {"src": "pc1", "at": "server1"})
				if not q.is_empty():
					cards["question " + k] = func() -> Control: return Cards.question(lv, q, func(_first: bool, _picks: Array) -> void: pass)
		if id == 5:
			await _long_questions(lv)
		for k in cards:
			var c: Control = cards[k].call()
			await wait(0.6 if k == "work order" else 0.2)     # long lists take a few frames to settle
			if k.begins_with("question"):      # one wrong answer, then the right one: the tallest it gets
				for right in [false, true]:
					var b := c.find_children("*", "Button", true, false).filter(func(x: Node) -> bool: return x.has_meta("right") and x.get_meta("right") == right)
					b[0].pressed.emit()
					await wait(0.1)
					_inside(c, "%s on floor %d" % [k, id])
			else:
				_inside(c, "%s on floor %d" % [k, id])
			c.queue_free()
			await get_tree().process_frame
		await _long_past(lv, id)
		lv.queue_free()
		await wait(0.1)
	expect(true, "all cards measured")


## Every question at the bottom of the screen, in the room and beside the open computer.
func _long_questions(lv: Node) -> void:
	var all := Lessons.AFTER.keys().map(func(k: String) -> Dictionary: return Lessons.after(k))
	for k in Lessons.IDEAS:
		all.append(Lessons.question(lv.sim, lv.f, {"dev": "server1", "value": "192.168.2.20", "field": "IP", "net": "192.168.3.0", "now": "192.168.32.1", "name": "www.packetworks.net"}, k, {"src": "pc1", "at": "server1"}))
	var tallest := 0.0
	for open in [false, true]:
		if open:
			lv.tablet.open("config")
			await wait(0.3)
		for q in all:
			if q.is_empty():
				continue
			lv.subtitle.cancel()
			lv.subtitle.ask(q, func(_f: bool, _p: Array) -> void: pass)
			for b in lv.subtitle._options.get_children():
				if not b.get_meta("right"):
					b.pressed.emit()
					break
			await wait(0.05)
			var r: Rect2 = lv.subtitle._box.get_global_rect()
			tallest = maxf(tallest, r.size.y)
			if r.position.y < 200.0 or r.end.y > lv.size.y or r.end.x > lv.size.x or (open and r.position.x < Tablet.W):
				expect(false, "the question fits: %s %s" % [q.ask, r])
	lv.subtitle.cancel()
	lv.tablet.close()
	await wait(0.3)
	expect(true, "every question fits, the tallest is %d high" % int(tallest))


## One of each kind of step there is.
func _all_steps(lv: Node) -> Array:
	var out := []
	for t in ["switch", "router", "ap"]:
		out.append({"do": "buy", "type": t, "id": "new1", "have": false})
	for field in Teach.FIELDS.keys() + ["DHCP", "SERVICE", "ROUTE", "RECORD", "P2"]:
		out.append({"do": "set", "dev": "server1", "field": field, "value": "192.168.100.100", "now": "", "net": "192.168.100.0", "name": "www.packetworks.net", "service": "dhcp"})
	for why in ["swap", "broken", "rogue", "listener"]:
		out.append({"do": "unplug", "dev": "j_server1", "port": 0, "why": why})
	for what in ["push", "power", "replace"]:
		out.append({"do": what, "dev": "j_server1", "port": 0})
	out.append({"do": "cable", "a": "server1", "ap": 0, "b": "j_server1", "bp": 0})
	for id in lv.sim.devices:
		if lv.sim.devices[id].type == "router":
			out.append({"do": "cable", "a": "j_server1", "ap": 0, "b": id, "bp": 1})
			out.append({"do": "cable", "a": id, "ap": 0, "b": id, "bp": 1})
	for ok in [true, false]:
		out.append({"do": "test", "goal": 0, "ok": ok, "text": lv.f.goals[0].text})
	return out


## The tallest thing the card can show, in the room, at the panel and beside the tablet.
func _long_past(lv: Node, id: int) -> void:
	var e := {"kind": "question", "title": "DONE BY DOT", "text": "PC-1 sends a message to another network. Who does it hand the message to first?",
		"why": "First you said: Straight into another computer. Then: Into the wall socket with its name. Behind the wall, that socket leads to the big panel, where everything meets.",
		"button": "HEAR IT AGAIN", "redo": func() -> void: pass}
	var c := Cards.go_back(lv, e, 12, func() -> void: pass)
	await wait(0.2)
	_inside(c, "go back on floor %d" % id)
	c.queue_free()
	var m: Pointer = lv.guide()
	for where in ["walk", "panel", "tablet"]:
		if where == "panel":
			lv.enter_panel()
		elif where == "tablet":
			lv.tablet.open("notes")
		m.history = [e, e, e]
		m.looking = 1
		await wait(0.5)
		expect(m.coach._card.is_visible_in_tree() and m.coach._do.text == e.text, "the past view is on screen (%s, floor %d)" % [where, id])
		_inside(m.coach, "looking back, %s, floor %d" % [where, id])
		_inside(lv.hud, "HUD, %s, floor %d" % [where, id])
		if where == "panel":              # icons and card may not lie on a port or a bay
			for p in lv.all_ports():
				if p.in_panel:
					var s: Vector2 = lv.view.from_view(lv.view.cam.unproject_position(p.global_position))
					for d in lv.hud.dock.values():
						if d.get_global_rect().has_point(s):
							expect(false, "%s is not under an icon, floor %d" % [p.dev, id])
	lv.tablet.close()


func _inside(card: Control, what: String) -> void:
	var screen := Rect2(0, 0, 1280, 720)
	for c in card.find_children("*", "PanelContainer", true, false) + card.find_children("*", "Button", true, false):
		if c.is_visible_in_tree() and not screen.encloses(c.get_global_rect()):
			expect(false, "%s fits on the screen: %s" % [what, c.get_global_rect()])
			return
