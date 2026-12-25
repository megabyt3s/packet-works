class_name Mentor
extends Pointer
## Dot on the phone. She helps on every floor after the training, and helps less the higher you get.
##
## What she says and asks at the bottom of the screen is up to narrator.gd.
## While the player works, help comes in steps ("rungs"). The hint key asks for the next one:
##   0  what is missing        (easy floors only)
##   1  a clue: where to look  (free)
##   2  the full answer        (costs a star from floor 3 up)
## Still no idea? The flag on the card gives up on the step. Then the player picks one of two:
##   3  Dot teaches it: the idea first, then every click with a reason and an arrow (see teach.gd)
##      or Dot does it herself (doer.gd), and the player can go back and repeat it

const EASY := 0
const MEDIUM := 1
const HARD := 2

var rung := 0
var narrator := Narrator.new()
var doer := Doer.new()

var _step := {}
var _key := ""                         # names the step, so a change is noticed
var _next_key := ""
var _settle := 0.0
var _calm := 0.0                       # seconds since the step changed
var _since := 0.0                      # seconds until the next look at the network
var _slips := 0                        # wrong connections during this step
var _paid := false
var _nudged := false
var _first := true
var _typed: LineEdit                   # the field that held the last right answer
var _wanted := ""
var _snap := {}                        # the floor when the current step began
var _said := {}                        # its words, for looking back
var _was := {}                         # the current step as it was when it began
var _by_dot := false
var _lesson := {}                      # the plan from teach.gd while Dot teaches a step
var _known := {}                       # steps done before, so their answer is free the second time


func _ready() -> void:
	setup()
	has_reel = true
	for n in [narrator, doer]:
		n.level = level
		n.mentor = self
		add_child(n)
	level.changed.connect(func() -> void: _since = 0.0)
	var call: Array = level.f.talk.start
	history.append({"kind": "call", "title": "THE CALL", "text": call[0][1], "why": Tales.who(call[0][0], level.f).name, "button": "HEAR IT AGAIN",
		"redo": func() -> void: level.open_menu(Talk.open.bind(level, "start", true))})


## How much help to give: the difficulty of the floor, unless the player changed it in the settings.
func support() -> int:
	return [HARD, int(level.f.level), EASY][clampi(int(Game.settings.help), 0, 2)]


## Does the full answer cost a star here? That depends on the floor, not on the setting.
func costs() -> bool:
	return int(level.f.level) > EASY


# ------------------------------------------------------------------ questions

## Called right after a failed test. True when Dot wants to ask about it, so nobody spoils the cause.
func will_ask(res: Dictionary) -> bool:
	var s := Hints.step(level)
	var idea := Lessons.idea(level.sim, s)
	return s.get("seen", false) and narrator.wants(idea, true) and not Lessons.question(level.sim, level.f, s, idea, res).is_empty()


func ask_about(res: Dictionary) -> void:
	_since = 0.0                         # take over the new step first, or it would close the question
	_look()
	_begin()
	narrator.ask(Lessons.idea(level.sim, _step), _step, res)


# ------------------------------------------------------------------ help while working

## The hint key: one rung up.
func more() -> void:
	if looking >= 0:                     # the key first brings the card back to the present
		look_at_entry(history.size())
		return
	if _step.is_empty() or _next_key != _key:
		return
	if rung >= 2:                        # nothing left to say, only to show
		give_up()
		return
	rung += 1
	Sfx.play("hint")
	if rung == 2:
		_pay()


## The full answer costs a star on the harder floors, but only once for each step.
func _pay() -> void:
	if _pays():
		_paid = true
		level.hints += 1
		if level.hints == 1:
			if Game.has_upgrade("mentor"):
				level.hud.toast("The first full answer is free with your upgrade.", "", "info", 3.5)
			else:
				level.hud.toast("That was the full answer. It costs one star.", "", "info", 3.5)


func _pays() -> bool:
	return costs() and not _paid and not _known.has(_key)


## The flag: the player has no idea how to do this step.
func give_up() -> void:
	if looking >= 0:
		look_at_entry(history.size())
	if doer.working or level.phase == "done":
		return
	_look()                               # the flag always answers, also right after something changed
	if _step.is_empty():
		return
	if _next_key != _key:
		_begin()
	level.open_menu(Cards.give_up.bind(level, Lessons.words(level.sim, _step).soft, _pays(), rung == 3, _teach, func() -> void:
		_pay()
		_do_it()))


## Dot teaches the step: first the idea, then she stays beside the player for every click.
func _teach() -> void:
	_pay()
	narrator.helped(Lessons.idea(level.sim, _step))
	level.subtitle.cancel()
	_lesson = Teach.plan(level, _step)
	rung = 3
	level.drop_cable()
	level.open_menu(Cards.teach.bind(level, _lesson))


## A step ended while Dot was teaching. Says what to remember, or stays for the next part.
func _go_on_teaching() -> void:
	if Teach.same(_was, _step):
		rung = 3
	elif Hints.is_done(level, _was):
		narrator.praise = "You did it yourself. " + _lesson.recap
		_lesson = {}
	else:                                 # something else has to be fixed first
		_lesson = Teach.plan(level, _step)
		rung = 3 if not _lesson.is_empty() else 0


## Dot does this one step. It stays in the history, so the player can go back and try it alone.
func _do_it() -> void:
	_lesson = {}
	_by_dot = true
	narrator.helped(Lessons.idea(level.sim, _step))
	await doer.run(_step)


## A wrong connection. On easy floors Dot steps in at once.
func slip() -> void:
	_slips += 1
	if support() == EASY:
		rung = maxi(rung, mini(_slips, 2))
	elif support() == MEDIUM and _slips >= 2:
		rung = maxi(rung, 1)


func _process(d: float) -> void:
	_t += d
	if level.phase == "done" or not level.is_node_ready() or level.mode in ["ride", "over"] or level.menus > 0:
		if level.phase == "done":
			coach.hide_card()
		_show_trail(null)
		return
	_since -= d
	if _since <= 0.0:
		_look()
	# Half-typed addresses can match for a moment, so a new step has to stay for a while.
	_settle = _settle + d if _next_key != _key else 0.0
	if _settle > 0.3 or _key == "":
		_begin()
	_calm += d
	if _step.is_empty():
		coach.hide_card()
		_show_trail(null)
		return
	# The value is right and the player stopped typing: free the keys again.
	if _typed and _calm > 0.7:
		if is_instance_valid(_typed) and _typed.has_focus():
			_typed.release_focus()
		_typed = null
	var busy: bool = level.held != null or get_viewport().gui_get_focus_owner() is LineEdit
	if _calm > (2.0 if _first else 0.8) and not busy and _next_key == _key:
		_first = false
		if level.subtitle.can_ask(_calm) and not narrator.ask_after():
			var idea := Lessons.idea(level.sim, _step)
			var seen: bool = _step.get("seen", false)
			if _lesson.is_empty() and narrator.wants(idea, seen):
				narrator.ask(idea, _step, level.last_result if seen else {})
		narrator.idle(d, _step)
	level.hud.can_look_back(not history.is_empty())
	_nudge()
	if _show_past():
		level.hud.helped(coach.card_height())
		return
	_show()


## Asks the network what comes next.
func _look() -> void:
	_since = 0.25
	_step = Hints.step(level)
	_next_key = str([_step.get("do"), _step.get("id"), _step.get("have"), _step.get("a"), _step.get("b"), _step.get("dev"), _step.get("port"),
		_step.get("field"), _step.get("goal"), _step.get("ok")])


## Turns to the step that _look() found.
func _begin() -> void:
	if _next_key == _key:
		return
	var field := get_viewport().gui_get_focus_owner() as LineEdit
	_typed = field if field and _wanted != "" and field.text == _wanted else null
	_wanted = _step.get("value", "")
	rung = 0
	if not _lesson.is_empty():
		_go_on_teaching()
	_remember_step()
	_key = _next_key
	_settle = 0.0
	_calm = 0.0
	_slips = 0
	_paid = false
	_nudged = false
	level.show_task()


## Called when a new step begins: stores the last one if the player finished it.
func _remember_step() -> void:
	var finished := not _was.is_empty() and Hints.is_done(level, _was)
	narrator.stepped(_was, _step, finished, _by_dot)
	if finished:
		_known[_key] = true
		var why: String = _said.clue
		if _was.do == "test" and not _was.ok and level.last_result.has("at"):
			why = "The message stopped at %s." % level.sim.devices[level.last_result.at].name if level.sim.devices.has(level.last_result.at) else why
		remember({"kind": "step", "title": "DONE BY DOT" if _by_dot else "DONE", "text": _said.answer, "why": why, "button": "DO THIS AGAIN", "snap": _snap})
	_by_dot = false
	_was = _step
	_said = Lessons.words(level.sim, _step)
	_snap = level.take_snapshot()


func _went_back(_e: Dictionary, _i: int) -> void:
	_was = {}
	_lesson = {}
	_key = ""
	_since = 0.0
	level.subtitle.cancel()


## Nobody should be stuck in silence: after a while a clue comes by itself, or at least an offer.
func _nudge() -> void:
	var after := float(Game.balance.help_after_seconds[support()])
	if after <= 0.0 or _nudged or rung > 0 or _calm < after:
		return
	_nudged = true
	if support() == EASY:
		rung = 1
		Sfx.play("hint")
	else:
		level.subtitle.say("Stuck? Click the light bulb. The first clue is free." if level.pointing() else "Stuck? Press %s. The first clue is free." % Game.key_name("hint"))


func _show() -> void:
	# A step that just appeared starts without help, also before it has settled.
	var step_rung := rung if _next_key == _key else (3 if not _lesson.is_empty() else 0)
	if support() != EASY and step_rung == 0:
		coach.hide_card()
		level.hud.helped(0.0)
		_show_trail(null)
		return
	var w := Lessons.words(level.sim, _step)
	var g := {"do": w.soft if step_rung < 2 else w.answer, "keys": []}
	if step_rung == 3:
		var exact := _guide_for(_step, w.answer)
		if not exact.is_empty():
			g = exact
	var opts := {"flag": true}
	if step_rung < 2:
		opts.help = ["Ask for a clue", "Show the answer"][step_rung]
		opts.cost = step_rung == 1 and _pays()
	var caption := ""
	var why: String = w.clue if step_rung > 0 else ""
	if step_rung == 3 and not _lesson.is_empty():
		var i := Teach.at(_lesson)
		caption = "Dot teaches  %d / %d" % [i + 1, _lesson.parts.size()]
		why = _lesson.parts[i].why
	coach.show_step(caption, why, g, opts)
	level.hud.helped(coach.card_height())
	_show_trail(g.get("walk", g.get("at")) if level.mode == "walk" and not level.tablet.is_open else null)
	_scroll_to(g.get("ui"))


# ------------------------------------------------------------------ rung 3: the very next click

func _guide_for(s: Dictionary, answer: String) -> Dictionary:
	var sim: NetSim = level.sim
	match s.do:
		"buy":
			if not s.have:
				return _shop_guide(s.type)
			if s.type == "ap":
				return _point("Hang the access point on the Wi-Fi bracket.", level.room.ap_spot, "use", "WI-FI BRACKET")
			return _mount_guide(s.type)
		"cable":
			var a: String = sim.devices[s.a].type
			var b: String = sim.devices[s.b].type
			if s.ap == 0 and s.bp == 0 and "jack" in [a, b]:
				return _room_cable(s.b if a == "jack" else s.a)
			return _cable(answer, s.a, -1 if a == "switch" else s.ap, s.b, -1 if b == "switch" else s.bp)
		"set":
			var name: String = sim.devices[s.dev].name
			match s.field:
				"DHCP": return _type(s.dev, "dhcp", "", "Turn DHCP %s for %s." % [s.value, name], "CLICK HERE")
				"SERVICE": return _type(s.dev, "service:" + s.service, "", "Turn on %s." % String(s.service).to_upper(), "CLICK HERE")
				"ROUTE": return _route(s)
				"RECORD": return _record(s)
			return _type(s.dev, s.field, s.value, "Set %s of %s to:" % [s.field, name])
		"unplug", "push":
			var p: Port = level.port_of(s.dev, s.port)
			var label := "PULL IT OUT" if s.do == "unplug" else "LOOSE PLUG"
			if p.in_panel:
				return _panel_click(answer, p, ["unplug" if s.do == "unplug" else "MOUSE"], label)
			return _point(answer, p, "unplug" if s.do == "unplug" else "use", label)
		"power":
			return _panel_click(answer, _power_button(s.dev), ["MOUSE"], "POWER")
		"replace":
			return _take_out(s.dev, "%s is burnt out." % sim.devices[s.dev].name)
		"test":
			var g := _app("tickets")
			return g if not g.is_empty() else {"do": "Press TEST at: %s." % s.text, "keys": ["MOUSE"], "ui": level.tablet.spots.get("test:%d" % s.goal)}
	return {}


## A route has two fields. Fills the row that is already half right, or adds one.
func _route(s: Dictionary) -> Dictionary:
	var rows: Array = level.sim.devices[s.dev].routes
	for i in rows.size():
		if rows[i].net == s.net:
			return _type(s.dev, "field:via%d" % i, s.value, "Hand messages for %s to:" % s.net, "", true)
	var want: Array = level.f.plan[s.dev].routes
	for i in rows.size():
		if not want.any(func(r: Dictionary) -> bool: return r.net == rows[i].net):
			return _type(s.dev, "field:net%d" % i, s.net, "The route is for network:", "", true)
	return _type(s.dev, "route:add", "", "Press ADD ROUTE.", "CLICK HERE")


## The same for the phone book of a DNS server.
func _record(s: Dictionary) -> Dictionary:
	var names: Array = level.sim.devices[s.dev].records.keys()
	if s.name in names:
		return _type(s.dev, "field:ip%d" % names.find(s.name), s.value, "The address of %s is:" % s.name, "", true)
	if not names.is_empty():
		return _type(s.dev, "field:name%d" % (names.size() - 1), s.name, "Type the name and press Enter:", "", true)
	return _type(s.dev, "record:add", "", "Press ADD NAME.", "CLICK HERE")
