extends Control
## Measures frames per second in a real window, first at 1280x720 and then at 1920x1080.
## args: test fps <floor or screen>...    Run it alone: other programs that use the GPU change the result.

func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for a in OS.get_cmdline_user_args().slice(2):
		var n: Node
		if a.is_valid_int():
			Game.job = {"mode": "story" if a.to_int() < 6 else "endless", "floor": a.to_int()}
			Game.run = {"floor": a.to_int(), "seed": 7, "money": 500, "complaints": 0, "score": 0}
			n = load("res://scenes/level.tscn").instantiate()
		else:
			n = load("res://scenes/%s.tscn" % a).instantiate()
		add_child(n)
		for big in [false, true]:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if big else DisplayServer.WINDOW_MODE_WINDOWED)
			if not big:
				DisplayServer.window_set_size(Vector2i(1280, 720))
			await measure(n, "%s %s walk" % [a, "1080p" if big else "720p"])
			if a.is_valid_int():
				n.enter_panel()
				n.tablet.open("config")
				await measure(n, "%s %s panel + tablet" % [a, "1080p" if big else "720p"])
				n.tablet.close()
				n.leave_panel()
		n.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func measure(n: Node, name: String) -> void:
	await get_tree().create_timer(1.0).timeout
	var times := []
	var last := Time.get_ticks_usec()
	var stop := last + 2500000
	while last < stop:
		if "player" in n and n.mode == "walk":
			n.player.yaw += 0.012             # turn around, so all of the room is seen
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	var sum := 0.0
	for t in times:
		sum += t
	print("FPS %s: average %d, slowest 1%% %d  (%s)" % [name, roundi(1000.0 * times.size() / sum), roundi(1000.0 / times[int(times.size() * 0.99)]), DisplayServer.window_get_size()])
