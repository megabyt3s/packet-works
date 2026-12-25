extends Control
## Title screen: the server room at night, the logo and the main menu.

static var booted := false             # the start-up text only plays once per launch

var _view := PixelView.new()
var _room: Room
var _t := 0.0
var _menu: VBoxContainer


func _ready() -> void:
	theme = Look.theme
	add_child(_view)
	_room = StageSet.build(_view, Floors.story(5)).room
	_room.set_mood(0.62)
	_view.cam.fov = 58
	_drift()
	_shade()
	_build_menu()
	Sfx.music("title", -13.0)
	if not booted and not Game.testing:
		booted = true
		_boot()
	else:
		UI.focus_first(_menu)


func _shade() -> void:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color(0.02, 0.05, 0.055, 0.94), Color(0.02, 0.05, 0.055, 0.0)])
	g.fill_to = Vector2(1, 0)
	g.width = 64
	g.height = 4
	var r := TextureRect.new()
	r.texture = g
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(r)
	r.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	r.offset_right = 820


func _build_menu() -> void:
	var v := UI.vbox(10)
	add_child(v)
	v.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	v.offset_left = 72
	v.offset_top = 64
	v.offset_right = 640
	v.offset_bottom = -40
	v.add_child(Logo.new())
	v.add_child(UI.label("Fix the tower. Ride the packet.", "Crt", Look.AMBER))
	v.add_child(UI.gap(12))
	_menu = UI.vbox(8)
	v.add_child(_menu)
	var items := [
		["PLAY", _play, "play", "Primary"],
		["CONTINUE", _continue, "clock", ""],
		["HOW TO PLAY", func() -> void: Guide.open(self, "CONTROLS"), "guide", ""],
		["SETTINGS", _settings, "config", ""],
		["CREDITS", _credits, "star", ""],
		["QUIT", func() -> void: get_tree().quit(), "power", ""],
	]
	for i in items:
		if Game.web and i[0] == "QUIT":
			continue                       # in a browser you close the tab
		var b := UI.button(i[0], i[1], i[2], i[3])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(296, 46)
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		if i[0] == "CONTINUE":
			b.disabled = not Game.has_progress()
			if b.disabled:
				b.tooltip_text = "Nothing to continue yet"
		_menu.add_child(b)
	v.add_child(UI.fill())
	v.add_child(UI.raw("v%s   (C) 1994-ish" % ProjectSettings.get_setting("application/config/version"), "Sub", Look.METAL))


func _play() -> void:
	if Game.progress.story_seen:
		Game.go("tower")
	else:
		Game.job = {"mode": "story_intro", "floor": 0}
		Game.go("story")


## Goes straight to the next thing to do: the endless run, or the first unfinished floor.
func _continue() -> void:
	if not Game.run.is_empty():
		Game.play_endless(false)
		return
	for i in Floors.LAST_STORY + 1:
		if not Game.is_done(i):
			Game.play_floor(i)
			return
	Game.go("tower")


func _settings() -> void:
	var root := SettingsPanel.open(self, true)
	root.tree_exited.connect(func() -> void:
		if is_inside_tree() and not is_queued_for_deletion():
			_menu.get_child(1).disabled = not Game.has_progress())


func _credits() -> void:
	var m := UI.modal(self, 720)
	m.box.add_child(UI.label("CREDITS", "Head", Look.CYAN))
	var v := UI.vbox(6)
	var s := UI.scroll(v)
	s.custom_minimum_size.y = 420
	m.box.add_child(s)
	for line in FileAccess.get_file_as_string("res://data/credits.txt").split("\n"):
		if line.begins_with("# "):
			v.add_child(UI.raw(line.substr(2), "Sub", Look.AMBER))
		elif line.strip_edges() != "":
			var l := UI.raw(line, "Body")
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(l)
	m.box.add_child(UI.button("DONE", func() -> void: UI.close(m.root), "check", "Primary"))
	var esc := EscCloser.new()
	esc.root = m.root
	m.root.add_child(esc)


## Fake start-up text of an old computer. Any key or click skips it.
func _boot() -> void:
	var b := BootScreen.new()
	add_child(b)
	await b.tree_exited
	if is_inside_tree():
		UI.focus_first(_menu)


func _process(d: float) -> void:
	if not Game.settings.reduced_motion:
		_t += d
		_drift()


func _drift() -> void:
	_view.cam.position = Vector3(0.2 + sin(_t * 0.11) * 0.7, 1.55 + sin(_t * 0.17) * 0.08, 1.1 + cos(_t * 0.09) * 0.4)
	_view.cam.look_at(Vector3(-1.15 + sin(_t * 0.07) * 0.2, 1.45, -4.5))
