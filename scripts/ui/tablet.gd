class_name Tablet
extends Control
## The technician's handheld. Slides in from the left. Each app builds its page from the level's state.

const W := 640.0
const APPS := [["tickets", "Tickets"], ["shop", "Shop"], ["config", "Config"], ["terminal", "Terminal"],
	["packet", "Packet"], ["map", "Map"], ["guide", "Guide"], ["notes", "Notes"]]

var level
var is_open := false
var app := "config"
var picked := ""                       # device selected in Config

var _case: Panel
var _page: VBoxContainer
var _title: Label
var _tabs := {}
var spots := {}                        # buttons and fields the training can point at
var _tween: Tween
var _log: Array = []                   # terminal lines: [text, color]
var _from := ""                        # computer the terminal runs on
var _history: Array = []
var _hist := 0
var _step := 0
var _dirty := false
var _editing := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	theme = Look.theme
	UI.full(self)
	_case = Panel.new()
	add_child(_case)
	_case.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	_case.offset_top = 16
	_case.offset_bottom = -16
	_case.offset_left = -W - 40
	_case.offset_right = -40
	var plastic := Look.box(Look.BEIGE.darkened(0.12), Look.BEIGE, 2, 12, 0, 4)
	_case.add_theme_stylebox_override("panel", plastic)
	# Brand and vents on the case.
	_case.draw.connect(func() -> void:
		var s := _case.size
		for i in 7:
			_case.draw_rect(Rect2(s.x - 150 + i * 14, s.y - 24, 8, 10), Look.BEIGE_DARK)
		_case.draw_string(Look.pixel_bold, Vector2(24, s.y - 12), "FIELDMATE 94", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("6B6350"))
		_case.draw_rect(Rect2(206, s.y - 23, 8, 8), Look.GREEN))
	var bezel := Panel.new()
	bezel.add_theme_stylebox_override("panel", Look.box(Color("1B1D1B"), Look.BEIGE_DARK, 2, 8, 0))
	_case.add_child(bezel)
	bezel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bezel.offset_left = 16
	bezel.offset_right = -16
	bezel.offset_top = 16
	bezel.offset_bottom = -34
	var glass := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/phosphor.gdshader")
	m.set_shader_parameter("motion", 0.0 if Game.settings.reduced_motion else 1.0)
	glass.material = m
	bezel.add_child(glass)
	glass.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
	var v := UI.vbox(8)
	bezel.add_child(v)
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 20)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	v.add_child(tabs)
	for a in APPS:
		var b := UI.icon(a[0], func() -> void: open(a[0]), a[1], 40)
		b.toggle_mode = true
		b.add_theme_color_override("icon_pressed_color", Look.CYAN)
		b.add_theme_color_override("icon_hover_pressed_color", Look.CYAN)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.add_child(b)
		_tabs[a[0]] = b
		spots["app:" + a[0]] = b
	var head := UI.hbox()
	v.add_child(head)
	_title = UI.label("", "Head", Look.CYAN)
	head.add_child(_title)
	head.add_child(UI.fill())
	spots.close = UI.icon("cross", close, "Close  (%s)" % Game.key_name("tablet"), 32)
	head.add_child(spots.close)
	v.add_child(HSeparator.new())
	_page = UI.vbox(8)
	_page.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_page)
	level.changed.connect(_on_changed)
	_case.visible = false
	resized.connect(_fit)
	_fit()


## Full height in a small window, but never taller than a page needs.
func _fit() -> void:
	var edge := maxf(16.0, (size.y - 760.0) / 2)
	_case.offset_top = edge
	_case.offset_bottom = -edge


func covers(at: Vector2) -> bool:
	return _case.get_global_rect().has_point(at)


func toggle() -> void:
	if is_open:
		close()
	else:
		open(app)


func open(which := "", device := "") -> void:
	if level.mode == "ride" or level.phase == "done":
		return
	if which != "":
		app = which
	if device != "":
		picked = device
	level.drop_cable()
	if not is_open:
		is_open = true
		_case.visible = true
		Sfx.play("open")
		_slide(20.0)
		level._start_glide()
	level._update_mouse()
	_build()


func close() -> void:
	if not is_open:
		return
	is_open = false
	Sfx.play("close")
	get_viewport().gui_release_focus()
	_slide(-W - 40)
	level._start_glide()
	level._update_mouse()


func _slide(x: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	var t: float = Game.motion(0.22)
	_tween.tween_property(_case, "offset_left", x, t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_case, "offset_right", x + W, t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if x < 0.0:
		_tween.chain().tween_callback(func() -> void: _case.visible = false)


## The tablet key works even while a button or text field has the focus.
func _input(e: InputEvent) -> void:
	if e.is_action_pressed("tablet") and not e.is_echo() and level.menus == 0 and level.mode in ["walk", "panel"]:
		get_viewport().set_input_as_handled()
		toggle()


func _on_changed() -> void:
	if is_open and not _editing and not _dirty:
		_dirty = true
		_rebuild.call_deferred()


func _rebuild() -> void:
	_dirty = false
	if is_open and app != "terminal" and app != "guide":
		_build()


func _build() -> void:
	for a in _tabs:
		_tabs[a].set_pressed_no_signal(a == app)
	for a in APPS:
		if a[0] == app:
			_title.text = a[1]
	UI.clear(_page)
	for k in spots.keys():
		if not k.begins_with("app:") and k != "close":
			spots.erase(k)
	match app:
		"tickets": _tickets()
		"shop": _shop()
		"config": _config()
		"terminal": _terminal()
		"packet": _packet()
		"map": _map()
		"guide": Guide.fill(_page)
		"notes": _notes()


func _scroller() -> VBoxContainer:
	var v := UI.vbox(8)
	_page.add_child(UI.scroll(v))
	return v


# ------------------------------------------------------------------ Tickets

func _tickets() -> void:
	var v := _scroller()
	var f: Dictionary = level.f
	v.add_child(UI.raw(f.client, "BodyBold", Look.AMBER))
	v.add_child(UI.label(f.brief, "Body", Color.TRANSPARENT, true))
	v.add_child(UI.gap(4))
	v.add_child(UI.label("REQUESTS", "Sub"))
	for i in f.goals.size():
		var g: Dictionary = f.goals[i]
		var p := UI.panel("Inset")
		v.add_child(p)
		var h := UI.hbox(10)
		p.add_child(h)
		var ok: bool = level.goals_ok[i]
		h.add_child(Icon.rect("check" if ok else ("warn" if level.phase == "fix" else "todo"), Look.GREEN if ok else (Look.AMBER if level.phase == "fix" else Look.MUTED)))
		var l := UI.label(g.text, "Body", Color.TRANSPARENT, true)
		h.add_child(l)
		var b := UI.button("TEST", func() -> void: level.test_and_ride(g.src, g.target, g.service), "play", "" if ok else "Primary")
		h.add_child(b)
		spots["test:%d" % i] = b
	v.add_child(UI.gap(4))
	var job := Jobs.of(f)
	v.add_child(UI.label("THE PLAN", "Sub"))
	v.add_child(UI.label(job.why, "Body", Color.TRANSPARENT, true))
	v.add_child(Cards.steps(job.plan, "Body", Look.AMBER))
	v.add_child(UI.gap(4))
	v.add_child(UI.label("ADDRESS PLAN", "Sub"))
	v.add_child(_plan())


## The sheet the client gave you: which device should have which settings.
func _plan() -> Control:
	var p := UI.panel("Paper")
	p.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Color("A89C78"), 2, 4, 12))
	var v := UI.vbox(4)
	p.add_child(v)
	var f: Dictionary = level.f
	var ids: Array = f.plan.keys()
	ids.sort()
	for id in ids:
		var c: Dictionary = f.plan[id]
		var name := _name_of(id)
		var bits: Array[String] = []
		if c.get("ip", "") != "" and not c.get("dhcp", false):
			bits.append("IP " + c.ip)
			if c.gw != "":
				bits.append("GATEWAY " + c.gw)
			if c.dns != "":
				bits.append("DNS " + c.dns)
		if c.get("dhcp", false):
			bits.append(tr("gets its address by itself (DHCP)"))
		if c.has("ifaces"):
			for i in c.ifaces.size():
				if c.ifaces[i].ip != "":
					bits.append("P%d %s" % [i + 1, c.ifaces[i].ip])
		for r in c.get("routes", []):
			bits.append(tr("ROUTE to %s, hand to %s") % [r.net, r.via])
		if c.has("ssid") and _kind_of(id) == "ap":
			bits.append(tr("WI-FI NAME %s, PASSWORD %s") % [c.ssid, c.key])
		for s in c.get("services", {}):
			if c.services[s]:
				bits.append(tr("%s service on") % s.to_upper())
		for n in c.get("records", {}):
			bits.append("%s = %s" % [n, c.records[n]])
		if bits.is_empty():
			continue
		var h := UI.hbox(8)
		var n := UI.raw(name, "InkMono", Color("7A4A1E"))
		n.custom_minimum_size.x = 104
		n.size_flags_vertical = SIZE_SHRINK_BEGIN
		h.add_child(n)
		var t := UI.raw("\n".join(bits), "InkMono")
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(t)
		v.add_child(h)
	v.add_child(UI.raw(tr("MASK is always 255.255.255.0"), "InkMono", Color("6B6350")))
	return p


func _name_of(id: String) -> String:
	if level.sim.devices.has(id):
		return level.sim.devices[id].name
	for b in level.f.buy:
		if b.id == id:
			return b.name
	return id


func _kind_of(id: String) -> String:
	return level.sim.devices[id].type if level.sim.devices.has(id) else id.rstrip("0123456789")


# ------------------------------------------------------------------ Shop

func _shop() -> void:
	var v := _scroller()
	var h := UI.hbox(8)
	h.add_child(UI.label("Your credits", "Body"))
	h.add_child(Icon.rect("coin", Look.AMBER))
	h.add_child(UI.raw(str(level.money), "MonoBig", Look.AMBER))
	v.add_child(h)
	var about := {
		"switch": ["Switch", "Joins devices in one room. 8 ports. Goes in a panel bay."],
		"router": ["Router", "Joins two networks. 4 ports. Goes in a panel bay."],
		"ap": ["Access point", "Makes Wi-Fi. Goes on a wall bracket."],
	}
	for t in about:
		if t == "ap" and level.f.ap_spot == "":
			continue
		var p := UI.panel("Inset")
		v.add_child(p)
		var row := UI.hbox(12)
		p.add_child(row)
		row.add_child(Icon.rect(t, Look.CYAN, 3))
		var txt := UI.vbox(2)
		txt.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(txt)
		txt.add_child(UI.label(about[t][0], "BodyBold"))
		txt.add_child(UI.label(about[t][1], "Small", Color.TRANSPARENT, true))
		var b := UI.button(tr("BUY  %d") % Game.price(t), func() -> void: level.buy(t), "coin", "Primary")
		b.disabled = level.money < Game.price(t)
		b.custom_minimum_size.x = 136
		row.add_child(b)
		spots["buy:" + t] = b
	v.add_child(UI.label(tr("Cable is charged when you plug it in: %d per cable. Unplugging refunds it.") % Game.price("cable"), "Small", Color.TRANSPARENT, true))
	v.add_child(UI.gap(4))
	v.add_child(UI.label("YOU ARE CARRYING", "Sub"))
	if level.bag.is_empty():
		v.add_child(UI.label("Nothing. Bought gear shows up here until you mount it.", "Small", Color.TRANSPARENT, true))
	for i in level.bag.size():
		var g: Dictionary = level.bag[i]
		var row := UI.hbox(10)
		v.add_child(row)
		row.add_child(Icon.rect(g.type, Look.RED if g.dead else Look.TEXT))
		row.add_child(UI.label(tr(about[g.type][0]) + ("  -  " + tr("burnt out") if g.dead else ""), "Body"))
		row.add_child(UI.fill())
		spots["return"] = UI.button(tr("RETURN  +%d") % Game.price(g.type), func() -> void: level.sell(i), "coin")
		row.add_child(spots["return"])


# ------------------------------------------------------------------ Config

func _config() -> void:
	var sim: NetSim = level.sim
	var list := sim.devices.values().filter(func(d: Dictionary) -> bool: return not d.type in ["jack"])
	if not sim.devices.has(picked):
		picked = list[0].id
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	_page.add_child(flow)
	for d in list:
		var b := UI.button(d.name, func() -> void:
			picked = d.id
			_build(), d.type)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.toggle_mode = true
		b.button_pressed = d.id == picked
		b.focus_mode = FOCUS_NONE
		flow.add_child(b)
		spots["dev:" + d.id] = b
	var v := _scroller()
	var d: Dictionary = sim.devices[picked]
	if not d.power or d.dead:
		v.add_child(_notice("power", tr("%s is off or burnt out. Check it on the wall panel.") % d.name))
	match d.type:
		"switch":
			v.add_child(UI.label("A switch needs no settings. Plug devices in and it learns who is where.", "Body", Color.TRANSPARENT, true))
			v.add_child(UI.label("PORTS", "Sub"))
			for i in d.ports:
				v.add_child(_port_line(d, i))
		"router":
			v.add_child(UI.label("Give each port an address on the network it is plugged into.", "Small", Color.TRANSPARENT, true))
			for i in d.ifaces.size():
				v.add_child(_field("P%d" % (i + 1), d.ifaces[i].ip, "192.168.1.1", "ip", func(s: String) -> void: d.ifaces[i].ip = s))
			v.add_child(UI.gap(4))
			v.add_child(UI.label("ROUTES TO OTHER NETWORKS", "Sub"))
			for i in d.routes.size():
				var r: Dictionary = d.routes[i]
				var row := UI.hbox(6)
				row.add_child(_spot("net%d" % i, _edit(r.net, "192.168.3.0", "ip", func(s: String) -> void: r.net = s)))
				row.add_child(UI.label("hand to", "Small"))
				row.add_child(_spot("via%d" % i, _edit(r.via, "10.0.0.2", "ip", func(s: String) -> void: r.via = s)))
				row.add_child(UI.button("", func() -> void:
					d.routes.remove_at(i)
					level.refresh(), "cross"))
				v.add_child(row)
			spots["route:add"] = UI.button("ADD ROUTE", func() -> void:
				d.routes.append({"net": "", "mask": Floors.M, "via": ""})
				level.refresh(), "map")
			v.add_child(spots["route:add"])
		"ap":
			v.add_child(_field("WI-FI NAME", d.ssid, "NAME", "text", func(s: String) -> void: d.ssid = s))
			v.add_child(_field("PASSWORD", d.key, "password", "text", func(s: String) -> void: d.key = s))
			v.add_child(UI.label("Laptops only join when both match exactly.", "Small", Color.TRANSPARENT, true))
		"box":
			v.add_child(_notice("warn", tr("ACCESS DENIED. This device is not in the inventory.")))
			v.add_child(UI.raw("vendor   : -\nuptime   : 3,914 days\naddress  : %s\nmode     : LISTEN" % d.ifaces[0].ip, "Mono", Look.RED))
		_:
			_host_page(v, d)


func _host_page(v: VBoxContainer, d: Dictionary) -> void:
	if d.type in ["pc", "laptop"]:
		var c := CheckButton.new()
		c.text = "GET ADDRESS BY ITSELF (DHCP)"
		c.button_pressed = d.dhcp
		UI.voice(c)
		c.toggled.connect(func(on: bool) -> void:
			d.dhcp = on
			level.refresh())
		v.add_child(c)
		spots["dhcp"] = c
	if d.dhcp:
		var cfg: Dictionary = level.sim.host_config(d.id)
		var shown := tr("no address yet") if cfg.is_empty() else "IP       %s\nMASK     %s\nGATEWAY  %s\nFROM     %s" % [cfg.ip, cfg.mask, cfg.gw, level.sim.devices[cfg.from].name]
		v.add_child(UI.raw(shown, "Mono", Look.CYAN))
	else:
		v.add_child(_field("IP", d.ifaces[0].ip, "192.168.1.10", "ip", func(s: String) -> void: d.ifaces[0].ip = s))
		v.add_child(_field("MASK", d.ifaces[0].mask, "255.255.255.0", "mask", func(s: String) -> void: d.ifaces[0].mask = s))
		v.add_child(_field("GATEWAY", d.gw, "192.168.1.1", "ip", func(s: String) -> void: d.gw = s))
		v.add_child(_field("DNS", d.dns, tr("only for website names"), "ip", func(s: String) -> void: d.dns = s))
	if d.type == "laptop":
		v.add_child(UI.raw("WI-FI    %s\nPASSWORD %s" % [d.ssid, d.key], "Mono", Look.MUTED))
	if d.type == "server" and not d.services.is_empty():
		v.add_child(UI.gap(4))
		v.add_child(UI.label("SERVICES", "Sub"))
		var names := {"web": "WEB  -  shows the website", "dns": "DNS  -  turns names into addresses", "dhcp": "DHCP  -  hands out addresses", "file": "FILE  -  shares files"}
		for s in d.services:
			var c := CheckButton.new()
			c.text = names[s]
			c.button_pressed = d.services[s]
			UI.voice(c)
			c.toggled.connect(func(on: bool) -> void:
				d.services[s] = on
				level.refresh())
			v.add_child(c)
			spots["service:" + s] = c
		if d.services.has("dhcp"):
			v.add_child(UI.raw(tr("First address handed out: %s") % d.pool.start, "Small"))
		if d.services.has("dns"):
			v.add_child(UI.label("NAMES THIS SERVER KNOWS", "Sub"))
			for n in d.records.keys():
				var row := UI.hbox(6)
				var nr: int = d.records.keys().find(n)
				row.add_child(_spot("name%d" % nr, _edit(n, "www.name.net", "text", func(s: String) -> void:
					if not d.records.has(n):     # Enter and leaving the field both save
						return
					var ip: String = d.records[n]
					d.records.erase(n)
					d.records[s.to_lower()] = ip)))
				row.add_child(UI.raw("=", "Mono"))
				row.add_child(_spot("ip%d" % nr, _edit(d.records[n], "192.168.2.10", "ip", func(s: String) -> void: d.records[n] = s)))
				row.add_child(UI.button("", func() -> void:
					d.records.erase(n)
					level.refresh(), "cross"))
				v.add_child(row)
			spots["record:add"] = UI.button("ADD NAME", func() -> void:
				d.records["www."] = ""
				level.refresh(), "notes")
			v.add_child(spots["record:add"])


func _port_line(d: Dictionary, i: int) -> Control:
	var l: Dictionary = level.sim.link_at(d.id, i)
	var h := UI.hbox(10)
	var on := not l.is_empty()
	h.add_child(Icon.rect("cable" if on else "todo", Look.GREEN if on else Look.METAL, 1))
	h.add_child(UI.raw("%d  %s" % [i + 1, level.sim.devices[l.b if l.a == d.id else l.a].name if on else "-"], "Mono", Look.TEXT if on else Look.MUTED))
	return h


func _notice(icon: String, text: String) -> Control:
	var h := UI.hbox(10)
	h.add_child(Icon.rect(icon, Look.AMBER))
	h.add_child(UI.label(text, "Body", Look.AMBER, true))
	return h


func _field(name: String, value: String, example: String, kind: String, save: Callable) -> Control:
	var h := UI.hbox(10)
	var l := UI.label(name, "Sub")
	l.custom_minimum_size.x = 128
	h.add_child(l)
	var e := _edit(value, example, kind, save)
	h.add_child(_spot(name, e))
	return h


## Remembers a text field, so arrows can point at it.
func _spot(name: String, edit: Control) -> Control:
	spots["field:" + name] = edit.get_child(0)
	return edit


## A text field that saves as you type and shows with an icon whether the value makes sense.
func _edit(value: String, example: String, kind: String, save: Callable) -> Control:
	var h := UI.hbox(6)
	h.size_flags_horizontal = SIZE_EXPAND_FILL
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = example
	e.size_flags_horizontal = SIZE_EXPAND_FILL
	e.select_all_on_focus = true
	e.context_menu_enabled = false
	e.max_length = 32
	h.add_child(e)
	var mark := Icon.rect("check", Look.GREEN, 1)
	h.add_child(mark)
	var judge := func(s: String) -> void:
		var good: bool = NetSim.is_ip(s) if kind == "ip" else (NetSim.is_mask(s) if kind == "mask" else s != "")
		mark.texture = Icon.tex("check" if good else "warn", 1)
		mark.modulate = Look.GREEN if good else Look.AMBER
		mark.modulate.a = 0.0 if s == "" else 1.0
	judge.call(value)
	e.text_changed.connect(func(s: String) -> void:
		Sfx.play("type")
		if kind != "text" or not example.begins_with("www"):
			save.call(s.strip_edges())
			_editing = true
			level.refresh()
			_editing = false
		judge.call(s.strip_edges()))
	if kind in ["ip", "mask"]:             # addresses have no letters, so the hint key still asks Dot
		e.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventKey and ev.is_action_pressed("hint") and not char(ev.unicode) in "0123456789.":
				level.use_hint()
				e.accept_event())
	e.text_submitted.connect(func(s: String) -> void:
		if example.begins_with("www"):
			save.call(s.strip_edges())
			level.refresh()
		e.release_focus()
		Sfx.play("good"))
	if example.begins_with("www"):
		e.focus_exited.connect(func() -> void:
			if e.text.strip_edges() != value and is_open:
				save.call(e.text.strip_edges())
				value = e.text.strip_edges()
				level.refresh())
	return h


# ------------------------------------------------------------------ Terminal

func _terminal() -> void:
	var hosts: Array = level.sim.devices.values().filter(func(d: Dictionary) -> bool: return d.type in ["pc", "laptop", "server"])
	if _from == "" or not level.sim.devices.has(_from):
		_from = level.f.goals[0].src
	var row := UI.hbox(8)
	_page.add_child(row)
	row.add_child(UI.label("Run on", "Body"))
	var pick := OptionButton.new()
	UI.voice(pick)
	pick.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for d in hosts:
		pick.add_item(d.name)
		if d.id == _from:
			pick.select(pick.item_count - 1)
	pick.item_selected.connect(func(i: int) -> void: _from = hosts[i].id)
	row.add_child(pick)
	var p := UI.panel("Inset")
	p.size_flags_vertical = SIZE_EXPAND_FILL
	_page.add_child(p)
	var out := RichTextLabel.new()
	out.scroll_following = true
	out.selection_enabled = true
	out.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	p.add_child(out)
	if _log.is_empty():
		_say("FIELDMATE 94  TERMINAL", Look.CYAN)
		_say(tr("Type help to see the commands."), Look.MUTED)
	_draw_log(out)
	var line := UI.hbox(6)
	_page.add_child(line)
	line.add_child(UI.raw(">", "MonoBig"))
	var e := LineEdit.new()
	e.size_flags_horizontal = SIZE_EXPAND_FILL
	e.placeholder_text = "ping %s" % level.f.goals[0].target
	e.context_menu_enabled = false
	line.add_child(e)
	e.text_changed.connect(func(_s: String) -> void: Sfx.play("type"))
	e.text_submitted.connect(func(s: String) -> void:
		e.clear()
		command(s)
		_draw_log(out)
		e.grab_focus.call_deferred())
	e.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventKey and ev.pressed and ev.keycode in [KEY_UP, KEY_DOWN] and not _history.is_empty():
			_hist = clampi(_hist + (-1 if ev.keycode == KEY_UP else 1), 0, _history.size() - 1)
			e.text = _history[_hist]
			e.caret_column = e.text.length()
			e.accept_event())
	e.grab_focus.call_deferred()


func _say(text: String, color := Look.TEXT) -> void:
	_log.append([text, color])
	while _log.size() > 160:
		_log.pop_front()


func _draw_log(out: RichTextLabel) -> void:
	out.clear()
	out.push_mono()
	for l in _log:
		out.push_color(l[1])
		out.add_text(l[0] + "\n")
		out.pop()
	out.pop()


## Runs one typed command. Only a few exist, and typos get a friendly answer.
func command(text: String) -> void:
	text = text.strip_edges()
	if text == "":
		return
	_history.append(text)
	_hist = _history.size()
	var sim: NetSim = level.sim
	var me: Dictionary = sim.devices[_from]
	_say("%s> %s" % [me.name, text], Look.CYAN)
	var words := text.to_lower().split(" ", false)
	match words[0]:
		"help":
			_say("ping <%s>     %s" % [tr("address"), tr("does it answer?")])
			_say("tracert <%s>  %s" % [tr("address"), tr("which routers are on the way?")])
			_say("ipconfig           %s" % tr("the address of this computer"))
			_say("clear              %s" % tr("empty this screen"))
		"clear", "cls":
			_log.clear()
		"ipconfig":
			var c := sim.host_config(_from)
			if c.is_empty() or c.ip == "":
				_say(tr("No address yet."), Look.AMBER)
			else:
				_say("IP       %s\nMASK     %s\nGATEWAY  %s\nDNS      %s" % [c.ip, c.mask, c.gw if c.gw != "" else "-", c.dns if c.dns != "" else "-"])
		"ping", "tracert":
			if words.size() < 2:
				_say(tr("Which address? Example: %s %s") % [words[0], level.f.goals[0].target], Look.AMBER)
				return
			var target := _address_of(words[1])
			var res := sim.ping(_from, target)
			if words[0] == "tracert":
				var n := 0
				for s in sim.trace(_from, target):
					n += 1
					_say("%2d  %-12s %s" % [n, s.name, s.ip])
			if res.ok:
				if words[0] == "ping":
					for i in 3:
						_say(tr("Answer from %s: hop count %d") % [res.ip, _hops(res)], Look.GREEN)
				else:
					_say(tr("Arrived."), Look.GREEN)
				Sfx.play("good")
			else:
				var why := Explain.fail(sim, res)
				_say("%s: %s" % [why.title, why.what], Look.RED)
				_say(tr("TRY: ") + why.tip, Look.AMBER)
				Sfx.play("error")
			_step = 0
			level.got_result(res)
		_:
			_say(tr("I don't know \"%s\". Type help.") % words[0], Look.AMBER)


## Lets beginners type a device name in place of an address.
func _address_of(word: String) -> String:
	for d in level.sim.devices.values():
		if d.name.to_lower() == word and d.type in NetSim.HOSTS:
			var ip: String = level.sim.host_config(d.id).get("ip", "")
			if ip != "":
				return ip
	return word


func _hops(res: Dictionary) -> int:
	return res.steps.filter(func(s: Dictionary) -> bool: return s.leg == "request" and level.sim.devices[s.to].type != "jack").size()


# ------------------------------------------------------------------ Packet View

func _packet() -> void:
	var res: Dictionary = level.last_result
	if res.is_empty():
		_page.add_child(UI.label("No packet yet. Send a test from Tickets or the Terminal, then come back to see each hop.", "Body", Look.MUTED, true))
		return
	var sim: NetSim = level.sim
	var steps: Array = res.steps.filter(func(s: Dictionary) -> bool: return sim.devices.has(s.from) and sim.devices.has(s.to))
	_step = clampi(_step, 0, maxi(steps.size() - 1, 0))
	var head := UI.panel("Inset")
	_page.add_child(head)
	var src: String = sim.devices[res.src].name if sim.devices.has(res.src) else "?"
	var leg: String = steps[_step].leg if not steps.is_empty() else "request"
	var from_ip: String = sim.host_config(res.src).get("ip", "?") if sim.devices.has(res.src) else "?"
	var ends: Array = [from_ip, res.ip] if leg != "reply" else [res.ip, from_ip]
	head.add_child(UI.raw("%s -> %s\nSOURCE       %s\nDESTINATION  %s" % [src, res.target, ends[0], ends[1]], "Mono"))
	var row := UI.hbox(8)
	_page.add_child(row)
	var back := UI.button("BACK", func() -> void:
		_step -= 1
		_build())
	back.disabled = _step <= 0
	row.add_child(back)
	var next := UI.button("NEXT HOP", func() -> void:
		_step += 1
		Sfx.play("hop")
		_build(), "play", "Primary")
	next.disabled = _step >= steps.size() - 1
	row.add_child(next)
	row.add_child(UI.fill())
	if not steps.is_empty():
		row.add_child(UI.raw("%d / %d" % [_step + 1, steps.size()], "Mono", Look.MUTED))
	var v := _scroller()
	for i in steps.size():
		if i > _step:
			break
		var s: Dictionary = steps[i]
		var c: Color = PacketRide.COLORS[s.leg]
		var bad: bool = i == steps.size() - 1 and not res.ok
		var h := UI.hbox(10)
		h.add_child(Icon.rect("cross" if bad else sim.devices[s.to].type if sim.devices[s.to].type != "jack" else "cable", Look.RED if bad else c))
		var t := UI.vbox(0)
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		t.add_child(UI.raw("%s  %s > %s" % [tr({"request": "REQUEST", "reply": "ANSWER", "dns": "NAME"}[s.leg]), sim.devices[s.from].name, sim.devices[s.to].name], "Mono", c if i == _step else Look.MUTED))
		if i == _step and not bad:
			t.add_child(UI.label(Explain.hop(sim, s), "Body", Color.TRANSPARENT, true))
		h.add_child(t)
		v.add_child(h)
	if _step >= steps.size() - 1:
		if res.ok:
			v.add_child(UI.label("The answer came home.", "BodyBold", Look.GREEN))
		elif sim.devices.has(res.at) and sim.devices.has(res.src):
			var why := Explain.fail(sim, res)
			v.add_child(UI.label(why.title, "Head", Look.RED))
			v.add_child(UI.label(why.what, "Body", Color.TRANSPARENT, true))
			v.add_child(UI.label(why.tip, "Body", Look.AMBER, true))


# ------------------------------------------------------------------ Network Map

func _map() -> void:
	_page.add_child(UI.label("Tap a device to open its settings. Wall sockets are left out.", "Small", Color.TRANSPARENT, true))
	var m := NetMap.new()
	m.sim = level.sim
	m.size_flags_vertical = SIZE_EXPAND_FILL
	m.picked.connect(func(id: String) -> void: open("config", id))
	_page.add_child(m)


# ------------------------------------------------------------------ Notes

func _notes() -> void:
	var v := _scroller()
	var past: Array = level.guide().history
	if not past.is_empty():
		v.add_child(UI.label("THIS FLOOR, STEP BY STEP", "Sub"))
		v.add_child(UI.label("Click a step to look at it again, or to repeat it.", "Small", Color.TRANSPARENT, true))
		for i in past.size():
			var b := UI.button("%d.  %s" % [i + 1, past[i].text], func() -> void: level.guide().look_at_entry(i), "", "Line")
			b.focus_mode = FOCUS_NONE
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.add_theme_font_override("font", Look.body)
			b.add_theme_font_size_override("font_size", int(16 * [0.95, 1.0, 1.15, 1.3][Game.settings.text_size]) if Game.settings.text_size > 0 else 16)
			v.add_child(b)
			spots["past:%d" % i] = b
		v.add_child(UI.gap(4))
	var known: Array = Lessons.IDEAS.keys().filter(func(k: String) -> bool: return Game.progress.ideas.has(k))
	if not known.is_empty():
		v.add_child(UI.label("QUESTIONS AND ANSWERS", "Sub"))
		v.add_child(UI.label("A check mark means you know it. A light bulb means Dot will ask you again.", "Small", Color.TRANSPARENT, true))
		known.sort_custom(func(a: String, b: String) -> bool: return Game.progress.ideas[a] == "shaky" and Game.progress.ideas[b] != "shaky")
		for k in known:
			var sure: bool = Game.progress.ideas[k] != "shaky"
			var h := UI.hbox(10)
			var mark := Icon.rect("check" if sure else "hint", Look.GREEN if sure else Look.AMBER, 1)
			mark.size_flags_vertical = SIZE_SHRINK_BEGIN
			h.add_child(mark)
			var qa := UI.vbox(2)
			qa.size_flags_horizontal = SIZE_EXPAND_FILL
			h.add_child(qa)
			if Lessons.AFTER.has(k):
				var a: Array = Lessons.AFTER[k]
				qa.add_child(UI.label(a[0], "Body", Color.TRANSPARENT, true))
				qa.add_child(UI.label("%s. %s" % a[1], "Small", Look.CYAN, true))
			else:
				qa.add_child(UI.label(Lessons.IDEAS[k].note, "Body", Color.TRANSPARENT, true))
			v.add_child(h)
		v.add_child(UI.gap(4))
	v.add_child(UI.label("ABOUT THE LAST TECHNICIAN", "Sub"))
	if Game.progress.clues.is_empty():
		v.add_child(UI.label("Nothing yet. Things you find out about the last technician end up here.", "Body", Look.MUTED, true))
	for c in Game.progress.clues:
		var p := UI.panel("Paper")
		p.add_theme_stylebox_override("panel", Look.box(Color("F2D98A"), Color("B79B4A"), 2, 4, 16, 3))
		p.add_child(UI.label(c, "Ink", Color.TRANSPARENT, true))
		v.add_child(p)
