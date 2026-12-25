class_name Paths
extends RefCounted
## Finds a way around desks and shelves, so a click on something far away can walk the player there.

const CELL := 0.2

var grid := AStarGrid2D.new()


## Tries every spot of the room once with a body the size of the player.
func _init(room: Room, space: PhysicsDirectSpaceState3D) -> void:
	var n := Vector2i(int(room.w / CELL), int(room.d / CELL))
	grid.region = Rect2i(Vector2i(), n)
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = Vector2(-room.w / 2 + CELL / 2, -room.d / 2 + CELL / 2)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CylinderShape3D.new()
	body.radius = 0.27
	body.height = 1.5
	q.shape = body
	q.collision_mask = 1
	for y in n.y:
		for x in n.x:
			var p := grid.get_point_position(Vector2i(x, y))
			q.transform = Transform3D(Basis(), Vector3(p.x, 0.9, p.y))
			grid.set_point_solid(Vector2i(x, y), not space.intersect_shape(q, 1).is_empty())


## Points to walk along. Ends at the reachable spot closest to `to`.
func find(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := _open_cell(Vector2(from.x, from.z), Vector2i(-1, -1))
	var out := PackedVector3Array()
	if a.x < 0:
		return out
	var b := _open_cell(Vector2(to.x, to.z), a)
	if b.x < 0:
		return out
	var cells := grid.get_id_path(a, b)
	# Straight lines instead of a staircase: skip every point that can be passed.
	var i := 0
	while i < cells.size() - 1:
		var j := cells.size() - 1
		while j > i + 1 and not _clear(cells[i], cells[j]):
			j -= 1
		var p := grid.get_point_position(cells[j])
		out.append(Vector3(p.x, from.y, p.y))
		i = j
	return out


## The open cell closest to a point. With `start` it also has to be reachable from there.
func _open_cell(at: Vector2, start: Vector2i) -> Vector2i:
	var all := []
	for y in grid.region.size.y:
		for x in grid.region.size.x:
			var c := Vector2i(x, y)
			if not grid.is_point_solid(c):
				all.append([grid.get_point_position(c).distance_squared_to(at), c])
	all.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	for e in all:
		if start.x < 0 or e[1] == start or not grid.get_id_path(start, e[1]).is_empty():
			return e[1]
	return Vector2i(-1, -1)


func _clear(a: Vector2i, b: Vector2i) -> bool:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in steps + 1:
		var p := Vector2(a).lerp(Vector2(b), float(i) / steps)
		for c in [Vector2i(floori(p.x), floori(p.y)), Vector2i(ceili(p.x), ceili(p.y))]:
			if grid.is_point_solid(c):
				return false
	return true
