class_name Hud
extends Control
## Everything drawn over the room while playing. It only shows things; the level decides what.

signal hint_pressed
signal give_up_pressed
signal app_pressed(app: String)       # "" is the computer icon: opens or closes your computer
signal menu_pressed                    # menu, or back from the panel
signal look_back_pressed
signal skip_pressed

var _task_title: Label
var _task_list: VBoxContainer
var _money: Label
var _clock: Label
var _strikes: HBoxContainer
var _patience: ProgressBar
var _patience_box: Control
var _cross: Control
var _tag: PanelContainer
var _tag_name: Label
var _tag_sub: Label
var _prompt: HBoxContainer
var _toasts: VBoxContainer
var _hint_button: Button
var _low_right: PanelContainer
var _skip: Button
var _flag: Button
var _bag: HBoxContainer
var _bag_panel: PanelContainer
var _ride: PanelContainer
var _ride_text: Label
var _ride_title: Label
var _corner: Control
var _shown_money := -1
var _small := false
var _done := 0
var _total := 0
var _plain_title := ""
var dock := {}                         # the two icons: "computer" and "menu"
var _tablet_on := false
var _card_on := false                  # Dot's card is up, it has the hint button on it
var _look_back: Button
var _can_look_back := false
var _mode := "walk"
var above := 0.0                       # height of the subtitle, messages stay clear of it
var _coached := false                 # the training card replaces the task list, key prompts and hint button


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	theme = Look.theme
	UI.full(self)
	_build_task()
	_build_corner()
	_build_center()
	_build_bottom()
	_build_ride()


func _ignore(n: Control) -> Control:
	n.mouse_filter = MOUSE_FILTER_IGNORE
	return n


func _build_task() -> void:
	var p := UI.panel("Hud")
	_ignore(p)
	p.position = Vector2(16, 16)
	p.custom_minimum_size.x = 288
	add_child(p)
	p.mouse_filter = MOUSE_FILTER_STOP     # a click on the requests opens Tickets, where the TEST buttons are
	p.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	p.tooltip_text = "Open Tickets, to test"
	p.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			app_pressed.emit("tickets"))
	var v := UI.vbox(4)
	p.add_child(v)
	_task_title = UI.label("", "Small", Look.MUTED)
	_task_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_task_title.custom_minimum_size.x = 268
	v.add_child(_task_title)
	_task_list = UI.vbox(2)
	v.add_child(_task_list)
	p.name = "Task"


func _build_corner() -> void:
	_corner = UI.vbox(8)
	add_child(_corner)
	_corner.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 16)
	_corner.grow_horizontal = GROW_DIRECTION_BEGIN
	_ignore(_corner)
	var p := UI.panel("Hud")
	_ignore(p)
	p.size_flags_horizontal = SIZE_SHRINK_END
	_corner.add_child(p)
	var pad: StyleBox = Look.theme.get_stylebox("panel", "Hud").duplicate()
	pad.set_content_margin_all(2)
	pad.content_margin_left = 12
	p.add_theme_stylebox_override("panel", pad)
	var h := UI.hbox(8)
	p.add_child(h)
	_clock = UI.raw("0:00", "Small")
	h.add_child(_clock)
	h.add_child(UI.gap(0, 4))
	h.add_child(Icon.rect("coin", Look.AMBER, 1))
	_money = UI.raw("0", "Small", Look.AMBER)
	h.add_child(_money)
	h.add_child(UI.gap(0, 4))
	var icons := UI.hbox(0)
	h.add_child(icons)
	dock.computer = UI.icon("computer", func() -> void: app_pressed.emit(""), "Your computer")
	dock.menu = UI.icon("menu", func() -> void: menu_pressed.emit(), "Menu")
	for b in dock.values():
		icons.add_child(b)
	_patience_box = UI.panel("Hud")
	_ignore(_patience_box)
	_corner.add_child(_patience_box)
	_patience_box.size_flags_horizontal = SIZE_SHRINK_END
	var pv := UI.vbox(4)
	_patience_box.add_child(pv)
	var ph := UI.hbox(4)
	pv.add_child(ph)
	ph.add_child(UI.label("Client patience", "Small"))
	ph.add_child(UI.fill())
	_strikes = UI.hbox(4)
	ph.add_child(_strikes)
	_patience = ProgressBar.new()
	_patience.show_percentage = false
	_patience.custom_minimum_size = Vector2(180, 6)
	_patience.max_value = 1.0
	_patience.step = 0.0
	_patience.add_theme_stylebox_override("background", Look.box(Color("071011"), Color("071011"), 0, 0, 0))
	pv.add_child(_patience)
	_patience_box.visible = false


func _build_center() -> void:
	_cross = Control.new()
	_ignore(_cross)
	add_child(_cross)
	_cross.set_anchors_and_offsets_preset(PRESET_CENTER)
	_cross.draw.connect(func() -> void:
		_cross.draw_rect(Rect2(-3, -3, 6, 6), Look.BG)
		_cross.draw_rect(Rect2(-2, -2, 4, 4), Look.TEXT))
	_tag = UI.panel("Tag")
	_ignore(_tag)
	add_child(_tag)
	var v := UI.vbox(0)
	_tag.add_child(v)
	_tag_name = UI.label("", "BodyBold")
	_tag_sub = UI.label("", "Small")
	v.add_child(_tag_name)
	v.add_child(_tag_sub)
	_tag.visible = false
	_prompt = UI.hbox(16)
	_ignore(_prompt)
	add_child(_prompt)


func _build_bottom() -> void:
	_low_right = UI.panel("Hud")
	var pad: StyleBox = Look.theme.get_stylebox("panel", "Hud").duplicate()
	pad.set_content_margin_all(2)
	_low_right.add_theme_stylebox_override("panel", pad)
	_ignore(_low_right)
	add_child(_low_right)
	_low_right.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 16)
	_low_right.grow_horizontal = GROW_DIRECTION_BEGIN
	_low_right.grow_vertical = GROW_DIRECTION_BEGIN
	var row := UI.hbox(0)
	_low_right.add_child(row)
	_look_back = UI.icon("prev", func() -> void: look_back_pressed.emit(), "Look back at earlier steps")
	_look_back.visible = false
	row.add_child(_look_back)
	_hint_button = UI.icon("hint", func() -> void: hint_pressed.emit(), "Ask Dot for a clue")
	row.add_child(_hint_button)
	_flag = UI.icon("flag", func() -> void: give_up_pressed.emit(), "I give up on this step")
	row.add_child(_flag)
	_bag_panel = UI.panel("Hud")
	_ignore(_bag_panel)
	add_child(_bag_panel)
	_bag = UI.hbox(8)
	_bag_panel.add_child(_bag)
	_bag_panel.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, 16)
	_bag_panel.grow_vertical = GROW_DIRECTION_BEGIN
	_bag_panel.visible = false
	_toasts = UI.vbox(8)
	_ignore(_toasts)
	add_child(_toasts)
	_toasts.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 80)
	_toasts.grow_horizontal = GROW_DIRECTION_BOTH
	_toasts.grow_vertical = GROW_DIRECTION_BEGIN
	_toasts.alignment = BoxContainer.ALIGNMENT_END
	_tag.z_index = 1                      # what the mouse points at is never under a message
	_prompt.z_index = 1


## The computer icon is for a free mouse. Without one, a key opens it.
func bar(on: bool, tablet_open: bool) -> void:
	_tablet_on = tablet_open
	dock.computer.visible = on
	dock.menu.visible = on
	for b in [_hint_button, _flag, _look_back]:
		b.mouse_filter = MOUSE_FILTER_STOP if on else MOUSE_FILTER_IGNORE
	get_node("Task").mouse_filter = MOUSE_FILTER_STOP if on and not tablet_open else MOUSE_FILTER_IGNORE
	dock.computer.add_theme_color_override("icon_normal_color", Look.CYAN if tablet_open else Look.MUTED)
	_place()


func _place() -> void:
	dock.menu.icon = Icon.tex("cross" if _mode == "panel" else "menu")
	dock.menu.tooltip_text = "Step back from the panel" if _mode == "panel" else "Menu"
	_low_right.visible = _mode in ["walk", "panel"] and not _coached and not _card_on
	_look_back.visible = _can_look_back


func can_look_back(yes: bool) -> void:
	if yes != _can_look_back:
		_can_look_back = yes
		_place()


func _build_ride() -> void:
	_ride = UI.panel("Hud")
	_ignore(_ride)
	add_child(_ride)
	_ride.custom_minimum_size.x = 520
	_ride.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 40)
	_ride.grow_horizontal = GROW_DIRECTION_BOTH
	_ride.grow_vertical = GROW_DIRECTION_BEGIN
	var v := UI.vbox(4)
	_ride.add_child(v)
	var h := UI.hbox(8)
	v.add_child(h)
	_ride_title = UI.label("", "Small", Look.CYAN)
	h.add_child(_ride_title)
	h.add_child(UI.fill())
	_skip = UI.icon("last", func() -> void: skip_pressed.emit(), "Skip. Hold the mouse button to go faster", 28)
	h.add_child(_skip)
	_ride_text = UI.label("", "Body", Color.TRANSPARENT, true)
	v.add_child(_ride_text)
	_ride.visible = false


# ------------------------------------------------------------------ what the level calls

func task(title: String, items: Array) -> void:
	_task_title.text = title
	UI.clear(_task_list)
	for i in items:
		var h := UI.hbox(8)
		h.add_child(Icon.rect("check" if i.ok else "todo", Look.GREEN if i.ok else Look.MUTED, 1))
		var l := UI.label(i.text, "Body", Look.MUTED if i.ok else Look.TEXT, true)
		h.add_child(l)
		_task_list.add_child(h)
	_done = items.filter(func(x: Dictionary) -> bool: return x.ok).size()
	_total = items.size()
	_plain_title = title
	_fit_task()


## On the wall panel the task shrinks to one line, so it never covers a socket.
func compact(on: bool) -> void:
	_small = on
	_fit_task()


func _fit_task() -> void:
	var p: Control = get_node("Task")
	var single := _total == 1 and _task_list.get_child_count() == 1
	_task_list.visible = not _small
	_task_title.autowrap_mode = TextServer.AUTOWRAP_OFF if _small else TextServer.AUTOWRAP_WORD_SMART
	_task_title.custom_minimum_size.x = 0 if _small else 268
	p.custom_minimum_size.x = 0 if _small else 288
	_task_title.text = _plain_title if not _small or single else "%s   %d / %d done" % [tr(_plain_title), _done, _total]
	p.position.y = 8 if _small else 16
	_corner.offset_top = 8 if _small else 16
	p.reset_size.call_deferred()


func coached(on: bool) -> void:
	_coached = on
	get_node("Task").visible = not on
	_place()


## Moves messages up so they sit above the training card.
func lift(height: float) -> void:
	_toasts.offset_bottom = -(height + above + 32.0)
	_toasts.offset_top = _toasts.offset_bottom


## Makes room for Dot's card: messages go above it. Height 0: no card.
func helped(height: float) -> void:
	lift(height if height > 0.0 else 24.0)
	if _card_on != (height > 0.0):
		_card_on = height > 0.0
		_place()


## Keeps messages clear of the open tablet.
func shift(on: bool) -> void:
	_toasts.anchor_left = (0.5 + (Tablet.W + 32.0) / size.x / 2.0) if on else 0.5
	_toasts.anchor_right = _toasts.anchor_left
	get_node("Task").modulate.a = 0.0 if on else 1.0


func money(v: int) -> void:
	if v == _shown_money:
		return
	if _shown_money >= 0:
		_money.pivot_offset = _money.size / 2
		_money.modulate = Look.GREEN if v > _shown_money else Look.RED
		create_tween().tween_property(_money, "modulate", Color.WHITE, 0.5)
	_shown_money = v
	_money.text = str(v)


func clock(seconds: float) -> void:
	_clock.text = "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


func patience(ratio: float, complaints: int, most: int) -> void:
	if not _patience_box.visible or _strikes.get_meta("n", -1) != complaints:
		_patience_box.visible = true
		_strikes.set_meta("n", complaints)
		UI.clear(_strikes)
		for i in most:
			_strikes.add_child(Icon.rect("cross" if i < complaints else "todo", Look.RED if i < complaints else Look.METAL, 1))
	_patience.value = ratio
	var c := Look.GREEN if ratio > 0.5 else (Look.AMBER if ratio > 0.25 else Look.RED)
	if _patience.get_meta("c", Color.BLACK) != c:
		_patience.set_meta("c", c)
		_patience.add_theme_stylebox_override("fill", Look.box(c, c, 0, 0, 0))


## `acts`: what a click does here, as [["use", "Plug in"], ...]. Empty when the keys are shown instead.
func tag(title: String, sub: String, at: Vector2, acts := []) -> void:
	var lines := [sub] if sub != "" else []
	for a in acts:
		var what := tr(a[1])
		lines.append(("Right-click to " if a[0] == "unplug" else "Click to ") + what.left(1).to_lower() + what.substr(1))
	sub = "\n".join(lines)
	_tag.visible = title != ""
	if not _tag.visible:
		return
	if _tag_name.text != title or _tag_sub.text != sub:
		_tag_name.text = title
		_tag_sub.text = sub
		_tag_sub.visible = sub != ""
		_tag.reset_size()
	_tag.position = (at + Vector2(24, 20)).clamp(Vector2(8, 8), size - _tag.size - Vector2(8, 8))


## What the keys do, for players who look around with the mouse: [["use", "Plug in"], ...].
func prompts(list: Array) -> void:
	_prompt.visible = not list.is_empty()
	_prompt.position = Vector2((size.x - _prompt.size.x) / 2, size.y / 2 + 96)
	var sig := str(list)
	if _prompt.get_meta("sig", "") == sig:
		return
	_prompt.set_meta("sig", sig)
	UI.clear(_prompt)
	for p in list:
		var h := UI.hbox(8)
		_ignore(h)
		for k in caps(p[0], false):
			h.add_child(keycap(k))
		var l := UI.label(p[1], "Small", Look.TEXT)
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Look.BG)
		h.add_child(l)
		_prompt.add_child(h)


## What to press for an action. With a free mouse the mouse button comes first.
static func caps(action: String, clicks: bool) -> Array:
	if not Game.ACTIONS.has(action):
		return [action]
	var k := Game.key_name(action)
	if clicks and action in ["use", "unplug"]:
		return ["CLICK" if action == "use" else "RIGHT CLICK", k]
	return [k]


static func keycap(k: String) -> PanelContainer:
	var p := UI.panel()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var s := Look.box(Color.TRANSPARENT, Look.MUTED, 1, 2, 6)
	s.content_margin_top = 0
	s.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	p.add_child(UI.raw(k.capitalize(), "Small", Look.TEXT))
	return p


## kind: ok, info, warn or error. Each has its own icon as well as its own color.
func toast(what: String, tip := "", kind := "info", seconds := 4.5) -> void:
	var c: Color = {"ok": Look.GREEN, "info": Look.CYAN, "warn": Look.AMBER, "error": Look.RED}[kind]
	var p := UI.panel()
	_ignore(p)
	p.add_theme_stylebox_override("panel", Look.box(Color("0B1516e6"), Color.TRANSPARENT, 0, 4, 10))
	p.custom_minimum_size.x = 440
	var h := UI.hbox(12)
	p.add_child(h)
	h.add_child(Icon.rect({"ok": "check", "info": "packet", "warn": "warn", "error": "cross"}[kind], c, 1))
	var v := UI.vbox(2)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UI.label(what, "Body", Color.TRANSPARENT, true))
	if tip != "":
		v.add_child(UI.label(tip, "Small", Color.TRANSPARENT, true))
	for old in _toasts.get_children():      # the same message twice is only noise
		if old.get_meta("what", "") == what:
			_toasts.remove_child(old)
			old.queue_free()
	p.set_meta("what", what)
	while _toasts.get_child_count() > 1:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	_toasts.add_child(p)
	p.modulate.a = 0.0
	var t := p.create_tween()
	t.tween_property(p, "modulate:a", 1.0, 0.14)
	t.tween_interval(seconds)
	t.tween_property(p, "modulate:a", 0.0, 0.25)
	t.tween_callback(p.queue_free)


func bag(items: Array) -> void:
	_bag_panel.visible = not items.is_empty()
	UI.clear(_bag)
	if items.is_empty():
		return
	_bag.add_child(UI.label("Carrying", "Small"))
	for i in items:
		_bag.add_child(Icon.rect(i, Look.CYAN))
	_bag_panel.reset_size.call_deferred()


func ride(title: String, text: String, color := Look.CYAN) -> void:
	_ride.visible = title != ""
	_ride_title.text = title
	_ride_title.add_theme_color_override("font_color", color)
	_ride_text.text = text


## walk shows the crosshair, panel and ride do not.
func mode(m: String) -> void:
	_mode = m
	_cross.visible = m == "walk" and int(Game.settings.mouse) == 1
	_place()
	get_node("Task").visible = m != "ride" and not _coached
	compact(m == "panel")
	_toasts.visible = m != "ride"
	if m != "walk" and m != "panel":
		_tag.visible = false
		_prompt.visible = false
