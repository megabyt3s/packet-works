extends Node
## Progress, money, settings, saving, key bindings and moving between screens.

signal settings_changed

const ACTIONS := {
	"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "use": KEY_E, "unplug": KEY_Q,
	"tablet": KEY_TAB, "guide": KEY_G, "hint": KEY_H, "pause": KEY_ESCAPE,
	"earlier": KEY_COMMA, "later": KEY_PERIOD, "again": KEY_R,
}
const ACTION_NAMES := {
	"forward": "Walk forward", "back": "Walk back", "left": "Step left", "right": "Step right", "use": "Use / plug in",
	"unplug": "Unplug", "tablet": "Your computer", "guide": "Guide", "hint": "Hint", "pause": "Pause",
	"earlier": "Earlier step", "later": "Later step", "again": "Do it again",
}

var balance: Dictionary = {}
var save_path := "user://save.json"
var testing := false                  # set by the automatic playtest so it never touches a real save

var settings := {
	"music": 0.7, "effects": 0.8, "sensitivity": 1.0, "fullscreen": false, "text_size": 1, "reduced_motion": false,
	"crt": true, "help": 1, "mouse": 0, "ui_size": 0, "subtitles": true, "keys": {},
}
var progress := {}
var run := {}                         # the endless run in play: {floor, seed, money, complaints, score}
var job := {"mode": "story", "floor": 0}   # what level.tscn should load

var _crt := ColorRect.new()
var web := OS.has_feature("web")       # played in a browser
var _wipe := ColorRect.new()
var _busy := false
var _slim := false                    # on a floor: small interface, so the room gets the space


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	balance = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0].begins_with("test"):
		testing = true
		save_path = "user://save_test_%s.json" % "_".join(args).validate_filename()
	progress = _fresh()
	load_game()
	for a in ACTIONS:
		InputMap.add_action(a)
		bind_key(a, int(settings.keys.get(a, ACTIONS[a])), false)
	_overlay(_wipe, 90, "res://shaders/dissolve.gdshader")
	_overlay(_crt, 100, "res://shaders/crt.gdshader")
	get_window().size_changed.connect(fit_ui)
	apply_settings()


## Calls a function of the web page around the game, if there is one.
func tell_page(what: String, value := "") -> void:
	if web:
		JavaScriptBridge.eval("window.%s && window.%s(%s)" % [what, what, value])


## Leaves the browser's start scene. The page shows "loading" until the pictures are really there.
func first_scene(path: String) -> void:
	get_tree().change_scene_to_file(path)
	for i in 8:
		await get_tree().process_frame
	tell_page("gameReady")


func _overlay(rect: ColorRect, layer: int, shader: String) -> void:
	var c := CanvasLayer.new()
	c.layer = layer
	add_child(c)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	rect.material = m
	c.add_child(rect)


func _fresh() -> Dictionary:
	return {
		"money": int(balance.start_money), "floors": {}, "upgrades": [], "clues": [], "story_seen": false, "ending_seen": false,
		"best_floor": 0, "best_score": 0,
		"ideas": {},                      # what Dot asked about: idea -> "shaky", "known" or "solid", see narrator.gd
	}


# ------------------------------------------------------------------ saving

func load_game() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary:
		# Keep the unreadable file so nothing is lost, and start clean.
		DirAccess.rename_absolute(save_path, save_path + ".damaged")
		return
	for k in settings:
		if data.get("settings", {}).has(k):
			settings[k] = data.settings[k]
	for k in progress:
		if data.get("progress", {}).has(k):
			progress[k] = data.progress[k]
	if web:
		settings.fullscreen = false        # a browser only allows it after a click
	run = data.get("run", {})
	settings.text_size = int(settings.text_size)
	settings.help = int(settings.help)
	settings.mouse = int(settings.mouse)
	settings.ui_size = int(settings.ui_size)
	progress.money = int(progress.money)


func save_game() -> void:
	# Write to a second file first, so a crash halfway can never eat the save.
	var f := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Could not save: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify({"version": 1, "settings": settings, "progress": progress, "run": run}, "\t"))
	f.close()
	DirAccess.rename_absolute(save_path + ".tmp", save_path)


func has_progress() -> bool:
	return progress.story_seen or not progress.floors.is_empty()


func new_game() -> void:
	progress = _fresh()
	run = {}
	save_game()


# ------------------------------------------------------------------ progression

func stars(id: int) -> int:
	return int(progress.floors.get(str(id), {}).get("stars", -1))


func is_done(id: int) -> bool:
	return progress.floors.has(str(id))


func is_open(id: int) -> bool:
	return id == 0 or is_done(id - 1)


func has_upgrade(id: String) -> bool:
	return id in progress.upgrades


func price(item: String) -> int:
	var p := float(balance.prices[item])
	if item != "cable" and has_upgrade("deal"):
		p *= 1.0 - float(balance.upgrades.deal.discount)
	return int(round(p))


## Stores a finished story floor. Returns what was earned.
func finish_floor(id: int, star_count: int, seconds: float, money_left: int, clue: String) -> Dictionary:
	var b: Dictionary = balance.floors[str(id)]
	var again := is_done(id)
	var pay := int(b.pay) + int(b.star) * star_count
	if again:
		pay = int(pay * float(balance.replay_pay_factor))
	var old: Dictionary = progress.floors.get(str(id), {"stars": 0, "time": 99999.0})
	var record: bool = again and seconds < float(old.time)
	progress.floors[str(id)] = {"stars": maxi(star_count, int(old.stars)), "time": minf(seconds, float(old.time))}
	progress.money = money_left + pay
	if clue != "" and not clue in progress.clues:
		progress.clues.append(clue)
	save_game()
	return {"pay": pay, "record": record, "first": not again}


# ------------------------------------------------------------------ settings

func slim(on: bool) -> void:
	_slim = on
	fit_ui()


## The menus grow with the window. On a floor the interface grows much less: at 1920x1080 it stays at
## its real size. Only whole and half steps, so pixel letters and icons stay sharp.
func fit_ui() -> void:
	var w := get_window()
	var r := minf(w.size.x / 1280.0, w.size.y / 720.0)
	var k := r
	if _slim and settings.ui_size == 0:
		k = maxf(minf(r, 1.0), floorf(r * 1.5) / 2.0)
	w.content_scale_factor = k / r


func apply_settings() -> void:
	Sfx.set_volume("Music", settings.music)
	Sfx.set_volume("Effects", settings.effects)
	Look.set_text_scale([0.95, 1.0, 1.15, 1.3][clampi(settings.text_size, 0, 3)])
	_crt.visible = settings.crt
	_crt.material.set_shader_parameter("roll", 0.0 if settings.reduced_motion else 1.0)
	if not testing and DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		var now := DisplayServer.window_get_mode()
		if (now == DisplayServer.WINDOW_MODE_FULLSCREEN) != settings.fullscreen:
			DisplayServer.window_set_mode(want)
	fit_ui()
	_name_keys()
	settings_changed.emit()


## Key names for the help texts, with the mouse button that does the same.
func _name_keys() -> void:
	for a in Explain.keys:
		Explain.keys[a] = key_name(a)
	if int(settings.mouse) == 0:
		Explain.keys.use += " (or click)"
		Explain.keys.unplug += " (or right-click)"


func bind_key(action: String, key: int, store := true) -> void:
	InputMap.action_erase_events(action)
	var e := InputEventKey.new()
	e.physical_keycode = key as Key
	InputMap.action_add_event(action, e)
	_name_keys()
	if store:
		settings.keys[action] = key
		save_game()


func key_name(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			var k: int = e.physical_keycode
			return {KEY_ESCAPE: "Esc", KEY_COMMA: ",", KEY_PERIOD: "."}.get(k, OS.get_keycode_string(k))
	return "?"


func motion(seconds: float) -> float:
	return 0.01 if settings.reduced_motion else seconds


# ------------------------------------------------------------------ screens

func go(scene: String) -> void:
	if _busy:
		return
	_busy = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _wipe_to(1.0, 0.28)
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/%s.tscn" % scene)
	await get_tree().process_frame
	await get_tree().process_frame
	_busy = false
	await _wipe_to(0.0, 0.32)


func play_floor(id: int) -> void:
	job = {"mode": "story", "floor": id}
	go("level")


func play_endless(fresh: bool) -> void:
	if fresh or run.is_empty():
		run = {"floor": 6, "seed": randi() % 1000000, "money": int(balance.endless.budget), "complaints": 0, "score": 0}
		save_game()
	job = {"mode": "endless", "floor": int(run.floor)}
	go("level")


func _wipe_to(v: float, t: float) -> void:
	_wipe.mouse_filter = Control.MOUSE_FILTER_STOP if v > 0.5 else Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_method(func(x: float) -> void: _wipe.material.set_shader_parameter("progress", x),
		_wipe.material.get_shader_parameter("progress") if _wipe.material.get_shader_parameter("progress") != null else 0.0, v, motion(t))
	await tw.finished
