class_name KeyButton
extends Button
## Shows the key for one action and waits for a new key after a click.

var action := ""
var _waiting := false


func _ready() -> void:
	auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	custom_minimum_size.x = 120
	UI.voice(self)
	show_key()
	pressed.connect(func() -> void:
		_waiting = true
		text = "..."
	)
	focus_exited.connect(func() -> void:
		_waiting = false
		show_key())


func show_key() -> void:
	text = Game.key_name(action).to_upper()


func _input(e: InputEvent) -> void:
	if not _waiting or not e is InputEventKey or not e.pressed or e.echo:
		return
	get_viewport().set_input_as_handled()
	_waiting = false
	var key: int = e.physical_keycode
	for other in Game.ACTIONS:
		if other != action:
			for x in InputMap.action_get_events(other):
				if x is InputEventKey and x.physical_keycode == key:
					Sfx.play("error")
					text = tr("IN USE")
					get_tree().create_timer(0.9).timeout.connect(show_key)
					return
	Game.bind_key(action, key)
	Sfx.play("good")
	show_key()
