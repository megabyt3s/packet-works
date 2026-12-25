class_name BootScreen
extends ColorRect
## A few lines of old-computer start-up text before the title.

const LINES := ["FIELDMATE BIOS v2.07   (C) 1994 PACKET WORKS", "", "MEMORY TEST ........ 640K OK", "CABLE TESTER ....... OK", "COFFEE LEVEL ....... LOW",
	"NETWORK CARD ....... FOUND", "", "DIALING THE TOWER ...", "CARRIER 14400", "LOGIN: technician", "WELCOME."]

var _label: Label
var _i := 0


func _ready() -> void:
	color = Color("04090A")
	theme = Look.theme
	UI.full(self)
	_label = UI.raw("", "Crt", Look.GREEN)
	_label.position = Vector2(56, 48)
	add_child(_label)
	var skip := UI.label("PRESS ANY KEY", "Sub", Look.METAL)
	add_child(skip)
	skip.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 32)
	skip.grow_horizontal = GROW_DIRECTION_BEGIN
	_line()


func _line() -> void:
	if _i >= LINES.size():
		_leave()
		return
	_label.text += LINES[_i] + "\n"
	if LINES[_i].begins_with("DIALING"):
		Sfx.play("modem")
	elif LINES[_i] != "":
		Sfx.play("type")
	_i += 1
	get_tree().create_timer(1.5 if LINES[_i - 1].begins_with("DIALING") else 0.17).timeout.connect(_line)


func _input(e: InputEvent) -> void:
	if (e is InputEventKey or e is InputEventMouseButton) and e.pressed:
		get_viewport().set_input_as_handled()
		_leave()


func _leave() -> void:
	if is_queued_for_deletion() or has_meta("leaving"):
		return
	set_meta("leaving", true)
	_i = 999
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, Game.motion(0.3))
	t.tween_callback(queue_free)
