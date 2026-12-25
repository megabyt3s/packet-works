extends Node
## Everything visual that is shared: palette, fonts, the one UI theme, materials and pixel textures.

const BG := Color("0E1A1C")
const WALL := Color("1F4A4A")
const WALL_DARK := Color("163536")
const CABINET := Color("111718")
const METAL := Color("5E6E70")
const TEXT := Color("E8F4F1")
const MUTED := Color("8FAAA6")
const CYAN := Color("4FD6E8")
const GREEN := Color("5CE08A")
const AMBER := Color("FFB547")
const RED := Color("FF5C5C")
const BEIGE := Color("C9BFA3")        # aged computer plastic
const BEIGE_DARK := Color("948B72")
const PAPER := Color("EFE6C8")
const INK := Color("2A2A26")

## One cable color per purpose. Each also has a name so color is never the only signal.
const CABLES := {
	"computer": Color("4FD6E8"), "uplink": Color("FFB547"), "server": Color("E07BC0"),
	"wifi": Color("9BE05C"), "unknown": Color("FF5C5C"),
}

var theme := Theme.new()
var pixel: FontFile = load("res://assets/fonts/Silkscreen-Regular.ttf")
var pixel_bold: FontFile = load("res://assets/fonts/Silkscreen-Bold.ttf")
var crt_font: FontFile = load("res://assets/fonts/VT323-Regular.ttf")
var mono: FontFile = load("res://assets/fonts/JetBrainsMono-Regular.ttf")
var mono_bold: FontFile = load("res://assets/fonts/JetBrainsMono-Bold.ttf")
var body: FontFile = load("res://assets/fonts/InterVariable.ttf")
var body_bold := FontVariation.new()

var _mats := {}
var _tex := {}


func _init() -> void:
	for f in [pixel, pixel_bold, crt_font]:
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		f.hinting = TextServer.HINTING_NONE
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	body_bold.base_font = body
	body_bold.variation_opentype = {"wght": 650}
	set_text_scale(1.0)
	_build_theme()


# ------------------------------------------------------------------ UI theme

## Text size setting. Sizes are changed in place, so every open screen updates at once.
func set_text_scale(k: float) -> void:
	theme.default_font = body
	theme.default_font_size = int(17 * k)
	var sizes := {"Body": 17, "BodyBold": 17, "Small": 16, "Mono": 17, "MonoBig": 22, "Head": 24, "Sub": 16, "Title": 48, "Crt": 26, "CrtBig": 44, "Ink": 17, "InkMono": 17, "InkHead": 24}
	for v in sizes:
		theme.set_font_size("font_size", v, int(sizes[v] * k))
	for v in ["Button", "OptionButton", "CheckButton", "CheckBox"]:
		theme.set_font_size("font_size", v, int(16 * k))
	theme.set_font_size("font_size", "LineEdit", int(18 * k))
	theme.set_font_size("normal_font_size", "RichTextLabel", int(17 * k))
	theme.set_font_size("bold_font_size", "RichTextLabel", int(17 * k))
	theme.set_font_size("mono_font_size", "RichTextLabel", int(17 * k))


func box(bg: Color, border := METAL, width := 2, radius := 12, pad := 16, shadow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.corner_detail = 1              # one segment turns round corners into retro cut corners
	s.anti_aliasing = false
	s.set_content_margin_all(pad)
	if shadow > 0:
		s.shadow_color = Color(0, 0, 0, 0.55)
		s.shadow_size = 1
		s.shadow_offset = Vector2(shadow, shadow)
	return s


func _build_theme() -> void:
	var labels := {
		"Body": [body, TEXT], "BodyBold": [body_bold, TEXT], "Small": [body, MUTED], "Mono": [mono, TEXT], "MonoBig": [mono_bold, CYAN],
		"Head": [pixel_bold, TEXT], "Sub": [pixel, MUTED], "Title": [pixel_bold, TEXT], "Crt": [crt_font, CYAN], "CrtBig": [crt_font, CYAN],
		"Ink": [body, INK], "InkMono": [mono, INK], "InkHead": [pixel_bold, INK],
	}
	for v in labels:
		theme.set_type_variation(v, "Label")
		theme.set_font("font", v, labels[v][0])
		theme.set_color("font_color", v, labels[v][1])
	theme.set_color("font_color", "Label", TEXT)
	theme.set_constant("line_spacing", "Label", 4)

	for v in ["Button", "OptionButton"]:
		theme.set_font("font", v, pixel)
		theme.set_stylebox("normal", v, box(Color("1B2B2D"), Color("35504F"), 1, 4, 10))
		theme.set_stylebox("hover", v, box(Color("28464A"), CYAN, 1, 4, 10))
		var down := box(Color("245A62"), CYAN, 1, 4, 10)
		theme.set_stylebox("pressed", v, down)
		theme.set_stylebox("hover_pressed", v, down)
		theme.set_stylebox("disabled", v, box(Color("121C1E"), Color("2A3638"), 1, 4, 10))
		var focus := box(Color.TRANSPARENT, AMBER, 1, 4, 10)
		focus.draw_center = false
		focus.set_expand_margin_all(3)
		theme.set_stylebox("focus", v, focus)
		theme.set_color("font_color", v, TEXT)
		theme.set_color("font_focus_color", v, TEXT)
		theme.set_color("font_hover_color", v, TEXT)
		theme.set_color("font_pressed_color", v, TEXT)
		theme.set_color("font_hover_pressed_color", v, TEXT)
		theme.set_color("font_disabled_color", v, Color("5B6E6C"))
		theme.set_color("icon_normal_color", v, CYAN)
		theme.set_color("icon_focus_color", v, CYAN)
		theme.set_color("icon_hover_color", v, TEXT)
		theme.set_color("icon_pressed_color", v, TEXT)
		theme.set_color("icon_hover_pressed_color", v, TEXT)
		theme.set_color("icon_disabled_color", v, Color("5B6E6C"))
		theme.set_constant("h_separation", v, 10)
	# A filled button for the one main action on a screen.
	theme.set_type_variation("Primary", "Button")
	theme.set_stylebox("normal", "Primary", box(Color("4FBF7A"), Color("4FBF7A"), 1, 4, 10))
	theme.set_stylebox("hover", "Primary", box(Color("74DB99"), TEXT, 1, 4, 10))
	theme.set_stylebox("pressed", "Primary", box(Color("3FA366"), TEXT, 1, 4, 10))
	theme.set_color("font_color", "Primary", BG)
	theme.set_color("font_hover_color", "Primary", BG)
	theme.set_color("font_pressed_color", "Primary", BG)
	theme.set_color("font_hover_pressed_color", "Primary", BG)
	theme.set_color("icon_hover_color", "Primary", BG)
	theme.set_color("icon_pressed_color", "Primary", BG)
	theme.set_color("font_focus_color", "Primary", BG)
	theme.set_color("icon_normal_color", "Primary", BG)
	theme.set_color("icon_focus_color", "Primary", BG)
	# A button that looks like a menu line: no box until it is hovered.
	theme.set_type_variation("Line", "Button")
	var flat := box(Color(0, 0, 0, 0.0), Color.TRANSPARENT, 2, 4, 8)
	theme.set_stylebox("normal", "Line", flat)

	theme.set_stylebox("panel", "PanelContainer", box(Color("142325"), Color("35504F"), 1, 8, 24))
	theme.set_type_variation("Inset", "PanelContainer")
	theme.set_stylebox("panel", "Inset", box(Color("0B1516"), Color("22383A"), 1, 4, 10))
	theme.set_type_variation("Paper", "PanelContainer")
	theme.set_stylebox("panel", "Paper", box(PAPER, Color("A89C78"), 1, 4, 28, 4))
	theme.set_type_variation("Tag", "PanelContainer")
	theme.set_stylebox("panel", "Tag", box(Color("0B1516e6"), Color.TRANSPARENT, 0, 4, 8))
	theme.set_type_variation("Hud", "PanelContainer")
	theme.set_stylebox("panel", "Hud", box(Color("0B1516b8"), Color.TRANSPARENT, 0, 4, 10))

	theme.set_font("font", "LineEdit", mono)
	theme.set_stylebox("normal", "LineEdit", box(Color("071011"), Color("35504F"), 1, 4, 8))
	theme.set_stylebox("focus", "LineEdit", box(Color("071011"), AMBER, 1, 4, 8))
	theme.set_stylebox("read_only", "LineEdit", box(Color("10191A"), Color("223031"), 2, 4, 8))
	theme.set_color("font_color", "LineEdit", CYAN)
	theme.set_color("font_uneditable_color", "LineEdit", MUTED)
	theme.set_color("font_placeholder_color", "LineEdit", Color("4E6664"))
	theme.set_color("caret_color", "LineEdit", AMBER)
	theme.set_constant("caret_width", "LineEdit", 8)
	theme.set_color("selection_color", "LineEdit", Color("2B8C99"))

	theme.set_font("normal_font", "RichTextLabel", body)
	theme.set_font("bold_font", "RichTextLabel", body_bold)
	theme.set_font("mono_font", "RichTextLabel", mono)
	theme.set_color("default_color", "RichTextLabel", TEXT)
	theme.set_constant("line_separation", "RichTextLabel", 4)

	for v in ["CheckButton", "CheckBox"]:
		theme.set_font("font", v, pixel)
		var clear := box(Color.TRANSPARENT, Color.TRANSPARENT, 2, 4, 6)
		for st in ["normal", "pressed", "disabled"]:
			theme.set_stylebox(st, v, clear)
		for st in ["hover", "hover_pressed"]:
			theme.set_stylebox(st, v, box(Color("1B2B2D"), CYAN, 2, 4, 6))
		theme.set_stylebox("focus", v, theme.get_stylebox("focus", "Button"))
		theme.set_color("font_color", v, TEXT)
		theme.set_color("font_hover_color", v, CYAN)
		theme.set_color("font_pressed_color", v, TEXT)
		theme.set_color("font_hover_pressed_color", v, CYAN)
		theme.set_icon("checked", v, _switch_icon(true))
		theme.set_icon("unchecked", v, _switch_icon(false))

	var track := box(Color("071011"), Color("35504F"), 2, 0, 0)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", box(Color("2B8C99"), Color("35504F"), 2, 0, 0))
	theme.set_stylebox("grabber_area_highlight", "HSlider", box(CYAN, Color("35504F"), 2, 0, 0))
	for st in ["grabber", "grabber_highlight", "grabber_disabled"]:
		theme.set_icon(st, "HSlider", _knob(CYAN if st == "grabber_highlight" else TEXT))

	var bar := box(Color("0B1516"), Color("0B1516"), 0, 0, 0)
	bar.content_margin_left = 10
	bar.content_margin_right = 0
	theme.set_stylebox("scroll", "VScrollBar", bar)
	theme.set_stylebox("scroll_focus", "VScrollBar", bar)
	theme.set_stylebox("grabber", "VScrollBar", box(METAL, METAL, 0, 0, 0))
	theme.set_stylebox("grabber_highlight", "VScrollBar", box(CYAN, CYAN, 0, 0, 0))
	theme.set_stylebox("grabber_pressed", "VScrollBar", box(AMBER, AMBER, 0, 0, 0))
	theme.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	theme.set_stylebox("panel", "PopupMenu", box(Color("142325"), CYAN, 2, 4, 8))
	theme.set_stylebox("hover", "PopupMenu", box(Color("2B8C99"), CYAN, 0, 0, 4))
	theme.set_font("font", "PopupMenu", pixel)
	theme.set_font_size("font_size", "PopupMenu", 16)
	theme.set_color("font_color", "PopupMenu", TEXT)
	for c in ["VBoxContainer", "HBoxContainer"]:
		theme.set_constant("separation", c, 8)
	theme.set_stylebox("panel", "TooltipPanel", box(Color("0B1516"), Color("35504F"), 1, 4, 8))
	theme.set_font("font", "TooltipLabel", body)
	theme.set_font_size("font_size", "TooltipLabel", 16)
	theme.set_color("font_color", "TooltipLabel", TEXT)
	var line := StyleBoxLine.new()
	line.color = Color("35504F")
	line.thickness = 2
	theme.set_stylebox("separator", "HSeparator", line)


func _switch_icon(on: bool) -> ImageTexture:
	var img := Image.create(40, 20, false, Image.FORMAT_RGBA8)
	img.fill(GREEN if on else METAL)
	img.fill_rect(Rect2i(2, 2, 36, 16), Color("123A25") if on else Color("0B1516"))
	img.fill_rect(Rect2i(22 if on else 4, 4, 14, 12), GREEN if on else METAL)
	return ImageTexture.create_from_image(img)


func _knob(c: Color) -> ImageTexture:
	var img := Image.create(12, 24, false, Image.FORMAT_RGBA8)
	img.fill(BG)
	img.fill_rect(Rect2i(2, 2, 8, 20), c)
	return ImageTexture.create_from_image(img)


# ------------------------------------------------------------------ 3D materials

## Flat matte material. `tex` is one of the pixel textures below, `glow` makes it a light source.
func mat(color: Color, tex := "", glow := 0.0, scale := 1.0) -> StandardMaterial3D:
	var key := "%s|%s|%.2f|%.2f" % [color.to_html(), tex, glow, scale]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if tex != "":
		m.albedo_texture = texture(tex)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	elif Game.web and tex == "":
		m.emission_enabled = true          # black, so nothing glows: one kind of surface less to prepare
	_mats[key] = m
	return m


## Small textures drawn in code. Values are brightness, tinted by the material color.
func texture(name: String) -> ImageTexture:
	if _tex.has(name):
		return _tex[name]
	var n := 32
	var img := Image.create(n, n, true, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	for y in n:
		for x in n:
			var v := 0.94 + rng.randf() * 0.06
			match name:
				"tile":
					var k := Vector2i(x % 16, y % 16)
					if k.x == 0 or k.y == 0:
						v = 0.62
					elif k.x == 1 or k.y == 1:
						v = 1.0
					elif k.x == 15 or k.y == 15:
						v = 0.80
					elif (x / 16 + y / 16) % 2 == 0:
						v *= 0.94
				"floor":
					var dark := (x / 16 + y / 16) % 2 == 0
					v = (0.72 if dark else 0.98) - rng.randf() * 0.06
					if x % 16 == 0 or y % 16 == 0:
						v *= 0.8
				"grime":
					v = 0.90 + rng.randf() * 0.10
					if rng.randf() < 0.05:
						v = 0.76
				"wood":
					v = 0.84 + 0.12 * sin(y * 1.7 + sin(x * 0.35) * 1.4) + rng.randf() * 0.05
				"vent":
					v = 0.45 if y % 8 < 3 else (1.0 if y % 8 == 3 else 0.86)
				"carpet":
					v = 0.86 + rng.randf() * 0.14
				"brick":
					var row := y / 8
					if y % 8 == 0 or (x + (row % 2) * 8) % 16 == 0:
						v = 0.6
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	_tex[name] = ImageTexture.create_from_image(img)
	return _tex[name]
