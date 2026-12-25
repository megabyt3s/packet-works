class_name EscCloser
extends Node
## Closes its card when Esc is pressed. Newer cards sit deeper in the tree and get the key first.

var root: Control
var _age := 0


func _process(_d: float) -> void:
	_age += 1


func _input(e: InputEvent) -> void:
	if _age > 1 and e.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		set_process_input(false)
		Sfx.play("back")
		UI.close(root)
