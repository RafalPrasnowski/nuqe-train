extends SceneTree
## Generuje duży pociąg i postacie (piksel-art) do res://assets/sprites/:
##   locomotive_big.png, car_passenger.png, driver.png, person_1..3.png
## Uruchom: Godot --headless --path . --script res://tools/make_train_sprites.gd
## Paleta taka sama jak w art/generate_sprites.lua.

const OUT := "res://assets/sprites/"

var C := {
	"outline": Color("1a1620"), "dark": Color("2a2630"), "black": Color("16131a"),
	"metalD": Color("3b3f4a"), "metal": Color("5d6472"), "metalL": Color("8d95a3"), "shine": Color("c3cad4"),
	"rustD": Color("5e2f1e"), "rust": Color("8b4a2b"), "rustL": Color("b8693a"),
	"wood": Color("4a3426"), "woodL": Color("6b4c34"), "plank": Color("7a5a3a"), "plankD": Color("5f452c"),
	"glass": Color("f0c75e"), "glassL": Color("fff0b0"), "glassD": Color("2c3442"), "inside": Color("3a2c2a"),
	"insideL": Color("5a4234"),
	"glow": Color("b8ff4a"), "red": Color("c23b3b"), "redD": Color("8a2626"), "yellow": Color("e8c83a"),
	"white": Color("e8e0d0"), "skin": Color("d9a57a"), "skinD": Color("b07f5a"),
	"blue": Color("2d4a7a"), "blueL": Color("4a6a9a"), "fire": Color("e0913a"),
}
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 1337
	_locomotive()
	_car()
	_driver()
	_person("person_1", Color("3a2a1a"), Color("4a6a8a"), Color("3a3a48"), false)
	_person("person_2", Color("c8b060"), Color("8a3a3a"), Color("4a3a2a"), false)
	_person("person_3", Color("16131a"), Color("5a6a3a"), Color("3b3f4a"), true)
	print("Gotowe!")
	quit()


# ---------- pomocnicze ----------

func _new(w: int, h: int) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in range(y, y + h):
		for i in range(x, x + w):
			_px(img, i, j, c)


func _hline(img: Image, x: int, y: int, l: int, c: Color) -> void:
	_rect(img, x, y, l, 1, c)


func _vline(img: Image, x: int, y: int, l: int, c: Color) -> void:
	_rect(img, x, y, 1, l, c)


func _circle(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			if i * i + j * j <= r * r + r:
				_px(img, cx + i, cy + j, c)


func _outline(img: Image, c: Color) -> void:
	var src := img.duplicate() as Image
	var w := img.get_width()
	var h := img.get_height()
	var a := func(x: int, y: int) -> float:
		if x < 0 or y < 0 or x >= w or y >= h:
			return 0.0
		return src.get_pixel(x, y).a
	for y in h:
		for x in w:
			if a.call(x, y) == 0.0 and (a.call(x - 1, y) > 0.0 or a.call(x + 1, y) > 0.0 \
					or a.call(x, y - 1) > 0.0 or a.call(x, y + 1) > 0.0):
				img.set_pixel(x, y, c)


func _save(name: String, img: Image) -> void:
	var err := img.save_png(OUT + name + ".png")
	print("ok ", name, " ", err)


func _wheel(img: Image, x: int, y: int, r: int) -> void:
	_circle(img, x, y, r, C.dark)
	_circle(img, x, y, r - 2, C.metal)
	_circle(img, x, y, maxi(1, r - 5), C.metalD)
	_circle(img, x, y, 1, C.metalL)
	for k in 4:
		var ang := k * PI / 4.0
		var dx := int(round(cos(ang) * (r - 2)))
		var dy := int(round(sin(ang) * (r - 2)))
		_px(img, x + dx, y + dy, C.metalD)
		_px(img, x - dx, y - dy, C.metalD)


# ---------- LOKOMOTYWA 140x72 (koła dotykają dołu) ----------
## Okno kabiny (wnętrze, tu siedzi maszynista): x 13..36, y 17..36.
## Wieżyczka działka: punkt montażu (118, 19).

func _locomotive() -> void:
	var img := _new(140, 72)
	# dach kabiny z okapem
	_rect(img, 1, 6, 48, 4, C.metalD)
	_hline(img, 1, 6, 48, C.metal)
	_hline(img, 3, 5, 44, C.metalL)
	# kabina
	_rect(img, 4, 10, 42, 43, C.rust)
	_hline(img, 4, 10, 42, C.rustL)
	_rect(img, 4, 10, 3, 43, C.rustD)
	for y in range(14, 52, 6):
		_px(img, 8, y, C.rustL)
		_px(img, 43, y, C.rustL)
	# duże okno z maszynistą
	_rect(img, 11, 15, 28, 24, C.rustD)
	_rect(img, 12, 16, 26, 22, C.wood)
	_rect(img, 13, 17, 24, 20, C.inside)
	_rect(img, 13, 17, 24, 3, C.insideL)
	# drzwi kabiny
	_rect(img, 12, 40, 14, 12, C.rustD)
	_rect(img, 13, 41, 12, 11, C.rust)
	_px(img, 23, 46, C.glass)
	# tablica z numerem
	_rect(img, 29, 42, 14, 7, C.dark)
	for x in range(31, 41, 3):
		_px(img, x, 44, C.glass)
		_px(img, x, 46, C.glass)
	# kocioł
	_rect(img, 46, 24, 74, 29, C.metal)
	_rect(img, 46, 24, 74, 3, C.metalL)
	_hline(img, 48, 25, 60, C.shine)
	_rect(img, 46, 48, 74, 5, C.metalD)
	for bx in [56, 76, 96, 112]:
		_rect(img, bx, 24, 3, 29, C.metalD)
		for y in range(27, 51, 5):
			_px(img, bx + 1, y, C.metalL)
	for i in 50:
		var c: Color = C.rustL if i % 3 == 0 else C.rust
		_px(img, 47 + rng.randi_range(0, 71), 30 + rng.randi_range(0, 16), c)
	# kopuły
	_rect(img, 62, 17, 12, 7, C.metal)
	_circle(img, 67, 17, 5, C.metal)
	_hline(img, 63, 14, 8, C.metalL)
	_px(img, 65, 13, C.shine)
	# komin (rozszerzony u góry)
	_rect(img, 82, 0, 14, 3, C.metalD)
	_hline(img, 82, 0, 14, C.metal)
	_rect(img, 84, 3, 10, 21, C.metalD)
	_vline(img, 85, 3, 21, C.metal)
	_hline(img, 85, 1, 8, C.black)
	# wieżyczka na działko
	_rect(img, 104, 14, 18, 10, C.rustD)
	_hline(img, 104, 14, 18, C.rustL)
	_rect(img, 106, 16, 3, 3, C.rust)
	# dymnica + lampa
	_rect(img, 120, 20, 8, 33, C.metalD)
	_vline(img, 120, 20, 33, C.metal)
	_circle(img, 124, 36, 3, C.dark)
	_rect(img, 128, 26, 5, 7, C.glass)
	_rect(img, 128, 26, 2, 3, C.glassL)
	# rama
	_rect(img, 2, 53, 128, 5, C.dark)
	_hline(img, 2, 53, 128, C.metalD)
	_rect(img, 0, 51, 3, 4, C.metalD) # sprzęg z tyłu
	# zgarniacz
	for r in 14:
		var c: Color = C.metalD if r % 2 == 0 else C.metal
		_rect(img, 126, 57 + r, 3 + int(r * 0.8), 1, c)
	# koła: małe z przodu i z tyłu, duże napędowe w środku
	_wheel(img, 18, 65, 6)
	_wheel(img, 34, 65, 6)
	_wheel(img, 62, 62, 9)
	_wheel(img, 86, 62, 9)
	_wheel(img, 110, 65, 6)
	_rect(img, 60, 61, 30, 2, C.metalL) # korbowód
	_hline(img, 60, 61, 30, C.shine)
	_outline(img, C.outline)
	_save("locomotive_big", img)


# ---------- WAGON PASAŻERSKI 124x64 ----------
## 5 okien 16x16: x = 10 + i*22, y = 15; wnętrze okna 14x14 od (x+1, y+1).

func _car() -> void:
	var img := _new(124, 64)
	# dach
	_rect(img, 2, 5, 120, 5, C.metalD)
	_hline(img, 4, 4, 116, C.metal)
	_hline(img, 6, 3, 112, C.metalL)
	_hline(img, 2, 9, 120, C.dark)
	# ściany z desek
	_rect(img, 3, 10, 118, 38, C.plank)
	for y in range(13, 47, 5):
		_hline(img, 3, y, 118, C.plankD)
	_hline(img, 3, 10, 118, C.woodL)
	_rect(img, 3, 10, 2, 38, C.wood)
	_rect(img, 119, 10, 2, 38, C.wood)
	# pas pod oknami
	_rect(img, 3, 34, 118, 3, C.red)
	_hline(img, 3, 34, 118, Color("d85a4a"))
	_hline(img, 3, 36, 118, C.redD)
	# okna
	for i in 5:
		var wx := 10 + i * 22
		_rect(img, wx - 1, 14, 18, 18, C.wood)
		_rect(img, wx, 15, 16, 16, C.woodL)
		_rect(img, wx + 1, 16, 14, 14, C.inside)
		_rect(img, wx + 1, 16, 14, 2, Color("6a4a30"))
		_px(img, wx + 2, 17, C.glass)
	# napis
	for x in range(40, 84, 3):
		_px(img, x, 41, C.glass)
		_px(img, x + 1, 41, C.glass)
	# podwozie
	_rect(img, 3, 48, 118, 4, C.dark)
	_hline(img, 3, 48, 118, C.metalD)
	_rect(img, 0, 45, 3, 4, C.metalD)
	_rect(img, 121, 45, 3, 4, C.metalD)
	# wózki
	for bx in [16, 88]:
		_rect(img, bx, 52, 20, 3, C.metalD)
		_wheel(img, bx + 3, 57, 6)
		_wheel(img, bx + 17, 57, 6)
	_outline(img, C.outline)
	_save("car_passenger", img)


# ---------- POSTACIE 14x24 (patrzą w prawo) ----------

func _body(img: Image, shirt: Color, pants: Color) -> void:
	_rect(img, 3, 10, 9, 8, shirt)
	_vline(img, 3, 10, 8, shirt.darkened(0.25))
	_rect(img, 4, 18, 3, 6, pants)
	_rect(img, 8, 18, 3, 6, pants)
	_hline(img, 3, 23, 4, C.black)
	_hline(img, 8, 23, 4, C.black)
	_rect(img, 12, 11, 2, 6, shirt.darkened(0.15)) # ręka
	_px(img, 12, 17, C.skin)


func _person(name: String, hair: Color, shirt: Color, pants: Color, mask: bool) -> void:
	var img := _new(14, 24)
	_body(img, shirt, pants)
	if mask:
		_circle(img, 7, 5, 4, C.metal)
		_px(img, 8, 4, C.glow)
		_px(img, 10, 4, C.glow)
		_rect(img, 9, 7, 3, 2, C.metalD)
		_hline(img, 4, 1, 6, C.metalL)
	else:
		_circle(img, 7, 5, 4, C.skin)
		_rect(img, 3, 1, 8, 3, hair)
		_rect(img, 3, 1, 2, 6, hair)
		_px(img, 9, 5, C.black)
		_px(img, 11, 7, C.skinD)
	_outline(img, C.outline)
	_save(name, img)


## Maszynista (główny bohater): czapka kolejarska z goglami, wąs, czerwona chusta, kombinezon.
func _driver() -> void:
	var img := _new(14, 24)
	_body(img, C.blue, C.blueL)
	_vline(img, 5, 10, 8, C.blueL) # szelka
	_vline(img, 10, 10, 8, C.blueL)
	_rect(img, 4, 9, 8, 2, C.red) # chusta
	_px(img, 4, 11, C.red)
	_circle(img, 7, 5, 4, C.skin)
	_rect(img, 3, 0, 9, 3, C.blue) # czapka
	_hline(img, 3, 0, 9, C.blueL)
	_hline(img, 8, 3, 6, C.dark) # daszek
	_rect(img, 5, 1, 2, 2, C.glass) # gogle na czapce
	_rect(img, 8, 1, 2, 2, C.glass)
	_px(img, 5, 1, C.glassL)
	_px(img, 9, 5, C.black) # oko
	_hline(img, 8, 7, 4, Color("5a3a22")) # wąs
	_px(img, 3, 4, Color("5a3a22"))
	_outline(img, C.outline)
	_save("driver", img)
