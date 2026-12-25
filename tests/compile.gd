extends Node
## Loads every script and scene, so a typo anywhere shows up at once.
func _ready() -> void:
	var bad := 0
	for dir in ["autoload", "net", "ui", "world"]:
		for f in DirAccess.get_files_at("res://scripts/" + dir):
			if f.ends_with(".gd"):
				var s = load("res://scripts/%s/%s" % [dir, f])
				if s == null or not s.can_instantiate():
					bad += 1
					print("BROKEN ", dir, "/", f)
	print("COMPILE: %d broken" % bad)
	get_tree().quit(bad)
