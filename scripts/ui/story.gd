extends Control
## Picture panels with short text: the intro before training and the ending after floor 5.

const INTRO := [
	["tower", "The Packet Works tower. Dozens of clients, one network, and one technician to keep it alive."],
	["desk", "Last month that technician left. No goodbye. The coffee was still warm."],
	["tangle", "They left the cabling half finished, and some of it stranger than that."],
	["note", "And there were notes. All in the same handwriting. All signed with one letter: R."],
	["door", "You got the job, a field computer and a reel of cable. Your first ticket is already waiting."],
]
const ENDING := [
	["unit", "Unit 5 goes dark. For the first time in years, nobody is listening."],
	["desk", "A postcard arrives a week later. \"Nice work. Label your cables. - Rook\""],
	["lights", "One by one the floors light up. The network is fast now, and it is yours."],
	["lights", "The phone rings. Somebody on floor 6 has no internet. The tower keeps going."],
]

var _view := PixelView.new()
var _pages: Array
var _i := -1
var _text: Label
var _count: Label
var _next: Button
var _sets := {}
var _from := Transform3D()
var _to := Transform3D()
var _t := 0.0
var _ending := false


func _ready() -> void:
	theme = Look.theme
	_ending = Game.job.mode == "ending"
	_pages = ENDING if _ending else INTRO
	add_child(_view)
	_view.cam.fov = 50
	# The rooms stand far apart in one world. The camera jumps between them.
	var tower := TowerModel.new()
	tower.position = Vector3(0, 0, 60)
	_view.world.add_child(tower)
	tower.rain()
	for i in TowerModel.COUNT:
		tower.set_floor(i, "done" if _ending else ("open" if i % 3 == 0 else "locked"))
	var f := Floors.story(5 if _ending else 1)
	if _ending:
		f.unplugged = "box1"
	_sets.room = StageSet.build(_view, f, not _ending).room
	_sets.room.set_mood(0.9 if _ending else 0.45)
	_sets.tower = tower
	_build_ui()
	Sfx.music("title" if _ending else "transmission", -14.0)
	_go(0)


func _build_ui() -> void:
	for side in [PRESET_TOP_WIDE, PRESET_BOTTOM_WIDE]:
		var bar := ColorRect.new()
		bar.color = Color("05090A")
		bar.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(bar)
		bar.set_anchors_and_offsets_preset(side)
		if side == PRESET_TOP_WIDE:
			bar.offset_bottom = 48
		else:
			bar.offset_top = -176
	var h := UI.hbox(24)
	add_child(h)
	h.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	h.offset_left = 72
	h.offset_right = -72
	h.offset_top = -152
	h.offset_bottom = -28
	var v := UI.vbox(8)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(v)
	_count = UI.raw("", "Sub", Look.AMBER)
	v.add_child(_count)
	_text = UI.label("", "Crt", Look.TEXT, true)
	v.add_child(_text)
	var b := UI.vbox(8)
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(b)
	_next = UI.button("NEXT", _forward, "play", "Primary")
	_next.custom_minimum_size.x = 160
	b.add_child(_next)
	b.add_child(UI.button("SKIP", _leave))
	_next.grab_focus.call_deferred()


func _go(i: int) -> void:
	_i = i
	var page: Array = _pages[i]
	_count.text = "%d / %d" % [i + 1, _pages.size()]
	_text.text = page[1]
	Cards.type_out(_text, 55.0)
	_text.visible_characters = 0 if not (Game.settings.reduced_motion or Game.testing) else -1
	var d: float = _sets.room.d
	var w: float = _sets.room.w
	var spot := {
		"tower": [Vector3(-5.5, 2.2, 74), Vector3(0.5, 4.6, 60), Vector3(1.2, 0.6, 0)],
		"lights": [Vector3(4.5, 4.0, 76), Vector3(0, 5.2, 60), Vector3(-1.5, 2.2, 1)],
		"desk": [Vector3(-w / 2 + 2.5, 1.5, -d / 2 + 3.2), Vector3(-w / 2 + 0.5, 0.95, -d / 2 + 2.0), Vector3(-0.4, -0.05, -0.5)],
		"tangle": [Vector3(-0.9, 1.7, -d / 2 + 2.3), Vector3(-0.2, 1.65, -d / 2), Vector3(0.9, 0, -0.1)],
		"note": [Vector3(-1.75, 1.55, -d / 2 + 1.25), Vector3(-2.06, 1.5, -d / 2), Vector3(-0.12, 0, -0.5)],
		"door": [Vector3(0.9, 1.5, 0.2), Vector3(0, 1.35, d / 2), Vector3(-0.3, 0, 0.9)],
		"unit": [Vector3(0.9, 1.35, -d / 2 + 1.9), Vector3(0.7, 1.15, -d / 2), Vector3(-0.2, 0, -0.35)],
	}[page[0]] as Array
	_from = Transform3D(Basis.looking_at(spot[1] - spot[0], Vector3.UP), spot[0])
	_to = Transform3D(Basis.looking_at(spot[1] - spot[0] - spot[2] * 0.4, Vector3.UP), spot[0] + spot[2])
	_t = 0.35 if Game.settings.reduced_motion else 0.0
	_next.text = "START" if i == _pages.size() - 1 and not _ending else "NEXT"


func _process(d: float) -> void:
	if not Game.settings.reduced_motion:
		_t = minf(_t + d / 9.0, 1.0)
	_view.cam.global_transform = _from.interpolate_with(_to, smoothstep(0.0, 1.0, _t))


func _forward() -> void:
	if _text.visible_characters >= 0 and _text.visible_characters < _text.text.length():
		_text.visible_characters = -1     # first press shows the whole text
		for t in get_tree().get_processed_tweens():
			if t.is_valid():
				t.custom_step(0.0)
		Cards.type_out(_text, 100000.0)
	elif _i + 1 < _pages.size():
		_go(_i + 1)
	else:
		_leave()


func _leave() -> void:
	if _ending:
		Game.progress.ending_seen = true
	else:
		Game.progress.story_seen = true
	Game.save_game()
	Game.go("tower")


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause"):
		_leave()
