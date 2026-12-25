class_name Talk
extends RefCounted
## A phone call over the room: portrait, name, one short line at a time. Any key or click goes on.

static var heard := {}                 # calls already played since the game started, so a restart does not repeat them


## lines: [[who, text], ...]. Returns the card, or null when there is nothing to say.
static func open(lv, part: String, replay := false) -> Control:
	var f: Dictionary = lv.f
	var lines: Array = f.talk.get(part, [])
	var id := "%s %s %s" % [f.id, f.client, part]
	if lines.is_empty() or (part == "start" and heard.has(id) and not replay):
		return null
	heard[id] = true
	var root := Control.new()
	root.theme = Look.theme
	lv.add_child(root)
	UI.full(root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.045, 0.45)
	root.add_child(shade)
	UI.full(shade)
	var p := UI.panel()
	p.add_theme_stylebox_override("panel", Look.box(Color("0E1A1Cf8"), Color("35504F"), 1, 4, 20))
	p.custom_minimum_size = Vector2(920, 176)
	root.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var h := UI.hbox(20)
	p.add_child(h)
	var face := Face.rect("dot", 6)
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(face)
	var v := UI.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var top := UI.hbox(12)
	v.add_child(top)
	var name := UI.raw("", "Head", Look.AMBER)
	top.add_child(name)
	var job := UI.raw("", "Small")
	top.add_child(job)
	top.add_child(UI.fill())
	var count := UI.raw("", "Sub", Look.MUTED)
	top.add_child(count)
	var text := UI.label("", "Body", Color.TRANSPARENT, true)
	text.add_theme_font_size_override("font_size", int(20 * [0.95, 1.0, 1.15, 1.3][Game.settings.text_size]))
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(text)
	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	var state := {"i": -1, "tween": null}
	var show := func(i: int) -> void:
		state.i = i
		var who: String = lines[i][0]
		var info := Tales.who(who, f)
		name.text = info.name
		job.text = info.job
		count.text = "%d / %d" % [i + 1, lines.size()]
		text.text = lines[i][1]
		if state.tween:
			state.tween.kill()
		face.texture = Face.tex(who, 0, 6, f.client)
		Sfx.play("ticket" if i == 0 else "hop", 1.2)
		if Game.settings.reduced_motion:
			text.visible_characters = -1
			return
		text.visible_characters = 0
		var n: int = text.text.length()
		var tw := text.create_tween()
		state.tween = tw
		tw.tween_method(func(k: float) -> void:
			if text.visible_characters < 0:
				return
			var was := text.visible_characters / 4
			text.visible_characters = int(k)
			if int(k) / 4 != was:
				Sfx.play("type", 0.8 if who == "dot" else 1.15)
				face.texture = Face.tex(who, (int(k) / 4) % 2, 6, f.client), 0.0, float(n), n / 48.0)
		tw.tween_callback(func() -> void:
			text.visible_characters = -1
			face.texture = Face.tex(who, 0, 6, f.client))
	var go := func() -> void:
		if text.visible_characters >= 0 and text.visible_characters < text.text.length():
			text.visible_characters = -1      # the first press shows the whole line
			face.texture = Face.tex(lines[state.i][0], 0, 6, f.client)
		elif state.i + 1 < lines.size():
			show.call(state.i + 1)
		else:
			UI.close(root)
	if lines.size() > 1:
		var skip := UI.button("SKIP CALL", func() -> void: UI.close(root))
		row.add_child(skip)
	var next := UI.button("NEXT", go, "play", "Primary")
	next.custom_minimum_size.x = 140
	row.add_child(next)
	shade.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			go.call())
	show.call(0)
	next.grab_focus.call_deferred()
	return root
