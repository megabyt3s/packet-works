class_name NetMap
extends Control
## Draws every device and link as a diagram, laid out in rows: routers, switches, then computers.

signal picked(id: String)

var sim: NetSim
var _pos := {}
var _hot := ""


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	_pos.clear()
	var rows := [[], [], [], []]
	for d in sim.devices.values():
		match d.type:
			"server", "box": rows[0].append(d.id)
			"router": rows[1].append(d.id)
			"switch", "ap": rows[2].append(d.id)
			"pc", "laptop": rows[3].append(d.id)
	rows = rows.filter(func(r: Array) -> bool: return not r.is_empty())
	for y in rows.size():
		for x in rows[y].size():
			_pos[rows[y][x]] = Vector2(size.x * (x + 0.5) / rows[y].size(), 44 + (size.y - 100) * (float(y) / maxf(rows.size() - 1, 1)))
	queue_redraw()


## Follows a link through wall sockets to the device at the other side.
func _through(id: String, via: int) -> Dictionary:
	var bad := false
	for _i in 4:
		if sim.devices[id].type != "jack":
			return {"id": id, "bad": bad}
		var l := {}
		for x in sim.links:
			if x.id != via and (x.a == id or x.b == id):
				l = x
		if l.is_empty():
			return {}
		bad = bad or l.state != "ok"
		id = l.b if l.a == id else l.a
		via = l.id
	return {}


func _draw() -> void:
	var done := {}
	for l in sim.links:
		var a := _through(l.a, l.id)
		var b := _through(l.b, l.id)
		if a.is_empty() or b.is_empty() or not _pos.has(a.id) or not _pos.has(b.id):
			continue
		var key: String = a.id + b.id if a.id < b.id else b.id + a.id
		if done.has(key):
			continue
		done[key] = true
		_wire(_pos[a.id], _pos[b.id], Look.CYAN)
	for d in sim.devices.values():
		if d.type == "laptop":
			for n in sim._neighbours(d.id):
				_wire(_pos[d.id], _pos[n.to], Look.GREEN, true)
	for id in _pos:
		var d: Dictionary = sim.devices[id]
		var p: Vector2 = _pos[id]
		var up := sim.is_up(id)
		var c := Look.RED if d.type == "box" else (Look.TEXT if up else Look.AMBER)
		draw_rect(Rect2(p - Vector2(24, 24), Vector2(48, 48)), Color("0B1516"))
		draw_rect(Rect2(p - Vector2(24, 24), Vector2(48, 48)), Look.CYAN if id == _hot else Look.METAL, false, 2.0)
		draw_texture(Icon.tex(d.type, 3), p - Vector2(18, 18), c)
		if not up:
			draw_texture(Icon.tex("power", 1), p + Vector2(12, -24), Look.AMBER)
		_center(Look.pixel, d.name, p + Vector2(0, 40), Look.TEXT)
		if d.type in NetSim.HOSTS:
			var ip: String = sim.host_config(id).get("ip", "")
			_center(Look.mono, ip if ip != "" else "-", p + Vector2(0, 58), Look.MUTED, 14)


func _wire(a: Vector2, b: Vector2, c: Color, dashed := false) -> void:
	var mid := (a.y + b.y) / 2
	var pts := PackedVector2Array([a, Vector2(a.x, mid), Vector2(b.x, mid), b])
	if dashed:
		draw_dashed_line(a, b, c, 2.0, 8.0)
	else:
		draw_polyline(pts, c.darkened(0.3), 3.0)


func _center(f: Font, s: String, p: Vector2, c: Color, sz := 16) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_rect(Rect2(p.x - w / 2 - 4, p.y - 14, w + 8, 18), Color("081414"))
	draw_string(f, Vector2(roundf(p.x - w / 2), p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse:
		var was := _hot
		_hot = ""
		for id in _pos:
			if Rect2(_pos[id] - Vector2(28, 28), Vector2(56, 72)).has_point(e.position):
				_hot = id
		if _hot != was:
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if _hot != "" else CURSOR_ARROW
			if _hot != "":
				Sfx.play("hover")
			queue_redraw()
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _hot != "":
			Sfx.play("click")
			picked.emit(_hot)
