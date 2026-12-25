extends Control
## The first scene in a browser (see run/main_scene.web). There every kind of surface has to be
## prepared by the graphics card first, which takes a second or two each. All in one go is so long
## that browsers give up, so this shows them one after the other behind the loading page.

static var _keep := []                 # as long as something uses them, they stay ready


func _ready() -> void:
	var view := PixelView.new()        # brings the outlines and the dither
	add_child(view)
	var lamp := OmniLight3D.new()
	lamp.shadow_enabled = true
	lamp.position = Vector3(0, 1, 0)
	view.world.add_child(lamp)
	var spot := SpotLight3D.new()
	spot.position = Vector3(0, 0, 1)
	view.world.add_child(spot)
	await _breathe(0.1)
	var kinds: Array[Callable] = [
		func() -> void: _show(view, Look.mat(Look.BEIGE)),
		func() -> void: _show(view, Look.mat(Look.BEIGE, "tile")),
		func() -> void: Kit.text(view.world, "OK", Vector3(0, 0, -2), 0.2, Look.BEIGE),
	]
	for i in kinds.size():
		kinds[i].call()
		await _breathe(0.25 + 0.6 * (i + 1) / kinds.size())
	Game.first_scene("res://scenes/title.tscn")


func _show(view: PixelView, m: Material) -> void:
	_keep.append(m)
	var b := MeshInstance3D.new()
	b.mesh = BoxMesh.new()
	b.material_override = m
	b.position = Vector3(0, 0, -3)
	view.world.add_child(b)


## A few frames, so the browser sees that the page is still alive.
func _breathe(part: float) -> void:
	Game.tell_page("gameStep", str(part))
	for i in 4:
		await get_tree().process_frame
