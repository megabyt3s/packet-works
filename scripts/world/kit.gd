class_name Kit
extends RefCounted
## Building blocks for the 3D look: beveled boxes, tubes, pixel labels and restyled furniture.

static var _meshes := {}

## How the Kenney furniture materials are repainted so they match our palette.
const PAINT := {
	"wood": Color("8C6242"), "woodDark": Color("5F412D"), "metal": Color("9AA7A5"), "metalMedium": Color("5E6E70"),
	"metalDark": Color("2B3638"), "carpet": Color("A8503F"), "carpetDarker": Color("7C382F"), "carpetWhite": Color("CFC7AE"),
	"carpetBlue": Color("2F6F7A"), "plant": Color("4E9A5B"), "lamp": Color("FFD79A"), "glass": Color("6FB7BD"),
}


## Box with cut edges. Cheap, and it catches the outline shader nicely.
static func bevel_mesh(size: Vector3, b: float) -> ArrayMesh:
	var key := "%s|%.3f" % [size, b]
	if _meshes.has(key):
		return _meshes[key]
	b = minf(b, minf(size.x, minf(size.y, size.z)) * 0.49)
	var h := size * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := func(s: Vector3, axis: int) -> Vector3:
		var v := s * (h - Vector3.ONE * b)
		v[axis] = s[axis] * h[axis]
		return v
	for axis in 3:
		var u := (axis + 1) % 3
		var w := (axis + 2) % 3
		for side in [-1.0, 1.0]:
			var quad := []
			for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var s := Vector3.ZERO
				s[axis] = side
				s[u] = c[0]
				s[w] = c[1]
				quad.append(p.call(s, axis))
			_poly(st, quad)
		# The four edges that run along this axis.
		for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			var s0 := Vector3.ZERO
			s0[u] = c[0]
			s0[w] = c[1]
			var s1 := s0
			s0[axis] = -1.0
			s1[axis] = 1.0
			_poly(st, [p.call(s0, u), p.call(s1, u), p.call(s1, w), p.call(s0, w)])
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				var s := Vector3(x, y, z)
				_poly(st, [p.call(s, 0), p.call(s, 1), p.call(s, 2)])
	var m := st.commit()
	_meshes[key] = m
	return m


## Adds a flat polygon of a shape centered on the origin, always facing outward.
static func _poly(st: SurfaceTool, pts: Array) -> void:
	var n: Vector3 = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
	if n.dot(pts[0]) < 0.0:
		n = -n
	else:
		pts.reverse()
	for i in range(1, pts.size() - 1):
		for v in [pts[0], pts[i], pts[i + 1]]:
			st.set_normal(n)
			st.add_vertex(v)


static func mesh(parent: Node3D, m: Mesh, pos: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.material_override = material
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, bevel := 0.015) -> MeshInstance3D:
	return mesh(parent, bevel_mesh(size, bevel), pos, material)


static func cyl(parent: Node3D, r: float, h: float, pos: Vector3, material: Material, sides := 10, top := -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0.0 else top
	c.height = h
	c.radial_segments = sides
	c.rings = 0
	return mesh(parent, c, pos, material)


## Sweeps a ring along a line of points. Used for cables and pipes.
static func tube(points: PackedVector3Array, r: float, sides := 6) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var up := Vector3.UP
	for i in points.size():
		var dir := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		if dir == Vector3.ZERO:
			dir = Vector3.FORWARD
		if absf(up.dot(dir)) > 0.98:
			up = Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.BACK
		var side := dir.cross(up).normalized()
		up = side.cross(dir).normalized()
		for k in sides:
			var a := TAU * k / sides
			var o := side * cos(a) + up * sin(a)
			v.append(points[i] + o * r)
			n.append(o)
		if i > 0:
			for k in sides:
				var a0 := (i - 1) * sides + k
				var a1 := (i - 1) * sides + (k + 1) % sides
				idx.append_array([a0, a0 + sides, a1, a1, a0 + sides, a1 + sides])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Pixel text in the world. `h` is the height of a capital letter in metres. Faces +Z.
static func text(parent: Node3D, s: String, pos: Vector3, h: float, color: Color, bold := false) -> Label3D:
	var l := Label3D.new()
	l.text = s
	l.font = Look.pixel_bold if bold else Look.pixel
	l.font_size = 16
	l.pixel_size = h / 10.0
	l.outline_size = 0
	l.modulate = color
	l.shaded = false
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.position = pos
	parent.add_child(l)
	return l


## Invisible wall for the player.
static func solid(parent: Node3D, size: Vector3, pos: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = pos
	parent.add_child(b)
	return b


## Loads a Kenney model, centers it on its base and repaints it in the game's colors.
static func prop(parent: Node3D, name: String, pos: Vector3, turn := 0.0, scale := 2.0, tint := {}) -> Node3D:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.position = pos
	holder.rotation.y = turn
	var inst: Node3D = load("res://assets/models/furniture/%s.glb" % name).instantiate()
	holder.add_child(inst)
	inst.scale = Vector3.ONE * scale
	var bounds := AABB()
	var first := true
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var t: Transform3D = mi.transform
		var up: Node = mi.get_parent()
		while up != inst:
			t = up.transform * t
			up = up.get_parent()
		var box_here: AABB = t * mi.mesh.get_aabb()
		bounds = box_here if first else bounds.merge(box_here)
		first = false
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(i)
			var key := src.resource_name if src else "metal"
			var col: Color = tint.get(key, PAINT.get(key, Look.METAL))
			mi.set_surface_override_material(i, Look.mat(col, "", 1.4 if key == "lamp" else 0.0))
	var mid := bounds.get_center() * scale
	inst.position = -Vector3(mid.x, bounds.position.y * scale, mid.z)
	return holder
