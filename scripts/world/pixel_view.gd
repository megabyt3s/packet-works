class_name PixelView
extends SubViewportContainer
## Draws a 3D world at 640x360 with dither and outlines, then scales it up in hard pixels.

const LINES := 360.0                   # height of the picture, whatever the size of the window

var port := SubViewport.new()
var world := Node3D.new()
var cam := Camera3D.new()
var env := Environment.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	stretch = true
	stretch_shrink = 2
	resized.connect(func() -> void: stretch_shrink = maxi(1, roundi(size.y / LINES)))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/dither.gdshader")
	material = m
	port.own_world_3d = true
	port.audio_listener_enable_3d = true
	port.handle_input_locally = false
	port.gui_disable_input = true
	port.positional_shadow_atlas_size = 2048
	add_child(port)
	port.add_child(world)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("070D10")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("7FB4B8")
	env.ambient_light_energy = 0.78
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	add_cam(cam)
	cam.current = true


## Every camera carries the outline quad, so it works whichever one is active.
func add_cam(c: Camera3D) -> void:
	c.near = 0.05
	c.far = 80.0
	world.add_child(c)
	var q := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	q.mesh = quad
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/outline.gdshader")
	m.render_priority = -100
	q.material_override = m
	q.extra_cull_margin = 16384.0
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position = Vector3(0, 0, -1)
	c.add_child(q)


func to_view(screen_pos: Vector2) -> Vector2:
	return screen_pos * Vector2(port.size) / size


func from_view(p: Vector2) -> Vector2:
	return p * size / Vector2(port.size)


func flash(color: Color, time := 0.35) -> void:
	if Game.settings.reduced_motion:
		return
	material.set_shader_parameter("flash_color", color)
	var t := create_tween()
	t.tween_method(func(v: float) -> void: material.set_shader_parameter("flash", v), 1.0, 0.0, time)
