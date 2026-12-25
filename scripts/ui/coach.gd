class_name Coach
extends Control
## Dot's card on screen. It only draws; training.gd and mentor.gd decide what to show.
##   card     what to do now, and one line about why
##   path     PC > wall > switch > router > server, lighting up as the player connects them
##   pointer  arrow on the thing to use, a frame around tablet buttons, or a moving hand for cables

const CARD := 640.0

var level
var guide := {}                       # {do, keys, value, at, from, ui, label, aimed}

var _card: PanelContainer
var _lesson: Label
var _keys: HBoxContainer
var _do: Label
var _value: Label
var _why: Label
var _cost: Label
var _help: Button
var _flag: Button
var _earlier: Button
var _later: Button
var _now: Button
var _redo: Button
var _new := 0                         # frames until the words on the card have found their lines
var _tall := 0.0                      # height while looking back, so the buttons do not jump
var _up := false                      # the card is on screen
var _path: PanelContainer
var _sig := ""
var _t := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	theme = Look.theme
	UI.full(self)
	_build_card()
	_path = UI.panel("Hud")
	_path.mouse_filter = MOUSE_FILTER_IGNORE
	_path.position = Vector2(16, 8)
	add_child(_path)
	var strip := Control.new()
	strip.name = "Strip"
	strip.custom_minimum_size = Vector2(640, 26)
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	strip.draw.connect(_draw_path.bind(strip))
	_path.add_child(strip)


func _build_card() -> void:
	_card = UI.panel("Hud")
	_card.add_theme_stylebox_override("panel", Look.box(Color("0B1516e0"), Color.TRANSPARENT, 0, 4, 12))
	_card.grow_vertical = GROW_DIRECTION_BEGIN     # longer text pushes the card up, never off the screen
	add_child(_card)
	var side := UI.hbox(12)
	_card.add_child(side)
	var face := Face.rect("dot", 2)
	face.size_flags_vertical = SIZE_SHRINK_BEGIN
	side.add_child(face)
	var v := UI.vbox(2)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.size_flags_vertical = SIZE_SHRINK_CENTER
	side.add_child(v)
	_lesson = UI.label("", "Small", Look.AMBER)
	v.add_child(_lesson)
	var row := UI.hbox(8)
	v.add_child(row)
	_keys = UI.hbox(4)
	_keys.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.add_child(_keys)
	_do = UI.label("", "Body", Look.TEXT, true)
	row.add_child(_do)
	_value = UI.raw("", "MonoBig", Look.AMBER)
	_value.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(_value)
	_why = UI.label("", "Small", Color.TRANSPARENT, true)
	v.add_child(_why)
	var nav := UI.hbox(0)
	nav.size_flags_vertical = SIZE_SHRINK_END      # the card grows upward, so down here the buttons keep their place
	side.add_child(nav)
	_cost = UI.label("-1 star", "Small", Look.AMBER)
	nav.add_child(_cost)
	_help = UI.icon("hint", func() -> void: level.use_hint(), "", 32)
	_flag = UI.icon("flag", func() -> void: level.mentor.give_up(), "I give up on this step", 32)
	_redo = UI.icon("redo", func() -> void: level.guide().again(), "", 32)
	_now = UI.icon("last", func() -> void: level.guide().look_at_entry(99999), "Back to what you are doing", 32)
	# These two are last, so they keep their place and can be clicked several times in a row.
	_earlier = UI.icon("prev", func() -> void: level.guide().earlier(), "Look at the step before", 32)
	_later = UI.icon("fwd", func() -> void: level.guide().later(), "Look at the next step", 32)
	for b in [_help, _flag, _redo, _now, _earlier, _later]:
		nav.add_child(b)
	for c in _card.find_children("*", "Control", true, false):
		if not c is BaseButton:
			c.mouse_filter = MOUSE_FILTER_IGNORE


## Called every frame. Rebuilds the card only when something changed. `caption` is the small line on top.
## opts: help (what the light bulb does next), cost (it costs a star), flag (the player may give up)
func show_step(caption: String, why: String, g: Dictionary, opts := {}) -> void:
	guide = g
	_up = true
	var past: int = level.guide().history.size()
	var sig := str([caption, why, g.do, g.get("keys", []), g.get("value", ""), opts, past, level.mode])
	if sig == _sig:
		return
	_sig = sig
	_tall = 0.0
	_card.custom_minimum_size.y = 0.0
	_say(caption, g.do, why)
	_value.text = g.get("value", "")
	_value.visible = _value.text != ""
	_help.visible = opts.has("help")
	_help.tooltip_text = "%s  (%s)" % [opts.get("help", ""), Game.key_name("hint")]
	_cost.visible = opts.get("cost", false)
	_flag.visible = opts.get("flag", false)
	_redo.visible = false
	_now.visible = false
	_earlier.visible = past > 0
	_earlier.disabled = false
	_later.visible = past > 0
	_later.disabled = true
	# A plain click needs no picture of a mouse button.
	UI.clear(_keys)
	for k in g.get("keys", []):
		var cap: String = Hud.caps(k, level.clicking())[0]
		if not cap in ["MOUSE", "CLICK"]:
			_keys.add_child(Hud.keycap(cap))
	_keys.visible = _keys.get_child_count() > 0
	_card.reset_size()


func _say(caption: String, what: String, why: String) -> void:
	_new = 3
	_lesson.text = caption
	_lesson.visible = caption != ""
	_do.text = what
	_why.text = why
	_why.visible = why != ""


## Shows something that already happened. Arrows in the room are off, so nobody follows an old one.
func show_past(e: Dictionary, nr: int, total: int) -> void:
	guide = {}
	_up = true
	var sig := "past %d %d %s" % [nr, total, e.text]
	if sig == _sig:
		return
	_sig = sig
	_say("Looking back  %d / %d  -  %s" % [nr, total, e.title.capitalize()], e.text, e.why)
	_value.visible = false
	_keys.visible = false
	_help.visible = false
	_cost.visible = false
	_flag.visible = false
	_redo.visible = true
	_redo.tooltip_text = "%s  (%s)" % [e.button.capitalize(), Game.key_name("again")]
	_now.visible = true
	_earlier.visible = true
	_earlier.disabled = nr == 1
	_later.visible = true
	_later.disabled = false
	_card.reset_size()


func hide_card() -> void:
	guide = {}
	_up = false


## Where messages may start, so they never cover the card.
func card_height() -> float:
	return _card.size.y


func _process(d: float) -> void:
	if not Game.settings.reduced_motion:
		_t += d
	visible = level.mode in ["walk", "panel"] and level.menus == 0 and level.phase != "done" and _up
	if not visible:
		return
	# Bottom middle, or the free space beside the open tablet.
	var open: bool = level.tablet.is_open
	var wide := minf(size.x - Tablet.W - 48.0, CARD) if open else CARD
	if level.mode == "panel" and not open and level.mentor:   # low and wide, so it covers no ports
		wide = 900.0
	var left := (size.x + Tablet.W + 16.0 - wide) / 2 if open else (size.x - wide) / 2
	if _card.custom_minimum_size.x != wide:
		_new = 3
		_card.custom_minimum_size = Vector2(wide, 0)
		_tall = 0.0
	_new = maxi(_new - 1, 0)
	if _redo.visible and _new == 0:
		_tall = maxf(_tall, _card.get_combined_minimum_size().y)
		_card.custom_minimum_size.y = _tall
	_card.size = Vector2(wide, _card.get_combined_minimum_size().y)
	_card.position = Vector2(left, size.y - _card.size.y - 16.0)
	_path.visible = not open and level.training != null
	# In the room a click on the card must not send the player walking. On the panel ports can be behind it.
	# Without a free mouse nothing here can be clicked, and nothing may swallow the turning of the head.
	_card.mouse_filter = MOUSE_FILTER_STOP if level.mode == "walk" and level.pointing() else MOUSE_FILTER_IGNORE
	for b in [_help, _flag, _redo, _now, _earlier, _later]:
		b.mouse_filter = MOUSE_FILTER_STOP if level.clicking() else MOUSE_FILTER_IGNORE
	_path.get_node("Strip").queue_redraw()
	queue_redraw()


# ------------------------------------------------------------------ the path strip

func _draw_path(c: Control) -> void:
	if level.training == null:
		return
	var x := 0.0
	var parts: Array = level.training.path_state()
	for i in parts.size():
		var p: Dictionary = parts[i]
		var col: Color = Look.TEXT if p.there else Look.METAL
		c.draw_string(Look.body, Vector2(x, 19), p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
		x += 8 + Look.body.get_string_size(p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		if i == parts.size() - 1:
			break
		var w := 26.0
		match p.link:
			"ok":
				c.draw_rect(Rect2(x, 12, w, 2), Look.GREEN)
			"bad":
				if fmod(_t, 0.6) < 0.4:
					c.draw_rect(Rect2(x, 12, w, 2), Look.AMBER)
				c.draw_string(Look.pixel_bold, Vector2(x + 9, 10), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Look.AMBER)
			_:
				for k in 3:
					c.draw_rect(Rect2(x + k * 10, 12, 5, 2), Look.METAL)
		x += w + 8
	if absf(c.custom_minimum_size.x - x) > 1.0:
		c.custom_minimum_size.x = x
		_path.reset_size.call_deferred()


# ------------------------------------------------------------------ the pointer

func _draw() -> void:
	if guide.get("ui") is Control and is_instance_valid(guide.ui) and guide.ui.is_visible_in_tree():
		_frame(guide.ui.get_global_rect())
		return
	if not guide.get("at") is Vector3:
		return
	var b := _to_screen(guide.at)
	if guide.get("from") is Vector3:
		_hand(_to_screen(guide.from).pos, b.pos)
		return
	if b.seen:
		_arrow(b.pos, guide.get("label", ""), guide.get("below", false))
	else:
		_edge(b.pos)


## Position on screen. `seen` is false when the player has to turn to see it.
func _to_screen(p: Vector3) -> Dictionary:
	var cam: Camera3D = level.view.cam
	var behind := cam.is_position_behind(p)
	var s: Vector2 = level.view.from_view(cam.unproject_position(p))
	if behind:                            # mirrored: point to the side the player has to turn to
		var local: Vector3 = cam.global_transform.affine_inverse() * p
		s = Vector2(size.x + 100 if local.x >= 0 else -100.0, size.y / 2)
	var area := Rect2(Vector2(40, 70), size - Vector2(80, 90 + _card.size.y))
	return {"pos": s, "seen": not behind and area.has_point(s)}


func _bounce() -> float:
	return absf(sin(_t * 3.5)) * 6.0


## Chunky arrow made of blocks, tip at `tip`. `turn` 0 points down, then quarter turns.
func _blocks(tip: Vector2, turn: int, col := Look.AMBER) -> void:
	var rows := [[0, 1], [1, 3], [2, 5], [3, 7], [4, 3], [5, 3], [6, 3]]
	for pass_nr in 2:
		for r in rows:
			var q := 3.0
			var rect := Rect2(-r[1] * q / 2, -(r[0] + 1) * q, r[1] * q, q)
			if pass_nr == 0:
				rect = rect.grow(2)
			draw_set_transform(tip, turn * PI / 2)
			draw_rect(rect, Look.BG if pass_nr == 0 else col)
	draw_set_transform(Vector2.ZERO)


func _pill(center: Vector2, text: String) -> void:
	if text == "":
		return
	var w := Look.pixel_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20
	var r := Rect2(center - Vector2(w / 2, 14), Vector2(w, 28))
	r.position = r.position.clamp(Vector2(8, 60), size - r.size - Vector2(8, 8))
	draw_rect(r, Color("0B1516e0"))
	draw_string(Look.pixel, r.position + Vector2(10, 20), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Look.AMBER)


## `below` puts the arrow under the target, where it does not hide the name above a socket.
func _arrow(at: Vector2, text: String, below := false) -> void:
	var side := 1.0 if below else -1.0
	_square(at, 14 + _bounce() * 0.4)
	_blocks(at + Vector2(0, side * (20 + _bounce())), 2 if below else 0)
	_pill(at + Vector2(0, side * 66), text)


func _square(at: Vector2, half: float) -> void:
	var r := Rect2(at - Vector2(half, half), Vector2(half, half) * 2)
	draw_rect(r, Look.BG, false, 4.0)
	draw_rect(r, Look.AMBER, false, 2.0)


## The target is outside the view: an arrow at the edge shows which way to turn.
func _edge(at: Vector2) -> void:
	var right := at.x > size.x / 2
	if at.x > 60 and at.x < size.x - 60:  # above or below
		var up := at.y < size.y / 2
		var p := Vector2(clampf(at.x, 80, size.x - 80), 84.0 - _bounce() if up else size.y - _card.size.y - 36 + _bounce())
		_blocks(p, 2 if up else 0)
		_pill(p + Vector2(0, 62 if up else -62), guide.get("label", ""))
		return
	var x := size.x - 24 + _bounce() - 6 if right else 24 - _bounce() + 6
	_blocks(Vector2(x, size.y * 0.42), 3 if right else 1)
	if level.training:                    # the training explains how to turn, later the arrow is enough
		_pill(Vector2(x + (-130.0 if right else 130.0), size.y * 0.42), ("DRAG TO TURN " if level.pointing() else "TURN ") + ("RIGHT" if right else "LEFT"))


## Frame around a button or text field on the tablet.
func _frame(r: Rect2) -> void:
	var g := r.grow(3 + _bounce() * 0.35)
	draw_rect(g, Look.AMBER, false, 2.0)
	if r.size.x < 90.0 and r.position.y < 100.0:     # an icon in a row: from below, so its neighbours stay visible
		var tip := Vector2(r.get_center().x, g.end.y + 4 + _bounce())
		_blocks(tip, 2)
		_pill(tip + Vector2(0, 42), guide.get("label", ""))
		return
	var w := Look.pixel_bold.get_string_size(guide.get("label", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	if g.end.x + 90 + w > size.x:         # at the right edge the arrow comes from the left
		_blocks(Vector2(g.position.x - 8 - _bounce(), r.get_center().y), 3)
		if guide.get("label", "") != "":
			_pill(Vector2(g.position.x - 64 - w / 2, r.get_center().y), guide.label)
		return
	_blocks(Vector2(g.end.x + 8 + _bounce(), r.get_center().y), 1)
	if guide.get("label", "") != "":
		_pill(Vector2(g.end.x + 64 + w / 2, r.get_center().y), guide.label)


## Shows how to drag: a dotted cable from A to B and a hand that keeps doing it.
func _hand(a: Vector2, b: Vector2) -> void:
	var held: bool = level.held != null
	var mid := (a + b) / 2 + Vector2(0, 60)
	for i in 23:
		var p := a.bezier_interpolate(mid, mid, b, i / 22.0)
		draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Look.BG)
		draw_rect(Rect2(p - Vector2(2.5, 2.5), Vector2(5, 5)), Look.AMBER)
	for p in [a, b]:
		_square(p, 16)
	# Above a socket there is its name, so the tag goes over that. On a switch it goes under the port.
	_pill(a + Vector2(0, -82 if a.y < b.y - 20 else (-40 if a.y < b.y + 20 else 42)), "1 HOLD HERE")
	_pill(b + Vector2(0, -82 if b.y < a.y - 20 else 42), "2 LET GO HERE")
	if held:                              # the player is doing it now, so the hand steps aside
		return
	var k := 0.5 if Game.settings.reduced_motion else smoothstep(0.15, 0.8, fmod(_t / 2.2, 1.0))
	var h := a.bezier_interpolate(mid, mid, b, k)
	var art := ["#.........", "##........", "#o#.......", "#oo#......", "#ooo#.....", "#oooo#....", "#ooooo#...", "#oooooo#..", "#ooo####..", "#o#oo#....", "##.#oo#...", "#...#oo#..", "....###..."]
	for y in art.size():
		for x in art[y].length():
			if art[y][x] != ".":
				draw_rect(Rect2(h + Vector2(x, y) * 3, Vector2(3, 3)), Look.BG if art[y][x] == "#" else Look.TEXT)
