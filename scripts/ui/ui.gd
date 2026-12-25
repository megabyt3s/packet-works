class_name UI
extends RefCounted
## Small helpers so every screen builds its controls the same way.

static func label(text: String, style := "Body", color := Color.TRANSPARENT, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = style
	if color.a > 0.0:
		l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Text that is data (names, addresses), so the translator leaves it alone.
static func raw(text: String, style := "Mono", color := Color.TRANSPARENT) -> Label:
	var l := label(text, style, color)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


static func button(text: String, action: Callable, icon := "", style := "") -> Button:
	var b := Button.new()
	b.text = text
	if style != "":
		b.theme_type_variation = style
	if icon != "" and (text == "" or icon == "coin"):     # words or an icon, not both. Prices keep their coin
		b.icon = Icon.tex(icon)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	voice(b)
	if action.is_valid():
		b.pressed.connect(action)
	return b


## A bare icon to click. The tooltip says in words what it does. It never takes the keyboard away from walking.
static func icon(name: String, action: Callable, tip := "", edge := 36) -> Button:
	var b := button("", action, name)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(edge, edge)
	var none := Look.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 4, 2)
	b.add_theme_stylebox_override("normal", none)
	b.add_theme_stylebox_override("disabled", none)
	b.add_theme_stylebox_override("hover", Look.box(Color("FFFFFF1c"), Color.TRANSPARENT, 0, 4, 2))
	b.add_theme_stylebox_override("pressed", Look.box(Color("FFFFFF30"), Color.TRANSPARENT, 0, 4, 2))
	b.add_theme_color_override("icon_normal_color", Look.MUTED)
	b.add_theme_color_override("icon_hover_color", Look.TEXT)
	b.add_theme_color_override("icon_pressed_color", Look.TEXT)
	b.add_theme_color_override("icon_disabled_color", Color("8FAAA640"))
	return b


## Hover and click sounds for any button.
static func voice(b: BaseButton) -> void:
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			Sfx.play("hover"))
	b.focus_entered.connect(func() -> void: Sfx.play("hover", 1.1))
	b.pressed.connect(func() -> void: Sfx.play("click"))


static func vbox(gap := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v


static func hbox(gap := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	return h


static func panel(style := "") -> PanelContainer:
	var p := PanelContainer.new()
	if style != "":
		p.theme_type_variation = style
	return p


static func gap(h := 8, w := 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func fill() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func scroll(content: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.follow_focus = true
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(content)
	return s


static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


## Row of stars. Earned ones are filled, the others are outlines.
static func stars(count: int, zoom := 2, total := 3) -> HBoxContainer:
	var h := hbox(4)
	for i in total:
		h.add_child(Icon.rect("star" if i < count else "star_off", Look.AMBER if i < count else Look.METAL, zoom))
	return h


static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


## Dark layer over the screen with one panel in the middle. Returns {root, box}.
static func modal(parent: Control, width: float, style := "", dim := 0.62) -> Dictionary:
	var root := Control.new()
	root.theme = Look.theme
	parent.add_child(root)
	full(root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.045, dim)
	root.add_child(shade)
	full(shade)
	var mid := CenterContainer.new()
	root.add_child(mid)
	full(mid)
	var p := panel(style)
	p.custom_minimum_size.x = width
	mid.add_child(p)
	var v := vbox(12)
	p.add_child(v)
	# With large text a card can get taller than the window. Then the whole card shrinks to fit.
	var fit := func() -> void:
		var k := minf(1.0, (root.size.y - 24.0) / maxf(p.size.y, 1.0))
		mid.scale = Vector2.ONE * k
		mid.pivot_offset = mid.size / 2
		if k < 1.0:                       # a tall card also makes `mid` taller, so its middle is not the screen's
			mid.pivot_offset.y = (root.size.y / 2 - mid.size.y / 2 * k) / (1.0 - k)
	p.resized.connect(fit)
	mid.resized.connect(fit)
	pop(p)
	return {"root": root, "box": v, "panel": p}


## Short entrance: slides up and fades in.
static func pop(c: Control, from := 18.0) -> void:
	if Game.settings.reduced_motion:
		return
	c.modulate.a = 0.0
	var t := c.create_tween().set_parallel()
	t.tween_property(c, "modulate:a", 1.0, 0.16)
	var holder := c.get_parent()
	if holder is CenterContainer:
		holder.position.y = from
		t.tween_property(holder, "position:y", 0.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func close(root: Control) -> void:
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := root.create_tween()
	t.tween_property(root, "modulate:a", 0.0, Game.motion(0.12))
	t.tween_callback(root.queue_free)


static func focus_first(n: Node) -> void:
	for b in n.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and not b.disabled:
			b.grab_focus.call_deferred()
			return
