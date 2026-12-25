class_name Interact
extends StaticBody3D
## Anything the player can point at. `kind` tells the level what to do with it.

var kind := ""
var data := {}


static func make(parent: Node3D, what: String, size: Vector3, pos: Vector3, info := {}) -> Interact:
	var i := Interact.new()
	i.setup(what, size, info)
	i.position = pos
	parent.add_child(i)
	return i


func setup(what: String, size: Vector3, info := {}) -> void:
	kind = what
	data = info
	collision_layer = 2
	collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	add_child(c)
