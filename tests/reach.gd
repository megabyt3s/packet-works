extends Node
## Checks from how many standing places in the room each port and note can be aimed at.  args: test reach <floor>...
func _ready() -> void:
	for a in OS.get_cmdline_user_args().slice(2):
		Game.job = {"mode": "story", "floor": a.to_int()}
		var lv: Node = load("res://scenes/level.tscn").instantiate()
		add_child(lv)
		for i in 6:
			await get_tree().physics_frame
		var things := lv.all_ports().filter(func(p: Port) -> bool: return not p.in_panel) as Array
		for n in lv.view.world.find_children("*", "StaticBody3D", true, false):
			if n is Interact and not n is Port and not lv._on_panel(n):
				things.append(n)
		var space: PhysicsDirectSpaceState3D = lv.view.world.get_world_3d().direct_space_state
		var cap := CapsuleShape3D.new()
		cap.radius = 0.24
		cap.height = 1.6
		var spots := []
		var x: float = -lv.room.w / 2
		while x < lv.room.w / 2:
			var z: float = -lv.room.d / 2
			while z < lv.room.d / 2:
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = cap
				q.collision_mask = 1
				q.transform.origin = Vector3(x, 0.9, z)
				if space.intersect_shape(q, 1).is_empty():
					spots.append(Vector3(x, Player.EYE, z))
				z += 0.2
			x += 0.2
		for t in things:
			var seen := 0
			var block := {}
			for s in spots:
				var c: Vector3 = t.global_position
				if s.distance_to(c) > 2.5:
					continue
				var r := PhysicsRayQueryParameters3D.create(s, s + (c - s).normalized() * 2.6, 3)
				var h := space.intersect_ray(r)
				if not h.is_empty():
					if h.collider == t:
						seen += 1
					else:
						var k: String = h.collider.kind if h.collider is Interact else "solid"
						block[k] = block.get(k, 0) + 1
			print("REACH floor %s %s %s: %d places %s" % [a, t.kind, t.dev if t is Port else str(t.data), seen, block if seen < 12 else ""])
		lv.queue_free()
		await get_tree().process_frame
	get_tree().quit()
