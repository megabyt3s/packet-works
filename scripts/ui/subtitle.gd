class_name Subtitle
extends Control
## Dot's voice as one quiet line at the bottom of the screen, like in a film. It fades by itself.
## Short questions use the same place. The game goes on meanwhile, so nobody has to answer.
##
## It only draws; narrator.gd and mentor.gd decide what is said.

const WIDE := 720.0

var level
var forced := false                    # stays on screen while Dot does a step herself
var question := {}                     # the open question, {} when there is none
var last_line := ""

var _box: PanelContainer
var _text: Label
var _reply: Label
var _options: HFlowContainer
var _left := 0.0                       # seconds until the line fades
var _next := ""                        # waits until the question is over
var _picks := []
var _done: Callable
var _alpha := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	theme = Look.theme
	UI.full(self)
	_box = UI.panel()
	_box.add_theme_stylebox_override("panel", Look.box(Color("050B0Cb8"), Color.TRANSPARENT, 0, 4, 10))
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	_box.modulate.a = 0.0
	add_child(_box)
	var v := UI.vbox(6)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	_box.add_child(v)
	_text = _line(v, "Body", Look.TEXT)
	_reply = _line(v, "Small", Look.AMBER)
	_options = HFlowContainer.new()
	_options.alignment = FlowContainer.ALIGNMENT_CENTER
	_options.add_theme_constant_override("h_separation", 8)
	_options.add_theme_constant_override("v_separation", 6)
	_options.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(_options)


func _line(v: Control, style: String, color: Color) -> Label:
	var l := UI.label("", style, color, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.visible = false
	v.add_child(l)
	return l


# ------------------------------------------------------------------ lines

## Shows a line for as long as it takes to read it calmly.
func say(text: String, seconds := 0.0) -> void:
	if text == "" or not (Game.settings.subtitles or forced):
		return
	if not question.is_empty():
		_next = text
		return
	last_line = text
	_show_text(text)
	_reply.visible = false
	_left = seconds if seconds > 0.0 else _reading_time(text)


func _reading_time(text: String) -> float:
	return clampf(2.5 + text.split(" ").size() * 0.38, 4.5, 11.0)


func _show_text(text: String) -> void:
	_text.text = text
	_text.visible = true


func hush() -> void:
	if question.is_empty():
		_left = 0.0


## Is something on screen right now?
func speaking() -> bool:
	return _left > 0.0 or not question.is_empty()


## May a question come now? It gives the player a moment to read the line before it.
func can_ask(calm: float) -> bool:
	return question.is_empty() and _next == "" and (_left < 1.0 or calm > 3.5)


## Height the messages above have to leave free.
func tall() -> float:
	return _box.size.y + 8.0 if speaking() and visible else 0.0


# ------------------------------------------------------------------ questions

## `q` comes from Lessons. `done` gets (right on the first try, all answers given).
func ask(q: Dictionary, done: Callable) -> void:
	question = q
	_done = done
	_picks = []
	_show_text((q.seen + " " if q.seen != "" else "") + q.ask)
	_reply.visible = false
	UI.clear(_options)
	var order: Array = q.options.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j: int = level.rng.randi_range(0, i)
		var keep: Array = order[i]
		order[i] = order[j]
		order[j] = keep
	for i in order.size():
		var o: Array = order[i]
		var b := UI.button(o[0] if level.clicking() else "%d   %s" % [i + 1, o[0]], Callable())
		b.focus_mode = FOCUS_NONE         # the keyboard stays with walking and typing
		b.add_theme_font_override("font", Look.body)
		b.add_theme_font_size_override("font_size", int(16 * [1.0, 1.0, 1.15, 1.3][Game.settings.text_size]))
		b.set_meta("right", o[2])          # read by the automatic tests
		b.pressed.connect(_pick.bind(b, o))
		_options.add_child(b)
	Sfx.play("hop", 0.8)


func _pick(b: Button, o: Array) -> void:
	if question.is_empty() or b.disabled:
		return
	_picks.append(o[0])
	if not o[2]:
		b.disabled = true
		_reply.text = "Not quite. " + o[1]
		_reply.visible = true
		Sfx.play("error", 1.2)
		return
	Sfx.play("good")
	question = {}
	UI.clear(_options)
	_reply.visible = false
	_show_text("%s. %s" % ["Yes" if _picks.size() == 1 else "That is it", o[1]])
	last_line = _text.text
	_left = _reading_time(_text.text) + 1.5
	_done.call(_picks.size() == 1, _picks)


## The player was faster than the question, so it is no longer needed.
func cancel() -> void:
	if question.is_empty():
		return
	question = {}
	UI.clear(_options)
	_reply.visible = false
	_left = 0.0


## Number keys answer too, for players whose mouse turns the head.
func _unhandled_input(e: InputEvent) -> void:
	if question.is_empty() or not visible or not e is InputEventKey or not e.pressed or e.is_echo():
		return
	var i := int(e.keycode) - KEY_1
	if i >= 0 and i < _options.get_child_count():
		get_viewport().set_input_as_handled()
		var b: Button = _options.get_child(i)
		if not b.disabled:
			b.pressed.emit()


# ------------------------------------------------------------------ place and time

func _process(d: float) -> void:
	level.hud.above = tall()
	visible = level.phase != "done" and level.mode in ["walk", "panel"] and (level.menus == 0 or forced)
	if not visible:
		return
	if question.is_empty():
		_left = maxf(_left - d, 0.0)
		if _left == 0.0 and _next != "":
			var text := _next
			_next = ""
			say(text)
	var goal := 1.0 if speaking() else 0.0
	_alpha = goal if Game.settings.reduced_motion else move_toward(_alpha, goal, d / 0.18)
	_box.modulate.a = _alpha
	_box.visible = _alpha > 0.0
	_options.visible = not question.is_empty()
	# In the room, a click next to an answer must not send the player walking.
	var solid: bool = not question.is_empty() and level.mode == "walk" and level.pointing()
	_box.mouse_filter = MOUSE_FILTER_STOP if solid else MOUSE_FILTER_IGNORE
	for b in _options.get_children():
		b.mouse_filter = MOUSE_FILTER_STOP if level.clicking() else MOUSE_FILTER_IGNORE
	# Above Dot's card, in the middle of what the open computer leaves free.
	var open: bool = level.tablet.is_open
	var room: float = size.x - (Tablet.W + 32.0 if open else 0.0)
	var most := minf(room - 32.0, WIDE)
	var wide := most
	if question.is_empty():               # a short line gets a short box
		wide = minf(most, Look.body.get_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _text.get_theme_font_size("font_size")).x + 28.0)
	_box.custom_minimum_size.x = wide
	_box.size = Vector2(wide, _box.get_combined_minimum_size().y)
	var card: float = level.mentor.coach.card_height() + 8.0 if level.mentor and level.mentor.coach.visible else 0.0
	var x := size.x - room + (room - wide) / 2
	var icons: Control = level.hud._low_right
	if card == 0.0 and icons.visible and x + wide > icons.position.x - 8.0:     # never on top of the icons
		card = icons.size.y + 8.0
	_box.position = Vector2(x, size.y - 16.0 - card - _box.size.y).round()
