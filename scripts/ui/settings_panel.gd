class_name SettingsPanel
extends RefCounted
## Settings card. Opens over the title screen or the pause menu.

## `can_erase` adds the button that starts the whole game over (title screen only).
static func open(parent: Control, can_erase := false) -> Control:
	var m := UI.modal(parent, 720)
	var top := UI.hbox()
	top.add_child(UI.label("SETTINGS", "Head", Look.CYAN))
	top.add_child(UI.fill())
	top.add_child(UI.button("DONE", func() -> void: UI.close(m.root), "check", "Primary"))
	m.box.add_child(top)
	var v := UI.vbox(10)
	var s := UI.scroll(v)
	s.custom_minimum_size.y = 500
	m.box.add_child(s)
	_slider(v, "Music", "music", 0.0, 1.0)
	_slider(v, "Effects", "effects", 0.0, 1.0)
	_slider(v, "Mouse sensitivity", "sensitivity", 0.2, 2.5)
	_choice(v, "Mouse in the room", "mouse", ["Point and click", "Look around"], [0, 1])
	v.add_child(UI.label("Point and click: click things to use them, click the floor to walk, hold and drag to look. Look around: the mouse turns your head, keys do the rest.", "Small", Color.TRANSPARENT, true))
	_choice(v, "Text size", "text_size", ["Small", "Normal", "Large", "Extra large"], [0, 1, 2, 3])
	_choice(v, "Size of icons and boxes", "ui_size", ["Small", "Big"], [0, 1])
	_choice(v, "Help from Dot", "help", ["Less", "Normal", "More"], [0, 1, 2])
	v.add_child(UI.label("Less: no questions, clues only when you ask. Normal: a lot at first, less on higher floors. More: every floor like an easy one.", "Small", Color.TRANSPARENT, true))
	_check(v, "Dot talks while you work (line at the bottom)", "subtitles")
	_check(v, "Fullscreen", "fullscreen")
	_check(v, "Old monitor effect (scanlines)", "crt")
	_check(v, "Reduced motion (no shake, flicker or camera swings)", "reduced_motion")
	v.add_child(HSeparator.new())
	v.add_child(UI.label("KEYS", "Sub"))
	v.add_child(UI.label("Click a key, then press the new one.", "Small"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for a in Game.ACTIONS:
		var l := UI.label(Game.ACTION_NAMES[a], "Body")
		l.custom_minimum_size.x = 160
		grid.add_child(l)
		var b := KeyButton.new()
		b.action = a
		grid.add_child(b)
	v.add_child(UI.button("RESET KEYS", func() -> void:
		for a in Game.ACTIONS:
			Game.bind_key(a, Game.ACTIONS[a])
		for b in grid.find_children("*", "Button", false, false):
			b.show_key(), "config"))
	if can_erase:
		_erase(v)
	var esc := EscCloser.new()
	esc.root = m.root
	m.root.add_child(esc)
	return m.root


static func _row(v: Control, name: String) -> HBoxContainer:
	var h := UI.hbox(16)
	var l := UI.label(name, "Body")
	l.custom_minimum_size.x = 200
	h.add_child(l)
	v.add_child(h)
	return h


static func _save(key: String, value: Variant) -> void:
	Game.settings[key] = value
	Game.apply_settings()
	Game.save_game()


static func _slider(v: Control, name: String, key: String, low: float, high: float) -> void:
	var h := _row(v, name)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = 0.05
	s.value = Game.settings[key]
	s.custom_minimum_size.x = 300
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(s)
	var n := UI.raw("%d%%" % roundi(s.value * 100), "Mono", Look.CYAN)
	n.custom_minimum_size.x = 56
	h.add_child(n)
	s.value_changed.connect(func(x: float) -> void:
		n.text = "%d%%" % roundi(x * 100)
		_save(key, x)
		Sfx.play("hover"))


static func _check(v: Control, name: String, key: String) -> void:
	var c := CheckButton.new()
	c.text = name
	c.button_pressed = Game.settings[key]
	UI.voice(c)
	c.toggled.connect(func(on: bool) -> void: _save(key, on))
	v.add_child(c)


static func _choice(v: Control, name: String, key: String, names: Array, values: Array) -> void:
	var h := _row(v, name)
	var group := ButtonGroup.new()
	for i in names.size():
		var b := UI.button(names[i], func() -> void: _save(key, values[i]))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = Game.settings[key] == values[i]
		h.add_child(b)


## Needs two clicks, so nobody erases a save by accident.
static func _erase(v: Control) -> void:
	v.add_child(HSeparator.new())
	var state := {"sure": false}
	var b := UI.button("ERASE PROGRESS", Callable(), "warn")
	b.pressed.connect(func() -> void:
		if not state.sure:
			state.sure = true
			b.text = "SURE? CLICK AGAIN"
			Sfx.play("error")
			return
		Game.new_game()
		b.text = "Progress erased."
		b.disabled = true)
	b.focus_exited.connect(func() -> void:
		if not b.disabled:
			state.sure = false
			b.text = "ERASE PROGRESS")
	v.add_child(b)
