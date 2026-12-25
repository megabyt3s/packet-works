class_name Face
extends RefCounted
## Pixel portraits, 20x20, painted from a short description of each person.

const PEOPLE := {
	"dot": {"skin": "D9A07A", "hair": "C9CDC4", "shirt": "2F7A6A", "style": "bun", "extra": ["glasses", "headset"]},
	"finch": {"skin": "E3B594", "hair": "6B4A34", "shirt": "3B4A6B", "style": "bald", "extra": ["moustache", "tie", "glasses"]},
	"bell": {"skin": "8A5A3C", "hair": "2A1D18", "shirt": "B5483E", "style": "curls", "extra": ["earrings"]},
	"nico": {"skin": "C98A62", "hair": "3A2A22", "shirt": "4E7A3A", "style": "beanie", "extra": ["beard"]},
	"ines": {"skin": "D29A70", "hair": "1F1A22", "shirt": "D98A1E", "style": "bob", "extra": ["pencil"]},
}
## Building blocks for the clients on the endless floors.
const SKINS := ["E3B594", "C98A62", "8A5A3C", "5E3D2B", "D9A07A"]
const HAIRS := ["2A1D18", "6B4A34", "A8632E", "C9CDC4", "1F1A22", "7A3B52"]
const SHIRTS := ["2F7A6A", "3B4A6B", "B5483E", "7A5AA0", "D98A1E", "4E7A3A"]
const STYLES := ["bun", "bald", "curls", "beanie", "bob", "short"]

static var _cache := {}


## `mouth` 0 closed, 1 open. `seed_text` gives an unknown client a face of their own.
static func tex(who: String, mouth := 0, zoom := 4, seed_text := "") -> ImageTexture:
	var key := "%s%s%d%d" % [who, seed_text, mouth, zoom]
	if not _cache.has(key):
		var img := _paint(PEOPLE.get(who, _stranger(seed_text)), mouth)
		img.resize(20 * zoom, 20 * zoom, Image.INTERPOLATE_NEAREST)
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


static func rect(who: String, zoom := 4, seed_text := "") -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(who, 0, zoom, seed_text)
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t


static func _stranger(text: String) -> Dictionary:
	var n := absi(hash(text))
	return {"skin": SKINS[n % 5], "hair": HAIRS[(n / 5) % 6], "shirt": SHIRTS[(n / 30) % 6], "style": STYLES[(n / 180) % 6],
		"extra": [["glasses"], ["beard"], ["earrings"], []][(n / 1080) % 4]}


static func _paint(p: Dictionary, mouth: int) -> Image:
	var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	var skin := Color(p.skin)
	var hair := Color(p.hair)
	var shirt := Color(p.shirt)
	var dark := Color("14201F")
	var box := func(x: int, y: int, w: int, h: int, c: Color) -> void: img.fill_rect(Rect2i(x, y, w, h), c)
	box.call(0, 0, 20, 20, Color("1D3A3B"))
	for y in range(0, 20, 2):              # scanlines, like a video phone
		box.call(0, y, 20, 1, Color("214344"))
	# Shoulders, neck, head
	box.call(3, 17, 14, 3, shirt)
	box.call(5, 16, 10, 1, shirt)
	box.call(8, 14, 4, 3, skin.darkened(0.2))
	box.call(6, 5, 8, 10, skin)
	box.call(5, 7, 10, 6, skin)
	box.call(13, 6, 1, 8, skin.darkened(0.14))
	match p.style:
		"bun":
			box.call(8, 0, 4, 3, hair)
			box.call(6, 3, 8, 3, hair)
			box.call(5, 5, 2, 3, hair)
			box.call(13, 5, 2, 3, hair)
		"bald":
			box.call(5, 7, 1, 4, hair)
			box.call(14, 7, 1, 4, hair)
			box.call(7, 4, 6, 1, skin)
			box.call(8, 5, 2, 1, skin.lightened(0.3))
		"curls":
			box.call(5, 2, 10, 4, hair)
			box.call(3, 4, 3, 8, hair)
			box.call(14, 4, 3, 8, hair)
			for c in [[4, 3], [15, 3], [7, 1], [11, 1], [2, 7], [17, 7]]:
				box.call(c[0], c[1], 1, 2, hair)
		"beanie":
			box.call(6, 1, 8, 4, Color("B5483E"))
			box.call(5, 4, 10, 2, Color("D9685C"))
			box.call(9, 0, 2, 1, Color("D9685C"))
		"bob":
			box.call(5, 2, 10, 4, hair)
			box.call(4, 4, 2, 9, hair)
			box.call(14, 4, 2, 9, hair)
			box.call(5, 5, 6, 1, hair)
		"short":
			box.call(6, 2, 8, 4, hair)
			box.call(5, 4, 1, 4, hair)
			box.call(14, 4, 1, 4, hair)
	# Eyes, nose, mouth
	for x in [7, 11]:
		box.call(x, 8, 2, 2, Color("F4F1E4"))
		img.set_pixel(x + 1, 9, dark)
		img.set_pixel(x + 1, 8, dark if not "glasses" in p.extra else Color("F4F1E4"))
	box.call(9, 10, 2, 1, skin.darkened(0.22))
	box.call(8, 12, 4, 2 if mouth else 1, Color("7A2E2A") if mouth else skin.darkened(0.45))
	for e in p.extra:
		match e:
			"glasses":
				var rim := Color("7A4A2C")
				for x in [6, 10]:          # two round rims that meet over the nose
					for k in 4:
						img.set_pixel(x + k, 7, rim)
						img.set_pixel(x + k, 10, rim)
					box.call(x, 8, 1, 2, rim)
					box.call(x + 3, 8, 1, 2, rim)
				for x in [7, 11]:
					box.call(x, 8, 2, 2, Color("F4F1E4"))
					img.set_pixel(x + 1, 9, dark)
			"headset":
				box.call(4, 7, 2, 4, dark)
				box.call(4, 11, 1, 2, dark)
				box.call(5, 13, 3, 1, dark)
				img.set_pixel(7, 13, Color("F6B64A"))
			"moustache":
				box.call(7, 11, 6, 1, hair)
			"tie":
				box.call(9, 16, 2, 4, Color("B5483E"))
			"earrings":
				img.set_pixel(5, 12, Color("F6B64A"))
				img.set_pixel(14, 12, Color("F6B64A"))
			"beard":
				box.call(5, 11, 1, 3, hair)
				box.call(14, 11, 1, 3, hair)
				box.call(6, 13, 8, 2, hair)
				box.call(8, 12, 4, 1, Color("7A2E2A") if mouth else hair.lightened(0.25))
			"pencil":
				box.call(15, 5, 1, 5, Color("F6B64A"))     # a pencil behind the ear
				img.set_pixel(15, 10, dark)
	return img
