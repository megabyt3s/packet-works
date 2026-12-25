class_name Cards
extends RefCounted
## The cards that interrupt play: work order, tickets, failure, notes, results and pause.
## Each function builds a card on the level and returns it. The card frees itself when closed.

static func t(s: String) -> String:
	return TranslationServer.translate(s)


## Tractor-feed paper: holes down both sides and faint green bars.
static func _printout(p: PanelContainer) -> void:
	p.draw.connect(func() -> void:
		var s := p.size
		var y := 44.0
		while y < s.y - 30.0:
			p.draw_rect(Rect2(24, y, s.x - 48, 20), Color(0.35, 0.6, 0.45, 0.07))
			y += 40.0
		y = 14.0
		while y < s.y - 8.0:
			for x in [11.0, s.x - 11.0]:
				p.draw_circle(Vector2(x, y), 4.0, Color(0.05, 0.09, 0.1, 0.85))
			y += 20.0)


static func _rule(ink := true) -> Label:
	var l := UI.raw("- - - - - - - - - - - - - - - - - - - - - - - - - - - - - -", "InkMono" if ink else "Mono", Color("A89C78") if ink else Look.METAL)
	l.clip_text = true
	return l


static func work_order(lv) -> Control:
	var f: Dictionary = lv.f
	var m := UI.modal(lv, 640, "Paper")
	_printout(m.panel)
	var v: VBoxContainer = m.box
	v.add_theme_constant_override("separation", 8)
	var top := UI.hbox()
	top.add_child(UI.label("WORK ORDER", "InkHead"))
	top.add_child(UI.fill())
	top.add_child(UI.raw("FLOOR %d" % int(f.id), "InkMono", Color("B5483E")))
	v.add_child(top)
	v.add_child(_rule())
	for pair in [["CLIENT", f.client], ["PAY", _pay_line(f)]]:
		var h := UI.hbox()
		var k := UI.label(pair[0], "InkMono", Color("6B6350"))
		k.custom_minimum_size.x = 96
		h.add_child(k)
		h.add_child(UI.raw(pair[1], "InkMono"))
		v.add_child(h)
	v.add_child(UI.label("PROBLEM", "InkMono", Color("6B6350")))
	v.add_child(UI.label(f.brief, "Ink", Color.TRANSPARENT, true))
	var job := Jobs.of(f)
	if f.id > 0:                          # the training has its own lessons
		v.add_child(UI.label(job.why, "Ink", Color("7A4A1E"), true))
		v.add_child(UI.label("HOW WE FIX IT", "InkMono", Color("6B6350")))
		v.add_child(steps(job.plan, "Ink", Color("B5483E")))
	v.add_child(UI.label("DONE WHEN" if f.id > 0 else "GOAL", "InkMono", Color("6B6350")))
	var goals := GridContainer.new()        # long lists get two columns, so the button stays on screen
	goals.columns = 2 if f.goals.size() > 3 else 1
	goals.add_theme_constant_override("h_separation", 24)
	v.add_child(goals)
	for g in f.goals:
		var h := UI.hbox()
		h.add_child(Icon.rect("todo", Look.INK, 1))
		h.add_child(UI.label(g.text, "Ink"))
		goals.add_child(h)
	if f.has("endless"):
		v.add_child(UI.label("Three complaints end your run. A complaint comes in when the client's patience runs out.", "Ink", Color("B5483E"), true))
	v.add_child(UI.gap(4))
	var b := UI.button("TAKE THE JOB", func() -> void: UI.close(m.root), "play", "Primary")
	v.add_child(b)
	b.grab_focus.call_deferred()
	Sfx.play("note")
	return m.root


## A short numbered list. A single entry needs no number.
static func steps(list: Array, style: String, color: Color) -> Control:
	var v := UI.vbox(2)
	for i in list.size():
		var h := UI.hbox(10)
		v.add_child(h)
		if list.size() > 1:
			var n := UI.raw(str(i + 1), style, color)
			n.custom_minimum_size.x = 14
			n.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			h.add_child(n)
		h.add_child(UI.label(list[i], style, Color.TRANSPARENT, true))
	return v


static func _pay_line(f: Dictionary) -> String:
	var b: Dictionary = Game.balance.floors.get(str(int(f.id)), {})
	if f.has("endless"):
		var e: Dictionary = Game.balance.endless
		b = {"pay": int(e.pay_base) + int(e.pay_per_floor) * (int(f.id) - 6), "star": e.star}
	if int(b.star) == 0:
		return "%d" % int(b.pay)
	return t("%d  + %d per star") % [int(b.pay), int(b.star)]


## Opens each training lesson: a small picture, two sentences, one tip.
static func lesson(lv, nr: int) -> Control:
	var data: Array = Training.LESSONS[nr]
	var m := UI.modal(lv, 640, "", 0.5)
	var v: VBoxContainer = m.box
	var top := UI.hbox()
	top.add_child(UI.label(data[0], "Head", Look.CYAN))
	top.add_child(UI.fill())
	top.add_child(UI.raw("LESSON %d OF %d" % [nr + 1, Training.LESSONS.size()], "Sub", Look.AMBER))
	v.add_child(top)
	v.add_child(_picture(data[1], nr != Training.LESSONS.size() - 1))
	v.add_child(UI.label(data[2], "Body", Color.TRANSPARENT, true))
	var tip := UI.hbox(10)
	tip.add_child(Icon.rect("hint", Look.AMBER))
	tip.add_child(UI.label(data[3], "Body", Look.AMBER, true))
	v.add_child(tip)
	var b := UI.button("SHOW ME", func() -> void: UI.close(m.root), "play", "Primary")
	v.add_child(b)
	b.grab_focus.call_deferred()
	Sfx.play("note")
	return m.root


## A row of icons with words below, joined by arrows: the idea as a picture.
static func _picture(parts: Array, arrows := true) -> Control:
	var pic := UI.panel("Inset")
	var row := UI.hbox(18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	pic.add_child(row)
	for i in parts.size():
		var one := UI.vbox(6)
		var c: Color = {"check": Look.GREEN, "warn": Look.AMBER, "cross": Look.RED, "todo": Look.METAL}.get(parts[i][0], Look.CYAN)
		var icon := Icon.rect(parts[i][0], c, 5)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		one.add_child(icon)
		var l := UI.raw(parts[i][1], "Mono", c if c != Look.METAL else Look.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size.x = 128
		one.add_child(l)
		row.add_child(one)
		if arrows and i < parts.size() - 1:
			row.add_child(Icon.rect("play", Look.METAL, 2))
	return pic


## Dot asks before she explains. A wrong answer gets its reason and is crossed out, then the player
## goes on trying. The right answer brings the explanation and a picture.
## `done` gets true when the first try was right, and the list of answers the player gave.
static func question(lv, q: Dictionary, done: Callable) -> Control:
	var m := UI.modal(lv, 720, "", 0.5)
	var v: VBoxContainer = m.box
	var top := UI.hbox(16)
	v.add_child(top)
	top.add_child(Face.rect("dot", 4))
	var said := UI.vbox(4)
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(said)
	var line := UI.hbox()
	said.add_child(line)
	line.add_child(UI.label("DOT", "Head", Look.AMBER))
	line.add_child(UI.fill())
	line.add_child(UI.label("WE HAD THIS ONE BEFORE" if q.again else "NEW IDEA", "Sub", Look.CYAN))
	if q.seen != "":
		said.add_child(UI.label(q.seen, "Body", Look.AMBER, true))
	said.add_child(UI.label(q.ask, "BodyBold", Color.TRANSPARENT, true))
	var list := UI.vbox(8)
	v.add_child(list)
	var reply := UI.label("", "Body", Color.TRANSPARENT, true)
	reply.visible = false
	v.add_child(reply)
	var order: Array = q.options.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j: int = lv.rng.randi_range(0, i)
		var keep: Array = order[i]
		order[i] = order[j]
		order[j] = keep
	var state := {"tries": 0}
	var picks := []
	for o in order:
		var b := UI.button(o[0], Callable(), "todo")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", Look.body_bold)
		b.add_theme_font_size_override("font_size", int(17 * [0.95, 1.0, 1.15, 1.3][Game.settings.text_size]))
		b.set_meta("right", o[2])           # read by the automatic tests
		list.add_child(b)
		b.pressed.connect(func() -> void:
			state.tries += 1
			picks.append(o[0])
			reply.visible = true
			if not o[2]:
				b.disabled = true
				b.icon = Icon.tex("cross")
				reply.text = "Not quite. " + o[1]
				reply.add_theme_color_override("font_color", Look.AMBER)
				Sfx.play("error", 1.2)
				UI.focus_first(list)
				return
			Sfx.play("good")
			reply.text = "Yes. " + o[1] if state.tries == 1 else "That is it. " + o[1]
			reply.add_theme_color_override("font_color", Look.TEXT)
			UI.clear(list)
			var won := UI.hbox(10)
			won.add_child(Icon.rect("check", Look.GREEN))
			won.add_child(UI.label(o[0], "BodyBold", Look.GREEN, true))
			list.add_child(won)
			v.add_child(_picture(q.pic))
			v.move_child(v.get_child(-1), reply.get_index())
			done.call(state.tries == 1, picks)
			var go := UI.button("LET'S DO IT", func() -> void: UI.close(m.root), "play", "Primary")
			v.add_child(go)
			go.grab_focus.call_deferred())
	UI.focus_first(list)
	Sfx.play("ticket")
	return m.root


## The player gives up on a step. Nobody is told off: Dot teaches it, or does it.
static func give_up(lv, what: String, cost: bool, taught: bool, teach: Callable, do_it: Callable) -> Control:
	var m := UI.modal(lv, 440, "", 0.4)
	var v: VBoxContainer = m.box
	var h := UI.hbox(14)
	v.add_child(h)
	h.add_child(Face.rect("dot", 3))
	var said := UI.vbox(2)
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(said)
	said.add_child(UI.label("Stuck on this one? That is fine.", "BodyBold", Color.TRANSPARENT, true))
	said.add_child(UI.label(what, "Small", Color.TRANSPARENT, true))
	var a := UI.button("TEACH ME AGAIN" if taught else "TEACH ME STEP BY STEP", func() -> void:
		UI.close(m.root)
		teach.call(), "", "Primary")
	v.add_child(a)
	v.add_child(UI.button("DO IT FOR ME", func() -> void:
		UI.close(m.root)
		do_it.call()))
	v.add_child(UI.button("I KEEP TRYING", func() -> void: UI.close(m.root), "", "Line"))
	if cost:
		v.add_child(UI.label("On this floor, help with the full answer costs one star.", "Small", Look.AMBER, true))
	var esc := EscCloser.new()
	esc.root = m.root
	m.root.add_child(esc)
	a.grab_focus.call_deferred()
	return m.root


## Opens a taught step: the idea with a picture, then the parts the player is about to do.
static func teach(lv, p: Dictionary) -> Control:
	var m := UI.modal(lv, 560, "", 0.4)
	var v: VBoxContainer = m.box
	v.add_child(UI.label(p.title, "Head", Look.CYAN, true))
	v.add_child(UI.label(p.idea, "Body", Color.TRANSPARENT, true))
	v.add_child(_picture(p.pic))
	var list := UI.vbox(4)
	v.add_child(list)
	for i in p.parts.size():
		var h := UI.hbox(10)
		var n := UI.raw(str(i + 1), "Small", Look.AMBER)
		n.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(n)
		h.add_child(UI.label(p.parts[i].text, "Body", Color.TRANSPARENT, true))
		list.add_child(h)
	var b := UI.button("START", func() -> void: UI.close(m.root), "", "Primary")
	v.add_child(b)
	b.grab_focus.call_deferred()
	Sfx.play("note")
	return m.root


## Asks before anything is undone.
static func go_back(lv, e: Dictionary, after: int, yes: Callable) -> Control:
	var m := UI.modal(lv, 600)
	var v: VBoxContainer = m.box
	var h := UI.hbox(12)
	h.add_child(Icon.rect("redo", Look.CYAN, 3))
	h.add_child(UI.label("DO THIS STEP AGAIN?", "Head", Look.CYAN))
	v.add_child(h)
	v.add_child(UI.label(e.text, "BodyBold", Color.TRANSPARENT, true))
	v.add_child(UI.label("The room goes back to how it was before this step." + (" The %s after it will be undone too." % ("step" if after == 1 else "%d steps" % after) if after > 0 else ""), "Body", Look.MUTED, true))
	var row := UI.hbox(12)
	v.add_child(row)
	var b := UI.button("GO BACK", func() -> void:
		yes.call()
		UI.close(m.root), "redo", "Primary")
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b)
	var n := UI.button("STAY HERE", func() -> void: UI.close(m.root), "cross")
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(n)
	var esc := EscCloser.new()
	esc.root = m.root
	m.root.add_child(esc)
	n.grab_focus.call_deferred()
	return m.root


static func complaint(lv, who: String, words: String, device: String) -> Control:
	var f: Dictionary = lv.f
	var m := UI.modal(lv, 600)
	var v: VBoxContainer = m.box
	var h := UI.hbox(12)
	h.add_child(Icon.rect("tickets", Look.AMBER, 3))
	h.add_child(UI.label("NEW TICKET", "Head", Look.AMBER))
	v.add_child(h)
	var row := UI.hbox(16)
	v.add_child(row)
	row.add_child(Face.rect(who, 4, f.client))
	var said := UI.vbox(4)
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(said)
	said.add_child(UI.raw(Tales.who(who, f).name, "Sub", Look.AMBER))
	said.add_child(UI.label("\"" + t(words) + "\"", "Body", Color.TRANSPARENT, true))
	if device != "":
		v.add_child(UI.label("%s stopped working. Something changed after you finished." % device, "Small", Color.TRANSPARENT, true))
	var b := UI.button("FIND IT", func() -> void: UI.close(m.root), "play", "Primary")
	v.add_child(b)
	b.grab_focus.call_deferred()
	return m.root


static func failed(lv, res: Dictionary) -> Control:
	var why := Explain.fail(lv.sim, res)
	var m := UI.modal(lv, 600, "", 0.4)
	var v: VBoxContainer = m.box
	var h := UI.hbox(12)
	h.add_child(Icon.rect("cross", Look.RED, 3))
	h.add_child(UI.label(why.title, "Head", Look.RED))
	v.add_child(h)
	v.add_child(UI.label(why.what, "Body", Color.TRANSPARENT, true))
	var tip := UI.panel("Inset")
	v.add_child(tip)
	var th := UI.hbox(10)
	tip.add_child(th)
	th.add_child(Icon.rect("hint", Look.AMBER))
	var tv := UI.vbox(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(tv)
	tv.add_child(UI.label("TRY THIS", "Sub", Look.AMBER))
	var advice := UI.label(why.tip, "Body", Color.TRANSPARENT, true)
	tv.add_child(advice)
	# From the medium floors on, the player gets a moment to think first.
	if lv.mentor and lv.mentor.support() > Mentor.EASY:
		tip.visible = false
		var show := UI.button("WHAT CAN I TRY?", Callable(), "hint")
		show.pressed.connect(func() -> void:
			tip.visible = true
			show.queue_free())
		v.add_child(show)
	var row := UI.hbox(12)
	v.add_child(row)
	var b := UI.button("GOT IT", func() -> void: UI.close(m.root), "check", "Primary")
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b)
	var p := UI.button("HOP BY HOP", func() -> void:
		m.root.tree_exited.connect(func() -> void: lv.tablet.open.call_deferred("packet"))
		UI.close(m.root), "packet")
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(p)
	b.grab_focus.call_deferred()
	return m.root


static func note(lv, words: String) -> Control:
	var m := UI.modal(lv, 440, "Paper")
	m.panel.add_theme_stylebox_override("panel", Look.box(Color("F2D98A"), Color("B79B4A"), 2, 4, 28, 8))
	m.box.add_child(UI.label(words, "InkMono", Color.TRANSPARENT, true))
	m.box.add_child(UI.gap(4))
	var b := UI.button("PUT IT BACK", func() -> void: UI.close(m.root))
	m.box.add_child(b)
	b.grab_focus.call_deferred()
	return m.root


## Small menu shown when more than one kind of gear fits in a bay.
static func choose_gear(lv, types: Array, bay: int, _at: Vector2) -> Control:
	var m := UI.modal(lv, 360, "", 0.35)
	m.box.add_child(UI.label("Mount which one?", "BodyBold"))
	for k in types:
		m.box.add_child(UI.button({"switch": "SWITCH", "router": "ROUTER"}[k], func() -> void:
			lv.mount(k, bay)
			UI.close(m.root), k))
	m.box.add_child(UI.button("CANCEL", func() -> void: UI.close(m.root)))
	UI.focus_first(m.box)
	return m.root


## Floor 5: the message Rook left for whoever got this far. Typed out line by line.
static func reveal(lv) -> Control:
	var m := UI.modal(lv, 720, "", 0.8)
	m.panel.add_theme_stylebox_override("panel", Look.box(Color("05090A"), Look.RED, 2, 12, 24, 6))
	var v: VBoxContainer = m.box
	v.add_child(UI.raw("INCOMING  user: rook", "Mono", Look.RED))
	var lines := [
		"The site is up. That means Unit 5 can hear everything again.",
		"I found five black boxes in this tower. No brand, no owner. They copy every message that passes. I call them the Listener.",
		"Nobody believed me. So I made the network slow and broken. A cable swapped here, a route changed at night. A Listener with nothing to hear is harmless.",
		"Then you came, and you were good at your job.",
		"Four units are dead. The last one is in the panel in front of you. Pull its cable and it is over.",
	]
	var body := UI.label("\n\n".join(lines.map(func(s: String) -> String: return t(s))), "Mono", Color.TRANSPARENT, true)
	body.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(body)
	var b := UI.button("PULL THE PLUG", func() -> void: UI.close(m.root), "cable", "Primary")
	v.add_child(b)
	type_out(body)
	b.grab_focus.call_deferred()
	return m.root


static func type_out(l: Label, speed := 70.0) -> void:
	if Game.settings.reduced_motion or Game.testing:
		return
	var n := l.text.length()
	l.visible_characters = 0
	var state := {"last": 0}
	l.create_tween().tween_method(func(k: float) -> void:
		l.visible_characters = int(k)
		if int(k) - state.last > 3:
			state.last = int(k)
			Sfx.play("type"), 0.0, float(n), n / speed)


static func results(lv, stars: int, res: Dictionary) -> Control:
	var f: Dictionary = lv.f
	var m := UI.modal(lv, 640, "Paper", 0.5)
	_printout(m.panel)
	var v: VBoxContainer = m.box
	v.add_theme_constant_override("separation", 8)
	var top := UI.hbox()
	top.add_child(UI.label("JOB DONE", "InkHead"))
	top.add_child(UI.fill())
	top.add_child(UI.raw("%d:%02d" % [int(lv.seconds) / 60, int(lv.seconds) % 60], "InkMono", Color("6B6350")))
	if res.record:
		top.add_child(UI.label("BEST YET", "InkMono", Color("B5483E")))
	v.add_child(top)
	var row := UI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var icons := []
	for i in 3:
		var s := Icon.rect("star_off", Color("A89C78"), 5)
		row.add_child(s)
		icons.append(s)
	var why := UI.vbox(2)
	v.add_child(why)
	var allowed: int = lv.slips_allowed()
	var clean := "No wrong connections" if allowed == 0 else "At most %d wrong connection%s: you had %d" % [allowed, "" if allowed == 1 else "s", lv.mistakes]
	for c in [["Everything works", true], [clean, lv.mistakes <= allowed], ["Solved without the full answer" if int(f.level) > 0 else "Learned something new", lv.few_hints()]]:
		var h := UI.hbox()
		h.add_child(Icon.rect("check" if c[1] else "cross", Color("2F7A4A") if c[1] else Color("B5483E"), 1))
		h.add_child(UI.label(c[0], "Ink"))
		why.add_child(h)
	v.add_child(_rule())
	if not lv.broken.is_empty():
		var names := {"loose": "a loose cable", "broken": "a broken cable", "bad_host_ip": "a wrong address", "bad_gateway": "a wrong gateway",
			"power_off": "a device that was switched off", "dead_switch": "a burnt out switch", "router_swap": "two swapped router cables",
			"bad_route": "a wrong route", "wifi_renamed": "changed Wi-Fi settings", "dhcp_off": "DHCP switched off",
			"service_off": "a stopped service", "bad_record": "a wrong DNS record"}
		var fixed: Array = lv.broken.map(func(b: Dictionary) -> String: return t(names[b.kind]))
		v.add_child(UI.label(t("You fixed: %s.") % ", ".join(fixed), "Ink", Color.TRANSPARENT, true))
	v.add_child(UI.label("YOU LEARNED", "InkMono", Color("6B6350")))
	v.add_child(UI.label(f.lesson, "Ink", Color.TRANSPARENT, true))
	if f.clue != "" and res.first:
		v.add_child(UI.label("A CLUE", "InkMono", Color("B5483E")))
		v.add_child(UI.label(f.clue, "Ink", Color.TRANSPARENT, true))
	v.add_child(_rule())
	var pay := UI.hbox()
	pay.add_child(UI.label("PAID", "InkHead"))
	pay.add_child(UI.fill())
	pay.add_child(Icon.rect("coin", Color("9A6A1E"), 2))
	var amount := UI.raw("+%d" % int(res.pay), "InkHead")
	pay.add_child(amount)
	v.add_child(pay)
	var buttons := UI.hbox(12)
	v.add_child(buttons)
	var next := UI.button("CONTINUE", func() -> void: _after(f, res), "play", "Primary")
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(next)
	if not f.has("endless"):
		var again := UI.button("PLAY AGAIN", func() -> void: Game.play_floor(int(f.id)))
		again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(again)
	next.grab_focus.call_deferred()
	Sfx.music("victory", -14.0)
	var tw: Tween = m.root.create_tween()
	tw.tween_interval(Game.motion(0.35))
	for i in stars:
		tw.tween_callback(func() -> void:
			icons[i].texture = Icon.tex("star", 5)
			icons[i].modulate = Color("D98A1E")
			Sfx.play("star", 1.0 + 0.12 * i))
		tw.tween_interval(Game.motion(0.32))
	tw.tween_callback(func() -> void: Sfx.play("pay"))
	return m.root


static func _after(f: Dictionary, res: Dictionary) -> void:
	if f.has("endless"):
		Game.play_endless(false)
	elif int(f.id) == Floors.LAST_STORY and not Game.progress.ending_seen:
		Game.job = {"mode": "ending", "floor": 5}
		Game.go("story")
	else:
		if res.first:
			Sfx.play("unlock")
		Game.go("tower")


static func run_over(lv, run: Dictionary) -> Control:
	var m := UI.modal(lv, 560)
	var v: VBoxContainer = m.box
	var h := UI.hbox(12)
	h.add_child(Icon.rect("cross", Look.RED, 3))
	h.add_child(UI.label("RUN OVER", "Head", Look.RED))
	v.add_child(h)
	v.add_child(UI.label("Three complaints. The building manager asked for a different technician.", "Body", Color.TRANSPARENT, true))
	v.add_child(UI.raw("%s  %d\n%s  %d\n%s  %d" % [t("Reached floor"), int(run.floor), t("Score"), int(run.score), t("Best score"), int(Game.progress.best_score)], "MonoBig"))
	var row := UI.hbox(12)
	v.add_child(row)
	var a := UI.button("NEW RUN", func() -> void: Game.play_endless(true), "play", "Primary")
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(a)
	var b := UI.button("TOWER", func() -> void: Game.go("tower"))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b)
	a.grab_focus.call_deferred()
	return m.root


static func pause(lv) -> Control:
	var m := UI.modal(lv, 360)
	var v: VBoxContainer = m.box
	v.add_child(UI.label("PAUSED", "Head", Look.CYAN))
	v.add_child(UI.button("RESUME", func() -> void: UI.close(m.root), "play", "Primary"))
	v.add_child(UI.button("GUIDE", func() -> void: Guide.open(m.root), "guide"))
	v.add_child(UI.button("SETTINGS", func() -> void: SettingsPanel.open(m.root), "config"))
	if not lv.f.has("endless"):
		v.add_child(UI.button("RESTART FLOOR", func() -> void: Game.play_floor(int(lv.f.id)), "clock"))
	if int(lv.f.id) == 0 and not Game.is_done(0):
		v.add_child(UI.button("SKIP TRAINING", func() -> void:
			Game.progress.floors["0"] = {"stars": 0, "time": lv.seconds}
			Game.save_game()
			Game.go("tower"), "play"))
	v.add_child(UI.button("MAIN MENU", func() -> void: Game.go("title"), "power"))
	v.add_child(UI.label("The floor starts over when you leave. Finished floors are saved." if not lv.f.has("endless") else "This floor starts over when you leave. Your run is saved.", "Small", Color.TRANSPARENT, true))
	UI.focus_first(v)
	Sfx.play("open")
	var esc := EscCloser.new()
	esc.root = m.root
	m.root.add_child(esc)
	return m.root
