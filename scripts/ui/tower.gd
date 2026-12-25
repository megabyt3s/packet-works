extends Control
## Floor select: the tower on the left, the elevator buttons on the right.

const ENDLESS := 6

var _view := PixelView.new()
var _tower := TowerModel.new()
var _picked := 0
var _rows := {}
var _detail: VBoxContainer
var _money: Label
var _cam_y := 2.0


func _ready() -> void:
	theme = Look.theme
	add_child(_view)
	_view.world.add_child(_tower)
	_tower.rain()
	_view.cam.fov = 48
	for i in TowerModel.COUNT:
		var state := "locked"
		if i < ENDLESS:
			state = "done" if Game.is_done(i) else ("open" if Game.is_open(i) else "locked")
		elif Game.is_open(ENDLESS):
			state = "done" if int(Game.progress.best_floor) >= i else "open"
		_tower.set_floor(i, state)
	for i in ENDLESS + 1:                 # start on the newest open floor
		if Game.is_open(i):
			_picked = i
	_build()
	_select(_picked, false)
	_cam_y = _goal_y()
	Sfx.music("title", -15.0)


func _build() -> void:
	var top := UI.hbox(12)
	add_child(top)
	top.set_anchors_and_offsets_preset(PRESET_TOP_LEFT, PRESET_MODE_MINSIZE, 24)
	top.add_child(UI.button("MENU", func() -> void: Game.go("title"), "power"))
	top.add_child(UI.button("UPGRADES", _upgrades, "shop"))
	var purse := UI.panel("Hud")
	var ph := UI.hbox(8)
	purse.add_child(ph)
	ph.add_child(Icon.rect("coin", Look.AMBER))
	_money = UI.raw(str(int(Game.progress.money)), "MonoBig", Look.AMBER)
	ph.add_child(_money)
	top.add_child(purse)

	# Elevator panel.
	var p := UI.panel()
	p.add_theme_stylebox_override("panel", Look.box(Color("2A3638"), Look.METAL, 3, 12, 20, 6))
	add_child(p)
	p.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE, PRESET_MODE_MINSIZE, 24)
	p.offset_left = -484
	p.grow_horizontal = GROW_DIRECTION_BEGIN
	var v := UI.vbox(8)
	p.add_child(v)
	var h := UI.panel("Inset")
	v.add_child(h)
	var hl := UI.label("SELECT A FLOOR", "Crt", Look.AMBER)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(hl)
	for i in range(ENDLESS, -1, -1):
		var b := _row(i)
		v.add_child(b)
		_rows[i] = b
	var d := UI.panel("Inset")
	d.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(d)
	_detail = UI.vbox(6)
	d.add_child(_detail)


func _row(i: int) -> Button:
	var open := Game.is_open(i)
	var b := UI.button("", func() -> void: _select(i))
	b.custom_minimum_size.y = 42
	b.toggle_mode = true
	b.disabled = not open
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.double_click and open and i != ENDLESS:
			Game.play_floor(i))
	var h := UI.hbox(12)
	b.add_child(h)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	h.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
	h.offset_left = 14
	h.offset_right = -14
	var n := UI.raw("T" if i == 0 else ("%d+" % i if i == ENDLESS else str(i)), "Head", Look.AMBER if open else Look.METAL)
	n.custom_minimum_size.x = 44
	h.add_child(n)
	h.add_child(UI.label("Endless floors" if i == ENDLESS else Floors.story(i).title, "BodyBold", Look.TEXT if open else Look.METAL))
	h.add_child(UI.fill())
	if not open:
		h.add_child(UI.label("LOCKED", "Sub", Look.METAL))
		h.add_child(Icon.rect("lock", Look.METAL))
	elif i == ENDLESS:
		h.add_child(UI.raw(str(int(Game.progress.best_score)), "Mono", Look.CYAN))
	elif Game.is_done(i):
		h.add_child(UI.stars(Game.stars(i)))
	else:
		h.add_child(UI.label("NEW", "Sub", Look.GREEN))
	# Hover fills the button with cyan, so the text on it has to turn dark.
	b.mouse_entered.connect(func() -> void:
		if open: h.modulate = Color(0.12, 0.2, 0.22))
	b.mouse_exited.connect(func() -> void: h.modulate = Color.WHITE)
	return b


func _select(i: int, sound := true) -> void:
	_picked = i
	for k in _rows:
		_rows[k].set_pressed_no_signal(k == i)
	_tower.select(i)
	if sound:
		Sfx.play("slide")
	UI.clear(_detail)
	var play: Button
	if i == ENDLESS:
		_detail.add_child(UI.label("Random clients, random faults, one run. Three complaints and it is over.", "Body", Color.TRANSPARENT, true))
		_detail.add_child(UI.raw("%s %d    %s %d" % [tr("Best floor"), int(Game.progress.best_floor), tr("Best score"), int(Game.progress.best_score)], "Mono", Look.CYAN))
		_detail.add_child(UI.fill())
		var row := UI.hbox(12)
		_detail.add_child(row)
		if not Game.run.is_empty():
			play = UI.button(tr("CONTINUE  %d") % int(Game.run.floor), func() -> void: Game.play_endless(false), "play", "Primary")
			play.size_flags_horizontal = SIZE_EXPAND_FILL
			row.add_child(play)
		var fresh := UI.button("NEW RUN", func() -> void: Game.play_endless(true), "play", "" if play else "Primary")
		fresh.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(fresh)
		if play == null:
			play = fresh
	else:
		var f := Floors.story(i)
		var head := UI.hbox()
		head.add_child(UI.raw(f.client, "BodyBold", Look.AMBER))
		_detail.add_child(head)
		var hard := UI.hbox(6)              # three marks, more of them filled the harder it is
		if i > 0:
			for k in 3:
				hard.add_child(Icon.rect("power" if k <= f.level else "todo", Look.CYAN if k <= f.level else Look.METAL, 1))
			hard.add_child(UI.label(["EASY", "MEDIUM", "HARD"][f.level], "Sub", Look.CYAN))
			_detail.add_child(hard)
		_detail.add_child(UI.label(f.brief, "Body", Color.TRANSPARENT, true))
		if Game.is_done(i):
			var s := float(Game.progress.floors[str(i)].time)
			_detail.add_child(UI.raw(tr("Best time %d:%02d. Faults are shuffled when you replay.") % [int(s) / 60, int(s) % 60], "Small"))
		_detail.add_child(UI.fill())
		play = UI.button("PLAY AGAIN" if Game.is_done(i) else "GO TO THIS FLOOR", func() -> void: Game.play_floor(i), "play", "Primary")
		_detail.add_child(play)
	play.grab_focus.call_deferred()


func _goal_y() -> float:
	return clampf((_picked + 0.5) * TowerModel.FH + 0.3, 2.2, 7.6)


func _process(d: float) -> void:
	_cam_y = lerpf(_cam_y, _goal_y(), 1.0 if Game.settings.reduced_motion else 1.0 - exp(-4.0 * d))
	_view.cam.position = Vector3(3.6, _cam_y + 1.0, 11.6)
	_view.cam.look_at(Vector3(1.9, _cam_y, 0))


func _upgrades() -> void:
	var m := UI.modal(self, 760)
	var top := UI.hbox()
	top.add_child(UI.label("UPGRADES", "Head", Look.CYAN))
	top.add_child(UI.fill())
	top.add_child(Icon.rect("coin", Look.AMBER))
	var purse := UI.raw(str(int(Game.progress.money)), "MonoBig", Look.AMBER)
	top.add_child(purse)
	m.box.add_child(top)
	var list := UI.vbox(8)
	m.box.add_child(list)
	_upgrade_list(list, purse)
	m.box.add_child(UI.button("DONE", func() -> void: UI.close(m.root), "check", "Primary"))
	var esc := EscCloser.new()
	esc.root = m.root
	m.root.add_child(esc)


func _upgrade_list(list: VBoxContainer, purse: Label) -> void:
	UI.clear(list)
	var about := {
		"tester": ["cable", "Cable tester", "Broken cables spark, and their name tag says so."],
		"labels": ["notes", "Label printer", "Name tags show the address of every computer."],
		"boots": ["play", "Good boots", "You walk a third faster."],
		"deal": ["coin", "Supplier deal", "Switches, routers and access points cost 15% less."],
		"mentor": ["hint", "Mentor on call", "The first full answer on every floor costs no star."],
		"charm": ["clock", "Phone voice", "Clients in the endless floors wait 25% longer."],
	}
	for id in about:
		var cost := int(Game.balance.upgrades[id].price)
		var p := UI.panel("Inset")
		list.add_child(p)
		var h := UI.hbox(14)
		p.add_child(h)
		h.add_child(Icon.rect(about[id][0], Look.CYAN, 2))
		var t := UI.vbox(0)
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(t)
		t.add_child(UI.label(about[id][1], "BodyBold"))
		t.add_child(UI.label(about[id][2], "Small", Color.TRANSPARENT, true))
		if Game.has_upgrade(id):
			h.add_child(Icon.rect("check", Look.GREEN))
			h.add_child(UI.label("OWNED", "Sub", Look.GREEN))
		else:
			var b := UI.button(str(cost), func() -> void:
				Game.progress.money = int(Game.progress.money) - cost
				Game.progress.upgrades.append(id)
				Game.save_game()
				Sfx.play("unlock")
				purse.text = str(int(Game.progress.money))
				_money.text = purse.text
				_upgrade_list(list, purse), "coin", "Primary")
			b.custom_minimum_size.x = 112
			b.disabled = int(Game.progress.money) < cost
			h.add_child(b)
