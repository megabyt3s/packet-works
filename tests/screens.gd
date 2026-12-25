extends Control
## Screenshots of the menu screens.  args: test screens <title|story|ending|tower|tower_new|cards> <folder>

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	# PW_SET="reduced_motion=1,text_size=3" tries other settings.
	for pair in OS.get_environment("PW_SET").split(",", false):
		var kv := pair.split("=")
		Game.settings[kv[0]] = int(kv[1]) if kv[1].is_valid_int() else kv[1]
	Game.apply_settings()
	var what := a[2]
	Game.testing = true
	if what == "tower" or what == "cards":
		Game.progress.floors = {"0": {"stars": 1, "time": 90}, "1": {"stars": 3, "time": 312}, "2": {"stars": 2, "time": 401}}
		Game.progress.money = 780
		Game.progress.upgrades = ["boots"]
	if what == "jobs":
		await _jobs(a[3])
		get_tree().quit()
		return
	if what == "boot":
		var b := BootScreen.new()
		add_child(b)
		await get_tree().create_timer(3.2).timeout
		await _shot(a[3] + "/boot.png")
		get_tree().quit()
		return
	Game.job = {"mode": "ending" if what == "ending" else "story_intro", "floor": 0}
	var scene: String = {"ending": "story", "tower_new": "tower", "cards": "title"}.get(what, what)
	var s: Control = load("res://scenes/%s.tscn" % scene).instantiate()
	add_child(s)
	for i in 30:
		await get_tree().process_frame
	if scene == "story":
		for i in s._pages.size():
			s._go(i)
			s._t = 0.4
			await _shot("%s/%s_%d.png" % [a[3], what, i])
	elif what == "cards":
		for c in ["settings", "guide", "credits"]:
			var root: Control = SettingsPanel.open(s) if c == "settings" else (Guide.open(s) if c == "guide" else null)
			if root == null:
				s._credits()
				root = s.get_child(s.get_child_count() - 1)
			await _shot("%s/%s.png" % [a[3], c])
			root.queue_free()
	else:
		await _shot("%s/%s.png" % [a[3], what])
		if what == "tower":
			s._upgrades()
			await _shot("%s/upgrades.png" % a[3])
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 22:
		await get_tree().process_frame
	if DisplayServer.window_can_draw():
		await RenderingServer.frame_post_draw
	else:
		RenderingServer.force_draw(false)     # a minimized window draws nothing by itself
	get_viewport().get_texture().get_image().save_png(path)


## The cards that open during a floor, in the real room.
func _jobs(folder: String) -> void:
	Game.run = {"floor": 9, "seed": 5, "money": 400, "complaints": 1, "score": 900}
	for id in [0, 5, 9]:
		Game.job = {"mode": "story" if id < 6 else "endless", "floor": id}
		var lv: Control = load("res://scenes/level.tscn").instantiate()
		add_child(lv)
		await get_tree().create_timer(0.5).timeout
		var list := {"order": func() -> Control: return Cards.work_order(lv)}
		if id == 0:
			await _shot(folder + "/j0_room.png")
			list = {}
		elif id == 5:
			list.reveal = func() -> Control: return Cards.reveal(lv)
			list.note = func() -> Control: return Cards.note(lv, lv.f.get("note", "?"))
			list.pause = func() -> Control: return Cards.pause(lv)
		else:
			list.complaint = func() -> Control: return Cards.complaint(lv, "client", Faults.COMPLAINTS[0], "PC-2")
			list.over = func() -> Control: return Cards.run_over(lv, Game.run)
		for k in list:
			var c: Control = list[k].call()
			await _shot("%s/j%d_%s.png" % [folder, id, k])
			c.queue_free()
		lv.queue_free()
		await get_tree().process_frame
